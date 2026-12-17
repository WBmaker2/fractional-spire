# tests/test_improvements.gd — 개선 구현 테스트 (규칙 보조 함수·난이도·오늘의 탑·전이 측정·v1.1 카드)
# 실행: Godot --headless --path . -s res://tests/test_improvements.gd
extends SceneTree

const RUN_SCRIPT := preload("res://scripts/run_state.gd")

var passed := 0
var failed := 0
var db: CardDB

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func frac(num: int, den: int) -> Dictionary:
	return Frac.simplify(num, den)

func is_frac(value: Variant, num: int, den: int) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = value
	return int(d.get("num", -999)) == num and int(d.get("den", -999)) == den

func hand_from(ids: Array) -> Array:
	var out: Array = []
	for id in ids:
		out.append(db.get_card(str(id)))
	return out

func _init() -> void:
	db = CardDB.load_from_file()
	check(db.load_ok, "CardDB 로드")
	_test_max_shield()
	_test_shortfall()
	_test_conversion_and_gap()
	_test_difficulty_daily()
	_test_phase2_and_retry_snapshot()
	_test_reward_tip()
	_test_v11_cards()
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _test_max_shield() -> void:
	# 1/2(1) + 1/3(1) + 1/6(0) = 1, 비용 2 → 최대 1
	var hand := hand_from(["s_half", "s_third", "s_quarter", "s_sixth"])
	var r := BattleRules.max_shield(hand, 2)
	check(is_frac(r.get("total"), 1, 1), "max_shield: 1/2+1/3+1/6 = 1 (got %s)" % str(r.get("total")))
	check((r.get("cards", []) as Array).size() == 3 and int(r.get("aura", -9)) == -1, "max_shield: 카드 3장, 오라 없음")
	# 오라 ×2 포함: 1/2×2 + 1/4 = 5/4 (비용 3)
	var hand2 := hand_from(["s_half", "s_quarter", "r_double"])
	var r2 := BattleRules.max_shield(hand2, 3)
	check(is_frac(r2.get("total"), 5, 4) and int(r2.get("aura", -9)) == 2, "max_shield: 오라 ×2로 5/4")
	check((r2.get("cards", []) as Array).has(0) and (r2.get("cards", []) as Array).has(1), "max_shield: 1/2 + 1/4 카드 포함")
	# 마력 2: 오라+1/2 = 1 (비용 2)이 최대
	var r3 := BattleRules.max_shield(hand2, 2)
	check(is_frac(r3.get("total"), 1, 1) and int(r3.get("aura", -9)) == 2 and (r3.get("cards", []) as Array) == [0], "max_shield: 마력 2 → 1/2×2 = 1")
	# 마력 0: 0비용 1/6만 가능
	var hand0 := hand_from(["s_half", "s_sixth", "s_quarter"])
	var r0 := BattleRules.max_shield(hand0, 0)
	check(is_frac(r0.get("total"), 1, 6) and (r0.get("cards", []) as Array) == [1], "max_shield: 마력 0 → 1/6만")
	# 수호 카드 없음 → 0
	var r_none := BattleRules.max_shield(hand_from(["s_focus", "r_double"]), 3)
	check(is_frac(r_none.get("total"), 0, 1) and (r_none.get("cards", []) as Array).is_empty(), "max_shield: 수호 카드 없으면 0")
	check(is_frac(BattleRules.max_shield([], 3).get("total"), 0, 1), "max_shield: 빈 손패 → 0")
	# 입력 불변
	var before := hand2.duplicate(true)
	BattleRules.max_shield(hand2, 3)
	check(hand2 == before, "max_shield: 손패 불변")

func _test_shortfall() -> void:
	check(is_frac(BattleRules.shortfall(frac(1, 2), frac(5, 6)), 1, 3), "shortfall: 5/6 - 1/2 = 1/3")
	check(is_frac(BattleRules.shortfall(frac(5, 6), frac(5, 6)), 0, 1), "shortfall: 같으면 0")
	check(is_frac(BattleRules.shortfall(frac(1, 1), frac(3, 4)), 0, 1), "shortfall: 넘치면 0")
	check(is_frac(BattleRules.shortfall(Frac.zero(), frac(3, 4)), 3, 4), "shortfall: 0이면 필요량 그대로")

func _test_conversion_and_gap() -> void:
	var p1 := {"base": frac(1, 2)}
	var p2 := {"base": frac(1, 3)}
	var conv: String = BattleRules.conversion_line([p1, p2])
	check(conv == "1/2 + 1/3 = 3/6 + 2/6 = 5/6", "conversion_line: 1/2+1/3 → 3/6+2/6=5/6 (got %s)" % conv)
	var p_aura := {"base": frac(1, 2), "multiplier": 2, "value": frac(1, 1)}
	var p_q := {"base": frac(1, 4)}
	var conv2: String = BattleRules.conversion_line([p_aura, p_q])
	check(conv2 == "1/2 × 2 + 1/4 = 4/4 + 1/4 = 5/4", "conversion_line: 오라 포함 통분 (got %s)" % conv2)
	check(BattleRules.conversion_line([p1, p1]) == "", "conversion_line: 같은 분모는 생략")
	check(BattleRules.conversion_line([p1]) == "" and BattleRules.conversion_line([]) == "", "conversion_line: 1개·빈 목록은 빈 문자열")
	var conv3: String = BattleRules.conversion_line([{"base": frac(5, 4)}, {"base": frac(4, 3)}])
	check(conv3 == "1과 1/4 + 1과 1/3 = 15/12 + 16/12 = 31/12", "conversion_line: 대분수 → 가분수 통분 (got %s)" % conv3)

	var gap1: String = BattleRules.explain_gap(frac(1, 2), frac(3, 4))
	check(gap1 == "공격 3/4 vs 방패 1/2 — 1/2 = 2/4 → 1/4 부족", "explain_gap: 부족 비교 (got %s)" % gap1)
	var gap1b: String = BattleRules.explain_gap(frac(1, 3), frac(3, 4))
	check(gap1b == "공격 3/4 vs 방패 1/3 — 3/4 = 9/12, 1/3 = 4/12 → 5/12 부족", "explain_gap: 양쪽 통분 비교 (got %s)" % gap1b)
	var gap2: String = BattleRules.explain_gap(frac(5, 6), frac(3, 4))
	check(gap2 == "방패 5/6 vs 공격 3/4 — 5/6 = 10/12, 3/4 = 9/12 → 1/12 초과", "explain_gap: 초과 비교 (got %s)" % gap2)
	var gap3: String = BattleRules.explain_gap(frac(1, 4), frac(3, 4))
	check(gap3 == "공격 3/4 vs 방패 1/4 — 1/2 부족", "explain_gap: 같은 분모는 변환 생략 (got %s)" % gap3)
	var gap4: String = BattleRules.explain_gap(frac(1, 2), frac(3, 4), false)
	check(not gap4.contains("9/12") and gap4.contains("1/4 부족"), "explain_gap: can_convert=false면 통분 표기 없음 (got %s)" % gap4)
	check(BattleRules.explain_gap(frac(3, 4), frac(3, 4)) == "", "explain_gap: 같으면 빈 문자열")
	check(BattleRules.explain_gap(Frac.zero(), frac(1, 2)) == "공격 1/2 vs 방패 0 — 1/2 부족", "explain_gap: 방패 0은 불필요한 통분 표기 생략")

func _test_difficulty_daily() -> void:
	var r = RUN_SCRIPT.new()
	r.ensure_dbs()
	# 수련: 하트 6/6, 힌트 무제한
	r.start_new_run(123, "mastery")
	check(r.difficulty == "mastery" and r.hearts == 6 and r.max_hearts == 6 and r.difficulty_label() == "수련", "수련: 하트 6/6")
	check(r.hint_limit() == -1 and r.hints_remaining == -1 and r.use_hint() == true and r.hints_remaining == -1, "수련: 힌트 무제한")
	var res_m: Dictionary = r.on_floor_cleared(1, 5, 3, 2, 0, 1, 0)
	check(int(res_m.get("healed", 0)) == 1 and r.hearts == 6, "수련: 1층 클리어 후 5 → 6 회복")
	# 표준: 5/5
	r.start_new_run(123, "standard")
	check(r.hearts == 5 and r.max_hearts == 5 and r.hint_limit() == -1, "표준: 하트 5/5, 힌트 무제한")
	# 도전: 4/4(최대 5), 힌트 2회
	r.start_new_run(123, "challenge")
	check(r.difficulty == "challenge" and r.hearts == 4 and r.max_hearts == 5, "도전: 시작 하트 4, 최대 5")
	check(r.is_challenge() and r.hint_limit() == 2 and r.hints_remaining == 2, "도전: 힌트 2회 제한")
	check(r.use_hint() == true and r.hints_remaining == 1, "도전: 힌트 1회 사용 → 1 남음")
	check(r.use_hint() == true and r.hints_remaining == 0, "도전: 힌트 2회 사용 → 0 남음")
	check(r.use_hint() == false and r.hints_remaining == 0, "도전: 힌트 소진 후 사용 불가")
	r.start_new_run(123, "unknown_mode")
	check(r.difficulty == "standard" and r.hearts == 5, "알 수 없는 난이도 → 표준")
	# 오늘의 탑: 날짜 키 시드·같은 보상·표준 고정
	check(RUN_SCRIPT.date_to_daily_key("2026-12-18") == "20261218", "날짜 → 오늘의 탑 키 (YYYYMMDD)")
	check(RUN_SCRIPT.date_to_daily_key("bad") == "", "잘못된 날짜 → 빈 키")
	r.start_new_run(-1, "challenge", true, "20261218")
	check(r.daily_mode and r.daily_key == "20261218" and r.run_seed == 20261218, "오늘의 탑: 날짜 키가 시드")
	check(r.difficulty == "standard" and r.hearts == 5 and r.max_hearts == 5, "오늘의 탑: 표준 난이도 고정")
	var offer_a: Array[String] = r.make_reward_offer(1)
	var offer_a2: Array[String] = r.make_reward_offer(2)
	var r2 = RUN_SCRIPT.new()
	r2.ensure_dbs()
	r2.start_new_run(-1, "standard", true, "20261218")
	check(r2.make_reward_offer(1) == offer_a and r2.make_reward_offer(2) == offer_a2, "오늘의 탑: 같은 날짜 → 같은 보상")
	check(r.floor_seed(1) == r2.floor_seed(1), "오늘의 탑: 같은 층 시드")
	var r3 = RUN_SCRIPT.new()
	r3.ensure_dbs()
	r3.start_new_run(-1, "standard", true, "20261219")
	check(r3.make_reward_offer(1) != offer_a or r3.floor_seed(1) != r.floor_seed(1), "오늘의 탑: 다른 날짜 → 다른 시드/보상")
	# 도전 모드: 스냅샷에 힌트 횟수 포함, 재도전 시 복원
	r.start_new_run(55, "challenge")
	check(r.hints_remaining == 2, "도전 시작 스냅샷: 힌트 2")
	r.use_hint()
	r.on_floor_cleared(1, 4, 2, 1, 0, 1, 1)
	r.choose_reward(r.pending_rewards[0])
	r.advance_to_next_floor()
	check(r.hints_remaining == 1 and r.floor_num == 2 and int(r.floor_snapshot.get("hints_remaining", -1)) == 1, "2층 스냅샷: 남은 힌트 1회 유지")
	r.use_hint()
	check(r.hints_remaining == 0, "2층에서 힌트 사용 → 0 (런 전체 2회 제한)")
	r.retry_floor()
	check(r.floor_num == 2 and r.hints_remaining == 1 and r.difficulty == "challenge" and r.max_hearts == 5, "재도전: 2층 시작 남은 힌트 1회·난이도 복원")
	# 결과에 난이도 표시
	var fin: Dictionary = r.record_final_clear()
	check(str(fin.get("difficulty_label", "")) == "도전" and bool(fin.get("daily_mode", true)) == false, "최종 결과에 난이도·오늘의 탑 여부 포함")
	for x in [r, r2, r3]:
		x.free()

func _test_phase2_and_retry_snapshot() -> void:
	var r = RUN_SCRIPT.new()
	r.ensure_dbs()
	r.start_new_run(77, "standard")
	check(r.phase2_first_try_success == 0 and r.phase2_first_try_total == 0, "새 런: 2페 첫 시도 0/0")
	r.record_phase2_attempt(true)
	r.record_phase2_attempt(false)
	r.record_phase2_attempt(true)
	check(r.phase2_first_try_success == 2 and r.phase2_first_try_total == 3, "2페 첫 시도 기록: 2/3")
	# 스냅샷 복원: 층 시작 시점(0/0)으로 되돌아감
	r.on_floor_failed({"perfect": 1, "over": 0, "under": 2})
	r.retry_floor()
	check(r.phase2_first_try_success == 0 and r.phase2_first_try_total == 0, "재도전: 2페 첫 시도 스냅샷 복원")
	# 보스 층 진입 후 다시 1/2 회복 → advance_to_next_floor와 무관하게 최종 결과에 포함
	r.record_phase2_attempt(true)
	r.record_phase2_attempt(false)
	r.hearts = 4
	var fin: Dictionary = r.record_final_clear()
	check(int(fin.get("phase2_first_try_success", -1)) == 1 and int(fin.get("phase2_first_try_total", -1)) == 2, "최종 결과에 2페 첫 시도 1/2 포함")
	r.free()

func _test_reward_tip() -> void:
	var r = RUN_SCRIPT.new()
	r.ensure_dbs()
	r.start_new_run(321, "standard")
	# 수호 카드 보상은 첫 턴 설명 대상이 아님
	r.pending_rewards.clear()
	r.pending_rewards.append("r_eighth")
	check(r.choose_reward("r_eighth") == true and r.pending_card_tip.is_empty(), "수호 카드 보상은 소담 카드 설명 예약 없음")
	# 처음 얻은 오라 카드 → 다음 층 첫 턴 설명 예약
	r.pending_rewards.clear()
	r.pending_rewards.append("r_double")
	check(r.choose_reward("r_double") == true and r.pending_card_tip == "r_double", "오라 카드 첫 획득 → pending_card_tip 예약")
	r.advance_to_next_floor()
	check(str(r.floor_snapshot.get("pending_card_tip", "")) == "r_double", "층 스냅샷에 pending_card_tip 포함")
	var taken: String = r.take_pending_card_tip()
	check(taken == "r_double" and r.pending_card_tip.is_empty(), "take_pending_card_tip: 한 번 꺼내면 비움")
	check(r.take_pending_card_tip() == "", "예약 없으면 빈 문자열")
	r.retry_floor()
	check(r.pending_card_tip == "r_double", "재도전: 스냅샷의 카드 설명 예약 복원")
	# 드로우 카드 첫 획득도 예약
	r.pending_rewards.clear()
	r.pending_rewards.append("r_twin_runes")
	check(r.choose_reward("r_twin_runes") == true and r.pending_card_tip == "r_twin_runes", "드로우 카드 첫 획득 → pending_card_tip 예약")
	r.free()

func _test_v11_cards() -> void:
	# 5/8 + 1/8 = 3/4 (비용 2 + 0)
	var state := {"shield": Frac.zero(), "multiplier": 1, "energy": 2, "draw_pending": 0}
	state = BattleRules.apply_card(state, db.get_card("r_five_eighths"))
	state = BattleRules.apply_card(state, db.get_card("r_eighth"))
	check(is_frac(state.get("shield"), 3, 4) and int(state.get("energy", -1)) == 0, "5/8 + 1/8 = 3/4, 마력 0")
	# 힌트 탐색: 3/4 목표, [5/8, 1/8] → exact
	var hand := hand_from(["r_five_eighths", "r_eighth"])
	var hint: Dictionary = BattleRules.find_exact_subsets(hand, 2, frac(3, 4))
	check(str(hint.get("status", "")) == "exact" and is_frac(hint.get("total"), 3, 4), "힌트: 5/8 + 1/8 = 3/4 exact")
	check(BattleRules.combo_energy(hand, hint) == 2, "힌트: 5/8 + 1/8 비용 2")
	# 쌍둥이 룬: 드로우 2, 비용 1
	var s2: Dictionary = BattleRules.apply_card({"shield": Frac.zero(), "multiplier": 1, "energy": 3, "draw_pending": 0}, db.get_card("r_twin_runes"))
	check(int(s2.get("draw_pending", 0)) == 2 and int(s2.get("energy", -1)) == 2, "쌍둥이 룬: 드로우 2, 비용 1")
	# 같은 분모 8 가문: 5/8 + 3/8 = 1 (비용 4)
	var s3 := {"shield": Frac.zero(), "multiplier": 1, "energy": 4, "draw_pending": 0}
	s3 = BattleRules.apply_card(s3, db.get_card("r_five_eighths"))
	s3 = BattleRules.apply_card(s3, db.get_card("r_three_eighths"))
	check(is_frac(s3.get("shield"), 1, 1), "5/8 + 3/8 = 1 (마력 4)")
