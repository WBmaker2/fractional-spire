class_name BattleOverlays
extends Control
## 전투 오버레이(보상·최종 결과·패배·간단 종료)와 보상 토스트를 담당한다.

signal reward_selected(card_id: String, view: CardView)
signal play_again_pressed
signal go_title_pressed
signal retry_floor_pressed
signal restart_begin_pressed
signal restart_pressed

const COL_PANEL := Color("1c2040")
const COL_PANEL_BORDER := Color("3a4370")
const COL_CREAM := Color("fff4d6")
const COL_INK := Color("2a2340")
const COL_GOLD := Color("ffcf5c")
const COL_MINT := Color("7ef0c0")
const COL_ROSE := Color("ff7a9c")
const COL_MUTED := Color("9aa0c0")

var overlay: Control
var overlay_card: PanelContainer
var overlay_box: VBoxContainer
var overlay_title: Label
var overlay_detail: Label
var toast_panel: PanelContainer
var toast_label: Label
var _toast_tween: Tween
var _overlay_primary_action: Callable = Callable()

func _ready() -> void:
	name = "Overlays"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_overlay()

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

func _build_overlay() -> void:
	overlay = Control.new()
	overlay.name = "Overlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.12, 0.80)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)
	overlay_card = PanelContainer.new()
	overlay_card.name = "OverlayCard"
	overlay_card.anchor_left = 0.5
	overlay_card.anchor_right = 0.5
	overlay_card.anchor_top = 0.5
	overlay_card.anchor_bottom = 0.5
	overlay_card.offset_left = -310.0
	overlay_card.offset_right = 310.0
	overlay_card.offset_top = -190.0
	overlay_card.offset_bottom = 190.0
	overlay_card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_GOLD, 3, 24, 26))
	overlay.add_child(overlay_card)
	overlay_box = VBoxContainer.new()
	overlay_box.name = "OverlayBox"
	overlay_box.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay_box.add_theme_constant_override("separation", 12)
	overlay_card.add_child(overlay_box)

func is_open() -> bool:
	return overlay != null and overlay.visible

func hide_overlay() -> void:
	if overlay != null:
		overlay.visible = false

func hide_toast() -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	if toast_panel != null:
		toast_panel.visible = false

func trigger_primary_action() -> void:
	if _overlay_primary_action.is_valid():
		_overlay_primary_action.call()

func overlay_title_text() -> String:
	return overlay_title.text if overlay_title != null else ""

func _set_overlay_card_size(card_size: Vector2) -> void:
	overlay_card.offset_left = -card_size.x * 0.5
	overlay_card.offset_right = card_size.x * 0.5
	overlay_card.offset_top = -card_size.y * 0.5
	overlay_card.offset_bottom = card_size.y * 0.5

func _clear_overlay() -> void:
	for child in overlay_box.get_children():
		overlay_box.remove_child(child)
		child.queue_free()
	overlay_title = null
	overlay_detail = null

func _overlay_make_title(text: String, color: Color, font_size: int) -> Label:
	var l := _make_label(text, font_size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_box.add_child(l)
	return l

func _overlay_make_label(text: String, font_size: int, color: Color) -> Label:
	var l := _make_label(text, font_size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(0, 0)
	overlay_box.add_child(l)
	return l

func _overlay_make_button(text: String, primary: bool, font_size: int, min_size: Vector2) -> Button:
	var b := UiKit.make_button(text, primary, font_size, min_size)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return b

func show_reward(res: Dictionary, offer: Array[String], card_db: CardDB) -> void:
	_clear_overlay()
	overlay_card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_GOLD, 3, 24, 26))
	_set_overlay_card_size(Vector2(1040, 560))
	overlay_title = _overlay_make_title("층 클리어!", COL_GOLD, 42)
	var healed: int = int(res.get("healed", 0))
	var sub_text := ""
	if healed > 0:
		sub_text = "수정 심장 +%d (남은 하트 %d) · 다음 층으로 가기 전에 카드 1장을 고르세요" % [healed, int(res.get("hearts", 0))]
	else:
		sub_text = "수정 심장은 가득 찼어요 (하트 %d) · 다음 층으로 가기 전에 카드 1장을 고르세요" % int(res.get("hearts", 0))
	_overlay_make_label(sub_text, 20, COL_CREAM)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	overlay_box.add_child(spacer)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 34)
	overlay_box.add_child(row)
	for i in range(offer.size()):
		var cid: String = offer[i]
		var card_data: Dictionary = card_db.get_card(cid)
		var view := CardView.new()
		view.name = "RewardCard%d" % i
		view.custom_minimum_size = Vector2(196, 278)
		view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		view.setup(card_data, i, true)
		view.pressed.connect(_on_reward_view_pressed)
		row.add_child(view)
	_overlay_make_label("카드를 누르면 덱에 들어가요 · 1장 필수", 16, COL_MUTED)
	_overlay_primary_action = Callable()
	overlay.visible = true
	SettingsData.apply_text_scale(self)
	Feel.wire_buttons(overlay_box)

func _on_reward_view_pressed(view: CardView) -> void:
	if not is_open():
		return
	var card_id: String = str(view.card.get("id", ""))
	if card_id.is_empty():
		return
	reward_selected.emit(card_id, view)

func show_final_result(fin: Dictionary, victory_text: String, max_hearts: int) -> void:
	_clear_overlay()
	overlay_card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_GOLD, 3, 24, 26))
	_set_overlay_card_size(Vector2(720, 560))
	var stars: int = int(fin.get("stars", 1))
	overlay_title = _overlay_make_title("탑의 균형을 되찾았어요!", COL_GOLD, 34)
	var star_text: String = ""
	for i in range(3):
		star_text += "★ " if i < stars else "☆ "
	var star_label := _overlay_make_label(star_text.strip_edges(), 54, COL_GOLD)
	star_label.name = "Stars"
	if not SettingsData.reduced_motion:
		star_label.pivot_offset = Vector2(300, 34)
		star_label.scale = Vector2(0.35, 0.35)
		var star_tween := star_label.create_tween()
		star_tween.tween_interval(0.12)
		star_tween.tween_property(star_label, "scale", Vector2(1.22, 1.22), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		star_tween.tween_property(star_label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var detail: String = "남은 수정 심장 %d / %d\n완벽 방어 %d회 · 과잉 방어 %d회 · 방어 실패 %d회\n클리어 턴 %d · 힌트 %d회" % [int(fin.get("hearts", 0)), maxi(int(fin.get("max_hearts", max_hearts)), max_hearts), int(fin.get("perfect", 0)), int(fin.get("over", 0)), int(fin.get("under", 0)), int(fin.get("turns", 0)), int(fin.get("hints_used", 0))]
	var mode_text: String = "난이도: %s" % str(fin.get("difficulty_label", "표준"))
	if bool(fin.get("daily_mode", false)):
		mode_text = "오늘의 탑 (%s) · 표준" % str(fin.get("daily_key", ""))
	var p2_total: int = int(fin.get("phase2_first_try_total", 0))
	if p2_total > 0:
		mode_text += " · 2페 첫 시도 정확 방어 %d/%d" % [int(fin.get("phase2_first_try_success", 0)), p2_total]
	detail += "\n" + mode_text
	overlay_detail = _overlay_make_label(detail, 20, COL_CREAM)
	if not victory_text.is_empty():
		_overlay_make_label("소담: " + victory_text, 18, COL_MINT)
	if bool(fin.get("best_updated", false)):
		_overlay_make_label("새 최고 기록!", 20, COL_MINT)
	else:
		var best: Dictionary = fin.get("best", {})
		if not best.is_empty():
			_overlay_make_label("최고 기록: 별 %d · 최소 턴 %d · 완벽 방어 %d" % [int(best.get("max_stars", 0)), int(best.get("min_turns", 0)), int(best.get("best_perfect", 0))], 17, COL_MUTED)
		else:
			_overlay_make_label("", 17, COL_MUTED)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	overlay_box.add_child(gap)
	var primary := _overlay_make_button("한 판 더 (R)", true, 23, Vector2(300, 58))
	primary.name = "OverlayPrimary"
	primary.pressed.connect(func() -> void: play_again_pressed.emit())
	UiKit.add_pulse(primary)
	overlay_box.add_child(primary)
	var secondary := _overlay_make_button("타이틀로", false, 18, Vector2(300, 46))
	secondary.name = "OverlaySecondary"
	secondary.pressed.connect(func() -> void: go_title_pressed.emit())
	overlay_box.add_child(secondary)
	_overlay_primary_action = func() -> void: play_again_pressed.emit()
	overlay.visible = true
	primary.grab_focus.call_deferred()
	SettingsData.apply_text_scale(self)
	Feel.wire_buttons(overlay_box)

func show_defeat(summary: Dictionary, defeat_text: String) -> void:
	_clear_overlay()
	overlay_card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_ROSE, 3, 24, 26))
	_set_overlay_card_size(Vector2(780, 580))
	overlay_title = _overlay_make_title("패배…", COL_ROSE, 42)
	var detail: String = "수정 심장이 모두 깨졌어요.\n완벽 방어 %d회 · 과잉 방어 %d회 · 방어 실패 %d회" % [int(summary.get("perfect", 0)), int(summary.get("over", 0)), int(summary.get("under", 0))]
	overlay_detail = _overlay_make_label(detail, 22, COL_CREAM)
	if not defeat_text.is_empty():
		_overlay_make_label("소담: " + defeat_text, 18, COL_MINT)
	var missed: String = str(summary.get("most_missed", ""))
	if not missed.is_empty():
		_overlay_make_label("가장 많이 어긋난 계산: " + missed, 19, COL_GOLD)
	var missed_gap: String = str(summary.get("most_missed_gap", ""))
	if not missed_gap.is_empty():
		_overlay_make_label(missed_gap, 17, COL_CREAM)
	var example: String = str(summary.get("hint_example", ""))
	if not example.is_empty():
		_overlay_make_label("힌트: %s" % example, 19, COL_MINT)
	_overlay_make_label("이 층 다시 도전은 이 층 시작 상태(덱·하트)로 돌아가요.", 16, COL_MUTED)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	overlay_box.add_child(gap)
	var primary := _overlay_make_button("이 층 다시 도전 (R)", true, 23, Vector2(320, 58))
	primary.name = "OverlayPrimary"
	primary.pressed.connect(func() -> void: retry_floor_pressed.emit())
	UiKit.add_pulse(primary)
	overlay_box.add_child(primary)
	var secondary := _overlay_make_button("처음부터", false, 18, Vector2(320, 46))
	secondary.name = "OverlaySecondary"
	secondary.pressed.connect(func() -> void: restart_begin_pressed.emit())
	overlay_box.add_child(secondary)
	_overlay_primary_action = func() -> void: retry_floor_pressed.emit()
	overlay.visible = true
	primary.grab_focus.call_deferred()
	SettingsData.apply_text_scale(self)
	Feel.wire_buttons(overlay_box)

func show_simple_end(p_outcome: String, hearts: int, turn_number: int, perfect: int, over: int, under: int) -> void:
	_clear_overlay()
	_set_overlay_card_size(Vector2(620, 400))
	if p_outcome == "victory":
		overlay_title = _overlay_make_title("승리!", COL_GOLD, 40)
		overlay_detail = _overlay_make_label("남은 수정 심장 %d · 클리어 턴 %d · 완벽 방어 %d회" % [hearts, turn_number, perfect], 21, COL_CREAM)
	else:
		overlay_title = _overlay_make_title("패배…", COL_ROSE, 40)
		overlay_detail = _overlay_make_label("완벽 방어 %d회 · 과잉 방어 %d회 · 방어 실패 %d회" % [perfect, over, under], 21, COL_CREAM)
	var primary := _overlay_make_button("다시 시작 (R)", true, 22, Vector2(280, 56))
	primary.pressed.connect(func() -> void: restart_pressed.emit())
	overlay_box.add_child(primary)
	_overlay_primary_action = func() -> void: restart_pressed.emit()
	overlay.visible = true
	SettingsData.apply_text_scale(self)
	Feel.wire_buttons(overlay_box)

func show_toast(text: String, duration: float = 0.85) -> void:
	if toast_panel == null:
		toast_panel = PanelContainer.new()
		toast_panel.name = "RewardToast"
		toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		toast_panel.anchor_left = 0.5
		toast_panel.anchor_right = 0.5
		toast_panel.anchor_top = 1.0
		toast_panel.anchor_bottom = 1.0
		toast_panel.offset_left = -330.0
		toast_panel.offset_right = 330.0
		toast_panel.offset_top = -92.0
		toast_panel.offset_bottom = -34.0
		toast_panel.add_theme_stylebox_override("panel", _panel_style(Color("173a3a"), COL_MINT, 3, 18, 10))
		add_child(toast_panel)
		toast_label = _make_label(text, 24, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		toast_panel.add_child(toast_label)
	else:
		toast_label.text = text
	toast_panel.visible = true
	toast_panel.modulate = Color(1, 1, 1, 1)
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	if SettingsData.reduced_motion:
		return
	_toast_tween = create_tween()
	_toast_tween.tween_interval(duration - 0.16)
	_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.16)
