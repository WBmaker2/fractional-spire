extends Control
## 타이틀 화면 (Phase 3 Step 3.7) — 시작(펄스)·분수 도감·업데이트 내역·설정/크레딧 자리
## 밤하늘의 균형의 탑 배경은 코드로 그린다 (Phase 4에서 소담·연출 추가).

const SCENE_BATTLE := "res://scenes/battle.tscn"
const UPDATES_PATH := "res://data/updates.json"
const SETTINGS_SCENE := preload("res://scenes/settings.tscn")
const CREDITS_SCENE := preload("res://scenes/credits.tscn")
const DEN_COLORS := {
	2: Color("3f8ee8"),
	3: Color("2fa864"),
	4: Color("e05555"),
	6: Color("8a63e8"),
}

var _stars: Array = []
var _t: float = 0.0
var _start_button: Button
var _start_detail: Label
var _difficulty_btn: Button
var _daily_btn: Button
var _daily_mode: bool = false
var _best_label: Label
var _modal_layer: Control
var _modal_card: PanelContainer
var _modal_box: VBoxContainer
var _modal_open: bool = false
var _modal_close_btn: Button
var _card_db: CardDB
var _sodam: Sodam
var _settings_panel: Control
var _credits_panel: Control
var _overlay_open: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_card_db = CardDB.load_from_file()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261217
	for i in range(96):
		_stars.append({
			"pos": Vector2(rng.randf_range(10.0, 1270.0), rng.randf_range(8.0, 480.0)),
			"r": rng.randf_range(1.0, 2.6),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.8, 2.2),
		})
	_build_ui()
	_build_modal()
	# 설정·크레딧 오버레이 (모달 위에 열림)
	_settings_panel = SETTINGS_SCENE.instantiate()
	_settings_panel.name = "SettingsPanel"
	add_child(_settings_panel)
	_settings_panel.connect("closed", _on_overlay_closed)
	_credits_panel = CREDITS_SCENE.instantiate()
	_credits_panel.name = "CreditsPanel"
	add_child(_credits_panel)
	_credits_panel.connect("closed", _on_overlay_closed)
	_refresh_best()
	_refresh_mode_ui()
	if SettingsData != null:
		SettingsData.apply_text_scale(self)
		if not SettingsData.changed.is_connected(_on_settings_changed):
			SettingsData.changed.connect(_on_settings_changed)
	Feel.wire_buttons(self)
	set_process(true)

func _process(delta: float) -> void:
	if SettingsData != null and SettingsData.reduced_motion:
		return
	_t += delta
	queue_redraw()

# ============================================================================
# 배경 그리기 — 밤하늘·별·달·균형의 탑
# ============================================================================

func _draw() -> void:
	var w: float = maxf(size.x, 1280.0)
	var h: float = maxf(size.y, 720.0)
	# 하늘 그라데이션 (띠)
	var top := Color("0d1129")
	var bottom := Color("232750")
	for i in range(14):
		var t0: float = float(i) / 14.0
		var t1: float = float(i + 1) / 14.0
		var c: Color = top.lerp(bottom, t0)
		draw_rect(Rect2(0, h * t0 * 0.86, w, h * (t1 - t0) * 0.86 + 1.0), c)
	# 별
	var reduced: bool = false
	if SettingsData != null:
		reduced = SettingsData.reduced_motion
	for s in _stars:
		var st: Dictionary = s
		var pos: Vector2 = st["pos"]
		var px: float = pos.x / 1280.0 * w
		var py: float = pos.y / 720.0 * h
		var r: float = st["r"]
		var alpha: float = 0.65
		if not reduced:
			alpha = 0.35 + 0.55 * (0.5 + 0.5 * sin(_t * float(st["speed"]) + float(st["phase"])))
		draw_circle(Vector2(px, py), r, Color(1.0, 0.95, 0.82, alpha))
		if r > 2.1:
			draw_circle(Vector2(px, py), r * 2.4, Color(1.0, 0.9, 0.7, alpha * 0.14))
	# 달
	var moon := Vector2(w * 0.90, h * 0.135)
	draw_circle(moon, 74.0, Color(1.0, 0.92, 0.72, 0.07))
	draw_circle(moon, 52.0, Color(1.0, 0.92, 0.72, 0.12))
	draw_circle(moon, 38.0, Color("fff0c4"))

	# 탑 실루엣 (오른쪽 — 제목·버튼과 겹치지 않게)
	var cx: float = w * 0.80
	var ground_y: float = h * 0.905
	var top_y: float = 356.0
	var tower_col := Color("141834")
	var tower_light := Color("1c2146")
	# 본체
	var body := PackedVector2Array([
		Vector2(cx - 116.0, ground_y), Vector2(cx - 80.0, top_y),
		Vector2(cx + 80.0, top_y), Vector2(cx + 116.0, ground_y),
	])
	draw_colored_polygon(body, tower_col)
	# 상단 성벽 + 첨탑
	draw_rect(Rect2(cx - 92.0, top_y - 28.0, 184.0, 30.0), tower_light)
	for i in range(5):
		draw_rect(Rect2(cx - 92.0 + float(i) * 40.0, top_y - 46.0, 24.0, 20.0), tower_light)
	var spire := PackedVector2Array([
		Vector2(cx - 50.0, top_y - 46.0), Vector2(cx, top_y - 136.0), Vector2(cx + 50.0, top_y - 46.0),
	])
	draw_colored_polygon(spire, Color("1d2350"))
	# 균형 수정 (첨탑 꼭대기)
	var crystal_cy: float = top_y - 166.0
	var crystal := PackedVector2Array([
		Vector2(cx, crystal_cy - 30.0), Vector2(cx + 15.0, crystal_cy), Vector2(cx, crystal_cy + 30.0), Vector2(cx - 15.0, crystal_cy),
	])
	draw_colored_polygon(crystal, Color("ffcf5c").lerp(Color("7ef0c0"), 0.25 + 0.2 * sin(_t * 1.6)))
	draw_circle(Vector2(cx, crystal_cy), 42.0, Color(1.0, 0.81, 0.36, 0.10 + 0.05 * sin(_t * 1.6)))
	# 아치 창 (금빛 등불)
	var window_ys: Array[float] = [436.0, 514.0, 592.0]
	var window_sizes: Array[Vector2] = [Vector2(42, 58), Vector2(48, 64), Vector2(54, 70)]
	for i in range(window_ys.size()):
		var wy: float = window_ys[i]
		var ws: Vector2 = window_sizes[i]
		var glow: float = 0.82 + 0.12 * sin(_t * 1.8 + float(i))
		draw_rect(Rect2(cx - ws.x * 0.5, wy, ws.x, ws.y), Color(1.0, 0.81, 0.36, glow))
		draw_circle(Vector2(cx, wy), ws.x * 0.5, Color(1.0, 0.81, 0.36, glow))
		draw_rect(Rect2(cx - ws.x * 0.5, wy, ws.x, ws.y), Color(1.0, 0.81, 0.36, glow))
		# 창 살
		draw_line(Vector2(cx, wy - ws.x * 0.5), Vector2(cx, wy + ws.y), Color(0.08, 0.10, 0.22, 0.9), 3.0)
		draw_line(Vector2(cx - ws.x * 0.5, wy + ws.y * 0.45), Vector2(cx + ws.x * 0.5, wy + ws.y * 0.45), Color(0.08, 0.10, 0.22, 0.9), 3.0)
	# 문
	draw_rect(Rect2(cx - 28.0, ground_y - 58.0, 56.0, 58.0), Color("0c0f26"))
	draw_circle(Vector2(cx, ground_y - 58.0), 28.0, Color("0c0f26"))
	# 왼쪽 작은 탑 2개 (원근감)
	var small_towers: Array = [[w * 0.13, 430.0, 1.0], [w * 0.245, 486.0, 0.78]]
	for info in small_towers:
		var tx: float = float(info[0])
		var ty: float = float(info[1])
		var k: float = float(info[2])
		var small_body := PackedVector2Array([
			Vector2(tx - 38.0 * k, ground_y), Vector2(tx - 26.0 * k, ty), Vector2(tx + 26.0 * k, ty), Vector2(tx + 38.0 * k, ground_y),
		])
		draw_colored_polygon(small_body, Color("121633"))
		var small_spire := PackedVector2Array([
			Vector2(tx - 28.0 * k, ty), Vector2(tx, ty - 70.0 * k), Vector2(tx + 28.0 * k, ty),
		])
		draw_colored_polygon(small_spire, Color("1a1f48"))
		draw_rect(Rect2(tx - 6.0 * k, ty + 52.0 * k, 12.0 * k, 20.0 * k), Color(1.0, 0.81, 0.36, 0.72))
		draw_rect(Rect2(tx - 6.0 * k, ty + 112.0 * k, 12.0 * k, 20.0 * k), Color(1.0, 0.81, 0.36, 0.55))
	# 지면
	draw_rect(Rect2(0, ground_y, w, h - ground_y), Color("0b0e22"))
	draw_line(Vector2(0, ground_y), Vector2(w, ground_y), Color(0.48, 0.45, 0.85, 0.25), 2.0)

# ============================================================================
# UI
# ============================================================================

func _build_ui() -> void:
	# 제목
	var title := UiKit.make_label("분수 마법 카드 배틀", 64, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.name = "Title"
	title.position = Vector2(0, 28)
	title.size = Vector2(1280, 82)
	title.add_theme_color_override("font_outline_color", Color("0d1129"))
	title.add_theme_constant_override("outline_size", 12)
	add_child(title)

	var subtitle := UiKit.make_label("균형의 탑", 46, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	subtitle.name = "Subtitle"
	subtitle.position = Vector2(0, 104)
	subtitle.size = Vector2(1280, 58)
	subtitle.add_theme_color_override("font_outline_color", Color("0d1129"))
	subtitle.add_theme_constant_override("outline_size", 9)
	add_child(subtitle)

	var tagline := UiKit.make_label("적의 공격과 똑같은 방패를 만들어 '완벽 방어!' — 분수 덱빌딩 로그라이크", 21, UiKit.MINT, HORIZONTAL_ALIGNMENT_CENTER)
	tagline.position = Vector2(0, 162)
	tagline.size = Vector2(1280, 32)
	tagline.add_theme_color_override("font_outline_color", Color("0d1129"))
	tagline.add_theme_constant_override("outline_size", 5)
	add_child(tagline)

	# 시작 버튼 (다음 단계 — 펄스)
	_start_button = UiKit.make_button("탑에 오르기", true, 30, Vector2(380, 70))
	_start_button.name = "StartButton"
	_start_button.position = Vector2(450, 230)
	_start_button.size = Vector2(380, 70)
	_start_button.pressed.connect(_on_start_pressed)
	add_child(_start_button)
	UiKit.add_pulse(_start_button)

	_start_detail = UiKit.make_label("1층 분수 슬라임 → 2층 결정 골렘 → 3층 균열의 탑지기 · 한 판 5~8분", 16, UiKit.SOFT_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_start_detail.name = "StartDetail"
	_start_detail.position = Vector2(170, 306)
	_start_detail.size = Vector2(940, 26)
	_start_detail.add_theme_color_override("font_outline_color", Color("0d1129"))
	_start_detail.add_theme_constant_override("outline_size", 4)
	add_child(_start_detail)

	# 난이도·오늘의 탑 선택 줄
	var mode_row := HBoxContainer.new()
	mode_row.name = "ModeRow"
	mode_row.position = Vector2(370, 342)
	mode_row.size = Vector2(540, 42)
	mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_row.add_theme_constant_override("separation", 14)
	add_child(mode_row)
	_difficulty_btn = UiKit.make_button("난이도: 표준", false, 17, Vector2(256, 42))
	_difficulty_btn.name = "DifficultyButton"
	_difficulty_btn.pressed.connect(_on_difficulty_pressed)
	mode_row.add_child(_difficulty_btn)
	_daily_btn = UiKit.make_button("오늘의 탑: 꺼짐", false, 17, Vector2(240, 42))
	_daily_btn.name = "DailyButton"
	_daily_btn.pressed.connect(_on_daily_pressed)
	mode_row.add_child(_daily_btn)

	# 메뉴 버튼 2줄
	var row1 := HBoxContainer.new()
	row1.position = Vector2(380, 392)
	row1.size = Vector2(520, 46)
	row1.alignment = BoxContainer.ALIGNMENT_CENTER
	row1.add_theme_constant_override("separation", 16)
	add_child(row1)
	var comp_button := UiKit.make_button("분수 도감", false, 19, Vector2(240, 46))
	comp_button.name = "CompendiumButton"
	UiKit.apply_icon(comp_button, "book", 20)
	comp_button.pressed.connect(_open_compendium)
	row1.add_child(comp_button)
	var updates_button := UiKit.make_button("업데이트 내역", false, 19, Vector2(240, 46))
	updates_button.name = "UpdatesButton"
	UiKit.apply_icon(updates_button, "info", 20)
	updates_button.pressed.connect(_on_updates_pressed)
	row1.add_child(updates_button)

	var row2 := HBoxContainer.new()
	row2.position = Vector2(380, 446)
	row2.size = Vector2(520, 42)
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	row2.add_theme_constant_override("separation", 16)
	add_child(row2)
	var settings_button := UiKit.make_button("설정", false, 17, Vector2(240, 42))
	settings_button.name = "SettingsButton"
	UiKit.apply_icon(settings_button, "cog", 20)
	settings_button.pressed.connect(_on_settings_pressed)
	row2.add_child(settings_button)
	var credits_button := UiKit.make_button("크레딧", false, 17, Vector2(240, 42))
	credits_button.name = "CreditsButton"
	UiKit.apply_icon(credits_button, "star", 20)
	credits_button.pressed.connect(_on_credits_pressed)
	row2.add_child(credits_button)

	# 최고 기록
	_best_label = UiKit.make_label("", 19, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_best_label.name = "BestLabel"
	_best_label.position = Vector2(140, 646)
	_best_label.size = Vector2(1000, 30)
	_best_label.add_theme_color_override("font_outline_color", Color("0d1129"))
	_best_label.add_theme_constant_override("outline_size", 5)
	add_child(_best_label)

	var hint := UiKit.make_label("분수 카드를 통분해 더해 적의 공격과 정확히 같은 방패를 만들어요 · Enter로 시작", 15, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	hint.position = Vector2(140, 682)
	hint.size = Vector2(1000, 24)
	add_child(hint)

	# 소담 — 타이틀 왼쪽 아래에서 맞아 주는 견습 마법사
	_sodam = Sodam.new()
	_sodam.name = "TitleSodam"
	_sodam.position = Vector2(78, 318)
	_sodam.size = Vector2(224, 262)
	add_child(_sodam)
	_sodam.set_base_state("idle")

func _today_daily_key() -> String:
	var clean: String = Time.get_date_string_from_system().replace("-", "").strip_edges()
	var digits := ""
	for ch in clean:
		if ch >= "0" and ch <= "9":
			digits += ch
	return digits.substr(0, 8) if digits.length() >= 8 else digits

func _on_settings_changed() -> void:
	_refresh_mode_ui()
	queue_redraw()

func _refresh_mode_ui() -> void:
	if _difficulty_btn == null or _daily_btn == null or _start_detail == null:
		return
	if _daily_mode:
		var dkey: String = _today_daily_key()
		_difficulty_btn.text = "난이도: 표준 (오늘의 탑)"
		_difficulty_btn.disabled = true
		_daily_btn.text = "오늘의 탑: 켜짐"
		var daily: Dictionary = SaveGame.get_daily_best(dkey) if has_node("/root/SaveGame") else {}
		if daily.is_empty():
			_start_detail.text = "오늘의 탑 · 날짜 시드(%s)로 학급이 같은 보상에 도전 · 표준 난이도" % dkey
		else:
			var s_count: int = int(daily.get("stars", 0))
			var s_txt := ""
			for i in range(3):
				s_txt += "★" if i < s_count else "☆"
			_start_detail.text = "오늘의 탑(%s) · 오늘 최고 기록 %s · %d턴 · 완벽 방어 %d" % [dkey, s_txt, int(daily.get("turns", 0)), int(daily.get("perfect", 0))]
	else:
		_difficulty_btn.disabled = false
		_difficulty_btn.text = "난이도: %s" % SettingsData.get_difficulty_label()
		_daily_btn.text = "오늘의 탑: 꺼짐"
		_start_detail.text = "%s · 1층 → 3층 균형의 탑 · 한 판 5~8분" % SettingsData.get_difficulty_detail()

func _on_difficulty_pressed() -> void:
	if _daily_mode:
		return
	SettingsData.cycle_difficulty()
	_feel_click()
	_refresh_mode_ui()

func _feel_click() -> void:
	Feel.sfx(&"button_click", -8.0)

func _on_daily_pressed() -> void:
	_daily_mode = not _daily_mode
	Feel.sfx(&"button_click", -8.0)
	_refresh_mode_ui()

func _refresh_best() -> void:
	if _best_label == null:
		return
	var best: Dictionary = SaveGame.get_best()
	if int(best.get("clears", 0)) <= 0:
		_best_label.text = "아직 기록이 없어요 — 첫 완벽 방어에 도전해 보세요!"
	else:
		var stars: int = int(best.get("max_stars", 0))
		var star_text := ""
		for i in range(3):
			star_text += "★" if i < stars else "☆"
		_best_label.text = "최고 기록  %s  ·  클리어 %d회  ·  최소 턴 %d  ·  최다 완벽 방어 %d  ·  최다 남은 하트 %d" % [star_text, int(best.get("clears", 0)), int(best.get("min_turns", 0)), int(best.get("best_perfect", 0)), int(best.get("best_hearts_left", 0))]

func _on_settings_pressed() -> void:
	_overlay_open = true
	_settings_panel.call("open")

func _on_credits_pressed() -> void:
	_overlay_open = true
	_credits_panel.call("open", "credits")

func _on_updates_pressed() -> void:
	_overlay_open = true
	_credits_panel.call("open", "updates")

func _on_overlay_closed() -> void:
	_overlay_open = false
	_refresh_best()
	_refresh_mode_ui()

func _on_start_pressed() -> void:
	if _modal_open or _overlay_open:
		return
	if has_node("/root/Transition") and Transition.is_busy():
		return
	Feel.sfx(&"menu_confirm")
	if _sodam != null:
		_sodam.react("cheer", 0.6)
	if _daily_mode:
		var dkey: String = _today_daily_key()
		RunState.start_new_run(-1, "standard", true, dkey)
	else:
		RunState.start_new_run(-1, SettingsData.difficulty)
	_go_battle()

func _go_battle() -> void:
	if has_node("/root/Transition"):
		Transition.change_scene(SCENE_BATTLE)
	else:
		get_tree().change_scene_to_file(SCENE_BATTLE)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE and _modal_open:
		get_viewport().set_input_as_handled()
		_close_modal()
		return
	if _modal_open or _overlay_open:
		return
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		# 씬이 바뀌면 이 노드가 트리에서 빠지므로 입력 소비를 먼저 표시한다
		get_viewport().set_input_as_handled()
		_on_start_pressed()

# ============================================================================
# 모달 (도감·업데이트 내역)
# ============================================================================

func _build_modal() -> void:
	_modal_layer = Control.new()
	_modal_layer.name = "ModalLayer"
	_modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_layer.visible = false
	_modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_modal_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.12, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_layer.add_child(dim)
	_modal_card = PanelContainer.new()
	_modal_card.anchor_left = 0.5
	_modal_card.anchor_right = 0.5
	_modal_card.anchor_top = 0.5
	_modal_card.anchor_bottom = 0.5
	_modal_card.offset_left = -530.0
	_modal_card.offset_right = 530.0
	_modal_card.offset_top = -310.0
	_modal_card.offset_bottom = 310.0
	_modal_card.add_theme_stylebox_override("panel", UiKit.panel_style(Color("20264a"), UiKit.GOLD, 3, 24, 24))
	_modal_layer.add_child(_modal_card)
	_modal_box = VBoxContainer.new()
	_modal_box.add_theme_constant_override("separation", 10)
	_modal_card.add_child(_modal_box)

func _open_modal(title_text: String, size_px: Vector2) -> void:
	_modal_open = true
	_modal_layer.visible = true
	Feel.sfx(&"panel_open", -6.0)
	if _sodam != null:
		_sodam.react("think", 1.2)
	_modal_card.offset_left = -size_px.x * 0.5
	_modal_card.offset_right = size_px.x * 0.5
	_modal_card.offset_top = -size_px.y * 0.5
	_modal_card.offset_bottom = size_px.y * 0.5
	for child in _modal_box.get_children():
		_modal_box.remove_child(child)
		child.queue_free()
	var header := HBoxContainer.new()
	_modal_box.add_child(header)
	var title := UiKit.make_label(title_text, 32, UiKit.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_modal_close_btn = UiKit.make_button("닫기 (Esc)", false, 17, Vector2(140, 42))
	_modal_close_btn.pressed.connect(_close_modal)
	header.add_child(_modal_close_btn)
	var sep := HSeparator.new()
	_modal_box.add_child(sep)
	Feel.wire_buttons(_modal_box)

func _close_modal() -> void:
	if not _modal_open:
		return
	_modal_open = false
	_modal_layer.visible = false
	Feel.sfx(&"panel_close", -6.0)

func _focus_modal_close_deferred() -> void:
	_focus_modal_close.call_deferred()

func _focus_modal_close() -> void:
	if _modal_open and _modal_close_btn != null and is_instance_valid(_modal_close_btn) and _modal_close_btn.is_inside_tree():
		_modal_close_btn.grab_focus()

func _codex_value_text(card: Dictionary) -> String:
	var kind: String = str(card.get("kind", "shield"))
	if kind == "shield":
		return Frac.to_text(int(card.get("num", 0)), int(card.get("den", 1)))
	if kind == "aura":
		return "×%d" % int(card.get("next_shield_multiplier", 2))
	return "+%d" % int(card.get("draw", 1))

func _open_compendium() -> void:
	_open_modal("분수 도감", Vector2(1160, 686))
	var groups: Array[Dictionary] = _card_db.codex_groups()
	var collected_names: Dictionary = {}
	for card_id in SaveGame.discovered_cards:
		var c: Dictionary = _card_db.get_card(card_id)
		if not c.is_empty():
			collected_names[str(c.get("codex_id", card_id))] = true
	var collected_count := 0
	for g in groups:
		if collected_names.has(str(g.get("codex_id", ""))):
			collected_count += 1
	var section1 := UiKit.make_label("분수 카드  %d / %d 종 획득" % [collected_count, groups.size()], 20, UiKit.CREAM)
	_modal_box.add_child(section1)
	var codex_note := UiKit.make_label("잠긴 카드는 1·2층 클리어 보상(3장 중 1장)에서 얻을 수 있어요. 획득한 카드를 누르면 크게 볼 수 있어요.", 15, UiKit.MUTED)
	_modal_box.add_child(codex_note)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_modal_box.add_child(grid)
	for g in groups:
		var card: Dictionary = g.get("card", {})
		var cid: String = str(g.get("codex_id", ""))
		var owned: bool = collected_names.has(cid)
		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(126, 118)
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		if owned:
			tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			tile.gui_input.connect(_on_codex_tile_gui.bind(g, owned))
		var accent: Color = UiKit.MUTED
		if str(card.get("kind", "")) == "shield" and DEN_COLORS.has(int(card.get("den", 8))):
			accent = DEN_COLORS[int(card.get("den", 8))]
		elif str(card.get("kind", "")) == "shield":
			accent = Color("3f8ee8")
		elif str(card.get("kind", "")) == "aura":
			accent = UiKit.GOLD
		elif str(card.get("kind", "")) == "draw":
			accent = UiKit.MINT
		if owned:
			tile.add_theme_stylebox_override("panel", UiKit.panel_style(Color("fff4d6"), accent, 3, 14, 8))
		else:
			tile.add_theme_stylebox_override("panel", UiKit.panel_style(Color("1a1f40"), Color("343c68"), 2, 14, 8))
		grid.add_child(tile)
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 1)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(box)
		var value_text: String = _codex_value_text(card) if owned else "?"
		var value_label := UiKit.make_label(value_text, 24, UiKit.INK if owned else UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(value_label)
		var name_text: String = str(g.get("name", "")) if owned else "미발견"
		var name_label := UiKit.make_label(name_text, 12, UiKit.INK if owned else UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(name_label)
		var status_text: String = "획득!" if owned else "잠금"
		var status_label := UiKit.make_label(status_text, 12, Color("1f7a5c") if owned else Color("5c648c"), HORIZONTAL_ALIGNMENT_CENTER)
		status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(status_label)

	var sep2 := HSeparator.new()
	_modal_box.add_child(sep2)
	var sums: Array[String] = SaveGame.discovered_sums.duplicate()
	var section2 := UiKit.make_label("발견한 분수 합  %d개  (누르면 통분 과정을 볼 수 있어요)" % sums.size(), 20, UiKit.CREAM)
	_modal_box.add_child(section2)
	if sums.is_empty():
		_modal_box.add_child(UiKit.make_label("완벽 방어를 하면 여기에 분수 합이 차곡차곡 기록돼요. (예: 1/2 + 1/3 = 5/6)", 17, UiKit.MUTED))
	else:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0, 136)
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_modal_box.add_child(scroll)
		var sums_grid := GridContainer.new()
		sums_grid.columns = 3
		sums_grid.add_theme_constant_override("h_separation", 14)
		sums_grid.add_theme_constant_override("v_separation", 6)
		scroll.add_child(sums_grid)
		for key in sums:
			var pretty: String = str(key).replace("+", " + ").replace("=", " = ")
			var sum_btn := UiKit.make_button(pretty, false, 17, Vector2(0, 38))
			sum_btn.pressed.connect(_open_sum_detail.bind(str(key)))
			sums_grid.add_child(sum_btn)
	Feel.wire_buttons(_modal_box)
	_focus_modal_close_deferred()

func _on_codex_tile_gui(event: InputEvent, group: Dictionary, owned: bool) -> void:
	if not owned:
		return
	var clicked := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		clicked = mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed
	elif event is InputEventScreenTouch:
		clicked = (event as InputEventScreenTouch).pressed
	if clicked:
		_open_card_preview(group)

func _open_card_preview(group: Dictionary) -> void:
	var card: Dictionary = group.get("card", {})
	if card.is_empty():
		return
	_open_modal("카드 미리 보기", Vector2(620, 620))
	var center := CenterContainer.new()
	center.custom_minimum_size = Vector2(0, 340)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_box.add_child(center)
	var view := CardView.new()
	view.custom_minimum_size = Vector2(232, 330)
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.add_child(view)
	view.setup(card, -1, true)
	view.set_state(false, false)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var rarity: String = str(card.get("rarity", "common"))
	var rarity_label: String = str(CardView.RARITY_LABELS.get(rarity, ""))
	if rarity_label.is_empty():
		rarity_label = "시작 카드"
	var meta := "비용 %d마력 · %s · %s" % [int(card.get("cost", 0)), rarity_label, _codex_value_text(card)]
	var meta_label := UiKit.make_label(meta, 18, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_modal_box.add_child(meta_label)
	var desc := str(card.get("desc", ""))
	if not desc.is_empty():
		var desc_label := UiKit.make_label(desc, 20, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_modal_box.add_child(desc_label)
	var how := "시작 덱에 들어 있는 카드예요." if _card_db.starter_ids().has(str(card.get("id", ""))) else "1·2층 클리어 보상(3장 중 1장)에서 얻을 수 있어요."
	var how_label := UiKit.make_label(how, 16, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_modal_box.add_child(how_label)
	_focus_modal_close_deferred()

func _parse_frac_token(token: String) -> Dictionary:
	var t: String = token.strip_edges()
	if t.contains("/"):
		var parts: PackedStringArray = t.split("/")
		if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
			return Frac.simplify(int(parts[0]), int(parts[1]))
	elif t.is_valid_int():
		return Frac.simplify(int(t), 1)
	return Frac.zero()

func _open_sum_detail(key: String) -> void:
	_open_modal("분수 합 자세히 보기", Vector2(760, 500))
	var left: String = key.get_slice("=", 0)
	var pretty: String = key.replace("+", " + ").replace("=", " = ")
	var plays: Array = []
	for raw in left.split("+"):
		var f: Dictionary = _parse_frac_token(str(raw))
		plays.append({"base": f, "value": f})
	var formula := UiKit.make_label(pretty, 34, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	formula.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_box.add_child(formula)
	_modal_box.add_child(HSeparator.new())
	var conv: String = BattleRules.conversion_line(plays) if plays.size() >= 2 else ""
	if not conv.is_empty():
		var head := UiKit.make_label("통분 과정", 20, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		_modal_box.add_child(head)
		var conv_label := UiKit.make_label(conv, 26, UiKit.MINT, HORIZONTAL_ALIGNMENT_CENTER)
		conv_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_modal_box.add_child(conv_label)
		var explain := UiKit.make_label("분모를 같게 맞춘 뒤 분자끼리 더했어요.", 17, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		_modal_box.add_child(explain)
	else:
		var same := UiKit.make_label("분모가 같아요! 분모는 그대로 두고 분자끼리 더했어요.", 21, UiKit.MINT, HORIZONTAL_ALIGNMENT_CENTER)
		same.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_modal_box.add_child(same)
	var tip := UiKit.make_label("완벽 방어에 성공하면 이 계산이 분수 도감에 기록돼요.", 16, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_box.add_child(tip)
	_focus_modal_close_deferred()

func _open_updates() -> void:
	_open_modal("업데이트 내역", Vector2(940, 640))
	var entries: Array = _load_updates()
	if entries.is_empty():
		_modal_box.add_child(UiKit.make_label("업데이트 내역을 불러오지 못했어요.", 18, UiKit.MUTED))
		return
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 470)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 14)
	scroll.add_child(list)
	for raw in entries:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw
		var date_label := UiKit.make_label(str(entry.get("date", "")), 16, UiKit.GOLD)
		list.add_child(date_label)
		var title := UiKit.make_label(str(entry.get("title", "")), 22, UiKit.CREAM)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(title)
		var items: Variant = entry.get("items", [])
		if typeof(items) == TYPE_ARRAY:
			for item in (items as Array):
				var line := UiKit.make_label("• " + str(item), 17, UiKit.SOFT_TEXT)
				line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				line.custom_minimum_size = Vector2(780, 0)
				list.add_child(line)
		var sep := HSeparator.new()
		list.add_child(sep)
	_focus_modal_close_deferred()

func _load_updates() -> Array:
	if not FileAccess.file_exists(UPDATES_PATH):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(UPDATES_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		var d: Dictionary = parsed
		var entries: Variant = d.get("entries", [])
		if typeof(entries) == TYPE_ARRAY:
			return entries as Array
	return []
