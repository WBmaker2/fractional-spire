class_name EnemyView
extends Control
## 적 1명 그리기 (그레이박스 + 의도 말풍선 + 균형 아이콘)
## Phase 4에서 슬라임·골렘·탑지기 코드 벡터와 각성 연출로 확장한다.

const FONT_PATH := "res://assets/fonts/NotoSansKR-Regular.ttf"
const COL_CREAM := Color("fff4d6")
const COL_INK := Color("2a2340")
const COL_GOLD := Color("ffcf5c")
const COL_MINT := Color("7ef0c0")
const COL_ROSE := Color("ff7a9c")
const COL_MUTED := Color("9aa0c0")
const ENEMY_COLORS := {
	"slime": Color("4fbf86"),
	"golem": Color("6f9be8"),
	"warden": Color("9b7be8"),
}

var enemy: Dictionary = {}
var enemy_id: String = ""
var enemy_name: String = ""
var balance: int = 0
var balance_max: int = 0
var intent_text: String = ""
var intent_sub: String = ""
var awakened: bool = false
var _font: Font
var _time: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font == null:
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font
	set_process(true)

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func setup(enemy_data: Dictionary, p_balance: int, intent_base: Dictionary, absorbed_applied: Dictionary, intent_total: Dictionary, p_awakened: bool) -> void:
	enemy = enemy_data.duplicate(true)
	enemy_id = str(enemy.get("id", ""))
	enemy_name = str(enemy.get("name", ""))
	balance = p_balance
	balance_max = int(enemy.get("balance_max", 1))
	awakened = p_awakened
	if intent_total.is_empty():
		intent_text = ""
		intent_sub = ""
	else:
		intent_text = EnemyDB.intent_display(intent_total)
		if not Frac.eq_f(absorbed_applied, Frac.zero()):
			intent_sub = "기본 %s + 흡수 %s" % [Frac.text_f(intent_base), Frac.text_f(absorbed_applied)]
		else:
			intent_sub = ""
	queue_redraw()

func _font_res() -> Font:
	if _font != null:
		return _font
	var res: Resource = load(FONT_PATH)
	if res is Font:
		_font = res as Font
	if _font != null:
		return _font
	return ThemeDB.fallback_font

func _draw_diamond(center: Vector2, r: float, color: Color, filled: bool) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0, -r), center + Vector2(r * 0.78, 0),
		center + Vector2(0, r), center + Vector2(-r * 0.78, 0),
	])
	if filled:
		draw_colored_polygon(pts, color)
	else:
		draw_colored_polygon(pts, Color(0.10, 0.11, 0.24, 0.85))
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, color.darkened(0.35), 2.0, true)

func _draw() -> void:
	if enemy.is_empty():
		return
	var w: float = size.x
	var h: float = size.y
	var font: Font = _font_res()
	var cx: float = w * 0.5

	# 균형 아이콘 (머리 위) ◆◆
	var diam_y: float = 26.0
	var spacing: float = 30.0
	var start_x: float = cx - spacing * float(balance_max - 1) * 0.5
	for i in range(balance_max):
		var filled: bool = i < balance
		_draw_diamond(Vector2(start_x + spacing * float(i), diam_y), 11.0, COL_GOLD if filled else COL_MUTED, filled)

	# 적 몸통 (그레이박스 원 + 표정)
	var bob: float = sin(_time * 2.2) * 4.0
	var body_c := Vector2(cx, 142.0 + bob)
	var body_r: float = 64.0
	var base_col: Color = ENEMY_COLORS.get(enemy_id, Color("8a8fd6"))
	if awakened:
		base_col = COL_ROSE.lerp(COL_GOLD, 0.35 + 0.25 * sin(_time * 3.0))
	# 각성/일반 오라 링
	var ring_col: Color = (COL_GOLD if not awakened else COL_ROSE)
	draw_arc(body_c, body_r + 12.0, 0.0, TAU, 48, Color(ring_col.r, ring_col.g, ring_col.b, 0.28 + 0.10 * sin(_time * 2.5)), 4.0, true)
	draw_circle(body_c + Vector2(0, 6), body_r, Color(0.04, 0.05, 0.12, 0.45))
	draw_circle(body_c, body_r, base_col.darkened(0.18))
	draw_circle(body_c + Vector2(0, -4), body_r * 0.92, base_col)

	# 적 종류별 장식 (간단한 실루엣 차이)
	if enemy_id == "golem":
		var crystal := PackedVector2Array([
			body_c + Vector2(0, -body_r - 22), body_c + Vector2(16, -body_r - 2),
			body_c + Vector2(0, body_r * 0.25), body_c + Vector2(-16, -body_r - 2),
		])
		draw_colored_polygon(crystal, Color("cfe2ff"))
	elif enemy_id == "warden":
		var crown := PackedVector2Array([
			body_c + Vector2(-34, -body_r + 4), body_c + Vector2(-22, -body_r - 26),
			body_c + Vector2(-6, -body_r - 6), body_c + Vector2(8, -body_r - 30),
			body_c + Vector2(22, -body_r - 6), body_c + Vector2(34, -body_r + 4),
		])
		draw_colored_polygon(crown, COL_GOLD if not awakened else COL_ROSE.lightened(0.15))
	elif enemy_id == "slime":
		# 슬라임은 살짝 찌그러진 느낌의 하이라이트
		draw_circle(body_c + Vector2(-22, -26), 13.0, Color(1, 1, 1, 0.22))

	# 표정 (눈 + 입)
	var eye_y: float = body_c.y - 12.0
	var look_x: float = clampf(sin(_time * 0.9) * 3.0, -3.0, 3.0)
	for side in [-1.0, 1.0]:
		var eye_c := Vector2(body_c.x + side * 22.0, eye_y)
		draw_circle(eye_c, 12.0, Color("fff9ea"))
		draw_circle(eye_c + Vector2(look_x, 2.0), 5.5, COL_INK)
	# 입: 균형이 적으면 찡그림, 평소엔 미소
	var mouth_y: float = body_c.y + 22.0
	if balance <= 1:
		draw_arc(Vector2(body_c.x, mouth_y + 10.0), 14.0, PI * 1.15, PI * 1.85, 16, COL_INK, 3.5, true)
	elif awakened:
		draw_arc(Vector2(body_c.x, mouth_y - 6.0), 12.0, 0.15 * PI, 0.85 * PI, 16, COL_INK, 3.5, true)
	else:
		draw_arc(Vector2(body_c.x, mouth_y - 5.0), 15.0, 0.18 * PI, 0.82 * PI, 16, COL_INK, 3.5, true)

	# 적 이름
	draw_string(font, Vector2(0, 242.0), enemy_name, HORIZONTAL_ALIGNMENT_CENTER, w, 22, COL_CREAM)
	if awakened:
		draw_string(font, Vector2(0, 264.0), "각성 — 분모가 다른 대분수 공격!", HORIZONTAL_ALIGNMENT_CENTER, w, 15, COL_GOLD)

	# 의도 말풍선 (오른쪽)
	if not intent_text.is_empty():
		var bw: float = 214.0
		var bh: float = 92.0 if intent_sub.is_empty() else 112.0
		var bx: float = w - bw - 8.0
		var by: float = 48.0
		var bubble := StyleBoxFlat.new()
		bubble.bg_color = COL_CREAM
		bubble.set_corner_radius_all(18)
		bubble.border_color = COL_ROSE if awakened else COL_GOLD
		bubble.set_border_width_all(3)
		# 말풍선 꼬리 (적 쪽)
		var tip := PackedVector2Array([
			Vector2(bx + 2.0, by + bh * 0.42), Vector2(bx - 22.0, by + bh * 0.58), Vector2(bx + 2.0, by + bh * 0.66),
		])
		draw_colored_polygon(tip, COL_CREAM)
		draw_style_box(bubble, Rect2(bx, by, bw, bh))
		draw_string(font, Vector2(bx, by + 36.0), "적 의도", HORIZONTAL_ALIGNMENT_CENTER, bw, 14, COL_MUTED.darkened(0.3))
		draw_string(font, Vector2(bx, by + 72.0), intent_text, HORIZONTAL_ALIGNMENT_CENTER, bw, 25, COL_INK)
		if not intent_sub.is_empty():
			draw_string(font, Vector2(bx, by + 99.0), intent_sub, HORIZONTAL_ALIGNMENT_CENTER, bw, 14, Color("8a3d58"))
