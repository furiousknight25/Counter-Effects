extends Panel
@onready var keybaseplate: Sprite2D = $Keybaseplate
@onready var controller: Sprite2D = $Keybaseplate/controller
@onready var mouse: Sprite2D = $Keybaseplate/mouse
@onready var player_panel: Panel = $"../.."

const ACTIVE_MODULATE := Color.WHITE
const INACTIVE_MODULATE := Color(0.32, 0.32, 0.35, 1.0)

var current_ability : AbilityNode
var _blink_on : bool = true

func _process(_delta: float) -> void:
	_sync_visuals()

func _sync_visuals() -> void:
	if current_ability != null and is_instance_valid(current_ability):
		var is_active := current_ability.is_visually_active()
		$TextureRect.modulate = ACTIVE_MODULATE if is_active else INACTIVE_MODULATE
		if current_ability.is_active_ability:
			var ready := current_ability.is_cooldown_ready()
			keybaseplate.visible = ready and _blink_on
			var using_controller := CoopInput.get_player(player_panel.player_num).is_controller()
			controller.visible = using_controller
			mouse.visible = !using_controller
		else:
			keybaseplate.hide()
	else:
		keybaseplate.hide()
		$TextureRect.modulate = ACTIVE_MODULATE

func _on_timer_timeout() -> void:
	_blink_on = not _blink_on
	_sync_visuals()
