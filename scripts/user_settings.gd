extends Node
# SettingsData — 접근성·게임 환경 설정
# 볼륨·화면 설정은 SettingsManager(user://settings.cfg), 나머지는 user://fractional_spire_prefs.cfg에 저장한다.
# 항목: 움직임 줄이기, 글자 크기 3단계, 음소거, 힌트 방식(바로 답/단계별), 통분 과정 보기, 읽어 주기(TTS), 난이도
# 선행 프로젝트 fraction-gems/scripts/user_settings.gd를 재사용·확장했다.

signal changed

const PREFS_PATH := "user://fractional_spire_prefs.cfg"
const TEXT_SCALES := [0.9, 1.0, 1.15]
const TEXT_SCALE_LABELS := ["작게", "보통", "크게"]
const DEFAULT_TEXT_LEVEL := 1
const DIFFICULTIES: Array[String] = ["mastery", "standard", "challenge"]
const DIFFICULTY_LABELS := {"mastery": "수련", "standard": "표준", "challenge": "도전"}
const DIFFICULTY_DETAILS := {
	"mastery": "수련: 하트 6 · 힌트 자유",
	"standard": "표준: 하트 5 · 힌트 자유",
	"challenge": "도전: 하트 4 · 힌트 2회 (자동 힌트 없음)",
}
const DIFFICULTY_HEARTS := {"mastery": 6, "standard": 5, "challenge": 4}
const DIFFICULTY_HINT_LIMIT := {"mastery": -1, "standard": -1, "challenge": 2}

var reduced_motion: bool = false
var high_contrast: bool = false
var text_scale_level: int = DEFAULT_TEXT_LEVEL
var muted: bool = false
var hint_progressive: bool = false
var show_steps: bool = true
var tts_enabled: bool = false
var difficulty: String = "standard"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_prefs()
	apply_mute()
	if has_node("/root/SettingsManager"):
		var manager := get_node("/root/SettingsManager")
		if manager.has_signal("setting_changed") and not manager.setting_changed.is_connected(_on_manager_changed):
			manager.setting_changed.connect(_on_manager_changed)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		toggle_mute()
		get_viewport().set_input_as_handled()

func _on_manager_changed(section: String, _key: String, _value: Variant) -> void:
	if section == "audio":
		apply_mute()

func load_prefs() -> void:
	reduced_motion = false
	high_contrast = false
	text_scale_level = DEFAULT_TEXT_LEVEL
	muted = false
	hint_progressive = false
	show_steps = true
	tts_enabled = false
	difficulty = "standard"
	var cfg := ConfigFile.new()
	if cfg.load(PREFS_PATH) == OK:
		reduced_motion = bool(cfg.get_value("accessibility", "reduced_motion", false))
		high_contrast = bool(cfg.get_value("accessibility", "high_contrast", false))
		text_scale_level = clampi(int(cfg.get_value("accessibility", "text_scale_level", DEFAULT_TEXT_LEVEL)), 0, TEXT_SCALES.size() - 1)
		hint_progressive = bool(cfg.get_value("accessibility", "hint_progressive", false))
		show_steps = bool(cfg.get_value("accessibility", "show_steps", true))
		tts_enabled = bool(cfg.get_value("accessibility", "tts_enabled", false))
		muted = bool(cfg.get_value("audio", "muted", false))
		var d: String = str(cfg.get_value("game", "difficulty", "standard"))
		if DIFFICULTIES.has(d):
			difficulty = d

func save_prefs() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("accessibility", "reduced_motion", reduced_motion)
	cfg.set_value("accessibility", "high_contrast", high_contrast)
	cfg.set_value("accessibility", "text_scale_level", text_scale_level)
	cfg.set_value("accessibility", "hint_progressive", hint_progressive)
	cfg.set_value("accessibility", "show_steps", show_steps)
	cfg.set_value("accessibility", "tts_enabled", tts_enabled)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("game", "difficulty", difficulty)
	cfg.save(PREFS_PATH)

func get_text_scale() -> float:
	return float(TEXT_SCALES[clampi(text_scale_level, 0, TEXT_SCALES.size() - 1)])

func get_text_scale_label() -> String:
	return str(TEXT_SCALE_LABELS[clampi(text_scale_level, 0, TEXT_SCALE_LABELS.size() - 1)])

func set_reduced_motion(value: bool) -> void:
	if reduced_motion == value:
		return
	reduced_motion = value
	save_prefs()
	changed.emit()

func set_high_contrast(value: bool) -> void:
	if high_contrast == value:
		return
	high_contrast = value
	save_prefs()
	changed.emit()

func set_text_scale_level(level: int) -> void:
	var next := clampi(level, 0, TEXT_SCALES.size() - 1)
	if text_scale_level == next:
		return
	text_scale_level = next
	save_prefs()
	apply_text_scale()
	changed.emit()

func set_hint_progressive(value: bool) -> void:
	if hint_progressive == value:
		return
	hint_progressive = value
	save_prefs()
	changed.emit()

func set_show_steps(value: bool) -> void:
	if show_steps == value:
		return
	show_steps = value
	save_prefs()
	changed.emit()

func set_tts_enabled(value: bool) -> void:
	if tts_enabled == value:
		return
	tts_enabled = value
	save_prefs()
	changed.emit()

func set_difficulty(value: String) -> void:
	if not DIFFICULTIES.has(value) or difficulty == value:
		return
	difficulty = value
	save_prefs()
	changed.emit()

## 난이도 순환 (수련 → 표준 → 도전 → 수련)
func cycle_difficulty() -> String:
	var idx: int = DIFFICULTIES.find(difficulty)
	difficulty = DIFFICULTIES[(idx + 1) % DIFFICULTIES.size()]
	save_prefs()
	changed.emit()
	return difficulty

func get_difficulty_label(value: String = "") -> String:
	var d: String = difficulty if value.is_empty() else value
	return str(DIFFICULTY_LABELS.get(d, "표준"))

func get_difficulty_detail(value: String = "") -> String:
	var d: String = difficulty if value.is_empty() else value
	return str(DIFFICULTY_DETAILS.get(d, DIFFICULTY_DETAILS["standard"]))

func difficulty_hearts(value: String = "") -> int:
	var d: String = difficulty if value.is_empty() else value
	return int(DIFFICULTY_HEARTS.get(d, 5))

func difficulty_hint_limit(value: String = "") -> int:
	var d: String = difficulty if value.is_empty() else value
	return int(DIFFICULTY_HINT_LIMIT.get(d, -1))

func toggle_mute() -> bool:
	muted = not muted
	apply_mute()
	save_prefs()
	changed.emit()
	return muted

func apply_mute() -> void:
	var idx := AudioServer.get_bus_index("Master")
	if idx < 0:
		return
	var zero_volume := false
	if has_node("/root/SettingsManager"):
		zero_volume = float(get_node("/root/SettingsManager").get_volume("Master")) <= 0.0001
	AudioServer.set_bus_mute(idx, muted or zero_volume)

func apply_text_scale(root: Node = null) -> void:
	if root == null:
		if not is_inside_tree():
			return
		root = get_tree().current_scene
	if root == null:
		return
	_scale_node(root)

func _scale_node(node: Node) -> void:
	if node is Label or node is BaseButton or node is LineEdit or node is RichTextLabel:
		var control := node as Control
		if not control.has_meta("no_text_scale"):
			if not control.has_meta("_base_font_size"):
				control.set_meta("_base_font_size", control.get_theme_font_size("font_size"))
			var base := int(control.get_meta("_base_font_size"))
			control.add_theme_font_size_override("font_size", maxi(10, int(round(float(base) * get_text_scale()))))
	for child in node.get_children():
		_scale_node(child)
