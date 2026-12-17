# scripts/card_db.gd — data/cards.json 로더·검증기 (Phase 1 Step 1.5)
# 알 수 없는 kind·0 이하 분모·음수 비용 카드는 경고(push_warning) 후 건너뛰고,
# 빠진 선택 필드는 기본값으로 보완한다.
class_name CardDB
extends RefCounted

const DEFAULT_PATH := "res://data/cards.json"
const VALID_KINDS: Array[String] = ["shield", "draw", "aura"]
const VALID_RARITIES: Array[String] = ["starter", "common", "uncommon", "rare"]
const DEFAULT_RARITY_WEIGHTS := {
	"floor1": {"common": 62, "uncommon": 30, "rare": 8},
	"floor2": {"common": 45, "uncommon": 40, "rare": 15},
}

var cards: Dictionary = {}          # id(String) -> 정규화된 카드 Dictionary
var starter_deck: Array[String] = []
var reward_pool: Array[String] = []
var rarity_weights: Dictionary = {}
var warnings: Array[String] = []
var load_ok: bool = false

static func load_from_file(path: String = DEFAULT_PATH) -> CardDB:
	var db := CardDB.new()
	db._load_file(path)
	return db

static func from_dict(data: Dictionary) -> CardDB:
	var db := CardDB.new()
	db._parse(data)
	return db

func _warn(message: String) -> void:
	warnings.append(message)
	push_warning("[CardDB] " + message)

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
		_warn("카드 데이터 파일이 없습니다: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		_warn("카드 JSON을 읽을 수 없습니다: %s" % path)
		return
	_parse(parsed as Dictionary)

func _parse(data: Dictionary) -> void:
	cards.clear()
	starter_deck.clear()
	reward_pool.clear()
	rarity_weights = {}
	warnings.clear()
	load_ok = false

	var raw_cards: Variant = data.get("cards", [])
	if typeof(raw_cards) != TYPE_ARRAY:
		_warn("cards는 배열이어야 합니다")
		return
	for raw in (raw_cards as Array):
		if typeof(raw) != TYPE_DICTIONARY:
			_warn("카드 항목이 객체가 아니어서 건너뜁니다")
			continue
		var card := _normalize_card(raw as Dictionary)
		if card.is_empty():
			continue
		var id: String = str(card["id"])
		if cards.has(id):
			_warn("중복 카드 id를 건너뜁니다: %s" % id)
			continue
		cards[id] = card

	if cards.is_empty():
		_warn("유효한 카드가 하나도 없습니다")
		return

	# 시작 덱 — 중복 허용(같은 카드 여러 장), 없는 id는 경고 후 제외
	starter_deck = _filter_ids(data.get("starter_deck", null), "starter_deck", true)
	if starter_deck.is_empty():
		for id in card_ids():
			var c: Dictionary = cards[id]
			if str(c.get("rarity", "")) == "starter":
				starter_deck.append(id)
		if not starter_deck.is_empty():
			_warn("starter_deck이 없어 starter 희귀도 카드로 기본 구성을 만들었습니다")

	# 보상 풀 — 중복 없는 id 목록, 없으면 starter가 아닌 모든 카드
	reward_pool = _filter_ids(data.get("reward_pool", null), "reward_pool", false)
	if reward_pool.is_empty():
		for id in card_ids():
			var c: Dictionary = cards[id]
			if str(c.get("rarity", "")) != "starter":
				reward_pool.append(id)
		if not reward_pool.is_empty():
			_warn("reward_pool이 없어 starter가 아닌 카드로 기본 풀을 만들었습니다")

	rarity_weights = _parse_weights(data.get("rarity_weights", null))
	load_ok = true

func _normalize_card(raw: Dictionary) -> Dictionary:
	var id_value: Variant = raw.get("id", "")
	var id: String = str(id_value).strip_edges() if typeof(id_value) == TYPE_STRING else ""
	if id.is_empty():
		_warn("id가 없는 카드를 건너뜁니다")
		return {}
	var kind_value: Variant = raw.get("kind", "")
	var kind: String = str(kind_value) if typeof(kind_value) == TYPE_STRING else ""
	if not VALID_KINDS.has(kind):
		_warn("알 수 없는 kind '%s' — 카드 %s를 건너뜁니다" % [kind, id])
		return {}

	# 비용: 기본 1, 음수·정수가 아니면 건너뜀
	var cost_value: Variant = raw.get("cost", 1)
	var cost_parsed: Variant = _as_int(cost_value)
	if cost_parsed == null:
		_warn("비용이 정수가 아닌 카드 %s를 건너뜁니다" % id)
		return {}
	var cost: int = int(cost_parsed)
	if cost < 0:
		_warn("음수 비용 카드 %s를 건너뜁니다" % id)
		return {}

	var name_value: Variant = raw.get("name", "")
	var card_name: String = id
	if typeof(name_value) == TYPE_STRING and not str(name_value).strip_edges().is_empty():
		card_name = str(name_value).strip_edges()

	var rarity_value: Variant = raw.get("rarity", "common")
	var rarity: String = str(rarity_value) if typeof(rarity_value) == TYPE_STRING else ""
	if not VALID_RARITIES.has(rarity):
		_warn("카드 %s의 희귀도 '%s'를 알 수 없어 common으로 보완합니다" % [id, rarity])
		rarity = "common"

	var codex_value: Variant = raw.get("codex_id", "")
	var codex_id: String = str(codex_value).strip_edges() if typeof(codex_value) == TYPE_STRING else ""
	if codex_id.is_empty():
		codex_id = id

	var desc_value: Variant = raw.get("desc", "")
	var desc: String = str(desc_value) if typeof(desc_value) == TYPE_STRING else ""

	var card: Dictionary = {
		"id": id,
		"name": card_name,
		"kind": kind,
		"cost": cost,
		"rarity": rarity,
		"codex_id": codex_id,
		"desc": desc,
	}

	match kind:
		"shield":
			var num_parsed: Variant = _as_int(raw.get("num", null))
			var den_parsed: Variant = _as_int(raw.get("den", null))
			if num_parsed == null or den_parsed == null:
				_warn("분수 값이 없는 수호 카드 %s를 건너뜁니다" % id)
				return {}
			var num: int = int(num_parsed)
			var den: int = int(den_parsed)
			if den <= 0:
				_warn("분모가 0 이하인 카드 %s를 건너뜁니다" % id)
				return {}
			if num <= 0:
				_warn("분자가 0 이하인 수호 카드 %s를 건너뜁니다" % id)
				return {}
			var f: Dictionary = Frac.simplify(num, den)
			card["num"] = int(f["num"])
			card["den"] = int(f["den"])
			if desc.is_empty():
				desc = "방패 +%s" % Frac.to_text(num, den)
		"draw":
			var draw_parsed: Variant = _as_int(raw.get("draw", 1))
			var draw_count: int = int(draw_parsed) if draw_parsed != null else 1
			if draw_count < 1:
				_warn("카드 %s의 draw 값이 1 미만이라 1로 보완합니다" % id)
				draw_count = 1
			card["draw"] = draw_count
			if desc.is_empty():
				desc = "카드 %d장을 뽑아요" % draw_count
		"aura":
			var mult_parsed: Variant = _as_int(raw.get("next_shield_multiplier", 2))
			var mult: int = int(mult_parsed) if mult_parsed != null else 2
			if mult < 2:
				_warn("카드 %s의 배수 값이 2 미만이라 2로 보완합니다" % id)
				mult = 2
			card["next_shield_multiplier"] = mult
			if desc.is_empty():
				desc = "이번 턴 다음 수호 카드를 %d회 발동" % mult

	card["desc"] = desc
	return card

func _filter_ids(raw: Variant, label: String, allow_duplicates: bool) -> Array[String]:
	var out: Array[String] = []
	if typeof(raw) != TYPE_ARRAY:
		if raw != null:
			_warn("%s는 배열이어야 합니다" % label)
		return out
	for item in (raw as Array):
		if typeof(item) != TYPE_STRING:
			_warn("%s의 문자열이 아닌 항목을 건너뜁니다" % label)
			continue
		var id: String = str(item)
		if not cards.has(id):
			_warn("%s에 없는 카드 id '%s'를 건너뜁니다" % [label, id])
			continue
		if not allow_duplicates and out.has(id):
			_warn("%s의 중복 id '%s'를 건너뜁니다" % [label, id])
			continue
		out.append(id)
	return out

func _parse_weights(raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	for floor_key in DEFAULT_RARITY_WEIGHTS.keys():
		var defaults: Dictionary = DEFAULT_RARITY_WEIGHTS[floor_key]
		result[floor_key] = defaults.duplicate()
	if typeof(raw) != TYPE_DICTIONARY:
		return result
	for floor_key in (raw as Dictionary).keys():
		var key: String = str(floor_key)
		var source: Variant = (raw as Dictionary)[floor_key]
		if typeof(source) != TYPE_DICTIONARY:
			_warn("rarity_weights[%s]가 객체가 아니어서 기본값을 씁니다" % key)
			continue
		var weights: Dictionary = {}
		for rarity in ["common", "uncommon", "rare"]:
			var parsed: Variant = _as_int((source as Dictionary).get(rarity, 0))
			var value: int = int(parsed) if parsed != null else 0
			if value < 0:
				_warn("rarity_weights[%s].%s가 음수라 0으로 보완합니다" % [key, rarity])
				value = 0
			weights[rarity] = value
		result[key] = weights
	return result

# --- 조회 도우미 ---

func has_card(id: String) -> bool:
	return cards.has(id)

func get_card(id: String) -> Dictionary:
	var card: Variant = cards.get(id, null)
	if typeof(card) == TYPE_DICTIONARY:
		return (card as Dictionary).duplicate(true)
	return {}

func card_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in cards.keys():
		ids.append(str(key))
	ids.sort()
	return ids

func reward_ids() -> Array[String]:
	return reward_pool.duplicate()

func starter_ids() -> Array[String]:
	return starter_deck.duplicate()

func weights_for(key: String) -> Dictionary:
	var weights: Variant = rarity_weights.get(key, null)
	if typeof(weights) == TYPE_DICTIONARY:
		return (weights as Dictionary).duplicate()
	var fallback: Dictionary = DEFAULT_RARITY_WEIGHTS["floor1"]
	return fallback.duplicate()

## 도감용: codex_id로 묶인 카드 그룹 목록(등장 순서 유지)
func codex_groups() -> Array[Dictionary]:
	var order: Array[String] = []
	var groups: Dictionary = {}
	for id in card_ids():
		var card: Dictionary = cards[id]
		var codex_id: String = str(card.get("codex_id", id))
		if not groups.has(codex_id):
			order.append(codex_id)
			groups[codex_id] = {
				"codex_id": codex_id,
				"name": str(card.get("name", id)),
				"kind": str(card.get("kind", "")),
				"ids": [],
				"card": card.duplicate(true),
			}
		var group: Dictionary = groups[codex_id]
		var ids: Array = group["ids"]
		ids.append(id)
	var out: Array[Dictionary] = []
	for codex_id in order:
		var g: Dictionary = groups[codex_id]
		out.append(g)
	# 도감 보기 좋은 순서: 수호(작은 값 → 큰 값) → 드로우 → 오라(×2 → ×3)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> int:
		var ca: Dictionary = a.get("card", {})
		var cb: Dictionary = b.get("card", {})
		var ka: int = _kind_order(str(ca.get("kind", "")))
		var kb: int = _kind_order(str(cb.get("kind", "")))
		if ka != kb:
			return ka < kb
		if ka == 0:
			return Frac.cmp(int(ca.get("num", 0)), int(ca.get("den", 1)), int(cb.get("num", 0)), int(cb.get("den", 1))) < 0
		if ka == 2:
			return int(ca.get("next_shield_multiplier", 2)) < int(cb.get("next_shield_multiplier", 2))
		return 0)
	return out

static func _kind_order(kind: String) -> int:
	if kind == "shield":
		return 0
	if kind == "draw":
		return 1
	return 2
