extends Control
# 설정 오버레이 (Step 5.1) — 볼륨·화면은 SettingsManager, 접근성·학습 옵션은 SettingsData
# 접근성: 움직임 줄이기, 글자 크기 3단계, 힌트 방식(바로 답/단계별), 통분 과정 보기, 읽어 주기(TTS)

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
var _contrast_check: CheckButton
var _text_option: OptionButton
var _hint_option: OptionButton
var _steps_check: CheckButton
var _tts_check: CheckButton
var _fullscreen_check: CheckButton
var _vsync_check: CheckButton
var _status_label: Label
var _close_button: Button
var _defaults_button: Button
var _record_btn: Button
var _record_layer: Control
var _record_text: RichTextLabel
var _record_status_label: Label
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
	_panel.position = Vector2(120, 20)
	_panel.size = Vector2(1040, 680)
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PANEL_BG, UiKit.GOLD, 3, 24))
	add_child(_panel)

	var title := UiKit.make_label("설정", 32, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.position = Vector2(0, 12)
	title.size = Vector2(1040, 44)
	_panel.add_child(title)

	# ── 소리 (왼쪽) ──
	var sound_heading := UiKit.make_label("소리", 22, UiKit.CREAM)
	sound_heading.position = Vector2(44, 72)
	sound_heading.size = Vector2(360, 30)
	_panel.add_child(sound_heading)

	var row_y := 114.0
	for entry in BUSES:
		var bus_name: String = entry.name
		var row_label := UiKit.make_label(str(entry.label), 18, UiKit.SOFT_TEXT)
		row_label.position = Vector2(44, row_y)
		row_label.size = Vector2(132, 40)
		row_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_panel.add_child(row_label)

		var slider := HSlider.new()
		slider.name = "Volume%s" % bus_name
		slider.min_value = 0.0
		slider.max_value = 100.0
		slider.step = 1.0
		slider.position = Vector2(178, row_y)
		slider.size = Vector2(172, 40)
		slider.custom_minimum_size = Vector2(172, 40)
		slider.value_changed.connect(_on_volume_changed.bind(bus_name))
		_panel.add_child(slider)
		_sliders[bus_name] = slider

		var val_label := UiKit.make_label("100%", 17, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		val_label.name = "VolumeValue%s" % bus_name
		val_label.position = Vector2(356, row_y)
		val_label.size = Vector2(54, 40)
		val_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_panel.add_child(val_label)
		_value_labels[bus_name] = val_label
		row_y += 50.0

	_mute_check = _make_check("MuteCheck", "음소거 (M)", Vector2(40, row_y + 4.0), Vector2(300, 42))
	_mute_check.toggled.connect(_on_mute_toggled)
	_panel.add_child(_mute_check)

	var sound_note := UiKit.make_label("볼륨과 화면 설정은 자동으로 저장됩니다.", 15, UiKit.MUTED)
	sound_note.position = Vector2(44, row_y + 50.0)
	sound_note.size = Vector2(400, 24)
	_panel.add_child(sound_note)

	var left_divider := ColorRect.new()
	left_divider.color = Color(1, 1, 1, 0.10)
	left_divider.position = Vector2(44, 352)
	left_divider.size = Vector2(420, 2)
	left_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(left_divider)

	var guide_heading := UiKit.make_label("게임 안내", 20, UiKit.CREAM)
	guide_heading.position = Vector2(44, 368)
	guide_heading.size = Vector2(360, 28)
	_panel.add_child(guide_heading)
	var guide := UiKit.make_label("난이도·오늘의 탑은 타이틀에서 고릅니다.\n힌트는 정답 대신 조합만 알려 줘요.", 16, UiKit.SOFT_TEXT)
	guide.position = Vector2(44, 402)
	guide.size = Vector2(426, 60)
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(guide)

	_contrast_check = _make_check("HighContrastCheck", "고대비 테마", Vector2(40, 486), Vector2(360, 42))
	_contrast_check.toggled.connect(_on_contrast_toggled)
	_panel.add_child(_contrast_check)
	var contrast_note := UiKit.make_label("명암·채도를 높이고 카드를 더 또렷하게 보여 줍니다.", 15, UiKit.MUTED)
	contrast_note.position = Vector2(44, 528)
	contrast_note.size = Vector2(420, 24)
	_panel.add_child(contrast_note)

	_record_btn = UiKit.make_button("학습 기록 보기 · 내보내기", false, 16, Vector2(260, 38))
	_record_btn.name = "RecordsButton"
	_record_btn.position = Vector2(44, 558)
	_record_btn.size = Vector2(260, 38)
	_record_btn.pressed.connect(_open_record_layer)
	_panel.add_child(_record_btn)

	# 구분선
	var divider := ColorRect.new()
	divider.color = Color(1, 1, 1, 0.12)
	divider.position = Vector2(496, 78)
	divider.size = Vector2(2, 512)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(divider)

	# ── 접근성·학습 (오른쪽) ──
	var access_heading := UiKit.make_label("접근성 · 학습", 22, UiKit.CREAM)
	access_heading.position = Vector2(524, 72)
	access_heading.size = Vector2(420, 30)
	_panel.add_child(access_heading)

	_reduced_check = _make_check("ReducedMotionCheck", "움직임 줄이기", Vector2(520, 104), Vector2(360, 42))
	_reduced_check.toggled.connect(_on_reduced_toggled)
	_panel.add_child(_reduced_check)

	var reduced_note := UiKit.make_label("흔들림·파티클·플로팅 숫자 연출을 끕니다.", 15, UiKit.MUTED)
	reduced_note.position = Vector2(526, 144)
	reduced_note.size = Vector2(430, 24)
	_panel.add_child(reduced_note)

	var text_label := UiKit.make_label("글자 크기", 19, UiKit.SOFT_TEXT)
	text_label.position = Vector2(524, 178)
	text_label.size = Vector2(120, 40)
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_panel.add_child(text_label)

	_text_option = _make_option("TextScaleOption", Vector2(650, 178), Vector2(170, 40))
	for i in SettingsData.TEXT_SCALE_LABELS.size():
		_text_option.add_item(str(SettingsData.TEXT_SCALE_LABELS[i]), i)
	_text_option.item_selected.connect(_on_text_scale_selected)
	_panel.add_child(_text_option)

	var text_note := UiKit.make_label("작게 · 보통 · 크게 3단계로 화면 글자를 키웁니다.", 15, UiKit.MUTED)
	text_note.position = Vector2(526, 220)
	text_note.size = Vector2(450, 24)
	_panel.add_child(text_note)

	var hint_label := UiKit.make_label("힌트 방식", 19, UiKit.SOFT_TEXT)
	hint_label.position = Vector2(524, 252)
	hint_label.size = Vector2(130, 40)
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_panel.add_child(hint_label)

	_hint_option = _make_option("HintModeOption", Vector2(664, 252), Vector2(190, 40))
	_hint_option.add_item("바로 답", 0)
	_hint_option.add_item("단계별 (넛지 → 답)", 1)
	_hint_option.item_selected.connect(_on_hint_mode_selected)
	_panel.add_child(_hint_option)

	_steps_check = _make_check("ShowStepsCheck", "통분 과정 보기", Vector2(520, 296), Vector2(360, 42))
	_steps_check.toggled.connect(_on_steps_toggled)
	_panel.add_child(_steps_check)

	_tts_check = _make_check("TtsCheck", "힌트·판정 읽어 주기", Vector2(520, 338), Vector2(360, 42))
	_tts_check.toggled.connect(_on_tts_toggled)
	_panel.add_child(_tts_check)

	# ── 화면 ──
	var display_heading := UiKit.make_label("화면", 20, UiKit.CREAM)
	display_heading.position = Vector2(524, 386)
	display_heading.size = Vector2(360, 28)
	_panel.add_child(display_heading)

	_fullscreen_check = _make_check("FullscreenCheck", "전체 화면", Vector2(520, 418), Vector2(360, 42))
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	_panel.add_child(_fullscreen_check)

	_vsync_check = _make_check("VsyncCheck", "수직 동기화 (VSync)", Vector2(520, 458), Vector2(360, 42))
	_vsync_check.toggled.connect(_on_vsync_toggled)
	_panel.add_child(_vsync_check)

	var display_note := UiKit.make_label("웹 브라우저에서는 창 크기·전체 화면이 브라우저를 따릅니다.", 15, UiKit.MUTED)
	display_note.position = Vector2(526, 500)
	display_note.size = Vector2(450, 24)
	_panel.add_child(display_note)

	# ── 하단 버튼 ──
	_defaults_button = UiKit.make_button("기본값으로", false, 19, Vector2(170, 48))
	_defaults_button.name = "DefaultsButton"
	_defaults_button.position = Vector2(44, 612)
	_defaults_button.size = Vector2(170, 48)
	_defaults_button.pressed.connect(_on_defaults_pressed)
	_panel.add_child(_defaults_button)

	_status_label = UiKit.make_label("", 16, UiKit.MINT)
	_status_label.name = "StatusLabel"
	_status_label.position = Vector2(230, 612)
	_status_label.size = Vector2(400, 48)
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_panel.add_child(_status_label)

	_close_button = UiKit.make_button("저장하고 닫기", true, 20, Vector2(200, 48))
	_close_button.name = "CloseButton"
	_close_button.position = Vector2(796, 612)
	_close_button.size = Vector2(200, 48)
	_close_button.pressed.connect(_close)
	_panel.add_child(_close_button)
	UiKit.add_pulse(_close_button)
	_build_record_layer()

func _build_record_layer() -> void:
	_record_layer = Control.new()
	_record_layer.name = "RecordsLayer"
	_record_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_record_layer.visible = false
	_record_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_record_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.10, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_record_layer.add_child(dim)
	var card := PanelContainer.new()
	card.name = "RecordsCard"
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -340.0
	card.offset_right = 340.0
	card.offset_top = -285.0
	card.offset_bottom = 285.0
	card.add_theme_stylebox_override("panel", UiKit.panel_style(Color("20264a"), UiKit.GOLD, 3, 22, 22))
	_record_layer.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	var title := UiKit.make_label("이 기기 학습 기록", 28, UiKit.GOLD)
	box.add_child(title)
	box.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 330)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_record_text = RichTextLabel.new()
	_record_text.name = "RecordsText"
	_record_text.bbcode_enabled = true
	_record_text.fit_content = true
	_record_text.custom_minimum_size = Vector2(620, 330)
	_record_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_record_text.add_theme_font_size_override("normal_font_size", 18)
	_record_text.add_theme_font_size_override("bold_font_size", 19)
	_record_text.add_theme_color_override("default_color", UiKit.CREAM)
	scroll.add_child(_record_text)
	_record_status_label = UiKit.make_label("", 16, UiKit.MINT)
	box.add_child(_record_status_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var export_btn := UiKit.make_button("JSON 내보내기", true, 18, Vector2(200, 46))
	export_btn.name = "ExportRecordsButton"
	export_btn.pressed.connect(_on_export_records)
	row.add_child(export_btn)
	var close_btn := UiKit.make_button("닫기", false, 18, Vector2(160, 46))
	close_btn.name = "CloseRecordsButton"
	close_btn.pressed.connect(_close_record_layer)
	row.add_child(close_btn)
	Feel.wire_buttons(_record_layer)

func _open_record_layer() -> void:
	if _record_layer == null:
		return
	_record_status_label.text = ""
	if has_node("/root/BalanceMetrics"):
		_record_text.text = BalanceMetrics.report_bbcode()
	else:
		_record_text.text = "학습 기록을 불러올 수 없어요."
	_record_text.scroll_to_line(0)
	_record_layer.visible = true
	SettingsData.apply_text_scale(_record_layer)
	Feel.sfx(&"panel_open", -8.0)

func _close_record_layer() -> void:
	if _record_layer != null:
		_record_layer.visible = false

func _on_export_records() -> void:
	if not has_node("/root/BalanceMetrics"):
		return
	var result: String = str(BalanceMetrics.download_export())
	if result == "download":
		_record_status_label.text = "기록 파일을 내려받았어요. 선생님께 건네주세요."
	elif not result.is_empty():
		_record_status_label.text = "기록 파일을 저장했어요."
	else:
		_record_status_label.text = "내보내기에 실패했어요."

func _make_check(node_name: String, text: String, pos: Vector2, min_size: Vector2) -> CheckButton:
	var c := CheckButton.new()
	c.name = node_name
	c.text = text
	c.position = pos
	c.custom_minimum_size = min_size
	c.add_theme_font_size_override("font_size", 19)
	c.add_theme_color_override("font_color", UiKit.CREAM)
	c.add_theme_color_override("font_hover_color", UiKit.CREAM)
	c.add_theme_color_override("font_pressed_color", UiKit.GOLD)
	c.add_theme_color_override("font_focus_color", UiKit.CREAM)
	return c

func _make_option(node_name: String, pos: Vector2, min_size: Vector2) -> OptionButton:
	var o := OptionButton.new()
	o.name = node_name
	o.position = pos
	o.size = min_size
	o.custom_minimum_size = min_size
	o.add_theme_font_size_override("font_size", 18)
	o.add_theme_stylebox_override("normal", UiKit.button_style(Color("2a2340"), 12))
	o.add_theme_stylebox_override("hover", UiKit.button_style(Color("3b3560"), 12))
	o.add_theme_stylebox_override("pressed", UiKit.button_style(UiKit.CARD_BG, 12, UiKit.GOLD, 2))
	o.add_theme_color_override("font_color", UiKit.CREAM)
	o.add_theme_color_override("font_hover_color", UiKit.CREAM)
	return o

func open() -> void:
	visible = true
	_status_label.text = ""
	if _record_layer != null:
		_record_layer.visible = false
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
	_contrast_check.button_pressed = SettingsData.high_contrast
	_text_option.select(SettingsData.text_scale_level)
	_hint_option.select(1 if SettingsData.hint_progressive else 0)
	_steps_check.button_pressed = SettingsData.show_steps
	_tts_check.button_pressed = SettingsData.tts_enabled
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

func _on_contrast_toggled(pressed: bool) -> void:
	if _syncing:
		return
	SettingsData.set_high_contrast(pressed)
	_status_label.text = "고대비 테마 켬" if pressed else "고대비 테마 끔"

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

func _on_hint_mode_selected(index: int) -> void:
	if _syncing:
		return
	SettingsData.set_hint_progressive(index == 1)
	_status_label.text = "힌트 방식: %s" % ("단계별" if index == 1 else "바로 답")

func _on_steps_toggled(pressed: bool) -> void:
	if _syncing:
		return
	SettingsData.set_show_steps(pressed)
	_status_label.text = "통분 과정 보기 켬" if pressed else "통분 과정 보기 끔"

func _on_tts_toggled(pressed: bool) -> void:
	if _syncing:
		return
	SettingsData.set_tts_enabled(pressed)
	_status_label.text = "힌트·판정 읽어 주기 켬" if pressed else "힌트·판정 읽어 주기 끔"
	if pressed:
		Feel.speak("읽어 주기를 켰어요. 힌트와 판정을 읽어 드려요.")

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
	SettingsData.high_contrast = false
	SettingsData.text_scale_level = SettingsData.DEFAULT_TEXT_LEVEL
	SettingsData.hint_progressive = false
	SettingsData.show_steps = true
	SettingsData.tts_enabled = false
	SettingsData.difficulty = "standard"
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
	if _record_layer != null:
		_record_layer.visible = false
	visible = false
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		if _record_layer != null and _record_layer.visible:
			_close_record_layer()
		else:
			_close()
		get_viewport().set_input_as_handled()
