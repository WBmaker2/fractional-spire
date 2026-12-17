class_name BattleDialogue
extends Control
## 전투 대화 레이어 — 층 시작·각성 배너와 소담 말풍선(타자기·블립·다시 보기·클릭 닫기).
## Dialogue Manager(.dialogue)를 우선 사용하고 실패하면 내장 대비 문구를 쓴다.

const COL_PANEL := Color("1c2040")
const COL_PANEL_BORDER := Color("3a4370")
const COL_CREAM := Color("fff4d6")
const COL_INK := Color("2a2340")
const COL_GOLD := Color("ffcf5c")
const COL_MINT := Color("7ef0c0")
const COL_ROSE := Color("ff7a9c")
const DIALOGUE_PATH := "res://dialogues/spire.dialogue"
const HINT_TIP := "궁금하면 힌트(H)를 눌러 봐! 지금 손패로 만들 수 있는 조합을 알려 줄게. 나를 누르면 방금 한 설명을 다시 보여 줄게."
const FALLBACK_LINES := {
	"floor1_start": "공격과 똑같은 합의 방패를 만들면 완벽 방어야!",
	"floor2_start": "1과 1/4은 5/4와 같아. 대분수도 통분하면 정확히 막을 수 있어!",
	"floor3_start": "탑의 마지막 수호자야. 이제 분모가 다른 대분수 공격이 와. 침착하게 맞춰 보자!",
	"first_over": "넘친 방패는 적이 흡수해서 다음 공격에 더해져! 방패 합이 공격과 딱 같아야 완벽 방어야.",
	"boss_awaken": "탑지기가 각성했어! 이제 분모를 6이나 3으로 맞춰 봐!",
	"victory": "탑의 균형을 되찾았어! 멋진 통분이었어!",
	"defeat": "괜찮아. 왜 어긋났는지 확인하고 이 층에 다시 도전해 보자!",
}

var banner: PanelContainer
var banner_title: Label
var banner_line: Label
var speech_panel: PanelContainer
var speech_label: Label
var last_speech_cue: String = ""
var last_speech_text: String = ""
var _banner_tween: Tween
var _speech_tween: Tween
var _speech_type_tween: Tween
var _banner_type_tween: Tween
var _speech_token: int = 0
var _banner_type_token: int = 0
var _dialogue_resource: Resource

func _ready() -> void:
	name = "DialogueLayer"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()

func _panel_style(bg: Color, border: Color, width: int = 3, radius: int = 20, margin: int = 12) -> StyleBoxFlat:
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
	# 소담 말풍선 (오른쪽 위, 소담 위)
	speech_panel = PanelContainer.new()
	speech_panel.name = "SpeechBubble"
	speech_panel.anchor_left = 1.0
	speech_panel.anchor_right = 1.0
	speech_panel.offset_left = -306.0
	speech_panel.offset_right = -12.0
	speech_panel.offset_top = 12.0
	speech_panel.offset_bottom = 142.0
	speech_panel.add_theme_stylebox_override("panel", _panel_style(Color("fff4d6"), COL_GOLD, 3, 18, 12))
	speech_panel.visible = false
	speech_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	speech_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	speech_panel.gui_input.connect(_on_speech_gui_input)
	add_child(speech_panel)
	var speech_box := VBoxContainer.new()
	speech_box.add_theme_constant_override("separation", 2)
	speech_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speech_panel.add_child(speech_box)
	var speech_title := _make_label("소담 · 누르면 닫기", 14, Color("8a6a1f"))
	speech_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speech_box.add_child(speech_title)
	speech_label = _make_label("", 16, COL_INK)
	speech_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech_label.custom_minimum_size = Vector2(258, 0)
	speech_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	speech_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speech_box.add_child(speech_label)

	# 층 시작·각성 배너 (잠깐 나타났다 사라짐)
	banner = PanelContainer.new()
	banner.name = "Banner"
	banner.anchor_left = 0.5
	banner.anchor_right = 0.5
	banner.offset_left = -400.0
	banner.offset_right = 400.0
	banner.offset_top = 128.0
	banner.offset_bottom = 250.0
	banner.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.08, 0.18, 0.95), COL_GOLD, 3, 22, 18))
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.visible = false
	add_child(banner)
	var banner_box := VBoxContainer.new()
	banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_box.add_theme_constant_override("separation", 6)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(banner_box)
	banner_title = _make_label("", 30, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	banner_line = _make_label("", 20, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	banner_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_box.add_child(banner_title)
	banner_box.add_child(banner_line)

func reset_for_battle() -> void:
	hide_all()
	last_speech_cue = ""
	last_speech_text = ""

func hide_all() -> void:
	if _speech_tween != null and _speech_tween.is_valid():
		_speech_tween.kill()
	if _speech_type_tween != null and _speech_type_tween.is_valid():
		_speech_type_tween.kill()
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	if _banner_type_tween != null and _banner_type_tween.is_valid():
		_banner_type_tween.kill()
	_speech_token += 1
	_banner_type_token += 1
	if speech_panel != null:
		speech_panel.visible = false
	if banner != null:
		banner.visible = false

func get_dialogue(cue: String) -> Dictionary:
	if _dialogue_resource == null and ResourceLoader.exists(DIALOGUE_PATH):
		var res: Resource = load(DIALOGUE_PATH) as Resource
		if res != null:
			_dialogue_resource = res
	if _dialogue_resource != null and has_node("/root/DialogueManager"):
		var dm: Node = get_node("/root/DialogueManager")
		var line_obj: Variant = await dm.call("get_next_dialogue_line", _dialogue_resource, cue)
		if line_obj != null and typeof(line_obj) == TYPE_OBJECT:
			var text_v: Variant = (line_obj as Object).get("text")
			var char_v: Variant = (line_obj as Object).get("character")
			var text_s: String = str(text_v).strip_edges() if text_v != null else ""
			if not text_s.is_empty():
				var speaker_s: String = str(char_v).strip_edges() if char_v != null else "소담"
				if speaker_s.is_empty():
					speaker_s = "소담"
				return {"speaker": speaker_s, "text": text_s}
	return {"speaker": "소담", "text": str(FALLBACK_LINES.get(cue, ""))}

func _typewrite_banner(text: String) -> void:
	_banner_type_token += 1
	var token: int = _banner_type_token
	if _banner_type_tween != null and _banner_type_tween.is_valid():
		_banner_type_tween.kill()
	banner_line.text = text
	if SettingsData.reduced_motion:
		banner_line.visible_ratio = 1.0
		return
	banner_line.visible_ratio = 0.0
	var total: float = clampf(float(text.length()) * 0.026, 0.25, 1.5)
	_banner_type_tween = create_tween()
	_banner_type_tween.tween_property(banner_line, "visible_ratio", 1.0, total)
	_play_blips(text, total, token, true)

func _typewrite_speech(text: String) -> void:
	_speech_token += 1
	var token: int = _speech_token
	if _speech_type_tween != null and _speech_type_tween.is_valid():
		_speech_type_tween.kill()
	speech_label.text = text
	if SettingsData.reduced_motion:
		speech_label.visible_ratio = 1.0
		return
	speech_label.visible_ratio = 0.0
	var total: float = clampf(float(text.length()) * 0.03, 0.25, 1.6)
	_speech_type_tween = create_tween()
	_speech_type_tween.tween_property(speech_label, "visible_ratio", 1.0, total)
	_play_blips(text, total, token, false)

func _play_blips(text: String, total: float, token: int, is_banner: bool) -> void:
	var count: int = clampi(text.length() / 3, 3, 12)
	var gap: float = total / float(maxi(1, count))
	for i in range(count):
		await get_tree().create_timer(gap).timeout
		if not is_inside_tree():
			return
		if is_banner and token != _banner_type_token:
			return
		if not is_banner and token != _speech_token:
			return
		Feel.blip(1.12, 0.36)

func show_speech(cue: String, hold: float = 3.4) -> void:
	last_speech_cue = cue
	var line: Dictionary = await get_dialogue(cue)
	if not is_inside_tree():
		return
	var text: String = str(line.get("text", ""))
	if text.is_empty() or speech_panel == null:
		return
	last_speech_text = text
	display_speech(text, hold)

func display_speech(text: String, hold: float = 3.4) -> void:
	if text.is_empty() or speech_panel == null:
		return
	if _speech_tween != null and _speech_tween.is_valid():
		_speech_tween.kill()
	speech_panel.visible = true
	speech_panel.modulate = Color(1, 1, 1, 1)
	_typewrite_speech(text)
	_speech_tween = create_tween()
	_speech_tween.tween_interval(hold)
	_speech_tween.tween_property(speech_panel, "modulate:a", 0.0, 0.4)
	_speech_tween.tween_callback(func() -> void: speech_panel.visible = false)

func replay_last_speech() -> void:
	if last_speech_text.is_empty():
		# 아직 소담 설명을 본 적이 없으면 힌트 사용법을 알려 준다
		display_speech(HINT_TIP, 4.2)
	else:
		display_speech(last_speech_text, 4.6)

## 보상으로 처음 얻은 오라·드로우 카드 설명 (다음 층 첫 턴에 한 번)
func reward_tip_text(card: Dictionary) -> String:
	var cname: String = str(card.get("name", "카드"))
	var kind: String = str(card.get("kind", ""))
	if kind == "aura":
		var mult: int = maxi(2, int(card.get("next_shield_multiplier", 2)))
		return "방금 얻은 '%s'! 이번 턴 다음 수호 카드 1장에만 ×%d로 적용돼. 먼저 내고 가장 큰 수호 카드를 이어서 내 봐." % [cname, mult]
	if kind == "draw":
		var cnt: int = maxi(1, int(card.get("draw", 1)))
		var cost: int = int(card.get("cost", 0))
		if cost <= 0:
			return "방금 얻은 '%s'! 마력을 쓰지 않고 카드를 %d장 더 뽑아. 원하는 조합을 찾을 때 써 봐." % [cname, cnt]
		return "방금 얻은 '%s'! 마력 %d로 카드를 %d장 더 뽑아. 원하는 조합을 찾을 때 써 봐." % [cname, cost, cnt]
	return ""

func show_reward_tip(card: Dictionary) -> void:
	var text: String = reward_tip_text(card)
	if text.is_empty():
		return
	last_speech_cue = "reward_tip:" + str(card.get("id", ""))
	last_speech_text = text
	display_speech(text, 5.4)

func dismiss_speech() -> void:
	if _speech_tween != null and _speech_tween.is_valid():
		_speech_tween.kill()
	_speech_token += 1
	if speech_panel != null:
		speech_panel.visible = false

func _on_speech_gui_input(event: InputEvent) -> void:
	var dismiss: bool = false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		dismiss = mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed
	elif event is InputEventScreenTouch:
		dismiss = (event as InputEventScreenTouch).pressed
	if not dismiss:
		return
	dismiss_speech()
	if speech_panel != null:
		speech_panel.accept_event()

func show_awaken_banner(enemy: Dictionary) -> void:
	var dline: Dictionary = await get_dialogue("boss_awaken")
	if not is_inside_tree():
		return
	var text: String = str(dline.get("text", ""))
	if text.is_empty():
		text = str(enemy.get("awaken_line", ""))
	show_banner("탑지기 각성!", "소담: " + text, COL_ROSE, 2.8)

func show_floor_banner(floor_num: int, floor_def: Dictionary, enemy: Dictionary) -> void:
	var title_text: String = str(floor_def.get("name", "%d층" % floor_num))
	var line: Dictionary = await get_dialogue("floor%d_start" % floor_num)
	if not is_inside_tree():
		return
	var text: String = str(line.get("text", ""))
	if text.is_empty():
		text = str(floor_def.get("rule", ""))
		if text.is_empty():
			text = str(enemy.get("intro", ""))
	var speaker: String = str(line.get("speaker", "소담"))
	show_banner(title_text, "%s: %s" % [speaker, text], COL_GOLD, 2.7)

func show_banner(title_text: String, line_text: String, color: Color, hold: float = 1.6) -> void:
	if banner == null:
		return
	banner_title.text = title_text
	banner_title.add_theme_color_override("font_color", color)
	banner.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.08, 0.18, 0.95), color, 3, 22, 18))
	banner.visible = true
	banner.modulate = Color(1, 1, 1, 1)
	_typewrite_banner(line_text)
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_interval(hold)
	_banner_tween.tween_property(banner, "modulate:a", 0.0, 0.45)
	_banner_tween.tween_callback(func() -> void: banner.visible = false)
