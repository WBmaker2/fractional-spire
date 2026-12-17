# tests/test_prefs.gd — 접근성 설정(SettingsData) 저장·복원·음소거 테스트 (Phase 5 Step 5.1)
# 실행: Godot --headless --path . -s res://tests/test_prefs.gd
extends SceneTree

const USER_SETTINGS := preload("res://scripts/user_settings.gd")
const PREFS_PATH := "user://fractional_spire_prefs.cfg"

var passed := 0
var failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func _init() -> void:
	var abs_path := ProjectSettings.globalize_path(PREFS_PATH)
	var had_file := FileAccess.file_exists(PREFS_PATH)
	var backup := ""
	if had_file:
		backup = FileAccess.get_file_as_string(PREFS_PATH)
		DirAccess.remove_absolute(abs_path)

	var a = USER_SETTINGS.new()
	a.load_prefs()
	check(a.reduced_motion == false and a.text_scale_level == 1 and a.muted == false, "파일 없음 → 기본값(보통 움직임·글자·소리 켬)")
	check(a.TEXT_SCALES.size() == 3 and is_equal_approx(float(a.TEXT_SCALES[0]), 0.9) and is_equal_approx(float(a.TEXT_SCALES[2]), 1.15), "글자 크기 3단계 0.9 / 1.0 / 1.15")
	check(a.get_text_scale_label() == "보통" and is_equal_approx(a.get_text_scale(), 1.0), "기본 글자 크기 라벨·배율")

	a.set_reduced_motion(true)
	a.set_text_scale_level(2)
	check(a.reduced_motion and a.text_scale_level == 2, "움직임 줄이기·글자 크기 변경")
	check(a.get_text_scale_label() == "크게" and is_equal_approx(a.get_text_scale(), 1.15), "글자 크기 크게 = 1.15")
	check(FileAccess.file_exists(PREFS_PATH), "설정 변경 즉시 파일 저장")
	var muted_after := a.toggle_mute()
	check(muted_after == true and a.muted == true, "음소거 토글 → true")

	var b = USER_SETTINGS.new()
	b.load_prefs()
	check(b.reduced_motion and b.text_scale_level == 2 and b.muted, "새 인스턴스로 복원: 움직임 줄이기·글자 크게·음소거 유지")
	var cfg := ConfigFile.new()
	check(cfg.load(PREFS_PATH) == OK, "prefs cfg 읽기")
	check(bool(cfg.get_value("accessibility", "reduced_motion", false)) == true, "cfg accessibility/reduced_motion = true")
	check(int(cfg.get_value("accessibility", "text_scale_level", 0)) == 2, "cfg accessibility/text_scale_level = 2")
	check(bool(cfg.get_value("audio", "muted", false)) == true, "cfg audio/muted = true")

	b.set_text_scale_level(99)
	check(b.text_scale_level == 2, "글자 크기 범위 제한(99 → 2)")
	b.set_text_scale_level(-5)
	check(b.text_scale_level == 0, "글자 크기 범위 제한(-5 → 0)")

	# 음소거 → Master 버스 음소거
	var idx := AudioServer.get_bus_index("Master")
	check(idx >= 0, "Master 오디오 버스 존재")
	var c = USER_SETTINGS.new()
	c.muted = true
	c.apply_mute()
	if idx >= 0:
		check(AudioServer.is_bus_mute(idx), "음소거 true → Master 버스 음소거")
	c.muted = false
	c.apply_mute()
	if idx >= 0:
		check(not AudioServer.is_bus_mute(idx), "음소거 false → Master 버스 해제")

	# 원래 파일 상태 복원
	if had_file:
		var f := FileAccess.open(PREFS_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	elif FileAccess.file_exists(PREFS_PATH):
		DirAccess.remove_absolute(abs_path)
	for n in [a, b, c]:
		n.free()
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
