class_name AirSpeedMultiplier extends PlayerUpgrade

@export var airspeed_mult : float = 1.0

func upgrade_player(player : Player) -> void:
	player.airspeed_multiplier = airspeed_mult
