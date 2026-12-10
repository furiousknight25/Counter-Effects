extends Control

signal item_hovered(slot: Control)
signal item_clicked(slot: Control)

const COLOR_SELECTED: Color = Color(1.0, 1.0, 1.0, 1.0)
const COLOR_UNSELECTED: Color = Color(0.55, 0.55, 0.64, 0.78)
const SCALE_SELECTED: Vector2 = Vector2(1.1, 1.1)
const SCALE_UNSELECTED: Vector2 = Vector2(1.0, 1.0)
const ABILITY_OUTLINE_MAT: Material = preload("res://shaders/ability_icon_outline.tres")

@onready var texture_rect: TextureRect = get_node_or_null("TextureRect") as TextureRect

var ability_id: String = ""
var offer_data: Dictionary = {}
var _selected: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if texture_rect != null:
		texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if texture_rect.material == null:
			texture_rect.material = ABILITY_OUTLINE_MAT
		texture_rect.pivot_offset = texture_rect.size * 0.5
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not gui_input.is_connected(_on_gui_input):
		gui_input.connect(_on_gui_input)
	set_selected(false)


func _on_mouse_entered() -> void:
	if visible and not offer_data.is_empty():
		item_hovered.emit(self)


func _on_gui_input(event: InputEvent) -> void:
	if not visible or offer_data.is_empty():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			accept_event()
			item_clicked.emit(self)


func set_item(ability: Variant) -> void:
	var icon_tex: Texture2D = null
	if ability is AbilityNode:
		var ab := ability as AbilityNode
		ability_id = ab.ability_id
		icon_tex = ab.icon
		if icon_tex == null:
			var icon_path := String(offer_data.get("icon_path", ""))
			if icon_path != "" and ResourceLoader.exists(icon_path):
				icon_tex = load(icon_path) as Texture2D
	elif ability is Dictionary:
		offer_data = (ability as Dictionary).duplicate(true)
		ability_id = String(offer_data.get("id", ""))
		var icon_path := String(offer_data.get("icon_path", ""))
		if icon_tex == null and icon_path != "" and ResourceLoader.exists(icon_path):
			icon_tex = offer_data.get("icon", null) as Texture2D
			icon_tex = load(icon_path) as Texture2D
	else:
		clear_item()
		return

	visible = true
	if texture_rect == null:
		texture_rect = get_node_or_null("TextureRect") as TextureRect
	if texture_rect != null:
		texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if texture_rect.material == null:
			texture_rect.material = ABILITY_OUTLINE_MAT
		texture_rect.texture = icon_tex
		texture_rect.pivot_offset = texture_rect.size * 0.5
	_apply_selection_visuals()


func clear_item() -> void:
	ability_id = ""
	offer_data.clear()
	if texture_rect != null:
		texture_rect.texture = null
	visible = false
	set_selected(false)


func set_selected(selected: bool) -> void:
	_selected = selected
	_apply_selection_visuals()


func _apply_selection_visuals() -> void:
	var tint := COLOR_SELECTED if _selected else COLOR_UNSELECTED
	self_modulate = tint
	if texture_rect != null:
		texture_rect.self_modulate = tint
		texture_rect.pivot_offset = texture_rect.size * 0.5
		texture_rect.scale = SCALE_SELECTED if _selected else SCALE_UNSELECTED
