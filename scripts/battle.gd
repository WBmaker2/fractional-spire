extends Control
## 전투 화면 — 규칙 연결 + 런 흐름(보상·재도전·결과·힌트) (Phase 3)
## Phase 4에서 Feel 연출을 입히고, Phase 5에서 설정·접근성을 다듬는다.

signal card_played(card: Dictionary, hand_index: int)
signal judgment_resolved(judgment: Dictionary)
signal player_turn_started(p_turn: int)
signal enemy_awakened(cycle: Dictionary)
signal battle_finished(p_outcome: String)
signal hint_shown(result: Dictionary)

const COL_BG := Color("171a35")
const COL_PANEL := Color("1c2040")
const COL_PANEL_BORDER := Color("3a4370")
const COL_CREAM := Color("fff4d6")
const COL_INK := Color("2a2340")
const COL_GOLD := Color("ffcf5c")
const COL_MINT := Color("7ef0c0")
const COL_ROSE := Color("ff7a9c")
const COL_MUTED := Color("9aa0c0")
const COL_DANGER := Color("ef6b6b")
const SCENE_BATTLE := "res://scenes/battle.tscn"
const SCENE_TITLE := "res://scenes/title.tscn"
const SETTINGS_SCENE := preload("res://scenes/settings.tscn")
const DIALOGUE_PATH := "res://dialogues/spire.dialogue"
const FALLBACK_LINES := {
	"floor1_start": "공격과 똑같은 합의 방패를 만들면 완벽 방어야!",
	"floor2_start": "1과 1/4은 5/4와 같아. 대분수도 통분하면 정확히 막을 수 있어!",
	"floor3_start": "탑의 마지막 수호자야. 이제 분모가 다른 대분수 공격이 와. 침착하게 맞춰 보자!",
	"first_over": "넘친 방패는 적이 흡수해서 다음 공격에 더해져! 방패 합이 공격과 딱 같아야 완벽 방어야.",
	"boss_awaken": "탑지기가 각성했어! 이제 분모를 6이나 3으로 맞춰 봐!",
	"victory": "탑의 균형을 되찾았어! 멋진 통분이었어!",
	"defeat": "괜찮아. 왜 어긋났는지 확인하고 이 층에 다시 도전해 보자!",
}

var card_db: CardDB
var enemy_db: EnemyDB
var tower_db: TowerDB

# --- 전투 상태 (공개: 테스트·MCP game_eval에서 읽음) ---
var floor_num: int = 1
var floor_def: Dictionary = {}
var enemy: Dictionary = {}
var balance: int = 0
var balance_max: int = 0
var hearts: int = 5
var max_hearts: int = 5
var energy: int = 3
var energy_per_turn: int = 3
var draw_per_turn: int = 6
var hand_limit: int = 10
var shield: Dictionary = {"num": 0, "den": 1}
var multiplier: int = 1
var hand: Array[String] = []
var draw_pile: Array[String] = []
var discard_pile: Array[String] = []
var phase_index: int = 0
var cycle_idx: int = 0
var absorbed: Dictionary = {"num": 0, "den": 1}
var current_intent_base: Dictionary = {}
var intent_absorbed_applied: Dictionary = {"num": 0, "den": 1}
var current_intent: Dictionary = {}
var played_plays: Array[Dictionary] = []
var turn_number: int = 0
var outcome: String = ""
var perfect_count: int = 0
var over_count: int = 0
var under_count: int = 0
var hints_used_battle: int = 0
var consecutive_fails: int = 0
var sum_keys_battle: Array[String] = []
var miss_log: Array[Dictionary] = []
var last_judgment: Dictionary = {}
var log_lines: Array[String] = []
var hinted_cards: Array[int] = []
var hinted_aura: int = -1
var battle_seed: int = -1
var hint_idle_seconds: float = 10.0
var hint_idle_timer: float = 0.0
var hint_auto_count: int = 0
var run_mode: bool = false
var reward_offer: Array[String] = []
var rng := RandomNumberGenerator.new()

var _busy: bool = false
var _ending_turn: bool = false
var _pending_fail_hint: bool = false
var _feedback_text: String = ""
var _feedback_color: Color = Color("ffcf5c")
var _reward_choice_pending: bool = false
var _overlay_primary_action: Callable = Callable()

# --- UI 노드 ---
var _floor_label: Label
var _hearts_label: Label
var _energy_label: Label
var _piles_label: Label
var _enemy_view: EnemyView
var _shield_label: Label
var _aura_label: Label
var _feedback_label: Label
var _mode_label: Label
var _hand_box: Control
var _hand_views: Array[CardView] = []
var _hand_uids: Array[int] = []
var _next_hand_uid: int = 1
var _hand_animating: bool = false
var _hand_lock_until: int = 0
var _queued_card_index: int = -1
var _progressive_hint_shown: bool = false
var _phase2_seen_keys: Dictionary = {}
var _phase2_pending_key: String = ""
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _end_turn_btn: Button
var _hint_btn: Button
var _restart_btn: Button
var _log_labels: Array[Label] = []
var _banner: PanelContainer
var _banner_title: Label
var _banner_line: Label
var _banner_tween: Tween
var _overlay: Control
var _overlay_card: PanelContainer
var _overlay_box: VBoxContainer
var _overlay_title: Label
var _overlay_detail: Label
var _camera: Camera2D
var _backdrop: BattleBackdrop
var _magic_circle: MagicCircle
var _sodam: Sodam
# --- Phase 5: 일시정지·설정·대화·키보드 선택 ---
var _settings_panel: Control
var _pause_layer: Control
var _pause_summary: Label
var _pause_resume_btn: Button
var _pause_open: bool = false
var _pause_info_layer: Control
var _pause_info_title: Label
var _pause_info_text: RichTextLabel
var _pause_info_back_btn: Button
var _selected_index: int = 0
var _speech_panel: PanelContainer
var _speech_label: Label
var _speech_tween: Tween
var _speech_type_tween: Tween
var _banner_type_tween: Tween
var _speech_token: int = 0
var _banner_type_token: int = 0
var _dialogue_resource: Resource
var _last_speech_cue: String = ""
var _last_speech_text: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	card_db = CardDB.load_from_file()
	enemy_db = EnemyDB.load_from_file()
	tower_db = TowerDB.load_from_file()
	if not card_db.load_ok or not enemy_db.load_ok or not tower_db.load_ok:
		push_error("Battle: 콘텐츠 데이터를 불러오지 못했습니다")
		return
	max_hearts = tower_db.max_hearts()
	energy_per_turn = tower_db.energy_per_turn()
	draw_per_turn = tower_db.draw_per_turn()
	hand_limit = tower_db.hand_limit()
	hint_idle_seconds = tower_db.hint_idle_seconds()
	_build_ui()
	_build_overlay()
	_build_pause_layer()
	_settings_panel = SETTINGS_SCENE.instantiate()
	_settings_panel.name = "SettingsPanel"
	add_child(_settings_panel)
	enemy_awakened.connect(_on_enemy_awakened)
	# 런 상태와 연결 (타이틀을 거치지 않고 이 씬을 바로 실행해도 시작 덱으로 런을 만든다)
	RunState.card_db = card_db
	RunState.enemy_db = enemy_db
	RunState.tower_db = tower_db
	RunState.max_hearts = max_hearts
	run_mode = true
	RunState.ensure_run()
	start_battle(RunState.floor_num, RunState.hearts, RunState.deck, RunState.floor_seed())
	_show_floor_banner()
	SettingsData.apply_text_scale(self)
	Feel.wire_buttons(self)
	if _sodam != null:
		_sodam.set_base_state("worry" if hearts <= 1 else "think")
		_sodam.clicked.connect(_on_sodam_clicked)
	_speech_panel.gui_input.connect(_on_speech_gui_input)

func _process(delta: float) -> void:
	if _hand_animating and Time.get_ticks_msec() >= _hand_lock_until:
		_hand_animating = false
		var queued: int = _queued_card_index
		_queued_card_index = -1
		if queued >= 0 and outcome == "" and not _pause_open and _overlay != null and not _overlay.visible:
			request_play_card(queued)
	if outcome != "" or _busy or _ending_turn or _pause_open:
		return
	if _overlay != null and _overlay.visible:
		return
	if _settings_panel != null and _settings_panel.visible:
		return
	if turn_number <= 0 or hand.is_empty():
		return
	# 도전 모드는 자동 힌트가 없고, 힌트를 모두 쓰면 자동 힌트를 멈춘다
	if run_mode and has_node("/root/RunState") and RunState.is_challenge():
		return
	if run_mode and has_node("/root/RunState") and RunState.hints_remaining == 0:
		return
	# 10초 idle 힌트 — 마우스 hover/이동은 이 타이머를 건드리지 않는다
	hint_idle_timer += delta
	if hint_idle_timer >= hint_idle_seconds:
		hint_idle_timer = 0.0
		hint_auto_count += 1
		request_hint(false, true)

# ============================================================================
# 전투 시작·턴 진행
# ============================================================================

## 새 전투 시작. p_hearts < 0이면 기본 하트, p_deck이 비면 시작 덱.
func start_battle(p_floor: int = 1, p_hearts: int = -1, p_deck: Array = [], p_seed: int = -1) -> void:
	outcome = ""
	_busy = false
	_ending_turn = false
	_pending_fail_hint = false
	_reward_choice_pending = false
	floor_num = clampi(p_floor, 1, tower_db.floor_count())
	floor_def = tower_db.floor_def(floor_num)
	var enemy_id: String = str(floor_def.get("enemy", ""))
	enemy = enemy_db.get_enemy(enemy_id) if not enemy_id.is_empty() else {}
	if enemy.is_empty():
		enemy = enemy_db.get_enemy_for_floor(floor_num)
	if enemy.is_empty():
		push_error("Battle: %d층 적을 찾을 수 없습니다" % floor_num)
		return
	SaveGame.mark_seen_intro(str(enemy.get("id", "")))
	balance_max = int(enemy.get("balance_max", 1))
	balance = balance_max
	if run_mode and has_node("/root/RunState") and RunState.active:
		max_hearts = maxi(tower_db.max_hearts(), RunState.max_hearts)
	else:
		max_hearts = tower_db.max_hearts()
	hearts = (RunState.hearts if run_mode and has_node("/root/RunState") and RunState.active else tower_db.starting_hearts()) if p_hearts < 0 else clampi(p_hearts, 1, max_hearts)
	energy = energy_per_turn
	shield = Frac.zero()
	multiplier = 1
	absorbed = Frac.zero()
	phase_index = EnemyDB.cycle_index_for_balance(enemy, balance)
	cycle_idx = 0
	turn_number = 1
	perfect_count = 0
	over_count = 0
	under_count = 0
	hints_used_battle = 0
	consecutive_fails = 0
	sum_keys_battle.clear()
	miss_log.clear()
	last_judgment = {}
	log_lines.clear()
	hinted_cards.clear()
	hinted_aura = -1
	hint_idle_timer = 0.0
	reward_offer.clear()
	_feedback_text = ""
	_feedback_color = COL_GOLD
	played_plays.clear()
	_progressive_hint_shown = false
	_phase2_seen_keys.clear()
	_phase2_pending_key = ""
	_last_speech_text = ""
	_last_speech_cue = ""
	_hand_animating = false
	_queued_card_index = -1
	battle_seed = p_seed if p_seed >= 0 else tower_db.default_seed() + floor_num * 1000
	rng.seed = battle_seed

	var deck_ids: Array = p_deck.duplicate() if not p_deck.is_empty() else card_db.starter_ids()
	hand.clear()
	_hand_uids.clear()
	for old_view in _hand_views:
		if old_view != null and is_instance_valid(old_view):
			old_view.queue_free()
	_hand_views.clear()
	_next_hand_uid = 1
	var pool: Array = deck_ids.duplicate()
	var forced: Array[String] = tower_db.first_hand(floor_num)
	if not forced.is_empty():
		for fid in forced:
			var pos: int = pool.find(fid)
			if pos >= 0:
				hand.append(fid)
				_hand_uids.append(_next_hand_uid)
				_next_hand_uid += 1
				pool.remove_at(pos)
	draw_pile.clear()
	for cid in pool:
		draw_pile.append(str(cid))
	_shuffle_ids(draw_pile)
	discard_pile.clear()
	if hand.size() < draw_per_turn:
		_draw_cards(draw_per_turn - hand.size())
	_log("%s 등장! 균형 %d" % [str(enemy.get("name", "")), balance])
	if _overlay != null:
		_overlay.visible = false
	if _pause_layer != null:
		_pause_layer.visible = false
	if _speech_panel != null:
		_speech_panel.visible = false
	if _toast_panel != null:
		_toast_panel.visible = false
	_pause_open = false
	if _pause_info_layer != null:
		_pause_info_layer.visible = false
	_selected_index = 0
	_overlay_primary_action = Callable()
	_start_player_turn(true)
	_refresh_all(false)

func _start_player_turn(is_first: bool) -> void:
	shield = Frac.zero()
	energy = energy_per_turn
	multiplier = 1
	played_plays.clear()
	hinted_cards.clear()
	hinted_aura = -1
	hint_idle_timer = 0.0
	_progressive_hint_shown = false
	_selected_index = 0
	if not is_first:
		_draw_cards(draw_per_turn)
	var base: Dictionary = EnemyDB.intent_at(enemy, balance, cycle_idx)
	var absorbed_before: Dictionary = absorbed.duplicate()
	absorbed = Frac.zero()
	current_intent_base = base
	intent_absorbed_applied = absorbed_before
	current_intent = BattleRules.next_intent(base, absorbed_before)
	# 보스 각성(2페) 의도가 처음 나오면 그 첫 시도 결과를 전이 지표로 기록할 준비
	_phase2_pending_key = ""
	if run_mode and has_node("/root/RunState") and EnemyDB.is_awakened_cycle(enemy, balance):
		var pkey: String = Frac.key(int(base.get("num", 0)), int(base.get("den", 1)))
		if not _phase2_seen_keys.has(pkey):
			_phase2_seen_keys[pkey] = true
			_phase2_pending_key = pkey
	if _sodam != null:
		_sodam.set_base_state("worry" if hearts <= 1 else "think")
	emit_signal("player_turn_started", turn_number)

func _draw_cards(count: int) -> Array[String]:
	var drawn: Array[String] = []
	for i in range(count):
		if hand.size() >= hand_limit:
			break
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			draw_pile.append_array(discard_pile)
			discard_pile.clear()
			_shuffle_ids(draw_pile)
		if draw_pile.is_empty():
			break
		var cid: String = draw_pile.pop_back()
		hand.append(cid)
		_hand_uids.append(_next_hand_uid)
		_next_hand_uid += 1
		drawn.append(cid)
	return drawn

func _shuffle_ids(arr: Array[String]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

## 손패에서 카드 1장 사용. 성공하면 true.
func request_play_card(hand_index: int) -> bool:
	if outcome != "" or _busy or _ending_turn or _overlay.visible or _pause_open:
		return false
	if hand_index < 0 or hand_index >= hand.size():
		return false
	var card_id: String = hand[hand_index]
	var card_data: Dictionary = card_db.get_card(card_id)
	if card_data.is_empty():
		return false
	if int(card_data.get("cost", 0)) > energy:
		_set_feedback("마력이 부족해요!", COL_DANGER)
		Feel.card_refused(Vector2(640, 336))
		if _sodam != null:
			_sodam.react("worry", 0.6)
		return false
	var ghost_rect: Rect2 = _hand_card_rect(hand_index)
	var state: Dictionary = {"shield": shield, "multiplier": multiplier, "energy": energy, "draw_pending": 0}
	var res: Dictionary = BattleRules.apply_card(state, card_data)
	if res.has("error"):
		_set_feedback("지금은 낼 수 없어요", COL_DANGER)
		Feel.card_refused(Vector2(640, 336))
		return false
	var kind: String = str(card_data.get("kind", ""))
	var before_mult: int = multiplier
	hand.remove_at(hand_index)
	if hand_index >= 0 and hand_index < _hand_uids.size():
		_hand_uids.remove_at(hand_index)
	energy = int(res.get("energy", energy))
	var drawn_now: Array[String] = []
	if kind == "shield":
		var base_frac := Frac.simplify(int(card_data.get("num", 0)), int(card_data.get("den", 1)))
		var value_frac := Frac.mul(int(card_data.get("num", 0)), int(card_data.get("den", 1)), before_mult)
		played_plays.append({"base": base_frac, "multiplier": before_mult, "value": value_frac})
		var new_shield: Dictionary = res.get("shield", shield)
		shield = new_shield.duplicate()
		multiplier = 1
		Feel.card_shield_cast(Vector2(640, 336), "방패 %s" % Frac.text_f(shield), before_mult > 1)
		# 이전 힌트 문구가 남아 있지 않도록 지금 만든 방패 합계로 바꾼다
		_set_feedback("방패 %s" % Frac.text_f(shield), COL_MINT)
		if _magic_circle != null:
			_magic_circle.pulse(0.8)
		if _sodam != null:
			_sodam.react("cast", 0.45)
	elif kind == "aura":
		multiplier = int(res.get("multiplier", 1))
		Feel.card_aura_cast(Vector2(640, 336), multiplier)
		if _magic_circle != null:
			_magic_circle.pulse(0.55)
		if _sodam != null:
			_sodam.react("cast", 0.45)
	elif kind == "draw":
		var pending: int = int(res.get("draw_pending", 0))
		drawn_now = _draw_cards(pending)
		Feel.card_draw(Vector2(640, 520), drawn_now.size())
		if _sodam != null:
			_sodam.react("cast", 0.4)
	discard_pile.append(card_id)
	# 카드를 낸 뒤 선택 테두리를 다음 카드로 자동 이동
	_selected_index = clampi(hand_index, 0, maxi(0, hand.size() - 1)) if not hand.is_empty() else 0
	_progressive_hint_shown = false
	_fly_card_ghost(ghost_rect, card_data, kind)
	hinted_cards.clear()
	hinted_aura = -1
	hint_idle_timer = 0.0
	_clear_feedback_if_error()
	if kind == "aura":
		_set_feedback("다음 수호 카드를 ×%d로 발동!" % multiplier, COL_GOLD)
	elif kind == "draw" and not drawn_now.is_empty():
		_set_feedback("카드 %d장을 뽑았어요" % drawn_now.size(), COL_MINT)
	_refresh_all()
	emit_signal("card_played", card_data, hand_index)
	return true

## 손패 카드의 화면 사각형 (카드 날아가는 연출용)
func _hand_card_rect(hand_index: int) -> Rect2:
	if hand_index < 0 or hand_index >= _hand_views.size():
		return Rect2()
	var view: Control = _hand_views[hand_index]
	if view == null or not is_instance_valid(view):
		return Rect2()
	return Rect2(view.global_position - global_position, view.size)

## 사용한 카드가 방패 마법진으로 날아가는 연출 (상태·손패는 이미 갱신된 뒤)
func _fly_card_ghost(rect: Rect2, card_data: Dictionary, kind: String) -> void:
	if not Feel.effects_on() or rect.size.x <= 1.0:
		return
	var ghost := CardView.new()
	ghost.name = "FlyingCard"
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.z_index = 30
	ghost.position = rect.position
	ghost.size = rect.size
	ghost.pivot_offset = rect.size * 0.5
	add_child(ghost)
	ghost.setup(card_data, -1, true)
	var target_pos: Vector2 = Vector2(640.0 - rect.size.x * 0.2, 336.0 - rect.size.y * 0.2)
	var target_scale: float = 0.40 if kind == "shield" else (0.55 if kind == "aura" else 0.72)
	var tilt: float = -0.18 if kind == "shield" else 0.14
	var t := ghost.create_tween()
	t.set_parallel(true)
	t.tween_property(ghost, "position", target_pos, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(ghost, "scale", Vector2(target_scale, target_scale), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(ghost, "rotation", tilt, 0.24)
	t.tween_property(ghost, "modulate:a", 0.0, 0.24).set_delay(0.06)
	t.chain().tween_callback(ghost.queue_free)

## 턴 종료 → 방어 판정 → 다음 턴(또는 승리/패배·보상·결과). 성공하면 true.
func request_end_turn() -> bool:
	if outcome != "" or _busy or _ending_turn or _overlay.visible or _pause_open:
		return false
	if hand.is_empty() and played_plays.is_empty():
		# 빈 손으로 턴 종료도 허용 (0 방패)
		pass
	_ending_turn = true
	var defense: Dictionary = BattleRules.resolve_defense(shield, current_intent)
	var result: String = str(defense.get("result", "under"))
	var diff: Dictionary = defense.get("diff", Frac.zero())
	var formula: String = BattleRules.build_formula(played_plays)
	var judgment: Dictionary = {
		"result": result,
		"diff": diff.duplicate(),
		"absorb": (defense.get("absorb", Frac.zero()) as Dictionary).duplicate(),
		"shield": shield.duplicate(),
		"intent": current_intent.duplicate(),
		"formula": formula,
		"turn": turn_number,
		"plays": played_plays.duplicate(true),
	}
	var text := ""
	match result:
		"perfect":
			perfect_count += 1
			consecutive_fails = 0
			balance = maxi(0, balance - 1)
			absorbed = Frac.zero()
			text = "완벽 방어! %s" % formula
			var perfect_step: String = BattleRules.conversion_line(played_plays) if SettingsData.show_steps else ""
			var perfect_feedback: String = text if perfect_step.is_empty() else "%s\n%s" % [text, perfect_step]
			_set_feedback(perfect_feedback, COL_GOLD)
			_log(text)
			Feel.speak(perfect_feedback)
			var sum_key: String = BattleRules.build_sum_key(played_plays)
			if not sum_key.is_empty():
				if not sum_keys_battle.has(sum_key):
					sum_keys_battle.append(sum_key)
				SaveGame.discover_sum(sum_key)
			if _enemy_view != null:
				_enemy_view.react("perfect")
			if _magic_circle != null:
				_magic_circle.pulse(1.25)
			if _sodam != null:
				_sodam.react("cheer", 1.0)
			Feel.perfect_guard(_camera, Vector2(640, 168), Vector2(640, 336), formula)
		"over":
			over_count += 1
			var absorb_frac: Dictionary = defense.get("absorb", Frac.zero())
			absorbed = absorb_frac.duplicate()
			text = "%s 초과 → 다음 공격에 흡수" % Frac.text_f(diff)
			var over_gap: String = BattleRules.explain_gap(shield, current_intent, SettingsData.show_steps)
			var over_feedback: String = text if over_gap.is_empty() else "%s\n%s" % [text, over_gap]
			_set_feedback(over_feedback, COL_ROSE)
			_log(text)
			Feel.speak(over_feedback)
			miss_log.append({"result": "over", "intent": current_intent.duplicate(), "shield": shield.duplicate(), "diff": diff.duplicate()})
			if run_mode and not RunState.first_over_seen:
				RunState.first_over_seen = true
				_show_speech("first_over", 3.8)
			if _magic_circle != null:
				_magic_circle.pulse(0.35)
			if _sodam != null:
				_sodam.react("worry", 0.85)
			Feel.over_defend(_camera, Vector2(640, 300), "%s 초과 → 흡수" % Frac.text_f(diff))
		_:
			under_count += 1
			consecutive_fails += 1
			hearts = maxi(0, hearts - 1)
			absorbed = Frac.zero()
			text = "%s 부족! (공격 %s vs 방패 %s)" % [Frac.text_f(diff), Frac.text_f(current_intent), Frac.text_f(shield)]
			var under_gap: String = BattleRules.explain_gap(shield, current_intent, SettingsData.show_steps)
			var under_feedback: String = text if under_gap.is_empty() else "%s\n%s" % [text, under_gap]
			_set_feedback(under_feedback, COL_DANGER)
			_log(text)
			Feel.speak(under_feedback)
			miss_log.append({"result": "under", "intent": current_intent.duplicate(), "shield": shield.duplicate(), "diff": diff.duplicate()})
			if consecutive_fails >= 2 and consecutive_fails % 2 == 0:
				_pending_fail_hint = true
			if _sodam != null:
				_sodam.react("worry", 0.95)
			Feel.fail_defend(_camera, Vector2(640, 300), "%s 부족!" % Frac.text_f(diff))
			if _hearts_label != null:
				Feel.flash(_hearts_label, Color(2.6, 0.75, 0.75, 1.0))
	judgment["text"] = text
	judgment["balance_after"] = balance
	judgment["hearts_after"] = hearts
	last_judgment = judgment.duplicate(true)
	_clear_hint_marks()
	hint_idle_timer = 0.0
	_progressive_hint_shown = false
	# 보스 2페 의도 첫 등장 시 첫 시도 결과 기록
	if not _phase2_pending_key.is_empty():
		if run_mode and has_node("/root/RunState"):
			RunState.record_phase2_attempt(result == "perfect")
		_phase2_pending_key = ""

	if balance <= 0:
		outcome = "victory"
		if _enemy_view != null:
			_enemy_view.react("defeat")
		if _sodam != null:
			_sodam.react("cheer", 2.2)
		Feel.victory(_camera, Vector2(640, 330))
		_ending_turn = false
		_refresh_all()
		emit_signal("judgment_resolved", judgment)
		_handle_victory()
		return true
	if hearts <= 0:
		outcome = "defeat"
		if _enemy_view != null:
			_enemy_view.react("defeat")
		Feel.defeat(_camera)
		_ending_turn = false
		_refresh_all()
		emit_signal("judgment_resolved", judgment)
		_handle_defeat()
		return true

	# 다음 턴 준비: 남은 손패 버리기, 사이클/페이즈 진행
	for cid in hand:
		discard_pile.append(String(cid))
	hand.clear()
	_hand_uids.clear()
	var new_phase: int = EnemyDB.cycle_index_for_balance(enemy, balance)
	if new_phase != phase_index and new_phase >= 0:
		phase_index = new_phase
		cycle_idx = 0
		var cyc: Dictionary = EnemyDB.cycle_for_balance(enemy, balance)
		if bool(cyc.get("is_awakened", false)):
			emit_signal("enemy_awakened", cyc)
	else:
		cycle_idx += 1
	turn_number += 1
	_start_player_turn(false)
	# 버튼 활성 상태를 갱신하기 전에 턴 종료 처리가 끝났음을 표시한다
	# (순서가 바뀌면 턴 종료·힌트·다시 도전 버튼이 비활성으로 남는다)
	_ending_turn = false
	_refresh_all()
	emit_signal("judgment_resolved", judgment)
	if _pending_fail_hint:
		_pending_fail_hint = false
		request_hint(true, false)
	return true

# ============================================================================
# 힌트
# ============================================================================

## 힌트 표시. explain=true면 연속 실패 뒤 소담 설명 톤, auto=true면 10초 idle 자동 힌트.
## 설정 hint_progressive면 같은 턴 첫 힌트는 1단계 넛지(카드 1장), 두 번째 힌트는 전체 조합을 보여 준다.
func request_hint(explain: bool = false, auto: bool = false) -> bool:
	if outcome != "" or _busy or _ending_turn or _overlay.visible or _pause_open:
		return false
	hint_idle_timer = 0.0
	var need: Dictionary = Frac.sub_f(current_intent, shield)
	if int(need.get("num", 0)) <= 0:
		_set_feedback("이미 방어 준비가 끝났어요! 턴을 종료하세요.", COL_MINT)
		return false
	if run_mode and has_node("/root/RunState") and RunState.hint_limit() >= 0 and int(RunState.hints_remaining) <= 0:
		_set_feedback("힌트를 모두 썼어요 (도전 모드 2회). 이제 직접 조합해 봐!", COL_DANGER)
		return false
	var hand_cards: Array = []
	for cid in hand:
		hand_cards.append(card_db.get_card(String(cid)))
	var res: Dictionary = BattleRules.find_exact_subsets(hand_cards, energy, need)
	if run_mode and has_node("/root/RunState"):
		if not RunState.use_hint():
			_set_feedback("힌트를 모두 썼어요 (도전 모드 2회). 이제 직접 조합해 봐!", COL_DANGER)
			return false
	hints_used_battle += 1
	var status: String = str(res.get("status", "none"))
	var progressive_first: bool = SettingsData.hint_progressive and not explain and not _progressive_hint_shown and status != "none"
	if progressive_first:
		_progressive_hint_shown = true
		_show_progressive_nudge(res, hand_cards)
		_refresh_buttons()
		var nudge_event: Dictionary = res.duplicate(true)
		nudge_event["stage"] = 1
		emit_signal("hint_shown", nudge_event)
		return true
	_progressive_hint_shown = true
	_show_hint_result(res, need, explain, hand_cards)
	_refresh_buttons()
	if auto:
		pass
	emit_signal("hint_shown", res)
	return true

func _show_progressive_nudge(res: Dictionary, hand_cards: Array) -> void:
	_clear_hint_marks()
	var cards_idx: Array = res.get("cards", [])
	if cards_idx.is_empty():
		return
	var best_idx: int = int(cards_idx[0])
	var best_val := Frac.zero()
	for raw_idx in cards_idx:
		var idx: int = int(raw_idx)
		if idx < 0 or idx >= hand_cards.size():
			continue
		var c: Dictionary = hand_cards[idx]
		var v := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
		if Frac.cmp_f(v, best_val) > 0:
			best_val = v
			best_idx = idx
	hinted_cards.append(best_idx)
	hinted_aura = -1
	var base := Frac.simplify(int((hand_cards[best_idx] as Dictionary).get("num", 0)), int((hand_cards[best_idx] as Dictionary).get("den", 1)))
	var text: String = "1단계 힌트: %s 카드부터 살펴봐. 분모를 같게 맞출 수 있을까?\n한 번 더 누르면 전체 조합을 보여 줄게." % Frac.text_f(base)
	_set_feedback(text, COL_GOLD)
	Feel.hint_ping(Vector2(640, 336))
	Feel.speak(text)
	if _sodam != null:
		_sodam.react("think", 0.8)
	_refresh_hand(false)

func _show_hint_result(res: Dictionary, need: Dictionary, explain: bool = false, hand_cards: Array = []) -> void:
	_clear_hint_marks()
	var prefix: String = "" if explain else "힌트: "
	var status: String = str(res.get("status", "none"))
	if status == "exact":
		for idx in (res.get("cards", []) as Array):
			hinted_cards.append(int(idx))
		hinted_aura = int(res.get("aura", -1))
		var text: String = _formula_from_result(hand_cards, res)
		if not Frac.eq_f(need, current_intent):
			text += " (남은 필요량: %s)" % Frac.text_f(need)
		if SettingsData.show_steps:
			var step: String = BattleRules.conversion_line(_plays_from_result(hand_cards, res))
			if not step.is_empty():
				text += "\n" + step
		_set_feedback(prefix + text, COL_GOLD)
		Feel.speak(prefix + text)
		Feel.hint_ping(Vector2(640, 336))
		if _sodam != null:
			_sodam.react("think", 0.8)
	elif status == "min_over":
		for idx in (res.get("cards", []) as Array):
			hinted_cards.append(int(idx))
		hinted_aura = int(res.get("aura", -1))
		var total: Dictionary = res.get("total", Frac.zero())
		var excess: Dictionary = res.get("excess", Frac.zero())
		var full: String = prefix + "정확히 막을 수 없어요 — 최소 초과: %s (%s)" % [Frac.text_f(excess), Frac.text_f(total)]
		full += "\n지금 내면 다음 공격에 %s가 더해져요." % Frac.text_f(excess)
		if SettingsData.show_steps:
			var step2: String = BattleRules.conversion_line(_plays_from_result(hand_cards, res))
			if not step2.is_empty():
				full += "\n" + step2
		_set_feedback(full, COL_ROSE)
		Feel.speak(full)
		Feel.hint_ping(Vector2(640, 336))
		if _sodam != null:
			_sodam.react("worry", 0.85)
	else:
		var max_res: Dictionary = BattleRules.max_shield(hand_cards, energy)
		var max_total: Dictionary = max_res.get("total", Frac.zero())
		var short: Dictionary = BattleRules.shortfall(max_total, need)
		var max_text: String = Frac.text_f(max_total) if int(max_total.get("num", 0)) > 0 else "0"
		var full_none: String = prefix + "이번 손패로는 막을 수 없어요 (최대 %s, %s 부족)." % [max_text, Frac.text_f(short)]
		full_none += "\n이번 턴은 하트 1개를 잃게 되니 턴을 넘겨도 괜찮아요."
		_set_feedback(full_none, COL_DANGER)
		Feel.speak(full_none)
		Feel.sfx(&"notification", -8.0)
		if _sodam != null:
			_sodam.react("worry", 1.0)
	_refresh_hand(false)

## 힌트 결과의 카드·오라로 실제 더한 값 목록(plays)을 만든다 (통분 과정 줄용).
func _plays_from_result(hand_cards: Array, res: Dictionary) -> Array:
	var out: Array = []
	var cards_idx: Array = (res.get("cards", []) as Array).duplicate()
	var aura: int = int(res.get("aura", -1))
	if cards_idx.is_empty():
		return out
	var max_idx: int = -1
	var max_val := Frac.zero()
	for raw_idx in cards_idx:
		var idx: int = int(raw_idx)
		if idx < 0 or idx >= hand_cards.size():
			continue
		var c: Dictionary = hand_cards[idx]
		var v := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
		if max_idx < 0 or Frac.cmp_f(v, max_val) > 0:
			max_val = v
			max_idx = idx
	cards_idx.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ca: Dictionary = hand_cards[int(a)]
		var cb: Dictionary = hand_cards[int(b)]
		var va := Frac.simplify(int(ca.get("num", 0)), int(ca.get("den", 1)))
		var vb := Frac.simplify(int(cb.get("num", 0)), int(cb.get("den", 1)))
		return Frac.cmp_f(va, vb) > 0)
	for raw_idx in cards_idx:
		var idx: int = int(raw_idx)
		if idx < 0 or idx >= hand_cards.size():
			continue
		var c: Dictionary = hand_cards[idx]
		var base := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
		var mult: int = 1
		if aura >= 0 and aura < hand_cards.size() and idx == max_idx:
			var ac: Dictionary = hand_cards[aura]
			mult = maxi(2, int(ac.get("next_shield_multiplier", 2)))
		out.append({"base": base, "multiplier": mult, "value": Frac.mul_f(base, mult)})
	return out

## 조합 결과를 "1/2 × 2 + 1/4 = 1과 1/4" 형태 문자열로 (오라는 가장 큰 수호 카드에 적용)
func _formula_from_result(hand_cards: Array, res: Dictionary) -> String:
	var cards_idx: Array = res.get("cards", [])
	var aura: int = int(res.get("aura", -1))
	if cards_idx.is_empty():
		return "0"
	var max_idx: int = -1
	var max_val := Frac.zero()
	for raw_idx in cards_idx:
		var idx: int = int(raw_idx)
		if idx < 0 or idx >= hand_cards.size():
			continue
		var c: Dictionary = hand_cards[idx]
		var v := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
		if max_idx < 0 or Frac.cmp_f(v, max_val) > 0:
			max_val = v
			max_idx = idx
	# 큰 값부터 보여 주어 "1 + 1/4", "1/2 + 1/3"처럼 읽기 쉽게
	var sorted_idx: Array = cards_idx.duplicate()
	sorted_idx.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ca: Dictionary = hand_cards[int(a)]
		var cb: Dictionary = hand_cards[int(b)]
		var va := Frac.simplify(int(ca.get("num", 0)), int(ca.get("den", 1)))
		var vb := Frac.simplify(int(cb.get("num", 0)), int(cb.get("den", 1)))
		return Frac.cmp_f(va, vb) > 0)
	var parts: PackedStringArray = PackedStringArray()
	for raw_idx in sorted_idx:
		var idx: int = int(raw_idx)
		if idx < 0 or idx >= hand_cards.size():
			continue
		var c: Dictionary = hand_cards[idx]
		var base := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
		var mult: int = 1
		if aura >= 0 and aura < hand_cards.size() and idx == max_idx:
			var ac: Dictionary = hand_cards[aura]
			mult = maxi(2, int(ac.get("next_shield_multiplier", 2)))
		if mult > 1:
			parts.append("%s × %d" % [Frac.text_f(base), mult])
		else:
			parts.append(Frac.text_f(base))
	var total_text: String = Frac.text_f(res.get("total", Frac.zero()))
	return "%s = %s" % [" + ".join(parts), total_text]

func _clear_hint_marks() -> void:
	hinted_cards.clear()
	hinted_aura = -1

# ============================================================================
# 승리·패배·보상·결과 (런 흐름)
# ============================================================================

func _handle_victory() -> void:
	emit_signal("battle_finished", "victory")
	if not run_mode or not has_node("/root/RunState"):
		_show_simple_end_overlay("victory")
		return
	var res: Dictionary = RunState.on_floor_cleared(floor_num, hearts, turn_number, perfect_count, over_count, under_count, hints_used_battle, sum_keys_battle)
	hearts = int(res.get("hearts", hearts))
	_refresh_hud()
	# 마지막 일격의 완벽 방어 연출을 잠깐 보여 준 뒤 플로팅 텍스트를 지우고 오버레이를 연다
	await get_tree().create_timer(0.15 if SettingsData.reduced_motion else 0.62).timeout
	if not is_inside_tree():
		return
	Feel.clear_pops()
	if bool(res.get("final", false)):
		_show_final_result_overlay(RunState.record_final_clear())
	else:
		_show_reward_overlay(res)

func _handle_defeat() -> void:
	emit_signal("battle_finished", "defeat")
	if not run_mode or not has_node("/root/RunState"):
		_show_simple_end_overlay("defeat")
		return
	var summary := _build_defeat_summary()
	RunState.on_floor_failed(summary)
	await get_tree().create_timer(0.15 if SettingsData.reduced_motion else 0.55).timeout
	if not is_inside_tree():
		return
	Feel.clear_pops()
	_show_defeat_overlay(summary)

func _build_defeat_summary() -> Dictionary:
	var summary: Dictionary = {
		"floor": floor_num,
		"perfect": perfect_count,
		"over": over_count,
		"under": under_count,
		"hints_used": hints_used_battle,
		"turns": turn_number,
		"most_missed": "",
		"most_missed_gap": "",
		"hint_example": "",
		"miss_type": "",
	}
	if not miss_log.is_empty():
		var counts: Dictionary = {}
		var first_by_key: Dictionary = {}
		for raw in miss_log:
			var m: Dictionary = raw
			var it: Dictionary = m.get("intent", Frac.zero())
			var sh: Dictionary = m.get("shield", Frac.zero())
			var key: String = "%s|%s|%s" % [str(m.get("result", "")), Frac.key(int(it.get("num", 0)), int(it.get("den", 1))), Frac.key(int(sh.get("num", 0)), int(sh.get("den", 1)))]
			counts[key] = int(counts.get(key, 0)) + 1
			if not first_by_key.has(key):
				first_by_key[key] = m
		var best_key := ""
		var best_count := 0
		for key in counts.keys():
			if int(counts[key]) > best_count:
				best_count = int(counts[key])
				best_key = str(key)
		var top: Dictionary = first_by_key[best_key]
		var it2: Dictionary = top.get("intent", Frac.zero())
		var sh2: Dictionary = top.get("shield", Frac.zero())
		var df2: Dictionary = top.get("diff", Frac.zero())
		var intent_text: String = Frac.text_f(it2)
		var shield_text: String = Frac.text_f(sh2)
		var diff_text: String = Frac.text_f(df2)
		if str(top.get("result", "")) == "under":
			summary["most_missed"] = "공격 %s vs 방패 %s — %s 부족 (%d회)" % [intent_text, shield_text, diff_text, best_count]
			summary["miss_type"] = "under"
		else:
			summary["most_missed"] = "공격 %s vs 방패 %s — %s 초과·흡수 (%d회)" % [intent_text, shield_text, diff_text, best_count]
			summary["miss_type"] = "over"
		summary["most_missed_gap"] = BattleRules.explain_gap(sh2, it2, SettingsData.show_steps)
		summary["hint_example"] = _hint_example_for(it2)
	return summary

## 어떤 의도에 대한 정확 조합 예시 (시작 덱 전체 손패 기준, 마력 3)
func _hint_example_for(intent: Dictionary) -> String:
	var full_hand: Array = []
	for cid in card_db.starter_ids():
		full_hand.append(card_db.get_card(cid))
	var res: Dictionary = BattleRules.find_exact_subsets(full_hand, energy_per_turn, intent)
	if str(res.get("status", "")) != "exact":
		return ""
	return _formula_from_result(full_hand, res)

func request_restart() -> void:
	if run_mode and has_node("/root/RunState"):
		_on_retry_floor()
	else:
		start_battle(1)

func _on_retry_floor() -> void:
	if has_node("/root/RunState"):
		RunState.retry_floor()
	_change_scene(SCENE_BATTLE)

func _on_restart_from_begin() -> void:
	if has_node("/root/RunState"):
		if RunState.daily_mode and not RunState.daily_key.is_empty():
			RunState.start_new_run(-1, "", true, RunState.daily_key)
		else:
			RunState.start_new_run(-1, RunState.difficulty)
	_change_scene(SCENE_BATTLE)

func _on_play_again() -> void:
	if has_node("/root/RunState"):
		if RunState.daily_mode and not RunState.daily_key.is_empty():
			RunState.start_new_run(-1, "", true, RunState.daily_key)
		else:
			RunState.start_new_run(-1, RunState.difficulty)
	_change_scene(SCENE_BATTLE)

func _on_go_title() -> void:
	if has_node("/root/RunState"):
		RunState.end_run()
	_change_scene(SCENE_TITLE)

func _change_scene(path: String) -> void:
	if has_node("/root/Transition"):
		get_node("/root/Transition").call("change_scene", path)
		return
	if get_tree().current_scene != null and get_tree().current_scene.scene_file_path == path:
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file(path)

func _show_reward_overlay(res: Dictionary) -> void:
	Feel.clear_pops()
	Feel.sfx(&"reward", -4.0)
	reward_offer.clear()
	for id in (res.get("reward_offer", []) as Array):
		reward_offer.append(str(id))
	reward_offer = RunState.pending_rewards.duplicate()
	_clear_overlay()
	_overlay_card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_GOLD, 3, 24, 26))
	_set_overlay_card_size(Vector2(1040, 560))
	_overlay_title = _overlay_make_title("층 클리어!", COL_GOLD, 42)
	var healed: int = int(res.get("healed", 0))
	var sub_text := ""
	if healed > 0:
		sub_text = "수정 심장 +%d (남은 하트 %d) · 다음 층으로 가기 전에 카드 1장을 고르세요" % [healed, int(res.get("hearts", hearts))]
	else:
		sub_text = "수정 심장은 가득 찼어요 (하트 %d) · 다음 층으로 가기 전에 카드 1장을 고르세요" % int(res.get("hearts", hearts))
	var _sub := _overlay_make_label(sub_text, 20, COL_CREAM)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	_overlay_box.add_child(spacer)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 34)
	_overlay_box.add_child(row)
	for i in range(reward_offer.size()):
		var cid: String = reward_offer[i]
		var card_data: Dictionary = card_db.get_card(cid)
		var view := CardView.new()
		view.name = "RewardCard%d" % i
		view.custom_minimum_size = Vector2(196, 278)
		view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		view.setup(card_data, i, true)
		view.pressed.connect(_on_reward_card_pressed)
		row.add_child(view)
	var _foot := _overlay_make_label("카드를 누르면 덱에 들어가요 · 1장 필수", 16, COL_MUTED)
	_overlay_primary_action = Callable()
	_overlay.visible = true
	_reward_choice_pending = false
	SettingsData.apply_text_scale(self)
	Feel.wire_buttons(_overlay_box)

func _on_reward_card_pressed(view: CardView) -> void:
	if _reward_choice_pending or not _overlay.visible:
		return
	var card_id: String = str(view.card.get("id", ""))
	if card_id.is_empty():
		return
	if not RunState.choose_reward(card_id):
		return
	_reward_choice_pending = true
	var picked_name: String = str(view.card.get("name", "카드"))
	Feel.reward_pick(view.global_position + view.size * 0.5, "+" + picked_name, false)
	_show_toast("덱에 추가! — %s" % picked_name)
	RunState.advance_to_next_floor()
	# 선택한 카드와 토스트를 또렷하게 보여 주고 다음 층 전투로
	await get_tree().create_timer(0.85).timeout
	if is_inside_tree():
		_change_scene(SCENE_BATTLE)

func _show_toast(text: String, duration: float = 0.85) -> void:
	if _toast_panel == null:
		_toast_panel = PanelContainer.new()
		_toast_panel.name = "RewardToast"
		_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast_panel.anchor_left = 0.5
		_toast_panel.anchor_right = 0.5
		_toast_panel.anchor_top = 1.0
		_toast_panel.anchor_bottom = 1.0
		_toast_panel.offset_left = -330.0
		_toast_panel.offset_right = 330.0
		_toast_panel.offset_top = -92.0
		_toast_panel.offset_bottom = -34.0
		_toast_panel.add_theme_stylebox_override("panel", _panel_style(Color("173a3a"), COL_MINT, 3, 18, 10))
		add_child(_toast_panel)
		_toast_label = _make_label(text, 24, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast_panel.add_child(_toast_label)
	else:
		_toast_label.text = text
	_toast_panel.visible = true
	_toast_panel.modulate = Color(1, 1, 1, 1)
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	if SettingsData.reduced_motion:
		return
	_toast_tween = create_tween()
	_toast_tween.tween_interval(duration - 0.16)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.16)

func _show_final_result_overlay(fin: Dictionary) -> void:
	Feel.clear_pops()
	var vline: Dictionary = await _get_dialogue("victory")
	if not is_inside_tree():
		return
	var victory_text: String = str(vline.get("text", ""))
	_clear_overlay()
	_overlay_card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_GOLD, 3, 24, 26))
	_set_overlay_card_size(Vector2(720, 560))
	var stars: int = int(fin.get("stars", 1))
	_overlay_title = _overlay_make_title("탑의 균형을 되찾았어요!", COL_GOLD, 34)
	var star_text: String = ""
	for i in range(3):
		star_text += "★ " if i < stars else "☆ "
	var star_label := _overlay_make_label(star_text.strip_edges(), 54, COL_GOLD)
	star_label.name = "Stars"
	# 별 1~3 팝 등장 (움직임 줄이기면 정지)
	if not SettingsData.reduced_motion:
		star_label.pivot_offset = Vector2(300, 34)
		star_label.scale = Vector2(0.35, 0.35)
		var star_tween := star_label.create_tween()
		star_tween.tween_interval(0.12)
		star_tween.tween_property(star_label, "scale", Vector2(1.22, 1.22), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		star_tween.tween_property(star_label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var detail: String = "남은 수정 심장 %d / %d\n완벽 방어 %d회 · 과잉 방어 %d회 · 방어 실패 %d회\n클리어 턴 %d · 힌트 %d회" % [int(fin.get("hearts", 0)), maxi(int(fin.get("max_hearts", max_hearts)), max_hearts), int(fin.get("perfect", 0)), int(fin.get("over", 0)), int(fin.get("under", 0)), int(fin.get("turns", 0)), int(fin.get("hints_used", 0))]
	var mode_text: String = "난이도: %s" % str(fin.get("difficulty_label", "표준"))
	if bool(fin.get("daily_mode", false)):
		mode_text = "오늘의 탑 (%s) · 표준" % str(fin.get("daily_key", ""))
	var p2_total: int = int(fin.get("phase2_first_try_total", 0))
	if p2_total > 0:
		mode_text += " · 2페 첫 시도 정확 방어 %d/%d" % [int(fin.get("phase2_first_try_success", 0)), p2_total]
	detail += "\n" + mode_text
	_overlay_detail = _overlay_make_label(detail, 20, COL_CREAM)
	if not victory_text.is_empty():
		_overlay_make_label("소담: " + victory_text, 18, COL_MINT)
	var best_label: Label
	if bool(fin.get("best_updated", false)):
		best_label = _overlay_make_label("새 최고 기록!", 20, COL_MINT)
	else:
		var best: Dictionary = fin.get("best", {})
		if not best.is_empty():
			best_label = _overlay_make_label("최고 기록: 별 %d · 최소 턴 %d · 완벽 방어 %d" % [int(best.get("max_stars", 0)), int(best.get("min_turns", 0)), int(best.get("best_perfect", 0))], 17, COL_MUTED)
		else:
			best_label = _overlay_make_label("", 17, COL_MUTED)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	_overlay_box.add_child(gap)
	var primary := _overlay_make_button("한 판 더 (R)", true, 23, Vector2(300, 58))
	primary.name = "OverlayPrimary"
	primary.pressed.connect(_on_play_again)
	UiKit.add_pulse(primary)
	_overlay_box.add_child(primary)
	var secondary := _overlay_make_button("타이틀로", false, 18, Vector2(300, 46))
	secondary.name = "OverlaySecondary"
	secondary.pressed.connect(_on_go_title)
	_overlay_box.add_child(secondary)
	_overlay_primary_action = _on_play_again
	_overlay.visible = true
	primary.grab_focus.call_deferred()
	SettingsData.apply_text_scale(self)
	Feel.wire_buttons(_overlay_box)

func _show_defeat_overlay(summary: Dictionary) -> void:
	Feel.clear_pops()
	var dline: Dictionary = await _get_dialogue("defeat")
	if not is_inside_tree():
		return
	var defeat_text: String = str(dline.get("text", ""))
	_clear_overlay()
	_overlay_card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_ROSE, 3, 24, 26))
	_set_overlay_card_size(Vector2(780, 580))
	_overlay_title = _overlay_make_title("패배…", COL_ROSE, 42)
	var detail: String = "수정 심장이 모두 깨졌어요.\n완벽 방어 %d회 · 과잉 방어 %d회 · 방어 실패 %d회" % [int(summary.get("perfect", 0)), int(summary.get("over", 0)), int(summary.get("under", 0))]
	_overlay_detail = _overlay_make_label(detail, 22, COL_CREAM)
	if not defeat_text.is_empty():
		_overlay_make_label("소담: " + defeat_text, 18, COL_MINT)
	var missed: String = str(summary.get("most_missed", ""))
	if not missed.is_empty():
		var _miss_label := _overlay_make_label("가장 많이 어긋난 계산: " + missed, 19, COL_GOLD)
	var missed_gap: String = str(summary.get("most_missed_gap", ""))
	if not missed_gap.is_empty():
		var _gap_label := _overlay_make_label(missed_gap, 17, COL_CREAM)
	var example: String = str(summary.get("hint_example", ""))
	if not example.is_empty():
		var _ex_label := _overlay_make_label("힌트: %s" % example, 19, COL_MINT)
	var _note := _overlay_make_label("이 층 다시 도전은 이 층 시작 상태(덱·하트)로 돌아가요.", 16, COL_MUTED)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	_overlay_box.add_child(gap)
	var primary := _overlay_make_button("이 층 다시 도전 (R)", true, 23, Vector2(320, 58))
	primary.name = "OverlayPrimary"
	primary.pressed.connect(_on_retry_floor)
	UiKit.add_pulse(primary)
	_overlay_box.add_child(primary)
	var secondary := _overlay_make_button("처음부터", false, 18, Vector2(320, 46))
	secondary.name = "OverlaySecondary"
	secondary.pressed.connect(_on_restart_from_begin)
	_overlay_box.add_child(secondary)
	_overlay_primary_action = _on_retry_floor
	_overlay.visible = true
	primary.grab_focus.call_deferred()
	SettingsData.apply_text_scale(self)
	Feel.wire_buttons(_overlay_box)

func _show_simple_end_overlay(p_outcome: String) -> void:
	_clear_overlay()
	_set_overlay_card_size(Vector2(620, 400))
	if p_outcome == "victory":
		_overlay_title = _overlay_make_title("승리!", COL_GOLD, 40)
		_overlay_detail = _overlay_make_label("남은 수정 심장 %d · 클리어 턴 %d · 완벽 방어 %d회" % [hearts, turn_number, perfect_count], 21, COL_CREAM)
	else:
		_overlay_title = _overlay_make_title("패배…", COL_ROSE, 40)
		_overlay_detail = _overlay_make_label("완벽 방어 %d회 · 과잉 방어 %d회 · 방어 실패 %d회" % [perfect_count, over_count, under_count], 21, COL_CREAM)
	var primary := _overlay_make_button("다시 시작 (R)", true, 22, Vector2(280, 56))
	primary.pressed.connect(request_restart)
	_overlay_box.add_child(primary)
	_overlay_primary_action = request_restart
	_overlay.visible = true

# ============================================================================
# 일시정지 (Phase 5 Step 5.5) — 계속 · 이 층 다시 도전 · 설정 · 타이틀
# ============================================================================

func _build_pause_layer() -> void:
	_pause_layer = Control.new()
	_pause_layer.name = "PauseLayer"
	_pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.visible = false
	_pause_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_pause_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.12, 0.80)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.add_child(dim)
	var card := PanelContainer.new()
	card.name = "PauseCard"
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -280.0
	card.offset_right = 280.0
	card.offset_top = -250.0
	card.offset_bottom = 250.0
	card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_GOLD, 3, 24, 26))
	_pause_layer.add_child(card)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	box.add_child(_make_label("일시정지", 34, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	_pause_summary = _make_label("", 19, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_pause_summary)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	box.add_child(gap)
	_pause_resume_btn = UiKit.make_button("계속하기 (Esc)", true, 21, Vector2(320, 52))
	_pause_resume_btn.name = "PauseResume"
	_pause_resume_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pause_resume_btn.pressed.connect(_close_pause)
	box.add_child(_pause_resume_btn)
	UiKit.add_pulse(_pause_resume_btn)
	var info_row := HBoxContainer.new()
	info_row.alignment = BoxContainer.ALIGNMENT_CENTER
	info_row.add_theme_constant_override("separation", 12)
	box.add_child(info_row)
	var rules_btn := UiKit.make_button("규칙 요약", false, 18, Vector2(154, 44))
	rules_btn.name = "PauseRulesButton"
	rules_btn.pressed.connect(_on_pause_rules_pressed)
	info_row.add_child(rules_btn)
	var deck_btn := UiKit.make_button("현재 덱 보기", false, 18, Vector2(154, 44))
	deck_btn.name = "PauseDeckButton"
	deck_btn.pressed.connect(_on_pause_deck_pressed)
	info_row.add_child(deck_btn)
	var retry_btn := UiKit.make_button("이 층 다시 도전", false, 18, Vector2(320, 44))
	retry_btn.name = "PauseRetry"
	retry_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	retry_btn.pressed.connect(_on_pause_retry)
	box.add_child(retry_btn)
	var settings_btn := UiKit.make_button("설정", false, 18, Vector2(320, 44))
	settings_btn.name = "PauseSettings"
	settings_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settings_btn.pressed.connect(_on_pause_settings)
	box.add_child(settings_btn)
	var title_btn := UiKit.make_button("타이틀로", false, 18, Vector2(320, 44))
	title_btn.name = "PauseTitle"
	title_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_btn.pressed.connect(_on_pause_title)
	box.add_child(title_btn)
	Feel.wire_buttons(box)

	# 규칙 요약·현재 덱 보기 정보 패널 (일시정지 위에 겹쳐 열림)
	_pause_info_layer = Control.new()
	_pause_info_layer.name = "PauseInfoLayer"
	_pause_info_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_info_layer.visible = false
	_pause_info_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.add_child(_pause_info_layer)
	var dim2 := ColorRect.new()
	dim2.color = Color(0.03, 0.04, 0.10, 0.74)
	dim2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim2.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_info_layer.add_child(dim2)
	var info_card := PanelContainer.new()
	info_card.name = "PauseInfoCard"
	info_card.anchor_left = 0.5
	info_card.anchor_right = 0.5
	info_card.anchor_top = 0.5
	info_card.anchor_bottom = 0.5
	info_card.offset_left = -350.0
	info_card.offset_right = 350.0
	info_card.offset_top = -290.0
	info_card.offset_bottom = 290.0
	info_card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_GOLD, 3, 22, 22))
	_pause_info_layer.add_child(info_card)
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 8)
	info_card.add_child(info_box)
	var info_header := HBoxContainer.new()
	info_box.add_child(info_header)
	_pause_info_title = _make_label("", 28, COL_GOLD)
	_pause_info_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_header.add_child(_pause_info_title)
	_pause_info_back_btn = UiKit.make_button("← 일시정지로", false, 17, Vector2(150, 40))
	_pause_info_back_btn.name = "PauseInfoBack"
	_pause_info_back_btn.pressed.connect(_hide_pause_info)
	info_header.add_child(_pause_info_back_btn)
	info_box.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 420)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info_box.add_child(scroll)
	_pause_info_text = RichTextLabel.new()
	_pause_info_text.name = "PauseInfoText"
	_pause_info_text.bbcode_enabled = true
	_pause_info_text.fit_content = true
	_pause_info_text.custom_minimum_size = Vector2(640, 400)
	_pause_info_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_info_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pause_info_text.add_theme_font_size_override("normal_font_size", 19)
	_pause_info_text.add_theme_font_size_override("bold_font_size", 20)
	_pause_info_text.add_theme_color_override("default_color", COL_CREAM)
	scroll.add_child(_pause_info_text)
	Feel.wire_buttons(info_box)

func _rules_bbcode() -> String:
	return "[color=#ffcf5c][b]① 완벽 방어[/b][/color]\n방패 합이 적의 공격과 정확히 같으면 균형이 1 줄어요.\n\n[color=#ffcf5c][b]② 과잉 방어 = 흡수[/b][/color]\n방패가 넘치면 초과분이 적에게 흡수되어 [b]다음 공격에 더해져요.[/b]\n\n[color=#ffcf5c][b]③ 방어 실패[/b][/color]\n방패가 모자라면 수정 심장이 1 줄고, 0이 되면 패배해요.\n\n[color=#ffcf5c][b]④ 통분의 지팡이(오라)[/b][/color]\n이번 턴 [b]다음 수호 카드 1장에만[/b] 배수가 적용돼요.\n\n[color=#ffcf5c][b]⑤ 힌트 (H)[/b][/color]\n지금 손패와 마력으로 만들 수 있는 조합을 알려 줘요. 이미 방어가 끝났으면 턴을 종료하세요."

func _deck_bbcode() -> String:
	if not (run_mode and has_node("/root/RunState")):
		return "현재 덱 정보를 불러올 수 없어요."
	var deck_ids: Array = RunState.deck
	if deck_ids.is_empty():
		return "덱이 비어 있어요."
	var order: Array[String] = []
	var counts: Dictionary = {}
	var total_cost := 0
	for raw in deck_ids:
		var cid: String = str(raw)
		if not counts.has(cid):
			order.append(cid)
			counts[cid] = 0
		counts[cid] = int(counts[cid]) + 1
		total_cost += int(card_db.get_card(cid).get("cost", 0))
	var out: String = "[color=#ffcf5c][b]현재 덱 %d장[/b][/color] · 평균 비용 %.1f마력\n\n" % [deck_ids.size(), float(total_cost) / float(deck_ids.size())]
	for cid2 in order:
		var card: Dictionary = card_db.get_card(cid2)
		var cname: String = str(card.get("name", cid2))
		out += "· [b]%s[/b] ×%d — %s (%d마력)\n" % [cname, int(counts[cid2]), str(card.get("desc", "")), int(card.get("cost", 0))]
	if run_mode:
		var lim: int = RunState.hint_limit()
		if lim >= 0:
			out += "\n[color=#9aa0c0]도전 모드 힌트 남은 횟수: %d / %d[/color]" % [maxi(0, int(RunState.hints_remaining)), lim]
	return out

func _on_pause_rules_pressed() -> void:
	_show_pause_info("rules")

func _on_pause_deck_pressed() -> void:
	_show_pause_info("deck")

func _show_pause_info(kind: String) -> void:
	if _pause_info_layer == null:
		return
	_pause_info_title.text = "규칙 요약" if kind == "rules" else "현재 덱 보기"
	_pause_info_text.text = _rules_bbcode() if kind == "rules" else _deck_bbcode()
	_pause_info_text.scroll_to_line(0)
	_pause_info_layer.visible = true
	Feel.sfx(&"panel_open", -8.0)
	if _pause_info_back_btn != null:
		_pause_info_back_btn.grab_focus.call_deferred()

func _hide_pause_info() -> void:
	if _pause_info_layer != null:
		_pause_info_layer.visible = false
	if _pause_info_back_btn != null and _pause_open:
		_pause_resume_btn.grab_focus.call_deferred()

func _open_pause() -> void:
	if _pause_open or outcome != "" or _overlay.visible:
		return
	_pause_open = true
	if _pause_info_layer != null:
		_pause_info_layer.visible = false
	if _pause_summary != null:
		var tag: String = "오늘의 탑" if (run_mode and has_node("/root/RunState") and RunState.daily_mode) else ("난이도 " + RunState.difficulty_label() if run_mode and has_node("/root/RunState") else "")
		_pause_summary.text = "%s · 수정 심장 %d · 균형 %d · %d턴" % [str(floor_def.get("name", "%d층" % floor_num)), hearts, balance, turn_number]
		if not tag.is_empty():
			_pause_summary.text += "\n" + tag
	_pause_layer.visible = true
	Feel.sfx(&"panel_open", -6.0)
	if _pause_resume_btn != null:
		_pause_resume_btn.grab_focus.call_deferred()

func _close_pause() -> void:
	if not _pause_open:
		return
	_pause_open = false
	if _pause_info_layer != null:
		_pause_info_layer.visible = false
	if _pause_layer != null:
		_pause_layer.visible = false
	Feel.sfx(&"panel_close", -6.0)
	_refresh_hand(false)

func _on_pause_retry() -> void:
	_on_retry_floor()

func _on_pause_settings() -> void:
	if _settings_panel != null:
		_settings_panel.call("open")

func _on_pause_title() -> void:
	_on_go_title()

# ============================================================================
# 대화 (Dialogue Manager .dialogue + 타자기 블립)
# ============================================================================

func _get_dialogue(cue: String) -> Dictionary:
	if _dialogue_resource == null and ResourceLoader.exists(DIALOGUE_PATH):
		var res: Resource = load(DIALOGUE_PATH) as Resource
		if res != null:
			_dialogue_resource = res
	if _dialogue_resource != null and has_node("/root/DialogueManager"):
		var dm: Node = get_node("/root/DialogueManager")
		var line_obj: Variant = await dm.call("get_next_dialogue_line", _dialogue_resource, cue)
		if line_obj != null and typeof(line_obj) == TYPE_OBJECT:
			var text_v: Variant = (line_obj as Object).get("text")
			var char_v: Variant = (line_obj as Object).get("character")
			var text_s: String = str(text_v).strip_edges() if text_v != null else ""
			if not text_s.is_empty():
				var speaker_s: String = str(char_v).strip_edges() if char_v != null else "소담"
				if speaker_s.is_empty():
					speaker_s = "소담"
				return {"speaker": speaker_s, "text": text_s}
	return {"speaker": "소담", "text": str(FALLBACK_LINES.get(cue, ""))}

func _typewrite_banner(text: String) -> void:
	_banner_type_token += 1
	var token: int = _banner_type_token
	if _banner_type_tween != null and _banner_type_tween.is_valid():
		_banner_type_tween.kill()
	_banner_line.text = text
	if SettingsData.reduced_motion:
		_banner_line.visible_ratio = 1.0
		return
	_banner_line.visible_ratio = 0.0
	var total: float = clampf(float(text.length()) * 0.026, 0.25, 1.5)
	_banner_type_tween = create_tween()
	_banner_type_tween.tween_property(_banner_line, "visible_ratio", 1.0, total)
	_play_blips(text, total, token, true)

func _typewrite_speech(text: String) -> void:
	_speech_token += 1
	var token: int = _speech_token
	if _speech_type_tween != null and _speech_type_tween.is_valid():
		_speech_type_tween.kill()
	_speech_label.text = text
	if SettingsData.reduced_motion:
		_speech_label.visible_ratio = 1.0
		return
	_speech_label.visible_ratio = 0.0
	var total: float = clampf(float(text.length()) * 0.03, 0.25, 1.6)
	_speech_type_tween = create_tween()
	_speech_type_tween.tween_property(_speech_label, "visible_ratio", 1.0, total)
	_play_blips(text, total, token, false)

func _play_blips(text: String, total: float, token: int, is_banner: bool) -> void:
	var count: int = clampi(text.length() / 3, 3, 12)
	var gap: float = total / float(maxi(1, count))
	for i in range(count):
		await get_tree().create_timer(gap).timeout
		if not is_inside_tree():
			return
		if is_banner and token != _banner_type_token:
			return
		if not is_banner and token != _speech_token:
			return
		Feel.blip(1.12, 0.36)

func _show_speech(cue: String, hold: float = 3.4) -> void:
	_last_speech_cue = cue
	var line: Dictionary = await _get_dialogue(cue)
	if not is_inside_tree():
		return
	var text: String = str(line.get("text", ""))
	if text.is_empty() or _speech_panel == null:
		return
	_last_speech_text = text
	_display_speech(text, hold)

func _display_speech(text: String, hold: float = 3.4) -> void:
	if text.is_empty() or _speech_panel == null:
		return
	if _speech_tween != null and _speech_tween.is_valid():
		_speech_tween.kill()
	_speech_panel.visible = true
	_speech_panel.modulate = Color(1, 1, 1, 1)
	_typewrite_speech(text)
	_speech_tween = create_tween()
	_speech_tween.tween_interval(hold)
	_speech_tween.tween_property(_speech_panel, "modulate:a", 0.0, 0.4)
	_speech_tween.tween_callback(func() -> void: _speech_panel.visible = false)

func _on_sodam_clicked() -> void:
	if outcome != "" or _pause_open or _overlay.visible:
		return
	if _last_speech_text.is_empty():
		# 아직 소담 설명을 본 적이 없으면 힌트 사용법을 알려 준다
		_display_speech("궁금하면 힌트(H)를 눌러 봐! 지금 손패로 만들 수 있는 조합을 알려 줄게. 나를 누르면 방금 한 설명을 다시 보여 줄게.", 4.2)
	else:
		_display_speech(_last_speech_text, 4.6)
	Feel.sfx(&"button_hover", -10.0)
	if _sodam != null:
		_sodam.react("think", 0.8)

func _on_speech_gui_input(event: InputEvent) -> void:
	var dismiss: bool = false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		dismiss = mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed
	elif event is InputEventScreenTouch:
		dismiss = (event as InputEventScreenTouch).pressed
	if not dismiss:
		return
	if _speech_tween != null and _speech_tween.is_valid():
		_speech_tween.kill()
	_speech_token += 1
	if _speech_panel != null:
		_speech_panel.visible = false
	if _speech_panel != null:
		_speech_panel.accept_event()

# ============================================================================
# 입력
# ============================================================================

func _move_selection(delta: int) -> void:
	if hand.is_empty():
		return
	_selected_index = posmod(_selected_index + delta, hand.size())
	Feel.sfx(&"button_hover", -10.0)
	_refresh_hand()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	# 설정 패널이 열려 있으면 Esc는 설정 패널이 처리한다
	if _settings_panel != null and _settings_panel.visible:
		return
	if key.keycode == KEY_ESCAPE:
		if _overlay.visible:
			return
		get_viewport().set_input_as_handled()
		if _pause_open:
			if _pause_info_layer != null and _pause_info_layer.visible:
				_hide_pause_info()
			else:
				_close_pause()
		else:
			_open_pause()
		return
	if _pause_open:
		return
	# 승리/패배 확정 후 오버레이가 열리기 전 짧은 연출 시간에는 입력을 무시한다
	if outcome != "" and not _overlay.visible:
		return
	if key.keycode == KEY_R:
		# 씬 전환으로 이 노드가 트리에서 빠질 수 있으므로 입력 소비를 먼저 표시한다
		get_viewport().set_input_as_handled()
		if _overlay.visible:
			if _overlay_primary_action.is_valid():
				_overlay_primary_action.call()
		else:
			request_restart()
		return
	if _overlay.visible:
		return
	match key.keycode:
		KEY_E:
			get_viewport().set_input_as_handled()
			request_end_turn()
		KEY_H:
			get_viewport().set_input_as_handled()
			request_hint()
		KEY_LEFT, KEY_A:
			get_viewport().set_input_as_handled()
			_move_selection(-1)
		KEY_RIGHT, KEY_D:
			get_viewport().set_input_as_handled()
			_move_selection(1)
		KEY_ENTER, KEY_KP_ENTER:
			if not hand.is_empty() and not _ending_turn:
				get_viewport().set_input_as_handled()
				request_play_card(_selected_index)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			var idx: int = int(key.keycode) - int(KEY_1)
			if idx < hand.size():
				get_viewport().set_input_as_handled()
				request_play_card(idx)
		KEY_0:
			if hand.size() >= 10:
				get_viewport().set_input_as_handled()
				request_play_card(9)

# ============================================================================
# UI 구성
# ============================================================================

func _center_camera() -> void:
	if _camera != null and is_inside_tree():
		_camera.position = get_viewport_rect().size * 0.5
		_camera.offset = Vector2.ZERO

func _panel_style(bg: Color = COL_PANEL, border: Color = COL_PANEL_BORDER, width: int = 2, radius: int = 16, margin: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	return sb

func _make_label(text: String, font_size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l

func _build_ui() -> void:
	# 카메라 (Juice 화면 흔들림용 — 항상 현재 뷰포트 한가운데에 두어 화면을 이동시키지 않는다)
	_camera = Camera2D.new()
	_camera.name = "ShakeCamera"
	_camera.position = get_viewport_rect().size * 0.5
	add_child(_camera)
	_camera.make_current()
	if not get_viewport().size_changed.is_connected(_center_camera):
		get_viewport().size_changed.connect(_center_camera)

	# 밤의 균형의 탑 배경 (코드 드로잉)
	_backdrop = BattleBackdrop.new()
	_backdrop.name = "Backdrop"
	add_child(_backdrop)

	# 방패 마법진 (적 아래·방패 합계 뒤)
	_magic_circle = MagicCircle.new()
	_magic_circle.name = "MagicCircle"
	_magic_circle.anchor_left = 0.5
	_magic_circle.anchor_right = 0.5
	_magic_circle.offset_left = -112.0
	_magic_circle.offset_right = 112.0
	_magic_circle.offset_top = 222.0
	_magic_circle.offset_bottom = 446.0
	add_child(_magic_circle)

	# 왼쪽 위 HUD
	var hud := PanelContainer.new()
	hud.name = "Hud"
	hud.position = Vector2(16, 14)
	hud.custom_minimum_size = Vector2(252, 0)
	hud.add_theme_stylebox_override("panel", _panel_style())
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	var hud_box := VBoxContainer.new()
	hud_box.add_theme_constant_override("separation", 1)
	hud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hud_box)
	_floor_label = _make_label("1층", 20, COL_GOLD)
	_mode_label = _make_label("난이도: 표준", 14, COL_MINT)
	_hearts_label = _make_label("수정 심장 ♥♥♥♥♥", 19, COL_ROSE)
	_energy_label = _make_label("마력 3 / 3", 22, COL_CREAM)
	_piles_label = _make_label("뽑을 카드 0 · 버린 카드 0", 14, COL_MUTED)
	for l in [_floor_label, _mode_label, _hearts_label, _energy_label, _piles_label]:
		hud_box.add_child(l)
	var controls_label := _make_label("←→+Enter 카드 · E 종료 · H 힌트 · Esc 일시정지", 12, Color("7f86aa"))
	controls_label.name = "ControlsHint"
	hud_box.add_child(controls_label)

	# 적 화면 (상단 가운데)
	_enemy_view = EnemyView.new()
	_enemy_view.name = "EnemyView"
	_enemy_view.anchor_left = 0.5
	_enemy_view.anchor_right = 0.5
	_enemy_view.offset_left = -340.0
	_enemy_view.offset_right = 340.0
	_enemy_view.offset_top = 16.0
	_enemy_view.offset_bottom = 300.0
	add_child(_enemy_view)

	# 방패 합계 패널
	var shield_panel := PanelContainer.new()
	shield_panel.name = "ShieldPanel"
	shield_panel.anchor_left = 0.5
	shield_panel.anchor_right = 0.5
	shield_panel.offset_left = -236.0
	shield_panel.offset_right = 236.0
	shield_panel.offset_top = 296.0
	shield_panel.offset_bottom = 360.0
	shield_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.08, 0.18, 0.88), Color("3f8f7a"), 2, 22, 8))
	shield_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shield_panel)
	var shield_box := HBoxContainer.new()
	shield_box.alignment = BoxContainer.ALIGNMENT_CENTER
	shield_box.add_theme_constant_override("separation", 18)
	shield_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield_panel.add_child(shield_box)
	_shield_label = _make_label("방패 0", 34, COL_MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_shield_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_aura_label = _make_label("", 18, COL_GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_aura_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shield_box.add_child(_shield_label)
	shield_box.add_child(_aura_label)

	# 판정·힌트 피드백
	_feedback_label = _make_label("", 25, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_feedback_label.name = "Feedback"
	_feedback_label.add_theme_color_override("font_outline_color", Color("0a0d1f"))
	_feedback_label.add_theme_constant_override("outline_size", 6)
	_feedback_label.anchor_left = 0.0
	_feedback_label.anchor_right = 1.0
	_feedback_label.offset_left = 268.0
	_feedback_label.offset_right = -268.0
	_feedback_label.offset_top = 358.0
	_feedback_label.offset_bottom = 474.0
	_feedback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feedback_label)

	# 전투 기록 (왼쪽)
	var log_panel := PanelContainer.new()
	log_panel.name = "LogPanel"
	log_panel.position = Vector2(16, 212)
	log_panel.custom_minimum_size = Vector2(244, 0)
	log_panel.add_theme_stylebox_override("panel", _panel_style(Color("151936"), Color("2c345e"), 2, 14, 10))
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(log_panel)
	var log_box := VBoxContainer.new()
	log_box.add_theme_constant_override("separation", 4)
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.add_child(log_box)
	log_box.add_child(_make_label("전투 기록", 15, COL_GOLD))
	for i in range(5):
		var line := _make_label("", 13, COL_MUTED)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(222, 0)
		log_box.add_child(line)
		_log_labels.append(line)

	# 손패 (아래 가운데) — 카드 슬라이드 재정렬을 위해 수동 배치 Control
	_hand_box = Control.new()
	_hand_box.name = "Hand"
	_hand_box.anchor_left = 0.0
	_hand_box.anchor_right = 1.0
	_hand_box.anchor_top = 1.0
	_hand_box.anchor_bottom = 1.0
	_hand_box.offset_left = 18.0
	_hand_box.offset_right = -168.0
	_hand_box.offset_top = -230.0
	_hand_box.offset_bottom = -12.0
	_hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hand_box)

	# 오른쪽 아래 버튼
	var buttons := VBoxContainer.new()
	buttons.name = "Buttons"
	buttons.anchor_left = 1.0
	buttons.anchor_right = 1.0
	buttons.anchor_top = 1.0
	buttons.anchor_bottom = 1.0
	buttons.offset_left = -154.0
	buttons.offset_right = -14.0
	buttons.offset_top = -212.0
	buttons.offset_bottom = -16.0
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	add_child(buttons)
	_end_turn_btn = UiKit.make_button("턴 종료 (E)", true, 19, Vector2(140, 56))
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	buttons.add_child(_end_turn_btn)
	_hint_btn = UiKit.make_button("힌트 (H)", false, 17, Vector2(140, 46))
	_hint_btn.pressed.connect(_on_hint_pressed)
	buttons.add_child(_hint_btn)
	_restart_btn = UiKit.make_button("다시 도전 (R)", false, 15, Vector2(140, 44))
	_restart_btn.pressed.connect(_on_restart_pressed)
	buttons.add_child(_restart_btn)
	UiKit.add_pulse(_end_turn_btn)

	# 소담 — 견습 마법사 마스코트 (오른쪽, 버튼 위)
	_sodam = Sodam.new()
	_sodam.name = "Sodam"
	_sodam.anchor_left = 1.0
	_sodam.anchor_right = 1.0
	_sodam.offset_left = -226.0
	_sodam.offset_right = -18.0
	_sodam.offset_top = 148.0
	_sodam.offset_bottom = 396.0
	add_child(_sodam)

	# 소담 말풍선 (첫 과잉 방어 설명 등 — 오른쪽 위, 소담 위)
	_speech_panel = PanelContainer.new()
	_speech_panel.name = "SpeechBubble"
	_speech_panel.anchor_left = 1.0
	_speech_panel.anchor_right = 1.0
	_speech_panel.offset_left = -306.0
	_speech_panel.offset_right = -12.0
	_speech_panel.offset_top = 12.0
	_speech_panel.offset_bottom = 142.0
	_speech_panel.add_theme_stylebox_override("panel", _panel_style(Color("fff4d6"), COL_GOLD, 3, 18, 12))
	_speech_panel.visible = false
	_speech_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_speech_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(_speech_panel)
	var speech_box := VBoxContainer.new()
	speech_box.add_theme_constant_override("separation", 2)
	speech_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speech_panel.add_child(speech_box)
	var speech_title := _make_label("소담 · 누르면 닫기", 14, Color("8a6a1f"))
	speech_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speech_box.add_child(speech_title)
	_speech_label = _make_label("", 16, COL_INK)
	_speech_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech_label.custom_minimum_size = Vector2(258, 0)
	_speech_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	speech_box.add_child(_speech_label)

	# 층 시작·각성 배너 (잠깐 나타났다 사라짐)
	_banner = PanelContainer.new()
	_banner.name = "Banner"
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.offset_left = -400.0
	_banner.offset_right = 400.0
	_banner.offset_top = 128.0
	_banner.offset_bottom = 250.0
	_banner.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.08, 0.18, 0.95), COL_GOLD, 3, 22, 18))
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	add_child(_banner)
	var banner_box := VBoxContainer.new()
	banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_box.add_theme_constant_override("separation", 6)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(banner_box)
	_banner_title = _make_label("", 30, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_line = _make_label("", 20, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_box.add_child(_banner_title)
	banner_box.add_child(_banner_line)

func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.12, 0.80)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(dim)
	_overlay_card = PanelContainer.new()
	_overlay_card.name = "OverlayCard"
	_overlay_card.anchor_left = 0.5
	_overlay_card.anchor_right = 0.5
	_overlay_card.anchor_top = 0.5
	_overlay_card.anchor_bottom = 0.5
	_overlay_card.offset_left = -310.0
	_overlay_card.offset_right = 310.0
	_overlay_card.offset_top = -190.0
	_overlay_card.offset_bottom = 190.0
	_overlay_card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_GOLD, 3, 24, 26))
	_overlay.add_child(_overlay_card)
	_overlay_box = VBoxContainer.new()
	_overlay_box.name = "OverlayBox"
	_overlay_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay_box.add_theme_constant_override("separation", 12)
	_overlay_card.add_child(_overlay_box)

func _set_overlay_card_size(card_size: Vector2) -> void:
	_overlay_card.offset_left = -card_size.x * 0.5
	_overlay_card.offset_right = card_size.x * 0.5
	_overlay_card.offset_top = -card_size.y * 0.5
	_overlay_card.offset_bottom = card_size.y * 0.5

func _clear_overlay() -> void:
	for child in _overlay_box.get_children():
		_overlay_box.remove_child(child)
		child.queue_free()
	_overlay_title = null
	_overlay_detail = null

func _overlay_make_title(text: String, color: Color, font_size: int) -> Label:
	var l := _make_label(text, font_size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_box.add_child(l)
	return l

func _overlay_make_label(text: String, font_size: int, color: Color) -> Label:
	var l := _make_label(text, font_size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(0, 0)
	_overlay_box.add_child(l)
	return l

func _overlay_make_button(text: String, primary: bool, font_size: int, min_size: Vector2) -> Button:
	var b := UiKit.make_button(text, primary, font_size, min_size)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return b

func _on_end_turn_pressed() -> void:
	request_end_turn()

func _on_hint_pressed() -> void:
	request_hint()

func _on_restart_pressed() -> void:
	request_restart()

func _on_card_pressed(view: CardView) -> void:
	if _hand_animating:
		# 손패가 슬라이드로 재정렬되는 동안 누른 카드는 이동이 끝난 뒤 그 인덱스로 처리한다
		_queued_card_index = view.hand_index
		return
	request_play_card(view.hand_index)

func _on_enemy_awakened(cycle: Dictionary) -> void:
	var line: String = str(enemy.get("awaken_line", ""))
	if line.is_empty():
		line = "탑지기가 각성했어요! 이제 분모가 다른 대분수 공격이 와요."
	_log(line)
	_set_feedback(line, COL_ROSE)
	_show_awaken_banner()
	Feel.enemy_awaken(_camera, Vector2(640, 168))
	if _sodam != null:
		_sodam.react("worry", 1.1)
	if _magic_circle != null:
		_magic_circle.pulse(1.0)

func _show_awaken_banner() -> void:
	var dline: Dictionary = await _get_dialogue("boss_awaken")
	if not is_inside_tree():
		return
	var text: String = str(dline.get("text", ""))
	if text.is_empty():
		text = str(enemy.get("awaken_line", ""))
	_show_banner("탑지기 각성!", "소담: " + text, COL_ROSE, 2.8)

func _show_floor_banner() -> void:
	var title_text: String = str(floor_def.get("name", "%d층" % floor_num))
	var line: Dictionary = await _get_dialogue("floor%d_start" % floor_num)
	if not is_inside_tree():
		return
	var text: String = str(line.get("text", ""))
	if text.is_empty():
		text = str(floor_def.get("rule", ""))
		if text.is_empty():
			text = str(enemy.get("intro", ""))
	var speaker: String = str(line.get("speaker", "소담"))
	_show_banner(title_text, "%s: %s" % [speaker, text], COL_GOLD, 2.7)

func _show_banner(title_text: String, line_text: String, color: Color, hold: float = 1.6) -> void:
	if _banner == null:
		return
	_banner_title.text = title_text
	_banner_title.add_theme_color_override("font_color", color)
	_banner.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.08, 0.18, 0.95), color, 3, 22, 18))
	_banner.visible = true
	_banner.modulate = Color(1, 1, 1, 1)
	_typewrite_banner(line_text)
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_interval(hold)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.45)
	_banner_tween.tween_callback(func() -> void: _banner.visible = false)

# ============================================================================
# UI 갱신
# ============================================================================

func _set_feedback(text: String, color: Color) -> void:
	_feedback_text = text
	_feedback_color = color
	if _feedback_label != null:
		_feedback_label.text = text
		_feedback_label.add_theme_color_override("font_color", color)
		_apply_feedback_font(text)

func _apply_feedback_font(text: String) -> void:
	if _feedback_label == null:
		return
	var font_size: int = 25
	if text.contains("\n") or text.length() > 46:
		font_size = 22
	if text.length() > 96:
		font_size = 20
	var scale: float = 1.0
	if has_node("/root/SettingsData"):
		scale = float(SettingsData.get_text_scale())
	_feedback_label.add_theme_font_size_override("font_size", maxi(16, int(round(float(font_size) * scale))))

func _clear_feedback_if_error() -> void:
	if _feedback_color == COL_DANGER:
		_feedback_text = ""
		_feedback_color = COL_GOLD
		if _feedback_label != null:
			_feedback_label.text = ""
			_feedback_label.add_theme_color_override("font_color", COL_GOLD)
			_apply_feedback_font("")

func _log(text: String) -> void:
	if text.is_empty():
		return
	log_lines.append(text)
	while log_lines.size() > 5:
		log_lines.pop_front()

func _hearts_text() -> String:
	var s := ""
	for i in range(max_hearts):
		s += "♥ " if i < hearts else "♡ "
	return "수정 심장 " + s.strip_edges()

func _refresh_all(animate_hand: bool = true) -> void:
	_refresh_hud()
	_refresh_enemy()
	_refresh_hand(animate_hand)
	_refresh_log()
	_refresh_buttons()

func _refresh_hud() -> void:
	if _floor_label == null:
		return
	_floor_label.text = str(floor_def.get("name", "%d층" % floor_num))
	if _mode_label != null:
		if run_mode and has_node("/root/RunState"):
			if RunState.daily_mode:
				_mode_label.text = "오늘의 탑 · %s" % RunState.daily_key
			else:
				_mode_label.text = "난이도: %s" % RunState.difficulty_label()
		else:
			_mode_label.text = ""
	_hearts_label.text = _hearts_text()
	_hearts_label.add_theme_color_override("font_color", COL_DANGER if hearts <= 1 else COL_ROSE)
	_energy_label.text = "마력 %d / %d" % [energy, energy_per_turn]
	_energy_label.add_theme_color_override("font_color", COL_GOLD if energy > 0 else COL_MUTED)
	_piles_label.text = "뽑을 카드 %d · 버린 카드 %d" % [draw_pile.size(), discard_pile.size()]
	var shield_num: int = int(shield.get("num", 0))
	_shield_label.text = "방패 %s" % (Frac.text_f(shield) if shield_num > 0 else "0")
	if multiplier > 1:
		_aura_label.text = "다음 수호 카드 ×%d" % multiplier
	else:
		_aura_label.text = ""
	if _magic_circle != null:
		var s_val: float = float(int(shield.get("num", 0))) / float(maxi(1, int(shield.get("den", 1))))
		var i_val: float = float(int(current_intent.get("num", 0))) / float(maxi(1, int(current_intent.get("den", 1))))
		var charge: float = 0.0 if i_val <= 0.0001 else clampf(s_val / i_val, 0.0, 1.0)
		_magic_circle.set_charge(charge, EnemyDB.is_awakened_cycle(enemy, balance) and phase_index > 0)

func _refresh_enemy() -> void:
	if _enemy_view == null or enemy.is_empty():
		return
	var awakened: bool = EnemyDB.is_awakened_cycle(enemy, balance) and phase_index > 0
	_enemy_view.setup(enemy, balance, current_intent_base, intent_absorbed_applied, current_intent, awakened)
	if _backdrop != null:
		_backdrop.apply_theme(floor_num, awakened)

func _refresh_hand(animate: bool = true) -> void:
	if _hand_box == null:
		return
	while _hand_uids.size() < hand.size():
		_hand_uids.append(_next_hand_uid)
		_next_hand_uid += 1
	while _hand_uids.size() > hand.size():
		_hand_uids.pop_back()
	var old_by_uid: Dictionary = {}
	for v in _hand_views:
		if v != null and is_instance_valid(v):
			old_by_uid[int(v.get_meta("hand_uid", -1))] = v
	var wanted: Dictionary = {}
	for uid in _hand_uids:
		wanted[uid] = true
	for uid in old_by_uid.keys():
		if not wanted.has(uid):
			var removed_view: CardView = old_by_uid[uid]
			if removed_view.get_parent() == _hand_box:
				_hand_box.remove_child(removed_view)
			removed_view.queue_free()
			old_by_uid.erase(uid)
	var n: int = hand.size()
	var ordered: Array[CardView] = []
	if n > 0:
		var layer_w: float = _hand_box.size.x
		if layer_w <= 1.0:
			layer_w = maxf(560.0, size.x - 186.0)
		var layer_h: float = _hand_box.size.y
		if layer_h <= 1.0:
			layer_h = 218.0
		var avail: float = maxf(560.0, layer_w)
		var gap: float = 6.0
		var card_w: float = clampf((avail - gap * float(n - 1)) / float(n), 98.0, 150.0)
		var card_h: float = round(card_w * 1.42)
		var total_w: float = card_w * float(n) + gap * float(n - 1)
		var start_x: float = maxf(0.0, (layer_w - total_w) * 0.5)
		var base_y: float = maxf(0.0, layer_h - card_h - 2.0)
		var reduce_motion: bool = bool(SettingsData.reduced_motion) if has_node("/root/SettingsData") else false
		var moved_or_new: bool = false
		for i in range(n):
			var uid_i: int = _hand_uids[i]
			var cid: String = hand[i]
			var card_data: Dictionary = card_db.get_card(cid)
			var view: CardView = old_by_uid.get(uid_i, null)
			var is_new: bool = false
			if view == null:
				view = CardView.new()
				view.name = "Card_%d" % uid_i
				view.set_meta("hand_uid", uid_i)
				view.pressed.connect(_on_card_pressed)
				_hand_box.add_child(view)
				is_new = true
			view.size = Vector2(card_w, card_h)
			view.custom_minimum_size = Vector2(card_w, card_h)
			view.setup(card_data, i, int(card_data.get("cost", 0)) <= energy and outcome == "")
			view.set_state(i == _selected_index and outcome == "" and not _pause_open, hinted_cards.has(i))
			var target: Vector2 = Vector2(start_x + float(i) * (card_w + gap), base_y)
			if reduce_motion or not animate:
				view.position = target
				view.modulate.a = 1.0
			elif is_new:
				view.position = target + Vector2(0, 22.0)
				view.modulate.a = 0.0
				var t_new := view.create_tween()
				t_new.set_parallel(true)
				t_new.tween_property(view, "position", target, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				t_new.tween_property(view, "modulate:a", 1.0, 0.12)
				moved_or_new = true
			elif view.position.distance_to(target) > 0.5:
				var t_move := view.create_tween()
				t_move.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				t_move.tween_property(view, "position", target, 0.16)
				view.modulate.a = 1.0
				moved_or_new = true
			else:
				view.position = target
				view.modulate.a = 1.0
			ordered.append(view)
		if animate and not reduce_motion and moved_or_new:
			_hand_animating = true
			_hand_lock_until = Time.get_ticks_msec() + 175
		elif not animate or reduce_motion:
			_hand_animating = false
			_queued_card_index = -1
	else:
		_hand_animating = false
		_queued_card_index = -1
	_hand_views = ordered
	if _feedback_label != null:
		_feedback_label.text = _feedback_text
		_feedback_label.add_theme_color_override("font_color", _feedback_color)
		_apply_feedback_font(_feedback_text)

func _refresh_log() -> void:
	var count: int = _log_labels.size()
	for i in range(count):
		var idx: int = log_lines.size() - 1 - i
		if idx >= 0:
			_log_labels[i].text = str(log_lines[idx])
			_log_labels[i].add_theme_color_override("font_color", COL_CREAM if i == 0 else COL_MUTED)
		else:
			_log_labels[i].text = ""

func _refresh_buttons() -> void:
	if _end_turn_btn == null:
		return
	var ending: bool = outcome != "" or _ending_turn
	_end_turn_btn.disabled = ending
	var hint_disabled: bool = ending
	var hint_label: String = "힌트 (H)"
	if run_mode and has_node("/root/RunState"):
		var lim: int = RunState.hint_limit()
		if lim >= 0:
			var left: int = maxi(0, int(RunState.hints_remaining))
			hint_label = "힌트 (H) %d/%d" % [left, lim]
			if left <= 0:
				hint_disabled = true
	_hint_btn.text = hint_label
	_hint_btn.disabled = hint_disabled
	_restart_btn.disabled = _ending_turn
