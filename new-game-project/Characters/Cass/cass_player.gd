class_name CassPlayer
extends Player

const SPECTRAL_DOOR_SCENE := preload("res://Characters/Cass/spectral_door.tscn")
const SpectralDoor := preload("res://Characters/Cass/spectral_door.gd")

const PLACE_HOLD_SEC: float = 1.0
const OPEN_DURATION_SEC: float = 2.0
const OPEN_COOLDOWN_SEC: float = 2.0
const MAX_ACTIVE_DOORS: int = 2
const PLACE_DISTANCE_PX: float = 84.0
const SUCTION_RADIUS_PX: float = 2.5 * METER_PX
const SUCTION_MIN_ACCEL: float = 2050.0
const SUCTION_MAX_ACCEL: float = 7200.0
const ENTER_RADIUS_PLAYER_PX: float = 56.0
const ENTER_RADIUS_BALL_PX: float = 46.0
const EXIT_OFFSET_PX: float = 46.0
const WALL_CLEARANCE_PX: float = 22.0
const BASE_LAUNCH_SPEED: float = 640.0
const MAX_LAUNCH_SPEED: float = 1100.0
const MIN_SLOW_PCT: float = 0.20
const MAX_SLOW_PCT: float = 0.35
const SLOW_DURATION_SEC: float = 3.5
const ENTITY_WARP_COOLDOWN_SEC: float = 0.25

@onready var door_open_sfx: AudioStreamPlayer = get_node_or_null("DoorOpenSFX") as AudioStreamPlayer
@onready var door_close_sfx: AudioStreamPlayer = get_node_or_null("DoorCloseSFX") as AudioStreamPlayer

var _doors: Array[SpectralDoor] = []
var _hold_time: float = 0.0
var _holding_place: bool = false
var _placed_this_hold: bool = false
var _doors_open_timer: float = 0.0
var _open_cooldown_remaining: float = 0.0
var _entity_warp_cooldowns: Dictionary = {}
var _preview_node: Node2D = null
var _preview_poly: Polygon2D = null


func _ready() -> void:
	character_id = "cass"
	super._ready()
	_ensure_preview_node()


func _exit_tree() -> void:
	_clear_doors_and_state()


func _ensure_preview_node() -> void:
	if _preview_node != null and is_instance_valid(_preview_node):
		return
	_preview_node = Node2D.new()
	_preview_node.name = "DoorPlacementPreview"
	_preview_node.top_level = true
	_preview_node.z_index = -1
	_preview_node.visible = false
	_preview_poly = Polygon2D.new()
	_preview_poly.polygon = PackedVector2Array([-7, -49, 8, -49, 8, 49, -7, 49])
	_preview_poly.color = Color(0.35, 0.95, 0.78, 0.35)
	_preview_node.add_child(_preview_poly)
	add_child(_preview_node)


func _get_ability_charge_display() -> Dictionary:
	if _holding_place and not _placed_this_hold:
		return {
			"ratio": clampf(_hold_time / PLACE_HOLD_SEC, 0.0, 1.0),
			"tint": Color(0.35, 0.95, 0.78, 1.0),
		}
	if _doors_open_timer > 0.001:
		return {
			"ratio": clampf(_doors_open_timer / OPEN_DURATION_SEC, 0.0, 1.0),
			"tint": Color(0.4, 0.95, 1.0, 1.0),
		}
	if _open_cooldown_remaining > 0.001:
		var ratio := clampf(1.0 - (_open_cooldown_remaining / OPEN_COOLDOWN_SEC), 0.0, 1.0)
		return {"ratio": ratio, "tint": Color(0.62, 0.62, 0.68, 1.0)}
	return {"ratio": 1.0, "tint": Color.WHITE}


func _tick_character_ability(delta: float) -> void:
	if _open_cooldown_remaining > 0.0:
		_open_cooldown_remaining = maxf(0.0, _open_cooldown_remaining - delta)

	_prune_invalid_doors()
	_tick_warp_cooldowns(delta)
	_tick_hold_and_tap(delta)

	if _doors_open_timer > 0.0:
		_doors_open_timer = maxf(0.0, _doors_open_timer - delta)
		if _doors.size() < MAX_ACTIVE_DOORS:
			_close_doors(false)
		else:
			var closed_early := _process_open_doors(delta)
			if not closed_early and _doors_open_timer <= 0.0:
				_close_doors(true)


func _tick_hold_and_tap(delta: float) -> void:
	if is_character_ability_just_pressed():
		_holding_place = true
		_placed_this_hold = false
		_hold_time = 0.0
		is_aiming_active = true

	if not _holding_place:
		return

	if is_character_ability_pressed():
		if not _placed_this_hold:
			_hold_time += delta
			var aim_dir := get_aim_direction()
			_update_preview(aim_dir, clampf(_hold_time / PLACE_HOLD_SEC, 0.0, 1.0))
			if _hold_time >= PLACE_HOLD_SEC:
				_place_door(aim_dir)
				_placed_this_hold = true
				is_aiming_active = false
				_hide_preview()
	else:
		var was_placed := _placed_this_hold
		_holding_place = false
		_placed_this_hold = false
		_hold_time = 0.0
		is_aiming_active = false
		_hide_preview()
		if not was_placed:
			_try_open_doors()


func _update_preview(aim_dir: Vector2, progress: float) -> void:
	_ensure_preview_node()
	var dir := aim_dir.normalized() if aim_dir.length_squared() >= 0.001 else Vector2.RIGHT
	_preview_node.global_position = _compute_door_spawn_pos(dir)
	_preview_node.global_rotation = dir.angle()
	_preview_node.visible = true
	if _preview_poly != null:
		_preview_poly.color = Color(0.35, 0.95, 0.78, lerpf(0.2, 0.75, progress))
		_preview_poly.scale = Vector2(1.0, lerpf(0.45, 1.0, progress))


func _hide_preview() -> void:
	if _preview_node != null and is_instance_valid(_preview_node):
		_preview_node.visible = false


func _compute_door_spawn_pos(aim_dir: Vector2) -> Vector2:
	var dir := aim_dir.normalized() if aim_dir.length_squared() >= 0.001 else Vector2.RIGHT
	var target := global_position + dir * PLACE_DISTANCE_PX
	var hit := _raycast_environment(global_position, target)
	if not hit.is_empty():
		var hit_pos := hit["position"] as Vector2
		return hit_pos - dir * WALL_CLEARANCE_PX
	return target


func _compute_safe_exit_pos(exit_door: SpectralDoor) -> Vector2:
	var normal := exit_door.get_exit_normal()
	var origin := exit_door.global_position
	var desired := origin + normal * EXIT_OFFSET_PX
	var hit := _raycast_environment(origin, desired)
	if not hit.is_empty():
		var hit_pos := hit["position"] as Vector2
		return hit_pos - normal * WALL_CLEARANCE_PX
	return desired


func _place_door(aim_dir: Vector2) -> void:
	var dir := aim_dir.normalized() if aim_dir.length_squared() >= 0.001 else Vector2.RIGHT
	var spawn_pos := _compute_door_spawn_pos(dir)
	var host := get_parent() if get_parent() != null else get_tree().current_scene
	if host == null:
		return

	while _doors.size() >= MAX_ACTIVE_DOORS:
		var oldest := _doors[0]
		_doors.remove_at(0)
		if oldest != null and is_instance_valid(oldest):
			oldest.queue_free()

	var door := SPECTRAL_DOOR_SCENE.instantiate() as SpectralDoor
	if door == null:
		return
	host.add_child(door)
	door.setup(self, spawn_pos, dir, SUCTION_RADIUS_PX)
	if _doors_open_timer > 0.0 and _doors.size() + 1 >= MAX_ACTIVE_DOORS:
		door.set_open(true)
	_doors.append(door)


func _try_open_doors() -> void:
	_prune_invalid_doors()
	if _doors.size() < MAX_ACTIVE_DOORS or _open_cooldown_remaining > 0.001:
		return
	_entity_warp_cooldowns.clear()
	_doors_open_timer = OPEN_DURATION_SEC
	_open_cooldown_remaining = OPEN_COOLDOWN_SEC
	for d in _doors:
		d.set_open(true)
	if door_open_sfx != null and door_open_sfx.stream != null:
		door_open_sfx.play()


func _close_doors(play_sfx: bool = true) -> void:
	var was_open := _doors_open_timer > 0.0
	_doors_open_timer = 0.0
	for d in _doors:
		if d != null and is_instance_valid(d):
			if d.is_open:
				was_open = true
			d.set_open(false)
	if play_sfx and was_open and door_close_sfx != null and door_close_sfx.stream != null:
		door_close_sfx.play()


func _process_open_doors(delta: float) -> bool:
	var launch_speed := AbilityCatalog.scale_capped(BASE_LAUNCH_SPEED, MAX_LAUNCH_SPEED, bat_power)
	var slow_pct := AbilityCatalog.scale_capped(MIN_SLOW_PCT, MAX_SLOW_PCT, ink_power)

	var opp := get_opponent()
	if opp != null and is_instance_valid(opp) and not opp.ko_dead and not opp.freeze:
		if not _is_entity_on_warp_cooldown(opp):
			_apply_enemy_suction(opp, delta)
			for i in range(MAX_ACTIVE_DOORS):
				var entry_door := _doors[i]
				if opp.global_position.distance_to(entry_door.global_position) <= ENTER_RADIUS_PLAYER_PX:
					var exit_door := _doors[1 - i]
					var exit_normal := exit_door.get_exit_normal()
					opp.global_position = _compute_safe_exit_pos(exit_door)
					opp.velocity = exit_normal * launch_speed
					var opp_pam := opp._get_ability_manager()
					if opp_pam != null and opp_pam.status_controller != null:
						opp_pam.status_controller.add_status("SLOW", SLOW_DURATION_SEC, 1, self, {"slow_pct": slow_pct})
					_mark_entity_warp_cooldown(opp)
					_close_doors(true)
					return true

	if not _is_entity_on_warp_cooldown(self):
		for i in range(MAX_ACTIVE_DOORS):
			var entry_door := _doors[i]
			if global_position.distance_to(entry_door.global_position) <= ENTER_RADIUS_PLAYER_PX:
				var exit_door := _doors[1 - i]
				var exit_normal := exit_door.get_exit_normal()
				global_position = _compute_safe_exit_pos(exit_door)
				velocity = exit_normal * maxf(velocity.length(), launch_speed)
				_mark_entity_warp_cooldown(self)
				break

	for node in get_tree().get_nodes_in_group("Ball"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		var b2d := node as Node2D
		if _is_entity_on_warp_cooldown(b2d):
			continue
		var trigger_r := ENTER_RADIUS_BALL_PX * maxf(1.0, b2d.scale.x)
		for i in range(MAX_ACTIVE_DOORS):
			var entry_door := _doors[i]
			if b2d.global_position.distance_to(entry_door.global_position) <= trigger_r:
				var exit_door := _doors[1 - i]
				var exit_normal := exit_door.get_exit_normal()
				var exit_pos := _compute_safe_exit_pos(exit_door)
				var cur_vel := (b2d as CharacterBody2D).velocity if b2d is CharacterBody2D else Vector2.ZERO
				var out_vel := exit_normal * maxf(cur_vel.length(), launch_speed)
				if b2d.has_method("teleport_to"):
					b2d.teleport_to(exit_pos, out_vel)
				else:
					b2d.global_position = exit_pos
					if "velocity" in b2d:
						b2d.set("velocity", out_vel)
				_mark_entity_warp_cooldown(b2d)
				break

	return false


func _apply_enemy_suction(opp: Player, delta: float) -> void:
	var closest_door: SpectralDoor = null
	var closest_dist := INF
	for d in _doors:
		var dist := opp.global_position.distance_to(d.global_position)
		if dist < closest_dist:
			closest_dist = dist
			closest_door = d
	if closest_door == null or closest_dist > SUCTION_RADIUS_PX or closest_dist <= 1.0:
		return
	var closeness := clampf(1.0 - (closest_dist / SUCTION_RADIUS_PX), 0.0, 1.0)
	var suction_accel := lerpf(SUCTION_MIN_ACCEL, SUCTION_MAX_ACCEL, pow(closeness, 1.3))
	var pull_dir := (closest_door.global_position - opp.global_position) / closest_dist
	opp.velocity += pull_dir * suction_accel * delta


func _prune_invalid_doors() -> void:
	for i in range(_doors.size() - 1, -1, -1):
		if _doors[i] == null or not is_instance_valid(_doors[i]):
			_doors.remove_at(i)


func _tick_warp_cooldowns(delta: float) -> void:
	if _entity_warp_cooldowns.is_empty():
		return
	var expired: Array = []
	for key in _entity_warp_cooldowns.keys():
		var rem := float(_entity_warp_cooldowns[key]) - delta
		if rem <= 0.0:
			expired.append(key)
		else:
			_entity_warp_cooldowns[key] = rem
	for key in expired:
		_entity_warp_cooldowns.erase(key)


func _is_entity_on_warp_cooldown(entity: Object) -> bool:
	return _entity_warp_cooldowns.has(entity.get_instance_id())


func _mark_entity_warp_cooldown(entity: Object) -> void:
	_entity_warp_cooldowns[entity.get_instance_id()] = ENTITY_WARP_COOLDOWN_SEC


func _raycast_environment(from_pos: Vector2, to_pos: Vector2) -> Dictionary:
	var world := get_world_2d()
	if world == null or world.direct_space_state == null:
		return {}
	if from_pos.distance_squared_to(to_pos) <= 0.01:
		return {}
	var query := PhysicsRayQueryParameters2D.create(from_pos, to_pos, 1)
	query.exclude = [get_rid()]
	return world.direct_space_state.intersect_ray(query)


func _cancel_hold() -> void:
	_holding_place = false
	_placed_this_hold = false
	_hold_time = 0.0
	is_aiming_active = false
	_hide_preview()


func _clear_doors_and_state() -> void:
	_cancel_hold()
	_doors_open_timer = 0.0
	_open_cooldown_remaining = 0.0
	_entity_warp_cooldowns.clear()
	for d in _doors:
		if d != null and is_instance_valid(d):
			d.queue_free()
	_doors.clear()


func _on_character_round_reset() -> void:
	_clear_doors_and_state()


func _on_character_freeze() -> void:
	_clear_doors_and_state()


func _on_character_knockout() -> void:
	_clear_doors_and_state()


func _on_character_stunned() -> void:
	_cancel_hold()
