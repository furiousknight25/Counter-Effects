class_name DuelingPistolAbility
extends AbilityNode

const SNIPER_DAMAGE: float = 25.0
const BALL_SPEED_MULT: float = 1.1
const MAX_RANGE_PX: float = 1600.0
const BALL_HIT_RADIUS_PX: float = 34.0
const PLAYER_HIT_RADIUS_PX: float = 38.0
const TARGET_KNOCKBACK: float = 135.0 * Player.WORLD_SCALE
const SELF_RECOIL: float = 115.0 * Player.WORLD_SCALE
const SFX_COCK: AudioStream = preload("res://assets/abilities/sfx/gun1.ogg")
const SFX_SHOT: AudioStream = preload("res://assets/abilities/sfx/gun2.ogg")

func get_effective_cooldown() -> float:
	return AbilityCatalog.scale_capped(12.0, 7.0, get_bat_power())

func on_round_reset() -> void:
	super.on_round_reset()
	if owner_player != null:
		owner_player.is_aiming_active = false
		owner_player.clear_gun_cursor_override()

func on_unequipped() -> void:
	if owner_player != null:
		owner_player.is_aiming_active = false
		owner_player.clear_gun_cursor_override()

func on_owner_stunned() -> void:
	var was_aiming := is_aiming
	if was_aiming:
		is_aiming = false
		set_runtime_state(0.0)
		if owner_player != null:
			owner_player.is_aiming_active = false
			owner_player.clear_gun_cursor_override()

func _physics_process(delta: float) -> void:
	tick_cooldown(delta)
	if owner_player == null or not is_instance_valid(owner_player):
		return
	if owner_player.freeze or owner_player.combat_locked or owner_player.ko_dead or owner_player.is_stunned():
		on_owner_stunned()
		return

	if not is_aiming:
		if is_cooldown_ready() and owner_player.is_ability_just_pressed():
			is_aiming = true
			owner_player.is_aiming_active = true
			owner_player.set_gun_cursor_active()
			set_runtime_state(1.0)
			play_ability_sfx(SFX_COCK)
	else:
		if not owner_player.is_ability_pressed():
			is_aiming = false
			owner_player.is_aiming_active = false
			owner_player.release_gun_cursor_after_delay(1.0)
			set_runtime_state(0.0)
			_fire_shot()

func _fire_shot() -> void:
	play_ability_sfx(SFX_SHOT)
	var aim := owner_player.get_aim_direction().normalized()
	if aim.length_squared() < 0.001:
		aim = Vector2.RIGHT
	var start_pos := owner_player.global_position
	var end_pos := start_pos + aim * MAX_RANGE_PX

	var world := owner_player.get_world_2d()
	if world != null and world.direct_space_state != null:
		var query := PhysicsRayQueryParameters2D.create(start_pos, end_pos, 1)
		query.exclude = [owner_player.get_rid()]
		var hit := world.direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			end_pos = hit["position"] as Vector2

	var ink := get_inking()
	if ink != null:
		ink.splat_line(start_pos, end_pos, AbilityCatalog.METER_PX, PvPManager.get_hit_ink_color(owner_player_num))

	var hit_opp := false
	var opp := get_opponent()
	if opp != null and not opp.ko_dead:
		var closest := Geometry2D.get_closest_point_to_segment(opp.global_position, start_pos, end_pos)
		if closest.distance_to(opp.global_position) <= PLAYER_HIT_RADIUS_PX:
			hit_opp = true
			opp.take_damage(SNIPER_DAMAGE, owner_player, aim * TARGET_KNOCKBACK, "dueling_pistol")

	var hit_balls := 0
	for node in owner_player.get_tree().get_nodes_in_group("Ball"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		var b2d := node as Node2D
		var closest_b := Geometry2D.get_closest_point_to_segment(b2d.global_position, start_pos, end_pos)
		if closest_b.distance_to(b2d.global_position) <= BALL_HIT_RADIUS_PX * maxf(1.0, b2d.scale.x):
			hit_balls += 1
			PvPManager.register_hit(owner_player_num)
			if node.has_method("hit_ball"):
				node.hit_ball(aim, 0.0, owner_player)
			if node.has_method("apply_speed_multiplier"):
				node.apply_speed_multiplier(BALL_SPEED_MULT, aim)

	owner_player.velocity += -aim * SELF_RECOIL
	start_cooldown(get_effective_cooldown())
	emit_triggered({
		"event": "dueling_pistol_fired",
		"start": start_pos,
		"end": end_pos,
		"hit_opponent": hit_opp,
		"hit_balls": hit_balls,
	})
