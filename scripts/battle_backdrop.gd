class_name BattleBackdrop
extends Control
## 밤의 균형의 탑 내부 배경 (코드 드로잉): 별이 보이는 아치 창 · 먼 탑 · 떠 있는 수정 · 룬 바닥
## 층과 보스 각성에 따라 색이 바뀐다.

const COL_GOLD := Color("ffcf5c")
const COL_MINT := Color("7ef0c0")
const COL_ROSE := Color("ff7a9c")

var floor_num: int = 1
var awakened: bool = false
var _t: float = 0.0
var _stars: Array = []
var _motes: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261217
	for i in range(54):
		_stars.append({
			"nx": rng.randf_range(0.0, 1.0),
			"ny": rng.randf_range(0.0, 1.0),
			"r": rng.randf_range(1.0, 2.6),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.7, 2.0),
		})
	for i in range(14):
		_motes.append({
			"x": rng.randf_range(0.06, 0.94),
			"y": rng.randf_range(0.16, 0.72),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.4, 1.1),
			"size": rng.randf_range(1.6, 3.2),
		})
	set_process(true)
	if has_node("/root/SettingsData") and not SettingsData.changed.is_connected(_on_settings_changed):
		SettingsData.changed.connect(_on_settings_changed)

func _on_settings_changed() -> void:
	queue_redraw()

func _is_reduced() -> bool:
	return bool(SettingsData.reduced_motion) if has_node("/root/SettingsData") else false

func apply_theme(p_floor: int, p_awakened: bool) -> void:
	if floor_num == p_floor and awakened == p_awakened:
		return
	floor_num = p_floor
	awakened = p_awakened
	queue_redraw()

func _process(delta: float) -> void:
	if _is_reduced():
		return
	_t += delta
	queue_redraw()

func _arch_points(cx: float, top_y: float, radius: float, bottom_y: float, steps: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cy: float = top_y + radius
	pts.append(Vector2(cx - radius, bottom_y))
	for i in range(steps + 1):
		var a: float = PI + float(i) * PI / float(steps)
		pts.append(Vector2(cx + cos(a) * radius, cy + sin(a) * radius))
	pts.append(Vector2(cx + radius, bottom_y))
	return pts

func _draw() -> void:
	var w: float = maxf(size.x, 1280.0)
	var h: float = maxf(size.y, 720.0)
	var reduced: bool = false
	if has_node("/root/SettingsData"):
		reduced = bool(get_node("/root/SettingsData").get("reduced_motion"))

	# ── 배경 그라데이션 (층·각성에 따라 색 변화) ──
	var top := Color("0b0f25")
	var bottom := Color("1a1d42")
	if floor_num == 2:
		top = Color("091026")
		bottom = Color("171f47")
	elif floor_num >= 3 and not awakened:
		top = Color("120c28")
		bottom = Color("211642")
	elif floor_num >= 3 and awakened:
		top = Color("240d2a")
		bottom = Color("371638")
	var bands := 14
	for i in range(bands):
		var t0: float = float(i) / float(bands)
		var t1: float = float(i + 1) / float(bands)
		draw_rect(Rect2(0, h * t0, w, h * (t1 - t0) + 1.0), top.lerp(bottom, t0))

	# ── 아치 창 (화면 가운데 위) ──
	var cx: float = w * 0.5
	var win_r: float = 218.0
	var win_top: float = 22.0
	var win_bottom: float = 340.0
	var arch := _arch_points(cx, win_top, win_r, win_bottom)
	draw_colored_polygon(arch, Color("070b22"))
	# 별 (창 안쪽에만)
	var arch_cy: float = win_top + win_r
	for s in _stars:
		var st: Dictionary = s
		var sx: float = cx - win_r + 16.0 + float(st["nx"]) * (win_r * 2.0 - 32.0)
		var sy: float = win_top + 26.0 + float(st["ny"]) * (win_bottom - win_top - 46.0)
		# 아치 바깥 모서리는 건너뜀
		if sy < arch_cy and Vector2(sx - cx, sy - arch_cy).length() > win_r - 14.0:
			continue
		var alpha: float = 0.55
		if not reduced:
			alpha = 0.30 + 0.55 * (0.5 + 0.5 * sin(_t * float(st["speed"]) + float(st["phase"])))
		draw_circle(Vector2(sx, sy), float(st["r"]), Color(1.0, 0.95, 0.82, alpha))
	# 달 (오른쪽 위)
	var moon := Vector2(cx + 118.0, 92.0)
	draw_circle(moon, 46.0, Color(1.0, 0.9, 0.66, 0.07))
	draw_circle(moon, 28.0, Color("fff0c4"))
	draw_circle(moon + Vector2(-12.0, -7.0), 24.0, Color("070b22"))
	# 창 밖 먼 탑 실루엣
	var far_col := Color("0e1534")
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 130.0, win_bottom), Vector2(cx - 104.0, 258.0), Vector2(cx - 86.0, 236.0),
		Vector2(cx - 68.0, 258.0), Vector2(cx - 44.0, win_bottom),
	]), far_col)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 78.0, 258.0), Vector2(cx - 62.0, 208.0), Vector2(cx - 46.0, 258.0),
	]), Color("111a3d"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx + 38.0, win_bottom), Vector2(cx + 56.0, 272.0), Vector2(cx + 82.0, 250.0),
		Vector2(cx + 108.0, 272.0), Vector2(cx + 130.0, win_bottom),
	]), far_col)
	for i in range(3):
		draw_rect(Rect2(cx - 98.0 + float(i) * 14.0, 276.0 + float(i) * 18.0, 8.0, 12.0), Color(1.0, 0.82, 0.42, 0.55))
	for i in range(2):
		draw_rect(Rect2(cx + 64.0 + float(i) * 16.0, 286.0 + float(i) * 16.0, 8.0, 12.0), Color(1.0, 0.82, 0.42, 0.45))
	# 창 테두리 (돌 프레임 + 금색 안쪽 선)
	var frame_col := Color("262d58") if not awakened else Color("3c2350")
	var arch_loop := _arch_points(cx, win_top, win_r, win_bottom)
	arch_loop.append(arch[0])
	draw_polyline(arch_loop, frame_col, 14.0, true)
	draw_polyline(arch_loop, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.35), 2.5, true)
	# 창살 (세로 2개 + 가로 1개)
	draw_line(Vector2(cx - 72.0, win_top + 6.0), Vector2(cx - 72.0, win_bottom), Color(frame_col.r, frame_col.g, frame_col.b, 0.9), 6.0)
	draw_line(Vector2(cx + 72.0, win_top + 6.0), Vector2(cx + 72.0, win_bottom), Color(frame_col.r, frame_col.g, frame_col.b, 0.9), 6.0)
	draw_line(Vector2(cx - win_r, arch_cy), Vector2(cx + win_r, arch_cy), Color(frame_col.r, frame_col.g, frame_col.b, 0.85), 6.0)
	# 좌우 기둥
	for side in [-1.0, 1.0]:
		var px: float = cx + side * (win_r + 26.0)
		draw_rect(Rect2(px - 16.0, 30.0, 32.0, win_bottom - 20.0), Color("11152f"))
		draw_rect(Rect2(px - 22.0, 30.0, 44.0, 18.0), frame_col)
		draw_rect(Rect2(px - 22.0, win_bottom - 14.0, 44.0, 18.0), frame_col)
		# 등불 (금빛 점)
		var glow: float = 0.75
		if not reduced:
			glow = 0.6 + 0.25 * sin(_t * 2.0 + side)
		draw_circle(Vector2(px, 168.0), 20.0, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.10 * glow))
		draw_circle(Vector2(px, 168.0), 7.5, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.85 * glow))

	# ── 떠 있는 수정 (창 옆·아래) ──
	var crystal_base: Color = COL_MINT
	if floor_num == 2:
		crystal_base = Color("7aa7ff")
	elif floor_num >= 3:
		crystal_base = COL_ROSE if awakened else Color("b48cff")
	var crystals: Array = [
		[Vector2(cx - 300.0, 222.0), 15.0, 0.0],
		[Vector2(cx - 356.0, 292.0), 10.0, 1.3],
		[Vector2(cx + 300.0, 236.0), 14.0, 2.1],
		[Vector2(cx + 352.0, 306.0), 9.0, 3.4],
	]
	for c in crystals:
		var base_pos: Vector2 = c[0]
		var sz: float = float(c[1])
		var ph: float = float(c[2])
		var bob: float = 0.0 if reduced else sin(_t * 1.3 + ph) * 7.0
		var p: Vector2 = base_pos + Vector2(0, bob)
		draw_circle(p, sz * 2.4, Color(crystal_base.r, crystal_base.g, crystal_base.b, 0.10))
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(0, -sz * 1.5), p + Vector2(sz * 0.8, 0), p + Vector2(0, sz * 1.5), p + Vector2(-sz * 0.8, 0),
		]), Color(crystal_base.r, crystal_base.g, crystal_base.b, 0.85))
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(0, -sz * 1.5), p + Vector2(sz * 0.8, 0), p + Vector2(0, 0),
		]), Color(1, 1, 1, 0.35))

	# ── 반짝이는 별가루 (화면 전체 은은하게) ──
	for m in _motes:
		var mo: Dictionary = m
		var my: float = float(mo["y"]) + (0.0 if reduced else sin(_t * float(mo["speed"]) + float(mo["phase"])) * 0.02)
		var ma: float = 0.22 + 0.16 * sin(_t * float(mo["speed"]) * 1.7 + float(mo["phase"]))
		draw_circle(Vector2(w * float(mo["x"]), h * my), float(mo["size"]), Color(1.0, 0.9, 0.7, ma if not reduced else 0.25))

	# ── 바닥 무대 ──
	draw_rect(Rect2(0, h * 0.62, w, h * 0.38), Color(0.03, 0.035, 0.10, 0.35))
	draw_line(Vector2(0, h * 0.62), Vector2(w, h * 0.62), Color(0.48, 0.45, 0.85, 0.20), 2.0)
	# 원형 무대 테두리
	var stage_c := Vector2(cx, 452.0)
	draw_arc(stage_c, 250.0, PI + 0.25, TAU - 0.25, 48, Color(0.42, 0.47, 0.82, 0.18), 2.0, true)
	draw_arc(stage_c, 205.0, PI + 0.32, TAU - 0.32, 48, Color(0.42, 0.47, 0.82, 0.12), 2.0, true)
