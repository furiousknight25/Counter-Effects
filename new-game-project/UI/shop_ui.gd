extends Panel

@onready var items_container: HBoxContainer = $HBoxContainer

var _item_slots: Array[Node] = []
var _offers: Array[Dictionary] = []
var _buyer_num: int = 1
var selected_index: int = 0
var _is_open: bool = false
var _wait_jump_release: bool = false


func _ready() -> void:
	visible = false
	set_process(false)
	_collect_slots()
	var am := get_node_or_null("/root/AbilityManager")
	if am != null and not am.shop_offers_ready.is_connected(_on_shop_offers_ready):
		am.shop_offers_ready.connect(_on_shop_offers_ready)


func _collect_slots() -> void:
	_item_slots.clear()
	if items_container == null:
		items_container = get_node_or_null("HBoxContainer") as HBoxContainer
	if items_container == null:
		return
	for child in items_container.get_children():
		_item_slots.append(child)


func _on_shop_offers_ready(shop_player_num: int, _round_num: int, offers: Array) -> void:
	_apply_offers(shop_player_num, offers)


func open_shop() -> void:
	var am := get_node_or_null("/root/AbilityManager")
	if am != null:
		_apply_offers(am.get_shop_buyer(), am.get_shop_offers())
	selected_index = 0
	_update_selection_visuals()
	var p_in := _get_buyer_input()
	_wait_jump_release = (p_in != null and p_in.JUMP != "" and Input.is_action_pressed(p_in.JUMP))
	_is_open = true
	visible = true
	set_process(true)


func close_shop() -> void:
	_is_open = false
	_wait_jump_release = false
	visible = false
	set_process(false)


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


func _process(_delta: float) -> void:
	if not _is_open:
		return
	var p_in := _get_buyer_input()
	if p_in == null or not p_in.is_assigned():
		return

	if _offers.size() > 1:
		var move_dir := 0
		if p_in.LEFT != "" and Input.is_action_just_pressed(p_in.LEFT):
			move_dir -= 1
		if p_in.RIGHT != "" and Input.is_action_just_pressed(p_in.RIGHT):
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


func _update_selection_visuals() -> void:
	for i in range(_item_slots.size()):
		var slot := _item_slots[i]
		if slot.has_method("set_selected"):
			slot.set_selected(i < _offers.size() and i == selected_index)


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
