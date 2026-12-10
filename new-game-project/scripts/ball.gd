extends CharacterBody2D
class_name Ball
## HOW TO USE
# you only really need to acess the bottom two functions, hit_ball to move the ball and hit_object
@onready var spring_x: Spring = $SpringX
@onready var spring_y: Spring = $SpringY
@onready var visual_follow_line: VisualFollowLine = $VisualFollowLine
@onready var collision_shape_2d: CollisionShape2D = $CollisionShape2D
@onready var team: Polygon2D = $Polygon2D/Team

var _cached_inking: Inking = null
func get_inking() -> Inking:
	if _cached_inking != null and is_instance_valid(_cached_inking):
		return _cached_inking
	var nodes = get_tree().get_nodes_in_group("Inking")
	if nodes.size() > 0:
		_cached_inking = nodes[0] as Inking
		return _cached_inking
	return null

const WORLD_SCALE : float = 4.5
const BASE_SPEED : float = 12.0 * WORLD_SCALE
const MIN_POST_HIT_SPEED : float = 100.0 * WORLD_SCALE
const BABY_MIN_POST_HIT_SPEED : float = 300.0
const BABY_BASE_SPEED : float = 23.0
const BASE_STRENGTH : float = 25.0 * WORLD_SCALE
const BASE_TRAIL_WIDTH_PX : float = 20.0
const LINEAR_SPEED_RATE : float = 48.0 * WORLD_SCALE

@export var spring_enabled = false
@export var ink_radius_multiplier : float = 1.0
@export var is_baby_ball : bool = false
var base_speed : float = BASE_SPEED
var speed : float = BASE_SPEED
var strength : float = BASE_STRENGTH

enum STATES {FREEZE, MOVING}
var cur_state = STATES.MOVING
var _freeze_epoch : int = 0

var round_has_started : bool = false
var last_hitter_num : int = 0
var last_hitter_bat_power : int = 0
var last_hitter_ink_power : int = 0
var trail_active : bool = false
var trail_color : Color = Color.WHITE
var trail_width_px : float = BASE_TRAIL_WIDTH_PX
var _has_prev_trail_pos : bool = false
var _prev_trail_pos : Vector2 = Vector2.ZERO

var boozled_active : bool = false
var boozled_owner_num : int = 0
var boozled_phase_charges : int = 0
var boozled_damage : float = 10.0
var _phased_walls : Array[Dictionary] = []

func _ready() -> void:
	if spring_x != null:
		spring_x.goal = global_position.x
	if spring_y != null:
		spring_y.goal = global_position.y
	SignalBus.connect("reset", reset)

func _physics_process(delta: float) -> void:
	_update_phased_walls(delta)
	match cur_state:
		STATES.FREEZE:
			freeze_process(delta)
		STATES.MOVING:
			moving_process(delta)

func _get_min_post_hit_speed() -> float:
	return MIN_POST_HIT_SPEED

func set_state_freezing(freeze_time: float = 0) -> void:
	_freeze_epoch += 1
	var local_epoch := _freeze_epoch
	cur_state = STATES.FREEZE
	_has_prev_trail_pos = false
	if collision_shape_2d != null:
		collision_shape_2d.set_deferred("disabled", true)
	if freeze_time > 0.0:
		# Freeze only this ball briefly on impact rather than scaling Engine.time_scale globally.
		await get_tree().create_timer(freeze_time, false, false, true).timeout
		if not is_inside_tree() or local_epoch != _freeze_epoch:
			return
		set_state_moving()

func set_state_moving() -> void:
	_freeze_epoch += 1
	if collision_shape_2d != null:
		collision_shape_2d.set_deferred("disabled", false)
	cur_state = STATES.MOVING
	if trail_active and not _has_prev_trail_pos:
		_prev_trail_pos = global_position
		_has_prev_trail_pos = true

func freeze_process(_delta) -> void:
	pass

func _emit_trail_to(target_pos: Vector2, force: bool = false) -> void:
	if not trail_active:
		return
	var ink := get_inking()
	if ink == null:
		_prev_trail_pos = target_pos
		_has_prev_trail_pos = true
		return
	if not _has_prev_trail_pos:
		ink.splat_line(target_pos, target_pos, trail_width_px, trail_color, true)
		_prev_trail_pos = target_pos
		_has_prev_trail_pos = true
		return
	var min_step := maxf(4.0, trail_width_px * 0.25)
	if force or _prev_trail_pos.distance_to(target_pos) >= min_step:
		ink.splat_line(_prev_trail_pos, target_pos, trail_width_px, trail_color, false)
		_prev_trail_pos = target_pos

## Warps the ball safely across portals without painting a connecting ink streak.
func teleport_to(world_pos: Vector2, new_velocity: Vector2 = velocity) -> void:
	_emit_trail_to(global_position, true)
	global_position = world_pos
	_prev_trail_pos = global_position
	_has_prev_trail_pos = trail_active
	if spring_x != null:
		spring_x.goal = global_position.x
	if spring_y != null:
		spring_y.goal = global_position.y
	velocity = new_velocity
	speed = maxf(speed, new_velocity.length())

func moving_process(delta: float) -> void:
	if spring_enabled and spring_x != null and spring_y != null:
		velocity.x += spring_x.interpolate_spring(position.x, delta) * delta
		velocity.y += spring_y.interpolate_spring(position.y, delta) * delta

	var motion := velocity * delta
	var collision := move_and_collide(motion)
	if collision != null:
		var collider := collision.get_collider()
		if collider is Node and boozled_active and boozled_phase_charges > 0 and _is_interior_wall(collider, collision.get_position()):
			boozled_phase_charges -= 1
			_grant_wall_phase_exception(collider as Node)
			var bb_wall := _get_boozle_ability_node()
			if bb_wall != null and bb_wall.has_method("play_impact_sfx"):
				bb_wall.play_impact_sfx()
			var rem := collision.get_remainder()
			if rem.length_squared() > 0.001:
				move_and_collide(rem)
			_emit_trail_to(global_position, true)
			if visual_follow_line != null:
				visual_follow_line.spawn_line(global_position)
			return

		_emit_trail_to(global_position, true)
		var normal := collision.get_normal()
		if collider != null:
			velocity = velocity.bounce(normal)
			if has_node("Sounds/BallBounce"):
				$Sounds/BallBounce.play()
		hit_object(collider)
	else:
		_emit_trail_to(global_position, false)

	if visual_follow_line != null:
		visual_follow_line.spawn_line(global_position)

func hit_ball(direction: Vector2, freeze_length: float = 0.0, hitter: Player = null) -> void:
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	direction = direction.normalized()
	
	
	# Flush any active previous-owner trail up to the bat contact point before changing colors.
	_emit_trail_to(global_position, true)

	var resolved_hitter := hitter
	if resolved_hitter == null:
		resolved_hitter = _find_player_by_num(PvPManager.last_hitter)
	last_hitter_num = resolved_hitter.player_number if resolved_hitter != null else PvPManager.last_hitter
	last_hitter_bat_power = resolved_hitter.bat_power if resolved_hitter != null else 0
	last_hitter_ink_power = resolved_hitter.ink_power if resolved_hitter != null else 0
	
	for i in get_collision_exceptions():
		remove_collision_exception_with(i)

	add_collision_exception_with(resolved_hitter)
	
	if boozled_active:
		boozled_phase_charges += 1
	trail_color = PvPManager.get_hit_ink_color(last_hitter_num)
	team.color = trail_color
	
	trail_width_px = BASE_TRAIL_WIDTH_PX * AbilityCatalog.get_ball_ink_width_mult(last_hitter_ink_power, is_baby_ball)
	trail_active = last_hitter_num != 0
	_has_prev_trail_pos = false

	var ink := get_inking()
	if ink != null and trail_active:
		ink.splat_ball(global_position, direction, trail_color, ink_radius_multiplier)
		ink.splat_line(global_position, global_position, trail_width_px, trail_color, true)
		_prev_trail_pos = global_position
		_has_prev_trail_pos = true

	if freeze_length > 0.0:
		set_state_freezing(freeze_length)

	if Camera != null:
		Camera.add_trauma(strength * 0.0001, direction)
	var ramp := AbilityCatalog.get_ball_speed_ramp(last_hitter_bat_power, is_baby_ball)
	speed = maxf(_get_min_post_hit_speed(), speed + strength * ramp)
	var tween = get_tree().create_tween()
	var final = direction * speed
	var finalp = hitter.velocity
	
	velocity *= 0
	hitter.velocity *= .1
	tween.tween_property(self, "velocity", final, .3)
	tween.parallel().tween_property(hitter, "velocity", finalp, .3)

	if has_node("Sounds/Ink1"):
		$Sounds/Ink1.play()
	if has_node("Sounds/BallHit"):
		$Sounds/BallHit.play()
	SignalBus.emit_signal("ball_hit")
	SignalBus.emit_signal("ball_hit_by_player", last_hitter_num)

	if not round_has_started:
		round_has_started = true

func apply_speed_multiplier(mult: float, fallback_dir: Vector2 = Vector2.RIGHT) -> void:
	var dir := velocity.normalized() if velocity.length_squared() >= 0.001 else fallback_dir.normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT
	var min_spd := _get_min_post_hit_speed()
	if not round_has_started:
		round_has_started = true
		speed = maxf(speed, min_spd)
	speed = maxf(min_spd, speed * mult)
	velocity = dir * speed

func apply_boozled(owner_num: int, speed_mult: float, damage: float) -> void:
	var already_boozled := boozled_active
	boozled_active = true
	boozled_owner_num = owner_num
	boozled_damage = damage
	if not already_boozled:
		boozled_phase_charges = maxi(1, boozled_phase_charges + 1)
	modulate = Color(1.0, 0.72, 1.0, 1.0)
	if not is_equal_approx(speed_mult, 1.0):
		apply_speed_multiplier(speed_mult)

func clear_boozled() -> void:
	boozled_active = false
	boozled_owner_num = 0
	boozled_phase_charges = 0
	boozled_damage = 10.0
	modulate = Color.WHITE

func _is_interior_wall(collider: Object, contact_pos: Vector2) -> bool:
	if not (collider is StaticBody2D):
		return false
	var body := collider as Node
	if body.name == "StaticBody2D":
		return false
	var local_pos := contact_pos
	var ink := get_inking()
	if ink != null:
		local_pos = ink.get_global_transform().affine_inverse() * contact_pos
	elif get_parent() is Node2D:
		local_pos = (get_parent() as Node2D).to_local(contact_pos)
	if local_pos.x <= 85.0 or local_pos.x >= 995.0 or local_pos.y <= 85.0 or local_pos.y >= 995.0:
		return false
	return true

func _grant_wall_phase_exception(wall: Node) -> void:
	if wall is CollisionObject2D:
		add_collision_exception_with(wall)
		_phased_walls.append({"body": wall, "elapsed": 0.0})

func _update_phased_walls(delta: float) -> void:
	if _phased_walls.is_empty():
		return
	var space := get_world_2d().direct_space_state
	var shape: Shape2D = collision_shape_2d.shape if collision_shape_2d != null else null
	for idx in range(_phased_walls.size() - 1, -1, -1):
		var entry: Dictionary = _phased_walls[idx]
		entry["elapsed"] = float(entry["elapsed"]) + delta
		var body: Node = entry.get("body", null)
		if body == null or not is_instance_valid(body):
			_phased_walls.remove_at(idx)
			continue
		var elapsed := float(entry["elapsed"])
		if elapsed < 0.05:
			continue
		var still_overlapping := false
		if elapsed < 1.5 and space != null and shape != null:
			var query := PhysicsShapeQueryParameters2D.new()
			query.shape = shape
			query.transform = collision_shape_2d.global_transform
			query.collision_mask = 1
			var hits := space.intersect_shape(query, 16)
			for h in hits:
				if h.get("collider") == body:
					still_overlapping = true
					break
		if not still_overlapping or elapsed >= 1.5:
			remove_collision_exception_with(body)
			_phased_walls.remove_at(idx)

func _clear_all_wall_exceptions() -> void:
	for entry in _phased_walls:
		var body: Node = entry.get("body", null)
		if body != null and is_instance_valid(body):
			remove_collision_exception_with(body)
	_phased_walls.clear()

func _find_player_by_num(p_num: int) -> Player:
	for node in get_tree().get_nodes_in_group("Player"):
		if node is Player and node.player_number == p_num:
			return node as Player
	return null

func hit_object(object: Object) -> void:
	if object == null:
		return
	if object is Player:
		var target_player := object as Player
		if round_has_started and last_hitter_num != 0 and not target_player.ko_dead:
			var owner_p := _find_player_by_num(last_hitter_num)
			var dmg := AbilityCatalog.get_ball_damage(last_hitter_ink_power, is_baby_ball)
			var source := "ball"
			if boozled_active:
				dmg += boozled_damage
				source = "ballboozle"
				var bb := _get_boozle_ability_node()
				clear_boozled()
				if bb != null:
					if bb.has_method("play_impact_sfx"):
						bb.play_impact_sfx()
					if bb.has_method("emit_triggered"):
						bb.emit_triggered({"target": target_player.player_number, "damage": dmg})
			target_player.on_ball_hit(dmg, owner_p, velocity * 0.15, velocity, source)
		set_collision_mask_value(3, false)
		set_collision_layer_value(2, false)
		await get_tree().create_timer(0.2).timeout
		if not is_inside_tree():
			return
		set_collision_mask_value(3, true)
		set_collision_layer_value(2, true)
	elif object.is_in_group("Hitable") and object.has_method("hit"):
		object.hit(velocity)

func drop_the_ball(amt, vel, expected_epoch: int = -1):
	var local_epoch := _freeze_epoch if expected_epoch < 0 else expected_epoch
	if not is_inside_tree() or local_epoch != _freeze_epoch:
		return
	await get_tree().physics_frame
	if not is_inside_tree() or local_epoch != _freeze_epoch:
		return
	if amt < 100:
		amt += 1
		vel += 0.2 * WORLD_SCALE
		position.y += vel
		drop_the_ball(amt, vel, local_epoch)

func _on_end_game_timer_timeout() -> void:
	set_state_freezing()

func _get_boozle_ability_node() -> AbilityNode:
	var boozle_owner := _find_player_by_num(boozled_owner_num)
	if boozle_owner == null or not boozle_owner.has_method("get_ability_node"):
		return null
	return boozle_owner.get_ability_node("ballboozle") as AbilityNode

func reset() -> void:
	_freeze_epoch += 1
	speed = base_speed
	strength = BASE_STRENGTH * (0.5 if is_baby_ball else 1.0)
	velocity = Vector2.ZERO
	round_has_started = false
	last_hitter_num = 0
	last_hitter_bat_power = 0
	last_hitter_ink_power = 0
	trail_active = false
	trail_color = Color.WHITE
	trail_width_px = BASE_TRAIL_WIDTH_PX * (AbilityCatalog.BABY_BALL_INK_WIDTH_RATIO if is_baby_ball else 1.0)
	_has_prev_trail_pos = false
	_prev_trail_pos = Vector2.ZERO
	scale = Vector2.ONE
	clear_boozled()
	_clear_all_wall_exceptions()
	cur_state = STATES.MOVING
	if collision_shape_2d != null:
		collision_shape_2d.set_deferred("disabled", false)
