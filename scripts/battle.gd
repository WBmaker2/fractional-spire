extends Control
## 전투 화면 — 그레이박스 + 규칙 연결 (Phase 2 Step 2.5)
## Phase 3에서 RunState(런 흐름·보상·재도전)와 연결하고, Phase 4에서 Feel 연출을 입힌다.

signal card_played(card: Dictionary, hand_index: int)
signal judgment_resolved(judgment: Dictionary)
signal player_turn_started(p_turn: int)
signal enemy_awakened(cycle: Dictionary)
signal battle_finished(p_outcome: String)

const COL_BG := Color("171a35")
const COL_PANEL := Color("1c2040")
const COL_PANEL_BORDER := Color("3a4370")
const COL_CREAM := Color("fff4d6")
const COL_INK := Color("2a2340")
const COL_GOLD := Color("ffcf5c")
const COL_MINT := Color("7ef0c0")
const COL_ROSE := Color("ff7a9c")
const COL_MUTED := Color("9aa0c0")
const COL_DANGER := Color("ef6b6b")

var card_db: CardDB
var enemy_db: EnemyDB
var tower_db: TowerDB

# --- 전투 상태 (공개: 테스트·MCP game_eval에서 읽음) ---
var floor_num: int = 1
var floor_def: Dictionary = {}
var enemy: Dictionary = {}
var balance: int = 0
var balance_max: int = 0
var hearts: int = 5
var max_hearts: int = 5
var energy: int = 3
var energy_per_turn: int = 3
var draw_per_turn: int = 6
var hand_limit: int = 10
var shield: Dictionary = {"num": 0, "den": 1}
var multiplier: int = 1
var hand: Array[String] = []
var draw_pile: Array[String] = []
var discard_pile: Array[String] = []
var phase_index: int = 0
var cycle_idx: int = 0
var absorbed: Dictionary = {"num": 0, "den": 1}
var current_intent_base: Dictionary = {}
var intent_absorbed_applied: Dictionary = {"num": 0, "den": 1}
var current_intent: Dictionary = {}
var played_plays: Array[Dictionary] = []
var turn_number: int = 0
var outcome: String = ""
var perfect_count: int = 0
var over_count: int = 0
var under_count: int = 0
var last_judgment: Dictionary = {}
var log_lines: Array[String] = []
var hinted_cards: Array[int] = []
var hinted_aura: int = -1
var battle_seed: int = -1
var rng := RandomNumberGenerator.new()

var _busy: bool = false
var _ending_turn: bool = false
var _feedback_text: String = ""
var _feedback_color: Color = Color("ffcf5c")

# --- UI 노드 ---
var _floor_label: Label
var _hearts_label: Label
var _energy_label: Label
var _piles_label: Label
var _enemy_view: EnemyView
var _shield_label: Label
var _aura_label: Label
var _feedback_label: Label
var _hand_box: HBoxContainer
var _end_turn_btn: Button
var _hint_btn: Button
var _restart_btn: Button
var _log_labels: Array[Label] = []
var _overlay: Control
var _overlay_title: Label
var _overlay_detail: Label
var _overlay_primary_btn: Button
var _overlay_secondary_btn: Button

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	card_db = CardDB.load_from_file()
	enemy_db = EnemyDB.load_from_file()
	tower_db = TowerDB.load_from_file()
	if not card_db.load_ok or not enemy_db.load_ok or not tower_db.load_ok:
		push_error("Battle: 콘텐츠 데이터를 불러오지 못했습니다")
		return
	max_hearts = tower_db.max_hearts()
	energy_per_turn = tower_db.energy_per_turn()
	draw_per_turn = tower_db.draw_per_turn()
	hand_limit = tower_db.hand_limit()
	_build_ui()
	start_battle(1)

# ============================================================================
# 전투 시작·턴 진행
# ============================================================================

## 새 전투 시작. p_hearts < 0이면 기본 하트, p_deck이 비면 시작 덱.
func start_battle(p_floor: int = 1, p_hearts: int = -1, p_deck: Array = [], p_seed: int = -1) -> void:
	outcome = ""
	_busy = false
	_ending_turn = false
	floor_num = clampi(p_floor, 1, 3)
	floor_def = tower_db.floor_def(floor_num)
	var enemy_id: String = str(floor_def.get("enemy", ""))
	enemy = enemy_db.get_enemy(enemy_id) if not enemy_id.is_empty() else {}
	if enemy.is_empty():
		enemy = enemy_db.get_enemy_for_floor(floor_num)
	if enemy.is_empty():
		push_error("Battle: %d층 적을 찾을 수 없습니다" % floor_num)
		return
	balance_max = int(enemy.get("balance_max", 1))
	balance = balance_max
	hearts = tower_db.starting_hearts() if p_hearts < 0 else clampi(p_hearts, 1, max_hearts)
	energy = energy_per_turn
	shield = Frac.zero()
	multiplier = 1
	absorbed = Frac.zero()
	phase_index = EnemyDB.cycle_index_for_balance(enemy, balance)
	cycle_idx = 0
	turn_number = 1
	perfect_count = 0
	over_count = 0
	under_count = 0
	last_judgment = {}
	log_lines.clear()
	hinted_cards.clear()
	hinted_aura = -1
	_feedback_text = ""
	_feedback_color = COL_GOLD
	played_plays.clear()
	battle_seed = p_seed if p_seed >= 0 else tower_db.default_seed() + floor_num * 1000
	rng.seed = battle_seed

	# 덱 준비: 1층(고정 첫 손패)은 손패를 먼저 덱에서 꺼내고 남은 카드를 섞는다
	var deck_ids: Array = p_deck.duplicate() if not p_deck.is_empty() else card_db.starter_ids()
	hand.clear()
	var pool: Array = deck_ids.duplicate()
	var forced: Array[String] = tower_db.first_hand(floor_num)
	if not forced.is_empty():
		for fid in forced:
			var pos: int = pool.find(fid)
			if pos >= 0:
				hand.append(fid)
				pool.remove_at(pos)
	draw_pile.clear()
	for cid in pool:
		draw_pile.append(str(cid))
	_shuffle_ids(draw_pile)
	discard_pile.clear()
	# 첫 턴 손패가 드로우 장수보다 적으면 채운다 (고정 손패가 없는 층)
	if hand.size() < draw_per_turn:
		_draw_cards(draw_per_turn - hand.size())
	_log("%s 등장! 균형 %d" % [str(enemy.get("name", "")), balance])
	if _overlay != null:
		_overlay.visible = false
	_start_player_turn(true)
	_refresh_all()

func _start_player_turn(is_first: bool) -> void:
	shield = Frac.zero()
	energy = energy_per_turn
	multiplier = 1
	played_plays.clear()
	hinted_cards.clear()
	hinted_aura = -1
	if not is_first:
		_draw_cards(draw_per_turn)
	var base: Dictionary = EnemyDB.intent_at(enemy, balance, cycle_idx)
	var absorbed_before: Dictionary = absorbed.duplicate()
	absorbed = Frac.zero()
	current_intent_base = base
	intent_absorbed_applied = absorbed_before
	current_intent = BattleRules.next_intent(base, absorbed_before)
	emit_signal("player_turn_started", turn_number)

func _draw_cards(count: int) -> Array[String]:
	var drawn: Array[String] = []
	for i in range(count):
		if hand.size() >= hand_limit:
			break
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			draw_pile.append_array(discard_pile)
			discard_pile.clear()
			_shuffle_ids(draw_pile)
		if draw_pile.is_empty():
			break
		var cid: String = draw_pile.pop_back()
		hand.append(cid)
		drawn.append(cid)
	return drawn

func _shuffle_ids(arr: Array[String]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

## 손패에서 카드 1장 사용. 성공하면 true.
func request_play_card(hand_index: int) -> bool:
	if outcome != "" or _busy or _ending_turn:
		return false
	if hand_index < 0 or hand_index >= hand.size():
		return false
	var card_id: String = hand[hand_index]
	var card_data: Dictionary = card_db.get_card(card_id)
	if card_data.is_empty():
		return false
	if int(card_data.get("cost", 0)) > energy:
		_set_feedback("마력이 부족해요!", COL_DANGER)
		return false
	var state: Dictionary = {"shield": shield, "multiplier": multiplier, "energy": energy, "draw_pending": 0}
	var res: Dictionary = BattleRules.apply_card(state, card_data)
	if res.has("error"):
		_set_feedback("지금은 낼 수 없어요", COL_DANGER)
		return false
	var kind: String = str(card_data.get("kind", ""))
	var before_mult: int = multiplier
	hand.remove_at(hand_index)
	energy = int(res.get("energy", energy))
	var drawn_now: Array[String] = []
	if kind == "shield":
		var base_frac := Frac.simplify(int(card_data.get("num", 0)), int(card_data.get("den", 1)))
		var value_frac := Frac.mul(int(card_data.get("num", 0)), int(card_data.get("den", 1)), before_mult)
		played_plays.append({"base": base_frac, "multiplier": before_mult, "value": value_frac})
		var new_shield: Dictionary = res.get("shield", shield)
		shield = new_shield.duplicate()
		multiplier = 1
	elif kind == "aura":
		multiplier = int(res.get("multiplier", 1))
	elif kind == "draw":
		var pending: int = int(res.get("draw_pending", 0))
		drawn_now = _draw_cards(pending)
	# 사용한 카드는 효과가 끝난 뒤 버리기 더미로 (드로우 카드가 자기 자신을 다시 뽑지 않게)
	discard_pile.append(card_id)
	hinted_cards.clear()
	hinted_aura = -1
	_clear_feedback_if_error()
	if kind == "aura":
		_set_feedback("다음 수호 카드를 ×%d로 발동!" % multiplier, COL_GOLD)
	elif kind == "draw" and not drawn_now.is_empty():
		_set_feedback("카드 %d장을 뽑았어요" % drawn_now.size(), COL_MINT)
	_refresh_all()
	emit_signal("card_played", card_data, hand_index)
	return true

## 턴 종료 → 방어 판정 → 다음 턴(또는 승리/패배). 성공하면 true.
func request_end_turn() -> bool:
	if outcome != "" or _busy or _ending_turn:
		return false
	_ending_turn = true
	var defense: Dictionary = BattleRules.resolve_defense(shield, current_intent)
	var result: String = str(defense.get("result", "under"))
	var diff: Dictionary = defense.get("diff", Frac.zero())
	var formula: String = BattleRules.build_formula(played_plays)
	var judgment: Dictionary = {
		"result": result,
		"diff": diff.duplicate(),
		"absorb": (defense.get("absorb", Frac.zero()) as Dictionary).duplicate(),
		"shield": shield.duplicate(),
		"intent": current_intent.duplicate(),
		"formula": formula,
		"turn": turn_number,
		"plays": played_plays.duplicate(true),
	}
	var text := ""
	match result:
		"perfect":
			perfect_count += 1
			balance = maxi(0, balance - 1)
			absorbed = Frac.zero()
			text = "완벽 방어! %s" % formula
			_set_feedback(text, COL_GOLD)
			_log(text)
		"over":
			over_count += 1
			var absorb_frac: Dictionary = defense.get("absorb", Frac.zero())
			absorbed = absorb_frac.duplicate()
			text = "%s 초과 → 다음 공격에 흡수" % Frac.text_f(diff)
			_set_feedback(text, COL_ROSE)
			_log(text)
		_:
			under_count += 1
			hearts = maxi(0, hearts - 1)
			absorbed = Frac.zero()
			text = "%s 부족! (공격 %s vs 방패 %s)" % [Frac.text_f(diff), Frac.text_f(current_intent), Frac.text_f(shield)]
			_set_feedback(text, COL_DANGER)
			_log(text)
	judgment["text"] = text
	judgment["balance_after"] = balance
	judgment["hearts_after"] = hearts
	last_judgment = judgment.duplicate(true)
	_clear_hint_marks()

	if balance <= 0:
		outcome = "victory"
		_refresh_all()
		emit_signal("judgment_resolved", judgment)
		_finish_battle("victory")
		_ending_turn = false
		return true
	if hearts <= 0:
		outcome = "defeat"
		_refresh_all()
		emit_signal("judgment_resolved", judgment)
		_finish_battle("defeat")
		_ending_turn = false
		return true

	# 다음 턴 준비: 남은 손패 버리기, 사이클/페이즈 진행
	for cid in hand:
		discard_pile.append(String(cid))
	hand.clear()
	var new_phase: int = EnemyDB.cycle_index_for_balance(enemy, balance)
	if new_phase != phase_index and new_phase >= 0:
		phase_index = new_phase
		cycle_idx = 0
		var cyc: Dictionary = EnemyDB.cycle_for_balance(enemy, balance)
		if bool(cyc.get("is_awakened", false)):
			var awaken_line: String = str(enemy.get("awaken_line", ""))
			if not awaken_line.is_empty():
				_log(awaken_line)
				_set_feedback(awaken_line, COL_ROSE)
			emit_signal("enemy_awakened", cyc)
	else:
		cycle_idx += 1
	turn_number += 1
	_start_player_turn(false)
	_refresh_all()
	emit_signal("judgment_resolved", judgment)
	_ending_turn = false
	return true

func request_hint() -> void:
	# Phase 3에서 힌트 UI 완성 — 여기서는 필요량만 계산해 안내
	if outcome != "" or _busy:
		return
	var need: Dictionary = Frac.sub_f(current_intent, shield)
	if int(need["num"]) <= 0:
		_set_feedback("이미 방어 준비가 끝났어요! 턴을 종료하세요.", COL_MINT)
		return
	var hand_cards: Array = []
	for cid in hand:
		hand_cards.append(card_db.get_card(String(cid)))
	var res: Dictionary = BattleRules.find_exact_subsets(hand_cards, energy, need)
	_show_hint_result(res, need)

func _show_hint_result(res: Dictionary, need: Dictionary) -> void:
	_clear_hint_marks()
	var status: String = str(res.get("status", "none"))
	if status == "exact":
		var cards_idx: Array = res.get("cards", [])
		for idx in cards_idx:
			hinted_cards.append(int(idx))
		hinted_aura = int(res.get("aura", -1))
		var text: String = _formula_from_hint(res)
		if not Frac.eq_f(need, current_intent):
			text += "  (남은 필요량: %s)" % Frac.text_f(need)
		_set_feedback("힌트: " + text, COL_GOLD)
	elif status == "min_over":
		for idx in (res.get("cards", []) as Array):
			hinted_cards.append(int(idx))
		hinted_aura = int(res.get("aura", -1))
		var total: Dictionary = res.get("total", Frac.zero())
		var excess: Dictionary = res.get("excess", Frac.zero())
		_set_feedback("정확히 막을 수 없어요 — 최소 초과: %s (%s)" % [Frac.text_f(excess), Frac.text_f(total)], COL_ROSE)
	else:
		_set_feedback("이번 손패로는 막을 수 없어요. 하트를 지키는 선택을 해요", COL_DANGER)
	_refresh_hand()

func _formula_from_hint(res: Dictionary) -> String:
	var hand_cards: Array = []
	for cid in hand:
		hand_cards.append(card_db.get_card(String(cid)))
	var cards_idx: Array = res.get("cards", [])
	var aura: int = int(res.get("aura", -1))
	if cards_idx.is_empty():
		return "0"
	# 가장 큰 수호 카드에 오라 배수 적용
	var max_idx: int = -1
	var max_val := Frac.zero()
	for idx in cards_idx:
		var c: Dictionary = hand_cards[int(idx)]
		var v := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
		if max_idx < 0 or Frac.cmp_f(v, max_val) > 0:
			max_val = v
			max_idx = int(idx)
	var parts: PackedStringArray = PackedStringArray()
	for idx in cards_idx:
		var c: Dictionary = hand_cards[int(idx)]
		var base := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
		var mult: int = 1
		if aura >= 0 and int(idx) == max_idx:
			var ac: Dictionary = hand_cards[aura]
			mult = maxi(2, int(ac.get("next_shield_multiplier", 2)))
		if mult > 1:
			parts.append("%s × %d" % [Frac.text_f(base), mult])
		else:
			parts.append(Frac.text_f(base))
	var total_text: String = Frac.text_f(res.get("total", Frac.zero()))
	return "%s = %s" % [" + ".join(parts), total_text]

func _clear_hint_marks() -> void:
	hinted_cards.clear()
	hinted_aura = -1

# ============================================================================
# 종료·재시작
# ============================================================================

func _finish_battle(p_outcome: String) -> void:
	outcome = p_outcome
	_refresh_all()
	_show_end_overlay()
	emit_signal("battle_finished", outcome)

func request_restart() -> void:
	start_battle(1)

func _show_end_overlay() -> void:
	if _overlay == null:
		return
	_overlay.visible = true
	if outcome == "victory":
		_overlay_title.text = "승리!"
		_overlay_title.add_theme_color_override("font_color", COL_GOLD)
		_overlay_detail.text = "%s의 균형을 되찾았어요!\n남은 수정 심장 %d · 클리어 턴 %d · 완벽 방어 %d회" % [str(enemy.get("name", "")), hearts, turn_number, perfect_count]
	else:
		_overlay_title.text = "패배…"
		_overlay_title.add_theme_color_override("font_color", COL_ROSE)
		_overlay_detail.text = "수정 심장이 모두 깨졌어요.\n완벽 방어 %d회 · 과잉 방어 %d회 · 방어 실패 %d회" % [perfect_count, over_count, under_count]
	if _overlay_secondary_btn != null:
		_overlay_secondary_btn.visible = false  # Phase 3에서 보상·타이틀 이동 버튼으로 연결

# ============================================================================
# 입력
# ============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_E:
			request_end_turn()
			get_viewport().set_input_as_handled()
		KEY_H:
			if _hint_btn != null and not _hint_btn.disabled:
				request_hint()
				get_viewport().set_input_as_handled()
		KEY_R:
			request_restart()
			get_viewport().set_input_as_handled()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			var idx: int = int(key.keycode) - int(KEY_1)
			if idx < hand.size():
				request_play_card(idx)
				get_viewport().set_input_as_handled()
		KEY_0:
			if hand.size() >= 10:
				request_play_card(9)
				get_viewport().set_input_as_handled()

# ============================================================================
# UI 구성
# ============================================================================

func _panel_style(bg: Color = COL_PANEL, border: Color = COL_PANEL_BORDER, width: int = 2, radius: int = 16, margin: int = 12) -> StyleBoxFlat:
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

func _button_style(bg: Color, border: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _make_button(text: String, primary: bool = false, font_size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", font_size)
	if primary:
		b.add_theme_stylebox_override("normal", _button_style(COL_GOLD))
		b.add_theme_stylebox_override("hover", _button_style(Color("ffe08a")))
		b.add_theme_stylebox_override("pressed", _button_style(Color("e0b24a")))
		b.add_theme_stylebox_override("focus", _button_style(Color("ffe9ad"), Color.WHITE, 2))
		b.add_theme_stylebox_override("disabled", _button_style(Color("6f6748")))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, COL_INK)
		b.add_theme_color_override("font_disabled_color", Color("cfc7a8"))
	else:
		b.add_theme_stylebox_override("normal", _button_style(Color("2a2340")))
		b.add_theme_stylebox_override("hover", _button_style(Color("3b3560")))
		b.add_theme_stylebox_override("pressed", _button_style(Color("232849"), COL_GOLD, 2))
		b.add_theme_stylebox_override("focus", _button_style(Color("3b3560"), COL_GOLD, 2))
		b.add_theme_stylebox_override("disabled", _button_style(Color("252a4a")))
		for c in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(c, COL_CREAM)
		b.add_theme_color_override("font_pressed_color", COL_GOLD)
		b.add_theme_color_override("font_disabled_color", Color("7f86aa"))
	return b

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = COL_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# 왼쪽 위 HUD
	var hud := PanelContainer.new()
	hud.name = "Hud"
	hud.position = Vector2(16, 14)
	hud.custom_minimum_size = Vector2(252, 0)
	hud.add_theme_stylebox_override("panel", _panel_style())
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	var hud_box := VBoxContainer.new()
	hud_box.add_theme_constant_override("separation", 1)
	hud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hud_box)
	_floor_label = _make_label("1층", 20, COL_GOLD)
	_hearts_label = _make_label("수정 심장 ♥♥♥♥♥", 19, COL_ROSE)
	_energy_label = _make_label("마력 3 / 3", 22, COL_CREAM)
	_piles_label = _make_label("뽑을 카드 0 · 버린 카드 0", 14, COL_MUTED)
	for l in [_floor_label, _hearts_label, _energy_label, _piles_label]:
		hud_box.add_child(l)

	# 적 화면 (상단 가운데)
	_enemy_view = EnemyView.new()
	_enemy_view.name = "EnemyView"
	_enemy_view.anchor_left = 0.5
	_enemy_view.anchor_right = 0.5
	_enemy_view.offset_left = -340.0
	_enemy_view.offset_right = 340.0
	_enemy_view.offset_top = 40.0
	_enemy_view.offset_bottom = 324.0
	add_child(_enemy_view)

	# 방패 합계 패널
	var shield_panel := PanelContainer.new()
	shield_panel.name = "ShieldPanel"
	shield_panel.anchor_left = 0.5
	shield_panel.anchor_right = 0.5
	shield_panel.offset_left = -230.0
	shield_panel.offset_right = 230.0
	shield_panel.offset_top = 318.0
	shield_panel.offset_bottom = 382.0
	shield_panel.add_theme_stylebox_override("panel", _panel_style(Color("141833"), Color("3f8f7a"), 2, 20, 8))
	shield_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shield_panel)
	var shield_box := HBoxContainer.new()
	shield_box.alignment = BoxContainer.ALIGNMENT_CENTER
	shield_box.add_theme_constant_override("separation", 18)
	shield_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield_panel.add_child(shield_box)
	_shield_label = _make_label("방패 0", 34, COL_MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_shield_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_aura_label = _make_label("", 18, COL_GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_aura_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shield_box.add_child(_shield_label)
	shield_box.add_child(_aura_label)

	# 판정·힌트 피드백
	_feedback_label = _make_label("", 23, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_feedback_label.anchor_left = 0.0
	_feedback_label.anchor_right = 1.0
	_feedback_label.offset_left = 280.0
	_feedback_label.offset_right = -280.0
	_feedback_label.offset_top = 386.0
	_feedback_label.offset_bottom = 430.0
	_feedback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback_label.clip_text = false
	_feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feedback_label)

	# 전투 기록 (왼쪽)
	var log_panel := PanelContainer.new()
	log_panel.name = "LogPanel"
	log_panel.position = Vector2(16, 176)
	log_panel.custom_minimum_size = Vector2(244, 0)
	log_panel.add_theme_stylebox_override("panel", _panel_style(Color("151936"), Color("2c345e"), 2, 14, 10))
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(log_panel)
	var log_box := VBoxContainer.new()
	log_box.add_theme_constant_override("separation", 4)
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.add_child(log_box)
	log_box.add_child(_make_label("전투 기록", 15, COL_GOLD))
	for i in range(5):
		var line := _make_label("", 13, COL_MUTED)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(222, 0)
		log_box.add_child(line)
		_log_labels.append(line)

	# 손패 (아래 가운데)
	_hand_box = HBoxContainer.new()
	_hand_box.name = "Hand"
	_hand_box.anchor_left = 0.0
	_hand_box.anchor_right = 1.0
	_hand_box.anchor_top = 1.0
	_hand_box.anchor_bottom = 1.0
	_hand_box.offset_left = 18.0
	_hand_box.offset_right = -168.0
	_hand_box.offset_top = -230.0
	_hand_box.offset_bottom = -12.0
	_hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_hand_box.add_theme_constant_override("separation", 6)
	add_child(_hand_box)

	# 오른쪽 아래 버튼
	var buttons := VBoxContainer.new()
	buttons.name = "Buttons"
	buttons.anchor_left = 1.0
	buttons.anchor_right = 1.0
	buttons.anchor_top = 1.0
	buttons.anchor_bottom = 1.0
	buttons.offset_left = -154.0
	buttons.offset_right = -14.0
	buttons.offset_top = -212.0
	buttons.offset_bottom = -16.0
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	add_child(buttons)
	_end_turn_btn = _make_button("턴 종료 (E)", true, 19)
	_end_turn_btn.custom_minimum_size = Vector2(0, 56)
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	buttons.add_child(_end_turn_btn)
	_hint_btn = _make_button("힌트 (H)", false, 17)
	_hint_btn.pressed.connect(_on_hint_pressed)
	buttons.add_child(_hint_btn)
	_restart_btn = _make_button("다시 시작 (R)", false, 16)
	_restart_btn.pressed.connect(_on_restart_pressed)
	buttons.add_child(_restart_btn)

	# 승리/패배 오버레이
	_overlay = Control.new()
	_overlay.name = "EndOverlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.12, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(dim)
	var card := PanelContainer.new()
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -310.0
	card.offset_right = 310.0
	card.offset_top = -190.0
	card.offset_bottom = 190.0
	card.add_theme_stylebox_override("panel", _panel_style(Color("20264a"), COL_GOLD, 3, 24, 26))
	_overlay.add_child(card)
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)
	_overlay_title = _make_label("", 40, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	vbox.add_child(_overlay_title)
	_overlay_detail = _make_label("", 21, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_overlay_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_overlay_detail)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	vbox.add_child(spacer)
	_overlay_primary_btn = _make_button("다시 시작 (R)", true, 22)
	_overlay_primary_btn.custom_minimum_size = Vector2(260, 56)
	_overlay_primary_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_overlay_primary_btn.pressed.connect(_on_restart_pressed)
	vbox.add_child(_overlay_primary_btn)
	_overlay_secondary_btn = _make_button("타이틀로", false, 18)
	_overlay_secondary_btn.custom_minimum_size = Vector2(260, 46)
	_overlay_secondary_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_overlay_secondary_btn.visible = false
	vbox.add_child(_overlay_secondary_btn)

func _on_end_turn_pressed() -> void:
	request_end_turn()

func _on_hint_pressed() -> void:
	request_hint()

func _on_restart_pressed() -> void:
	request_restart()

func _on_card_pressed(view: CardView) -> void:
	request_play_card(view.hand_index)

# ============================================================================
# UI 갱신
# ============================================================================

func _set_feedback(text: String, color: Color) -> void:
	_feedback_text = text
	_feedback_color = color
	if _feedback_label != null:
		_feedback_label.text = text
		_feedback_label.add_theme_color_override("font_color", color)

func _clear_feedback_if_error() -> void:
	if _feedback_color == COL_DANGER:
		_feedback_text = ""
		_feedback_color = COL_GOLD
		if _feedback_label != null:
			_feedback_label.text = ""
			_feedback_label.add_theme_color_override("font_color", COL_GOLD)

func _log(text: String) -> void:
	if text.is_empty():
		return
	log_lines.append(text)
	while log_lines.size() > 5:
		log_lines.pop_front()

func _hearts_text() -> String:
	var s := ""
	for i in range(max_hearts):
		s += "♥ " if i < hearts else "♡ "
	return "수정 심장 " + s.strip_edges()

func _refresh_all() -> void:
	_refresh_hud()
	_refresh_enemy()
	_refresh_hand()
	_refresh_log()
	_refresh_buttons()

func _refresh_hud() -> void:
	if _floor_label == null:
		return
	_floor_label.text = str(floor_def.get("name", "%d층" % floor_num))
	_hearts_label.text = _hearts_text()
	_hearts_label.add_theme_color_override("font_color", COL_DANGER if hearts <= 1 else COL_ROSE)
	_energy_label.text = "마력 %d / %d" % [energy, energy_per_turn]
	_energy_label.add_theme_color_override("font_color", COL_GOLD if energy > 0 else COL_MUTED)
	_piles_label.text = "뽑을 카드 %d · 버린 카드 %d" % [draw_pile.size(), discard_pile.size()]
	var shield_num: int = int(shield.get("num", 0))
	_shield_label.text = "방패 %s" % (Frac.text_f(shield) if shield_num > 0 else "0")
	if multiplier > 1:
		_aura_label.text = "다음 수호 카드 ×%d" % multiplier
	else:
		_aura_label.text = ""

func _refresh_enemy() -> void:
	if _enemy_view == null or enemy.is_empty():
		return
	var awakened: bool = EnemyDB.is_awakened_cycle(enemy, balance) and phase_index > 0
	_enemy_view.setup(enemy, balance, current_intent_base, intent_absorbed_applied, current_intent, awakened)

func _refresh_hand() -> void:
	if _hand_box == null:
		return
	for child in _hand_box.get_children():
		_hand_box.remove_child(child)
		child.queue_free()
	var n: int = hand.size()
	if n == 0:
		return
	var avail: float = maxf(560.0, size.x - 190.0)
	var gap: float = 6.0
	var card_w: float = clampf((avail - gap * float(n - 1)) / float(n), 98.0, 150.0)
	var card_h: float = round(card_w * 1.42)
	for i in range(n):
		var cid: String = hand[i]
		var card_data: Dictionary = card_db.get_card(cid)
		var view := CardView.new()
		view.name = "Card%d" % i
		view.custom_minimum_size = Vector2(card_w, card_h)
		view.size_flags_vertical = Control.SIZE_SHRINK_END
		view.setup(card_data, i, int(card_data.get("cost", 0)) <= energy and outcome == "")
		view.set_state(false, hinted_cards.has(i))
		view.pressed.connect(_on_card_pressed)
		_hand_box.add_child(view)
	if _feedback_label != null:
		_feedback_label.text = _feedback_text
		_feedback_label.add_theme_color_override("font_color", _feedback_color)

func _refresh_log() -> void:
	var count: int = _log_labels.size()
	for i in range(count):
		var idx: int = log_lines.size() - 1 - i
		if idx >= 0:
			_log_labels[i].text = str(log_lines[idx])
			_log_labels[i].add_theme_color_override("font_color", COL_CREAM if i == 0 else COL_MUTED)
		else:
			_log_labels[i].text = ""

func _refresh_buttons() -> void:
	if _end_turn_btn == null:
		return
	_end_turn_btn.disabled = outcome != "" or _ending_turn
	_hint_btn.disabled = outcome != "" or _ending_turn
	_restart_btn.disabled = _ending_turn
