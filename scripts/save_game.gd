# scripts/save_game.gd — 기록·도감 로컬 JSON 저장·복원 (자동 로드 SaveGame)
# 파일: user://fractional_spire_save.json — 서버·계정 없음, 기기 로컬에만 저장
# 선행 프로젝트 fraction-gems/scripts/save_game.gd의 검증·손상 복구 패턴을 재사용했다.
extends Node

const SAVE_PATH := "user://fractional_spire_save.json"
const SAVE_VERSION := 1
const MAX_STARS := 3
const MAX_HEARTS := 5
const MAX_COUNT := 1_000_000_000

var best: Dictionary = {}
var discovered_cards: Array[String] = []
var discovered_sums: Array[String] = []
var seen_intro: Array[String] = []
var stats: Dictionary = {}
var last_save_ok: bool = true
var save_path: String = SAVE_PATH

func _ready() -> void:
	load_progress()

func _default_best() -> Dictionary:
	return {"clears": 0, "max_stars": 0, "min_turns": 0, "best_perfect": 0, "best_hearts_left": 0}

func _default_stats() -> Dictionary:
	return {"perfect_total": 0, "over_total": 0, "fail_total": 0, "runs": 0}

func _reset_progress_fields() -> void:
	best = _default_best()
	discovered_cards = []
	discovered_sums = []
	seen_intro = []
	stats = _default_stats()

func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT

func _read_int(value: Variant, fallback: int, lo: int, hi: int, label: String) -> int:
	if not _is_number(value):
		push_warning("SaveGame: %s 값이 올바르지 않아 %d로 복구합니다." % [label, fallback])
		return fallback
	if typeof(value) == TYPE_FLOAT:
		var f: float = float(value)
		if is_nan(f) or is_inf(f):
			push_warning("SaveGame: %s 값이 올바르지 않아 %d로 복구합니다." % [label, fallback])
			return fallback
		if f < float(lo):
			return lo
		if f > float(hi):
			return hi
		return int(f)
	return clampi(int(value), lo, hi)

func _read_string_list(value: Variant, label: String) -> Array[String]:
	var out: Array[String] = []
	if typeof(value) != TYPE_ARRAY:
		push_warning("SaveGame: %s 항목이 손상되어 빈 목록으로 복구합니다." % label)
		return out
	for item in (value as Array):
		if typeof(item) != TYPE_STRING:
			push_warning("SaveGame: %s의 잘못된 항목을 건너뜁니다." % label)
			continue
		var clean: String = str(item).strip_edges()
		if not clean.is_empty() and not out.has(clean):
			out.append(clean)
	return out

func load_progress(path: String = "") -> bool:
	var target: String = save_path if path.is_empty() else path
	_reset_progress_fields()
	if not FileAccess.file_exists(target):
		return false
	var file := FileAccess.open(target, FileAccess.READ)
	if file == null:
		push_warning("SaveGame: 세이브 파일을 열 수 없습니다 (오류 %d). 기본값으로 시작합니다." % FileAccess.get_open_error())
		return false
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		push_warning("SaveGame: 세이브 파일이 손상되었습니다 (%s, %d행). 기본값으로 복구합니다." % [json.get_error_message(), json.get_error_line()])
		return false
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("SaveGame: 세이브 파일이 손상되었습니다 (최상위가 객체가 아님). 기본값으로 복구합니다.")
		return false
	var data: Dictionary = parsed
	var raw_version: Variant = data.get("version", SAVE_VERSION)
	if not _is_number(raw_version) or int(raw_version) != SAVE_VERSION:
		push_warning("SaveGame: 지원하지 않는 세이브 버전 '%s'입니다. 기본값으로 복구합니다." % str(raw_version))
		return false

	var raw_best: Variant = data.get("best", {})
	if typeof(raw_best) == TYPE_DICTIONARY:
		var b: Dictionary = raw_best
		best = {
			"clears": _read_int(b.get("clears", 0), 0, 0, MAX_COUNT, "best.clears"),
			"max_stars": _read_int(b.get("max_stars", 0), 0, 0, MAX_STARS, "best.max_stars"),
			"min_turns": _read_int(b.get("min_turns", 0), 0, 0, MAX_COUNT, "best.min_turns"),
			"best_perfect": _read_int(b.get("best_perfect", 0), 0, 0, MAX_COUNT, "best.best_perfect"),
			"best_hearts_left": _read_int(b.get("best_hearts_left", 0), 0, 0, MAX_HEARTS, "best.best_hearts_left"),
		}
	else:
		push_warning("SaveGame: best 항목이 손상되어 기본값으로 복구합니다.")

	discovered_cards = _read_string_list(data.get("discovered_cards", []), "discovered_cards")
	discovered_sums = _read_string_list(data.get("discovered_sums", []), "discovered_sums")
	seen_intro = _read_string_list(data.get("seen_intro", []), "seen_intro")

	var raw_stats: Variant = data.get("stats", {})
	if typeof(raw_stats) == TYPE_DICTIONARY:
		var s: Dictionary = raw_stats
		stats = {
			"perfect_total": _read_int(s.get("perfect_total", 0), 0, 0, MAX_COUNT, "stats.perfect_total"),
			"over_total": _read_int(s.get("over_total", 0), 0, 0, MAX_COUNT, "stats.over_total"),
			"fail_total": _read_int(s.get("fail_total", 0), 0, 0, MAX_COUNT, "stats.fail_total"),
			"runs": _read_int(s.get("runs", 0), 0, 0, MAX_COUNT, "stats.runs"),
		}
	else:
		push_warning("SaveGame: stats 항목이 손상되어 기본값으로 복구합니다.")
	return true

func save_progress(path: String = "") -> bool:
	var target: String = save_path if path.is_empty() else path
	var data := {
		"version": SAVE_VERSION,
		"best": best,
		"discovered_cards": discovered_cards,
		"discovered_sums": discovered_sums,
		"seen_intro": seen_intro,
		"stats": stats,
	}
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		last_save_ok = false
		push_warning("SaveGame: 세이브 파일을 저장할 수 없습니다 (오류 %d)." % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(data, "\t") + "\n")
	file.close()
	last_save_ok = true
	return true

func reset_progress(save_now: bool = true) -> void:
	_reset_progress_fields()
	if save_now:
		save_progress()

# --- 도감 ---

func discover_card(card_id: String) -> bool:
	var clean: String = card_id.strip_edges()
	if clean.is_empty() or discovered_cards.has(clean):
		return false
	discovered_cards.append(clean)
	save_progress()
	return true

func discover_sum(key: String) -> bool:
	var clean: String = key.strip_edges()
	if clean.is_empty() or discovered_sums.has(clean):
		return false
	discovered_sums.append(clean)
	save_progress()
	return true

func mark_seen_intro(enemy_id: String) -> bool:
	var clean: String = enemy_id.strip_edges()
	if clean.is_empty() or seen_intro.has(clean):
		return false
	seen_intro.append(clean)
	save_progress()
	return true

func is_card_discovered(card_id: String) -> bool:
	return discovered_cards.has(card_id)

func is_sum_discovered(key: String) -> bool:
	return discovered_sums.has(key)

func is_intro_seen(enemy_id: String) -> bool:
	return seen_intro.has(enemy_id)

# --- 기록 ---

func get_best() -> Dictionary:
	return best.duplicate()

func get_stats() -> Dictionary:
	return stats.duplicate()

## 새 런 시작 횟수
func record_run_started() -> void:
	stats["runs"] = int(stats.get("runs", 0)) + 1
	save_progress()

## 층 패배: 누적 통계만 더한다 (베스트 기록은 유지)
func record_defeat(perfect_count: int, over_count: int, fail_count: int) -> void:
	stats["perfect_total"] = int(stats.get("perfect_total", 0)) + maxi(0, perfect_count)
	stats["over_total"] = int(stats.get("over_total", 0)) + maxi(0, over_count)
	stats["fail_total"] = int(stats.get("fail_total", 0)) + maxi(0, fail_count)
	save_progress()

## 보스 격파: 베스트 기록 갱신 + 누적 통계
func record_clear(stars: int, hearts_left: int, turns: int, perfect_count: int, over_count: int = 0, fail_count: int = 0) -> void:
	best["clears"] = int(best.get("clears", 0)) + 1
	best["max_stars"] = maxi(int(best.get("max_stars", 0)), clampi(stars, 1, MAX_STARS))
	best["best_perfect"] = maxi(int(best.get("best_perfect", 0)), maxi(0, perfect_count))
	best["best_hearts_left"] = maxi(int(best.get("best_hearts_left", 0)), clampi(hearts_left, 0, MAX_HEARTS))
	var t: int = maxi(1, turns)
	var prev_min: int = int(best.get("min_turns", 0))
	if prev_min <= 0 or t < prev_min:
		best["min_turns"] = t
	stats["perfect_total"] = int(stats.get("perfect_total", 0)) + maxi(0, perfect_count)
	stats["over_total"] = int(stats.get("over_total", 0)) + maxi(0, over_count)
	stats["fail_total"] = int(stats.get("fail_total", 0)) + maxi(0, fail_count)
	save_progress()
