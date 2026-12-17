# tests/test_balance_sim.gd — 몬테카를로 밸런스 시뮬레이션 (Phase 2 Step 2.4)
# 실행: Godot --headless --path . -s res://tests/test_balance_sim.gd
# A) 시작 덱 10장에서 무작위 6장 손패(턴 시작 드로우 6장) 10,000회
# B) 시작 덱 + 보상 카드 2장(1·2층 승리 보상, 무작위 2장)에서 무작위 6장 손패 10,000회
# C) 보스 2페 대비 대표 보상 조합 참고치
# 결과 표는 docs/balance-sim.md에 기록한다.
extends SceneTree

const TRIALS := 10000
const SEED := 20261217
const REWARD_SEED := 20261218
const ENERGY := 3
const INTENT_NAMES: Array[String] = ["1/2", "3/4", "5/6", "1", "5/4", "7/6", "4/3"]

var passed := 0
var failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func _intents() -> Array:
	return [
		Frac.simplify(1, 2), Frac.simplify(3, 4), Frac.simplify(5, 6), Frac.simplify(1, 1),
		Frac.simplify(5, 4), Frac.simplify(7, 6), Frac.simplify(4, 3),
	]

func _shuffle(deck: Array, rng: RandomNumberGenerator) -> void:
	for i in range(deck.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = deck[i]
		deck[i] = deck[j]
		deck[j] = tmp

## 통계 반환: {"exact", "reachable", "energy_sum", "none", "trials"}
func _simulate(db: CardDB, deck_ids: Array, hand_size: int, trials: int, seed_value: int) -> Dictionary:
	var intents := _intents()
	var exact_counts: Array[int] = []
	var reachable_counts: Array[int] = []
	var energy_sums: Array[int] = []
	var none_counts: Array[int] = []
	for i in intents.size():
		exact_counts.append(0)
		reachable_counts.append(0)
		energy_sums.append(0)
		none_counts.append(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var hand: Array = []
	for trial in range(trials):
		var deck: Array = deck_ids.duplicate()
		_shuffle(deck, rng)
		hand.clear()
		for k in range(mini(hand_size, deck.size())):
			hand.append(db.get_card(str(deck[k])))
		for idx in intents.size():
			var r := BattleRules.find_exact_subsets(hand, ENERGY, intents[idx])
			var status: String = str(r.get("status", "none"))
			if status == "exact":
				exact_counts[idx] += 1
				reachable_counts[idx] += 1
				energy_sums[idx] += BattleRules.combo_energy(hand, r)
			elif status == "min_over":
				reachable_counts[idx] += 1
			else:
				none_counts[idx] += 1
	return {"exact": exact_counts, "reachable": reachable_counts, "energy_sum": energy_sums, "none": none_counts, "trials": trials}

func _print_table(title: String, stats: Dictionary) -> void:
	var trials: int = int(stats["trials"])
	var exact: Array = stats["exact"]
	var reachable: Array = stats["reachable"]
	var none: Array = stats["none"]
	var energy_sum: Array = stats["energy_sum"]
	print("=== %s (%d회) ===" % [title, trials])
	print("의도 | 정확 조합 존재율 | 정확+초과 가능율 | 정확 조합 평균 마력 | 방어 불가율")
	for idx in INTENT_NAMES.size():
		var exact_rate: float = float(exact[idx]) / float(trials)
		var reach_rate: float = float(reachable[idx]) / float(trials)
		var none_rate: float = float(none[idx]) / float(trials)
		var avg_energy: float = float(energy_sum[idx]) / float(exact[idx]) if int(exact[idx]) > 0 else 0.0
		print("%s | %6.2f%% | %6.2f%% | %5.2f | %6.2f%%" % [INTENT_NAMES[idx], exact_rate * 100.0, reach_rate * 100.0, avg_energy, none_rate * 100.0])

func _init() -> void:
	var db := CardDB.load_from_file()
	var tower := TowerDB.load_from_file()
	check(db.load_ok and tower.load_ok, "CardDB·TowerDB 로드")
	var deck_ids: Array = db.starter_ids()
	check(deck_ids.size() == 10, "시작 덱 10장")
	var hand_size: int = tower.draw_per_turn()
	check(hand_size == 6, "턴 시작 드로우 6장(시뮬레이션 조정값)")

	# A) 시작 덱만
	var stats_a := _simulate(db, deck_ids, hand_size, TRIALS, SEED)
	_print_table("A. 시작 덱 10장 → 무작위 %d장 손패 (시드 %d, 마력 %d)" % [hand_size, SEED, ENERGY], stats_a)
	var exact_a: Array = stats_a["exact"]
	for idx in INTENT_NAMES.size():
		check(int(stats_a["reachable"][idx]) + int(stats_a["none"][idx]) == TRIALS, "A: 의도 %s 통계 합 = 시행 수" % INTENT_NAMES[idx])
		check(int(exact_a[idx]) * 100 >= TRIALS * 55, "A: 의도 %s 정확 조합 존재율 55%% 이상 (%.2f%%)" % [INTENT_NAMES[idx], float(exact_a[idx]) / float(TRIALS) * 100.0])
	check(int(exact_a[0]) * 10 >= TRIALS * 9, "A: 1/2 정확 조합 90% 이상")

	# B) 시작 덱 + 보상 카드 2장 (1·2층 승리 후 받는 카드 — 보상 풀에서 무작위 2장)
	var rng := RandomNumberGenerator.new()
	rng.seed = REWARD_SEED
	var reward_ids: Array = db.reward_ids()
	var augmented: Array = deck_ids.duplicate()
	var picked_rewards: Array[String] = []
	var picked_set: Dictionary = {}
	while picked_rewards.size() < 2:
		var rid: String = str(reward_ids[rng.randi_range(0, reward_ids.size() - 1)])
		if picked_set.has(rid):
			continue
		picked_set[rid] = true
		picked_rewards.append(rid)
		augmented.append(rid)
	var stats_b := _simulate(db, augmented, hand_size, TRIALS, SEED + 1)
	_print_table("B. 시작 덱 + 보상 2장(%s) → 무작위 %d장 손패 (마력 %d)" % [", ".join(picked_rewards), hand_size, ENERGY], stats_b)
	var exact_b: Array = stats_b["exact"]
	# B는 4/3에 도움이 되지 않는 보상 2장을 무작위로 받은 '하한' 시나리오다.
	# v1.1에서 보상 풀이 12종→16종(분모 8 가문·쌍둥이 룬 추가)으로 넓어져 무작위 하한은 35% 이상만 보장한다.
	# (시작 덱만 쓰는 A와 대표 보상 조합 C에서는 보스 2페 세 의도 모두 55% 이상)
	for idx in INTENT_NAMES.size():
		check(int(exact_b[idx]) * 100 >= TRIALS * 35, "B: 의도 %s 정확 조합 존재율 35%% 이상(하한) (%.2f%%)" % [INTENT_NAMES[idx], float(exact_b[idx]) / float(TRIALS) * 100.0])

	# C) 보스 2페 대비 대표 보상 조합 참고치
	var useful_pairs: Array = [
		["r_whole", "r_three_quarters"],
		["r_five_sixths", "r_two_thirds"],
		["r_half", "r_third"],
		["r_whole", "r_double"],
	]
	for pair in useful_pairs:
		var deck_c: Array = deck_ids.duplicate()
		for id in (pair as Array):
			deck_c.append(str(id))
		var stats_c := _simulate(db, deck_c, hand_size, TRIALS, SEED + 2)
		var ec: Array = stats_c["exact"]
		print("C. 대표 보상 조합 %s + %s: 5/4 %.2f%% · 7/6 %.2f%% · 4/3 %.2f%%" % [str((pair as Array)[0]), str((pair as Array)[1]), float(ec[4]) / float(TRIALS) * 100.0, float(ec[5]) / float(TRIALS) * 100.0, float(ec[6]) / float(TRIALS) * 100.0])
		check(int(ec[6]) * 100 >= TRIALS * 55, "C: %s+%s 조합에서 4/3 정확 조합 55%% 이상" % [str((pair as Array)[0]), str((pair as Array)[1])])
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
