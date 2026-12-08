class_name CardID
extends Sprite2D

const BAT_CARD_TEX := preload("res://assets/UI/batID.PNG")
const INK_CARD_TEX := preload("res://assets/UI/inkID.PNG")
const GRAY_CARD_TEX := preload("res://assets/UI/grayID.PNG")

@onready var name_label: RichTextLabel = get_node_or_null("AbilityName") as RichTextLabel
@onready var desc_label: RichTextLabel = get_node_or_null("AbilityName2") as RichTextLabel
@onready var type_label: RichTextLabel = get_node_or_null("Polygon2D/AbilityName2") as RichTextLabel
@onready var tier_label: Label = get_node_or_null("Label") as Label

var current_ability_id: String = ""


func _ready() -> void:
	for rtl in [name_label, desc_label, type_label]:
		if rtl != null:
			rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rtl.bbcode_enabled = true
			rtl.scroll_active = false
	if tier_label != null:
		tier_label.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func get_card_texture_for_category(category: String) -> Texture2D:
	match category.strip_edges().to_upper():
		"BAT":
			return BAT_CARD_TEX
		"INK":
			return INK_CARD_TEX
		_:
			return GRAY_CARD_TEX


static func _format_seconds(sec: float) -> String:
	if is_equal_approx(sec, roundf(sec)):
		return str(int(roundf(sec)))
	return "%.1f" % sec


static func _normalize_ability_data(ability_data: Variant) -> Dictionary:
	if ability_data is AbilityNode:
		var ab := ability_data as AbilityNode
		var meta := AbilityCatalog.get_ability_metadata(ab.ability_id)
		if meta.is_empty():
			meta = {
				"id": ab.ability_id,
				"name": ab.ability_name if ab.ability_name != "" else ab.ability_id,
				"category": ab.category,
				"tier": ab.tier,
				"slot_type": ab.slot_type,
				"bat_power_gain": ab.bat_power_gain,
				"ink_power_gain": ab.ink_power_gain,
				"cooldown": ab.cooldown,
				"cooldown_min": ab.cooldown_min,
				"description": ab.description,
			}
		return meta
	if ability_data is Dictionary:
		var raw := ability_data as Dictionary
		var aid := String(raw.get("id", ""))
		if aid != "":
			var catalog_meta := AbilityCatalog.get_ability_metadata(aid)
			if not catalog_meta.is_empty():
				for k in raw.keys():
					catalog_meta[k] = raw[k]
				return catalog_meta
		return raw.duplicate(true)
	return {}


func set_ability(ability_data: Variant) -> void:
	var data := _normalize_ability_data(ability_data)
	if data.is_empty():
		clear_card()
		return

	current_ability_id = String(data.get("id", ""))
	var display_name := String(data.get("name", current_ability_id))
	var category := String(data.get("category", "GENERIC"))
	var tier_val := maxi(1, int(data.get("tier", 1)))
	var slot_type := String(data.get("slot_type", "passive")).strip_edges().to_lower()
	var bat_gain := int(data.get("bat_power_gain", 0))
	var ink_gain := int(data.get("ink_power_gain", 0))
	var cd := float(data.get("cooldown", 0.0))
	var cd_min := float(data.get("cooldown_min", cd))
	var desc := String(data.get("description", ""))

	texture = get_card_texture_for_category(category)

	if name_label != null:
		name_label.text = display_name

	if tier_label != null:
		tier_label.text = str(tier_val)

	if type_label != null:
		if slot_type == "active":
			if cd > 0.0 and cd_min > 0.0 and not is_equal_approx(cd, cd_min):
				type_label.text = "ACTIVE (%ss->%ss CD)" % [_format_seconds(cd), _format_seconds(cd_min)]
			elif cd > 0.0:
				type_label.text = "ACTIVE (%ss CD)" % _format_seconds(cd)
			else:
				type_label.text = "ACTIVE"
		else:
			type_label.text = "PASSIVE"

	if desc_label != null:
		var stat_tags: Array[String] = []
		if bat_gain > 0:
			stat_tags.append("[color=#f28126]+%d BAT[/color]" % bat_gain)
		if ink_gain > 0:
			stat_tags.append("[color=#5c8cff]+%d INK[/color]" % ink_gain)
		var safe_desc := desc.replace("[", "[lb]")
		if stat_tags.is_empty():
			desc_label.text = safe_desc
		else:
			desc_label.text = "%s\n%s" % ["  ".join(stat_tags), safe_desc]

	visible = true


func clear_card() -> void:
	current_ability_id = ""
	visible = false
