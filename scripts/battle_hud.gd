class_name BattleHud
extends Control
## 전투 화면의 무대·HUD·버튼·피드백·전투 기록을 담당한다.
## 전투 상태와 규칙은 BattleController(scripts/battle.gd)가 소유한다.

signal end_turn_pressed
signal hint_pressed
signal restart_pressed

const COL_PANEL := Color("1c2040")
const COL_PANEL_BORDER := Color("3a4370")
const COL_CREAM := Color("fff4d6")
const COL_GOLD := Color("ffcf5c")
const COL_MINT := Color("7ef0c0")
const COL_ROSE := Color("ff7a9c")
const COL_MUTED := Color("9aa0c0")
const COL_DANGER := Color("ef6b6b")

var camera: Camera2D
var backdrop: BattleBackdrop
var magic_circle: MagicCircle
var enemy_view: EnemyView
var floor_label: Label
var mode_label: Label
var hearts_label: Label
var energy_label: Label
var piles_label: Label
var shield_label: Label
var aura_label: Label
var feedback_label: Label
var log_labels: Array[Label] = []
var end_turn_btn: Button
var hint_btn: Button
var restart_btn: Button
var _feedback_text: String = ""
var _feedback_color: Color = COL_GOLD

func _ready() -> void:
	name = "BattleHud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	if has_node("/root/SettingsData") and not SettingsData.changed.is_connected(_on_settings_changed):
		SettingsData.changed.connect(_on_settings_changed)

func _on_settings_changed() -> void:
	_apply_contrast_style()
	_apply_feedback_font(_feedback_text)

func _apply_contrast_style() -> void:
	if feedback_label == null:
		return
	var hc: bool = bool(SettingsData.high_contrast) if has_node("/root/SettingsData") else false
	feedback_label.add_theme_color_override("font_outline_color", Color("000000") if hc else Color("0a0d1f"))
	feedback_label.add_theme_constant_override("outline_size", 9 if hc else 6)

func _panel_style(bg: Color = COL_PANEL, border: Color = COL_PANEL_BORDER, width: int = 2, radius: int = 16, margin: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	return sb

func _make_label(text: String, font_size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l

func _build() -> void:
	# 카메라 (Juice 화면 흔들림용 — 항상 현재 뷰포트 한가운데에 두어 화면을 이동시키지 않는다)
	camera = Camera2D.new()
	camera.name = "ShakeCamera"
	camera.position = get_viewport_rect().size * 0.5
	add_child(camera)
	camera.make_current()
	if not get_viewport().size_changed.is_connected(_center_camera):
		get_viewport().size_changed.connect(_center_camera)

	# 밤의 균형의 탑 배경 (코드 드로잉)
	backdrop = BattleBackdrop.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)

	# 방패 마법진 (적 아래·방패 합계 뒤)
	magic_circle = MagicCircle.new()
	magic_circle.name = "MagicCircle"
	magic_circle.anchor_left = 0.5
	magic_circle.anchor_right = 0.5
	magic_circle.offset_left = -112.0
	magic_circle.offset_right = 112.0
	magic_circle.offset_top = 222.0
	magic_circle.offset_bottom = 446.0
	add_child(magic_circle)

	# 왼쪽 위 HUD
	var hud_panel := PanelContainer.new()
	hud_panel.name = "Hud"
	hud_panel.position = Vector2(16, 14)
	hud_panel.custom_minimum_size = Vector2(252, 0)
	hud_panel.add_theme_stylebox_override("panel", _panel_style())
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_panel)
	var hud_box := VBoxContainer.new()
	hud_box.add_theme_constant_override("separation", 1)
	hud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_panel.add_child(hud_box)
	floor_label = _make_label("1층", 20, COL_GOLD)
	mode_label = _make_label("난이도: 표준", 14, COL_MINT)
	hearts_label = _make_label("수정 심장 ♥♥♥♥♥", 19, COL_ROSE)
	energy_label = _make_label("마력 3 / 3", 22, COL_CREAM)
	piles_label = _make_label("뽑을 카드 0 · 버린 카드 0", 14, COL_MUTED)
	for l in [floor_label, mode_label, hearts_label, energy_label, piles_label]:
		hud_box.add_child(l)
	var controls_label := _make_label("←→+Enter 카드 · E 종료 · H 힌트 · Esc 일시정지", 12, Color("7f86aa"))
	controls_label.name = "ControlsHint"
	hud_box.add_child(controls_label)

	# 적 화면 (상단 가운데)
	enemy_view = EnemyView.new()
	enemy_view.name = "EnemyView"
	enemy_view.anchor_left = 0.5
	enemy_view.anchor_right = 0.5
	enemy_view.offset_left = -340.0
	enemy_view.offset_right = 340.0
	enemy_view.offset_top = 16.0
	enemy_view.offset_bottom = 300.0
	add_child(enemy_view)

	# 방패 합계 패널
	var shield_panel := PanelContainer.new()
	shield_panel.name = "ShieldPanel"
	shield_panel.anchor_left = 0.5
	shield_panel.anchor_right = 0.5
	shield_panel.offset_left = -236.0
	shield_panel.offset_right = 236.0
	shield_panel.offset_top = 296.0
	shield_panel.offset_bottom = 360.0
	shield_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.08, 0.18, 0.88), Color("3f8f7a"), 2, 22, 8))
	shield_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shield_panel)
	var shield_box := HBoxContainer.new()
	shield_box.alignment = BoxContainer.ALIGNMENT_CENTER
	shield_box.add_theme_constant_override("separation", 18)
	shield_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield_panel.add_child(shield_box)
	shield_label = _make_label("방패 0", 34, COL_MINT, HORIZONTAL_ALIGNMENT_CENTER)
	shield_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	aura_label = _make_label("", 18, COL_GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	aura_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shield_box.add_child(shield_label)
	shield_box.add_child(aura_label)

	# 판정·힌트 피드백
	feedback_label = _make_label("", 25, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	feedback_label.name = "Feedback"
	feedback_label.add_theme_color_override("font_outline_color", Color("0a0d1f"))
	feedback_label.add_theme_constant_override("outline_size", 6)
	feedback_label.anchor_left = 0.0
	feedback_label.anchor_right = 1.0
	feedback_label.offset_left = 268.0
	feedback_label.offset_right = -268.0
	feedback_label.offset_top = 358.0
	feedback_label.offset_bottom = 474.0
	feedback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(feedback_label)
	_apply_contrast_style()

	# 전투 기록 (왼쪽)
	var log_panel := PanelContainer.new()
	log_panel.name = "LogPanel"
	log_panel.position = Vector2(16, 212)
	log_panel.custom_minimum_size = Vector2(244, 0)
	log_panel.add_theme_stylebox_override("panel", _panel_style(Color("151936"), Color("2c345e"), 2, 14, 10))
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(log_panel)
	var log_box := VBoxContainer.new()
	log_box.add_theme_constant_override("separation", 4)
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.add_child(log_box)
	log_box.add_child(_make_label("전투 기록", 15, COL_GOLD))
	for i in range(5):
		var line := _make_label("", 13, COL_MUTED)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(222, 0)
		log_box.add_child(line)
		log_labels.append(line)

	# 오른쪽 아래 버튼
	var buttons := VBoxContainer.new()
	buttons.name = "Buttons"
	buttons.anchor_left = 1.0
	buttons.anchor_right = 1.0
	buttons.anchor_top = 1.0
	buttons.anchor_bottom = 1.0
	buttons.offset_left = -154.0
	buttons.offset_right = -14.0
	buttons.offset_top = -212.0
	buttons.offset_bottom = -16.0
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	add_child(buttons)
	end_turn_btn = UiKit.make_button("턴 종료 (E)", true, 19, Vector2(140, 56))
	end_turn_btn.pressed.connect(func() -> void: end_turn_pressed.emit())
	buttons.add_child(end_turn_btn)
	hint_btn = UiKit.make_button("힌트 (H)", false, 17, Vector2(140, 46))
	hint_btn.pressed.connect(func() -> void: hint_pressed.emit())
	buttons.add_child(hint_btn)
	restart_btn = UiKit.make_button("다시 도전 (R)", false, 15, Vector2(140, 44))
	restart_btn.pressed.connect(func() -> void: restart_pressed.emit())
	buttons.add_child(restart_btn)
	UiKit.add_pulse(end_turn_btn)

func _center_camera() -> void:
	if camera != null and is_inside_tree():
		camera.position = get_viewport_rect().size * 0.5
		camera.offset = Vector2.ZERO

func refresh_hud(floor_def: Dictionary, floor_num: int, mode_text: String, hearts: int, max_hearts: int, energy: int, energy_per_turn: int, draw_count: int, discard_count: int, shield: Dictionary, multiplier: int, enemy: Dictionary, balance: int, phase_index: int, current_intent: Dictionary) -> void:
	if floor_label == null:
		return
	floor_label.text = str(floor_def.get("name", "%d층" % floor_num))
	if mode_label != null:
		mode_label.text = mode_text
	var s := ""
	for i in range(max_hearts):
		s += "♥ " if i < hearts else "♡ "
	hearts_label.text = "수정 심장 " + s.strip_edges()
	hearts_label.add_theme_color_override("font_color", COL_DANGER if hearts <= 1 else COL_ROSE)
	energy_label.text = "마력 %d / %d" % [energy, energy_per_turn]
	energy_label.add_theme_color_override("font_color", COL_GOLD if energy > 0 else COL_MUTED)
	piles_label.text = "뽑을 카드 %d · 버린 카드 %d" % [draw_count, discard_count]
	var shield_num: int = int(shield.get("num", 0))
	shield_label.text = "방패 %s" % (Frac.text_f(shield) if shield_num > 0 else "0")
	if multiplier > 1:
		aura_label.text = "다음 수호 카드 ×%d" % multiplier
	else:
		aura_label.text = ""
	if magic_circle != null:
		var s_val: float = float(int(shield.get("num", 0))) / float(maxi(1, int(shield.get("den", 1))))
		var i_val: float = float(int(current_intent.get("num", 0))) / float(maxi(1, int(current_intent.get("den", 1))))
		var charge: float = 0.0 if i_val <= 0.0001 else clampf(s_val / i_val, 0.0, 1.0)
		magic_circle.set_charge(charge, EnemyDB.is_awakened_cycle(enemy, balance) and phase_index > 0)

func refresh_enemy(enemy: Dictionary, balance: int, current_intent_base: Dictionary, intent_absorbed_applied: Dictionary, current_intent: Dictionary, awakened: bool, floor_num: int) -> void:
	if enemy_view == null or enemy.is_empty():
		return
	enemy_view.setup(enemy, balance, current_intent_base, intent_absorbed_applied, current_intent, awakened)
	if backdrop != null:
		backdrop.apply_theme(floor_num, awakened)

func refresh_log(log_lines: Array[String]) -> void:
	var count: int = log_labels.size()
	for i in range(count):
		var idx: int = log_lines.size() - 1 - i
		if idx >= 0:
			log_labels[i].text = str(log_lines[idx])
			log_labels[i].add_theme_color_override("font_color", COL_CREAM if i == 0 else COL_MUTED)
		else:
			log_labels[i].text = ""

func refresh_buttons(outcome: String, ending_turn: bool, hint_limit: int, hints_remaining: int) -> void:
	if end_turn_btn == null:
		return
	var ending: bool = outcome != "" or ending_turn
	end_turn_btn.disabled = ending
	var hint_disabled: bool = ending
	var hint_label: String = "힌트 (H)"
	if hint_limit >= 0:
		var left: int = maxi(0, hints_remaining)
		hint_label = "힌트 (H) %d/%d" % [left, hint_limit]
		if left <= 0:
			hint_disabled = true
	hint_btn.text = hint_label
	hint_btn.disabled = hint_disabled
	restart_btn.disabled = ending_turn

func pulse_magic_circle(strength: float = 1.0) -> void:
	if magic_circle != null:
		magic_circle.pulse(strength)

func set_feedback(text: String, color: Color) -> void:
	_feedback_text = text
	_feedback_color = color
	if feedback_label != null:
		feedback_label.text = text
		feedback_label.add_theme_color_override("font_color", color)
		_apply_feedback_font(text)

func _apply_feedback_font(text: String) -> void:
	if feedback_label == null:
		return
	var font_size: int = 25
	if text.contains("\n") or text.length() > 46:
		font_size = 22
	if text.length() > 96:
		font_size = 20
	var scale: float = 1.0
	if has_node("/root/SettingsData"):
		scale = float(SettingsData.get_text_scale())
	feedback_label.add_theme_font_size_override("font_size", maxi(16, int(round(float(font_size) * scale))))

func clear_feedback_if_error() -> void:
	if _feedback_color == COL_DANGER:
		set_feedback("", COL_GOLD)
