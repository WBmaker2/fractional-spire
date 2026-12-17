# tests/test_balance_metrics.gd — 기기 로컬 학습·밸런스 통계 저장/복원/내보내기 테스트
# 실행: Godot --headless --path . -s res://tests/test_balance_metrics.gd
extends SceneTree

const METRICS_SCRIPT := preload("res://scripts/balance_metrics.gd")
const TEST_PATH := "user://test_fractional_spire_metrics.json"
const EXPORT_PATH := "user://test_fractional_spire_metrics_export.json"

var passed := 0
var failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func _init() -> void:
	var abs_path := ProjectSettings.globalize_path(TEST_PATH)
	var abs_export := ProjectSettings.globalize_path(EXPORT_PATH)
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(abs_path)
	if FileAccess.file_exists(EXPORT_PATH):
		DirAccess.remove_absolute(abs_export)
	var m = METRICS_SCRIPT.new()
	m.metrics_path = TEST_PATH
	check(m.load_metrics() == false, "파일 없음 → load false")
	check(int(m.data["runs"]["started"]) == 0 and m.data["source"] == "local-device", "기본값: 로컬 기기·런 0")
	check(m.summary_text().contains("아직 기록이 없어요"), "기록 없을 때 요약 안내")

	m.record_run_started("challenge", false)
	m.record_run_started("standard", true)
	check(int(m.data["runs"]["started"]) == 2 and int(m.data["runs"]["daily"]) == 1, "런 시작 2·오늘의 탑 1")
	check(int(m.data["runs"]["by_difficulty"]["challenge"]) == 1 and int(m.data["runs"]["by_difficulty"]["standard"]) == 1, "난이도별 런 집계")
	m.record_hint("challenge")
	m.record_hint("challenge")
	check(int(m.data["hints"]["used"]) == 2 and int(m.data["hints"]["by_difficulty"]["challenge"]) == 2, "힌트 사용 집계")
	m.record_intent("3/4", "perfect")
	m.record_intent("3/4", "under")
	m.record_intent("5/4", "over")
	check(int(m.data["judgments"]["perfect"]) == 1 and int(m.data["judgments"]["over"]) == 1 and int(m.data["judgments"]["under"]) == 1, "판정 합계")
	check(int(m.data["intents"]["3/4"]["perfect"]) == 1 and int(m.data["intents"]["3/4"]["under"]) == 1 and int(m.data["intents"]["5/4"]["over"]) == 1, "의도별 결과 집계")
	m.record_intent("3/4", "bogus")
	check(int(m.data["intents"]["3/4"].get("bogus", 0)) == 0, "알 수 없는 판정 결과 무시")
	m.record_phase2(true)
	m.record_phase2(false)
	check(int(m.data["phase2"]["first_try_success"]) == 1 and int(m.data["phase2"]["first_try_total"]) == 2, "보스 2페 첫 시도 1/2")
	m.record_card_played("s_half")
	m.record_card_played("s_half")
	m.record_card_played("r_double")
	check(int(m.data["cards_played"]["s_half"]) == 2 and int(m.data["cards_played"]["r_double"]) == 1, "카드 사용 횟수")
	m.record_floor_result(1, "challenge", true, 2, 0)
	m.record_floor_result(2, "challenge", false, 3, 1)
	check(int(m.data["floors"]["cleared"]["challenge"]) == 1 and int(m.data["floors"]["failed"]["challenge"]) == 1, "난이도별 층 결과")
	check(int(m.data["floors"]["by_floor"]["1"]["clears"]) == 1 and int(m.data["floors"]["by_floor"]["2"]["fails"]) == 1, "층별 클리어/실패")
	m.record_reward(1, ["r_half", "r_double", "r_triple"], "r_double")
	check(int(m.data["rewards"]["offers_total"]) == 1 and int(m.data["rewards"]["offered"]["r_half"]) == 1 and int(m.data["rewards"]["picked"]["r_double"]) == 1, "보상 제시·선택 집계")
	check(int(m.data["rewards"]["picked_by_floor"]["1"]["r_double"]) == 1, "층별 보상 선택 집계")
	check(m.summary_text().contains("런 2") and m.summary_text().contains("2페 첫 시도 1/2"), "요약 문구에 핵심 수치 (%s)" % m.summary_text())
	check(m.report_bbcode().contains("이 기기 학습 기록") and m.report_bbcode().contains("JSON 내보내기"), "리포트 BBCode에 안내 포함")

	var exported: String = m.export_to_file(EXPORT_PATH)
	check(exported == EXPORT_PATH and FileAccess.file_exists(EXPORT_PATH), "JSON 파일 내보내기")
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EXPORT_PATH))
	check(str(parsed.get("source", "")) == "local-device" and int((parsed.get("runs", {}) as Dictionary).get("started", 0)) == 2, "내보낸 JSON에 출처·런 수")

	var m2 = METRICS_SCRIPT.new()
	m2.metrics_path = TEST_PATH
	check(m2.load_metrics() == true, "저장 파일 복원 성공")
	check(int(m2.data["runs"]["started"]) == 2 and int(m2.data["phase2"]["first_try_total"]) == 2 and int(m2.data["rewards"]["picked"]["r_double"]) == 1, "복원: 누적 값 유지")
	check(int(m2.data["cards_played"]["s_half"]) == 2 and int(m2.data["floors"]["by_floor"]["2"]["fails"]) == 1, "복원: 카드·층 기록 유지")

	# 손상 파일 → 기본값
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string("{ broken")
	f.close()
	var m3 = METRICS_SCRIPT.new()
	m3.metrics_path = TEST_PATH
	check(m3.load_metrics() == false and int(m3.data["runs"]["started"]) == 0, "손상 JSON → 기본값")
	# 버전 불일치 → 기본값
	var f2 := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f2.store_string(JSON.stringify({"version": 99, "runs": {"started": 99}}))
	f2.close()
	check(m3.load_metrics() == false, "지원하지 않는 버전 → 기본값")
	# reset_metrics(false)는 파일 유지, 메모리만 초기화
	m2.reset_metrics(false)
	check(int(m2.data["runs"]["started"]) == 0 and FileAccess.file_exists(TEST_PATH), "reset_metrics(false): 메모리만 초기화")
	m2.reset_metrics(true)
	var m4 = METRICS_SCRIPT.new()
	m4.metrics_path = TEST_PATH
	check(m4.load_metrics() == true and int(m4.data["runs"]["started"]) == 0, "reset_metrics(true): 빈 기록 저장")

	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(abs_path)
	if FileAccess.file_exists(EXPORT_PATH):
		DirAccess.remove_absolute(abs_export)
	for n in [m, m2, m3, m4]:
		n.free()
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
