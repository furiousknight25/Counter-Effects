class_name RuleOfThreeAbility
extends AbilityNode

const STREAK_DECAY_SEC: float = 6.0
const STUN_DURATION_SEC: float = 1.0
const SWING_SPEED_BONUS: float = 0.15
const STREAK_SFX: Array[AudioStream] = [
	preload("res://assets/abilities/sfx/streak1.ogg"),
	preload("res://assets/abilities/sfx/streak2.ogg"),
	preload("res://assets/abilities/sfx/streak3.ogg"),
]

var disabled = false

func get_bonus_swing_speed_mult() -> float:
	return SWING_SPEED_BONUS

func is_visually_active() -> bool:
	return not disabled

func on_bat_hit_opponent(opponent: Player, _hit_info: Dictionary) -> void:
	if opponent == null or opponent.ko_dead or opponent.status_controller == null or disabled:
		return
	var stacks: int = opponent.status_controller.add_status("STREAK", STREAK_DECAY_SEC, 1, owner_player)
	var sfx_idx := clampi(stacks - 1, 0, STREAK_SFX.size() - 1)
	play_ability_sfx(STREAK_SFX[sfx_idx])
	if stacks >= 3:
		opponent.status_controller.remove_status("STREAK")
		opponent.status_controller.add_status("STUN", STUN_DURATION_SEC, 1, owner_player)
		set_runtime_state(0.0, 0)
		emit_triggered({
			"event": "rule_of_three_stun",
			"target": opponent.player_number,
			"duration": STUN_DURATION_SEC,
		})
		disabled = true
		await get_tree().create_timer(4.0).timeout
		disabled = false
	else:
		set_runtime_state(float(stacks) / 3.0, stacks)
