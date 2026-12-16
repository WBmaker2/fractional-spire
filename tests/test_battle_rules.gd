# tests/test_battle_rules.gd — BattleRules 순수 함수 테스트 (Phase 2 Step 2.2)
# 실행: Godot --headless --path . -s res://tests/test_battle_rules.gd
extends SceneTree

var passed := 0
var failed := 0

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

func check_defense(shield_num: int, shield_den: int, intent_num: int, intent_den: int, want_result: String, diff_num: int, diff_den: int, absorb_num: int, absorb_den: int, msg: String) -> void:
	var r := BattleRules.resolve_defense(frac(shield_num, shield_den), frac(intent_num, intent_den))
	check(str(r.get("result", "")) == want_result, "%s: result=%s (got %s)" % [msg, want_result, str(r.get("result", ""))])
	check(is_frac(r.get("diff"), diff_num, diff_den), "%s: diff %d/%d (got %s)" % [msg, diff_num, diff_den, str(r.get("diff"))])
	check(is_frac(r.get("absorb"), absorb_num, absorb_den), "%s: absorb %d/%d (got %s)" % [msg, absorb_num, absorb_den, str(r.get("absorb"))])

func fresh_state(energy: int = 3, shield_num: int = 0, shield_den: int = 1, mult: int = 1) -> Dictionary:
	return {"shield": frac(shield_num, shield_den), "multiplier": mult, "energy": energy, "draw_pending": 0}

func _init() -> void:
	_test_defense()
	_test_next_intent()
	_test_apply_card_with_data()
	_test_apply_card_errors_and_immutability()
	_test_stars()
	_test_formula_and_keys()
	_test_rewards()
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _test_defense() -> void:
	# 완벽 방어
	check_defense(5, 6, 5, 6, "perfect", 0, 1, 0, 1, "5/6 vs 5/6")
	check_defense(10, 12, 5, 6, "perfect", 0, 1, 0, 1, "10/12 vs 5/6(약분 전)")
	check_defense(0, 1, 0, 1, "perfect", 0, 1, 0, 1, "0 vs 0")
	# 방어 실패(부족)
	check_defense(3, 4, 5, 6, "under", 1, 12, 0, 1, "3/4 vs 5/6 → 1/12 부족")
	check_defense(0, 1, 1, 2, "under", 1, 2, 0, 1, "0 vs 1/2 → 1/2 부족")
	check_defense(5, 4, 4, 3, "under", 1, 12, 0, 1, "1과 1/4 vs 1과 1/3 → 1/12 부족")
	check_defense(1, 1, 5, 4, "under", 1, 4, 0, 1, "1 vs 1과 1/4 → 1/4 부족")
	# 과잉 방어(초과분 = 흡수)
	check_defense(1, 1, 5, 6, "over", 1, 6, 1, 6, "1 vs 5/6 → 1/6 초과·흡수")
	check_defense(5, 4, 3, 4, "over", 1, 2, 1, 2, "1과 1/4 vs 3/4 → 1/2 초과·흡수")
	check_defense(7, 6, 1, 1, "over", 1, 6, 1, 6, "1과 1/6 vs 1 → 1/6 초과·흡수")
	check_defense(5, 6, 3, 4, "over", 1, 12, 1, 12, "5/6 vs 3/4 → 1/12 초과·흡수")

func _test_next_intent() -> void:
	check(is_frac(BattleRules.next_intent(frac(3, 4), frac(1, 4)), 1, 1), "다음 의도 3/4 + 흡수 1/4 = 1")
	check(is_frac(BattleRules.next_intent(frac(5, 6), frac(0, 1)), 5, 6), "다음 의도 5/6 + 흡수 0 = 5/6")
	check(is_frac(BattleRules.next_intent(frac(1, 2), frac(1, 12)), 7, 12), "다음 의도 1/2 + 흡수 1/12 = 7/12")
	check(is_frac(BattleRules.next_intent(frac(5, 4), frac(1, 12)), 4, 3), "다음 의도 1과 1/4 + 흡수 1/12 = 1과 1/3")
	check(is_frac(BattleRules.next_intent(frac(3, 4), frac(1, 12)), 5, 6), "다음 의도 3/4 + 흡수 1/12 = 5/6")

func _test_apply_card_with_data() -> void:
	var db := CardDB.load_from_file()
	# 기본 수호 카드 사용
	var r := BattleRules.apply_card(fresh_state(3), db.get_card("s_half"))
	check(not r.has("error"), "s_half 사용 성공")
	check(is_frac(r.get("shield"), 1, 2) and int(r.get("energy", -1)) == 2 and int(r.get("multiplier", 0)) == 1, "s_half: 방패 1/2, 마력 2, 배수 1")
	# 누적: 1/2 + 1/3 = 5/6
	r = BattleRules.apply_card(r, db.get_card("s_third"))
	check(is_frac(r.get("shield"), 5, 6) and int(r.get("energy", -1)) == 1, "1/2 + 1/3: 방패 5/6, 마력 1")
	# 오라 ×2 → 1/4가 1/2로
	var s := fresh_state(3)
	s = BattleRules.apply_card(s, db.get_card("r_double"))
	check(int(s.get("multiplier", 0)) == 2 and int(s.get("energy", -1)) == 2, "통분의 지팡이: 배수 2, 마력 2")
	s = BattleRules.apply_card(s, db.get_card("s_quarter"))
	check(is_frac(s.get("shield"), 1, 2) and int(s.get("multiplier", 0)) == 1 and int(s.get("energy", -1)) == 1, "오라 ×2로 1/4 → 1/2, 배수 소모")
	# 오라 ×2 → 1/2가 1로
	s = BattleRules.apply_card(BattleRules.apply_card(fresh_state(3), db.get_card("r_double")), db.get_card("s_half"))
	check(is_frac(s.get("shield"), 1, 1) and int(s.get("energy", -1)) == 1, "오라 ×2로 1/2 → 1, 마력 1")
	# 오라 ×3 → 1/4가 3/4로
	s = BattleRules.apply_card(BattleRules.apply_card(fresh_state(3), db.get_card("r_triple")), db.get_card("s_quarter"))
	check(is_frac(s.get("shield"), 3, 4) and int(s.get("energy", -1)) == 0 and int(s.get("multiplier", 0)) == 1, "삼중 통분 ×3으로 1/4 → 3/4, 마력 0")
	# 오라 2장 덮어쓰기: ×3 다음 ×2 → 마지막 배수 2
	s = fresh_state(4)
	s = BattleRules.apply_card(s, db.get_card("r_triple"))
	s = BattleRules.apply_card(s, db.get_card("r_double"))
	check(int(s.get("multiplier", 0)) == 2 and int(s.get("energy", -1)) == 1, "오라 덮어쓰기: ×3 다음 ×2 → 배수 2, 마력 1")
	s = BattleRules.apply_card(s, db.get_card("s_half"))
	check(is_frac(s.get("shield"), 1, 1) and int(s.get("energy", -1)) == 0, "덮어쓴 배수 ×2가 1/2에 적용 → 1 (×4 아님)")
	# 반대 순서: ×2 다음 ×3 → 3
	s = fresh_state(4)
	s = BattleRules.apply_card(s, db.get_card("r_double"))
	s = BattleRules.apply_card(s, db.get_card("r_triple"))
	check(int(s.get("multiplier", 0)) == 3, "오라 덮어쓰기: ×2 다음 ×3 → 배수 3")
	# 배수는 다음 수호 카드 1장에만
	s = fresh_state(3)
	s = BattleRules.apply_card(s, db.get_card("r_double"))
	s = BattleRules.apply_card(s, db.get_card("s_half"))
	s = BattleRules.apply_card(s, db.get_card("s_quarter"))
	check(is_frac(s.get("shield"), 5, 4) and int(s.get("multiplier", 0)) == 1 and int(s.get("energy", -1)) == 0, "×2 1/2(→1) + 1/4 = 5/4, 두 번째 카드는 배수 없음")
	# 0비용 1/6은 마력 0에서도 사용 가능
	s = BattleRules.apply_card(fresh_state(0), db.get_card("s_sixth"))
	check(is_frac(s.get("shield"), 1, 6) and int(s.get("energy", -1)) == 0, "0비용 1/6은 마력 0에서 사용 가능")
	# 드로우 카드: draw_pending, 마력·방패 변화 없음
	s = BattleRules.apply_card(fresh_state(0), db.get_card("s_focus"))
	check(int(s.get("draw_pending", 0)) == 1 and int(s.get("energy", -1)) == 0 and is_frac(s.get("shield"), 0, 1), "집중의 룬: draw_pending 1, 마력·방패 유지")
	s = BattleRules.apply_card(s, db.get_card("r_focus"))
	check(int(s.get("draw_pending", 0)) == 2, "드로우 카드 2장 → draw_pending 누적 2")
	# 조합: 5/4 = 1/2 + 1/2 + 1/4
	s = fresh_state(3)
	for id in ["s_half", "s_half", "s_quarter"]:
		s = BattleRules.apply_card(s, db.get_card(id))
	check(is_frac(s.get("shield"), 5, 4) and int(s.get("energy", -1)) == 0, "1/2 + 1/2 + 1/4 = 5/4 (마력 0)")
	# 조합: 1 = 1/2 + 1/3 + 1/6 (마력 2)
	s = fresh_state(3)
	for id in ["s_half", "s_third", "s_sixth"]:
		s = BattleRules.apply_card(s, db.get_card(id))
	check(is_frac(s.get("shield"), 1, 1) and int(s.get("energy", -1)) == 1, "1/2 + 1/3 + 1/6 = 1 (마력 1 남음)")
	# 조합: 7/6 = 1/2 + 1/2 + 1/6
	s = fresh_state(3)
	for id in ["s_half", "s_half", "s_sixth"]:
		s = BattleRules.apply_card(s, db.get_card(id))
	check(is_frac(s.get("shield"), 7, 6) and int(s.get("energy", -1)) == 1, "1/2 + 1/2 + 1/6 = 7/6")
	# 보상 카드: 2/3, 3/4, 5/6, 1
	s = BattleRules.apply_card(fresh_state(2), db.get_card("r_two_thirds"))
	check(is_frac(s.get("shield"), 2, 3) and int(s.get("energy", -1)) == 0, "2/3 수호진: 방패 2/3, 마력 0")
	s = BattleRules.apply_card(fresh_state(2), db.get_card("r_three_quarters"))
	check(is_frac(s.get("shield"), 3, 4), "3/4 수호진: 방패 3/4")
	s = BattleRules.apply_card(fresh_state(2), db.get_card("r_five_sixths"))
	check(is_frac(s.get("shield"), 5, 6), "5/6 수호진: 방패 5/6")
	s = BattleRules.apply_card(fresh_state(2), db.get_card("r_whole"))
	check(is_frac(s.get("shield"), 1, 1), "온전한 수호진: 방패 1")
	s = BattleRules.apply_card(fresh_state(3), db.get_card("r_five_quarters"))
	check(is_frac(s.get("shield"), 5, 4) and int(s.get("energy", -1)) == 0, "1과 1/4 수호진: 방패 5/4, 마력 0")

func _test_apply_card_errors_and_immutability() -> void:
	var db := CardDB.load_from_file()
	var e0 := BattleRules.apply_card(fresh_state(0), db.get_card("s_half"))
	check(str(e0.get("error", "")) == "no_energy", "마력 0에서 비용 1 카드 → no_energy")
	check(not e0.has("shield"), "오류 결과는 새 state가 아님")
	var e1 := BattleRules.apply_card(fresh_state(1), db.get_card("r_triple"))
	check(str(e1.get("error", "")) == "no_energy", "마력 1에서 비용 2 오라 → no_energy")
	var e2 := BattleRules.apply_card(fresh_state(3), {})
	check(str(e2.get("error", "")) == "invalid_card", "빈 카드 → invalid_card")
	var e3 := BattleRules.apply_card(fresh_state(3), {"kind": "attack", "cost": 0})
	check(str(e3.get("error", "")) == "invalid_card", "알 수 없는 kind → invalid_card")
	var e4 := BattleRules.apply_card(fresh_state(3), {"kind": "shield", "num": 1, "den": 2, "cost": -1})
	check(str(e4.get("error", "")) == "invalid_card", "음수 비용 카드 → invalid_card")
	# 원본 state 불변
	var original := fresh_state(3)
	var snapshot := original.duplicate(true)
	var next := BattleRules.apply_card(original, db.get_card("s_half"))
	check(original == snapshot, "apply_card는 원본 state를 바꾸지 않음")
	check(next != original, "apply_card는 새 state를 반환")
	# 상태에 shield/multiplier/draw_pending이 없어도 기본값으로 동작
	var minimal: Dictionary = {"energy": 3}
	var m := BattleRules.apply_card(minimal, db.get_card("s_quarter"))
	check(is_frac(m.get("shield"), 1, 4) and int(m.get("multiplier", 0)) == 1 and int(m.get("draw_pending", -1)) == 0, "최소 state에서도 shield/multiplier/draw_pending 기본값 생성")
	check(not minimal.has("shield") and not minimal.has("multiplier"), "최소 state도 원본은 그대로")

func _test_stars() -> void:
	check(BattleRules.stars_for(false, 5) == 0, "보스 미격파 → 별 0")
	check(BattleRules.stars_for(true, 5) == 3, "보스 격파 + 하트 5 → ★★★")
	check(BattleRules.stars_for(true, 4) == 2, "보스 격파 + 하트 4 → ★★☆")
	check(BattleRules.stars_for(true, 3) == 1, "보스 격파 + 하트 3 → ★☆☆")
	check(BattleRules.stars_for(true, 1) == 1, "보스 격파 + 하트 1 → ★☆☆")

func _test_formula_and_keys() -> void:
	var p_a := {"base": frac(1, 2)}
	var p_b := {"base": frac(1, 3)}
	var p_q := {"base": frac(1, 4)}
	check(BattleRules.build_formula([p_a, p_b]) == "1/2 + 1/3 = 5/6", "공식 1/2 + 1/3 = 5/6")
	check(BattleRules.build_formula([p_a, p_a, p_q]) == "1/2 + 1/2 + 1/4 = 1과 1/4", "공식 1/2 + 1/2 + 1/4 = 1과 1/4")
	var p_aura := {"base": frac(1, 2), "multiplier": 2}
	check(BattleRules.build_formula([p_aura, p_q]) == "1/2 × 2 + 1/4 = 1과 1/4", "공식 1/2 × 2 + 1/4 = 1과 1/4")
	check(BattleRules.build_formula([{"base": frac(1, 4), "multiplier": 3}]) == "1/4 × 3 = 3/4", "공식 1/4 × 3 = 3/4")
	check(BattleRules.build_formula([]) == "0", "빈 공식은 0")
	check(BattleRules.build_sum_key([p_a, p_b]) == "1/2+1/3=5/6", "도감 키 1/2+1/3=5/6")
	check(BattleRules.build_sum_key([p_a, p_a, p_q]) == "1/2+1/2+1/4=5/4", "도감 키 1/2+1/2+1/4=5/4")
	check(BattleRules.build_sum_key([p_aura, p_q]) == "1+1/4=5/4", "도감 키(오라) 1+1/4=5/4")
	check(BattleRules.build_sum_key([]) == "", "빈 도감 키")

func _test_rewards() -> void:
	var db := CardDB.load_from_file()
	var pool: Array = []
	for id in db.reward_ids():
		pool.append(db.get_card(id))
	var rng1 := RandomNumberGenerator.new()
	rng1.seed = 777
	var first := BattleRules.draw_reward_cards(pool, db.weights_for("floor1"), rng1, 3)
	check(first.size() == 3, "보상 3장 뽑기")
	check(first.size() == _unique_count(first), "보상 3장 중복 없음")
	var all_in_pool := true
	for id in first:
		if not db.reward_ids().has(id):
			all_in_pool = false
	check(all_in_pool, "보상 카드는 보상 풀 안에서만")
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 777
	var second := BattleRules.draw_reward_cards(pool, db.weights_for("floor1"), rng2, 3)
	check(first == second, "같은 시드 → 같은 보상 3장")
	var rng3 := RandomNumberGenerator.new()
	rng3.seed = 778
	var third := BattleRules.draw_reward_cards(pool, db.weights_for("floor1"), rng3, 3)
	check(third.size() == 3 and third.size() == _unique_count(third), "다른 시드도 중복 없는 3장")
	# 2층 가중치로도 정상 동작
	var rng4 := RandomNumberGenerator.new()
	rng4.seed = 42
	var floor2 := BattleRules.draw_reward_cards(pool, db.weights_for("floor2"), rng4, 3)
	check(floor2.size() == 3 and floor2.size() == _unique_count(floor2), "2층 가중치로 보상 3장")
	# 희귀도 가중치: 희귀만 100%면 희귀 카드부터
	var custom: Array = [
		{"id": "c1", "rarity": "common"},
		{"id": "u1", "rarity": "uncommon"},
		{"id": "r1", "rarity": "rare"},
		{"id": "r2", "rarity": "rare"},
	]
	var rng5 := RandomNumberGenerator.new()
	rng5.seed = 5
	var rare_pick := BattleRules.draw_reward_cards(custom, {"common": 0, "uncommon": 0, "rare": 100}, rng5, 2)
	check(rare_pick.size() == 2 and rare_pick.has("r1") and rare_pick.has("r2"), "희귀 가중 100 → 희귀 2장")
	var rng6 := RandomNumberGenerator.new()
	rng6.seed = 6
	var fallback := BattleRules.draw_reward_cards(custom, {"common": 0, "uncommon": 0, "rare": 100}, rng6, 3)
	check(fallback.size() == 3 and fallback.size() == _unique_count(fallback) and fallback.has("r1") and fallback.has("r2"), "희귀 소진 후 남은 카드에서 대체")
	# 풀보다 많이 뽑기 → 풀 전체를 중복 없이
	var rng7 := RandomNumberGenerator.new()
	rng7.seed = 7
	var all_pick := BattleRules.draw_reward_cards(custom, {"common": 1, "uncommon": 1, "rare": 1}, rng7, 10)
	check(all_pick.size() == 4 and all_pick.size() == _unique_count(all_pick), "풀보다 많이 요청하면 풀 전체")
	# 가중치 합 0 → 남은 카드 균등 선택, 중복 없음
	var rng8 := RandomNumberGenerator.new()
	rng8.seed = 8
	var zero_w := BattleRules.draw_reward_cards(custom, {"common": 0, "uncommon": 0, "rare": 0}, rng8, 3)
	check(zero_w.size() == 3 and zero_w.size() == _unique_count(zero_w), "가중치 0이어도 중복 없이 뽑기")
	# 같은 시드 반복 재현 (20회)
	var reproducible := true
	for s in range(1, 21):
		var ra := RandomNumberGenerator.new()
		ra.seed = s * 101
		var rb := RandomNumberGenerator.new()
		rb.seed = s * 101
		if BattleRules.draw_reward_cards(pool, db.weights_for("floor1"), ra, 3) != BattleRules.draw_reward_cards(pool, db.weights_for("floor1"), rb, 3):
			reproducible = false
	check(reproducible, "시드 20개에서 보상 뽑기 재현성")

func _unique_count(items: Array) -> int:
	var seen: Dictionary = {}
	for item in items:
		seen[item] = true
	return seen.size()
