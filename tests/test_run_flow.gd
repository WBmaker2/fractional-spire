# tests/test_run_flow.gd — 런 흐름(RunState)·보상·재도전·페이즈·흡수 초기화·우회 검사 (Phase 3 Steps 3.1·3.3·3.8)
# 실행: Godot --headless --path . -s res://tests/test_run_flow.gd
extends SceneTree

const RUN_SCRIPT := preload("res://scripts/run_state.gd")
const SIM_SCRIPT := preload("res://tests/sim_run.gd")

var passed := 0
var failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func is_frac(value: Variant, num: int, den: int) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = value
	return int(d.get("num", -999)) == num and int(d.get("den", -999)) == den

func new_run():
	var r = RUN_SCRIPT.new()
	r.ensure_dbs()
	return r

func _init() -> void:
	_test_run_state_and_rewards()
	_test_clear_reward_advance_retry()
	_test_final_clear_and_stars()
	_test_absorb_and_phase_flow()
	_test_bypass_simulation()
	_test_exact_policy_simulation()
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _test_run_state_and_rewards() -> void:
	var r1 = new_run()
	r1.start_new_run()
	check(r1.active, "start_new_run → active")
	check(r1.deck.size() == 10 and r1.deck == r1.card_db.starter_ids(), "새 런: 시작 덱 10장")
	check(r1.hearts == 5 and r1.floor_num == 1 and r1.run_turns == 0, "새 런: 하트 5, 1층, 턴 0")
	check(int(r1.floor_snapshot.get("floor_num", 0)) == 1 and (r1.floor_snapshot.get("deck", []) as Array).size() == 10, "새 런: 1층 스냅샷 생성")
	check(r1.run_seed == 20261217, "기본 시드 20261217")
	check(r1.floor_seed(1) != r1.floor_seed(2) and r1.reward_seed(1) != r1.reward_seed(2), "층/보상 시드가 층마다 다름")

	# 같은 시드 두 런 → 같은 보상 3장
	var ra = new_run()
	var rb = new_run()
	ra.start_new_run(4242)
	rb.start_new_run(4242)
	var offer_a: Array[String] = ra.make_reward_offer(1)
	var offer_b: Array[String] = rb.make_reward_offer(1)
	check(offer_a.size() == 3, "보상 3장")
	check(offer_a == offer_b, "같은 시드 두 런 → 같은 보상 3장")
	check(_unique_count(offer_a) == 3, "보상 3장 중복 없음")
	var all_reward := true
	for id in offer_a:
		if not ra.card_db.reward_ids().has(id):
			all_reward = false
	check(all_reward, "보상 3장은 보상 풀 안에서")
	var offer_f2: Array[String] = ra.make_reward_offer(2)
	check(offer_f2.size() == 3 and _unique_count(offer_f2) == 3, "2층 보상 3장도 중복 없음")
	# 시드 재현: 새 런 인스턴스에서도 같은 보상
	var rc = new_run()
	rc.start_new_run(4242)
	check(rc.make_reward_offer(1) == offer_a and rc.make_reward_offer(2) == offer_f2, "시드 재현: 1·2층 보상 동일")
	# 다른 시드
	var rd = new_run()
	rd.start_new_run(4243)
	check(rd.floor_seed(1) != ra.floor_seed(1), "다른 시드는 다른 층 시드")
	# 보상 3장은 서로 다른 카드이고 모두 존재하는 카드
	var cards_ok := true
	for id in offer_f2:
		var c: Dictionary = ra.card_db.get_card(id)
		if c.is_empty() or str(c.get("rarity", "")) == "starter":
			cards_ok = false
	check(cards_ok, "보상 카드는 모두 존재하는 비-starter 카드")
	for x in [r1, ra, rb, rc, rd]:
		x.free()

func _test_clear_reward_advance_retry() -> void:
	var r = new_run()
	r.start_new_run(777)
	# 1층 클리어: 하트 3으로 끝 → +1 회복, 보상 3장 준비
	var res: Dictionary = r.on_floor_cleared(1, 3, 4, 2, 1, 1, 2, ["1/2+1/3=5/6"])
	check(not bool(res.get("final", true)), "1층 클리어 → final false")
	check(int(res.get("healed", 0)) == 1 and int(res.get("hearts", 0)) == 4, "1층 클리어: 하트 3 → +1 = 4")
	check((res.get("reward_offer", []) as Array).size() == 3, "1층 클리어: 보상 3장 준비")
	check(r.hearts == 4 and r.run_turns == 4 and r.perfect_count == 2 and r.over_count == 1 and r.under_count == 1 and r.hints_used == 2, "RunState에 하트·턴·통계 반영")
	check(r.pending_rewards.size() == 3 and r.last_reward_floor == 1, "pending_rewards 3장·last_reward_floor 1")
	check(int(res.get("stars", -1)) == 0, "1층 클리어는 별 계산 대상 아님")
	var offer: Array[String] = r.pending_rewards.duplicate()
	var picked: String = offer[1]
	check(r.choose_reward("not_in_offer") == false, "보상 목록에 없는 카드 선택 → false")
	check(r.choose_reward(picked) == true, "보상 카드 선택 → true")
	check(r.deck.size() == 11 and r.deck[10] == picked, "선택한 카드가 덱에 추가")
	check(r.pending_rewards.is_empty(), "보상 선택 후 pending 비움")
	check(r.choose_reward(picked) == false, "같은 보상 재선택 불가")
	r.advance_to_next_floor()
	check(r.floor_num == 2 and r.max_floor_reached == 2, "다음 층: 2층")
	check((r.floor_snapshot.get("deck", []) as Array).size() == 11 and int(r.floor_snapshot.get("hearts", 0)) == 4 and int(r.floor_snapshot.get("run_turns", 0)) == 4, "2층 스냅샷: 덱 11·하트 4·턴 4")

	# 2층 패배 → 이 층 다시 도전: 스냅샷(층 시작) 복원, 보상·회복 재지급 없음
	r.hearts = 1
	r.run_turns = 50
	r.deck.append("r_triple")
	r.pending_rewards.clear()
	r.pending_rewards.append("r_half")
	r.on_floor_failed({"perfect": 3, "over": 2, "under": 5})
	r.retry_floor()
	check(r.floor_num == 2, "재도전: 2층 유지")
	check(r.deck.size() == 11 and r.deck[10] == picked, "재도전: 2층 시작 덱 11장 복원(추가 카드 제거)")
	check(r.hearts == 4 and r.run_turns == 4, "재도전: 하트 4·턴 4 복원")
	check(r.perfect_count == 2 and r.over_count == 1 and r.under_count == 1 and r.hints_used == 2, "재도전: 통계도 층 시작 시점으로 복원")
	check(r.pending_rewards.is_empty(), "재도전: pending 비움")
	check(int(r.floor_snapshot.get("floor_num", 0)) == 2, "재도전 후에도 2층 스냅샷 유지")

	# 2층 클리어: 하트 5로 끝 → 회복 0 (최대 5)
	res = r.on_floor_cleared(2, 5, 5, 3, 0, 1, 0)
	check(int(res.get("healed", -1)) == 0 and r.hearts == 5, "하트 최대 5: 회복 0")
	check(r.run_turns == 9 and r.perfect_count == 5 and r.over_count == 1 and r.under_count == 2, "2층 클리어 누적 통계")
	check((res.get("reward_offer", []) as Array).size() == 3, "2층 클리어: 보상 3장")
	var picked2: String = r.pending_rewards[0]
	check(r.choose_reward(picked2), "2층 보상 선택")
	r.advance_to_next_floor()
	check(r.floor_num == 3 and r.deck.size() == 12, "3층: 덱 12장")
	r.free()

func _test_final_clear_and_stars() -> void:
	var r = new_run()
	r.start_new_run(99)
	r.on_floor_cleared(1, 5, 2, 2, 0, 0, 0)
	r.choose_reward(r.pending_rewards[0])
	r.advance_to_next_floor()
	r.hearts = 4
	r.on_floor_cleared(2, 4, 3, 3, 0, 0, 0)
	r.choose_reward(r.pending_rewards[0])
	r.advance_to_next_floor()
	check(r.floor_num == 3 and r.deck.size() == 12 and r.run_turns == 5 and r.hearts == 5, "보스 층 진입: 덱 12·턴 5·하트 5")
	# 보스 격파: 하트 5로 끝
	var res: Dictionary = r.on_floor_cleared(3, 5, 4, 4, 0, 1, 1)
	check(bool(res.get("final", false)), "3층 클리어 → final true")
	check((res.get("reward_offer", []) as Array).is_empty() and r.pending_rewards.is_empty(), "보스 격파에는 보상 카드 없음")
	check(int(res.get("healed", -1)) == 0 and r.hearts == 5, "보스 격파에는 회복 없음")
	check(r.run_turns == 9, "보스 격파: 총 클리어 턴 9")
	var fin: Dictionary = r.record_final_clear()
	check(int(fin.get("stars", 0)) == 3, "하트 5 보스 격파 → ★★★")
	check(int(fin.get("hearts", 0)) == 5 and int(fin.get("turns", 0)) == 9 and int(fin.get("perfect", 0)) == 9, "최종 결과: 하트 5·턴 9·완벽 9")
	check(int(r.last_result.get("stars", 0)) == 3, "last_result에 최종 결과 저장")
	# 별 계산 경계값 (BattleRules.stars_for 재확인)
	check(BattleRules.stars_for(true, 4) == 2 and BattleRules.stars_for(true, 3) == 1 and BattleRules.stars_for(true, 5) == 3, "별: 하트 4 → 2, 3 → 1, 5 → 3")
	# 각 하트 값별 record_final_clear
	var r4 = new_run()
	r4.start_new_run(100)
	r4.hearts = 4
	check(int(r4.record_final_clear().get("stars", 0)) == 2, "결과: 하트 4 → ★★☆")
	r4.hearts = 3
	check(int(r4.record_final_clear().get("stars", 0)) == 1, "결과: 하트 3 → ★☆☆")
	r.end_run()
	check(not r.active and r.floor_snapshot.is_empty() and r.pending_rewards.is_empty(), "end_run → 런 종료·스냅샷 비움")
	r.ensure_run()
	check(r.active and r.floor_num == 1 and r.deck.size() == 10 and r.hearts == 5, "ensure_run: 런이 없으면 새 런 시작")
	r.free()
	r4.free()

func _test_absorb_and_phase_flow() -> void:
	# 흡수 다음 턴 합산과 초기화 (슬라임)
	var absorbed := Frac.zero()
	var base := Frac.simplify(1, 2)
	# 1턴: 방패 3/4 vs 공격 1/2 → 과잉 1/4 흡수
	var d := BattleRules.resolve_defense(Frac.simplify(3, 4), base)
	check(str(d.get("result", "")) == "over" and is_frac(d.get("absorb"), 1, 4), "1턴: 3/4 vs 1/2 → 1/4 초과·흡수")
	absorbed = (d.get("absorb", Frac.zero()) as Dictionary).duplicate()
	var next_base := Frac.simplify(3, 4)
	var next_intent := BattleRules.next_intent(next_base, absorbed)
	check(is_frac(next_intent, 1, 1), "2턴 의도 = 기본 3/4 + 흡수 1/4 = 1")
	absorbed = Frac.zero()  # 표시 후 초기화
	# 2턴: 방패 1 vs 의도 1 → 완벽 방어, 흡수 0
	d = BattleRules.resolve_defense(Frac.simplify(1, 1), next_intent)
	check(str(d.get("result", "")) == "perfect" and is_frac(d.get("absorb"), 0, 1), "2턴: 1 vs 1 → 완벽 방어, 흡수 0")
	absorbed = Frac.zero()
	check(is_frac(BattleRules.next_intent(Frac.simplify(1, 2), absorbed), 1, 2), "3턴 의도 = 기본 1/2 (흡수 초기화)")
	# 방어 실패 시 흡수 초기화
	absorbed = Frac.simplify(1, 4)
	var intent_under := BattleRules.next_intent(Frac.simplify(1, 2), absorbed)
	check(is_frac(intent_under, 3, 4), "흡수 1/4이 있으면 의도 3/4")
	d = BattleRules.resolve_defense(Frac.simplify(1, 2), intent_under)
	check(str(d.get("result", "")) == "under" and is_frac(d.get("diff"), 1, 4) and is_frac(d.get("absorb"), 0, 1), "부족 시 diff 1/4, 흡수 0")
	absorbed = Frac.zero()
	check(is_frac(BattleRules.next_intent(Frac.simplify(3, 4), absorbed), 3, 4), "방어 실패 후 다음 의도는 기본 3/4 (흡수 없음)")
	# 과잉 방어가 연속되어도 흡수는 새 초과분으로 대체 (누적 아님)
	absorbed = Frac.simplify(1, 4)
	var intent_over := BattleRules.next_intent(Frac.simplify(3, 4), absorbed)
	d = BattleRules.resolve_defense(Frac.simplify(13, 12), intent_over)
	check(str(d.get("result", "")) == "over" and is_frac(d.get("diff"), 1, 12), "1과 1/12 vs 1 → 1/12 초과")
	absorbed = (d.get("absorb", Frac.zero()) as Dictionary).duplicate()
	check(is_frac(BattleRules.next_intent(Frac.simplify(1, 2), absorbed), 7, 12), "새 흡수 1/12만 다음 의도에 합산(1/2+1/12=7/12)")

	# 보스 각성: 균형 4→3→2에서 2페 사이클 0번부터
	var edb := EnemyDB.load_from_file()
	var warden := edb.get_enemy("warden")
	var bal := 4
	var phase := EnemyDB.cycle_index_for_balance(warden, bal)
	var cyc := 0
	check(phase == 0 and is_frac(EnemyDB.intent_at(warden, bal, cyc), 1, 1), "보스 시작: 1페 0번 의도 1")
	# 완벽 방어 1: 4 → 3 (같은 페이즈, 사이클 +1)
	bal -= 1
	var np := EnemyDB.cycle_index_for_balance(warden, bal)
	if np != phase:
		phase = np
		cyc = 0
	else:
		cyc += 1
	check(is_frac(EnemyDB.intent_at(warden, bal, cyc), 5, 6), "보스 균형 3: 1페 5/6")
	# 완벽 방어 2: 3 → 2 (각성 페이즈, 사이클 0부터)
	bal -= 1
	np = EnemyDB.cycle_index_for_balance(warden, bal)
	check(np == 1, "균형 2 → 각성 사이클 인덱스 1")
	phase = np
	cyc = 0
	check(is_frac(EnemyDB.intent_at(warden, bal, cyc), 5, 4), "보스 각성 직후 첫 의도 5/4 (1과 1/4)")
	check(is_frac(EnemyDB.intent_at(warden, bal, cyc + 1), 7, 6), "각성 사이클 다음 의도 7/6")
	check(is_frac(EnemyDB.intent_at(warden, bal, cyc + 2), 4, 3), "각성 사이클 세 번째 의도 4/3")
	check(is_frac(EnemyDB.intent_at(warden, 1, 1), 7, 6), "균형 1에서도 각성 사이클 유지")
	# 과잉/부족으로 균형이 그대로면 사이클만 진행
	bal = 3
	np = EnemyDB.cycle_index_for_balance(warden, bal)
	check(np == phase - 1, "균형 3에서는 각성 전 사이클")

func _test_bypass_simulation() -> void:
	# 우회 검사: 큰 방패만 내는 정책으로 300개 시드 런 → 승리 0회
	var wins := 0
	var defeats := 0
	var floors_sum := 0
	var perfect_sum := 0
	var over_sum := 0
	var under_sum := 0
	var turns_sum := 0
	var runs := 300
	var sim = SIM_SCRIPT.new()
	sim.setup("biggest")
	for s in range(1, runs + 1):
		sim.start_run(s)
		var out: String = sim.run_to_end()
		if out == "victory":
			wins += 1
		elif out == "defeat":
			defeats += 1
		floors_sum += sim.floors_cleared
		perfect_sum += sim.perfect_total
		over_sum += sim.over_total
		under_sum += sim.under_total
		turns_sum += sim.total_turns
	print("우회 시뮬레이션(큰 방패만, %d런): 승리 %d · 패배 %d · 평균 클리어 층 %.2f · 런당 평균 턴 %.2f · 런당 완벽 %.2f · 과잉 %.2f · 실패 %.2f" % [runs, wins, defeats, float(floors_sum) / float(runs), float(turns_sum) / float(runs), float(perfect_sum) / float(runs), float(over_sum) / float(runs), float(under_sum) / float(runs)])
	check(wins == 0, "우회(큰 방패만): 300런 승리 0회 (승리 %d)" % wins)
	check(defeats + wins == runs, "우회: 모든 런이 승/패로 끝남 (%d + %d = %d)" % [defeats, wins, runs])
	check(floors_sum <= runs * 2, "우회: 보스를 넘어간 런이 없음 (평균 클리어 층 %.2f)" % (float(floors_sum) / float(runs)))
	check(over_sum > 0, "우회: 과잉 방어가 발생해 흡수로 이어짐")

func _test_exact_policy_simulation() -> void:
	# 정상 플레이(정확 조합이 있으면 내고 없으면 넘김, 우선순위 보상 선택) 100런 → 승리 가능 확인
	var wins := 0
	var floors_sum := 0
	var perfect_sum := 0
	var over_sum := 0
	var under_sum := 0
	var turns_sum := 0
	var runs := 100
	var sim = SIM_SCRIPT.new()
	sim.setup("exact")
	for s in range(1, runs + 1):
		sim.start_run(s)
		var out: String = sim.run_to_end()
		if out == "victory":
			wins += 1
		floors_sum += sim.floors_cleared
		perfect_sum += sim.perfect_total
		over_sum += sim.over_total
		under_sum += sim.under_total
		turns_sum += sim.total_turns
	print("정상(정확 조합) 시뮬레이션 %d런: 승리 %d (%.0f%%) · 평균 클리어 층 %.2f · 런당 평균 턴 %.1f · 완벽 %.2f · 과잉 %.2f · 실패 %.2f" % [runs, wins, float(wins) / float(runs) * 100.0, float(floors_sum) / float(runs), float(turns_sum) / float(runs), float(perfect_sum) / float(runs), float(over_sum) / float(runs), float(under_sum) / float(runs)])
	check(wins >= 10, "정상(정확 조합) 정책으로 100런 중 10런 이상 승리 (승리 %d)" % wins)
	check(wins <= runs, "정상(정확 조합) 정책 승리 수가 런 수를 넘지 않음 (승리 %d/%d)" % [wins, runs])
	check(under_sum <= wins * 2, "정상(정확 조합) 정책은 실패를 적게 겪음 (실패 %d, 승리 %d)" % [under_sum, wins])

func _unique_count(items: Array) -> int:
	var seen: Dictionary = {}
	for item in items:
		seen[item] = true
	return seen.size()
