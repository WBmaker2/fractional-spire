class_name EnemyView
extends Control
## 적 3종 코드 벡터 + 의도 말풍선 + 균형 아이콘 (Phase 4 Step 4.6)
## 슬라임(둥둥·찌그러짐) · 골렘(수정 회전·흔들림) · 탑지기(각성 시 색·실루엣·마법진 변화)
## 균형 감소 시 파편·흔들림, 격파 시 무너짐.

const FONT_PATH := "res://assets/fonts/NotoSansKR-Regular.ttf"
const COL_CREAM := Color("fff4d6")
const COL_INK := Color("2a2340")
const COL_GOLD := Color("ffcf5c")
const COL_MINT := Color("7ef0c0")
const COL_ROSE := Color("ff7a9c")
const COL_MUTED := Color("9aa0c0")

var enemy: Dictionary = {}
var enemy_id: String = ""
var enemy_name: String = ""
var balance: int = 0
var balance_max: int = 0
var intent_text: String = ""
var intent_sub: String = ""
var awakened: bool = false

var _font: Font
var _t: float = 0.0
var _recoil_t: float = 0.0
var _recoil_max: float = 0.5
var _flash_t: float = 0.0
var _awaken_t: float = 0.0
var _defeat_t: float = -1.0
var _lost_t: float = 0.0
var _lost_from_balance: int = 0
var _lost_count: int = 0
var _prev_balance: int = -1
var _was_awakened: bool = false
var _appear_t: float = 1.0
var _blink_t: float = 2.0
var _blinking: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font == null:
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font
	set_process(true)
	_blink_t = 1.7 + randf() * 1.8
	if has_node("/root/SettingsData") and not SettingsData.changed.is_connected(_on_settings_changed):
		SettingsData.changed.connect(_on_settings_changed)

func _on_settings_changed() -> void:
	queue_redraw()

func _is_reduced() -> bool:
	return bool(SettingsData.reduced_motion) if has_node("/root/SettingsData") else false

func _process(delta: float) -> void:
	if _is_reduced():
		return
	_t += delta
	_recoil_t = maxf(0.0, _recoil_t - delta)
	_flash_t = maxf(0.0, _flash_t - delta)
	_awaken_t = maxf(0.0, _awaken_t - delta * 0.9)
	_lost_t = maxf(0.0, _lost_t - delta)
	if _defeat_t >= 0.0:
		_defeat_t = minf(1.0, _defeat_t + delta * 1.4)
	_appear_t = minf(1.0, _appear_t + delta * 2.8)
	_blink_t -= delta
	if _blink_t <= 0.0:
		_blinking = not _blinking
		_blink_t = 0.11 if _blinking else 1.8 + randf() * 2.2
	queue_redraw()

func setup(enemy_data: Dictionary, p_balance: int, intent_base: Dictionary, absorbed_applied: Dictionary, intent_total: Dictionary, p_awakened: bool) -> void:
	var new_id: String = str(enemy_data.get("id", ""))
	if new_id != enemy_id:
		enemy_id = new_id
		_prev_balance = p_balance
		_was_awakened = p_awakened
		_lost_t = 0.0
		_recoil_t = 0.0
		_flash_t = 0.0
		_defeat_t = -1.0
		_awaken_t = 0.0
		_appear_t = 0.0
	else:
		if _prev_balance >= 0 and p_balance < _prev_balance:
			_lost_t = 0.6
			_lost_from_balance = _prev_balance
			_lost_count = _prev_balance - p_balance
			_recoil_t = 0.55
			_recoil_max = 0.55
			_flash_t = 0.3
		if p_awakened and not _was_awakened:
			_awaken_t = 1.0
			_recoil_t = 0.6
			_recoil_max = 0.6
		_prev_balance = p_balance
		_was_awakened = p_awakened
	enemy = enemy_data.duplicate(true)
	enemy_id = new_id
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

## 판정 반응: perfect → 크게 흔들·번쩍, over → 작게, defeat → 무너짐
func react(result: String) -> void:
	if result == "perfect":
		_recoil_t = 0.55
		_recoil_max = 0.55
		_flash_t = 0.32
	elif result == "over":
		_recoil_t = 0.22
		_recoil_max = 0.22
	elif result == "defeat":
		_defeat_t = 0.0
		_flash_t = 0.35

func _font_res() -> Font:
	if _font != null:
		return _font
	var res: Resource = load(FONT_PATH)
	if res is Font:
		_font = res as Font
	if _font != null:
		return _font
	return ThemeDB.fallback_font

func _ellipse(rx: float, ry: float, n: int = 40) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n):
		var a: float = float(i) * TAU / float(n)
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	return pts

func _diamond(center: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([center + Vector2(0, -r), center + Vector2(r * 0.75, 0), center + Vector2(0, r), center + Vector2(-r * 0.75, 0)])

func _draw_diamond(center: Vector2, r: float, color: Color, filled: bool) -> void:
	var pts := _diamond(center, r)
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
	var reduced: bool = false
	if has_node("/root/SettingsData"):
		reduced = bool(get_node("/root/SettingsData").get("reduced_motion"))

	# ── 균형 아이콘 (머리 위) ◆◆ + 잃은 균형 파편 ──
	var diam_y: float = 24.0
	var spacing: float = 30.0
	var start_x: float = cx - spacing * float(balance_max - 1) * 0.5
	for i in range(balance_max):
		var filled: bool = i < balance
		var pos := Vector2(start_x + spacing * float(i), diam_y)
		# 남은 균형은 은은하게 맥동
		if filled and not reduced:
			var pulse_r: float = 11.0 + 1.5 * sin(_t * 3.0 + float(i) * 0.8)
			draw_circle(pos, pulse_r + 5.0, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.12))
			_draw_diamond(pos, pulse_r, COL_GOLD, true)
		else:
			_draw_diamond(pos, 11.0, COL_GOLD if filled else COL_MUTED, filled)
	if _lost_t > 0.0 and not reduced:
		var prog: float = 1.0 - _lost_t / 0.6
		for k in range(_lost_count):
			var src_i: int = maxi(0, _lost_from_balance - 1 - k)
			var src := Vector2(start_x + spacing * float(src_i), diam_y)
			for p in range(5):
				var ang: float = -PI * 0.5 + float(p - 2) * 0.55 + float(k) * 0.3
				var d: float = 16.0 + 66.0 * prog + float(p) * 5.0
				var pp: Vector2 = src + Vector2(cos(ang), sin(ang)) * d + Vector2(0, 70.0 * prog * prog)
				var sz: float = 6.5 * (1.0 - prog * 0.7)
				draw_colored_polygon(_diamond(pp, sz), Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 1.0 - prog))

	# ── 적 몸통 ──
	var recoil_k: float = 0.0
	if _recoil_t > 0.0:
		recoil_k = _recoil_t / maxf(0.05, _recoil_max)
	var shake_x: float = 0.0
	var shake_y: float = 0.0
	if not reduced and recoil_k > 0.0:
		shake_x = sin(_t * 62.0) * 10.0 * recoil_k
		shake_y = cos(_t * 74.0) * 4.0 * recoil_k
	var flash: float = clampf(_flash_t / 0.32, 0.0, 1.0) * 0.5
	var df: float = clampf(_defeat_t, 0.0, 1.0) if _defeat_t >= 0.0 else 0.0
	var ap: float = _appear_t
	var appear_scale: float = 0.55 + 0.45 * ap if not reduced else 1.0
	var alpha: float = clampf(ap, 0.0, 1.0) * (1.0 - 0.55 * df)
	var body_center := Vector2(cx + shake_x, 142.0 + shake_y + df * 26.0)
	var body_scale: float = appear_scale * (1.0 - 0.18 * df)

	# 등장/각성/격파 링
	if not reduced:
		if _awaken_t > 0.0:
			var ak: float = 1.0 - _awaken_t
			draw_arc(body_center, 70.0 + ak * 130.0, 0.0, TAU, 64, Color(COL_ROSE.r, COL_ROSE.g, COL_ROSE.b, _awaken_t * 0.8), 7.0 * _awaken_t + 1.0, true)
			draw_arc(body_center, 50.0 + ak * 190.0, 0.0, TAU, 64, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, _awaken_t * 0.6), 5.0 * _awaken_t + 1.0, true)
		if _appear_t < 1.0:
			draw_arc(body_center, 80.0 + (1.0 - ap) * 60.0, 0.0, TAU, 48, Color(COL_MINT.r, COL_MINT.g, COL_MINT.b, ap * 0.5), 3.0, true)

	# 몸통 좌표계: 로컬 (0,0) = 몸통 중심, body_scale 배율
	var parent_xf := Transform2D(Vector2(body_scale, 0.0), Vector2(0.0, body_scale), body_center)
	draw_set_transform_matrix(parent_xf)
	match enemy_id:
		"slime":
			_draw_slime(recoil_k, flash, alpha, reduced)
		"golem":
			_draw_golem(parent_xf, recoil_k, flash, alpha, reduced)
		"warden":
			_draw_warden(parent_xf, recoil_k, flash, alpha, reduced, df)
		_:
			draw_circle(Vector2.ZERO, 62.0, Color(0.5, 0.55, 0.85, alpha).lightened(flash))
	draw_set_transform_matrix(Transform2D.IDENTITY)

	# ── 이름 ──
	draw_string(font, Vector2(0, 246.0), enemy_name, HORIZONTAL_ALIGNMENT_CENTER, w, 22, COL_CREAM)
	if awakened:
		draw_string(font, Vector2(0, 268.0), "각성 — 분모가 다른 대분수 공격!", HORIZONTAL_ALIGNMENT_CENTER, w, 15, COL_GOLD)

	# ── 의도 말풍선 (오른쪽) ──
	if not intent_text.is_empty():
		var bw: float = 224.0
		var bh: float = 96.0 if intent_sub.is_empty() else 118.0
		var bx: float = w - bw - 6.0
		var by: float = 44.0
		var border_col: Color = COL_ROSE if awakened else COL_GOLD
		var bubble := StyleBoxFlat.new()
		bubble.bg_color = COL_CREAM
		bubble.set_corner_radius_all(18)
		bubble.border_color = border_col
		bubble.set_border_width_all(3)
		# 말풍선 꼬리 (적 쪽)
		var tip_base: float = by + bh * 0.40
		var tip := PackedVector2Array([
			Vector2(bx + 2.0, tip_base), Vector2(bx - 24.0, tip_base + 20.0), Vector2(bx + 2.0, tip_base + 30.0),
		])
		draw_colored_polygon(tip, COL_CREAM)
		draw_style_box(bubble, Rect2(bx, by, bw, bh))
		draw_string(font, Vector2(bx, by + 34.0), "적 의도", HORIZONTAL_ALIGNMENT_CENTER, bw, 14, Color("6f6a8a"))
		draw_string(font, Vector2(bx, by + 72.0), intent_text, HORIZONTAL_ALIGNMENT_CENTER, bw, 26, COL_INK)
		if not intent_sub.is_empty():
			draw_string(font, Vector2(bx, by + 103.0), intent_sub, HORIZONTAL_ALIGNMENT_CENTER, bw, 15, Color("8a3d58"))

func _eyes_xy(recoil_k: float, left: Vector2, right: Vector2, radius: float, alpha: float, reduced: bool) -> void:
	# 쓰러짐(df)은 호출부에서 전달하지 않고 여기서는 recoil만 반영
	var r: float = radius * (1.0 + 0.18 * recoil_k)
	for side in [0, 1]:
		var c: Vector2 = left if side == 0 else right
		if _blinking and not reduced and _defeat_t < 0.0 and recoil_k < 0.2:
			draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), COL_INK, 4.0, true)
		else:
			draw_circle(c, r, Color(1.0, 0.97, 0.9, alpha))
			draw_circle(c + Vector2(sin(_t * 0.9) * 2.0, 2.0), r * 0.46, Color(COL_INK.r, COL_INK.g, COL_INK.b, alpha))

func _draw_slime(recoil_k: float, flash: float, alpha: float, reduced: bool) -> void:
	var bounce: float = 0.0
	var squash: float = 1.0
	if not reduced:
		bounce = sin(_t * 2.5) * 6.0
		squash = 1.0 + 0.06 * sin(_t *2.5 + 0.7) + 0.14 * recoil_k * sin(_t * 40.0)
	var rx: float = 72.0 / squash
	var ry: float = 62.0 * squash
	var base := Color("4fbf86").lightened(flash)
	var dark := Color("2f8f63").lightened(flash)
	var light := Color("8ee6b4").lightened(flash)
	var cy: float = bounce
	# 그림자
	draw_colored_polygon(_shifted(_ellipse(56.0, 12.0, 28), Vector2(0, 64.0)), Color(0.03, 0.04, 0.12, 0.28 * alpha))
	# 몸통 (둥근 젤리)
	draw_colored_polygon(_shifted(_ellipse(rx, ry, 44), Vector2(0, cy)), Color(dark.r, dark.g, dark.b, alpha))
	draw_colored_polygon(_shifted(_ellipse(rx * 0.94, ry * 0.90, 44), Vector2(0, cy - 3.0)), Color(base.r, base.g, base.b, alpha))
	# 하이라이트
	draw_colored_polygon(_shifted(_ellipse(rx * 0.42, ry * 0.22, 24), Vector2(-rx * 0.34, cy - ry * 0.42)), Color(light.r, light.g, light.b, 0.65 * alpha))
	# 볼
	draw_circle(Vector2(-44, cy + 12), 9.0, Color(1.0, 0.55, 0.62, 0.4 * alpha))
	draw_circle(Vector2(44, cy + 12), 9.0, Color(1.0, 0.55, 0.62, 0.4 * alpha))
	# 눈
	_eyes_xy(recoil_k, Vector2(-24, cy - 8), Vector2(24, cy - 8), 12.5, alpha, reduced)
	# 입
	if _defeat_t >= 0.0 or recoil_k > 0.4:
		draw_arc(Vector2(0, cy + 30), 13.0, PI + 0.25, TAU - 0.25, 14, Color(COL_INK.r, COL_INK.g, COL_INK.b, alpha), 3.5, true)
	else:
		draw_arc(Vector2(0, cy + 14), 15.0, 0.18 * PI, 0.82 * PI, 16, Color(COL_INK.r, COL_INK.g, COL_INK.b, alpha), 3.5, true)
	# 반짝이는 방울 2개
	if not reduced:
		var d1: Vector2 = Vector2(-64, -36 + sin(_t * 2.0) * 6.0)
		var d2: Vector2 = Vector2(68, -28 + cos(_t * 1.7) * 5.0)
		draw_circle(d1, 5.0, Color(0.62, 0.93, 0.76, 0.8 * alpha))
		draw_circle(d2, 3.6, Color(0.62, 0.93, 0.76, 0.7 * alpha))

func _shifted(pts: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + offset)
	return out

func _draw_golem(parent_xf: Transform2D, recoil_k: float, flash: float, alpha: float, reduced: bool) -> void:
	var sway: float = 0.0
	var rot: float = 0.0
	if not reduced:
		sway = sin(_t * 1.5) * 2.5
		rot = sin(_t * 34.0) * 0.035 * recoil_k
	draw_set_transform_matrix(parent_xf * Transform2D(rot, Vector2(0.0, sway * 0.4)))
	var rock := Color("46618f").lightened(flash)
	var rock_dark := Color("2c3f66").lightened(flash)
	var facet := Color("7a9bd8").lightened(flash)
	var glow_col: Color = Color("9fe8ff")
	var core_pulse: float = 0.7 + 0.3 * sin(_t * 3.0) + 0.3 * recoil_k

	# 그림자
	draw_colored_polygon(_shifted(_ellipse(62.0, 14.0, 28), Vector2(0, 76)), Color(0.03, 0.04, 0.12, 0.3 * alpha))
	# 어깨 바위
	draw_colored_polygon(PackedVector2Array([Vector2(-96, 22), Vector2(-66, -2), Vector2(-48, 22), Vector2(-62, 54), Vector2(-92, 48)]), Color(rock_dark.r, rock_dark.g, rock_dark.b, alpha))
	draw_colored_polygon(PackedVector2Array([Vector2(96, 22), Vector2(66, -2), Vector2(48, 22), Vector2(62, 54), Vector2(92, 48)]), Color(rock_dark.r, rock_dark.g, rock_dark.b, alpha))
	# 몸통
	draw_colored_polygon(PackedVector2Array([Vector2(-58, 78), Vector2(-70, 8), Vector2(-42, -50), Vector2(42, -50), Vector2(70, 8), Vector2(58, 78)]), Color(rock_dark.r, rock_dark.g, rock_dark.b, alpha))
	draw_colored_polygon(PackedVector2Array([Vector2(-42, -46), Vector2(0, -58), Vector2(42, -46), Vector2(30, 18), Vector2(0, 42), Vector2(-30, 18)]), Color(rock.r, rock.g, rock.b, alpha))
	draw_colored_polygon(PackedVector2Array([Vector2(-42, -46), Vector2(0, -58), Vector2(-6, -8), Vector2(-30, 18)]), Color(facet.r, facet.g, facet.b, alpha))
	# 균열선
	draw_polyline(PackedVector2Array([Vector2(30, 18), Vector2(48, 30), Vector2(44, 56)]), Color(0.12, 0.17, 0.32, 0.8 * alpha), 2.5, true)
	draw_polyline(PackedVector2Array([Vector2(-30, 18), Vector2(-46, 34)]), Color(0.12, 0.17, 0.32, 0.8 * alpha), 2.5, true)
	# 가슴 수정 코어
	draw_circle(Vector2(0, 14), 26.0, Color(glow_col.r, glow_col.g, glow_col.b, 0.20 * core_pulse * alpha))
	draw_colored_polygon(_diamond(Vector2(0, 14), 16.0), Color(glow_col.r, glow_col.g, glow_col.b, alpha))
	draw_colored_polygon(_diamond(Vector2(0, 14), 8.0), Color(1, 1, 1, 0.75 * alpha))
	# 머리 (수정 머리)
	draw_colored_polygon(PackedVector2Array([Vector2(-26, -96), Vector2(0, -122), Vector2(26, -96), Vector2(17, -58), Vector2(-17, -58)]), Color(rock_dark.r, rock_dark.g, rock_dark.b, alpha))
	draw_colored_polygon(PackedVector2Array([Vector2(-26, -96), Vector2(0, -122), Vector2(0, -64), Vector2(-17, -58)]), Color(facet.r, facet.g, facet.b, alpha))
	# 눈 (빛나는 수정 눈)
	if _defeat_t >= 0.0:
		draw_line(Vector2(-17, -92), Vector2(-5, -80), Color(0.08, 0.1, 0.22, alpha), 4.0, true)
		draw_line(Vector2(-5, -92), Vector2(-17, -80), Color(0.08, 0.1, 0.22, alpha), 4.0, true)
		draw_line(Vector2(5, -92), Vector2(17, -80), Color(0.08, 0.1, 0.22, alpha), 4.0, true)
		draw_line(Vector2(17, -92), Vector2(5, -80), Color(0.08, 0.1, 0.22, alpha), 4.0, true)
	else:
		for side in [-1.0, 1.0]:
			var ec := Vector2(side * 10.0, -86.0)
			draw_circle(ec, 7.5, Color(glow_col.r, glow_col.g, glow_col.b, 0.9 * alpha))
			draw_circle(ec, 3.4, Color(1, 1, 1, 0.9 * alpha))
	# 떠다니는 수정 파편 (궤도 회전)
	var count := 5
	var phase: float = 0.0 if reduced else _t * 0.55
	for i in range(count):
		var ang: float = phase + float(i) * TAU / float(count)
		var depth: float = sin(ang)
		var px: float = cos(ang) * 112.0
		var py: float = 6.0 + depth * 26.0 - 10.0
		var size: float = 10.0 + 5.0 * (0.5 + 0.5 * depth)
		draw_colored_polygon(_diamond(Vector2(px, py), size), Color(0.62, 0.84, 1.0, (0.55 + 0.35 * (0.5 + 0.5 * depth)) * alpha))
	draw_set_transform_matrix(parent_xf)

func _draw_warden(parent_xf: Transform2D, recoil_k: float, flash: float, alpha: float, reduced: bool, df: float) -> void:
	var hover: float = 0.0
	if not reduced:
		hover = sin(_t * 1.8) * 4.0
	var wob: float = 0.0
	if not reduced and recoil_k > 0.0:
		wob = sin(_t * 30.0) * 0.03 * recoil_k
	# 탑지기는 키가 커서(왕관 포함) 화면 위로 잘리지 않게 아래로 살짝 내려 그린다
	var s_warden: float = 0.9
	var warden_local := Transform2D(wob, Vector2(0.0, 34.0 + hover * 0.3)) * Transform2D(Vector2(s_warden, 0.0), Vector2(0.0, s_warden), Vector2.ZERO)
	draw_set_transform_matrix(parent_xf * warden_local)
	var main_col: Color = Color("9b7be8") if not awakened else Color("ff8fa8")
	var dark_col: Color = Color("2e2557") if not awakened else Color("47203f")
	var mid_col: Color = Color("3d3175") if not awakened else Color("6a2f58")
	var trim_col: Color = COL_GOLD if not awakened else Color("ffd27a")
	main_col = main_col.lightened(flash)
	trim_col = trim_col.lightened(flash * 0.5)
	var eye_col: Color = COL_GOLD if not awakened else Color("ffe08a")

	# 바닥 마법진 (각성하면 두 겹·더 밝게)
	var ring_alpha: float = (0.30 if not awakened else 0.55) * alpha
	draw_colored_polygon(_shifted(_ellipse(84.0 if not awakened else 96.0, 18.0, 36), Vector2(0, 86)), Color(eye_col.r, eye_col.g, eye_col.b, 0.07 + 0.08 * (1.0 if awakened else 0.0)))
	_draw_dashed_ellipse(Vector2(0, 86), 86.0 if not awakened else 98.0, 17.0, eye_col, ring_alpha, reduced, 1.0)
	if awakened:
		_draw_dashed_ellipse(Vector2(0, 86), 64.0, 12.0, COL_ROSE, ring_alpha * 0.8, reduced, -1.4)

	# 망토/로브
	draw_colored_polygon(PackedVector2Array([Vector2(-46, -18), Vector2(46, -18), Vector2(88, 84), Vector2(44, 94), Vector2(0, 86), Vector2(-44, 94), Vector2(-88, 84)]), Color(dark_col.r, dark_col.g, dark_col.b, alpha))
	draw_colored_polygon(PackedVector2Array([Vector2(-22, -18), Vector2(22, -18), Vector2(34, 86), Vector2(-34, 86)]), Color(mid_col.r, mid_col.g, mid_col.b, alpha))
	# 어깨 수정 spikes
	draw_colored_polygon(PackedVector2Array([Vector2(-62, -4), Vector2(-92, -26), Vector2(-74, 6), Vector2(-48, 16)]), Color(main_col.r, main_col.g, main_col.b, 0.9 * alpha))
	draw_colored_polygon(PackedVector2Array([Vector2(62, -4), Vector2(92, -26), Vector2(74, 6), Vector2(48, 16)]), Color(main_col.r, main_col.g, main_col.b, 0.9 * alpha))
	# 가슴 수정
	var core_col: Color = COL_MINT if not awakened else COL_ROSE.lerp(COL_GOLD, 0.4)
	var core_pulse: float = 0.75 + 0.25 * sin(_t * 3.0)
	draw_circle(Vector2(0, 26), 24.0, Color(core_col.r, core_col.g, core_col.b, 0.18 * core_pulse * alpha))
	draw_colored_polygon(_diamond(Vector2(0, 26), 15.0), Color(core_col.r, core_col.g, core_col.b, alpha))
	draw_colored_polygon(_diamond(Vector2(0, 26), 7.0), Color(1, 1, 1, 0.7 * alpha))
	# 로브 금색 장식선
	draw_line(Vector2(-34, 84), Vector2(34, 84), Color(trim_col.r, trim_col.g, trim_col.b, 0.8 * alpha), 4.0, true)

	# 두건 + 얼굴
	draw_colored_polygon(PackedVector2Array([Vector2(-44, -40), Vector2(-36, -86), Vector2(0, -108), Vector2(36, -86), Vector2(44, -40), Vector2(30, -16), Vector2(-30, -16)]), Color(dark_col.r, dark_col.g, dark_col.b, alpha))
	draw_colored_polygon(PackedVector2Array([Vector2(-34, -42), Vector2(-28, -80), Vector2(0, -98), Vector2(0, -20), Vector2(-26, -20)]), Color(mid_col.r, mid_col.g, mid_col.b, 0.85 * alpha))
	draw_colored_polygon(_shifted(_ellipse(23.0, 19.0, 28), Vector2(0, -52)), Color(0.06, 0.05, 0.16, alpha))
	# 눈 (빛나는 눈)
	if df > 0.2:
		draw_line(Vector2(-14, -58), Vector2(-4, -48), Color(eye_col.r, eye_col.g, eye_col.b, alpha), 3.5, true)
		draw_line(Vector2(-4, -58), Vector2(-14, -48), Color(eye_col.r, eye_col.g, eye_col.b, alpha), 3.5, true)
		draw_line(Vector2(4, -58), Vector2(14, -48), Color(eye_col.r, eye_col.g, eye_col.b, alpha), 3.5, true)
		draw_line(Vector2(14, -58), Vector2(4, -48), Color(eye_col.r, eye_col.g, eye_col.b, alpha), 3.5, true)
	else:
		for side in [-1.0, 1.0]:
			var ec := Vector2(side * 9.5, -53.0)
			draw_circle(ec, 7.0, Color(eye_col.r, eye_col.g, eye_col.b, 0.28 * alpha))
			draw_colored_polygon(_diamond(ec, 5.6), Color(eye_col.r, eye_col.g, eye_col.b, alpha))

	# 수정 왕관 (각성하면 더 크고 화려하게)
	var crown_scale: float = 1.0 if not awakened else 1.16
	var crown_y: float = -90.0
	var crown_col: Color = Color(trim_col.r, trim_col.g, trim_col.b, alpha)
	var spikes: Array = [[-34.0, 12.0], [-18.0, 18.0], [0.0, 25.0], [18.0, 18.0], [34.0, 12.0]]
	for sp in spikes:
		var sx: float = float(sp[0])
		var sr: float = float(sp[1]) * crown_scale
		var base_c := Vector2(sx, crown_y)
		draw_colored_polygon(PackedVector2Array([
			base_c + Vector2(-8, 4), base_c + Vector2(0, -sr * 1.9), base_c + Vector2(8, 4),
		]), crown_col)
		if awakened:
			draw_circle(base_c + Vector2(0, -sr), 7.0, Color(COL_ROSE.r, COL_ROSE.g, COL_ROSE.b, 0.35 * alpha))
	# 왕관 띠
	draw_line(Vector2(-40, crown_y + 2), Vector2(40, crown_y + 2), crown_col, 8.0, true)

	# 각성 시 떠오르는 수정 파편
	if awakened:
		var cnt := 4
		var phase: float = 0.0 if reduced else _t * 0.7
		for i in range(cnt):
			var ang: float = phase + float(i) * TAU / float(cnt)
			var p := Vector2(cos(ang) * 96.0, -30.0 + sin(ang) * 22.0)
			draw_colored_polygon(_diamond(p, 9.0), Color(COL_ROSE.r, COL_ROSE.g, COL_ROSE.b, 0.75 * alpha))
	draw_set_transform_matrix(parent_xf)

func _draw_dashed_ellipse(center: Vector2, rx: float, ry: float, color: Color, alpha: float, reduced: bool, dir_sign: float) -> void:
	var dashes := 14
	var phase: float = 0.0 if reduced else _t * 0.5 * dir_sign
	for i in range(dashes):
		var a0: float = phase + float(i) * TAU / float(dashes)
		var a1: float = a0 + TAU / float(dashes) * 0.55
		var p0 := center + Vector2(cos(a0) * rx, sin(a0) * ry)
		var p1 := center + Vector2(cos(a1) * rx, sin(a1) * ry)
		draw_line(p0, p1, Color(color.r, color.g, color.b, alpha), 2.5, true)
