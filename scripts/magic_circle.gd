class_name MagicCircle
extends Control
## 방패 마법진 — 민트빛 원형 마법진 (코드 벡터). 방패가 쌓일수록 밝아지고, pulse()로 번쩍인다.

const COL_MINT := Color("7ef0c0")
const COL_GOLD := Color("ffcf5c")
const COL_ROSE := Color("ff7a9c")

var charge: float = 0.0
var awakened: bool = false
var _pulse: float = 0.0
var _t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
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
	_pulse = maxf(0.0, _pulse - delta * 2.2)
	queue_redraw()

func set_charge(value: float, p_awakened: bool = false) -> void:
	charge = clampf(value, 0.0, 1.0)
	awakened = p_awakened
	queue_redraw()

func pulse(strength: float = 1.0) -> void:
	_pulse = maxf(_pulse, strength)
	queue_redraw()

func _draw() -> void:
	var c: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5 - 6.0
	if radius <= 10.0:
		return
	var reduced: bool = false
	if has_node("/root/SettingsData"):
		reduced = bool(get_node("/root/SettingsData").get("reduced_motion"))
	var base_col: Color = COL_ROSE.lerp(COL_GOLD, 0.5) if awakened else COL_MINT
	var pulse: float = 1.0 if reduced else _pulse
	var alpha_base: float = 0.30 + 0.36 * charge + 0.34 * pulse

	# 은은한 안쪽 채움
	draw_circle(c, radius * 0.92, Color(base_col.r, base_col.g, base_col.b, 0.04 + 0.05 * charge + 0.06 * pulse))
	# 원 3겹
	draw_arc(c, radius, 0.0, TAU, 72, Color(base_col.r, base_col.g, base_col.b, alpha_base), 3.0, true)
	draw_arc(c, radius * 0.82, 0.0, TAU, 64, Color(base_col.r, base_col.g, base_col.b, alpha_base * 0.7), 2.0, true)
	draw_arc(c, radius * 0.58, 0.0, TAU, 56, Color(base_col.r, base_col.g, base_col.b, alpha_base * 0.5), 1.5, true)
	# 회전하는 룬 눈금 12개
	var spin: float = 0.0 if reduced else _t * 0.18
	for i in range(12):
		var ang: float = spin + float(i) * TAU / 12.0
		var p1: Vector2 = c + Vector2(cos(ang), sin(ang)) * radius * 0.82
		var p2: Vector2 = c + Vector2(cos(ang), sin(ang)) * radius * 0.97
		draw_line(p1, p2, Color(base_col.r, base_col.g, base_col.b, alpha_base * 0.9), 2.5, true)
	# 반대 회전하는 금빛 마름모 별 8개
	var spin2: float = 0.0 if reduced else -_t * 0.12
	for i in range(8):
		var ang2: float = spin2 + float(i) * TAU / 8.0 + PI / 8.0
		var pc: Vector2 = c + Vector2(cos(ang2), sin(ang2)) * radius * 0.70
		var s: float = 5.0 + 3.0 * charge + 4.0 * pulse
		var pts := PackedVector2Array([
			pc + Vector2(0, -s), pc + Vector2(s * 0.75, 0), pc + Vector2(0, s), pc + Vector2(-s * 0.75, 0),
		])
		draw_colored_polygon(pts, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.42 + 0.36 * charge + 0.22 * pulse))
	# 안쪽 삼각형 룬
	var tri_col := Color(base_col.r, base_col.g, base_col.b, alpha_base * 0.55)
	var spin3: float = 0.0 if reduced else _t * 0.05
	for i in range(3):
		var a1: float = -PI / 2.0 + float(i) * TAU / 3.0 + spin3
		var a2: float = -PI / 2.0 + float(i + 1) * TAU / 3.0 + spin3
		var q1: Vector2 = c + Vector2(cos(a1), sin(a1)) * radius * 0.50
		var q2: Vector2 = c + Vector2(cos(a2), sin(a2)) * radius * 0.50
		draw_line(q1, q2, tri_col, 2.0, true)
	# 중심 광채
	draw_circle(c, radius * 0.20, Color(base_col.r, base_col.g, base_col.b, 0.08 + 0.14 * charge + 0.24 * pulse))
