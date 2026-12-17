extends Node
# SettingsData — 접근성·사용자 환경 설정 (움직임 줄이기, 글자 크기 3단계, 음소거)
# 볼륨·화면 설정은 SettingsManager(user://settings.cfg), 접근성 설정은 user://fractional_spire_prefs.cfg에 저장한다.
# 선행 프로젝트 fraction-gems/scripts/user_settings.gd를 재사용했다.

signal changed

const PREFS_PATH := "user://fractional_spire_prefs.cfg"
const TEXT_SCALES := [0.9, 1.0, 1.15]
const TEXT_SCALE_LABELS := ["작게", "보통", "크게"]
const DEFAULT_TEXT_LEVEL := 1

var reduced_motion: bool = false
var text_scale_level: int = DEFAULT_TEXT_LEVEL
var muted: bool = false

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
	text_scale_level = DEFAULT_TEXT_LEVEL
	muted = false
	var cfg := ConfigFile.new()
	if cfg.load(PREFS_PATH) == OK:
		reduced_motion = bool(cfg.get_value("accessibility", "reduced_motion", false))
		text_scale_level = clampi(int(cfg.get_value("accessibility", "text_scale_level", DEFAULT_TEXT_LEVEL)), 0, TEXT_SCALES.size() - 1)
		muted = bool(cfg.get_value("audio", "muted", false))

func save_prefs() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("accessibility", "reduced_motion", reduced_motion)
	cfg.set_value("accessibility", "text_scale_level", text_scale_level)
	cfg.set_value("audio", "muted", muted)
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

func set_text_scale_level(level: int) -> void:
	var next := clampi(level, 0, TEXT_SCALES.size() - 1)
	if text_scale_level == next:
		return
	text_scale_level = next
	save_prefs()
	apply_text_scale()
	changed.emit()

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
