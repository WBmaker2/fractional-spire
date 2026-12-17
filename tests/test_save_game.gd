# tests/test_save_game.gd — SaveGame JSON 저장·복원·손상 복구 헤드리스 테스트 (Phase 3 Step 3.1)
# 실행: Godot --headless --path . -s res://tests/test_save_game.gd
extends SceneTree

const SAVE_SCRIPT := preload("res://scripts/save_game.gd")
const TEST_PATH := "user://test_fractional_spire_save.json"

var passed := 0
var failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func new_save():
	var save = SAVE_SCRIPT.new()
	save.save_path = TEST_PATH
	return save

func write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _init() -> void:
	var abs_path := ProjectSettings.globalize_path(TEST_PATH)
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(abs_path)

	# 1) 파일 없음 → 기본값
	var save1 = new_save()
	check(save1.load_progress() == false, "세이브 파일이 없으면 load_progress는 false")
	check(int(save1.best.get("clears", -1)) == 0 and int(save1.best.get("max_stars", -1)) == 0 and int(save1.best.get("min_turns", -1)) == 0, "파일 없음 → best 기본값")
	check(save1.discovered_cards.is_empty() and save1.discovered_sums.is_empty() and save1.seen_intro.is_empty(), "파일 없음 → 도감 빈 목록")
	check(int(save1.stats.get("runs", -1)) == 0 and int(save1.stats.get("fail_total", -1)) == 0, "파일 없음 → stats 기본값")

	# 2) 도감 발견: 처음만 추가·즉시 저장, 중복·빈 문자열 무시
	check(save1.discover_card("s_half") == true, "카드 첫 발견 → true")
	check(save1.discover_card("s_half") == false, "카드 중복 발견 → false")
	check(save1.discover_card("   ") == false, "빈 카드 id는 추가하지 않음")
	check(save1.discover_sum("1/2+1/3=5/6") == true, "분수 합 첫 발견 → true")
	check(save1.discover_sum("1/2+1/3=5/6") == false, "분수 합 중복 발견 → false")
	check(save1.discover_sum("") == false, "빈 분수 합 키는 추가하지 않음")
	check(save1.mark_seen_intro("slime") == true, "적 소개 첫 기록 → true")
	check(save1.mark_seen_intro("slime") == false, "적 소개 중복 기록 → false")
	check(FileAccess.file_exists(TEST_PATH), "발견 즉시 파일 저장")
	var raw1: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_PATH))
	check(int(raw1.get("version", 0)) == 2, "저장 JSON version=2")
	check(raw1.get("discovered_cards", []) == ["s_half"] and raw1.get("discovered_sums", []) == ["1/2+1/3=5/6"] and raw1.get("seen_intro", []) == ["slime"], "저장 JSON에 도감 목록 기록")
	check(raw1.has("best") and raw1.has("stats"), "저장 JSON에 best·stats 포함")

	# 3) 기록: 런 시작·패배·클리어
	save1.record_run_started()
	check(int(save1.stats.get("runs", 0)) == 1, "런 시작 → runs 1")
	save1.record_defeat(2, 1, 3)
	check(int(save1.stats.get("perfect_total", 0)) == 2 and int(save1.stats.get("over_total", 0)) == 1 and int(save1.stats.get("fail_total", 0)) == 3, "패배 → 누적 통계 합산")
	check(int(save1.best.get("clears", -1)) == 0, "패배는 클리어 기록을 만들지 않음")
	save1.record_clear(2, 4, 12, 7, 2, 1)
	check(int(save1.best.get("clears", 0)) == 1 and int(save1.best.get("max_stars", 0)) == 2, "클리어: clears 1, max_stars 2")
	check(int(save1.best.get("min_turns", 0)) == 12 and int(save1.best.get("best_perfect", 0)) == 7 and int(save1.best.get("best_hearts_left", 0)) == 4, "클리어: min_turns 12, best_perfect 7, hearts 4")
	check(int(save1.stats.get("perfect_total", 0)) == 9 and int(save1.stats.get("over_total", 0)) == 3 and int(save1.stats.get("fail_total", 0)) == 4, "클리어 → 누적 통계 합산")
	save1.record_clear(1, 2, 20, 3, 0, 0)
	check(int(save1.best.get("clears", 0)) == 2 and int(save1.best.get("max_stars", 0)) == 2 and int(save1.best.get("min_turns", 0)) == 12, "낮은 클리어는 최고 기록 유지(별·턴)")
	check(int(save1.best.get("best_perfect", 0)) == 7 and int(save1.best.get("best_hearts_left", 0)) == 4, "낮은 클리어는 최고 기록 유지(완벽·하트)")
	save1.record_clear(3, 5, 9, 9, 0, 0)
	check(int(save1.best.get("max_stars", 0)) == 3 and int(save1.best.get("min_turns", 0)) == 9 and int(save1.best.get("best_perfect", 0)) == 9 and int(save1.best.get("best_hearts_left", 0)) == 5, "높은 클리어는 최고 기록 갱신")
	check(int(save1.stats.get("runs", 0)) == 1, "runs는 런 시작 때만 증가")

	# 새 인스턴스로 복원
	var save2 = new_save()
	check(save2.load_progress() == true, "저장 파일 load 성공")
	check(save2.get_best() == save1.get_best(), "복원: best 동일")
	check(save2.get_stats() == save1.get_stats(), "복원: stats 동일")
	check(save2.discovered_cards == ["s_half"] and save2.discovered_sums == ["1/2+1/3=5/6"] and save2.seen_intro == ["slime"], "복원: 도감 목록 동일")
	check(save2.is_card_discovered("s_half") and not save2.is_card_discovered("r_double"), "is_card_discovered 동작")
	check(save2.is_sum_discovered("1/2+1/3=5/6") and save2.is_intro_seen("slime"), "is_sum_discovered·is_intro_seen 동작")

	# 4) 깨진 JSON 문법 → 기본값 복구 후 다시 저장 가능
	write_text(TEST_PATH, "{ broken json")
	var save3 = new_save()
	check(save3.load_progress() == false, "깨진 JSON 문법 → false")
	check(int(save3.best.get("clears", -1)) == 0 and save3.discovered_cards.is_empty(), "깨진 JSON 문법 → 기본값")
	save3.discover_card("r_double")
	check(save3.save_progress() and save3.load_progress(), "손상 후 정상 세이브로 다시 저장·복원")

	# 5) 문법은 맞지만 필드가 잘못된 경우 → 필드별 복구·경고
	write_text(TEST_PATH, JSON.stringify({
		"version": 1,
		"best": {"clears": "many", "max_stars": 99, "min_turns": -5, "best_perfect": 2.0, "best_hearts_left": 42},
		"discovered_cards": ["s_half", "s_half", 5, "", "r_double"],
		"discovered_sums": "nope",
		"seen_intro": ["slime", 3],
		"stats": {"perfect_total": -10, "over_total": 3.0, "fail_total": "x", "runs": 2.0},
	}))
	var save4 = new_save()
	check(save4.load_progress() == true, "잘못된 필드는 경고 후 복구하며 load 성공")
	check(int(save4.best.get("clears", -1)) == 0 and int(save4.best.get("max_stars", 0)) == 3, "best.clears 문자열 → 0, max_stars 99 → 3")
	check(int(save4.best.get("min_turns", -1)) == 0 and int(save4.best.get("best_perfect", 0)) == 2 and int(save4.best.get("best_hearts_left", 0)) == 5, "음수 → 0, 2.0 → 2, hearts 42 → 5")
	check(save4.discovered_cards == ["s_half", "r_double"], "도감 카드: 문자열만 중복 제거")
	check(save4.discovered_sums.is_empty(), "손상된 discovered_sums → 빈 목록")
	check(save4.seen_intro == ["slime"], "seen_intro: 문자열만 유지")
	check(int(save4.stats.get("perfect_total", -1)) == 0 and int(save4.stats.get("over_total", -1)) == 3, "통계 음수 → 0, 3.0 → 3")
	check(int(save4.stats.get("fail_total", -1)) == 0 and int(save4.stats.get("runs", -1)) == 2, "통계 문자열 → 0, runs 2.0 → 2")

	# 5b) v1 세이브 → v2 자동 이전 (기존 기록 유지, 새 항목 기본값)
	write_text(TEST_PATH, JSON.stringify({
		"version": 1,
		"best": {"clears": 5, "max_stars": 2, "min_turns": 11, "best_perfect": 8, "best_hearts_left": 4},
		"discovered_cards": ["s_half", "r_whole"],
		"discovered_sums": ["1/2+1/3=5/6"],
		"seen_intro": ["slime"],
		"stats": {"perfect_total": 30, "over_total": 4, "fail_total": 6, "runs": 8},
	}))
	var save_v1 = new_save()
	check(save_v1.load_progress() == true, "v1 세이브 load 성공(이전)")
	check(int(save_v1.best.get("clears", 0)) == 5 and int(save_v1.best.get("max_stars", 0)) == 2 and int(save_v1.best.get("min_turns", 0)) == 11, "v1 → v2: best 유지")
	check(save_v1.discovered_cards == ["s_half", "r_whole"] and save_v1.discovered_sums.size() == 1, "v1 → v2: 도감 유지")
	check(int(save_v1.stats.get("phase2_first_try_total", -1)) == 0 and int(save_v1.stats.get("runs", 0)) == 8, "v1 → v2: 새 통계 기본값(0)·기존 runs 유지")
	check(save_v1.mode_clears.is_empty() and save_v1.daily_best.is_empty(), "v1 → v2: mode_clears·daily_best 기본 빈 값")
	save_v1.save_progress()
	var raw_v2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_PATH))
	check(int(raw_v2.get("version", 0)) == 2, "v1 → v2 저장 후 version=2")

	# 6) 지원하지 않는 버전 → 기본값
	write_text(TEST_PATH, JSON.stringify({"version": 999, "best": {"clears": 5}}))
	var save5 = new_save()
	check(save5.load_progress() == false and int(save5.best.get("clears", -1)) == 0, "지원하지 않는 버전 → 기본값")

	# 7) reset_progress(save_now=false) → 메모리만 초기화, 파일 유지
	save2.reset_progress(false)
	check(int(save2.best.get("clears", -1)) == 0 and save2.discovered_cards.is_empty() and FileAccess.file_exists(TEST_PATH), "reset_progress(false)는 메모리만 초기화")
	save2.reset_progress(true)
	var raw_reset: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_PATH))
	check(int((raw_reset.get("best", {}) as Dictionary).get("clears", -1)) == 0 and (raw_reset.get("discovered_cards", ["x"]) as Array).is_empty(), "reset_progress(true)는 빈 세이브 저장")

	# 8) 난이도별 기록·오늘의 탑·보스 2페 통계
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(abs_path)
	var save6 = new_save()
	check(save6.load_progress() == false, "새 파일 없음 → 기본값")
	save6.record_clear(3, 5, 10, 9, 0, 0, "challenge", "")
	check(int(save6.best.get("clears", -1)) == 0, "도전 모드 클리어는 표준 best를 갱신하지 않음")
	check(int(save6.get_mode_clear("challenge").get("clears", 0)) == 1 and int(save6.get_mode_clear("challenge").get("max_stars", 0)) == 3, "도전 모드 mode_clears 기록")
	save6.record_clear(2, 6, 12, 8, 0, 0, "mastery", "")
	check(int(save6.get_mode_clear("mastery").get("best_hearts_left", 0)) == 6, "수련 모드 하트 6 허용")
	save6.record_clear(2, 4, 14, 7, 1, 0, "standard", "")
	check(int(save6.best.get("clears", 0)) == 1 and int(save6.best.get("max_stars", 0)) == 2, "표준 일반 런은 best 갱신")
	save6.record_clear(3, 5, 9, 9, 0, 0, "standard", "20261217")
	check(int(save6.get_daily_best("20261217").get("stars", 0)) == 3 and int(save6.get_daily_best("20261217").get("turns", 0)) == 9, "오늘의 탑 daily_best 기록")
	check(int(save6.best.get("max_stars", 0)) == 2 and int(save6.best.get("min_turns", 0)) == 14, "오늘의 탑은 일반 best를 갱신하지 않음")
	save6.record_clear(1, 2, 20, 2, 1, 1, "standard", "20261217")
	check(int(save6.get_daily_best("20261217").get("stars", 0)) == 3 and int(save6.get_daily_best("20261217").get("turns", 0)) == 9, "오늘의 탑 낮은 기록은 유지")
	save6.record_phase2_attempts(2, 3)
	save6.record_phase2_attempts(1, 1)
	check(int(save6.stats.get("phase2_first_try_success", 0)) == 3 and int(save6.stats.get("phase2_first_try_total", 0)) == 4, "보스 2페 첫 시도 누적 통계")
	var save7 = new_save()
	check(save7.load_progress() == true, "v2 저장 복원")
	check(save7.get_mode_clears() == save6.get_mode_clears() and save7.get_daily_best("20261217") == save6.get_daily_best("20261217"), "mode_clears·daily_best 복원")
	check(save7.get_stats() == save6.get_stats(), "v2 stats 복원")
	save6.free()
	save7.free()
	save_v1.free()

	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(abs_path)
	for s in [save1, save2, save3, save4, save5]:
		s.free()
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
