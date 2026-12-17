extends Control
# PulseRing — 다음 단계 주 버튼 뒤에서 금빛 링이 은은하게 맥동 (reduced motion이면 정지 링)
# 선행 프로젝트 fraction-gems/scripts/pulse_ring.gd를 재사용했다.

const GOLD := Color("ffcf5c")
var _t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = -5.0
	offset_top = -5.0
	offset_right = 5.0
	offset_bottom = 5.0
	var reduced: bool = false
	if has_node("/root/SettingsData"):
		reduced = bool(get_node("/root/SettingsData").get("reduced_motion"))
	set_process(not reduced)
	if has_node("/root/SettingsData"):
		var sd := get_node("/root/SettingsData")
		if sd.has_signal("changed") and not sd.changed.is_connected(_on_settings_changed):
			sd.changed.connect(_on_settings_changed)
	queue_redraw()

func _on_settings_changed() -> void:
	var reduced: bool = false
	if has_node("/root/SettingsData"):
		reduced = bool(get_node("/root/SettingsData").get("reduced_motion"))
	set_process(not reduced)
	queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var reduced: bool = false
	if has_node("/root/SettingsData"):
		reduced = bool(get_node("/root/SettingsData").get("reduced_motion"))
	var alpha := 0.42
	if not reduced:
		alpha = 0.25 + 0.55 * (0.5 + 0.5 * sin(_t * 3.4))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(GOLD.r, GOLD.g, GOLD.b, alpha)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	draw_style_box(sb, Rect2(Vector2(-5.0, -5.0), size + Vector2(10.0, 10.0)))
