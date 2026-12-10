extends TextureProgressBar

@onready var status_container: HBoxContainer = get_node_or_null("HBoxContainer") as HBoxContainer

var _icon_cache: Dictionary = {}
var _slots: Array[Dictionary] = []


func _ready() -> void:
	_collect_slots()
	var owner_player := get_parent()
	if owner_player != null and owner_player.has_signal("statuses_changed"):
		if not owner_player.is_connected("statuses_changed", _on_statuses_changed):
			owner_player.connect("statuses_changed", _on_statuses_changed)
		if owner_player.has_method("get_active_statuses"):
			_on_statuses_changed(owner_player.get_active_statuses())

			return
	_on_statuses_changed([])


func _collect_slots() -> void:
	_slots.clear()
	if status_container == null:
		status_container = get_node_or_null("HBoxContainer") as HBoxContainer
	if status_container == null:
		return
	for child in status_container.get_children():
		var icon := child.get_node_or_null("Icon") as TextureRect
		var label := child.get_node_or_null("CountLabel") as Label
		if icon != null and label != null:
			_slots.append({"root": child, "icon": icon, "label": label})
			child.visible = false


func _get_status_texture(icon_path: String) -> Texture2D:
	if icon_path == "":
		return null
	if _icon_cache.has(icon_path):
		return _icon_cache[icon_path] as Texture2D
	if not ResourceLoader.exists(icon_path):
		return null
	var tex := load(icon_path) as Texture2D
	_icon_cache[icon_path] = tex
	return tex


func _on_player_hp_changed(current_hp: float, max_hp_value: float) -> void:
	max_value = max_hp_value
	value = current_hp


func _on_statuses_changed(statuses: Array) -> void:
	if _slots.is_empty():
		_collect_slots()
	if _slots.is_empty():
		return

	var buffs: Array[Dictionary] = []
	var debuffs: Array[Dictionary] = []
	for raw in statuses:
		if not (raw is Dictionary):
			continue
		var entry := raw as Dictionary
		var status_id := String(entry.get("id", ""))
		var icon_path := AbilityCatalog.get_status_icon_path(status_id)
		var tex := _get_status_texture(icon_path)
		if tex == null:
			continue
		var item := {
			"texture": tex,
			"stacks": maxi(1, int(entry.get("stacks", 1))),
		}
		if bool(entry.get("is_debuff", true)):
			debuffs.append(item)
		else:
			buffs.append(item)

	var ordered: Array[Dictionary] = []
	ordered.append_array(buffs)
	ordered.append_array(debuffs)

	for i in range(_slots.size()):
		var slot := _slots[i]
		var root := slot["root"] as Control
		var icon := slot["icon"] as TextureRect
		var label := slot["label"] as Label
		if i < ordered.size():
			icon.texture = ordered[i]["texture"] as Texture2D
			label.text = "x%d" % int(ordered[i]["stacks"]) 
			root.visible = true
		else:
			icon.texture = null
			label.text = ""
			root.visible = false
