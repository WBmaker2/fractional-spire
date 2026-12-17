# scripts/save_game.gd — 기록·도감 로컬 JSON 저장·복원 (자동 로드 SaveGame)
# 파일: user://fractional_spire_save.json — 서버·계정 없음, 기기 로컬에만 저장
# v2: 난이도별 클리어(mode_clears)·오늘의 탑 날짜별 최고 기록(daily_best)·보스 2페 첫 시도 통계 추가 (v1 자동 이전)
# 선행 프로젝트 fraction-gems/scripts/save_game.gd의 검증·손상 복구 패턴을 재사용했다.
extends Node

const SAVE_PATH := "user://fractional_spire_save.json"
const SAVE_VERSION := 2
const MAX_STARS := 3
const MAX_HEARTS := 5
const MAX_MODE_HEARTS := 6
const MAX_COUNT := 1_000_000_000
const DIFFICULTY_KEYS: Array[String] = ["mastery", "standard", "challenge"]

var best: Dictionary = {}
var discovered_cards: Array[String] = []
var discovered_sums: Array[String] = []
var seen_intro: Array[String] = []
var stats: Dictionary = {}
var mode_clears: Dictionary = {}
var daily_best: Dictionary = {}
var last_save_ok: bool = true
var save_path: String = SAVE_PATH

func _ready() -> void:
	load_progress()

func _default_best() -> Dictionary:
	return {"clears": 0, "max_stars": 0, "min_turns": 0, "best_perfect": 0, "best_hearts_left": 0}

func _default_stats() -> Dictionary:
	return {"perfect_total": 0, "over_total": 0, "fail_total": 0, "runs": 0, "phase2_first_try_success": 0, "phase2_first_try_total": 0}

func _default_mode_entry() -> Dictionary:
	return {"clears": 0, "max_stars": 0, "min_turns": 0, "best_perfect": 0, "best_hearts_left": 0}

func _reset_progress_fields() -> void:
	best = _default_best()
	discovered_cards = []
	discovered_sums = []
	seen_intro = []
	stats = _default_stats()
	mode_clears = {}
	daily_best = {}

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

func _read_progress_dict(source: Variant, max_hearts: int, label: String) -> Dictionary:
	if typeof(source) != TYPE_DICTIONARY:
		if source != null:
			push_warning("SaveGame: %s 항목이 손상되어 기본값으로 복구합니다." % label)
		return _default_mode_entry()
	var b: Dictionary = source
	return {
		"clears": _read_int(b.get("clears", 0), 0, 0, MAX_COUNT, "%s.clears" % label),
		"max_stars": _read_int(b.get("max_stars", 0), 0, 0, MAX_STARS, "%s.max_stars" % label),
		"min_turns": _read_int(b.get("min_turns", 0), 0, 0, MAX_COUNT, "%s.min_turns" % label),
		"best_perfect": _read_int(b.get("best_perfect", 0), 0, 0, MAX_COUNT, "%s.best_perfect" % label),
		"best_hearts_left": _read_int(b.get("best_hearts_left", 0), 0, 0, max_hearts, "%s.best_hearts_left" % label),
	}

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
	if not _is_number(raw_version) or not (int(raw_version) == 1 or int(raw_version) == SAVE_VERSION):
		push_warning("SaveGame: 지원하지 않는 세이브 버전 '%s'입니다. 기본값으로 복구합니다." % str(raw_version))
		return false
	# version 1 → 2: 기존 best·도감·stats를 그대로 읽고 새 항목은 기본값으로 채운다.

	var raw_best: Variant = data.get("best", {})
	if typeof(raw_best) == TYPE_DICTIONARY:
		best = _read_progress_dict(raw_best, MAX_HEARTS, "best")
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
			"phase2_first_try_success": _read_int(s.get("phase2_first_try_success", 0), 0, 0, MAX_COUNT, "stats.phase2_first_try_success"),
			"phase2_first_try_total": _read_int(s.get("phase2_first_try_total", 0), 0, 0, MAX_COUNT, "stats.phase2_first_try_total"),
		}
		if int(stats["phase2_first_try_success"]) > int(stats["phase2_first_try_total"]):
			stats["phase2_first_try_success"] = int(stats["phase2_first_try_total"])
	else:
		push_warning("SaveGame: stats 항목이 손상되어 기본값으로 복구합니다.")

	var raw_modes: Variant = data.get("mode_clears", {})
	if typeof(raw_modes) == TYPE_DICTIONARY:
		for diff in DIFFICULTY_KEYS:
			if (raw_modes as Dictionary).has(diff):
				mode_clears[diff] = _read_progress_dict((raw_modes as Dictionary)[diff], MAX_MODE_HEARTS, "mode_clears.%s" % diff)
	else:
		push_warning("SaveGame: mode_clears 항목이 손상되어 기본값으로 복구합니다.")

	var raw_daily: Variant = data.get("daily_best", {})
	if typeof(raw_daily) == TYPE_DICTIONARY:
		for raw_key in (raw_daily as Dictionary).keys():
			var dkey: String = str(raw_key).strip_edges()
			var entry_v: Variant = (raw_daily as Dictionary)[raw_key]
			if dkey.is_empty() or typeof(entry_v) != TYPE_DICTIONARY:
				continue
			var e: Dictionary = entry_v
			daily_best[dkey] = {
				"stars": _read_int(e.get("stars", 0), 0, 0, MAX_STARS, "daily_best.%s.stars" % dkey),
				"turns": _read_int(e.get("turns", 0), 0, 0, MAX_COUNT, "daily_best.%s.turns" % dkey),
				"hearts_left": _read_int(e.get("hearts_left", 0), 0, 0, MAX_MODE_HEARTS, "daily_best.%s.hearts_left" % dkey),
				"perfect": _read_int(e.get("perfect", 0), 0, 0, MAX_COUNT, "daily_best.%s.perfect" % dkey),
			}
	else:
		push_warning("SaveGame: daily_best 항목이 손상되어 기본값으로 복구합니다.")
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
		"mode_clears": mode_clears,
		"daily_best": daily_best,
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

func get_mode_clears() -> Dictionary:
	return mode_clears.duplicate(true)

func get_mode_clear(difficulty: String) -> Dictionary:
	var v: Variant = mode_clears.get(difficulty, null)
	if typeof(v) == TYPE_DICTIONARY:
		return (v as Dictionary).duplicate(true)
	return _default_mode_entry()

func get_daily_best(key: String = "") -> Dictionary:
	var v: Variant = daily_best.get(key, null)
	if typeof(v) == TYPE_DICTIONARY:
		return (v as Dictionary).duplicate(true)
	return {}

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

## 보스 2페 첫 시도 결과 누적 (전이 측정)
func record_phase2_attempts(success_count: int, total_count: int) -> void:
	var total: int = maxi(0, total_count)
	if total <= 0:
		return
	var success: int = clampi(success_count, 0, total)
	stats["phase2_first_try_success"] = int(stats.get("phase2_first_try_success", 0)) + success
	stats["phase2_first_try_total"] = int(stats.get("phase2_first_try_total", 0)) + total
	save_progress()

## 보스 격파: 기록 갱신 + 누적 통계.
## best(최고 기록)는 표준 난이도의 일반 런만 갱신. 난이도별 기록은 mode_clears, 오늘의 탑은 daily_best에 저장.
func record_clear(stars: int, hearts_left: int, turns: int, perfect_count: int, over_count: int = 0, fail_count: int = 0, difficulty: String = "standard", daily_key: String = "") -> void:
	var diff: String = difficulty if DIFFICULTY_KEYS.has(difficulty) else "standard"
	var day: String = daily_key.strip_edges()
	var t: int = maxi(1, turns)
	var s_stars: int = clampi(stars, 1, MAX_STARS)
	if diff == "standard" and day.is_empty():
		best["clears"] = int(best.get("clears", 0)) + 1
		best["max_stars"] = maxi(int(best.get("max_stars", 0)), s_stars)
		best["best_perfect"] = maxi(int(best.get("best_perfect", 0)), maxi(0, perfect_count))
		best["best_hearts_left"] = maxi(int(best.get("best_hearts_left", 0)), clampi(hearts_left, 0, MAX_HEARTS))
		var prev_min: int = int(best.get("min_turns", 0))
		if prev_min <= 0 or t < prev_min:
			best["min_turns"] = t
	# 난이도별 클리어 요약
	var entry: Dictionary = _default_mode_entry()
	if typeof(mode_clears.get(diff, null)) == TYPE_DICTIONARY:
		entry = (mode_clears[diff] as Dictionary).duplicate(true)
	entry["clears"] = int(entry.get("clears", 0)) + 1
	entry["max_stars"] = maxi(int(entry.get("max_stars", 0)), s_stars)
	entry["best_perfect"] = maxi(int(entry.get("best_perfect", 0)), maxi(0, perfect_count))
	entry["best_hearts_left"] = maxi(int(entry.get("best_hearts_left", 0)), clampi(hearts_left, 0, MAX_MODE_HEARTS))
	var mode_min: int = int(entry.get("min_turns", 0))
	if mode_min <= 0 or t < mode_min:
		entry["min_turns"] = t
	mode_clears[diff] = entry
	# 오늘의 탑 날짜별 최고 기록 (별 많음 → 턴 적음 → 완벽 방어 많음)
	if not day.is_empty():
		var prev: Dictionary = get_daily_best(day)
		var better: bool = prev.is_empty()
		if not better:
			var p_stars: int = int(prev.get("stars", 0))
			var p_turns: int = int(prev.get("turns", 999999))
			if s_stars > p_stars or (s_stars == p_stars and t < p_turns):
				better = true
		if better:
			daily_best[day] = {"stars": s_stars, "turns": t, "hearts_left": clampi(hearts_left, 0, MAX_MODE_HEARTS), "perfect": maxi(0, perfect_count)}
	stats["perfect_total"] = int(stats.get("perfect_total", 0)) + maxi(0, perfect_count)
	stats["over_total"] = int(stats.get("over_total", 0)) + maxi(0, over_count)
	stats["fail_total"] = int(stats.get("fail_total", 0)) + maxi(0, fail_count)
	save_progress()
