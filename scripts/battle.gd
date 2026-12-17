extends Control
## 전투 컨트롤러 — 규칙 연결·런 흐름·힌트·입력 조정.
## 화면 구성은 BattleHud / BattleHandView / BattleDialogue / BattleOverlays / BattlePauseMenu로 분리했다.

signal card_played(card: Dictionary, hand_index: int)
signal judgment_resolved(judgment: Dictionary)
signal player_turn_started(p_turn: int)
signal enemy_awakened(cycle: Dictionary)
signal battle_finished(p_outcome: String)
signal hint_shown(result: Dictionary)

const COL_CREAM := Color("fff4d6")
const COL_INK := Color("2a2340")
const COL_GOLD := Color("ffcf5c")
const COL_MINT := Color("7ef0c0")
const COL_ROSE := Color("ff7a9c")
const COL_MUTED := Color("9aa0c0")
const COL_DANGER := Color("ef6b6b")
const SCENE_BATTLE := "res://scenes/battle.tscn"
const SCENE_TITLE := "res://scenes/title.tscn"
const SETTINGS_SCENE := preload("res://scenes/settings.tscn")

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
var hints_used_battle: int = 0
var consecutive_fails: int = 0
var sum_keys_battle: Array[String] = []
var miss_log: Array[Dictionary] = []
var last_judgment: Dictionary = {}
var log_lines: Array[String] = []
var hinted_cards: Array[int] = []
var hinted_aura: int = -1
var battle_seed: int = -1
var hint_idle_seconds: float = 10.0
var hint_idle_timer: float = 0.0
var hint_auto_count: int = 0
var run_mode: bool = false
var reward_offer: Array[String] = []
var rng := RandomNumberGenerator.new()

var _busy: bool = false
var _ending_turn: bool = false
var _pending_fail_hint: bool = false
var _reward_choice_pending: bool = false
var _pause_open: bool = false
var _selected_index: int = 0
var _progressive_hint_shown: bool = false
var _phase2_seen_keys: Dictionary = {}
var _phase2_pending_key: String = ""
var reward_tip_delay: float = 2.9

# --- 화면 컴포넌트 ---
var hud: BattleHud
var hand_view: BattleHandView
var dialogue: BattleDialogue
var overlays: BattleOverlays
var pause_menu: BattlePauseMenu
var _sodam: Sodam
var _settings_panel: Control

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
	hint_idle_seconds = tower_db.hint_idle_seconds()
	_setup_components()
	enemy_awakened.connect(_on_enemy_awakened)
	# 런 상태와 연결 (타이틀을 거치지 않고 이 씬을 바로 실행해도 시작 덱으로 런을 만든다)
	RunState.card_db = card_db
	RunState.enemy_db = enemy_db
	RunState.tower_db = tower_db
	RunState.max_hearts = max_hearts
	run_mode = true
	RunState.ensure_run()
	start_battle(RunState.floor_num, RunState.hearts, RunState.deck, RunState.floor_seed())
	_show_floor_banner()
	SettingsData.apply_text_scale(self)
	Feel.wire_buttons(self)
	if _sodam != null:
		_sodam.set_base_state("worry" if hearts <= 1 else "think")

func _setup_components() -> void:
	hud = BattleHud.new()
	add_child(hud)
	hand_view = BattleHandView.new()
	add_child(hand_view)
	hand_view.setup(card_db)
	_sodam = Sodam.new()
	_sodam.name = "Sodam"
	_sodam.anchor_left = 1.0
	_sodam.anchor_right = 1.0
	_sodam.offset_left = -226.0
	_sodam.offset_right = -18.0
	_sodam.offset_top = 148.0
	_sodam.offset_bottom = 396.0
	add_child(_sodam)
	dialogue = BattleDialogue.new()
	add_child(dialogue)
	overlays = BattleOverlays.new()
	add_child(overlays)
	pause_menu = BattlePauseMenu.new()
	add_child(pause_menu)
	_settings_panel = SETTINGS_SCENE.instantiate()
	_settings_panel.name = "SettingsPanel"
	add_child(_settings_panel)

	hud.end_turn_pressed.connect(_on_end_turn_pressed)
	hud.hint_pressed.connect(_on_hint_pressed)
	hud.restart_pressed.connect(_on_restart_pressed)
	hand_view.card_requested.connect(_on_hand_card_requested)
	overlays.reward_selected.connect(_on_reward_card_selected)
	overlays.play_again_pressed.connect(_on_play_again)
	overlays.go_title_pressed.connect(_on_go_title)
	overlays.retry_floor_pressed.connect(_on_retry_floor)
	overlays.restart_begin_pressed.connect(_on_restart_from_begin)
	overlays.restart_pressed.connect(request_restart)
	pause_menu.info_requested.connect(_show_pause_info)
	pause_menu.retry_requested.connect(_on_pause_retry)
	pause_menu.settings_requested.connect(_on_pause_settings)
	pause_menu.title_requested.connect(_on_pause_title)
	pause_menu.closed.connect(_on_pause_closed)
	_sodam.clicked.connect(_on_sodam_clicked)

func _process(delta: float) -> void:
	if outcome != "" or _busy or _ending_turn or _pause_open:
		return
	if overlays != null and overlays.is_open():
		return
	if _settings_panel != null and _settings_panel.visible:
		return
	if turn_number <= 0 or hand.is_empty():
		return
	# 도전 모드는 자동 힌트가 없고, 힌트를 모두 쓰면 자동 힌트를 멈춘다
	if run_mode and has_node("/root/RunState") and RunState.is_challenge():
		return
	if run_mode and has_node("/root/RunState") and RunState.hints_remaining == 0:
		return
	# 10초 idle 힌트 — 마우스 hover/이동은 이 타이머를 건드리지 않는다
	hint_idle_timer += delta
	if hint_idle_timer >= hint_idle_seconds:
		hint_idle_timer = 0.0
		hint_auto_count += 1
		request_hint(false, true)

# ============================================================================
# 전투 시작·턴 진행
# ============================================================================

## 새 전투 시작. p_hearts < 0이면 기본 하트, p_deck이 비면 시작 덱.
func start_battle(p_floor: int = 1, p_hearts: int = -1, p_deck: Array = [], p_seed: int = -1) -> void:
	outcome = ""
	_busy = false
	_ending_turn = false
	_pending_fail_hint = false
	_reward_choice_pending = false
	floor_num = clampi(p_floor, 1, tower_db.floor_count())
	floor_def = tower_db.floor_def(floor_num)
	var enemy_id: String = str(floor_def.get("enemy", ""))
	enemy = enemy_db.get_enemy(enemy_id) if not enemy_id.is_empty() else {}
	if enemy.is_empty():
		enemy = enemy_db.get_enemy_for_floor(floor_num)
	if enemy.is_empty():
		push_error("Battle: %d층 적을 찾을 수 없습니다" % floor_num)
		return
	SaveGame.mark_seen_intro(str(enemy.get("id", "")))
	balance_max = int(enemy.get("balance_max", 1))
	balance = balance_max
	if run_mode and has_node("/root/RunState") and RunState.active:
		max_hearts = maxi(tower_db.max_hearts(), RunState.max_hearts)
	else:
		max_hearts = tower_db.max_hearts()
	hearts = (RunState.hearts if run_mode and has_node("/root/RunState") and RunState.active else tower_db.starting_hearts()) if p_hearts < 0 else clampi(p_hearts, 1, max_hearts)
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
	hints_used_battle = 0
	consecutive_fails = 0
	sum_keys_battle.clear()
	miss_log.clear()
	last_judgment = {}
	log_lines.clear()
	hinted_cards.clear()
	hinted_aura = -1
	hint_idle_timer = 0.0
	reward_offer.clear()
	played_plays.clear()
	_progressive_hint_shown = false
	_phase2_seen_keys.clear()
	_phase2_pending_key = ""
	battle_seed = p_seed if p_seed >= 0 else tower_db.default_seed() + floor_num * 1000
	rng.seed = battle_seed

	var deck_ids: Array = p_deck.duplicate() if not p_deck.is_empty() else card_db.starter_ids()
	hand.clear()
	hand_view.reset()
	var pool: Array = deck_ids.duplicate()
	var forced: Array[String] = tower_db.first_hand(floor_num)
	if not forced.is_empty():
		for fid in forced:
			var pos: int = pool.find(fid)
			if pos >= 0:
				hand.append(fid)
				hand_view.add_uid()
				pool.remove_at(pos)
	draw_pile.clear()
	for cid in pool:
		draw_pile.append(str(cid))
	_shuffle_ids(draw_pile)
	discard_pile.clear()
	if hand.size() < draw_per_turn:
		_draw_cards(draw_per_turn - hand.size())
	_log("%s 등장! 균형 %d" % [str(enemy.get("name", "")), balance])
	overlays.hide_overlay()
	overlays.hide_toast()
	pause_menu.reset()
	dialogue.reset_for_battle()
	_pause_open = false
	_selected_index = 0
	_set_feedback("", COL_GOLD)
	_start_player_turn(true)
	_refresh_all(false)
	if run_mode and has_node("/root/RunState") and not RunState.pending_card_tip.is_empty():
		_schedule_reward_tip()

func _schedule_reward_tip() -> void:
	if reward_tip_delay > 0.0:
		await get_tree().create_timer(reward_tip_delay).timeout
	else:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	if not run_mode or not has_node("/root/RunState"):
		return
	if RunState.pending_card_tip.is_empty():
		return
	if outcome != "" or turn_number != 1:
		RunState.take_pending_card_tip()
		return
	if _pause_open or overlays.is_open() or (_settings_panel != null and _settings_panel.visible):
		_schedule_reward_tip()
		return
	var cid: String = RunState.take_pending_card_tip()
	var card: Dictionary = card_db.get_card(cid)
	if card.is_empty() or dialogue == null:
		return
	dialogue.show_reward_tip(card)
	if _sodam != null:
		_sodam.react("think", 1.4)

func _start_player_turn(is_first: bool) -> void:
	shield = Frac.zero()
	energy = energy_per_turn
	multiplier = 1
	played_plays.clear()
	hinted_cards.clear()
	hinted_aura = -1
	hint_idle_timer = 0.0
	_progressive_hint_shown = false
	_selected_index = 0
	if not is_first:
		_draw_cards(draw_per_turn)
	var base: Dictionary = EnemyDB.intent_at(enemy, balance, cycle_idx)
	var absorbed_before: Dictionary = absorbed.duplicate()
	absorbed = Frac.zero()
	current_intent_base = base
	intent_absorbed_applied = absorbed_before
	current_intent = BattleRules.next_intent(base, absorbed_before)
	# 보스 각성(2페) 의도가 처음 나오면 그 첫 시도 결과를 전이 지표로 기록할 준비
	_phase2_pending_key = ""
	if run_mode and has_node("/root/RunState") and EnemyDB.is_awakened_cycle(enemy, balance):
		var pkey: String = Frac.key(int(base.get("num", 0)), int(base.get("den", 1)))
		if not _phase2_seen_keys.has(pkey):
			_phase2_seen_keys[pkey] = true
			_phase2_pending_key = pkey
	if _sodam != null:
		_sodam.set_base_state("worry" if hearts <= 1 else "think")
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
		hand_view.add_uid()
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
	if outcome != "" or _busy or _ending_turn or overlays.is_open() or _pause_open:
		return false
	if hand_index < 0 or hand_index >= hand.size():
		return false
	var card_id: String = hand[hand_index]
	var card_data: Dictionary = card_db.get_card(card_id)
	if card_data.is_empty():
		return false
	if int(card_data.get("cost", 0)) > energy:
		_set_feedback("마력이 부족해요!", COL_DANGER)
		Feel.card_refused(Vector2(640, 336))
		if _sodam != null:
			_sodam.react("worry", 0.6)
		return false
	var ghost_rect: Rect2 = _hand_card_rect(hand_index)
	var state: Dictionary = {"shield": shield, "multiplier": multiplier, "energy": energy, "draw_pending": 0}
	var res: Dictionary = BattleRules.apply_card(state, card_data)
	if res.has("error"):
		_set_feedback("지금은 낼 수 없어요", COL_DANGER)
		Feel.card_refused(Vector2(640, 336))
		return false
	var kind: String = str(card_data.get("kind", ""))
	var before_mult: int = multiplier
	hand.remove_at(hand_index)
	hand_view.remove_uid_at(hand_index)
	energy = int(res.get("energy", energy))
	var drawn_now: Array[String] = []
	if kind == "shield":
		var base_frac := Frac.simplify(int(card_data.get("num", 0)), int(card_data.get("den", 1)))
		var value_frac := Frac.mul(int(card_data.get("num", 0)), int(card_data.get("den", 1)), before_mult)
		played_plays.append({"base": base_frac, "multiplier": before_mult, "value": value_frac})
		var new_shield: Dictionary = res.get("shield", shield)
		shield = new_shield.duplicate()
		multiplier = 1
		Feel.card_shield_cast(Vector2(640, 336), "방패 %s" % Frac.text_f(shield), before_mult > 1)
		# 이전 힌트 문구가 남아 있지 않도록 지금 만든 방패 합계로 바꾼다
		_set_feedback("방패 %s" % Frac.text_f(shield), COL_MINT)
		hud.pulse_magic_circle(0.8)
		if _sodam != null:
			_sodam.react("cast", 0.45)
	elif kind == "aura":
		multiplier = int(res.get("multiplier", 1))
		Feel.card_aura_cast(Vector2(640, 336), multiplier)
		hud.pulse_magic_circle(0.55)
		if _sodam != null:
			_sodam.react("cast", 0.45)
	elif kind == "draw":
		var pending: int = int(res.get("draw_pending", 0))
		drawn_now = _draw_cards(pending)
		Feel.card_draw(Vector2(640, 520), drawn_now.size())
		if _sodam != null:
			_sodam.react("cast", 0.4)
	discard_pile.append(card_id)
	# 카드를 낸 뒤 선택 테두리를 다음 카드로 자동 이동
	_selected_index = clampi(hand_index, 0, maxi(0, hand.size() - 1)) if not hand.is_empty() else 0
	_progressive_hint_shown = false
	_fly_card_ghost(ghost_rect, card_data, kind)
	hinted_cards.clear()
	hinted_aura = -1
	hint_idle_timer = 0.0
	_clear_feedback_if_error()
	if kind == "aura":
		_set_feedback("다음 수호 카드를 ×%d로 발동!" % multiplier, COL_GOLD)
	elif kind == "draw" and not drawn_now.is_empty():
		_set_feedback("카드 %d장을 뽑았어요" % drawn_now.size(), COL_MINT)
	_refresh_all()
	if has_node("/root/BalanceMetrics"):
		BalanceMetrics.record_card_played(card_id)
	emit_signal("card_played", card_data, hand_index)
	return true

## 손패 카드의 화면 사각형 (카드 날아가는 연출용)
func _hand_card_rect(hand_index: int) -> Rect2:
	if hand_view == null:
		return Rect2()
	return hand_view.card_rect(hand_index, self)

## 사용한 카드가 방패 마법진으로 날아가는 연출 (상태·손패는 이미 갱신된 뒤)
func _fly_card_ghost(rect: Rect2, card_data: Dictionary, kind: String) -> void:
	if not Feel.effects_on() or rect.size.x <= 1.0:
		return
	var ghost := CardView.new()
	ghost.name = "FlyingCard"
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.z_index = 30
	ghost.position = rect.position
	ghost.size = rect.size
	ghost.pivot_offset = rect.size * 0.5
	add_child(ghost)
	ghost.setup(card_data, -1, true)
	var target_pos: Vector2 = Vector2(640.0 - rect.size.x * 0.2, 336.0 - rect.size.y * 0.2)
	var target_scale: float = 0.40 if kind == "shield" else (0.55 if kind == "aura" else 0.72)
	var tilt: float = -0.18 if kind == "shield" else 0.14
	var t := ghost.create_tween()
	t.set_parallel(true)
	t.tween_property(ghost, "position", target_pos, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(ghost, "scale", Vector2(target_scale, target_scale), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(ghost, "rotation", tilt, 0.24)
	t.tween_property(ghost, "modulate:a", 0.0, 0.24).set_delay(0.06)
	t.chain().tween_callback(ghost.queue_free)

## 턴 종료 → 방어 판정 → 다음 턴(또는 승리/패배·보상·결과). 성공하면 true.
func request_end_turn() -> bool:
	if outcome != "" or _busy or _ending_turn or overlays.is_open() or _pause_open:
		return false
	if hand.is_empty() and played_plays.is_empty():
		# 빈 손으로 턴 종료도 허용 (0 방패)
		pass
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
			consecutive_fails = 0
			balance = maxi(0, balance - 1)
			absorbed = Frac.zero()
			text = "완벽 방어! %s" % formula
			var perfect_step: String = BattleRules.conversion_line(played_plays) if SettingsData.show_steps else ""
			var perfect_feedback: String = text if perfect_step.is_empty() else "%s\n%s" % [text, perfect_step]
			_set_feedback(perfect_feedback, COL_GOLD)
			_log(text)
			Feel.speak(perfect_feedback)
			var sum_key: String = BattleRules.build_sum_key(played_plays)
			if not sum_key.is_empty():
				if not sum_keys_battle.has(sum_key):
					sum_keys_battle.append(sum_key)
				SaveGame.discover_sum(sum_key)
			hud.enemy_view.react("perfect")
			hud.pulse_magic_circle(1.25)
			if _sodam != null:
				_sodam.react("cheer", 1.0)
			Feel.perfect_guard(hud.camera, Vector2(640, 168), Vector2(640, 336), formula)
		"over":
			over_count += 1
			var absorb_frac: Dictionary = defense.get("absorb", Frac.zero())
			absorbed = absorb_frac.duplicate()
			text = "%s 초과 → 다음 공격에 흡수" % Frac.text_f(diff)
			var over_gap: String = BattleRules.explain_gap(shield, current_intent, SettingsData.show_steps)
			var over_feedback: String = text if over_gap.is_empty() else "%s\n%s" % [text, over_gap]
			_set_feedback(over_feedback, COL_ROSE)
			_log(text)
			Feel.speak(over_feedback)
			miss_log.append({"result": "over", "intent": current_intent.duplicate(), "shield": shield.duplicate(), "diff": diff.duplicate()})
			if run_mode and not RunState.first_over_seen:
				RunState.first_over_seen = true
				_show_speech("first_over", 3.8)
			hud.pulse_magic_circle(0.35)
			if _sodam != null:
				_sodam.react("worry", 0.85)
			Feel.over_defend(hud.camera, Vector2(640, 300), "%s 초과 → 흡수" % Frac.text_f(diff))
		_:
			under_count += 1
			consecutive_fails += 1
			hearts = maxi(0, hearts - 1)
			absorbed = Frac.zero()
			text = "%s 부족! (공격 %s vs 방패 %s)" % [Frac.text_f(diff), Frac.text_f(current_intent), Frac.text_f(shield)]
			var under_gap: String = BattleRules.explain_gap(shield, current_intent, SettingsData.show_steps)
			var under_feedback: String = text if under_gap.is_empty() else "%s\n%s" % [text, under_gap]
			_set_feedback(under_feedback, COL_DANGER)
			_log(text)
			Feel.speak(under_feedback)
			miss_log.append({"result": "under", "intent": current_intent.duplicate(), "shield": shield.duplicate(), "diff": diff.duplicate()})
			if consecutive_fails >= 2 and consecutive_fails % 2 == 0:
				_pending_fail_hint = true
			if _sodam != null:
				_sodam.react("worry", 0.95)
			Feel.fail_defend(hud.camera, Vector2(640, 300), "%s 부족!" % Frac.text_f(diff))
			if hud.hearts_label != null:
				Feel.flash(hud.hearts_label, Color(2.6, 0.75, 0.75, 1.0))
	judgment["text"] = text
	judgment["balance_after"] = balance
	judgment["hearts_after"] = hearts
	last_judgment = judgment.duplicate(true)
	_clear_hint_marks()
	hint_idle_timer = 0.0
	_progressive_hint_shown = false
	if has_node("/root/BalanceMetrics"):
		BalanceMetrics.record_intent(Frac.key(int(current_intent.get("num", 0)), int(current_intent.get("den", 1))), result)
	# 보스 2페 의도 첫 등장 시 첫 시도 결과 기록
	if not _phase2_pending_key.is_empty():
		if run_mode and has_node("/root/RunState"):
			RunState.record_phase2_attempt(result == "perfect")
		if has_node("/root/BalanceMetrics"):
			BalanceMetrics.record_phase2(result == "perfect")
		_phase2_pending_key = ""

	if balance <= 0:
		outcome = "victory"
		hud.enemy_view.react("defeat")
		if _sodam != null:
			_sodam.react("cheer", 2.2)
		Feel.victory(hud.camera, Vector2(640, 330))
		_ending_turn = false
		_refresh_all()
		emit_signal("judgment_resolved", judgment)
		_handle_victory()
		return true
	if hearts <= 0:
		outcome = "defeat"
		hud.enemy_view.react("defeat")
		Feel.defeat(hud.camera)
		_ending_turn = false
		_refresh_all()
		emit_signal("judgment_resolved", judgment)
		_handle_defeat()
		return true

	# 다음 턴 준비: 남은 손패 버리기, 사이클/페이즈 진행
	for cid in hand:
		discard_pile.append(String(cid))
	hand.clear()
	hand_view.clear_uids()
	var new_phase: int = EnemyDB.cycle_index_for_balance(enemy, balance)
	if new_phase != phase_index and new_phase >= 0:
		phase_index = new_phase
		cycle_idx = 0
		var cyc: Dictionary = EnemyDB.cycle_for_balance(enemy, balance)
		if bool(cyc.get("is_awakened", false)):
			emit_signal("enemy_awakened", cyc)
	else:
		cycle_idx += 1
	turn_number += 1
	_start_player_turn(false)
	# 버튼 활성 상태를 갱신하기 전에 턴 종료 처리가 끝났음을 표시한다
	# (순서가 바뀌면 턴 종료·힌트·다시 도전 버튼이 비활성으로 남는다)
	_ending_turn = false
	_refresh_all()
	emit_signal("judgment_resolved", judgment)
	if _pending_fail_hint:
		_pending_fail_hint = false
		request_hint(true, false)
	return true

# ============================================================================
# 힌트
# ============================================================================

## 힌트 표시. explain=true면 연속 실패 뒤 소담 설명 톤, auto=true면 10초 idle 자동 힌트.
## 설정 hint_progressive면 같은 턴 첫 힌트는 1단계 넛지(카드 1장), 두 번째 힌트는 전체 조합을 보여 준다.
func request_hint(explain: bool = false, auto: bool = false) -> bool:
	if outcome != "" or _busy or _ending_turn or overlays.is_open() or _pause_open:
		return false
	hint_idle_timer = 0.0
	var need: Dictionary = Frac.sub_f(current_intent, shield)
	if int(need.get("num", 0)) <= 0:
		_set_feedback("이미 방어 준비가 끝났어요! 턴을 종료하세요.", COL_MINT)
		return false
	if run_mode and has_node("/root/RunState") and RunState.hint_limit() >= 0 and int(RunState.hints_remaining) <= 0:
		_set_feedback("힌트를 모두 썼어요 (도전 모드 2회). 이제 직접 조합해 봐!", COL_DANGER)
		return false
	var hand_cards: Array = []
	for cid in hand:
		hand_cards.append(card_db.get_card(String(cid)))
	var res: Dictionary = BattleRules.find_exact_subsets(hand_cards, energy, need)
	if run_mode and has_node("/root/RunState"):
		if not RunState.use_hint():
			_set_feedback("힌트를 모두 썼어요 (도전 모드 2회). 이제 직접 조합해 봐!", COL_DANGER)
			return false
	hints_used_battle += 1
	if has_node("/root/BalanceMetrics"):
		var diff_key: String = str(RunState.difficulty) if (run_mode and has_node("/root/RunState")) else "standard"
		BalanceMetrics.record_hint(diff_key)
	var status: String = str(res.get("status", "none"))
	var progressive_first: bool = SettingsData.hint_progressive and not explain and not _progressive_hint_shown and status != "none"
	if progressive_first:
		_progressive_hint_shown = true
		_show_progressive_nudge(res, hand_cards)
		_refresh_buttons()
		var nudge_event: Dictionary = res.duplicate(true)
		nudge_event["stage"] = 1
		emit_signal("hint_shown", nudge_event)
		return true
	_progressive_hint_shown = true
	_show_hint_result(res, need, explain, hand_cards)
	_refresh_buttons()
	if auto:
		pass
	emit_signal("hint_shown", res)
	return true

func _show_progressive_nudge(res: Dictionary, hand_cards: Array) -> void:
	_clear_hint_marks()
	var cards_idx: Array = res.get("cards", [])
	if cards_idx.is_empty():
		return
	var best_idx: int = int(cards_idx[0])
	var best_val := Frac.zero()
	for raw_idx in cards_idx:
		var idx: int = int(raw_idx)
		if idx < 0 or idx >= hand_cards.size():
			continue
		var c: Dictionary = hand_cards[idx]
		var v := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
		if Frac.cmp_f(v, best_val) > 0:
			best_val = v
			best_idx = idx
	hinted_cards.append(best_idx)
	hinted_aura = -1
	var base := Frac.simplify(int((hand_cards[best_idx] as Dictionary).get("num", 0)), int((hand_cards[best_idx] as Dictionary).get("den", 1)))
	var text: String = "1단계 힌트: %s 카드부터 살펴봐. 분모를 같게 맞출 수 있을까?\n한 번 더 누르면 전체 조합을 보여 줄게." % Frac.text_f(base)
	_set_feedback(text, COL_GOLD)
	Feel.hint_ping(Vector2(640, 336))
	Feel.speak(text)
	if _sodam != null:
		_sodam.react("think", 0.8)
	_refresh_hand(false)

func _show_hint_result(res: Dictionary, need: Dictionary, explain: bool = false, hand_cards: Array = []) -> void:
	_clear_hint_marks()
	var prefix: String = "" if explain else "힌트: "
	var status: String = str(res.get("status", "none"))
	if status == "exact":
		for idx in (res.get("cards", []) as Array):
			hinted_cards.append(int(idx))
		hinted_aura = int(res.get("aura", -1))
		var text: String = _formula_from_result(hand_cards, res)
		if not Frac.eq_f(need, current_intent):
			text += " (남은 필요량: %s)" % Frac.text_f(need)
		if SettingsData.show_steps:
			var step: String = BattleRules.conversion_line(_plays_from_result(hand_cards, res))
			if not step.is_empty():
				text += "\n" + step
		_set_feedback(prefix + text, COL_GOLD)
		Feel.speak(prefix + text)
		Feel.hint_ping(Vector2(640, 336))
		if _sodam != null:
			_sodam.react("think", 0.8)
	elif status == "min_over":
		for idx in (res.get("cards", []) as Array):
			hinted_cards.append(int(idx))
		hinted_aura = int(res.get("aura", -1))
		var total: Dictionary = res.get("total", Frac.zero())
		var excess: Dictionary = res.get("excess", Frac.zero())
		var full: String = prefix + "정확히 막을 수 없어요 — 최소 초과: %s (%s)" % [Frac.text_f(excess), Frac.text_f(total)]
		full += "\n지금 내면 다음 공격에 %s가 더해져요." % Frac.text_f(excess)
		if SettingsData.show_steps:
			var step2: String = BattleRules.conversion_line(_plays_from_result(hand_cards, res))
			if not step2.is_empty():
				full += "\n" + step2
		_set_feedback(full, COL_ROSE)
		Feel.speak(full)
		Feel.hint_ping(Vector2(640, 336))
		if _sodam != null:
			_sodam.react("worry", 0.85)
	else:
		var max_res: Dictionary = BattleRules.max_shield(hand_cards, energy)
		var max_total: Dictionary = max_res.get("total", Frac.zero())
		var short: Dictionary = BattleRules.shortfall(max_total, need)
		var max_text: String = Frac.text_f(max_total) if int(max_total.get("num", 0)) > 0 else "0"
		var full_none: String = prefix + "이번 손패로는 막을 수 없어요 (최대 %s, %s 부족)." % [max_text, Frac.text_f(short)]
		full_none += "\n이번 턴은 하트 1개를 잃게 되니 턴을 넘겨도 괜찮아요."
		_set_feedback(full_none, COL_DANGER)
		Feel.speak(full_none)
		Feel.sfx(&"notification", -8.0)
		if _sodam != null:
			_sodam.react("worry", 1.0)
	_refresh_hand(false)

## 힌트 결과의 카드·오라로 실제 더한 값 목록(plays)을 만든다 (통분 과정 줄용).
func _plays_from_result(hand_cards: Array, res: Dictionary) -> Array:
	var out: Array = []
	var cards_idx: Array = (res.get("cards", []) as Array).duplicate()
	var aura: int = int(res.get("aura", -1))
	if cards_idx.is_empty():
		return out
	var max_idx: int = -1
	var max_val := Frac.zero()
	for raw_idx in cards_idx:
		var idx: int = int(raw_idx)
		if idx < 0 or idx >= hand_cards.size():
			continue
		var c: Dictionary = hand_cards[idx]
		var v := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
		if max_idx < 0 or Frac.cmp_f(v, max_val) > 0:
			max_val = v
			max_idx = idx
	cards_idx.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ca: Dictionary = hand_cards[int(a)]
		var cb: Dictionary = hand_cards[int(b)]
		var va := Frac.simplify(int(ca.get("num", 0)), int(ca.get("den", 1)))
		var vb := Frac.simplify(int(cb.get("num", 0)), int(cb.get("den", 1)))
		return Frac.cmp_f(va, vb) > 0)
	for raw_idx in cards_idx:
		var idx: int = int(raw_idx)
		if idx < 0 or idx >= hand_cards.size():
			continue
		var c: Dictionary = hand_cards[idx]
		var base := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
		var mult: int = 1
		if aura >= 0 and aura < hand_cards.size() and idx == max_idx:
			var ac: Dictionary = hand_cards[aura]
			mult = maxi(2, int(ac.get("next_shield_multiplier", 2)))
		out.append({"base": base, "multiplier": mult, "value": Frac.mul_f(base, mult)})
	return out

## 조합 결과를 "1/2 × 2 + 1/4 = 1과 1/4" 형태 문자열로 (오라는 가장 큰 수호 카드에 적용)
func _formula_from_result(hand_cards: Array, res: Dictionary) -> String:
	var cards_idx: Array = res.get("cards", [])
	var aura: int = int(res.get("aura", -1))
	if cards_idx.is_empty():
		return "0"
	var max_idx: int = -1
	var max_val := Frac.zero()
	for raw_idx in cards_idx:
		var idx: int = int(raw_idx)
		if idx < 0 or idx >= hand_cards.size():
			continue
		var c: Dictionary = hand_cards[idx]
		var v := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
		if max_idx < 0 or Frac.cmp_f(v, max_val) > 0:
			max_val = v
			max_idx = idx
	# 큰 값부터 보여 주어 "1 + 1/4", "1/2 + 1/3"처럼 읽기 쉽게
	var sorted_idx: Array = cards_idx.duplicate()
	sorted_idx.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ca: Dictionary = hand_cards[int(a)]
		var cb: Dictionary = hand_cards[int(b)]
		var va := Frac.simplify(int(ca.get("num", 0)), int(ca.get("den", 1)))
		var vb := Frac.simplify(int(cb.get("num", 0)), int(cb.get("den", 1)))
		return Frac.cmp_f(va, vb) > 0)
	var parts: PackedStringArray = PackedStringArray()
	for raw_idx in sorted_idx:
		var idx: int = int(raw_idx)
		if idx < 0 or idx >= hand_cards.size():
			continue
		var c: Dictionary = hand_cards[idx]
		var base := Frac.simplify(int(c.get("num", 0)), int(c.get("den", 1)))
		var mult: int = 1
		if aura >= 0 and aura < hand_cards.size() and idx == max_idx:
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
# 승리·패배·보상·결과 (런 흐름)
# ============================================================================

func _handle_victory() -> void:
	emit_signal("battle_finished", "victory")
	if not run_mode or not has_node("/root/RunState"):
		_show_simple_end_overlay("victory")
		return
	var res: Dictionary = RunState.on_floor_cleared(floor_num, hearts, turn_number, perfect_count, over_count, under_count, hints_used_battle, sum_keys_battle)
	if has_node("/root/BalanceMetrics"):
		BalanceMetrics.record_floor_result(floor_num, RunState.difficulty, true, turn_number, hints_used_battle)
	hearts = int(res.get("hearts", hearts))
	_refresh_hud()
	# 마지막 일격의 완벽 방어 연출을 잠깐 보여 준 뒤 플로팅 텍스트를 지우고 오버레이를 연다
	await get_tree().create_timer(0.15 if SettingsData.reduced_motion else 0.62).timeout
	if not is_inside_tree():
		return
	Feel.clear_pops()
	if bool(res.get("final", false)):
		var fin: Dictionary = RunState.record_final_clear()
		var vline: Dictionary = await _get_dialogue("victory")
		if not is_inside_tree():
			return
		overlays.show_final_result(fin, str(vline.get("text", "")), max_hearts)
	else:
		reward_offer.clear()
		for id in (res.get("reward_offer", []) as Array):
			reward_offer.append(str(id))
		if has_node("/root/RunState"):
			reward_offer = RunState.pending_rewards.duplicate()
		Feel.sfx(&"reward", -4.0)
		overlays.show_reward(res, reward_offer, card_db)

func _handle_defeat() -> void:
	emit_signal("battle_finished", "defeat")
	if not run_mode or not has_node("/root/RunState"):
		_show_simple_end_overlay("defeat")
		return
	var summary := _build_defeat_summary()
	if has_node("/root/BalanceMetrics"):
		BalanceMetrics.record_floor_result(floor_num, RunState.difficulty, false, turn_number, hints_used_battle)
	RunState.on_floor_failed(summary)
	await get_tree().create_timer(0.15 if SettingsData.reduced_motion else 0.55).timeout
	if not is_inside_tree():
		return
	Feel.clear_pops()
	var dline: Dictionary = await _get_dialogue("defeat")
	if not is_inside_tree():
		return
	overlays.show_defeat(summary, str(dline.get("text", "")))

func _build_defeat_summary() -> Dictionary:
	var summary: Dictionary = {
		"floor": floor_num,
		"perfect": perfect_count,
		"over": over_count,
		"under": under_count,
		"hints_used": hints_used_battle,
		"turns": turn_number,
		"most_missed": "",
		"most_missed_gap": "",
		"hint_example": "",
		"miss_type": "",
	}
	if not miss_log.is_empty():
		var counts: Dictionary = {}
		var first_by_key: Dictionary = {}
		for raw in miss_log:
			var m: Dictionary = raw
			var it: Dictionary = m.get("intent", Frac.zero())
			var sh: Dictionary = m.get("shield", Frac.zero())
			var key: String = "%s|%s|%s" % [str(m.get("result", "")), Frac.key(int(it.get("num", 0)), int(it.get("den", 1))), Frac.key(int(sh.get("num", 0)), int(sh.get("den", 1)))]
			counts[key] = int(counts.get(key, 0)) + 1
			if not first_by_key.has(key):
				first_by_key[key] = m
		var best_key := ""
		var best_count := 0
		for key in counts.keys():
			if int(counts[key]) > best_count:
				best_count = int(counts[key])
				best_key = str(key)
		var top: Dictionary = first_by_key[best_key]
		var it2: Dictionary = top.get("intent", Frac.zero())
		var sh2: Dictionary = top.get("shield", Frac.zero())
		var df2: Dictionary = top.get("diff", Frac.zero())
		var intent_text: String = Frac.text_f(it2)
		var shield_text: String = Frac.text_f(sh2)
		var diff_text: String = Frac.text_f(df2)
		if str(top.get("result", "")) == "under":
			summary["most_missed"] = "공격 %s vs 방패 %s — %s 부족 (%d회)" % [intent_text, shield_text, diff_text, best_count]
			summary["miss_type"] = "under"
		else:
			summary["most_missed"] = "공격 %s vs 방패 %s — %s 초과·흡수 (%d회)" % [intent_text, shield_text, diff_text, best_count]
			summary["miss_type"] = "over"
		summary["most_missed_gap"] = BattleRules.explain_gap(sh2, it2, SettingsData.show_steps)
		summary["hint_example"] = _hint_example_for(it2)
	return summary

## 어떤 의도에 대한 정확 조합 예시 (시작 덱 전체 손패 기준, 마력 3)
func _hint_example_for(intent: Dictionary) -> String:
	var full_hand: Array = []
	for cid in card_db.starter_ids():
		full_hand.append(card_db.get_card(cid))
	var res: Dictionary = BattleRules.find_exact_subsets(full_hand, energy_per_turn, intent)
	if str(res.get("status", "")) != "exact":
		return ""
	return _formula_from_result(full_hand, res)

func request_restart() -> void:
	if run_mode and has_node("/root/RunState"):
		_on_retry_floor()
	else:
		start_battle(1)

func _on_retry_floor() -> void:
	if has_node("/root/RunState"):
		RunState.retry_floor()
	_change_scene(SCENE_BATTLE)

func _on_restart_from_begin() -> void:
	if has_node("/root/RunState"):
		if RunState.daily_mode and not RunState.daily_key.is_empty():
			RunState.start_new_run(-1, "", true, RunState.daily_key)
		else:
			RunState.start_new_run(-1, RunState.difficulty)
	_change_scene(SCENE_BATTLE)

func _on_play_again() -> void:
	if has_node("/root/RunState"):
		if RunState.daily_mode and not RunState.daily_key.is_empty():
			RunState.start_new_run(-1, "", true, RunState.daily_key)
		else:
			RunState.start_new_run(-1, RunState.difficulty)
	_change_scene(SCENE_BATTLE)

func _on_go_title() -> void:
	if has_node("/root/RunState"):
		RunState.end_run()
	_change_scene(SCENE_TITLE)

func _change_scene(path: String) -> void:
	if has_node("/root/Transition"):
		get_node("/root/Transition").call("change_scene", path)
		return
	if get_tree().current_scene != null and get_tree().current_scene.scene_file_path == path:
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file(path)

func _show_simple_end_overlay(p_outcome: String) -> void:
	overlays.show_simple_end(p_outcome, hearts, turn_number, perfect_count, over_count, under_count)

func _on_reward_card_selected(card_id: String, view: CardView) -> void:
	if _reward_choice_pending or not overlays.is_open():
		return
	if card_id.is_empty():
		return
	if not RunState.choose_reward(card_id):
		return
	_reward_choice_pending = true
	if has_node("/root/BalanceMetrics"):
		var offer_floor: int = int(RunState.last_reward_floor) if int(RunState.last_reward_floor) > 0 else floor_num
		BalanceMetrics.record_reward(offer_floor, reward_offer.duplicate(), card_id)
	var picked_name: String = str(view.card.get("name", "카드"))
	Feel.reward_pick(view.global_position + view.size * 0.5, "+" + picked_name, false)
	_show_toast("덱에 추가! — %s" % picked_name)
	RunState.advance_to_next_floor()
	# 선택한 카드와 토스트를 또렷하게 보여 주고 다음 층 전투로
	await get_tree().create_timer(0.85).timeout
	if is_inside_tree():
		_change_scene(SCENE_BATTLE)

## 호환용 래퍼(기존 테스트/도구에서 카드 뷰를 직접 전달할 때)
func _on_reward_card_pressed(view: CardView) -> void:
	_on_reward_card_selected(str(view.card.get("id", "")), view)

func _show_toast(text: String, duration: float = 0.85) -> void:
	overlays.show_toast(text, duration)

func _show_final_result_overlay(fin: Dictionary) -> void:
	var vline: Dictionary = await _get_dialogue("victory")
	if not is_inside_tree():
		return
	overlays.show_final_result(fin, str(vline.get("text", "")), max_hearts)

func _show_defeat_overlay(summary: Dictionary) -> void:
	var dline: Dictionary = await _get_dialogue("defeat")
	if not is_inside_tree():
		return
	overlays.show_defeat(summary, str(dline.get("text", "")))

# ============================================================================
# 일시정지 (Phase 5 Step 5.5) — 계속 · 이 층 다시 도전 · 설정 · 타이틀
# ============================================================================

func _show_pause_info(kind: String) -> void:
	pause_menu.show_info(kind, card_db)

func _hide_pause_info() -> void:
	pause_menu.hide_info()

func _open_pause() -> void:
	if _pause_open or outcome != "" or overlays.is_open():
		return
	_pause_open = true
	var tag: String = "오늘의 탑" if (run_mode and has_node("/root/RunState") and RunState.daily_mode) else ("난이도 " + RunState.difficulty_label() if run_mode and has_node("/root/RunState") else "")
	var summary: String = "%s · 수정 심장 %d · 균형 %d · %d턴" % [str(floor_def.get("name", "%d층" % floor_num)), hearts, balance, turn_number]
	if not tag.is_empty():
		summary += "\n" + tag
	pause_menu.open(summary)

func _on_pause_closed() -> void:
	_pause_open = false
	_refresh_hand(false)

func _close_pause() -> void:
	if not _pause_open:
		return
	if pause_menu.is_open():
		pause_menu.close()
	else:
		_pause_open = false
		_refresh_hand(false)

func _on_pause_retry() -> void:
	_on_retry_floor()

func _on_pause_settings() -> void:
	if _settings_panel != null:
		_settings_panel.call("open")

func _on_pause_title() -> void:
	_on_go_title()

# ============================================================================
# 대화 래퍼 (대사 데이터는 BattleDialogue가 담당)
# ============================================================================

func _get_dialogue(cue: String) -> Dictionary:
	if dialogue == null:
		return {"speaker": "소담", "text": ""}
	return await dialogue.get_dialogue(cue)

func _show_speech(cue: String, hold: float = 3.4) -> void:
	if dialogue != null:
		dialogue.show_speech(cue, hold)

func _display_speech(text: String, hold: float = 3.4) -> void:
	if dialogue != null:
		dialogue.display_speech(text, hold)

func _on_sodam_clicked() -> void:
	if outcome != "" or _pause_open or overlays.is_open():
		return
	if dialogue != null:
		dialogue.replay_last_speech()
	Feel.sfx(&"button_hover", -10.0)
	if _sodam != null:
		_sodam.react("think", 0.8)

func _on_speech_gui_input(event: InputEvent) -> void:
	if dialogue != null:
		dialogue._on_speech_gui_input(event)

# ============================================================================
# 입력
# ============================================================================

func _move_selection(delta: int) -> void:
	if hand.is_empty():
		return
	_selected_index = posmod(_selected_index + delta, hand.size())
	Feel.sfx(&"button_hover", -10.0)
	_refresh_hand()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	# 설정 패널이 열려 있으면 Esc는 설정 패널이 처리한다
	if _settings_panel != null and _settings_panel.visible:
		return
	if key.keycode == KEY_ESCAPE:
		if overlays.is_open():
			return
		get_viewport().set_input_as_handled()
		if _pause_open:
			pause_menu.handle_escape()
		else:
			_open_pause()
		return
	if _pause_open:
		return
	# 승리/패배 확정 후 오버레이가 열리기 전 짧은 연출 시간에는 입력을 무시한다
	if outcome != "" and not overlays.is_open():
		return
	if key.keycode == KEY_R:
		# 씬 전환으로 이 노드가 트리에서 빠질 수 있으므로 입력 소비를 먼저 표시한다
		get_viewport().set_input_as_handled()
		if overlays.is_open():
			overlays.trigger_primary_action()
		else:
			request_restart()
		return
	if overlays.is_open():
		return
	match key.keycode:
		KEY_E:
			get_viewport().set_input_as_handled()
			request_end_turn()
		KEY_H:
			get_viewport().set_input_as_handled()
			request_hint()
		KEY_LEFT, KEY_A:
			get_viewport().set_input_as_handled()
			_move_selection(-1)
		KEY_RIGHT, KEY_D:
			get_viewport().set_input_as_handled()
			_move_selection(1)
		KEY_ENTER, KEY_KP_ENTER:
			if not hand.is_empty() and not _ending_turn:
				get_viewport().set_input_as_handled()
				request_play_card(_selected_index)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			var idx: int = int(key.keycode) - int(KEY_1)
			if idx < hand.size():
				get_viewport().set_input_as_handled()
				request_play_card(idx)
		KEY_0:
			if hand.size() >= 10:
				get_viewport().set_input_as_handled()
				request_play_card(9)

# ============================================================================
# 이벤트 핸들러
# ============================================================================

func _on_end_turn_pressed() -> void:
	request_end_turn()

func _on_hint_pressed() -> void:
	request_hint()

func _on_restart_pressed() -> void:
	request_restart()

func _on_hand_card_requested(hand_index: int) -> void:
	request_play_card(hand_index)

func _on_card_pressed(view: CardView) -> void:
	if hand_view != null:
		hand_view._on_view_pressed(view)

func _on_enemy_awakened(_cycle: Dictionary) -> void:
	var line: String = str(enemy.get("awaken_line", ""))
	if line.is_empty():
		line = "탑지기가 각성했어요! 이제 분모가 다른 대분수 공격이 와요."
	_log(line)
	_set_feedback(line, COL_ROSE)
	if dialogue != null:
		dialogue.show_awaken_banner(enemy)
	Feel.enemy_awaken(hud.camera, Vector2(640, 168))
	if _sodam != null:
		_sodam.react("worry", 1.1)
	hud.pulse_magic_circle(1.0)

func _show_awaken_banner() -> void:
	if dialogue != null:
		dialogue.show_awaken_banner(enemy)

func _show_floor_banner() -> void:
	if dialogue != null:
		dialogue.show_floor_banner(floor_num, floor_def, enemy)

func _show_banner(title_text: String, line_text: String, color: Color, hold: float = 1.6) -> void:
	if dialogue != null:
		dialogue.show_banner(title_text, line_text, color, hold)

# ============================================================================
# UI 갱신 래퍼
# ============================================================================

func _set_feedback(text: String, color: Color) -> void:
	if hud != null:
		hud.set_feedback(text, color)

func _clear_feedback_if_error() -> void:
	if hud != null:
		hud.clear_feedback_if_error()

func _log(text: String) -> void:
	if text.is_empty():
		return
	log_lines.append(text)
	while log_lines.size() > 5:
		log_lines.pop_front()

func _mode_text() -> String:
	if run_mode and has_node("/root/RunState"):
		if RunState.daily_mode:
			return "오늘의 탑 · %s" % RunState.daily_key
		return "난이도: %s" % RunState.difficulty_label()
	return ""

func _refresh_all(animate_hand: bool = true) -> void:
	_refresh_hud()
	_refresh_enemy()
	_refresh_hand(animate_hand)
	_refresh_log()
	_refresh_buttons()

func _refresh_hud() -> void:
	if hud == null:
		return
	hud.refresh_hud(floor_def, floor_num, _mode_text(), hearts, max_hearts, energy, energy_per_turn, draw_pile.size(), discard_pile.size(), shield, multiplier, enemy, balance, phase_index, current_intent)

func _refresh_enemy() -> void:
	if hud == null:
		return
	var awakened: bool = EnemyDB.is_awakened_cycle(enemy, balance) and phase_index > 0
	hud.refresh_enemy(enemy, balance, current_intent_base, intent_absorbed_applied, current_intent, awakened, floor_num)

func _refresh_hand(animate: bool = true) -> void:
	if hand_view == null:
		return
	hand_view.sync(hand, energy, outcome, _selected_index, hinted_cards, _pause_open, animate)

func _refresh_log() -> void:
	if hud != null:
		hud.refresh_log(log_lines)

func _refresh_buttons() -> void:
	if hud == null:
		return
	var hint_limit: int = -1
	var hints_remaining: int = -1
	if run_mode and has_node("/root/RunState"):
		hint_limit = RunState.hint_limit()
		hints_remaining = int(RunState.hints_remaining)
	hud.refresh_buttons(outcome, _ending_turn, hint_limit, hints_remaining)
