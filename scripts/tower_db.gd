# scripts/tower_db.gd — data/tower.json 로더 (층 구성·보상 규칙 키·시드·치유량·기본 수치)
class_name TowerDB
extends RefCounted

const DEFAULT_PATH := "res://data/tower.json"
const DEFAULTS := {
	"default_seed": 20261217,
	"starting_hearts": 5,
	"max_hearts": 5,
	"energy_per_turn": 3,
	"draw_per_turn": 5,
	"hand_limit": 10,
	"heal_after_floor": 1,
	"hint_idle_seconds": 10.0,
	"reward_count": 3,
}

var data: Dictionary = {}
var floors: Array[Dictionary] = []
var warnings: Array[String] = []
var load_ok: bool = false

static func load_from_file(path: String = DEFAULT_PATH) -> TowerDB:
	var db := TowerDB.new()
	db._load_file(path)
	return db

static func from_dict(raw: Dictionary) -> TowerDB:
	var db := TowerDB.new()
	db._parse(raw)
	return db

func _warn(message: String) -> void:
	warnings.append(message)
	push_warning("[TowerDB] " + message)

func _load_file(path: String) -> void:
	load_ok = false
	if not FileAccess.file_exists(path):
		_warn("탑 데이터 파일이 없습니다: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		_warn("탑 JSON을 읽을 수 없습니다: %s" % path)
		return
	_parse(parsed as Dictionary)

func _parse(raw: Dictionary) -> void:
	data = raw.duplicate(true)
	floors.clear()
	warnings.clear()
	load_ok = false
	var floors_value: Variant = raw.get("floors", [])
	if typeof(floors_value) != TYPE_ARRAY:
		_warn("floors는 배열이어야 합니다")
		return
	for item in (floors_value as Array):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var floor_dict: Dictionary = item
		var floor_value: Variant = floor_dict.get("floor", 0)
		var floor_num: int = int(floor_value) if typeof(floor_value) in [TYPE_INT, TYPE_FLOAT] else 0
		var enemy_id: String = str(floor_dict.get("enemy", ""))
		if floor_num < 1 or enemy_id.is_empty():
			_warn("층 항목에 floor 또는 enemy가 없어 건너뜁니다")
			continue
		var first_hand: Array[String] = []
		var fh_value: Variant = floor_dict.get("first_hand", [])
		if typeof(fh_value) == TYPE_ARRAY:
			for id in (fh_value as Array):
				if typeof(id) == TYPE_STRING and not str(id).is_empty():
					first_hand.append(str(id))
		floors.append({
			"floor": floor_num,
			"enemy": enemy_id,
			"name": str(floor_dict.get("name", "%d층" % floor_num)),
			"rule": str(floor_dict.get("rule", "")),
			"first_hand": first_hand,
			"reward": bool(floor_dict.get("reward", floor_num < 3)),
			"reward_weights_key": str(floor_dict.get("reward_weights_key", "")),
		})
	floors.sort_custom(func(a: Dictionary, b: Dictionary) -> int:
		return int(a["floor"]) < int(b["floor"]))
	load_ok = not floors.is_empty()
	if floors.is_empty():
		_warn("유효한 층이 하나도 없습니다")

func floor_def(floor_num: int) -> Dictionary:
	for f in floors:
		if int(f.get("floor", 0)) == floor_num:
			return f.duplicate(true)
	return {}

func floor_count() -> int:
	return floors.size()

func first_hand(floor_num: int) -> Array[String]:
	var def := floor_def(floor_num)
	var out: Array[String] = []
	if def.is_empty():
		return out
	var ids: Variant = def.get("first_hand", [])
	if typeof(ids) == TYPE_ARRAY:
		for id in (ids as Array):
			out.append(str(id))
	return out

func _int_setting(key: String) -> int:
	var value: Variant = data.get(key, DEFAULTS.get(key, 0))
	if typeof(value) in [TYPE_INT, TYPE_FLOAT]:
		return int(value)
	return int(DEFAULTS.get(key, 0))

func _float_setting(key: String) -> float:
	var value: Variant = data.get(key, DEFAULTS.get(key, 0.0))
	if typeof(value) in [TYPE_INT, TYPE_FLOAT]:
		return float(value)
	return float(DEFAULTS.get(key, 0.0))

func default_seed() -> int:
	return _int_setting("default_seed")

func starting_hearts() -> int:
	return maxi(1, _int_setting("starting_hearts"))

func max_hearts() -> int:
	return maxi(starting_hearts(), _int_setting("max_hearts"))

func energy_per_turn() -> int:
	return maxi(1, _int_setting("energy_per_turn"))

func draw_per_turn() -> int:
	return maxi(1, _int_setting("draw_per_turn"))

func hand_limit() -> int:
	return maxi(1, _int_setting("hand_limit"))

func heal_after_floor() -> int:
	return maxi(0, _int_setting("heal_after_floor"))

func hint_idle_seconds() -> float:
	return maxf(1.0, _float_setting("hint_idle_seconds"))

func reward_count() -> int:
	return maxi(1, _int_setting("reward_count"))

func stars() -> Dictionary:
	var value: Variant = data.get("stars", null)
	var result: Dictionary = {"clear": 1, "hearts_4": 2, "hearts_5": 3}
	if typeof(value) == TYPE_DICTIONARY:
		for key in result.keys():
			var v: Variant = (value as Dictionary).get(key, result[key])
			if typeof(v) in [TYPE_FLOAT, TYPE_INT]:
				result[key] = int(v)
	return result
