extends VBoxContainer

const COLOR_SELECTED: Color = Color(1.0, 1.0, 1.0, 1.0)
const COLOR_UNSELECTED: Color = Color(0.5, 0.5, 0.58, 0.78)

@onready var texture_rect: TextureRect = $TextureRect
@onready var rich_text_label: RichTextLabel = $RichTextLabel

var ability_id: String = ""
var offer_data: Dictionary = {}


func _ready() -> void:
	if texture_rect != null:
		texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if rich_text_label != null:
		rich_text_label.bbcode_enabled = true
	set_selected(false)


func set_item(ability: Variant) -> void:
	if ability is AbilityNode:
		var ab := ability as AbilityNode
		offer_data = AbilityCatalog.get_ability_metadata(ab.ability_id)
		ability_id = ab.ability_id
		_apply_display(
			ab.ability_name if ab.ability_name != "" else ability_id,
			ab.tier,
			ab.slot_type,
			ab.bat_power_gain,
			ab.ink_power_gain,
			ab.description,
			ab.icon
		)
	elif ability is Dictionary:
		offer_data = (ability as Dictionary).duplicate(true)
		ability_id = String(offer_data.get("id", ""))
		var tex: Texture2D = null
		var icon_path := String(offer_data.get("icon_path", ""))
		if icon_path != "" and ResourceLoader.exists(icon_path):
			tex = load(icon_path) as Texture2D
		_apply_display(
			String(offer_data.get("name", ability_id)),
			int(offer_data.get("tier", 1)),
			String(offer_data.get("slot_type", "passive")),
			int(offer_data.get("bat_power_gain", 0)),
			int(offer_data.get("ink_power_gain", 0)),
			String(offer_data.get("description", "")),
			tex
		)
	else:
		clear_item()


func clear_item() -> void:
	ability_id = ""
	offer_data.clear()
	if texture_rect != null:
		texture_rect.texture = null
	if rich_text_label != null:
		rich_text_label.text = ""
	visible = false
	set_selected(false)


func set_selected(selected: bool) -> void:
	var tint := COLOR_SELECTED if selected else COLOR_UNSELECTED
	self_modulate = tint
	if texture_rect != null:
		texture_rect.self_modulate = tint
	if rich_text_label != null:
		rich_text_label.self_modulate = tint


func _apply_display(
	display_name: String,
	tier_val: int,
	slot_str: String,
	bat_gain: int,
	ink_gain: int,
	desc: String,
	icon_tex: Texture2D
) -> void:
	visible = true
	if texture_rect == null:
		texture_rect = get_node_or_null("TextureRect") as TextureRect
	if rich_text_label == null:
		rich_text_label = get_node_or_null("RichTextLabel") as RichTextLabel
	if texture_rect != null:
		texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture_rect.texture = icon_tex
	if rich_text_label != null:
		rich_text_label.bbcode_enabled = true
		var stat_parts: Array[String] = ["T%d %s" % [tier_val, slot_str.to_upper()]]
		if bat_gain > 0:
			stat_parts.append("+%d BAT" % bat_gain)
		if ink_gain > 0:
			stat_parts.append("+%d INK" % ink_gain)
		var safe_desc := desc.replace("[", "[lb]")
		rich_text_label.text = "[b]%s[/b]\n[color=#bbbbbb]%s[/color]\n%s" % [
			display_name,
			" | ".join(stat_parts),
			safe_desc,
		]
