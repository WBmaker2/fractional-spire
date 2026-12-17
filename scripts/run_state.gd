# scripts/run_state.gd — 런 상태 (자동 로드 RunState)
# 덱·하트·현재 층·층 시작 스냅샷(패배 재도전용)·시드 RNG·보상·기록 요약
# 난이도(수련/표준/도전)·오늘의 탑(날짜 시드)·보스 2페 첫 시도(전이) 측정 포함
extends Node

const DIFFICULTY_HEARTS := {"mastery": 6, "standard": 5, "challenge": 4}
const DIFFICULTY_HINT_LIMIT := {"mastery": -1, "standard": -1, "challenge": 2}
const DIFFICULTY_LABELS := {"mastery": "수련", "standard": "표준", "challenge": "도전"}

var card_db: CardDB
var enemy_db: EnemyDB
var tower_db: TowerDB

var active: bool = false
var deck: Array[String] = []
var hearts: int = 5
var max_hearts: int = 5
var floor_num: int = 1
var max_floor_reached: int = 1
var run_seed: int = 0
var run_turns: int = 0
var perfect_count: int = 0
var over_count: int = 0
var under_count: int = 0
var hints_used: int = 0
var pending_rewards: Array[String] = []
var last_reward_floor: int = 0
var last_result: Dictionary = {}
var floor_snapshot: Dictionary = {}
var first_over_seen: bool = false
# --- 난이도·오늘의 탑·전이 측정 ---
var difficulty: String = "standard"
var daily_mode: bool = false
var daily_key: String = ""
var hints_remaining: int = -1
var phase2_first_try_success: int = 0
var phase2_first_try_total: int = 0
var pending_card_tip: String = ""

func _ready() -> void:
	ensure_dbs()

func ensure_dbs() -> void:
	if card_db == null or not card_db.load_ok:
		card_db = CardDB.load_from_file()
	if enemy_db == null or not enemy_db.load_ok:
		enemy_db = EnemyDB.load_from_file()
	if tower_db == null or not tower_db.load_ok:
		tower_db = TowerDB.load_from_file()
	if tower_db.load_ok and not active:
		max_hearts = tower_db.max_hearts()

func ensure_run() -> void:
	ensure_dbs()
	if not active or deck.is_empty() or not tower_db.load_ok:
		start_new_run()

## 오늘의 탑 날짜 키 (YYYYMMDD, 기기 로컬 날짜)
static func current_daily_key() -> String:
	return date_to_daily_key(Time.get_date_string_from_system())

static func date_to_daily_key(date_text: String) -> String:
	var clean: String = date_text.replace("-", "").strip_edges()
	var digits := ""
	for ch in clean:
		if ch >= "0" and ch <= "9":
			digits += ch
	if digits.length() < 8:
		return ""
	return digits.substr(0, 8)

func difficulty_label(value: String = "") -> String:
	var d: String = difficulty if value.is_empty() else value
	return str(DIFFICULTY_LABELS.get(d, "표준"))

func hint_limit() -> int:
	return int(DIFFICULTY_HINT_LIMIT.get(difficulty, -1))

func is_challenge() -> bool:
	return difficulty == "challenge"

func start_new_run(seed_value: int = -1, difficulty_value: String = "", daily_mode_value: bool = false, daily_key_override: String = "") -> void:
	ensure_dbs()
	active = true
	daily_mode = daily_mode_value
	if daily_mode:
		daily_key = daily_key_override if not daily_key_override.is_empty() else current_daily_key()
		if daily_key.is_empty():
			daily_key = str(tower_db.default_seed())
		difficulty = "standard"
		# 오늘의 탑은 날짜 키를 시드로 써서 학급 전체가 같은 보상·손패를 받는다
		run_seed = int(daily_key) if seed_value < 0 else seed_value
	else:
		daily_key = ""
		difficulty = difficulty_value if DIFFICULTY_HEARTS.has(difficulty_value) else "standard"
		run_seed = seed_value if seed_value >= 0 else tower_db.default_seed()
	deck.clear()
	for id in card_db.starter_ids():
		deck.append(id)
	var base_max: int = tower_db.max_hearts()
	var diff_hearts: int = int(DIFFICULTY_HEARTS.get(difficulty, tower_db.starting_hearts()))
	max_hearts = maxi(base_max, diff_hearts)
	hearts = mini(max_hearts, diff_hearts)
	hints_remaining = int(DIFFICULTY_HINT_LIMIT.get(difficulty, -1))
	floor_num = 1
	max_floor_reached = 1
	run_turns = 0
	perfect_count = 0
	over_count = 0
	under_count = 0
	hints_used = 0
	phase2_first_try_success = 0
	phase2_first_try_total = 0
	pending_card_tip = ""
	pending_rewards.clear()
	last_reward_floor = 0
	last_result = {}
	first_over_seen = false
	_capture_snapshot()
	var save := _save_node()
	if save != null:
		for id in card_db.starter_ids():
			save.discover_card(id)
		save.record_run_started()
	if is_inside_tree():
		var metrics: Node = get_node_or_null("/root/BalanceMetrics")
		if metrics != null:
			metrics.call("record_run_started", difficulty, daily_mode)

func _capture_snapshot() -> void:
	floor_snapshot = {
		"floor_num": floor_num,
		"deck": deck.duplicate(),
		"hearts": hearts,
		"max_hearts": max_hearts,
		"run_turns": run_turns,
		"perfect": perfect_count,
		"over": over_count,
		"under": under_count,
		"hints_used": hints_used,
		"max_floor_reached": max_floor_reached,
		"difficulty": difficulty,
		"daily_mode": daily_mode,
		"daily_key": daily_key,
		"hints_remaining": hints_remaining,
		"phase2_first_try_success": phase2_first_try_success,
		"phase2_first_try_total": phase2_first_try_total,
		"pending_card_tip": pending_card_tip,
	}

func floor_seed(for_floor: int = -1) -> int:
	var f: int = floor_num if for_floor < 0 else for_floor
	return run_seed + f * 1009

func reward_seed(for_floor: int = -1) -> int:
	var f: int = floor_num if for_floor < 0 else for_floor
	return run_seed + f * 7919 + 17

## 층 보상 3장(중복 없음, 층별 희귀도 가중치, 시드 고정)
func make_reward_offer(for_floor: int = -1) -> Array[String]:
	ensure_dbs()
	var f: int = floor_num if for_floor < 0 else for_floor
	var weights_key := "floor1"
	var fdef: Dictionary = tower_db.floor_def(f)
	if not fdef.is_empty():
		var k: String = str(fdef.get("reward_weights_key", ""))
		if not k.is_empty():
			weights_key = k
	var pool: Array = []
	for id in card_db.reward_ids():
		pool.append(card_db.get_card(id))
	var rng := RandomNumberGenerator.new()
	rng.seed = reward_seed(f)
	return BattleRules.draw_reward_cards(pool, card_db.weights_for(weights_key), rng, tower_db.reward_count())

## 힌트 1회 사용 (도전 모드는 2회 제한). 사용할 수 있으면 true.
func use_hint() -> bool:
	if hints_remaining < 0:
		return true
	if hints_remaining <= 0:
		return false
	hints_remaining -= 1
	return true

## 보스 2페 의도 첫 시도 결과 기록 (전이 측정)
func record_phase2_attempt(success: bool) -> void:
	phase2_first_try_total += 1
	if success:
		phase2_first_try_success += 1

## 전투 승리: 하트·턴·통계 반영, 하트 회복, 보상 3장 준비. 결과 Dictionary 반환.
func on_floor_cleared(p_floor: int, p_hearts_left: int, p_turns: int, p_perfect: int, p_over: int, p_under: int, p_hints: int, sum_keys: Array = []) -> Dictionary:
	ensure_dbs()
	hearts = clampi(p_hearts_left, 1, max_hearts)
	run_turns += maxi(0, p_turns)
	perfect_count += maxi(0, p_perfect)
	over_count += maxi(0, p_over)
	under_count += maxi(0, p_under)
	hints_used += maxi(0, p_hints)
	max_floor_reached = maxi(max_floor_reached, p_floor)
	var save := _save_node()
	if save != null:
		for key in sum_keys:
			save.discover_sum(str(key))
	var healed := 0
	var reward_offer: Array[String] = []
	var is_final: bool = p_floor >= tower_db.floor_count()
	if not is_final:
		var before := hearts
		hearts = mini(max_hearts, hearts + tower_db.heal_after_floor())
		healed = hearts - before
		pending_rewards = make_reward_offer(p_floor)
		last_reward_floor = p_floor
		reward_offer = pending_rewards.duplicate()
	var res := {
		"floor": p_floor,
		"final": is_final,
		"healed": healed,
		"hearts": hearts,
		"reward_offer": reward_offer,
		"turns": run_turns,
		"stars": BattleRules.stars_for(is_final, hearts),
	}
	last_result = res.duplicate(true)
	return res

## 보상 카드 1장 선택 → 덱에 추가·도감 등록. 성공하면 true.
func choose_reward(card_id: String) -> bool:
	ensure_dbs()
	if not pending_rewards.has(card_id):
		return false
	var save := _save_node()
	var was_known: bool = save != null and save.is_card_discovered(card_id)
	deck.append(card_id)
	pending_rewards.clear()
	pending_card_tip = ""
	var card: Dictionary = card_db.get_card(card_id)
	var kind: String = str(card.get("kind", ""))
	# 처음 얻은 오라·드로우 카드는 다음 층 첫 턴에 소담이 한 줄 설명한다
	if not was_known and (kind == "aura" or kind == "draw"):
		pending_card_tip = card_id
	if save != null:
		save.discover_card(card_id)
	return true

## 다음 층 첫 턴 안내를 한 번만 꺼내 간다
func take_pending_card_tip() -> String:
	var id: String = pending_card_tip
	pending_card_tip = ""
	return id

## 다음 층으로 이동 + 층 시작 스냅샷 갱신
func advance_to_next_floor() -> void:
	ensure_dbs()
	floor_num = mini(floor_num + 1, tower_db.floor_count())
	max_floor_reached = maxi(max_floor_reached, floor_num)
	pending_rewards.clear()
	_capture_snapshot()

## 층 패배: 요약 저장 + 누적 통계 기록 (층 스냅샷은 유지 → 재도전 가능)
func on_floor_failed(summary: Dictionary) -> void:
	last_result = summary.duplicate(true)
	var save := _save_node()
	if save != null:
		save.record_defeat(int(summary.get("perfect", 0)), int(summary.get("over", 0)), int(summary.get("under", 0)))
		# 보스 2페 첫 시도 결과는 패배한 도전도 누적 통계에 남긴다(재도전 시 중복은 스냅샷 복원으로 방지)
		save.record_phase2_attempts(phase2_first_try_success, phase2_first_try_total)

## 이 층 다시 도전: 층 시작 시점의 덱·하트·통계·턴으로 복원 (보상·회복 재지급 없음)
func retry_floor() -> void:
	ensure_dbs()
	if floor_snapshot.is_empty():
		return
	floor_num = int(floor_snapshot.get("floor_num", floor_num))
	deck.clear()
	for id in (floor_snapshot.get("deck", []) as Array):
		deck.append(str(id))
	max_hearts = int(floor_snapshot.get("max_hearts", max_hearts))
	hearts = int(floor_snapshot.get("hearts", tower_db.starting_hearts()))
	run_turns = int(floor_snapshot.get("run_turns", 0))
	perfect_count = int(floor_snapshot.get("perfect", 0))
	over_count = int(floor_snapshot.get("over", 0))
	under_count = int(floor_snapshot.get("under", 0))
	hints_used = int(floor_snapshot.get("hints_used", 0))
	max_floor_reached = int(floor_snapshot.get("max_floor_reached", max_floor_reached))
	difficulty = str(floor_snapshot.get("difficulty", difficulty))
	daily_mode = bool(floor_snapshot.get("daily_mode", daily_mode))
	daily_key = str(floor_snapshot.get("daily_key", daily_key))
	hints_remaining = int(floor_snapshot.get("hints_remaining", -1))
	phase2_first_try_success = int(floor_snapshot.get("phase2_first_try_success", 0))
	phase2_first_try_total = int(floor_snapshot.get("phase2_first_try_total", 0))
	pending_card_tip = str(floor_snapshot.get("pending_card_tip", ""))
	pending_rewards.clear()
	active = true

## 보스 격파: 별·기록 저장. 결과 Dictionary 반환.
func record_final_clear() -> Dictionary:
	ensure_dbs()
	var stars: int = BattleRules.stars_for(true, hearts)
	var save := _save_node()
	var result := {
		"stars": stars,
		"hearts": hearts,
		"max_hearts": max_hearts,
		"turns": run_turns,
		"perfect": perfect_count,
		"over": over_count,
		"under": under_count,
		"hints_used": hints_used,
		"difficulty": difficulty,
		"difficulty_label": difficulty_label(),
		"daily_mode": daily_mode,
		"daily_key": daily_key,
		"phase2_first_try_success": phase2_first_try_success,
		"phase2_first_try_total": phase2_first_try_total,
		"best_updated": false,
		"best": {},
	}
	if save != null:
		var before: Dictionary = save.get_best()
		save.record_clear(stars, hearts, run_turns, perfect_count, over_count, under_count, difficulty, daily_key if daily_mode else "")
		save.record_phase2_attempts(phase2_first_try_success, phase2_first_try_total)
		var after: Dictionary = save.get_best()
		result["best_updated"] = after != before
		result["best"] = after
		result["mode_clears"] = save.get_mode_clears()
		if daily_mode:
			result["daily_best"] = save.get_daily_best(daily_key)
	last_result = result.duplicate(true)
	return result

func end_run() -> void:
	active = false
	pending_rewards.clear()
	floor_snapshot = {}
	last_result = {}

func _save_node() -> Node:
	if is_inside_tree() and has_node("/root/SaveGame"):
		return get_node("/root/SaveGame")
	return null
