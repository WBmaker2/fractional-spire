extends Control
# 설정 오버레이 (Step 5.1) — 볼륨·화면은 SettingsManager, 움직임 줄이기·글자 크기·음소거는 SettingsData

signal closed

const BUSES := [
	{"name": "Master", "label": "전체 볼륨"},
	{"name": "Music", "label": "배경 음악"},
	{"name": "SFX", "label": "효과음"},
]

var _panel: Panel
var _sliders := {}
var _value_labels := {}
var _mute_check: CheckButton
var _reduced_check: CheckButton
var _text_option: OptionButton
var _fullscreen_check: CheckButton
var _vsync_check: CheckButton
var _status_label: Label
var _close_button: Button
var _defaults_button: Button
var _syncing := false

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	if not SettingsData.changed.is_connected(_on_settings_changed):
		SettingsData.changed.connect(_on_settings_changed)

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.04, 0.055, 0.13, 0.86)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	_panel = Panel.new()
	_panel.name = "Panel"
	_panel.position = Vector2(190, 56)
	_panel.size = Vector2(900, 608)
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PANEL_BG, UiKit.GOLD, 3, 24))
	add_child(_panel)

	var title := UiKit.make_label("설정", 34, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.position = Vector2(0, 16)
	title.size = Vector2(900, 46)
	_panel.add_child(title)

	# ── 소리 ──
	var sound_heading := UiKit.make_label("소리", 24, UiKit.CREAM)
	sound_heading.position = Vector2(56, 84)
	sound_heading.size = Vector2(340, 32)
	_panel.add_child(sound_heading)

	var row_y := 132.0
	for entry in BUSES:
		var bus_name: String = entry.name
		var row_label := UiKit.make_label(str(entry.label), 19, UiKit.SOFT_TEXT)
		row_label.position = Vector2(56, row_y)
		row_label.size = Vector2(140, 40)
		row_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_panel.add_child(row_label)

		var slider := HSlider.new()
		slider.name = "Volume%s" % bus_name
		slider.min_value = 0.0
		slider.max_value = 100.0
		slider.step = 1.0
		slider.position = Vector2(198, row_y)
		slider.size = Vector2(180, 44)
		slider.custom_minimum_size = Vector2(180, 44)
		slider.value_changed.connect(_on_volume_changed.bind(bus_name))
		_panel.add_child(slider)
		_sliders[bus_name] = slider

		var val_label := UiKit.make_label("100%", 18, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		val_label.name = "VolumeValue%s" % bus_name
		val_label.position = Vector2(382, row_y)
		val_label.size = Vector2(54, 40)
		val_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_panel.add_child(val_label)
		_value_labels[bus_name] = val_label
		row_y += 56.0

	_mute_check = CheckButton.new()
	_mute_check.name = "MuteCheck"
	_mute_check.text = "음소거 (M)"
	_mute_check.position = Vector2(52, row_y + 6.0)
	_mute_check.custom_minimum_size = Vector2(300, 44)
	_mute_check.add_theme_font_size_override("font_size", 20)
	_mute_check.add_theme_color_override("font_color", UiKit.CREAM)
	_mute_check.add_theme_color_override("font_hover_color", UiKit.CREAM)
	_mute_check.add_theme_color_override("font_pressed_color", UiKit.GOLD)
	_mute_check.add_theme_color_override("font_focus_color", UiKit.CREAM)
	_mute_check.toggled.connect(_on_mute_toggled)
	_panel.add_child(_mute_check)

	var sound_note := UiKit.make_label("볼륨과 화면 설정은 자동으로 저장됩니다.", 16, UiKit.MUTED)
	sound_note.position = Vector2(56, row_y + 62.0)
	sound_note.size = Vector2(370, 28)
	_panel.add_child(sound_note)

	# 구분선
	var divider := ColorRect.new()
	divider.color = Color(1, 1, 1, 0.12)
	divider.position = Vector2(450, 88)
	divider.size = Vector2(2, 408)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(divider)

	# ── 접근성 ──
	var access_heading := UiKit.make_label("접근성", 24, UiKit.CREAM)
	access_heading.position = Vector2(480, 84)
	access_heading.size = Vector2(360, 32)
	_panel.add_child(access_heading)

	_reduced_check = CheckButton.new()
	_reduced_check.name = "ReducedMotionCheck"
	_reduced_check.text = "움직임 줄이기"
	_reduced_check.position = Vector2(476, 126)
	_reduced_check.custom_minimum_size = Vector2(360, 44)
	_reduced_check.add_theme_font_size_override("font_size", 20)
	_reduced_check.add_theme_color_override("font_color", UiKit.CREAM)
	_reduced_check.add_theme_color_override("font_hover_color", UiKit.CREAM)
	_reduced_check.add_theme_color_override("font_pressed_color", UiKit.GOLD)
	_reduced_check.add_theme_color_override("font_focus_color", UiKit.CREAM)
	_reduced_check.toggled.connect(_on_reduced_toggled)
	_panel.add_child(_reduced_check)

	var reduced_note := UiKit.make_label("흔들림·파티클·플로팅 숫자 연출을 끕니다.", 16, UiKit.MUTED)
	reduced_note.position = Vector2(480, 170)
	reduced_note.size = Vector2(380, 26)
	_panel.add_child(reduced_note)

	var text_label := UiKit.make_label("글자 크기", 20, UiKit.SOFT_TEXT)
	text_label.position = Vector2(480, 222)
	text_label.size = Vector2(130, 44)
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_panel.add_child(text_label)

	_text_option = OptionButton.new()
	_text_option.name = "TextScaleOption"
	_text_option.position = Vector2(620, 224)
	_text_option.size = Vector2(190, 44)
	_text_option.custom_minimum_size = Vector2(190, 44)
	_text_option.add_theme_font_size_override("font_size", 19)
	_text_option.add_theme_stylebox_override("normal", UiKit.button_style(Color("2a2340"), 12))
	_text_option.add_theme_stylebox_override("hover", UiKit.button_style(Color("3b3560"), 12))
	_text_option.add_theme_stylebox_override("pressed", UiKit.button_style(UiKit.CARD_BG, 12, UiKit.GOLD, 2))
	_text_option.add_theme_color_override("font_color", UiKit.CREAM)
	_text_option.add_theme_color_override("font_hover_color", UiKit.CREAM)
	for i in SettingsData.TEXT_SCALE_LABELS.size():
		_text_option.add_item(str(SettingsData.TEXT_SCALE_LABELS[i]), i)
	_text_option.item_selected.connect(_on_text_scale_selected)
	_panel.add_child(_text_option)

	var text_note := UiKit.make_label("작게 · 보통 · 크게 3단계로 화면 글자를 키웁니다.", 16, UiKit.MUTED)
	text_note.position = Vector2(480, 274)
	text_note.size = Vector2(380, 26)
	_panel.add_child(text_note)

	# ── 화면 ──
	var display_heading := UiKit.make_label("화면", 24, UiKit.CREAM)
	display_heading.position = Vector2(480, 322)
	display_heading.size = Vector2(360, 32)
	_panel.add_child(display_heading)

	_fullscreen_check = CheckButton.new()
	_fullscreen_check.name = "FullscreenCheck"
	_fullscreen_check.text = "전체 화면"
	_fullscreen_check.position = Vector2(476, 360)
	_fullscreen_check.custom_minimum_size = Vector2(360, 44)
	_fullscreen_check.add_theme_font_size_override("font_size", 20)
	_fullscreen_check.add_theme_color_override("font_color", UiKit.CREAM)
	_fullscreen_check.add_theme_color_override("font_hover_color", UiKit.CREAM)
	_fullscreen_check.add_theme_color_override("font_pressed_color", UiKit.GOLD)
	_fullscreen_check.add_theme_color_override("font_focus_color", UiKit.CREAM)
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	_panel.add_child(_fullscreen_check)

	_vsync_check = CheckButton.new()
	_vsync_check.name = "VsyncCheck"
	_vsync_check.text = "수직 동기화 (VSync)"
	_vsync_check.position = Vector2(476, 404)
	_vsync_check.custom_minimum_size = Vector2(360, 44)
	_vsync_check.add_theme_font_size_override("font_size", 20)
	_vsync_check.add_theme_color_override("font_color", UiKit.CREAM)
	_vsync_check.add_theme_color_override("font_hover_color", UiKit.CREAM)
	_vsync_check.add_theme_color_override("font_pressed_color", UiKit.GOLD)
	_vsync_check.add_theme_color_override("font_focus_color", UiKit.CREAM)
	_vsync_check.toggled.connect(_on_vsync_toggled)
	_panel.add_child(_vsync_check)

	var display_note := UiKit.make_label("웹 브라우저에서는 창 크기·전체 화면이 브라우저를 따릅니다.", 16, UiKit.MUTED)
	display_note.position = Vector2(480, 452)
	display_note.size = Vector2(390, 40)
	display_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(display_note)

	# ── 하단 버튼 ──
	_defaults_button = UiKit.make_button("기본값으로", false, 19, Vector2(170, 48))
	_defaults_button.name = "DefaultsButton"
	_defaults_button.position = Vector2(56, 534)
	_defaults_button.size = Vector2(170, 48)
	_defaults_button.pressed.connect(_on_defaults_pressed)
	_panel.add_child(_defaults_button)

	_status_label = UiKit.make_label("", 16, UiKit.MINT)
	_status_label.name = "StatusLabel"
	_status_label.position = Vector2(244, 534)
	_status_label.size = Vector2(380, 48)
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_panel.add_child(_status_label)

	_close_button = UiKit.make_button("저장하고 닫기", true, 20, Vector2(200, 48))
	_close_button.name = "CloseButton"
	_close_button.position = Vector2(644, 534)
	_close_button.size = Vector2(200, 48)
	_close_button.pressed.connect(_close)
	_panel.add_child(_close_button)
	UiKit.add_pulse(_close_button)

func open() -> void:
	visible = true
	_status_label.text = ""
	_sync_from_settings()
	SettingsData.apply_text_scale(self)
	_close_button.grab_focus()

func _sync_from_settings() -> void:
	if _sliders.is_empty():
		return
	_syncing = true
	for entry in BUSES:
		var bus_name: String = entry.name
		var value := SettingsManager.get_volume(bus_name) * 100.0
		(_sliders[bus_name] as HSlider).value = value
		(_value_labels[bus_name] as Label).text = "%d%%" % int(round(value))
	_mute_check.button_pressed = SettingsData.muted
	_reduced_check.button_pressed = SettingsData.reduced_motion
	_text_option.select(SettingsData.text_scale_level)
	_fullscreen_check.button_pressed = SettingsManager.is_fullscreen()
	_vsync_check.button_pressed = SettingsManager.is_vsync_enabled()
	_syncing = false

func _on_settings_changed() -> void:
	if visible and not _syncing:
		_sync_from_settings()

func _on_volume_changed(value: float, bus_name: String) -> void:
	if _syncing:
		return
	SettingsManager.set_volume(bus_name, value / 100.0)
	(_value_labels[bus_name] as Label).text = "%d%%" % int(round(value))
	SettingsData.apply_mute()

func _on_mute_toggled(pressed: bool) -> void:
	if _syncing:
		return
	if SettingsData.muted != pressed:
		SettingsData.toggle_mute()
	_status_label.text = "음소거했습니다." if pressed else "소리를 켰습니다."

func _on_reduced_toggled(pressed: bool) -> void:
	if _syncing:
		return
	SettingsData.set_reduced_motion(pressed)
	_status_label.text = "움직임 줄이기 켬" if pressed else "움직임 줄이기 끔"

func _on_text_scale_selected(index: int) -> void:
	if _syncing:
		return
	SettingsData.set_text_scale_level(index)
	SettingsData.apply_text_scale(get_tree().current_scene)
	call_deferred("_after_text_scale_change")

func _after_text_scale_change() -> void:
	if is_inside_tree():
		SettingsData.apply_text_scale(self)
		_status_label.text = "글자 크기: %s" % SettingsData.get_text_scale_label()
		_close_button.grab_focus()

func _on_fullscreen_toggled(pressed: bool) -> void:
	if _syncing:
		return
	SettingsManager.set_fullscreen(pressed)
	_status_label.text = "전체 화면 설정을 바꿨습니다."

func _on_vsync_toggled(pressed: bool) -> void:
	if _syncing:
		return
	SettingsManager.set_vsync(pressed)
	_status_label.text = "VSync 설정을 바꿨습니다."

func _on_defaults_pressed() -> void:
	_syncing = true
	for entry in BUSES:
		SettingsManager.set_volume(str(entry.name), 1.0)
	SettingsManager.set_fullscreen(false)
	SettingsManager.set_vsync(true)
	_syncing = false
	if SettingsData.muted:
		SettingsData.muted = false
		SettingsData.apply_mute()
	SettingsData.reduced_motion = false
	SettingsData.text_scale_level = SettingsData.DEFAULT_TEXT_LEVEL
	SettingsData.save_prefs()
	SettingsData.changed.emit()
	_sync_from_settings()
	SettingsData.apply_text_scale(get_tree().current_scene)
	_status_label.text = "기본값으로 되돌렸습니다."
	_close_button.grab_focus()

func _close() -> void:
	if not visible:
		return
	SettingsManager.save_settings()
	SettingsData.save_prefs()
	visible = false
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
