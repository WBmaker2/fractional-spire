class_name CardView
extends Control
## 분수 카드 1장 그리기 (Phase 2 그레이박스 → Phase 4에서 코드 벡터 마감)
## 크림 프레임 · 왼쪽 위 비용 원 · 가운데 세로형 분수 · 이름 · 효과 설명

signal pressed(view: CardView)

const FONT_PATH := "res://assets/fonts/NotoSansKR-Regular.ttf"
const COL_BG := Color("fff4d6")
const COL_BG_DIM := Color("cfc5a8")
const COL_INK := Color("2a2340")
const COL_GOLD := Color("ffcf5c")
const COL_MINT := Color("7ef0c0")
const COL_MUTED := Color("6f6a8a")
const COL_DANGER := Color("e05252")
const DEN_COLORS := {
	2: Color("3f8ee8"),
	3: Color("2fa864"),
	4: Color("e05555"),
	6: Color("8a63e8"),
}
const RARITY_LABELS := {
	"starter": "",
	"common": "일반",
	"uncommon": "고급",
	"rare": "희귀",
}
const RARITY_COLORS := {
	"starter": Color("9aa0c0"),
	"common": Color("7f86aa"),
	"uncommon": Color("3f8ee8"),
	"rare": Color("d99a1f"),
}

var card: Dictionary = {}
var hand_index: int = -1
var playable: bool = true
var selected: bool = false
var hinted: bool = false
var _font: Font
var _hovered: bool = false
var _hover_tween: Tween
var _hint_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _font == null:
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	if not resized.is_connected(_update_pivot):
		resized.connect(_update_pivot)
	if has_node("/root/SettingsData") and not SettingsData.changed.is_connected(_on_settings_changed):
		SettingsData.changed.connect(_on_settings_changed)
	_update_pivot.call_deferred()

func _on_settings_changed() -> void:
	queue_redraw()

func _update_pivot() -> void:
	pivot_offset = size * 0.5

func _process(delta: float) -> void:
	if selected or hinted:
		if _reduced_motion():
			return
		_hint_t += delta
		queue_redraw()

func _reduced_motion() -> bool:
	if has_node("/root/SettingsData"):
		return bool(get_node("/root/SettingsData").get("reduced_motion"))
	return false

func setup(card_data: Dictionary, index: int, is_playable: bool = true) -> void:
	card = card_data.duplicate(true)
	hand_index = index
	playable = is_playable
	queue_redraw()

func set_state(p_selected: bool, p_hinted: bool) -> void:
	selected = p_selected
	hinted = p_hinted
	set_process(p_selected or p_hinted)
	queue_redraw()

func set_hovered(value: bool) -> void:
	if _hovered == value:
		return
	_hovered = value
	queue_redraw()

func _on_mouse_entered() -> void:
	set_hovered(true)
	if not playable:
		return
	z_index = 5
	if _reduced_motion():
		return
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	_update_pivot()
	_hover_tween = create_tween()
	_hover_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "scale", Vector2(1.07, 1.07), 0.14)

func _on_mouse_exited() -> void:
	set_hovered(false)
	z_index = 0
	if _reduced_motion():
		return
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	_hover_tween = create_tween()
	_hover_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "scale", Vector2.ONE, 0.12)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			pressed.emit(self)
			accept_event()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			pressed.emit(self)
			accept_event()

func _font_res() -> Font:
	if _font != null:
		return _font
	var res: Resource = load(FONT_PATH)
	if res is Font:
		_font = res as Font
	if _font != null:
		return _font
	return ThemeDB.fallback_font

func _accent_color() -> Color:
	var kind: String = str(card.get("kind", ""))
	if kind == "shield":
		var den: int = int(card.get("den", 1))
		if DEN_COLORS.has(den):
			return DEN_COLORS[den]
		return COL_GOLD
	if kind == "aura":
		return COL_GOLD
	return COL_MINT

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 1.0 or h <= 1.0 or card.is_empty():
		return
	var font: Font = _font_res()
	var accent: Color = _accent_color()
	var radius: int = int(round(w * 0.085))
	var hc: bool = bool(SettingsData.high_contrast) if has_node("/root/SettingsData") else false
	if hc:
		accent = accent.darkened(0.22)
	var col_bg: Color = Color.WHITE if hc else COL_BG
	var col_bg_dim: Color = Color("e2e2e2") if hc else COL_BG_DIM
	var col_ink: Color = Color.BLACK if hc else COL_INK
	var col_gold: Color = Color("ffd400") if hc else COL_GOLD
	var col_muted: Color = Color("101018") if hc else COL_MUTED
	var col_danger: Color = Color("c40000") if hc else COL_DANGER

	# 힌트·선택 금빛 펄스 (카드 뒤 은은한 금빛 후광)
	if hinted or selected:
		var pulse: float = 1.0
		if not _reduced_motion():
			pulse = 0.55 + 0.45 * (0.5 + 0.5 * sin(_hint_t * 5.2))
		var glow := StyleBoxFlat.new()
		glow.bg_color = Color(0, 0, 0, 0)
		glow.border_color = Color(col_gold.r, col_gold.g, col_gold.b, (0.95 if hinted else 0.65) * pulse)
		glow.set_border_width_all(6 if hc else 5)
		glow.set_corner_radius_all(radius + 5)
		draw_style_box(glow, Rect2(Vector2(-5, -5), Vector2(w + 10.0, h - 4.0 + 10.0)))
		if hinted:
			draw_rect(Rect2(-2, -2, w + 4.0, h), Color(col_gold.r, col_gold.g, col_gold.b, 0.12 * pulse))

	# 카드 본체 (아래쪽 그림자 포함)
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0.03, 0.03, 0.08, 0.45 if playable else 0.25)
	shadow.set_corner_radius_all(radius)
	draw_style_box(shadow, Rect2(Vector2(0, 5), size))

	var body := StyleBoxFlat.new()
	body.bg_color = col_bg if playable else col_bg_dim
	body.set_corner_radius_all(radius)
	var border_color: Color = accent
	var border_width: int = maxi(2, int(round(w * 0.028))) + (1 if hc else 0)
	if hinted:
		border_color = col_gold
		border_width = maxi(4, int(round(w * 0.05)))
	elif selected:
		border_color = col_gold
		border_width = maxi(4, int(round(w * 0.042)))
	elif _hovered and playable:
		border_color = accent.lightened(0.25)
		border_width = maxi(3, int(round(w * 0.036)))
	body.border_color = border_color
	body.set_border_width_all(border_width)
	draw_style_box(body, Rect2(Vector2.ZERO, Vector2(w, h - 4.0)))
	# 안쪽 얇은 장식선
	var inner := StyleBoxFlat.new()
	inner.bg_color = Color(0, 0, 0, 0)
	inner.border_color = Color(accent.r, accent.g, accent.b, 0.30)
	inner.set_border_width_all(1)
	inner.set_corner_radius_all(maxi(2, radius - 5))
	draw_style_box(inner, Rect2(Vector2(5, 5), Vector2(w - 10.0, h - 14.0)))

	# 희귀도 배지 (오른쪽 위)
	var rarity: String = str(card.get("rarity", "common"))
	var rarity_color: Color = RARITY_COLORS.get(rarity, Color("7f86aa"))
	var badge_text: String = str(RARITY_LABELS.get(rarity, ""))
	var badge_font: int = maxi(9, int(round(w * 0.062)))
	var bh: float = float(badge_font) + 7.0
	var bw: float = 0.0
	var badge_x: float = w
	if not badge_text.is_empty():
		bw = font.get_string_size(badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_font).x + 12.0
		badge_x = w - bw - 6.0
		var badge_rect := StyleBoxFlat.new()
		badge_rect.bg_color = rarity_color
		badge_rect.set_corner_radius_all(int(bh * 0.5))
		draw_style_box(badge_rect, Rect2(badge_x, 6.0, bw, bh))
		draw_string(font, Vector2(badge_x, 6.0 + bh * 0.5 + float(badge_font) * 0.36), badge_text, HORIZONTAL_ALIGNMENT_CENTER, bw, badge_font, Color("fff9ea"))

	# 비용 원 (왼쪽 위)
	var cost_r: float = maxf(13.0, w * 0.105)
	var cost_c := Vector2(cost_r + 5.0, cost_r + 5.0)
	draw_circle(cost_c + Vector2(0, 2), cost_r + 1.5, Color(0.05, 0.04, 0.12, 0.35))
	draw_circle(cost_c, cost_r, col_ink if playable else Color("5d5878"))
	draw_arc(cost_c, cost_r - 1.5, 0.0, TAU, 28, col_gold if playable else Color("8d87a8"), 2.0, true)
	var cost: int = int(card.get("cost", 0))
	var cost_font: int = int(round(cost_r * 1.15))
	var cost_str: String = str(cost)
	var cost_size: Vector2 = font.get_string_size(cost_str, HORIZONTAL_ALIGNMENT_LEFT, -1, cost_font)
	var cost_col: Color = col_gold if playable else col_danger
	draw_string(font, cost_c + Vector2(-cost_size.x * 0.5, cost_size.y * 0.32), cost_str, HORIZONTAL_ALIGNMENT_LEFT, -1, cost_font, cost_col)

	# 종류 배지 (위 가운데 — 비용 원과 희귀도 배지 사이) + 작은 아이콘
	var kind: String = str(card.get("kind", "shield"))
	var kind_label: String = "수호" if kind == "shield" else ("오라" if kind == "aura" else "드로우")
	var kind_font: int = maxi(10, int(round(w * 0.076)))
	var type_x: float = w * 0.225 + 4.0
	var type_w: float = (badge_x - 6.0) - type_x
	if badge_text.is_empty():
		type_w = w * 0.50
	var type_y: float = 6.0 + bh * 0.5 + float(kind_font) * 0.36
	var kind_col: Color = accent.darkened(0.34 if hc else 0.15)
	var label_w: float = font.get_string_size(kind_label, HORIZONTAL_ALIGNMENT_LEFT, -1, kind_font).x
	var icon_r: float = clampf(w * 0.034, 4.5, 6.5)
	var total_w: float = icon_r * 2.0 + 3.0 + label_w
	var start_x: float = type_x + maxf(0.0, (type_w - total_w) * 0.5)
	_draw_kind_icon(kind, Vector2(start_x + icon_r, 6.0 + bh * 0.5), icon_r, kind_col, col_bg)
	draw_string(font, Vector2(start_x + icon_r * 2.0 + 3.0, type_y), kind_label, HORIZONTAL_ALIGNMENT_LEFT, -1, kind_font, kind_col)

	# 가운데 값
	var cx: float = w * 0.5
	if kind == "shield":
		var num: int = int(card.get("num", 0))
		var den: int = int(card.get("den", 1))
		var frac_font: int = int(round(w * 0.245))
		if den == 1:
			var whole_str: String = str(num)
			var ws: Vector2 = font.get_string_size(whole_str, HORIZONTAL_ALIGNMENT_LEFT, -1, frac_font + 6)
			draw_string(font, Vector2(cx - ws.x * 0.5, h * 0.455), whole_str, HORIZONTAL_ALIGNMENT_LEFT, -1, frac_font + 6, col_ink)
		else:
			var num_str: String = str(num)
			var den_str: String = str(den)
			var ns: Vector2 = font.get_string_size(num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, frac_font)
			var ds: Vector2 = font.get_string_size(den_str, HORIZONTAL_ALIGNMENT_LEFT, -1, frac_font)
			draw_string(font, Vector2(cx - ns.x * 0.5, h * 0.385), num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, frac_font, col_ink)
			var line_w: float = maxf(ns.x, ds.x) + w * 0.10
			draw_line(Vector2(cx - line_w * 0.5, h * 0.415), Vector2(cx + line_w * 0.5, h * 0.415), accent, maxf(2.5, w * 0.022), true)
			draw_string(font, Vector2(cx - ds.x * 0.5, h * 0.555), den_str, HORIZONTAL_ALIGNMENT_LEFT, -1, frac_font, col_ink)
			# 값에 맞는 작은 룬 마름모 (분수선 양옆)
			var rune_r: float = maxf(3.6, w * 0.032)
			for side in [-1.0, 1.0]:
				var rc: Vector2 = Vector2(cx + side * (line_w * 0.5 + rune_r + 5.0), h * 0.415)
				draw_colored_polygon(PackedVector2Array([
					rc + Vector2(0, -rune_r), rc + Vector2(rune_r * 0.8, 0), rc + Vector2(0, rune_r), rc + Vector2(-rune_r * 0.8, 0),
				]), accent)
		# 가분수면 대분수 힌트 (예: 5/4 → 1과 1/4)
		if num > den:
			var mixed: String = Frac.to_text(num, den)
			var mixed_font: int = maxi(11, int(round(w * 0.08)))
			draw_string(font, Vector2(0, h * 0.625), mixed, HORIZONTAL_ALIGNMENT_CENTER, w, mixed_font, accent.darkened(0.2))
	elif kind == "aura":
		var mult: int = int(card.get("next_shield_multiplier", 2))
		var mult_str: String = "×%d" % mult
		var mf: int = int(round(w * 0.30))
		var ms: Vector2 = font.get_string_size(mult_str, HORIZONTAL_ALIGNMENT_LEFT, -1, mf)
		draw_string(font, Vector2(cx - ms.x * 0.5, h * 0.49), mult_str, HORIZONTAL_ALIGNMENT_LEFT, -1, mf, col_ink)
		draw_string(font, Vector2(0, h * 0.60), "다음 수호 카드", HORIZONTAL_ALIGNMENT_CENTER, w, maxi(11, int(round(w * 0.078))), col_muted)
	else:
		var draw_str: String = "+%d" % int(card.get("draw", 1))
		var df: int = int(round(w * 0.30))
		var dsz: Vector2 = font.get_string_size(draw_str, HORIZONTAL_ALIGNMENT_LEFT, -1, df)
		draw_string(font, Vector2(cx - dsz.x * 0.5, h * 0.49), draw_str, HORIZONTAL_ALIGNMENT_LEFT, -1, df, col_ink)
		draw_string(font, Vector2(0, h * 0.60), "카드 뽑기", HORIZONTAL_ALIGNMENT_CENTER, w, maxi(11, int(round(w * 0.078))), col_muted)

	# 이름
	var name_text: String = str(card.get("name", ""))
	var name_font: int = clampi(int(round(w * 0.102)), 12, 18)
	var name_width: float = font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_font).x
	if name_width > w - 14.0:
		name_font = maxi(11, int(round(float(name_font) * (w - 14.0) / name_width)))
	draw_string(font, Vector2(4, h * 0.715), name_text, HORIZONTAL_ALIGNMENT_CENTER, w - 8.0, name_font, col_ink)

	# 설명 (줄바꿈) — 최소 12px, 설정 글자 크기 배율 반영
	var desc: String = _short_desc(card)
	var desc_font: int = clampi(int(round(w * 0.082)), 12, 17)
	var text_scale: float = 1.0
	if has_node("/root/SettingsData"):
		text_scale = float(SettingsData.get_text_scale())
	desc_font = clampi(int(round(float(desc_font) * text_scale)), 12, 18)
	var desc_color: Color = col_muted if playable else Color("8b846f")
	draw_multiline_string(font, Vector2(7, h * 0.785), desc, HORIZONTAL_ALIGNMENT_CENTER, w - 14.0, desc_font, 2, desc_color)

func _short_desc(card_data: Dictionary) -> String:
	var kind: String = str(card_data.get("kind", "shield"))
	if kind == "aura":
		return "다음 수호 ×%d" % maxi(2, int(card_data.get("next_shield_multiplier", 2)))
	if kind == "draw":
		return "카드 +%d장" % maxi(1, int(card_data.get("draw", 1)))
	return str(card_data.get("desc", ""))

func _draw_kind_icon(kind: String, center: Vector2, r: float, color: Color, bg_color: Color = COL_BG) -> void:
	match kind:
		"shield":
			var pts := PackedVector2Array([
				center + Vector2(-r * 0.85, -r * 0.9), center + Vector2(r * 0.85, -r * 0.9),
				center + Vector2(r * 0.85, r * 0.08), center + Vector2(0, r * 1.05), center + Vector2(-r * 0.85, r * 0.08),
			])
			draw_colored_polygon(pts, color)
			draw_line(center + Vector2(0, -r * 0.55), center + Vector2(0, r * 0.45), bg_color, maxf(1.0, r * 0.24), true)
		"aura":
			var star := PackedVector2Array()
			for i in range(8):
				var rad: float = r * (1.0 if i % 2 == 0 else 0.42)
				var a: float = -PI / 2.0 + float(i) * TAU / 8.0
				star.append(center + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(star, color)
		_:
			# 드로우: 겹친 카드 두 장
			draw_rect(Rect2(center + Vector2(-r * 0.85, -r * 0.75), Vector2(r * 1.15, r * 1.5)), Color(color.r, color.g, color.b, 0.55))
			draw_rect(Rect2(center + Vector2(-r * 0.25, -r * 0.45), Vector2(r * 1.15, r * 1.5)), color, false, maxf(1.2, r * 0.22))
