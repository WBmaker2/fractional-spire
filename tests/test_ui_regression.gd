# tests/test_ui_regression.gd — 전투 UI 회귀 테스트 (headless)
# 실행: Godot --headless --path . -s res://tests/test_ui_regression.gd
# 이전 치명 버그(턴 1 이후 마우스 버튼 비활성), 손패 슬라이드·자동 선택, 힌트 문구·단계별 힌트,
# 오버레이 지연, 일시정지 규칙/덱, 소담 다시 보기, 보상 토스트, 도전 모드 힌트 제한을 검증한다.
extends SceneTree

const TEST_SAVE := "user://test_ui_regression_save.json"
const TEST_METRICS := "user://test_ui_regression_metrics.json"

var passed := 0
var failed := 0
var _finished := false

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var abs_save: String = ProjectSettings.globalize_path(TEST_SAVE)
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(abs_save)
	var abs_metrics: String = ProjectSettings.globalize_path(TEST_METRICS)
	if FileAccess.file_exists(TEST_METRICS):
		DirAccess.remove_absolute(abs_metrics)
	var save_game: Node = root.get_node_or_null("SaveGame")
	if save_game != null:
		save_game.set("save_path", TEST_SAVE)
		save_game.call("reset_progress", false)
	var balance_metrics = root.get_node_or_null("BalanceMetrics")
	if balance_metrics != null:
		balance_metrics.set("metrics_path", TEST_METRICS)
		balance_metrics.call("reset_metrics", false)
	var settings = root.get_node("SettingsData")
	var run_state = root.get_node("RunState")
	var feel = root.get_node("Feel")
	# 테스트 동안 설정 파일을 건드리지 않도록 메모리 값만 바꾼다
	if bool(settings.get("reduced_motion")):
		settings.set("reduced_motion", false)
	settings.set("hint_progressive", false)
	settings.set("show_steps", true)
	settings.set("tts_enabled", false)
	settings.set("high_contrast", false)
	settings.emit_signal("changed")

	run_state.call("start_new_run", 20261217, "standard")
	var battle = load("res://scenes/battle.tscn").instantiate()
	root.add_child(battle)
	current_scene = battle
	await process_frame
	await process_frame
	var hud = battle.hud
	var hand_view = battle.hand_view
	var dialogue = battle.dialogue
	var overlays = battle.overlays
	var pause_menu = battle.pause_menu

	# 1) 손패 수동 배치·기본 상태
	check(hand_view is Control and not (hand_view is BoxContainer), "손패는 수동 배치 Control")
	check(battle.get("hand").size() == 6 and hand_view.views.size() == 6, "시작 손패 6장·카드 뷰 6장")
	# 화면 분리 컴포넌트와 고대비 오버레이
	check(hud != null and str(hud.get_script().resource_path).ends_with("battle_hud.gd"), "전투 UI 컴포넌트 분리: HUD")
	check(hand_view != null and str(hand_view.get_script().resource_path).ends_with("battle_hand_view.gd"), "전투 UI 컴포넌트 분리: 손패 뷰")
	check(dialogue != null and str(dialogue.get_script().resource_path).ends_with("battle_dialogue.gd"), "전투 UI 컴포넌트 분리: 대화")
	check(overlays != null and str(overlays.get_script().resource_path).ends_with("battle_overlays.gd") and pause_menu != null and str(pause_menu.get_script().resource_path).ends_with("battle_pause_menu.gd"), "전투 UI 컴포넌트 분리: 오버레이·일시정지")
	var hc_overlay = root.get_node_or_null("HighContrastOverlay")
	check(hc_overlay != null and not bool(hc_overlay.call("is_active")), "고대비 테마 기본 꺼짐")
	settings.set("high_contrast", true)
	settings.emit_signal("changed")
	check(bool(hc_overlay.call("is_active")), "고대비 테마 켜면 화면 오버레이 활성")
	settings.set("high_contrast", false)
	settings.emit_signal("changed")
	check(not bool(hc_overlay.call("is_active")), "고대비 테마 끄면 화면 오버레이 해제")
	check(not hud.end_turn_btn.disabled and not hud.hint_btn.disabled, "시작 시 턴 종료·힌트 버튼 활성")
	check(hand_view != null and hand_view.get_child_count() >= 6, "손패 자식 카드 존재")

	# 2) 힌트 뒤 카드 사용 → 피드백이 방패 합계로 즉시 갱신
	check(battle.request_hint() == true, "힌트 사용 성공")
	check(str(hud.feedback_label.text).begins_with("힌트:"), "힌트 문구 표시")
	var half_idx: int = (battle.get("hand") as Array).find("s_half")
	check(half_idx >= 0, "첫 손패에 1/2 카드 존재")
	check(battle.request_play_card(half_idx) == true, "카드 사용 성공")
	check(str(hud.feedback_label.text) == "방패 1/2", "카드 사용 후 피드백이 이전 힌트 대신 방패 합계로 갱신 (got %s)" % str(hud.feedback_label.text))
	check(hand_view.animating == true, "카드 사용 후 손패 슬라이드 재정렬 시작")
	check(hand_view.views.size() == (battle.get("hand") as Array).size(), "재정렬 중 카드 뷰 수 = 손패 수")

	# 3) 재정렬 중 클릭은 큐에 저장 → 이동이 끝난 뒤 자동 사용 (연속 클릭 빗나감 방지)
	var before_hand_size: int = (battle.get("hand") as Array).size()
	var views: Array = hand_view.views
	battle.call("_on_card_pressed", views[0])
	check(int(hand_view.queued_index) == 0 and (battle.get("hand") as Array).size() == before_hand_size, "재정렬 중 클릭은 즉시 처리하지 않고 큐에 저장")
	await create_timer(0.42).timeout
	check(not hand_view.animating, "0.175초 이동 뒤 큐 카드 사용·재정렬까지 종료")
	check((battle.get("hand") as Array).size() == before_hand_size - 1, "큐에 저장된 카드가 이동 후 정상 사용됨")
	check(int(battle.get("energy")) == 1, "두 장 사용 후 마력 1 (3 → 1)")
	check(int(battle.get("_selected_index")) >= 0 and int(battle.get("_selected_index")) < (battle.get("hand") as Array).size(), "선택 인덱스가 다음 카드로 자동 이동")

	# 4) 턴 종료 후 버튼 활성 (이전 치명 버그 회귀 검증)
	check(battle.request_end_turn() == true, "턴 종료 성공")
	check(battle.get("outcome") == "" and not bool(battle.get("_ending_turn")), "다음 턴 진행")
	check(not hud.end_turn_btn.disabled and not hud.hint_btn.disabled and not hud.restart_btn.disabled, "턴 1 종료 후 턴 종료·힌트·다시 도전 버튼 활성")
	check(hand_view.views.size() == (battle.get("hand") as Array).size(), "2턴 시작 손패 뷰 일치")
	await create_timer(0.2).timeout
	battle.call("_on_end_turn_pressed")
	check(int(battle.get("turn_number")) == 3 and not hud.end_turn_btn.disabled, "턴 종료 버튼 콜백으로 다음 턴 진행")
	await create_timer(0.2).timeout
	check(battle.request_hint() == true and not hud.hint_btn.disabled, "여러 턴 뒤에도 힌트 버튼 동작")

	# 5) 움직임 줄이기면 손패 즉시 이동 (슬라이드 잠금 없음)
	settings.reduced_motion = true
	battle.start_battle(1, 5, run_state.deck, run_state.floor_seed())
	await process_frame
	var idx_r: int = (battle.get("hand") as Array).find("s_half")
	check(battle.request_play_card(idx_r) == true, "움직임 줄이기에서 카드 사용")
	check(not hand_view.animating, "움직임 줄이기: 손패 즉시 재정렬")
	settings.reduced_motion = false

	# 6) 단계별 힌트: 1단계 넛지 → 2단계 전체 조합
	settings.hint_progressive = true
	battle.start_battle(1, 5, run_state.deck, run_state.floor_seed())
	await process_frame
	check(battle.request_hint() == true, "단계별 힌트 1단계 성공")
	check(str(hud.feedback_label.text).contains("1단계 힌트") and (battle.get("hinted_cards") as Array).size() == 1, "1단계: 카드 1장 넛지·메시지")
	check(int(battle.get("hints_used_battle")) == 1, "1단계 힌트 사용 횟수 1")
	check(battle.request_hint() == true, "단계별 힌트 2단계 성공")
	check(int(battle.get("hints_used_battle")) == 2 and not str(hud.feedback_label.text).contains("1단계"), "2단계: 전체 조합 표시")
	settings.hint_progressive = false

	# 7) 통분 과정 보기 설정 / 힌트 결과 보조 줄
	battle.start_battle(1, 5, run_state.deck, run_state.floor_seed())
	await process_frame
	var hand_cards: Array = [battle.card_db.get_card("s_half"), battle.card_db.get_card("s_third")]
	var res_56: Dictionary = BattleRules.find_exact_subsets(hand_cards, 3, Frac.simplify(5, 6))
	settings.show_steps = true
	battle.call("_show_hint_result", res_56, Frac.simplify(5, 6), false, hand_cards)
	check(str(hud.feedback_label.text).contains("3/6 + 2/6 = 5/6"), "통분 과정 보기 켬: 힌트에 통분 줄 표시")
	settings.show_steps = false
	battle.call("_show_hint_result", res_56, Frac.simplify(5, 6), false, hand_cards)
	check(not str(hud.feedback_label.text).contains("3/6 + 2/6"), "통분 과정 보기 끔: 통분 줄 생략")
	settings.show_steps = true

	# 8) 막을 수 없는 턴·최소 초과 힌트 문구 정확도
	var hand_none: Array = [battle.card_db.get_card("s_sixth")]
	var res_none: Dictionary = BattleRules.find_exact_subsets(hand_none, 3, Frac.simplify(5, 6))
	battle.call("_show_hint_result", res_none, Frac.simplify(5, 6), false, hand_none)
	check(str(hud.feedback_label.text).contains("최대 1/6") and str(hud.feedback_label.text).contains("2/3 부족"), "막을 수 없는 턴: 최대 방패·부족분 표시")
	check(str(hud.feedback_label.text).contains("하트 1개를 잃게"), "막을 수 없는 턴: 턴을 넘겨도 된다는 안내")
	var hand_over: Array = [battle.card_db.get_card("s_half"), battle.card_db.get_card("s_half"), battle.card_db.get_card("s_third")]
	var res_over: Dictionary = BattleRules.find_exact_subsets(hand_over, 3, Frac.simplify(3, 4))
	battle.call("_show_hint_result", res_over, Frac.simplify(3, 4), false, hand_over)
	check(str(hud.feedback_label.text).contains("최소 초과: 1/12") and str(hud.feedback_label.text).contains("다음 공격에 1/12가 더해져요"), "최소 초과 힌트: 흡수 경고 포함")

	# 9) 소담 클릭으로 마지막 설명 다시 보기 + 말풍선 클릭 닫기
	dialogue.set("last_speech_text", "첫 과잉 방어 설명 테스트")
	battle.call("_on_sodam_clicked")
	check(dialogue.speech_panel.visible and str(dialogue.speech_label.text) == "첫 과잉 방어 설명 테스트", "소담 클릭: 마지막 설명 말풍선 다시 표시")
	var click_ev := InputEventMouseButton.new()
	click_ev.button_index = MOUSE_BUTTON_LEFT
	click_ev.pressed = true
	dialogue._on_speech_gui_input(click_ev)
	check(not dialogue.speech_panel.visible, "말풍선 클릭: 닫기")

	# 10) 일시정지: 규칙 요약·현재 덱 보기
	battle.call("_open_pause")
	check(pause_menu.pause_layer.visible and bool(battle.get("_pause_open")), "일시정지 열림")
	battle.call("_show_pause_info", "rules")
	check(pause_menu.pause_info_layer.visible and str(pause_menu.pause_info_title.text) == "규칙 요약", "규칙 요약 패널")
	check(str(pause_menu.pause_info_text.text).contains("완벽 방어") and str(pause_menu.pause_info_text.text).contains("흡수"), "규칙 요약 내용")
	battle.call("_show_pause_info", "deck")
	check(str(pause_menu.pause_info_title.text) == "현재 덱 보기" and str(pause_menu.pause_info_text.text).contains("현재 덱") and str(pause_menu.pause_info_text.text).contains("평균 비용"), "현재 덱 보기 내용")
	battle.call("_hide_pause_info")
	battle.call("_close_pause")
	check(not pause_menu.pause_layer.visible and not bool(battle.get("_pause_open")), "일시정지 닫기")

	# 11) 보상 토스트
	battle.call("_show_toast", "덱에 추가! — 테스트 카드")
	check(overlays.toast_panel.visible and str(overlays.toast_label.text).contains("덱에 추가!"), "보상 토스트 표시")

	# 12) 승리 직후 오버레이 지연 표시(플로팅 텍스트 겹침 방지)
	run_state.start_new_run(20261217, "standard")
	battle.start_battle(1, run_state.hearts, run_state.deck, run_state.floor_seed())
	await process_frame
	battle.set("balance", 1)
	battle.set("shield", Frac.simplify(1, 2))
	battle.set("current_intent", Frac.simplify(1, 2))
	battle.set("played_plays", [{"base": Frac.simplify(1, 2), "multiplier": 1, "value": Frac.simplify(1, 2)}])
	check(battle.request_end_turn() == true and battle.get("outcome") == "victory", "승리 판정")
	check(not overlays.is_open(), "승리 직후 오버레이는 아직 열리지 않음(연출 대기)")
	await create_timer(0.78).timeout
	check(overlays.is_open() and str(overlays.overlay_title_text()).contains("층 클리어"), "연출 뒤 보상 오버레이 표시")
	check(battle.get("reward_offer").size() == 3, "보상 카드 3장 준비")

	# 13) 도전 모드: 하트 4·힌트 2회 제한·버튼 표시
	run_state.start_new_run(20261217, "challenge")
	battle.start_battle(1, run_state.hearts, run_state.deck, run_state.floor_seed())
	await process_frame
	check(int(battle.get("hearts")) == 4 and int(battle.get("max_hearts")) == 5, "도전 모드 전투: 시작 하트 4/최대 5")
	check(str(hud.mode_label.text).contains("도전"), "HUD 난이도 표시")
	check(str(hud.hint_btn.text) == "힌트 (H) 2/2", "도전 모드 힌트 버튼 2/2 표시")
	check(battle.request_hint() == true and int(run_state.hints_remaining) == 1 and str(hud.hint_btn.text) == "힌트 (H) 1/2", "힌트 1회 사용 → 1/2")
	check(battle.request_hint() == true and int(run_state.hints_remaining) == 0, "힌트 2회 사용 → 0/2")
	check(bool(hud.hint_btn.disabled) and str(hud.hint_btn.text) == "힌트 (H) 0/2", "힌트 소진 시 버튼 비활성·0/2")
	check(battle.request_hint() == false and str(hud.feedback_label.text).contains("힌트를 모두 썼어요"), "힌트 소진 후 요청 거부·안내")
	settings.tts_enabled = true
	feel.call("speak", "테스트 읽어 주기")
	settings.tts_enabled = false
	check(true, "읽어 주기 호출이 데스크톱에서 오류 없이 무동작")

	# 14) 보상으로 처음 얻은 오라/드로우 카드 → 다음 층 첫 턴 소담 안내
	run_state.start_new_run(20261217, "standard")
	run_state.set("pending_card_tip", "r_double")
	battle.reward_tip_delay = 0.05
	battle.start_battle(2, run_state.hearts, run_state.deck, run_state.floor_seed())
	await create_timer(0.18).timeout
	check(dialogue.speech_panel.visible and str(dialogue.speech_label.text).contains("통분의 지팡이"), "보상 첫 획득 오라 카드: 다음 층 첫 턴 소담 안내")
	check(str(run_state.pending_card_tip).is_empty(), "카드 설명 예약은 한 번 표시 후 비움")
	check(not dialogue.reward_tip_text(battle.card_db.get_card("r_twin_runes")).is_empty(), "쌍둥이 룬 드로우 카드 설명 문구")
	check(not dialogue.reward_tip_text(battle.card_db.get_card("r_triple")).contains("×2") and dialogue.reward_tip_text(battle.card_db.get_card("r_triple")).contains("×3"), "오라 배수별 설명(×3)")

	# 15) 로컬 학습·밸런스 통계 기록
	if balance_metrics != null:
		check(int(balance_metrics.data["runs"]["started"]) >= 1, "로컬 통계: 런 시작 기록")
		check(FileAccess.file_exists(TEST_METRICS), "로컬 통계 파일 저장")
	else:
		check(false, "BalanceMetrics 자동 로드 존재")

	# 정리
	battle.reward_tip_delay = 2.9
	battle.queue_free()
	await process_frame
	if save_game != null:
		save_game.call("reset_progress", false)
	if balance_metrics != null:
		balance_metrics.call("reset_metrics", false)
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(abs_save)
	if FileAccess.file_exists(TEST_METRICS):
		DirAccess.remove_absolute(abs_metrics)
	_finish()

func _finish() -> void:
	if _finished:
		return
	_finished = true
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
