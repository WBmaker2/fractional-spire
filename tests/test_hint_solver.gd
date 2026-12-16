# tests/test_hint_solver.gd — find_exact_subsets(힌트 조합 탐색) 테스트 (Phase 2 Step 2.3)
# 실행: Godot --headless --path . -s res://tests/test_hint_solver.gd
extends SceneTree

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
	var hand: Array = []
	for id in ids:
		hand.append(db.get_card(str(id)))
	return hand

func cards_eq(result: Dictionary, expected: Array) -> bool:
	var got: Array = result.get("cards", [])
	if got.size() != expected.size():
		return false
	for i in got.size():
		if int(got[i]) != int(expected[i]):
			return false
	return true

func _init() -> void:
	db = CardDB.load_from_file()
	_test_exact_simple()
	_test_aura_exact()
	_test_min_over()
	_test_none()
	_test_energy_limits()
	_test_ranking()
	_test_aura_rules()
	_test_edge_cases()
	_test_all_enemy_intents_reachable()
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _test_exact_simple() -> void:
	# 5/6 → 1/2 + 1/3
	var hand := hand_from(["s_half", "s_third", "s_quarter", "s_sixth", "s_focus"])
	var r := BattleRules.find_exact_subsets(hand, 3, frac(5, 6))
	check(str(r.get("status", "")) == "exact", "5/6 → exact")
	check(cards_eq(r, [0, 1]), "5/6 → 카드 0(1/2) + 1(1/3) (got %s)" % str(r.get("cards")))
	check(int(r.get("aura", -2)) == -1, "5/6 → 오라 없음")
	check(is_frac(r.get("total"), 5, 6) and is_frac(r.get("excess"), 0, 1), "5/6 → total 5/6, excess 0")
	check(BattleRules.combo_energy(hand, r) == 2, "5/6 조합 비용 2")

	# 3/4 → 1/2 + 1/4 (3/4 손패)
	hand = hand_from(["s_quarter", "s_half", "s_third", "s_quarter", "s_focus"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(3, 4))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0, 1]) and is_frac(r.get("total"), 3, 4), "3/4 → 1/4(0) + 1/2(1)")

	# 1 = 1/2 + 1/3 + 1/6 (비용 2) — 1/2 + 1/4 + 1/4(비용 3)보다 저렴
	hand = hand_from(["s_half", "s_third", "s_sixth", "s_quarter", "s_quarter"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(1, 1))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0, 1, 2]), "1 → 1/2+1/3+1/6 (비용 2 우선)")
	check(BattleRules.combo_energy(hand, r) == 2, "1 조합 비용 2")

	# 7/6 = 1/2 + 1/2 + 1/6 (비용 2)
	hand = hand_from(["s_half", "s_half", "s_sixth", "s_focus", "s_quarter"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(7, 6))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0, 1, 2]) and is_frac(r.get("total"), 7, 6), "7/6 → 1/2+1/2+1/6")

	# 4/3 = 1/2 + 1/2 + 1/3 (비용 3)
	hand = hand_from(["s_half", "s_half", "s_third", "s_quarter", "s_sixth"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(4, 3))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0, 1, 2]) and is_frac(r.get("total"), 4, 3), "4/3 → 1/2+1/2+1/3")

	# 1/2 → 1/2 (비용 1)
	hand = hand_from(["s_half", "s_quarter", "s_third", "s_sixth", "s_focus"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(1, 2))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0]) and is_frac(r.get("total"), 1, 2), "1/2 → 1/2 카드 1장")

func _test_aura_exact() -> void:
	# 1과 1/4 → 지팡이 + 1/2 + 1/4 (1/2×2 + 1/4 = 5/4, 비용 3)
	var hand := hand_from(["s_half", "s_quarter", "r_double", "s_focus"])
	var r := BattleRules.find_exact_subsets(hand, 3, frac(5, 4))
	check(str(r.get("status", "")) == "exact", "1과 1/4 → 오라 포함 exact")
	check(cards_eq(r, [0, 1]) and int(r.get("aura", -2)) == 2, "1과 1/4 → 1/2(0)+1/4(1), 오라(2) (got cards %s aura %s)" % [str(r.get("cards")), str(r.get("aura"))])
	check(is_frac(r.get("total"), 5, 4) and is_frac(r.get("excess"), 0, 1), "오라 조합 total 5/4")
	check(BattleRules.combo_energy(hand, r) == 3, "지팡이 조합 비용 3")

	# 오라는 가장 큰 수호 카드에 적용: 1/4, 1/2 + 지팡이, need 1 → 1/2×2 = 1
	hand = hand_from(["s_quarter", "s_half", "r_double"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(1, 1))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [1]) and int(r.get("aura", -2)) == 2, "오라는 가장 큰 카드(1/2)에 → 1/2×2 = 1")
	check(is_frac(r.get("total"), 1, 1), "오라 total 1")

	# 오라 ×3 포함: 1/4×3 = 3/4 (비용 3)
	hand = hand_from(["s_quarter", "s_quarter", "r_triple"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(3, 4))
	# 오라 없이 1/4+1/4 = 1/2 < 3/4, 오라로 1/4(0) 하나만 ×3 = 3/4 (비용 1+2=3) → 카드 1장 + 오라
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0]) and int(r.get("aura", -2)) == 2, "삼중 통분: 1/4×3 = 3/4 (카드 1장 + 오라)")
	check(BattleRules.combo_energy(hand, r) == 3, "삼중 통분 조합 비용 3")

	# 1/2 + 1/4 + 지팡이(×2)로 5/4: 5/4 = 1/2×2 + 1/4 vs 1/2 + 1/4×2 → 큰 카드(1/2)에 ×2
	hand = hand_from(["s_quarter", "s_half", "r_double"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(5, 4))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0, 1]) and int(r.get("aura", -2)) == 2 and is_frac(r.get("total"), 5, 4), "1/2(1)+1/4(0) + 지팡이 → 5/4")

func _test_min_over() -> void:
	# 3/4을 맞출 수 없을 때 최소 초과: 1/2 + 1/3 = 5/6 (초과 1/12)
	var hand := hand_from(["s_half", "s_half", "s_third"])
	var r := BattleRules.find_exact_subsets(hand, 3, frac(3, 4))
	check(str(r.get("status", "")) == "min_over", "3/4 손패 [1/2,1/2,1/3] → min_over")
	check(cards_eq(r, [0, 2]), "최소 초과 조합은 1/2(0) + 1/3(2) (got %s)" % str(r.get("cards")))
	check(is_frac(r.get("total"), 5, 6) and is_frac(r.get("excess"), 1, 12), "total 5/6, excess 1/12")

	# 6분원만 여럿: 5/6 목표, [1/6, 1/6, 1/6] → 1/2 (부족) → none
	hand = hand_from(["s_sixth", "s_sixth", "s_sixth"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(5, 6))
	check(str(r.get("status", "")) == "none", "1/6×3 = 1/2 < 5/6 → none")

	# 최소 초과가 여럿이면 비용이 작은 것: 5/6 목표, [1/4, 1/4, 1/4, 1/2, 1/2]? 1/4×3=3/4, 1/2+1/4=3/4, 1/2+1/2=1(초과 1/6)...
	# [1/2(cost1), 1/2(cost1), 1/3(cost1), 1/6(cost0)] need 3/4: 1/2+1/3=5/6 excess 1/12 cost2; 1/2+1/2+1/6=7/6 excess 5/12; 1/3+1/2... → 5/6
	hand = hand_from(["s_half", "s_half", "s_third", "s_sixth"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(3, 4))
	check(str(r.get("status", "")) == "min_over" and cards_eq(r, [0, 2]) and is_frac(r.get("excess"), 1, 12), "최소 초과 tie → 더 작은 초과 우선")

	# 1과 1/4 목표, [1/2, 1/2, 1/3] → 1/2+1/2+1/3 = 4/3 (초과 1/12)
	hand = hand_from(["s_half", "s_half", "s_third"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(5, 4))
	check(str(r.get("status", "")) == "min_over" and cards_eq(r, [0, 1, 2]) and is_frac(r.get("total"), 4, 3) and is_frac(r.get("excess"), 1, 12), "1과 1/4 목표 → 4/3, 초과 1/12")

func _test_none() -> void:
	# 방어 불가: [1/6]만으로 5/6
	var hand := hand_from(["s_sixth"])
	var r := BattleRules.find_exact_subsets(hand, 3, frac(5, 6))
	check(str(r.get("status", "")) == "none", "1/6만으로 5/6 → none")
	check((r.get("cards", []) as Array).is_empty() and int(r.get("aura", 0)) == -1 and is_frac(r.get("total"), 0, 1) and is_frac(r.get("excess"), 0, 1), "none 결과는 빈 카드·total 0")
	# 빈 손패
	r = BattleRules.find_exact_subsets([], 3, frac(1, 2))
	check(str(r.get("status", "")) == "none", "빈 손패 → none")
	# 수호 카드 없이 드로우·오라만
	hand = hand_from(["s_focus", "r_double", "r_triple"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(1, 2))
	check(str(r.get("status", "")) == "none", "수호 카드가 없으면 none")

func _test_energy_limits() -> void:
	# 마력 2로 5/4: 1/2+1/2+1/3(비용 3, 합 4/3)은 마력 초과로 제외 → 막을 수 없음
	var hand := hand_from(["s_half", "s_half", "s_third"])
	var r := BattleRules.find_exact_subsets(hand, 2, frac(5, 4))
	check(str(r.get("status", "")) == "none", "마력 2: 비용 3 조합(4/3) 제외 → none (got %s)" % str(r))
	# 같은 손패라도 마력 3이면 1/2+1/2+1/3 = 4/3 → 최소 초과 1/12
	r = BattleRules.find_exact_subsets(hand, 3, frac(5, 4))
	check(str(r.get("status", "")) == "min_over" and cards_eq(r, [0, 1, 2]) and is_frac(r.get("total"), 4, 3) and is_frac(r.get("excess"), 1, 12), "같은 손패 마력 3: 1/2+1/2+1/3 = 4/3, 초과 1/12")

	# 마력 3 + 지팡이: 5/4 = 1/2 + 1/4 + 지팡이 (비용 3) — 정확 조합 존재
	hand = hand_from(["s_half", "s_quarter", "r_double"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(5, 4))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0, 1]) and int(r.get("aura", -2)) == 2, "마력 3 + 지팡이 → 1/2 + 1/4 + 지팡이 = 5/4")
	# 같은 손패라도 마력 2면 지팡이 조합(비용 3) 불가 → 1/2+1/4 = 3/4 < 5/4 → none (초과 조합 없음)
	r = BattleRules.find_exact_subsets(hand, 2, frac(5, 4))
	check(str(r.get("status", "")) == "none", "마력 2 + 지팡이: 비용 3 조합 제외 → none")

	# 마력 0: 0비용 1/6만 사용 가능
	hand = hand_from(["s_sixth", "s_half"])
	r = BattleRules.find_exact_subsets(hand, 0, frac(1, 6))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0]), "마력 0에서도 0비용 1/6 조합 가능")
	r = BattleRules.find_exact_subsets(hand, 0, frac(1, 2))
	check(str(r.get("status", "")) == "none", "마력 0에서 비용 1 카드 제외 → none")

	# 마력 3에서 3장 모두 필요: 1/2 + 1/2 + 1/4 = 5/4 (비용 3)
	hand = hand_from(["s_half", "s_half", "s_quarter", "r_double"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(5, 4))
	# 비용 3·항목 3개 동률: 오라 없는 [0,1,2]를 우선
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0, 1, 2]) and int(r.get("aura", -2)) == -1, "비용·항목 수 동률이면 오라 없는 조합 우선")
	# 오라를 쓴 2장+오라 조합(1/2 + 1/4 + 지팡이)도 5/4지만 항목 수 3으로 동률 → 오라 없는 쪽
	hand = hand_from(["s_half", "s_quarter", "r_double"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(5, 4))
	check(str(r.get("status", "")) == "exact" and int(r.get("aura", -2)) == 2, "오라 조합만 가능하면 오라 사용")

func _test_ranking() -> void:
	# 같은 3/4: 1/2+1/4(비용 2)를 1/4×3(비용 3)보다 우선
	var hand := hand_from(["s_quarter", "s_quarter", "s_quarter", "s_half"])
	var r := BattleRules.find_exact_subsets(hand, 3, frac(3, 4))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0, 3]), "3/4: 1/2+1/4(비용 2)를 1/4×3(비용 3)보다 우선 (got %s)" % str(r.get("cards")))

	# 같은 비용이면 카드 수가 적은 쪽: 1 만들기 — 1/2+1/2(2장, 비용 2) vs 1(1장, 비용 2, 커스텀 카드)
	var custom_hand: Array = [
		{"kind": "shield", "num": 1, "den": 2, "cost": 1},
		{"kind": "shield", "num": 1, "den": 2, "cost": 1},
		{"kind": "shield", "num": 1, "den": 1, "cost": 2},
	]
	r = BattleRules.find_exact_subsets(custom_hand, 3, frac(1, 1))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [2]), "같은 비용이면 카드 수가 적은 1장 조합 우선")

	# 드로우 카드는 무시
	hand = hand_from(["s_focus", "s_half", "s_focus", "s_third"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(5, 6))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [1, 3]), "드로우 카드는 조합에서 제외 (1/2(1) + 1/3(3))")

	# 입력 손패 불변
	var before := hand.duplicate(true)
	BattleRules.find_exact_subsets(hand, 3, frac(5, 6))
	check(hand == before, "힌트 탐색은 손패를 바꾸지 않음")

func _test_aura_rules() -> void:
	# 오라 2장이 있어도 힌트는 1장만 사용
	var hand := hand_from(["s_half", "s_quarter", "r_double", "r_double"])
	var r := BattleRules.find_exact_subsets(hand, 3, frac(5, 4))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0, 1]) and int(r.get("aura", -2)) == 2, "오라 2장 중 1장만 사용 (첫 오라 2)")
	check(BattleRules.combo_energy(hand, r) == 3, "오라 1장 조합 비용 3")

	# 오라 단독으로는 아무것도 못 만든다 (수호 카드 없는 조합 제외)
	hand = hand_from(["r_double"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(1, 2))
	check(str(r.get("status", "")) == "none", "오라 단독은 조합 아님")

	# 오라가 있어도 정확 조합이 없으면 오라를 쓴 최소 초과 조합을 안내한다
	hand = hand_from(["s_quarter", "s_quarter", "r_double"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(2, 3))
	# 가능 조합: 1/4, 1/2(1/4+1/4), 1/2(1/4×2), 3/4(1/4+1/4에 ×2, 비용 3) → 초과 3/4 - 2/3 = 1/12
	check(str(r.get("status", "")) == "min_over", "오라 포함 최소 초과 탐색")
	check(is_frac(r.get("total"), 3, 4) and is_frac(r.get("excess"), 1, 12), "1/4+1/4에 ×2 = 3/4, 2/3 대비 초과 1/12 (got total %s)" % str(r.get("total")))
	check(cards_eq(r, [0, 1]) and int(r.get("aura", -2)) == 2, "최소 초과도 오라 적용(1/4+1/4에 ×2)")

func _test_edge_cases() -> void:
	# 이미 필요량이 0 이하 → 빈 조합 exact
	var hand := hand_from(["s_half"])
	var r := BattleRules.find_exact_subsets(hand, 3, frac(0, 1))
	check(str(r.get("status", "")) == "exact" and (r.get("cards", []) as Array).is_empty() and int(r.get("aura", 0)) == -1 and is_frac(r.get("total"), 0, 1), "필요량 0 → 빈 조합 exact")
	r = BattleRules.find_exact_subsets(hand, 3, frac(-1, 4))
	check(str(r.get("status", "")) == "exact" and (r.get("cards", []) as Array).is_empty(), "필요량 음수 → 빈 조합 exact")

	# 10장 손패(최대)에서도 정확히 찾음
	hand = hand_from(["s_quarter", "s_quarter", "s_quarter", "s_quarter", "s_half", "s_half", "s_third", "s_third", "s_sixth", "r_double"])
	r = BattleRules.find_exact_subsets(hand, 3, frac(4, 3))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [4, 5, 6]) and is_frac(r.get("total"), 4, 3), "10장 손패에서도 exact")
	check((r.get("cards", []) as Array).size() <= 3, "10장 손패에서도 최소 비용 조합")

	# 비정규화된 need(10/12 = 5/6)도 처리
	r = BattleRules.find_exact_subsets(hand_from(["s_half", "s_third"]), 3, {"num": 10, "den": 12})
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0, 1]), "비정규화 need 10/12 → 5/6 exact")

	# 큰 수(오라 ×3 + 5/4): 5/4×3 = 15/4 (비용 3+2=5)
	var big: Array = [
		{"kind": "shield", "num": 5, "den": 4, "cost": 3},
		{"kind": "aura", "next_shield_multiplier": 3, "cost": 2},
	]
	r = BattleRules.find_exact_subsets(big, 5, frac(15, 4))
	check(str(r.get("status", "")) == "exact" and cards_eq(r, [0]) and int(r.get("aura", -2)) == 1 and is_frac(r.get("total"), 15, 4), "5/4 × 3 = 15/4 (오라 ×3)")
	check(BattleRules.combo_energy(big, r) == 5, "5/4 × 3 조합 비용 5")

func _test_all_enemy_intents_reachable() -> void:
	# learning-loop-contract §5: 모든 적 의도는 시작 덱만으로 마력 3 안에서 정확 조합이 가능
	var deck_ids: Array = CardDB.load_from_file().starter_ids()
	# 시작 덱 전체(10장)를 손에 있다고 가정 — 각 의도별 예시 조합이 solver로 찾아져야 한다
	var full_hand: Array = []
	for id in deck_ids:
		full_hand.append(db.get_card(str(id)))
	var intents: Array = [frac(1, 2), frac(3, 4), frac(5, 6), frac(1, 1), frac(5, 4), frac(7, 6), frac(4, 3)]
	for it in intents:
		var r := BattleRules.find_exact_subsets(full_hand, 3, it)
		check(str(r.get("status", "")) == "exact", "시작 덱 전체 손패로 %s 정확 조합 가능" % Frac.text_f(it))
		check(BattleRules.combo_energy(full_hand, r) <= 3, "%s 조합 비용 ≤ 3" % Frac.text_f(it))
		var it_dict: Dictionary = it
		check(is_frac(r.get("total"), int(it_dict.get("num")), int(it_dict.get("den"))), "%s 조합 total 일치" % Frac.text_f(it_dict))
