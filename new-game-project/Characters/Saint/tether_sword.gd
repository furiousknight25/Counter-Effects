class_name TetherSword
extends Node2D

signal embedded_in_wall(hit_pos: Vector2)
signal embedded_in_player(target: Player)
signal returned_to_hand(los_broken: bool)

enum State { FLYING, EMBEDDED_WALL, EMBEDDED_PLAYER, RETURNING }

const SPEED: float = 3800.0
const MAX_RANGE: float = 1100.0
const BALL_RADIUS: float = 32.0
const PLAYER_RADIUS: float = 36.0
const RETURN_SPEED: float = 4200.0
const RETURN_ARRIVE_DIST: float = 42.0
const BALL_DAMAGE_EXCLUDE_MARGIN: float = 8.0

@onready var rope_line: Line2D = get_node_or_null("RopeLine") as Line2D
@onready var blade_visual: Node2D = get_node_or_null("BladeVisual") as Node2D

var owner_player: Player = null
var state: State = State.FLYING
var flight_dir: Vector2 = Vector2.RIGHT
var traveled_dist: float = 0.0
var embedded_target: Player = null
var embedded_offset: Vector2 = Vector2.ZERO
var wall_normal: Vector2 = Vector2.UP
var _hit_balls: Array[Node] = []
var _los_broken_return: bool = false


func launch(p_owner: Player, start_pos: Vector2, dir: Vector2) -> void:
	owner_player = p_owner
	flight_dir = dir.normalized() if dir.length_squared() >= 0.001 else Vector2.RIGHT
	traveled_dist = 0.0
	embedded_target = null
	embedded_offset = Vector2.ZERO
	_hit_balls.clear()
	_los_broken_return = false
	state = State.FLYING

	var spawn_pos := start_pos
	if owner_player != null:
		var wall_hit := _raycast_environment(owner_player.global_position, start_pos)
		var seg_end := wall_hit["position"] as Vector2 if not wall_hit.is_empty() else start_pos
		_check_ball_hits_on_segment(owner_player.global_position, seg_end)
		if _try_embed_opponent_on_segment(owner_player.global_position, seg_end):
			_sync_visuals()
			return
		if not wall_hit.is_empty():
			global_position = seg_end
			wall_normal = wall_hit["normal"] as Vector2
			state = State.EMBEDDED_WALL
			_sync_visuals()
			embedded_in_wall.emit(global_position)
			return

	global_position = spawn_pos
	_sync_visuals()


func _physics_process(delta: float) -> void:
	if owner_player == null or not is_instance_valid(owner_player) or owner_player.ko_dead or owner_player.freeze:
		queue_free()
		return

	match state:
		State.FLYING:
			_tick_flying(delta)
		State.EMBEDDED_PLAYER:
			if embedded_target == null or not is_instance_valid(embedded_target) or embedded_target.ko_dead or embedded_target.freeze:
				start_return(false)
			else:
				global_position = embedded_target.global_position + embedded_offset
		State.RETURNING:
			_tick_returning(delta)

	_sync_visuals()


func _tick_flying(delta: float) -> void:
	var remaining := MAX_RANGE - traveled_dist
	if remaining <= 0.5:
		start_return(false)
		return

	var step_dist := minf(SPEED * delta, remaining)
	var from_pos := global_position
	var next_pos := from_pos + flight_dir * step_dist
	var seg_end := next_pos
	var wall_hit := _raycast_environment(from_pos, next_pos)
	if not wall_hit.is_empty():
		seg_end = wall_hit["position"] as Vector2

	_check_ball_hits_on_segment(from_pos, seg_end)

	if _try_embed_opponent_on_segment(from_pos, seg_end):
		return

	if not wall_hit.is_empty():
		global_position = wall_hit["position"] as Vector2
		wall_normal = wall_hit["normal"] as Vector2
		state = State.EMBEDDED_WALL
		embedded_in_wall.emit(global_position)
		return

	global_position = next_pos
	traveled_dist += step_dist
	if traveled_dist >= MAX_RANGE - 0.5:
		start_return(false)


func _try_embed_opponent_on_segment(from_pos: Vector2, seg_end: Vector2) -> bool:
	var opp := owner_player.get_opponent()
	if opp == null or not is_instance_valid(opp) or opp.ko_dead or opp.freeze:
		return false
	var closest_opp := Geometry2D.get_closest_point_to_segment(opp.global_position, from_pos, seg_end)
	if closest_opp.distance_to(opp.global_position) > PLAYER_RADIUS:
		return false
	global_position = closest_opp
	var dmg := AbilityCatalog.get_bat_damage(owner_player.bat_power)
	opp.take_damage(dmg, owner_player, flight_dir * (45.0 * Player.WORLD_SCALE), "saint_sword")
	embedded_target = opp
	embedded_offset = global_position - opp.global_position
	state = State.EMBEDDED_PLAYER
	embedded_in_player.emit(opp)
	return true


func _check_ball_hits_on_segment(from_pos: Vector2, seg_end: Vector2) -> void:
	for node in owner_player.get_tree().get_nodes_in_group("Ball"):
		if not is_instance_valid(node) or not (node is Node2D) or (node in _hit_balls):
			continue
		var b2d := node as Node2D
		var radius := BALL_RADIUS * maxf(1.0, b2d.scale.x)
		var closest := Geometry2D.get_closest_point_to_segment(b2d.global_position, from_pos, seg_end)
		if closest.distance_to(b2d.global_position) <= radius:
			_hit_balls.append(node)
			PvPManager.register_hit(owner_player.player_number)
			if node.has_method("hit_ball"):
				node.hit_ball(flight_dir, 0.0, owner_player)


func has_clear_line_of_sight() -> bool:
	if owner_player == null or not is_instance_valid(owner_player):
		return false
	var from_pos := owner_player.global_position
	var delta_vec := global_position - from_pos
	var dist := delta_vec.length()
	if dist <= 16.0:
		return true
	var to_pos := global_position
	if state == State.EMBEDDED_WALL:
		# Offset back from the embedded wall surface so the target wall itself doesn't self-occlude.
		to_pos = global_position - (delta_vec / dist) * BALL_DAMAGE_EXCLUDE_MARGIN
	var hit := _raycast_environment(from_pos, to_pos)
	return hit.is_empty()


func notify_los_broken() -> void:
	_los_broken_return = true
	if rope_line != null:
		rope_line.default_color = Color(1.0, 0.25, 0.25, 0.9)


func start_return(los_broken: bool = false) -> void:
	if state == State.RETURNING:
		return
	_los_broken_return = _los_broken_return or los_broken
	embedded_target = null
	state = State.RETURNING


func _tick_returning(delta: float) -> void:
	var target_pos := owner_player.global_position
	var to_owner := target_pos - global_position
	var dist := to_owner.length()
	if dist <= RETURN_ARRIVE_DIST:
		returned_to_hand.emit(_los_broken_return)
		queue_free()
		return
	var step := minf(RETURN_SPEED * delta, dist)
	global_position += (to_owner / dist) * step
	if global_position.distance_to(target_pos) <= RETURN_ARRIVE_DIST:
		returned_to_hand.emit(_los_broken_return)
		queue_free()


func _raycast_environment(from_pos: Vector2, to_pos: Vector2) -> Dictionary:
	var world := get_world_2d()
	if world == null or world.direct_space_state == null:
		return {}
	if from_pos.distance_squared_to(to_pos) <= 0.01:
		return {}
	var query := PhysicsRayQueryParameters2D.create(from_pos, to_pos, 1)
	var excludes: Array[RID] = []
	if owner_player != null and is_instance_valid(owner_player):
		excludes.append(owner_player.get_rid())
	if embedded_target != null and is_instance_valid(embedded_target):
		excludes.append(embedded_target.get_rid())
	query.exclude = excludes
	return world.direct_space_state.intersect_ray(query)


func _sync_visuals() -> void:
	if blade_visual != null:
		blade_visual.rotation = flight_dir.angle()
	if rope_line != null:
		if state == State.RETURNING and _los_broken_return:
			rope_line.visible = false
		elif owner_player != null and is_instance_valid(owner_player):
			rope_line.visible = true
			rope_line.clear_points()
			rope_line.add_point(to_local(owner_player.global_position))
			rope_line.add_point(Vector2.ZERO)
		else:
			rope_line.visible = false
