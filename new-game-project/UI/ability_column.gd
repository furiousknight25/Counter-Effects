extends VBoxContainer

signal ability_hovered(ability_data: Variant, slot_control: Control)
signal ability_unhovered(slot_control: Control)

const ABILITY_OUTLINE_MAT: Material = preload("res://shaders/ability_icon_outline.tres")

var _slot_abilities: Array[Variant] = []
var _hovered_slot: Control = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_init_slots()
	update_abilities([])


func _init_slots() -> void:
	_slot_abilities.clear()
	for i in range(get_child_count()):
		_slot_abilities.append(null)
		var slot := get_child(i) as Control
		if slot == null:
			continue
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.focus_mode = Control.FOCUS_NONE
		var tex_rect := _get_slot_texture_rect(slot)
		if tex_rect != null:
			tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if tex_rect.material == null:
				tex_rect.material = ABILITY_OUTLINE_MAT
		if not slot.mouse_entered.is_connected(_on_slot_mouse_entered.bind(i, slot)):
			slot.mouse_entered.connect(_on_slot_mouse_entered.bind(i, slot))
		if not slot.mouse_exited.is_connected(_on_slot_mouse_exited.bind(slot)):
			slot.mouse_exited.connect(_on_slot_mouse_exited.bind(slot))


func _get_slot_texture_rect(slot: Control) -> TextureRect:
	var tex_rect := slot.get_node_or_null("TextureRect") as TextureRect
	if tex_rect == null and slot.get_child_count() > 0:
		tex_rect = slot.get_child(0) as TextureRect
	return tex_rect


func _on_slot_mouse_entered(index: int, slot: Control) -> void:
	_hovered_slot = slot
	if index >= 0 and index < _slot_abilities.size() and _slot_abilities[index] != null:
		ability_hovered.emit(_slot_abilities[index], slot)
	else:
		ability_unhovered.emit(slot)


func _on_slot_mouse_exited(slot: Control) -> void:
	if _hovered_slot == slot:
		_hovered_slot = null
	ability_unhovered.emit(slot)


func set_ability(num: int, png: Texture2D) -> void:
	if num < 0 or num >= get_child_count():
		return
	var slot := get_child(num) as Control
	if slot == null:
		return
	var tex_rect := _get_slot_texture_rect(slot)
	if tex_rect == null:
		return
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if tex_rect.material == null:
		tex_rect.material = ABILITY_OUTLINE_MAT
	tex_rect.texture = png


func update_abilities(abilities: Array) -> void:
	if _slot_abilities.size() != get_child_count():
		_init_slots()
	for i in range(get_child_count()):
		var icon_tex: Texture2D = null
		var slot_data: Variant = null
		if i < abilities.size():
			var item = abilities[i]
			if item is AbilityNode:
				var ab := item as AbilityNode
				slot_data = ab
				icon_tex = ab.icon
				if icon_tex == null:
					var meta := AbilityCatalog.get_ability_metadata(ab.ability_id)
					var icon_path := String(meta.get("icon_path", ""))
					if icon_path != "" and ResourceLoader.exists(icon_path):
						icon_tex = load(icon_path) as Texture2D
			elif item is Dictionary:
				slot_data = (item as Dictionary).duplicate(true)
				var icon_path := String((item as Dictionary).get("icon_path", ""))
				if icon_path != "" and ResourceLoader.exists(icon_path):
					icon_tex = load(icon_path) as Texture2D
		_slot_abilities[i] = slot_data
		set_ability(i, icon_tex)
		get_child(i).set("current_ability", slot_data if slot_data is AbilityNode else null)

	if _hovered_slot != null and is_instance_valid(_hovered_slot):
		var idx := _hovered_slot.get_index()
		if idx >= 0 and idx < _slot_abilities.size() and _slot_abilities[idx] != null:
			ability_hovered.emit(_slot_abilities[idx], _hovered_slot)
		else:
			ability_unhovered.emit(_hovered_slot)
