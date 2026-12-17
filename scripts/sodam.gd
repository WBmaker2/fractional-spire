class_name Sodam
extends Control
## 소담 — 견습 마법사 마스코트 (코드 벡터, Phase 4 Step 4.5)
## 뾰족 모자 · 지팡이 · 망토. 상태: idle · think · cast · cheer · worry
## 움직임 줄이기면 둥둥·점프·기울임·떨림 같은 장식 모션을 끈다.
## 클릭하면 clicked 시그널을 보낸다(전투에서 마지막 설명 다시 보기).

signal clicked

const SKIN := Color("ffe3c2")
const SKIN_SHADE := Color("f2c9a0")
const HAIR := Color("3d3266")
const HAT_MAIN := Color("6d4fc4")
const HAT_DARK := Color("523a9c")
const HAT_LIGHT := Color("8a6ee0")
const ROBE := Color("5b4b9a")
const ROBE_DARK := Color("473a7e")
const CAPE := Color("3c3268")
const GOLD := Color("ffcf5c")
const MINT := Color("7ef0c0")
const INK := Color("2a2340")
const CHEEK := Color(1.0, 0.55, 0.62, 0.55)
const STAFF := Color("8b5e3c")
const STAFF_DARK := Color("6a452b")

var state: String = "idle"
var base_state: String = "idle"
var _t: float = 0.0
var _state_t: float = 0.0
var _react_left: float = 0.0
var _blink_t: float = 2.0
var _blinking: bool = false
var _cast_flash: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(190, 240)
	set_process(true)
	_blink_t = 1.8 + randf() * 1.6

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			clicked.emit()
			accept_event()
	elif event is InputEventScreenTouch:
		if (event as InputEventScreenTouch).pressed:
			clicked.emit()
			accept_event()

## 기본 상태 설정 (idle / think / worry)
func set_base_state(new_base: String) -> void:
	base_state = new_base
	if _react_left <= 0.0:
		_set_state_now(new_base)

## 순간 반응 (cast / cheer / worry 등) — duration 뒤 base_state로 돌아감
func react(new_state: String, duration: float = 0.8) -> void:
	_react_left = duration
	_set_state_now(new_state)
	if new_state == "cast":
		_cast_flash = 1.0

func set_state(new_state: String) -> void:
	set_base_state(new_state)

func _set_state_now(new_state: String) -> void:
	if state == new_state:
		return
	state = new_state
	_state_t = 0.0
	queue_redraw()

func _is_reduced() -> bool:
	return bool(SettingsData.reduced_motion) if has_node("/root/SettingsData") else false

func _process(delta: float) -> void:
	var reduced: bool = _is_reduced()
	if not reduced:
		_t += delta
		_blink_t -= delta
		if _blink_t <= 0.0:
			_blinking = not _blinking
			_blink_t = 0.11 if _blinking else 1.8 + randf() * 2.4
	_state_t += delta
	_cast_flash = maxf(0.0, _cast_flash - delta * 2.4)
	if _react_left > 0.0:
		_react_left -= delta
		if _react_left <= 0.0:
			_set_state_now(base_state)
	# 움직임 줄이기에서는 매 프레임 다시 그리지 않고 상태가 바뀔 때만 그린다
	if not reduced:
		queue_redraw()

func _star_at(pos: Vector2, radius: float, inner: float = 0.42, points: int = 8) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(points * 2):
		var a := -PI / 2.0 + float(i) * TAU / float(points * 2)
		var r := radius if i % 2 == 0 else radius * inner
		pts.append(pos + Vector2(cos(a), sin(a)) * r)
	return pts

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var reduced: bool = false
	if has_node("/root/SettingsData"):
		reduced = bool(get_node("/root/SettingsData").get("reduced_motion"))
	var s: float = minf(w / 200.0, h / 250.0)
	if s <= 0.05:
		return

	var bob := 0.0
	var jump := 0.0
	var tilt := 0.0
	var tremble := 0.0
	if not reduced:
		bob = sin(_t * 2.2) * 4.0
		if state == "cheer":
			var p: float = clampf(_state_t / 0.55, 0.0, 1.0)
			jump = -sin(p * PI) * 30.0
			tilt = sin(_t * 7.0) * 0.03
		elif state == "think":
			tilt = sin(_t * 2.0) * 0.05 + 0.05
		elif state == "worry":
			tremble = sin(_t * 26.0) * 1.8
			tilt = sin(_t * 1.6) * 0.025
		elif state == "cast":
			jump = -minf(1.0, _state_t / 0.12) * 8.0

	var origin := Vector2(w * 0.5 + tremble, h * 0.60 + bob + jump)
	# 발밑 그림자
	draw_circle(Vector2(w * 0.5, h * 0.60 + 84.0 * s), 44.0 * s, Color(0.03, 0.04, 0.12, 0.35))

	draw_set_transform(origin, tilt, Vector2(s, s))

	# ── 망토 (뒤) ──
	var cape := PackedVector2Array([
		Vector2(-30, -16), Vector2(30, -16), Vector2(74, 66), Vector2(46, 78), Vector2(18, 70), Vector2(-22, 78), Vector2(-64, 62),
	])
	draw_colored_polygon(cape, CAPE)
	draw_polyline(PackedVector2Array([Vector2(-30, -16), Vector2(-64, 62), Vector2(-22, 78), Vector2(10, 68)]), Color(0.16, 0.13, 0.34, 0.8), 2.5, true)

	# ── 지팡이 (오른손) ──
	var staff_up: float = 1.0
	var staff_dx: float = 0.0
	if state == "cast":
		staff_up = 1.0
		staff_dx = 8.0
	elif state == "worry":
		staff_dx = -10.0
		staff_up = 0.88
	elif state == "think":
		staff_dx = 2.0
	var staff_top := Vector2(64.0 + staff_dx, -88.0 - (10.0 if state == "cast" else 0.0))
	var staff_bottom := Vector2(54.0 + staff_dx, 80.0)
	draw_line(staff_bottom, staff_top, STAFF_DARK, 8.0, true)
	draw_line(staff_bottom, staff_top, STAFF, 5.0, true)

	# ── 로브 (몸통) ──
	var robe := PackedVector2Array([
		Vector2(-30, -8), Vector2(30, -8), Vector2(50, 78), Vector2(-50, 78),
	])
	draw_colored_polygon(robe, ROBE)
	draw_colored_polygon(PackedVector2Array([Vector2(6, -8), Vector2(30, -8), Vector2(50, 78), Vector2(16, 78)]), ROBE_DARK)
	# 로브 단추·금색 테두리
	draw_line(Vector2(-50, 76), Vector2(50, 76), GOLD, 5.0, true)
	draw_circle(Vector2(0, 18), 5.0, GOLD)
	draw_circle(Vector2(0, 40), 5.0, GOLD)
	draw_circle(Vector2(0, 62), 5.0, GOLD)

	# ── 왼팔 ──
	if state == "cheer":
		draw_line(Vector2(-28, 4), Vector2(-58, -34), ROBE_DARK, 11.0, true)
		draw_circle(Vector2(-60, -38), 9.0, SKIN)
	elif state == "think":
		draw_line(Vector2(-26, 8), Vector2(-20, 44), ROBE_DARK, 10.0, true)
		draw_line(Vector2(-20, 44), Vector2(-4, -20), ROBE_DARK, 9.0, true)
		draw_circle(Vector2(-2, -26), 9.0, SKIN)
	elif state == "worry":
		draw_line(Vector2(-28, 6), Vector2(-44, 34), ROBE_DARK, 10.0, true)
		draw_circle(Vector2(-46, 38), 9.0, SKIN)
	else:
		draw_line(Vector2(-28, 6), Vector2(-44, 42), ROBE_DARK, 10.0, true)
		draw_circle(Vector2(-46, 46), 9.0, SKIN)

	# ── 오른팔 (지팡이 잡기) ──
	var hand_pos := staff_top.lerp(staff_bottom, 0.42)
	if state == "cast":
		hand_pos = staff_top.lerp(staff_bottom, 0.34)
	draw_line(Vector2(28, 4), hand_pos, ROBE_DARK, 11.0, true)
	draw_circle(hand_pos, 9.5, SKIN)

	# ── 지팡이 끝 수정 별 ──
	var star_c := staff_top + Vector2(0, -10)
	var glow: float = 0.35 + 0.10 * sin(_t * 3.0)
	var star_scale: float = 1.0 + (0.35 * _cast_flash) + (0.15 if state == "cheer" else 0.0)
	if not reduced:
		star_scale += 0.05 * sin(_t * 5.0)
	if state == "think" and not reduced:
		star_scale += 0.10 * (0.5 + 0.5 * sin(_t * 6.0))
	draw_circle(star_c, 26.0 * star_scale, Color(GOLD.r, GOLD.g, GOLD.b, 0.14 + 0.25 * _cast_flash))
	draw_colored_polygon(_star_at(star_c, 16.0 * star_scale, 0.44, 5), GOLD)
	draw_colored_polygon(_star_at(star_c, 7.5 * star_scale, 0.44, 5), Color("fff6d8"))
	if state == "cast" and _cast_flash > 0.05:
		for i in range(6):
			var a: float = float(i) * TAU / 6.0 + _t * 2.0
			var r: float = 26.0 + (1.0 - _cast_flash) * 26.0
			draw_colored_polygon(_star_at(star_c + Vector2(cos(a), sin(a)) * r, 5.0 * _cast_flash, 0.42, 4), MINT if i % 2 == 0 else GOLD)

	# ── 머리 ──
	var head_c := Vector2(0, -44)
	draw_circle(head_c + Vector2(0, 2), 30.0, SKIN_SHADE)
	draw_circle(head_c, 29.5, SKIN)
	# 앞머리
	draw_colored_polygon(PackedVector2Array([
		head_c + Vector2(-29, -8), head_c + Vector2(-24, -24), head_c + Vector2(-5, -30),
		head_c + Vector2(12, -28), head_c + Vector2(28, -12), head_c + Vector2(24, -2),
		head_c + Vector2(12, -14), head_c + Vector2(2, -6), head_c + Vector2(-10, -16),
	]), HAIR)
	# 볼
	draw_circle(head_c + Vector2(-18, 10), 6.5, CHEEK)
	draw_circle(head_c + Vector2(18, 10), 6.5, CHEEK)

	# 눈
	var eye_y := head_c.y + 0.0
	var look := Vector2.ZERO
	if state == "think":
		look = Vector2(2.5, -2.5)
	elif state == "worry":
		look = Vector2(0.0, 2.5)
	elif state == "cast":
		look = Vector2(3.0, -1.0)
	if _blinking and not reduced and state != "cheer":
		draw_line(Vector2(-16, eye_y), Vector2(-6, eye_y), INK, 3.5, true)
		draw_line(Vector2(7, eye_y), Vector2(17, eye_y), INK, 3.5, true)
	elif state == "cheer":
		draw_arc(Vector2(-11, eye_y + 2), 6.0, PI + 0.15, TAU - 0.15, 14, INK, 4.0, true)
		draw_arc(Vector2(12, eye_y + 2), 6.0, PI + 0.15, TAU - 0.15, 14, INK, 4.0, true)
	else:
		draw_circle(Vector2(-11, eye_y) + look, 5.6, INK)
		draw_circle(Vector2(12, eye_y) + look, 5.6, INK)
		draw_circle(Vector2(-12.5, eye_y - 2.0) + look, 1.9, Color.WHITE)
		draw_circle(Vector2(10.5, eye_y - 2.0) + look, 1.9, Color.WHITE)
		if state == "worry":
			draw_line(Vector2(-20, eye_y - 13), Vector2(-5, eye_y - 8), INK, 3.2, true)
			draw_line(Vector2(21, eye_y - 13), Vector2(6, eye_y - 8), INK, 3.2, true)
		elif state == "think":
			draw_line(Vector2(-19, eye_y - 12), Vector2(-6, eye_y - 15), INK, 3.0, true)
			draw_line(Vector2(6, eye_y - 14), Vector2(19, eye_y - 11), INK, 3.0, true)

	# 입
	if state == "cheer":
		draw_circle(Vector2(0.5, head_c.y + 16), 8.0, INK)
		draw_circle(Vector2(0.5, head_c.y + 19), 4.5, Color("ff8b9a"))
	elif state == "worry":
		draw_arc(Vector2(0.5, head_c.y + 22), 8.0, PI + 0.25, TAU - 0.25, 14, INK, 3.4, true)
	elif state == "think":
		draw_line(Vector2(-4, head_c.y + 16), Vector2(6, head_c.y + 13), INK, 3.4, true)
	elif state == "cast":
		draw_circle(Vector2(0.5, head_c.y + 15), 5.0, INK)
	else:
		draw_arc(Vector2(0.5, head_c.y + 10), 8.5, 0.2, PI - 0.2, 14, INK, 3.4, true)

	# ── 뾰족 모자 ──
	var tip_sway := 0.0
	if not reduced:
		tip_sway = sin(_t * 2.6) * 5.0
	var hat_base_y := head_c.y - 20.0
	# 챙
	var brim := PackedVector2Array([
		Vector2(-52, hat_base_y + 2), Vector2(-24, hat_base_y - 10), Vector2(24, hat_base_y - 10), Vector2(52, hat_base_y + 2),
		Vector2(28, hat_base_y + 10), Vector2(-28, hat_base_y + 10),
	])
	draw_colored_polygon(brim, HAT_DARK)
	# 원뿔 (끝이 살짝 꺾임)
	var cone := PackedVector2Array([
		Vector2(-31, hat_base_y - 4), Vector2(-12, hat_base_y - 62), Vector2(10 + tip_sway, hat_base_y - 104),
		Vector2(26 + tip_sway * 0.6, hat_base_y - 72), Vector2(31, hat_base_y - 4), Vector2(0, hat_base_y + 2),
	])
	draw_colored_polygon(cone, HAT_MAIN)
	draw_colored_polygon(PackedVector2Array([
		Vector2(8, hat_base_y - 4), Vector2(26 + tip_sway * 0.6, hat_base_y - 72), Vector2(10 + tip_sway, hat_base_y - 104),
		Vector2(26 + tip_sway * 0.6, hat_base_y - 72), Vector2(31, hat_base_y - 4),
	]), HAT_DARK)
	# 모자 금색 띠
	draw_line(Vector2(-30, hat_base_y - 8), Vector2(30, hat_base_y - 8), GOLD, 6.0, true)
	# 모자 별 장식
	draw_colored_polygon(_star_at(Vector2(2, hat_base_y - 36), 9.0, 0.44, 5), MINT)
	# 모자 끝 별
	draw_colored_polygon(_star_at(Vector2(10 + tip_sway, hat_base_y - 108), 7.0, 0.42, 4), GOLD)

	# ── 상태 장식 (머리 위) ──
	if state == "think":
		var tw: float = 1.0 if reduced else 0.75 + 0.25 * sin(_t * 4.0)
		draw_colored_polygon(_star_at(Vector2(58, -150), 10.0 * tw, 0.4, 4), MINT)
		draw_colored_polygon(_star_at(Vector2(42, -128), 5.0 * tw, 0.4, 4), GOLD)
	elif state == "worry":
		# 식은땀
		var drop := Vector2(head_c.x + 36, head_c.y - 12 + (0.0 if reduced else sin(_t * 3.0) * 3.0))
		draw_colored_polygon(PackedVector2Array([
			drop + Vector2(0, -9), drop + Vector2(5.5, 2), drop + Vector2(0, 7), drop + Vector2(-5.5, 2),
		]), Color("8fd3ff"))
		draw_circle(drop + Vector2(-1.5, 1.5), 1.8, Color(1, 1, 1, 0.7))
	elif state == "cheer":
		var chev: float = _t * 2.0
		draw_colored_polygon(_star_at(Vector2(-58, -110 + sin(chev) * 4.0), 9.0, 0.42, 4), GOLD)
		draw_colored_polygon(_star_at(Vector2(48, -120 + cos(chev) * 4.0), 8.0, 0.42, 4), MINT)
		draw_colored_polygon(_star_at(Vector2(0, -148), 7.0, 0.42, 4), Color("fff4d6"))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
