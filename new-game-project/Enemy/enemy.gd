extends CharacterBody2D

const WORLD_SCALE : float = 4.5

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
var _cached_inking: Inking = null

var invince_time = .1
var invince = false
var dead = false
var health = 5
var speed = 1
var _alive_time : float = 0.0
var _hurt_flash : float = 0.0
var _facing_yaw : float = 0.0

func _exit_tree() -> void:
	var ink := _get_inking()
	if ink != null:
		ink.remove_gl_enemy(get_instance_id())

func _get_inking() -> Inking:
	if _cached_inking != null and is_instance_valid(_cached_inking):
		return _cached_inking
	_cached_inking = get_tree().get_first_node_in_group("Inking") as Inking
	return _cached_inking

func _get_nearest_player() -> Player:
	var players := get_tree().get_nodes_in_group("Player")
	var nearest: Player = null
	var best_dist_sq := INF
	for p in players:
		if p is Player and is_instance_valid(p):
			var dist_sq := global_position.distance_squared_to(p.global_position)
			if dist_sq < best_dist_sq:
				best_dist_sq = dist_sq
				nearest = p
	return nearest

func _physics_process(delta: float) -> void:
	_alive_time += delta
	_hurt_flash = maxf(_hurt_flash - delta * 4.0, 0.0)
	if dead:
		velocity.y += 44.1 * delta * 60.0
		move_and_slide()
		_sync_gl_enemy()
		return
	var target_player := _get_nearest_player()
	if target_player != null:
		velocity += global_position.direction_to(target_player.global_position + Vector2(0, -50.0 * WORLD_SCALE)) * delta * 5.0 * WORLD_SCALE * speed
		var target_yaw := 0.35 if target_player.global_position.x > global_position.x else -0.35
		_facing_yaw = lerpf(_facing_yaw, target_yaw, minf(delta * 8.0, 1.0))
		if sprite != null:
			sprite.flip_h = target_player.global_position.x < global_position.x
	move_and_slide()
	_sync_gl_enemy()

func _sync_gl_enemy() -> void:
	var ink := _get_inking()
	if ink != null and ink.is_gl_active():
		if sprite != null:
			sprite.visible = false
		var rot_euler := Vector3(0.0, _facing_yaw + sin(_alive_time * 3.0) * 0.2, sin(_alive_time * 2.2) * 0.08)
		ink.upsert_gl_enemy(get_instance_id(), "issac", global_position, rot_euler, _hurt_flash, 1.0)
	elif sprite != null:
		sprite.visible = true

func hit(direction : Vector2):
	if dead or invince:
		return
	health -= 1
	_hurt_flash = 1.0
	$hurtpart.restart()
	if health <= 0:
		die()
		return
	if health == 1:
		speed = 2
		$Mad.play()
	$hit.play()
	invince = true
	var hit_color = PvPManager.get_hit_ink_color(PvPManager.last_hitter)
	var ink := _get_inking()
	if ink != null:
		ink.splat_player(global_position, direction.normalized(), hit_color)
	modulate = Color("ff0000")
	var tween = get_tree().create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, .5)
	velocity -= direction
	await get_tree().create_timer(invince_time).timeout
	if is_inside_tree():
		invince = false

func die():
	if dead:
		return
	dead = true
	$Timer.stop()
	$death.play()
	$CollisionShape2D.set_deferred("disabled", true)
	velocity.y += 10.0 * WORLD_SCALE
	await get_tree().create_timer(2.0).timeout
	if not is_inside_tree():
		return
	var target_player := _get_nearest_player()
	var dir := -global_position.direction_to(target_player.global_position) if target_player != null else Vector2.UP
	Camera.add_trauma(1.0, dir)
	var ink := _get_inking()
	if ink != null:
		ink.remove_gl_enemy(get_instance_id())
	queue_free()

func _on_timer_timeout() -> void:
	if dead or not is_inside_tree():
		return
	var ink := _get_inking()
	if ink != null:
		ink.spawned_spot(Vector2(velocity.x * 0.002, 9.8), global_position, ink.create_circle_image(int(randf_range(1, 3))), 0.9, Color.BLACK)
