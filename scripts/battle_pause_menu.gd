class_name BattlePauseMenu
extends Control
## 일시정지 메뉴와 규칙 요약·현재 덱 보기 정보 패널을 담당한다.

signal info_requested(kind: String)
signal retry_requested
signal settings_requested
signal title_requested
signal closed

const COL_PANEL := Color("1c2040")
const COL_PANEL_BORDER := Color("3a4370")
const COL_CREAM := Color("fff4d6")
const COL_GOLD := Color("ffcf5c")

var pause_layer: Control
var pause_summary: Label
var pause_resume_btn: Button
var pause_info_layer: Control
var pause_info_title: Label
var pause_info_text: RichTextLabel
var pause_info_back_btn: Button

func _ready() -> void:
	name = "PauseMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()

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
	pause_layer = Control.new()
	pause_layer.name = "PauseLayer"
	pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_layer.visible = false
	pause_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(pause_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.12, 0.80)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_layer.add_child(dim)
	var card := PanelContainer.new()
	card.name = "PauseCard"
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -280.0
	card.offset_right = 280.0
	card.offset_top = -250.0
	card.offset_bottom = 250.0
	card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_GOLD, 3, 24, 26))
	pause_layer.add_child(card)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	box.add_child(_make_label("일시정지", 34, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	pause_summary = _make_label("", 19, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(pause_summary)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	box.add_child(gap)
	pause_resume_btn = UiKit.make_button("계속하기 (Esc)", true, 21, Vector2(320, 52))
	pause_resume_btn.name = "PauseResume"
	pause_resume_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pause_resume_btn.pressed.connect(close)
	box.add_child(pause_resume_btn)
	UiKit.add_pulse(pause_resume_btn)
	var info_row := HBoxContainer.new()
	info_row.alignment = BoxContainer.ALIGNMENT_CENTER
	info_row.add_theme_constant_override("separation", 12)
	box.add_child(info_row)
	var rules_btn := UiKit.make_button("규칙 요약", false, 18, Vector2(154, 44))
	rules_btn.name = "PauseRulesButton"
	rules_btn.pressed.connect(func() -> void: info_requested.emit("rules"))
	info_row.add_child(rules_btn)
	var deck_btn := UiKit.make_button("현재 덱 보기", false, 18, Vector2(154, 44))
	deck_btn.name = "PauseDeckButton"
	deck_btn.pressed.connect(func() -> void: info_requested.emit("deck"))
	info_row.add_child(deck_btn)
	var retry_btn := UiKit.make_button("이 층 다시 도전", false, 18, Vector2(320, 44))
	retry_btn.name = "PauseRetry"
	retry_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	retry_btn.pressed.connect(func() -> void: retry_requested.emit())
	box.add_child(retry_btn)
	var settings_btn := UiKit.make_button("설정", false, 18, Vector2(320, 44))
	settings_btn.name = "PauseSettings"
	settings_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settings_btn.pressed.connect(func() -> void: settings_requested.emit())
	box.add_child(settings_btn)
	var title_btn := UiKit.make_button("타이틀로", false, 18, Vector2(320, 44))
	title_btn.name = "PauseTitle"
	title_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_btn.pressed.connect(func() -> void: title_requested.emit())
	box.add_child(title_btn)
	Feel.wire_buttons(box)

	# 규칙 요약·현재 덱 보기 정보 패널 (일시정지 위에 겹쳐 열림)
	pause_info_layer = Control.new()
	pause_info_layer.name = "PauseInfoLayer"
	pause_info_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_info_layer.visible = false
	pause_info_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_layer.add_child(pause_info_layer)
	var dim2 := ColorRect.new()
	dim2.color = Color(0.03, 0.04, 0.10, 0.74)
	dim2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim2.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_info_layer.add_child(dim2)
	var info_card := PanelContainer.new()
	info_card.name = "PauseInfoCard"
	info_card.anchor_left = 0.5
	info_card.anchor_right = 0.5
	info_card.anchor_top = 0.5
	info_card.anchor_bottom = 0.5
	info_card.offset_left = -350.0
	info_card.offset_right = 350.0
	info_card.offset_top = -290.0
	info_card.offset_bottom = 290.0
	info_card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_GOLD, 3, 22, 22))
	pause_info_layer.add_child(info_card)
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 8)
	info_card.add_child(info_box)
	var info_header := HBoxContainer.new()
	info_box.add_child(info_header)
	pause_info_title = _make_label("", 28, COL_GOLD)
	pause_info_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_header.add_child(pause_info_title)
	pause_info_back_btn = UiKit.make_button("← 일시정지로", false, 17, Vector2(150, 40))
	pause_info_back_btn.name = "PauseInfoBack"
	pause_info_back_btn.pressed.connect(hide_info)
	info_header.add_child(pause_info_back_btn)
	info_box.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 420)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info_box.add_child(scroll)
	pause_info_text = RichTextLabel.new()
	pause_info_text.name = "PauseInfoText"
	pause_info_text.bbcode_enabled = true
	pause_info_text.fit_content = true
	pause_info_text.custom_minimum_size = Vector2(640, 400)
	pause_info_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_info_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pause_info_text.add_theme_font_size_override("normal_font_size", 19)
	pause_info_text.add_theme_font_size_override("bold_font_size", 20)
	pause_info_text.add_theme_color_override("default_color", COL_CREAM)
	scroll.add_child(pause_info_text)
	Feel.wire_buttons(info_box)

func is_open() -> bool:
	return pause_layer != null and pause_layer.visible

func is_info_open() -> bool:
	return pause_info_layer != null and pause_info_layer.visible

func reset() -> void:
	if pause_info_layer != null:
		pause_info_layer.visible = false
	if pause_layer != null:
		pause_layer.visible = false

func open(summary_text: String) -> void:
	if is_info_open():
		pause_info_layer.visible = false
	if pause_summary != null:
		pause_summary.text = summary_text
	pause_layer.visible = true
	Feel.sfx(&"panel_open", -6.0)
	if pause_resume_btn != null:
		pause_resume_btn.grab_focus.call_deferred()

func close() -> void:
	if not is_open():
		return
	if pause_info_layer != null:
		pause_info_layer.visible = false
	pause_layer.visible = false
	Feel.sfx(&"panel_close", -6.0)
	closed.emit()

func handle_escape() -> bool:
	if not is_open():
		return false
	if is_info_open():
		hide_info()
	else:
		close()
	return true

func _rules_bbcode() -> String:
	return "[color=#ffcf5c][b]① 완벽 방어[/b][/color]\n방패 합이 적의 공격과 정확히 같으면 균형이 1 줄어요.\n\n[color=#ffcf5c][b]② 과잉 방어 = 흡수[/b][/color]\n방패가 넘치면 초과분이 적에게 흡수되어 [b]다음 공격에 더해져요.[/b]\n\n[color=#ffcf5c][b]③ 방어 실패[/b][/color]\n방패가 모자라면 수정 심장이 1 줄고, 0이 되면 패배해요.\n\n[color=#ffcf5c][b]④ 통분의 지팡이(오라)[/b][/color]\n이번 턴 [b]다음 수호 카드 1장에만[/b] 배수가 적용돼요.\n\n[color=#ffcf5c][b]⑤ 힌트 (H)[/b][/color]\n지금 손패와 마력으로 만들 수 있는 조합을 알려 줘요. 이미 방어가 끝났으면 턴을 종료하세요."

func _deck_bbcode(card_db: CardDB) -> String:
	if not has_node("/root/RunState") or card_db == null:
		return "현재 덱 정보를 불러올 수 없어요."
	var deck_ids: Array = RunState.deck
	if deck_ids.is_empty():
		return "덱이 비어 있어요."
	var order: Array[String] = []
	var counts: Dictionary = {}
	var total_cost := 0
	for raw in deck_ids:
		var cid: String = str(raw)
		if not counts.has(cid):
			order.append(cid)
			counts[cid] = 0
		counts[cid] = int(counts[cid]) + 1
		total_cost += int(card_db.get_card(cid).get("cost", 0))
	var out: String = "[color=#ffcf5c][b]현재 덱 %d장[/b][/color] · 평균 비용 %.1f마력\n\n" % [deck_ids.size(), float(total_cost) / float(deck_ids.size())]
	for cid2 in order:
		var card: Dictionary = card_db.get_card(cid2)
		var cname: String = str(card.get("name", cid2))
		out += "· [b]%s[/b] ×%d — %s (%d마력)\n" % [cname, int(counts[cid2]), str(card.get("desc", "")), int(card.get("cost", 0))]
	var lim: int = RunState.hint_limit()
	if lim >= 0:
		out += "\n[color=#9aa0c0]도전 모드 힌트 남은 횟수: %d / %d[/color]" % [maxi(0, int(RunState.hints_remaining)), lim]
	return out

func show_info(kind: String, card_db: CardDB = null) -> void:
	if pause_info_layer == null:
		return
	pause_info_title.text = "규칙 요약" if kind == "rules" else "현재 덱 보기"
	pause_info_text.text = _rules_bbcode() if kind == "rules" else _deck_bbcode(card_db)
	pause_info_text.scroll_to_line(0)
	pause_info_layer.visible = true
	Feel.sfx(&"panel_open", -8.0)
	if pause_info_back_btn != null:
		pause_info_back_btn.grab_focus.call_deferred()

func hide_info() -> void:
	if pause_info_layer != null:
		pause_info_layer.visible = false
	if pause_info_back_btn != null and is_open():
		pause_resume_btn.grab_focus.call_deferred()
