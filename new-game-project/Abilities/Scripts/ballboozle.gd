class_name BallboozleAbility
extends AbilityNode

const SPEED_MULT: float = 1.25
const COOLDOWN_SEC: float = 9.0
const SFX_EMPOWER: AudioStream = preload("res://assets/abilities/sfx/ballboozle1.ogg")
const SFX_IMPACT: AudioStream = preload("res://assets/abilities/sfx/ballboozle2.ogg")

## Plays the secondary impact cue when the empowered ball hits an opponent or phases a wall.
func play_impact_sfx() -> void:
	play_ability_sfx(SFX_IMPACT)

func _physics_process(delta: float) -> void:
	tick_cooldown(delta)
	if owner_player == null or not is_instance_valid(owner_player):
		return
	if owner_player.freeze or owner_player.combat_locked or owner_player.ko_dead or owner_player.is_stunned():
		return
	if is_cooldown_ready() and owner_player.is_ability_just_pressed():
		if owner_player.status_controller != null:
			owner_player.status_controller.add_status("BALL_BOY", -1.0, 1, owner_player)
		start_cooldown(COOLDOWN_SEC)
		play_ability_sfx(SFX_EMPOWER)
		emit_triggered({"event": "ballboozle_activated"})

func on_bat_hit_ball(ball_node: Node, _hit_dir: Vector2) -> void:
	if owner_player == null or not owner_player.has_status("BALL_BOY"):
		return
	if owner_player.status_controller != null:
		owner_player.status_controller.remove_status("BALL_BOY")
	if ball_node != null and ball_node.has_method("apply_boozled"):
		var dmg := AbilityCatalog.scale_capped(10.0, 13.0, get_ink_power())
		ball_node.apply_boozled(owner_player_num, SPEED_MULT, dmg)
		emit_triggered({
			"event": "ballboozle_empowered",
			"damage": dmg,
			"speed_mult": SPEED_MULT,
		})
