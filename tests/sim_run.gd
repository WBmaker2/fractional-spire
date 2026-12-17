# tests/sim_run.gd — 전체 런 시뮬레이터 (테스트 도우미, 우회 검사·정상 플레이 검증용)
# 정책: "biggest" = 매 턴 가장 큰 방패를 만드는 조합만 냄(큰 방패만 내기 우회)
#       "exact"   = 완벽 방어 조합이 있으면 내고, 없으면 터를 넘김(정확 조합 플레이)
extends RefCounted

const PRIORITY_REWARDS: Array[String] = ["r_whole", "r_half", "r_third", "r_double", "r_three_quarters", "r_two_thirds", "r_quarter", "r_five_quarters", "r_five_sixths", "r_sixth", "r_focus", "r_triple"]
const BIG_SHIELD_REWARDS: Array[String] = ["r_five_quarters", "r_whole", "r_triple"]

var card_db: CardDB
var enemy_db: EnemyDB
var tower_db: TowerDB
var rng := RandomNumberGenerator.new()
var seed_base: int = 0
var policy: String = "exact"
# 리플레이 기록(선택): 켜면 키 입력 순서와 보상 선택 인덱스를 남긴다
var record_actions: bool = false
var action_log: Array = []          # [{"floor": 1, "keys": ["1","e",...], "reward_index": 1}, ...]
var _reward_offer_ids: Array[String] = []

var deck: Array[String] = []
var hearts: int = 5
var max_hearts: int = 5
var floor_num: int = 1
var enemy: Dictionary = {}
var balance: int = 0
var balance_max: int = 0
var phase_index: int = 0
var cycle_idx: int = 0
var absorbed: Dictionary = {"num": 0, "den": 1}
var energy: int = 3
var energy_max: int = 3
var draw_count: int = 6
var hand_limit: int = 10
var draw_pile: Array[String] = []
var hand: Array[String] = []
var discard: Array[String] = []
var shield: Dictionary = {"num": 0, "den": 1}
var multiplier: int = 1
var intent_base: Dictionary = {}
var intent: Dictionary = {}
var intent_absorbed: Dictionary = {"num": 0, "den": 1}
var turn: int = 1
var total_turns: int = 0
var outcome: String = ""
var floors_cleared: int = 0
var perfect_total: int = 0
var over_total: int = 0
var under_total: int = 0

func setup(policy_name: String = "exact") -> void:
	policy = policy_name
	card_db = CardDB.load_from_file()
	enemy_db = EnemyDB.load_from_file()
	tower_db = TowerDB.load_from_file()
	energy_max = tower_db.energy_per_turn()
	draw_count = tower_db.draw_per_turn()
	hand_limit = tower_db.hand_limit()
	max_hearts = tower_db.max_hearts()

func start_run(p_seed: int) -> void:
	seed_base = p_seed
	outcome = ""
	floors_cleared = 0
	perfect_total = 0
	over_total = 0
	under_total = 0
	total_turns = 0
	deck = card_db.starter_ids()
	hearts = tower_db.starting_hearts()
	floor_num = 1
	action_log = []
	if record_actions:
		action_log.append({"floor": 1, "keys": [], "reward_index": -1})
	_begin_floor()

func _begin_floor() -> void:
	enemy = enemy_db.get_enemy_for_floor(floor_num)
	balance_max = int(enemy.get("balance_max", 1))
	balance = balance_max
	phase_index = EnemyDB.cycle_index_for_balance(enemy, balance)
	cycle_idx = 0
	absorbed = Frac.zero()
	rng.seed = seed_base + floor_num * 1009
	hand.clear()
	var pool: Array[String] = deck.duplicate()
	var forced: Array[String] = tower_db.first_hand(floor_num)
	if not forced.is_empty():
		for fid in forced:
			var pos: int = pool.find(fid)
			if pos >= 0:
				hand.append(fid)
				pool.remove_at(pos)
	draw_pile = pool
	_shuffle(draw_pile)
	discard.clear()
	if hand.size() < draw_count:
		_draw(draw_count - hand.size())
	turn = 1
	_start_turn(true)

func _shuffle(arr: Array[String]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

func _draw(count: int) -> void:
	for i in range(count):
		if hand.size() >= hand_limit:
			break
		if draw_pile.is_empty():
			if discard.is_empty():
				break
			draw_pile.append_array(discard)
			discard.clear()
			_shuffle(draw_pile)
		if draw_pile.is_empty():
			break
		hand.append(draw_pile.pop_back())

func _start_turn(first: bool) -> void:
	shield = Frac.zero()
	energy = energy_max
	multiplier = 1
	if not first:
		_draw(draw_count)
	intent_base = EnemyDB.intent_at(enemy, balance, cycle_idx)
	intent_absorbed = absorbed.duplicate()
	absorbed = Frac.zero()
	intent = BattleRules.next_intent(intent_base, intent_absorbed)

func _hand_data() -> Array:
	var out: Array = []
	for cid in hand:
		out.append(card_db.get_card(cid))
	return out

func _log_key(key: String) -> void:
	if record_actions and not action_log.is_empty():
		(action_log[action_log.size() - 1]["keys"] as Array).append(key)

func _play_card_at(index: int) -> void:
	if record_actions:
		_log_key("0" if index == 9 else str(index + 1))
	var cid: String = hand[index]
	var cdata: Dictionary = card_db.get_card(cid)
	var state: Dictionary = {"shield": shield, "multiplier": multiplier, "energy": energy, "draw_pending": 0}
	var res: Dictionary = BattleRules.apply_card(state, cdata)
	if res.has("error"):
		return
	hand.remove_at(index)
	energy = int(res.get("energy", energy))
	var kind: String = str(cdata.get("kind", ""))
	if kind == "shield":
		var ns: Dictionary = res.get("shield", shield)
		shield = ns.duplicate()
		multiplier = 1
	elif kind == "aura":
		multiplier = int(res.get("multiplier", 1))
	elif kind == "draw":
		_draw(int(res.get("draw_pending", 0)))
	discard.append(cid)

func _play_ids(ids: Array[String]) -> void:
	for cid in ids:
		var idx: int = hand.find(cid)
		if idx >= 0:
			_play_card_at(idx)

## 플랜을 실제 플레이 순서로: 오라 먼저, 수호 카드는 큰 값부터
func _order_plan(res: Dictionary) -> Array[String]:
	var hd: Array = _hand_data()
	var out: Array[String] = []
	var aura: int = int(res.get("aura", -1))
	if aura >= 0:
		out.append(str((hd[aura] as Dictionary).get("id", "")))
	var idxs: Array = (res.get("cards", []) as Array).duplicate()
	idxs.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ca: Dictionary = hd[int(a)]
		var cb: Dictionary = hd[int(b)]
		return Frac.cmp(int(ca.get("num", 0)), int(ca.get("den", 1)), int(cb.get("num", 0)), int(cb.get("den", 1))) > 0)
	for idx in idxs:
		out.append(str((hd[int(idx)] as Dictionary).get("id", "")))
	return out

func _plan_exact() -> Array[String]:
	var need: Dictionary = Frac.sub_f(intent, shield)
	if int(need.get("num", 0)) <= 0:
		return []
	var res: Dictionary = BattleRules.find_exact_subsets(_hand_data(), energy, need)
	if str(res.get("status", "")) != "exact":
		return []
	return _order_plan(res)

## 큰 방패만 내기: 마력 안에서 방패 합계를 최대로 만드는 조합 (정확 일치는 고려하지 않음)
func _plan_biggest() -> Array[String]:
	var hd: Array = _hand_data()
	var shield_idx: Array[int] = []
	var aura_idx: Array[int] = []
	for i in hd.size():
		var c: Dictionary = hd[i]
		var kind: String = str(c.get("kind", ""))
		if kind == "shield":
			shield_idx.append(i)
		elif kind == "aura":
			aura_idx.append(i)
	var n := shield_idx.size()
	if n == 0:
		return []
	var best_res: Dictionary = {}
	var best_total := Frac.zero()
	for mask in range(1, 1 << n):
		var cards_idx: Array = []
		var cost := 0
		var sum := Frac.zero()
		var max_val := Frac.zero()
		for b in range(n):
			if (mask >> b) & 1:
				var idx: int = shield_idx[b]
				cards_idx.append(idx)
				var c: Dictionary = hd[idx]
				cost += int(c.get("cost", 0))
				var v := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
				sum = Frac.add_f(sum, v)
				if Frac.cmp_f(v, max_val) > 0:
					max_val = v
		if cost > energy:
			continue
		if best_res.is_empty() or Frac.cmp_f(sum, best_total) > 0:
			best_total = sum
			best_res = {"cards": cards_idx, "aura": -1}
		for ai in aura_idx:
			var ac: Dictionary = hd[ai]
			if cost + int(ac.get("cost", 0)) > energy:
				continue
			var mult: int = maxi(2, int(ac.get("next_shield_multiplier", 2)))
			var total: Dictionary = Frac.add_f(sum, Frac.mul_f(max_val, mult - 1))
			if best_res.is_empty() or Frac.cmp_f(total, best_total) > 0:
				best_total = total
				best_res = {"cards": cards_idx, "aura": ai}
	if best_res.is_empty():
		return []
	return _order_plan(best_res)

func play_turn() -> void:
	if outcome != "":
		return
	if policy == "biggest":
		_play_ids(_plan_biggest())
	else:
		_play_ids(_plan_exact())
	_end_turn()

func _add_reward() -> void:
	if policy == "biggest":
		var n: int = BIG_SHIELD_REWARDS.size()
		deck.append(BIG_SHIELD_REWARDS[mini(floors_cleared - 1, n - 1)])
		return
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = seed_base + floor_num * 7919 + 17
	var pool: Array = []
	for id in card_db.reward_ids():
		pool.append(card_db.get_card(id))
	var wkey: String = "floor1" if floor_num == 1 else "floor2"
	var offer: Array[String] = BattleRules.draw_reward_cards(pool, card_db.weights_for(wkey), rng2, tower_db.reward_count())
	_reward_offer_ids = offer.duplicate()
	var best_id: String = offer[0]
	var best_index := 0
	var best_rank := 999
	for i in range(offer.size()):
		var cid: String = offer[i]
		var r: int = PRIORITY_REWARDS.find(cid)
		if r < 0:
			r = 999
		if r < best_rank:
			best_rank = r
			best_id = cid
			best_index = i
	deck.append(best_id)
	if record_actions and not action_log.is_empty():
		(action_log[action_log.size() - 1] as Dictionary)["reward_index"] = best_index
		(action_log[action_log.size() - 1] as Dictionary)["reward_offer"] = offer.duplicate()
		(action_log[action_log.size() - 1] as Dictionary)["deck_after"] = deck.duplicate()

func _end_turn() -> void:
	_log_key("e")
	var defense: Dictionary = BattleRules.resolve_defense(shield, intent)
	var result: String = str(defense.get("result", "under"))
	if result == "perfect":
		perfect_total += 1
		balance = maxi(0, balance - 1)
		absorbed = Frac.zero()
	elif result == "over":
		over_total += 1
		var ab: Dictionary = defense.get("absorb", Frac.zero())
		absorbed = ab.duplicate()
	else:
		under_total += 1
		hearts = maxi(0, hearts - 1)
		absorbed = Frac.zero()

	if balance <= 0:
		total_turns += turn
		floors_cleared += 1
		if floor_num >= tower_db.floor_count():
			outcome = "victory"
			return
		hearts = mini(max_hearts, hearts + tower_db.heal_after_floor())
		_add_reward()
		floor_num += 1
		if record_actions:
			action_log.append({"floor": floor_num, "keys": [], "reward_index": -1})
		_begin_floor()
		return
	if hearts <= 0:
		total_turns += turn
		outcome = "defeat"
		return
	for cid in hand:
		discard.append(cid)
	hand.clear()
	var new_phase: int = EnemyDB.cycle_index_for_balance(enemy, balance)
	if new_phase != phase_index and new_phase >= 0:
		phase_index = new_phase
		cycle_idx = 0
	else:
		cycle_idx += 1
	turn += 1
	_start_turn(false)

func run_to_end(max_turns: int = 240) -> String:
	var guard := 0
	while outcome == "" and guard < max_turns:
		play_turn()
		guard += 1
	return outcome
