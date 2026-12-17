class_name BattleHandView
extends Control
## 전투 손패 전용 뷰 — 수동 배치·카드 uid 재사용·0.16초 슬라이드 재정렬·이동 중 클릭 큐 처리.
## 전투 규칙/상태는 BattleController(scripts/battle.gd)가 소유하고, 이 노드는 손패 표시와 입력만 담당한다.

signal card_requested(hand_index: int)

var card_db: CardDB
var views: Array[CardView] = []
var hand_uids: Array[int] = []
var next_uid: int = 1
var animating: bool = false
var queued_index: int = -1
var _lock_until_ms: int = 0

func _ready() -> void:
	name = "Hand"
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 18.0
	offset_right = -168.0
	offset_top = -230.0
	offset_bottom = -12.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)

func setup(p_card_db: CardDB) -> void:
	card_db = p_card_db

func reset() -> void:
	for view in views:
		if view != null and is_instance_valid(view):
			if view.get_parent() == self:
				remove_child(view)
			view.queue_free()
	views.clear()
	hand_uids.clear()
	next_uid = 1
	animating = false
	queued_index = -1

func add_uid() -> int:
	var uid: int = next_uid
	next_uid += 1
	hand_uids.append(uid)
	return uid

func remove_uid_at(index: int) -> void:
	if index >= 0 and index < hand_uids.size():
		hand_uids.remove_at(index)

func clear_uids() -> void:
	hand_uids.clear()

func card_rect(hand_index: int, relative_to: Control) -> Rect2:
	if hand_index < 0 or hand_index >= views.size():
		return Rect2()
	var view: Control = views[hand_index]
	if view == null or not is_instance_valid(view) or relative_to == null:
		return Rect2()
	return Rect2(view.global_position - relative_to.global_position, view.size)

func sync(hand: Array[String], energy: int, outcome: String, selected_index: int, hinted_cards: Array[int], paused: bool, animate: bool = true) -> void:
	while hand_uids.size() < hand.size():
		add_uid()
	while hand_uids.size() > hand.size():
		hand_uids.pop_back()
	if card_db == null:
		return
	var old_by_uid: Dictionary = {}
	for v in views:
		if v != null and is_instance_valid(v):
			old_by_uid[int(v.get_meta("hand_uid", -1))] = v
	var wanted: Dictionary = {}
	for uid in hand_uids:
		wanted[uid] = true
	for uid in old_by_uid.keys():
		if not wanted.has(uid):
			var removed_view: CardView = old_by_uid[uid]
			if removed_view.get_parent() == self:
				remove_child(removed_view)
			removed_view.queue_free()
			old_by_uid.erase(uid)
	var n: int = hand.size()
	var ordered: Array[CardView] = []
	if n > 0:
		var layer_w: float = size.x
		if layer_w <= 1.0:
			layer_w = maxf(560.0, get_viewport_rect().size.x - 186.0)
		var layer_h: float = size.y
		if layer_h <= 1.0:
			layer_h = 218.0
		var avail: float = maxf(560.0, layer_w)
		var gap: float = 6.0
		var card_w: float = clampf((avail - gap * float(n - 1)) / float(n), 98.0, 150.0)
		var card_h: float = round(card_w * 1.42)
		var total_w: float = card_w * float(n) + gap * float(n - 1)
		var start_x: float = maxf(0.0, (layer_w - total_w) * 0.5)
		var base_y: float = maxf(0.0, layer_h - card_h - 2.0)
		var reduce_motion: bool = bool(SettingsData.reduced_motion) if has_node("/root/SettingsData") else false
		var moved_or_new: bool = false
		for i in range(n):
			var uid_i: int = hand_uids[i]
			var cid: String = hand[i]
			var card_data: Dictionary = card_db.get_card(cid)
			var view: CardView = old_by_uid.get(uid_i, null)
			var is_new: bool = false
			if view == null:
				view = CardView.new()
				view.name = "Card_%d" % uid_i
				view.set_meta("hand_uid", uid_i)
				view.pressed.connect(_on_view_pressed)
				add_child(view)
				is_new = true
			view.size = Vector2(card_w, card_h)
			view.custom_minimum_size = Vector2(card_w, card_h)
			view.setup(card_data, i, int(card_data.get("cost", 0)) <= energy and outcome == "")
			view.set_state(i == selected_index and outcome == "" and not paused, hinted_cards.has(i))
			var target: Vector2 = Vector2(start_x + float(i) * (card_w + gap), base_y)
			if reduce_motion or not animate:
				view.position = target
				view.modulate.a = 1.0
			elif is_new:
				view.position = target + Vector2(0, 22.0)
				view.modulate.a = 0.0
				var t_new := view.create_tween()
				t_new.set_parallel(true)
				t_new.tween_property(view, "position", target, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				t_new.tween_property(view, "modulate:a", 1.0, 0.12)
				moved_or_new = true
			elif view.position.distance_to(target) > 0.5:
				var t_move := view.create_tween()
				t_move.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				t_move.tween_property(view, "position", target, 0.16)
				view.modulate.a = 1.0
				moved_or_new = true
			else:
				view.position = target
				view.modulate.a = 1.0
			ordered.append(view)
		if animate and not reduce_motion and moved_or_new:
			animating = true
			_lock_until_ms = Time.get_ticks_msec() + 175
		elif not animate or reduce_motion:
			animating = false
			queued_index = -1
	else:
		animating = false
		queued_index = -1
	views = ordered

func _on_view_pressed(view: CardView) -> void:
	if animating:
		# 손패가 슬라이드로 재정렬되는 동안 누른 카드는 이동이 끝난 뒤 그 인덱스로 처리한다
		queued_index = view.hand_index
		return
	card_requested.emit(view.hand_index)

func _process(_delta: float) -> void:
	if not animating or Time.get_ticks_msec() < _lock_until_ms:
		return
	animating = false
	var queued: int = queued_index
	queued_index = -1
	if queued >= 0:
		card_requested.emit(queued)
