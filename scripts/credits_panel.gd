extends Control
# 크레딧 & 업데이트 내역 오버레이 (Phase 5 Step 5.4)
# 선행 프로젝트 fraction-gems/scripts/credits_panel.gd를 재사용해 문구·업데이트 형식을 개조했다.

signal closed

const UPDATES_PATH := "res://data/updates.json"
const CREDITS_TEXT := """분수 마법 카드 배틀: 균형의 탑 (Fractional Spire)
적의 공격 분수와 정확히 같은 방패를 만드는 분수 카드 배틀 덱빌딩 로그라이크 · Godot 4.8 · GDScript · 웹(Compatibility)

[사용 에셋]
· Saltmire Spark / Juice by saltmire — MIT License (AI tools used in creation)
· GodotX Label Up by Paulo Coutinho — MIT License (AI tools used in creation)
· PulseLite UI SFX by Bigshadex (https://bigshadex.itch.io/pulselite-ui-sfx-free) — CC BY 4.0 (scripts MIT, AI tools used in creation)
· Universal Transition Shader by Cashew OldDew — CC0 1.0
· Settings Menu Lite by eXiForever — MIT License (AI tools used in creation)
· Dialogue Manager by Nathan Hoad — MIT License
· Typewriter Dialogue Blips by yetiancai — MIT License (blip sounds CC0, AI tools used in creation)
· @icons by Voxy — MIT License (UI 아이콘 SVG 일부)
· Noto Sans KR by Google — SIL Open Font License 1.1
· Godot Engine © Juan Linietsky, Ariel Manzur and contributors — MIT License

[참고 구현 — 게임·웹 빌드에 미포함]
· Deckbuilder Kit / Inventory Kit by Benny — MIT License (AI tools used in creation) — 구조 해부 참고용

[직접 만든 요소]
· 분수 카드·적 3종·소담·방패 마법진·균형의 탑 배경: 이 프로젝트의 코드 벡터 드로잉
· 효과음 7종: 직접 합성 / 배경 음악: 절차 합성 오리지널 루프(선행 프로젝트에서 재사용)
· 카드·적·층 데이터와 대사: data/cards.json, data/enemies.json, data/tower.json, dialogues/spire.dialogue

[AI 활용 고지]
· Saltmire Spark·Juice, GodotX Label Up, PulseLite UI SFX, Settings Menu Lite, Typewriter Dialogue Blips, Deckbuilder Kit은 제작자가 AI 보조 활용을 고지한 에셋입니다. (수작업 검토·테스트 완료)
· PulseLite UI SFX의 소리는 CC BY 4.0이므로 위 출처를 표시합니다.

[라이선스 안내]
· MIT / CC0 에셋은 자유롭게 사용·수정·배포할 수 있으며 저작권·라이선스 표시를 유지합니다.
· Noto Sans KR은 SIL Open Font License 1.1에 따라 사용하며 원문은 assets/fonts/NotoSansKR-OFL.txt에 있습니다."""

var _panel: Panel
var _content_box: VBoxContainer
var _scroll: ScrollContainer
var _credits_tab: Button
var _updates_tab: Button
var _close_button: Button
var _active_tab := "credits"

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.04, 0.055, 0.13, 0.88)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	_panel = Panel.new()
	_panel.name = "CreditsPanel"
	_panel.position = Vector2(110, 34)
	_panel.size = Vector2(1060, 652)
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PANEL_BG, UiKit.GOLD, 3, 24))
	add_child(_panel)

	var title := UiKit.make_label("크레딧 & 업데이트", 32, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.position = Vector2(0, 14)
	title.size = Vector2(1060, 44)
	_panel.add_child(title)

	_credits_tab = UiKit.make_button("사용 에셋·라이선스", false, 18, Vector2(220, 44))
	_credits_tab.name = "CreditsTab"
	_credits_tab.position = Vector2(40, 68)
	_credits_tab.size = Vector2(220, 44)
	_credits_tab.pressed.connect(_show_tab.bind("credits"))
	_panel.add_child(_credits_tab)

	_updates_tab = UiKit.make_button("업데이트 내역", false, 18, Vector2(190, 44))
	_updates_tab.name = "UpdatesTab"
	_updates_tab.position = Vector2(270, 68)
	_updates_tab.size = Vector2(190, 44)
	_updates_tab.pressed.connect(_show_tab.bind("updates"))
	_panel.add_child(_updates_tab)

	_scroll = ScrollContainer.new()
	_scroll.name = "ContentScroll"
	_scroll.position = Vector2(40, 124)
	_scroll.size = Vector2(980, 456)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)

	_content_box = VBoxContainer.new()
	_content_box.name = "ContentBox"
	_content_box.custom_minimum_size = Vector2(950, 0)
	_content_box.add_theme_constant_override("separation", 6)
	_scroll.add_child(_content_box)

	_close_button = UiKit.make_button("닫기", true, 20, Vector2(190, 46))
	_close_button.name = "CloseButton"
	_close_button.position = Vector2(830, 590)
	_close_button.size = Vector2(190, 46)
	_close_button.pressed.connect(_close)
	_panel.add_child(_close_button)
	UiKit.add_pulse(_close_button)

func open(initial_tab: String = "credits") -> void:
	visible = true
	_show_tab(initial_tab)
	SettingsData.apply_text_scale(self)
	_close_button.grab_focus()

func _show_tab(tab: String) -> void:
	_active_tab = tab
	_credits_tab.add_theme_color_override("font_color", UiKit.GOLD if tab == "credits" else UiKit.CREAM)
	_updates_tab.add_theme_color_override("font_color", UiKit.GOLD if tab == "updates" else UiKit.CREAM)
	for child in _content_box.get_children():
		_content_box.remove_child(child)
		child.queue_free()
	if tab == "updates":
		_build_updates_content()
	else:
		_build_credits_content()
	_scroll.scroll_vertical = 0
	SettingsData.apply_text_scale(_content_box)

func _build_credits_content() -> void:
	var body := UiKit.make_label(CREDITS_TEXT, 18, UiKit.SOFT_TEXT)
	body.name = "CreditsText"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(930, 0)
	body.add_theme_constant_override("line_spacing", 6)
	_content_box.add_child(body)

func _build_updates_content() -> void:
	var entries: Array = []
	if FileAccess.file_exists(UPDATES_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(UPDATES_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			var data: Dictionary = parsed
			var list: Variant = data.get("entries", [])
			if typeof(list) == TYPE_ARRAY:
				entries = list as Array
		elif typeof(parsed) == TYPE_ARRAY:
			entries = parsed as Array
	if entries.is_empty():
		var empty := UiKit.make_label("업데이트 내역을 불러오지 못했어요.", 20, UiKit.CREAM)
		_content_box.add_child(empty)
		return
	for raw in entries:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw
		var header := UiKit.make_label("%s — %s" % [str(entry.get("date", "")), str(entry.get("title", ""))], 21, UiKit.GOLD)
		header.name = "UpdateHeader"
		header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		header.custom_minimum_size = Vector2(930, 0)
		_content_box.add_child(header)
		var items: Variant = entry.get("items", [])
		if typeof(items) == TYPE_ARRAY:
			for item in (items as Array):
				var line := UiKit.make_label("· %s" % str(item), 18, UiKit.SOFT_TEXT)
				line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				line.custom_minimum_size = Vector2(910, 0)
				_content_box.add_child(line)
		var spacer := Control.new()
		spacer.custom_minimum_size = Vector2(0, 10)
		_content_box.add_child(spacer)

func _close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
