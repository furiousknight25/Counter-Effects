class_name GravityMultiplier extends PlayerUpgrade

@export var gravity_multiplier : float = 1.0

func upgrade_player(player : Player) -> void:
	player.gravity *= gravity_multiplier
