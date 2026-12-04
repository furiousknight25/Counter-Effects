extends CharacterBody2D
class_name Ball
## HOW TO USE
# you only really need to acess the bottom two functions, hit_ball to move the ball and hit_object
@onready var spring_x: Spring = $SpringX
@onready var spring_y: Spring = $SpringY
@onready var visual_follow_line: VisualFollowLine = $VisualFollowLine
@onready var collision_shape_2d: CollisionShape2D = $CollisionShape2D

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
const BASE_SPEED : float = 1.0 * WORLD_SCALE
const BASE_STRENGTH : float = 12.0 * WORLD_SCALE
const MIN_STRENGTH : float = 18.0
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
var trail_color : Color = Color.WHITE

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

func set_state_freezing(freeze_time: float = 0) -> void:
	_freeze_epoch += 1
	var local_epoch := _freeze_epoch
	cur_state = STATES.FREEZE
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

func freeze_process(_delta) -> void:
	pass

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
			var rem := collision.get_remainder()
			if rem.length_squared() > 0.001:
				move_and_collide(rem)
			if visual_follow_line != null:
				visual_follow_line.spawn_line(global_position)
			return

		var normal := collision.get_normal()
		if collider != null:
			velocity = velocity.bounce(normal)
			if has_node("Sounds/BallBounce"):
				$Sounds/BallBounce.play()
		hit_object(collider)

	if visual_follow_line != null:
		visual_follow_line.spawn_line(global_position)

func hit_ball(direction: Vector2, freeze_length: float = 0.0) -> void:
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	if boozled_active:
		boozled_phase_charges += 1
	trail_color = PvPManager.get_hit_ink_color(PvPManager.last_hitter)
	if freeze_length > 0.0:
		set_state_freezing(freeze_length)
	var ink := get_inking()
	var hit_color := PvPManager.get_hit_ink_color(PvPManager.last_hitter)
	if ink != null:
		ink.splat_ball(global_position, direction.normalized(), hit_color, ink_radius_multiplier)

	direction = direction.normalized()
	if Camera != null:
		Camera.add_trauma(strength * 0.0001, direction)
	speed += strength
	velocity = direction * speed

	if has_node("Sounds/Ink1"):
		$Sounds/Ink1.play()
	if has_node("Sounds/BallHit"):
		$Sounds/BallHit.play()
	SignalBus.emit_signal("ball_hit")
	SignalBus.emit_signal("ball_hit_by_player", PvPManager.last_hitter)

	if not round_has_started:
		round_has_started = true

func apply_speed_multiplier(mult: float, fallback_dir: Vector2 = Vector2.RIGHT) -> void:
	var dir := velocity.normalized() if velocity.length_squared() >= 0.001 else fallback_dir.normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT
	if not round_has_started:
		round_has_started = true
		speed = maxf(speed, strength)
	speed = maxf(base_speed, speed * mult)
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
		if boozled_active and target_player.player_number != boozled_owner_num and not target_player.ko_dead:
			var dmg := boozled_damage
			var owner_p := _find_player_by_num(boozled_owner_num)
			clear_boozled()
			target_player.take_damage(dmg, owner_p, velocity * 0.45, "ballboozle")
			if owner_p != null:
				var bb := owner_p.get_ability_node("ballboozle")
				if bb != null and bb.has_method("emit_triggered"):
					bb.emit_triggered({"target": target_player.player_number, "damage": dmg})
		elif object.is_in_group("Hitable") and object.has_method("hit"):
			object.hit(velocity)
		set_collision_mask_value(3, false)
		set_collision_layer_value(2, false)
		await get_tree().create_timer(0.2).timeout
		if not is_inside_tree():
			return
		set_collision_mask_value(3, true)
		set_collision_layer_value(2, true)
	elif object.is_in_group("Hitable") and object.has_method("hit"):
		object.hit(velocity)

func drop_the_ball(amt, vel):
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	if amt < 100:
		amt += 1
		vel += 0.2 * WORLD_SCALE
		position.y += vel
		drop_the_ball(amt, vel)

func _on_end_game_timer_timeout() -> void:
	set_state_freezing()

func reset() -> void:
	_freeze_epoch += 1
	speed = base_speed
	strength = BASE_STRENGTH
	velocity = Vector2.ZERO
	round_has_started = false
	scale = Vector2.ONE
	clear_boozled()
	_clear_all_wall_exceptions()
	cur_state = STATES.MOVING
	if collision_shape_2d != null:
		collision_shape_2d.set_deferred("disabled", false)
