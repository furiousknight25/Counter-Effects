extends Panel
@onready var keybaseplate: Sprite2D = $Keybaseplate
@onready var controller: Sprite2D = $Keybaseplate/controller
@onready var mouse: Sprite2D = $Keybaseplate/mouse
@onready var player_panel: Panel = $"../.."

var current_ability : AbilityNode

var active_ready = false

func _on_timer_timeout() -> void:
	if current_ability != null and current_ability.is_active_ability:
		var ready := current_ability.is_cooldown_ready()
		$TextureRect.modulate = Color.WHITE if ready else Color.DARK_GRAY
		keybaseplate.visible = ready and not keybaseplate.visible
		var using_controller = CoopInput.get_player(player_panel.player_num).is_controller()
		controller.visible = using_controller
		mouse.visible = !using_controller
	else:
		keybaseplate.hide()
		$TextureRect.modulate = Color.WHITE
