extends VBoxContainer


func _ready() -> void:
	update_abilities([])


func set_ability(num: int, png: Texture2D) -> void:
	if num < 0 or num >= get_child_count():
		return
	var slot := get_child(num)
	if slot == null:
		return
	var tex_rect := slot.get_node_or_null("TextureRect") as TextureRect
	if tex_rect == null and slot.get_child_count() > 0:
		tex_rect = slot.get_child(0) as TextureRect
	if tex_rect == null:
		return
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.texture = png


func update_abilities(abilities: Array) -> void:
	for i in range(get_child_count()):
		var icon_tex: Texture2D = null
		if i < abilities.size():
			var item = abilities[i]
			if item is AbilityNode:
				var ab := item as AbilityNode
				icon_tex = ab.icon
				if icon_tex == null:
					var meta := AbilityCatalog.get_ability_metadata(ab.ability_id)
					var icon_path := String(meta.get("icon_path", ""))
					if icon_path != "" and ResourceLoader.exists(icon_path):
						icon_tex = load(icon_path) as Texture2D
			elif item is Dictionary:
				var icon_path := String((item as Dictionary).get("icon_path", ""))
				if icon_path != "" and ResourceLoader.exists(icon_path):
					icon_tex = load(icon_path) as Texture2D
		set_ability(i, icon_tex)
