# scripts/enemy_db.gd — data/enemies.json 로더·검증기 + 페이즈/의도 조회 (Phase 1 Step 1.5)
# 의도는 [num, den] 배열을 기약분수 {"num", "den"}로 정규화한다.
# cycles는 from_balance 내림차순으로 정렬해 두고, 현재 균형 이하(from_balance >= balance)인
# 마지막 사이클을 고른다. (균형 4~3 → from_balance 4 사이클, 균형 2~1 → from_balance 2 사이클)
class_name EnemyDB
extends RefCounted

const DEFAULT_PATH := "res://data/enemies.json"

var enemies: Dictionary = {}       # id(String) -> 정규화된 적 Dictionary
var warnings: Array[String] = []
var load_ok: bool = false

static func load_from_file(path: String = DEFAULT_PATH) -> EnemyDB:
	var db := EnemyDB.new()
	db._load_file(path)
	return db

static func from_dict(data: Dictionary) -> EnemyDB:
	var db := EnemyDB.new()
	db._parse(data)
	return db

func _warn(message: String) -> void:
	warnings.append(message)
	push_warning("[EnemyDB] " + message)

static func _as_int(value: Variant) -> Variant:
	if typeof(value) == TYPE_INT:
		return int(value)
	if typeof(value) == TYPE_FLOAT:
		var f: float = float(value)
		if is_finite(f) and f == floorf(f):
			return int(f)
	return null

func _load_file(path: String) -> void:
	load_ok = false
	if not FileAccess.file_exists(path):
		_warn("적 데이터 파일이 없습니다: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		_warn("적 JSON을 읽을 수 없습니다: %s" % path)
		return
	_parse(parsed as Dictionary)

func _parse(data: Dictionary) -> void:
	enemies.clear()
	warnings.clear()
	load_ok = false
	var raw_enemies: Variant = data.get("enemies", [])
	if typeof(raw_enemies) != TYPE_ARRAY:
		_warn("enemies는 배열이어야 합니다")
		return
	for raw in (raw_enemies as Array):
		if typeof(raw) != TYPE_DICTIONARY:
			_warn("적 항목이 객체가 아니어서 건너뜁니다")
			continue
		var enemy := _normalize_enemy(raw as Dictionary)
		if enemy.is_empty():
			continue
		var id: String = str(enemy["id"])
		if enemies.has(id):
			_warn("중복 적 id를 건너뜁니다: %s" % id)
			continue
		enemies[id] = enemy
	load_ok = not enemies.is_empty()
	if enemies.is_empty():
		_warn("유효한 적이 하나도 없습니다")

func _text_field(raw: Dictionary, key: String, fallback: String = "") -> String:
	var value: Variant = raw.get(key, "")
	if typeof(value) == TYPE_STRING:
		return str(value)
	return fallback

func _normalize_enemy(raw: Dictionary) -> Dictionary:
	var id: String = _text_field(raw, "id").strip_edges()
	if id.is_empty():
		_warn("id가 없는 적을 건너뜁니다")
		return {}
	var ename: String = _text_field(raw, "name", id).strip_edges()
	if ename.is_empty():
		ename = id

	var floor_parsed: Variant = _as_int(raw.get("floor", 1))
	var floor_num: int = int(floor_parsed) if floor_parsed != null else 1
	if floor_num < 1:
		_warn("적 %s의 floor가 1 미만이라 1로 보완합니다" % id)
		floor_num = 1

	var balance_parsed: Variant = _as_int(raw.get("balance_max", 0))
	if balance_parsed == null or int(balance_parsed) < 1:
		_warn("적 %s의 balance_max가 1 미만이라 건너뜁니다" % id)
		return {}
	var balance_max: int = int(balance_parsed)

	var damage_parsed: Variant = _as_int(raw.get("damage", 1))
	var damage: int = int(damage_parsed) if damage_parsed != null else 1
	if damage < 1:
		_warn("적 %s의 damage가 1 미만이라 1로 보완합니다" % id)
		damage = 1

	var cycles_value: Variant = raw.get("cycles", [])
	if typeof(cycles_value) != TYPE_ARRAY:
		_warn("적 %s의 cycles가 배열이 아니어서 건너뜁니다" % id)
		return {}
	var cycles: Array[Dictionary] = []
	for raw_cycle in (cycles_value as Array):
		if typeof(raw_cycle) != TYPE_DICTIONARY:
			_warn("적 %s의 사이클 항목이 객체가 아니어서 건너뜁니다" % id)
			continue
		var cycle_dict: Dictionary = raw_cycle
		var from_parsed: Variant = _as_int(cycle_dict.get("from_balance", balance_max))
		var from_balance: int = int(from_parsed) if from_parsed != null else balance_max
		if from_balance < 1 or from_balance > balance_max:
			_warn("적 %s의 from_balance(%d)가 범위를 벗어나 보완합니다" % [id, from_balance])
			from_balance = clampi(from_balance, 1, balance_max)
		var intents: Array[Dictionary] = []
		var intents_value: Variant = cycle_dict.get("intents", [])
		if typeof(intents_value) == TYPE_ARRAY:
			for raw_intent in (intents_value as Array):
				var frac := _parse_intent(raw_intent)
				if frac.is_empty():
					_warn("적 %s의 잘못된 의도를 건너뜁니다" % id)
					continue
				intents.append(frac)
		if intents.is_empty():
			_warn("적 %s의 의도가 비어 있는 사이클을 건너뜁니다" % id)
			continue
		cycles.append({
			"from_balance": from_balance,
			"is_awakened": bool(cycle_dict.get("is_awakened", false)),
			"intents": intents,
		})
	if cycles.is_empty():
		_warn("적 %s에 쓸 수 있는 의도 사이클이 없어 건너뜁니다" % id)
		return {}
	cycles.sort_custom(func(a: Dictionary, b: Dictionary) -> int:
		return int(a["from_balance"]) > int(b["from_balance"]))

	return {
		"id": id,
		"name": ename,
		"floor": floor_num,
		"balance_max": balance_max,
		"damage": damage,
		"cycles": cycles,
		"intro": _text_field(raw, "intro"),
		"defeat": _text_field(raw, "defeat"),
		"awaken_line": _text_field(raw, "awaken_line"),
	}

func _parse_intent(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_ARRAY:
		return {}
	var arr: Array = raw
	if arr.size() < 2:
		return {}
	var n_parsed: Variant = _as_int(arr[0])
	var d_parsed: Variant = _as_int(arr[1])
	if n_parsed == null or d_parsed == null:
		return {}
	var n: int = int(n_parsed)
	var d: int = int(d_parsed)
	if n <= 0 or d <= 0:
		return {}
	return Frac.simplify(n, d)

# --- 조회 도우미 ---

func has_enemy(id: String) -> bool:
	return enemies.has(id)

func get_enemy(id: String) -> Dictionary:
	var enemy: Variant = enemies.get(id, null)
	if typeof(enemy) == TYPE_DICTIONARY:
		return (enemy as Dictionary).duplicate(true)
	return {}

func enemy_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in enemies.keys():
		ids.append(str(key))
	ids.sort()
	return ids

func get_enemy_for_floor(floor_num: int) -> Dictionary:
	for id in enemy_ids():
		var enemy: Dictionary = enemies[id]
		if int(enemy.get("floor", 0)) == floor_num:
			return enemy.duplicate(true)
	return {}

## 현재 균형에서 사용할 사이클의 인덱스 (cycles는 from_balance 내림차순). 없으면 -1.
## 예) 탑지기 cycles=[{4, 1페}, {2, 각성}] → 균형 4·3 → 0, 균형 2·1 → 1
static func cycle_index_for_balance(enemy: Dictionary, balance: int) -> int:
	var cycles_value: Variant = enemy.get("cycles", [])
	if typeof(cycles_value) != TYPE_ARRAY:
		return -1
	var cycles: Array = cycles_value
	if cycles.is_empty():
		return -1
	var chosen := -1
	for i in cycles.size():
		var c: Variant = cycles[i]
		if typeof(c) != TYPE_DICTIONARY:
			continue
		if balance <= int((c as Dictionary).get("from_balance", 0)):
			chosen = i
	if chosen < 0:
		chosen = 0
	return chosen

static func cycle_for_balance(enemy: Dictionary, balance: int) -> Dictionary:
	var idx := cycle_index_for_balance(enemy, balance)
	if idx < 0:
		return {}
	var cycles: Array = enemy.get("cycles", [])
	var c: Variant = cycles[idx]
	if typeof(c) == TYPE_DICTIONARY:
		return (c as Dictionary).duplicate(true)
	return {}

static func is_awakened_cycle(enemy: Dictionary, balance: int) -> bool:
	var cycle := cycle_for_balance(enemy, balance)
	return bool(cycle.get("is_awakened", false))

## 사이클 인덱스(0부터)로 그 사이클의 의도 하나를 반환 (인덱스는 사이클 길이로 순환)
static func intent_at(enemy: Dictionary, balance: int, cycle_index: int) -> Dictionary:
	var cycle := cycle_for_balance(enemy, balance)
	if cycle.is_empty():
		return {}
	var intents_value: Variant = cycle.get("intents", [])
	if typeof(intents_value) != TYPE_ARRAY:
		return {}
	var intents: Array = intents_value
	if intents.is_empty():
		return {}
	var idx: int = posmod(cycle_index, intents.size())
	var it: Variant = intents[idx]
	if typeof(it) == TYPE_DICTIONARY:
		return (it as Dictionary).duplicate()
	return {}

## 의도 표시 문자열: {"num": 5, "den": 4} → "공격 1과 1/4"
static func intent_display(intent: Dictionary, prefix: String = "공격") -> String:
	if intent.is_empty():
		return ""
	return "%s %s" % [prefix, Frac.to_text(int(intent.get("num", 0)), int(intent.get("den", 1)))]
