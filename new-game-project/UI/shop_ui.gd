extends Panel

@onready var items_container: BoxContainer = get_node_or_null("HBoxContainer") as BoxContainer
@onready var broker_speaking: AudioStreamPlayer2D = get_node_or_null("BrokerSpeaking") as AudioStreamPlayer2D

var _item_slots: Array[Node] = []
var _offers: Array[Dictionary] = []
var _buyer_num: int = 1
var selected_index: int = 0
var _is_open: bool = false
var _wait_jump_release: bool = false
var _card_id: Node = null


func _ready() -> void:
	visible = false
	set_process(false)
	_collect_slots()
	_resolve_card_id()
	if _card_id != null and _card_id.has_method("clear_card"):
		_card_id.clear_card()
	var am := get_node_or_null("/root/AbilityManager")
	if am != null and not am.shop_offers_ready.is_connected(_on_shop_offers_ready):
		am.shop_offers_ready.connect(_on_shop_offers_ready)


func _resolve_card_id() -> Node:
	if _card_id != null and is_instance_valid(_card_id):
		return _card_id
	_card_id = get_node_or_null("../../cardID")
	if _card_id == null and get_parent() != null and get_parent().get_parent() != null:
		_card_id = get_parent().get_parent().get_node_or_null("cardID")
	return _card_id


func _collect_slots() -> void:
	_item_slots.clear()
	if items_container == null:
		items_container = get_node_or_null("HBoxContainer") as BoxContainer
	if items_container == null:
		return
	for child in items_container.get_children():
		_item_slots.append(child)
		if child.has_signal("item_hovered") and not child.item_hovered.is_connected(_on_item_hovered):
			child.item_hovered.connect(_on_item_hovered)
		if child.has_signal("item_clicked") and not child.item_clicked.is_connected(_on_item_clicked):
			child.item_clicked.connect(_on_item_clicked)


func _on_shop_offers_ready(shop_player_num: int, _round_num: int, offers: Array) -> void:
	_apply_offers(shop_player_num, offers)


func show_preview() -> void:
	_is_open = false
	_wait_jump_release = false
	visible = true
	set_process(false)
	var am := get_node_or_null("/root/AbilityManager")
	if am != null:
		_apply_offers(am.get_shop_buyer(), am.get_shop_offers())
	if items_container != null:
		items_container.queue_sort()
	selected_index = 0
	_update_selection_visuals()


func open_shop() -> void:
	_is_open = true
	visible = true
	set_process(true)
	var am := get_node_or_null("/root/AbilityManager")
	if am != null:
		_apply_offers(am.get_shop_buyer(), am.get_shop_offers())
	if items_container != null:
		items_container.queue_sort()
	selected_index = clampi(selected_index, 0, maxi(0, _offers.size() - 1))
	_update_selection_visuals()
	var p_in := _get_buyer_input()
	_wait_jump_release = (p_in != null and p_in.JUMP != "" and Input.is_action_pressed(p_in.JUMP))
	if broker_speaking != null and broker_speaking.stream != null:
		broker_speaking.play()


func close_shop() -> void:
	_is_open = false
	_wait_jump_release = false
	visible = false
	set_process(false)
	var cid := _resolve_card_id()
	if cid != null and cid.has_method("clear_card"):
		cid.clear_card()
	if SignalBus != null:
		SignalBus.emit_signal("shop_item_preview_changed", _buyer_num, 0, 0)


func _apply_offers(shop_player_num: int, offers: Array) -> void:
	if _item_slots.is_empty():
		_collect_slots()
	_buyer_num = shop_player_num if shop_player_num > 0 else (PvPManager.shop_turn if PvPManager != null and PvPManager.shop_turn > 0 else 1)
	_offers.clear()
	for entry in offers:
		if entry is Dictionary:
			_offers.append((entry as Dictionary).duplicate(true))
	for i in range(_item_slots.size()):
		var slot := _item_slots[i]
		if i < _offers.size():
			if slot.has_method("set_item"):
				slot.set_item(_offers[i])
		else:
			if slot.has_method("clear_item"):
				slot.clear_item()
	selected_index = clampi(selected_index, 0, maxi(0, _offers.size() - 1))
	_update_selection_visuals()


func _is_any_just_pressed(actions: Array[String]) -> bool:
	for act in actions:
		if act != "" and InputMap.has_action(act) and Input.is_action_just_pressed(act):
			return true
	return false


func _process(_delta: float) -> void:
	if not _is_open:
		return
	var p_in := _get_buyer_input()
	if p_in == null or not p_in.is_assigned():
		return

	if _offers.size() > 1:
		var move_dir := 0
		if _is_any_just_pressed([p_in.UP, p_in.UP_DPAD, p_in.LEFT, p_in.LEFT_DPAD]):
			move_dir -= 1
		if _is_any_just_pressed([p_in.DOWN, p_in.DOWN_DPAD, p_in.RIGHT, p_in.RIGHT_DPAD]):
			move_dir += 1
		if move_dir != 0:
			selected_index = posmod(selected_index + move_dir, _offers.size())
			_update_selection_visuals()

	if _wait_jump_release:
		if p_in.JUMP == "" or not Input.is_action_pressed(p_in.JUMP):
			_wait_jump_release = false
		return

	if p_in.JUMP != "" and Input.is_action_just_pressed(p_in.JUMP):
		_confirm_selection()


func _on_item_hovered(slot: Control) -> void:
	if not _is_open:
		return
	var idx := _item_slots.find(slot)
	if idx >= 0 and idx < _offers.size():
		selected_index = idx
		_update_selection_visuals()


func _on_item_clicked(slot: Control) -> void:
	if not _is_open:
		return
	var idx := _item_slots.find(slot)
	if idx >= 0 and idx < _offers.size():
		selected_index = idx
		_update_selection_visuals()
		_confirm_selection()


func _update_selection_visuals() -> void:
	for i in range(_item_slots.size()):
		var slot := _item_slots[i]
		if slot.has_method("set_selected"):
			slot.set_selected(i < _offers.size() and (i == selected_index or not _is_open))
	_sync_card_id()


func _sync_card_id() -> void:
	var cid := _resolve_card_id()
	if not _is_open or selected_index < 0 or selected_index >= _offers.size():
		if cid != null and cid.has_method("clear_card"):
			cid.clear_card()
		if SignalBus != null:
			SignalBus.emit_signal("shop_item_preview_changed", _buyer_num, 0, 0)
		return
	var selected_offer := _offers[selected_index]
	if SignalBus != null:
		var bat_gain := int(selected_offer.get("bat_power_gain", 0))
		var ink_gain := int(selected_offer.get("ink_power_gain", 0))
		SignalBus.emit_signal("shop_item_preview_changed", _buyer_num, bat_gain, ink_gain)
	if cid == null:
		return
	if cid.has_method("set_ability"):
		cid.set_ability(selected_offer)
	_reposition_card_id()
	call_deferred("_reposition_card_id")


func _reposition_card_id() -> void:
	if not _is_open or selected_index < 0 or selected_index >= _item_slots.size():
		return
	var cid := _resolve_card_id()
	if not (cid is Node2D):
		return
	var slot := _item_slots[selected_index] as Control
	if slot == null or not is_instance_valid(slot):
		return
	var card := cid as Node2D
	card.z_index = maxi(card.z_index, 20)
	var parent_ctrl := card.get_parent() as Control
	if parent_ctrl == null:
		return

	var parent_size := parent_ctrl.size if parent_ctrl.size.x > 1.0 else Vector2(1080.0, 1080.0)
	var card_half := Vector2(204.0, 275.0) * card.scale
	var local_left: float = 0.0
	var local_center_y: float = 0.0

	if slot.size.y > 10.0:
		var anchor: Control = slot.get_node_or_null("TextureRect") as Control
		if anchor == null or anchor.size.x <= 1.0:
			anchor = slot
		var anchor_rect := anchor.get_global_rect()
		var parent_origin := parent_ctrl.global_position
		local_left = anchor_rect.position.x - parent_origin.x
		local_center_y = (anchor_rect.position.y - parent_origin.y) + anchor_rect.size.y * 0.5
	else:
		# Pre-layout fallback matching ShopUI/HBoxContainer geometry inside SHOPSCENE.
		var cont_pos := (items_container.global_position - parent_ctrl.global_position) if items_container != null else Vector2(551.0, 77.0)
		var cont_size := items_container.size if (items_container != null and items_container.size.y > 10.0) else Vector2(454.0, 945.0)
		var row_h := cont_size.y / float(maxi(1, _item_slots.size()))
		local_left = cont_pos.x + cont_size.x * 0.5 - 68.0
		local_center_y = cont_pos.y + row_h * (float(selected_index) + 0.5)

	var target_x := clampf(local_left - 18.0 - card_half.x, card_half.x + 12.0, parent_size.x - card_half.x - 12.0)
	var target_y := clampf(local_center_y, card_half.y + 16.0, parent_size.y - card_half.y - 16.0)
	card.position = Vector2(target_x, target_y)


func _confirm_selection() -> void:
	if not _is_open:
		return
	if selected_index < 0 or selected_index >= _offers.size():
		close_shop()
		SignalBus.emit_signal("switch_scene", "next_level")
		return

	var chosen_id := String(_offers[selected_index].get("id", ""))
	var am := get_node_or_null("/root/AbilityManager")
	if am != null and chosen_id != "":
		var res: Dictionary = am.buy_ability(_buyer_num, chosen_id)
		if not bool(res.get("ok", false)):
			var reason := String(res.get("reason", ""))
			if reason == "active_slot_full":
				return
	close_shop()
	SignalBus.emit_signal("switch_scene", "next_level")


func _get_buyer_input() -> PlayerInput:
	if CoopInput == null:
		return null
	var target_num := _buyer_num if _buyer_num > 0 else 1
	return CoopInput.get_player(target_num)
