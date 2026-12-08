class_name SaintPlayer
extends Player

const TETHER_SWORD_SCENE := preload("res://Characters/Saint/tether_sword.tscn")
const TetherSword := preload("res://Characters/Saint/tether_sword.gd")

const COOLDOWN_RECLAIM_SEC: float = 4.0
const COOLDOWN_MISS_SEC: float = 1.75
const COOLDOWN_LOS_BREAK_SEC: float = 3.5
const REEL_MAX_DURATION_SEC: float = 0.80
const OPPONENT_REEL_MAX_DURATION_SEC: float = 0.55
const WALL_PULL_ACCEL: float = 9800.0
const WALL_PULL_MAX_SPEED: float = 1750.0
const WALL_PULL_DAMPING: float = 3.2
const WALL_PULL_STEER_ACCEL: float = 1400.0
const WALL_PULL_MIN_RELEASE_TIME: float = 0.08
const WALL_REEL_SPEED: float = 1350.0
const PLAYER_PULL_SPEED: float = 1350.0
const WALL_ARRIVE_DIST: float = 48.0
const PLAYER_ARRIVE_DIST: float = 72.0

enum PullMode { NONE, WALL, OPPONENT }

var _sword: TetherSword = null
var _cooldown_remaining: float = 0.0
var _cooldown_duration: float = COOLDOWN_RECLAIM_SEC
var _pending_cooldown: float = COOLDOWN_RECLAIM_SEC
var _pull_mode: PullMode = PullMode.NONE
var _pull_timer: float = 0.0
var _pull_elapsed: float = 0.0


func _ready() -> void:
	character_id = "saint"
	super._ready()


func _exit_tree() -> void:
	_clear_tether_state()


func _can_bat_swing() -> bool:
	return _sword == null or not is_instance_valid(_sword)


func _get_ability_charge_display() -> Dictionary:
	if _sword != null and is_instance_valid(_sword):
		return {"ratio": 0.0, "tint": Color(1.0, 0.72, 0.25, 1.0)}
	if _cooldown_remaining > 0.001:
		var denom := maxf(0.01, _cooldown_duration)
		var ratio := clampf(1.0 - (_cooldown_remaining / denom), 0.0, 1.0)
		return {"ratio": ratio, "tint": Color(0.62, 0.62, 0.68, 1.0)}
	return {"ratio": 1.0, "tint": Color.WHITE}


func _tick_character_ability(delta: float) -> void:
	if _cooldown_remaining > 0.0:
		_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)

	if _sword != null and not is_instance_valid(_sword):
		_sword = null
		_pull_mode = PullMode.NONE

	if _pull_mode == PullMode.OPPONENT:
		_tick_opponent_pull(delta)
		return

	if _pull_mode == PullMode.WALL:
		return

	if _sword != null:
		if _sword.state in [TetherSword.State.FLYING, TetherSword.State.EMBEDDED_WALL, TetherSword.State.EMBEDDED_PLAYER]:
			if not _sword.has_clear_line_of_sight():
				_sword.notify_los_broken()
				_pending_cooldown = COOLDOWN_LOS_BREAK_SEC
				_sword.start_return(true)
				return

	if is_character_ability_just_pressed():
		_handle_character_ability_press()


func _handle_character_ability_press() -> void:
	if _sword == null:
		if _cooldown_remaining <= 0.001:
			_throw_sword()
		return

	match _sword.state:
		TetherSword.State.FLYING:
			_pending_cooldown = COOLDOWN_MISS_SEC
			_sword.start_return(false)
		TetherSword.State.EMBEDDED_WALL:
			_pull_mode = PullMode.WALL
			_pull_timer = REEL_MAX_DURATION_SEC
			_pull_elapsed = 0.0
		TetherSword.State.EMBEDDED_PLAYER:
			_pull_mode = PullMode.OPPONENT
			_pull_timer = OPPONENT_REEL_MAX_DURATION_SEC
			_pull_elapsed = 0.0


func _throw_sword() -> void:
	var dir := get_aim_direction().normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT
	var sword := TETHER_SWORD_SCENE.instantiate() as TetherSword
	if sword == null:
		return
	var host := get_parent() if get_parent() != null else get_tree().current_scene
	if host == null:
		sword.queue_free()
		return
	host.add_child(sword)
	_sword = sword
	_pending_cooldown = COOLDOWN_MISS_SEC
	sword.returned_to_hand.connect(_on_sword_returned)
	sword.launch(self, global_position + dir * 32.0, dir)


func _on_sword_returned(los_broken: bool) -> void:
	_sword = null
	_pull_mode = PullMode.NONE
	_pull_timer = 0.0
	_pull_elapsed = 0.0
	var applied_cd := COOLDOWN_LOS_BREAK_SEC if los_broken else _pending_cooldown
	_cooldown_duration = applied_cd
	_cooldown_remaining = maxf(_cooldown_remaining, applied_cd)


func _tick_opponent_pull(delta: float) -> void:
	_pull_timer -= delta
	if _sword == null or not is_instance_valid(_sword):
		_pull_mode = PullMode.NONE
		return
	var target := _sword.embedded_target
	if target == null or not is_instance_valid(target) or target.ko_dead or target.freeze or target.is_stunned():
		_finish_pull_reclaim()
		return
	var to_knight := global_position - target.global_position
	var dist := to_knight.length()
	if dist <= PLAYER_ARRIVE_DIST or _pull_timer <= 0.0:
		if dist > 0.01:
			target.velocity = (to_knight / dist) * minf(480.0, PLAYER_PULL_SPEED * 0.45)
		_finish_pull_reclaim()
		return
	target.velocity = (to_knight / dist) * PLAYER_PULL_SPEED


func _apply_character_movement_override(delta: float) -> bool:
	if _pull_mode != PullMode.WALL:
		return false
	_pull_timer -= delta
	_pull_elapsed += delta
	if _sword == null or not is_instance_valid(_sword):
		_pull_mode = PullMode.NONE
		return false

	# Allow releasing the grapple early via Jump (with small hop) or re-pressing ability.
	if is_jump_just_pressed():
		velocity.y = minf(velocity.y - float(jump_strength) * 0.35, -float(jump_strength) * 0.72)
		_finish_pull_reclaim()
		return true
	if _pull_elapsed >= WALL_PULL_MIN_RELEASE_TIME and is_character_ability_just_pressed():
		velocity = velocity.limit_length(950.0)
		_finish_pull_reclaim()
		return true

	var target_pos := _sword.global_position
	var to_wall := target_pos - global_position
	var dist := to_wall.length()
	if dist <= WALL_ARRIVE_DIST or _pull_timer <= 0.0:
		velocity = velocity.limit_length(900.0)
		_finish_pull_reclaim()
		return true

	# Force-based pull keeps Player gravity active so throws arc naturally under weight.
	var dir := to_wall / dist
	velocity *= maxf(0.0, 1.0 - WALL_PULL_DAMPING * delta)
	velocity += dir * (WALL_PULL_ACCEL * delta)
	velocity.x += get_move_axis() * (WALL_PULL_STEER_ACCEL * delta)
	velocity.y += gravity * delta
	velocity = velocity.limit_length(WALL_PULL_MAX_SPEED)
	move_and_slide()

	if global_position.distance_to(target_pos) <= WALL_ARRIVE_DIST or (is_on_wall() and _pull_elapsed >= 0.1 and global_position.distance_to(target_pos) <= WALL_ARRIVE_DIST * 1.45):
		velocity = velocity.limit_length(900.0)
		_finish_pull_reclaim()
	return true


func _finish_pull_reclaim() -> void:
	_pull_mode = PullMode.NONE
	_pull_timer = 0.0
	_pull_elapsed = 0.0
	_cooldown_duration = COOLDOWN_RECLAIM_SEC
	_cooldown_remaining = COOLDOWN_RECLAIM_SEC
	if _sword != null and is_instance_valid(_sword):
		_sword.queue_free()
	_sword = null


func _clear_tether_state() -> void:
	_pull_mode = PullMode.NONE
	_pull_timer = 0.0
	_pull_elapsed = 0.0
	if _sword != null and is_instance_valid(_sword):
		_sword.queue_free()
	_sword = null


func _on_character_round_reset() -> void:
	_clear_tether_state()
	_cooldown_remaining = 0.0


func _on_character_freeze() -> void:
	_clear_tether_state()


func _on_character_knockout() -> void:
	_clear_tether_state()


func _on_character_stunned() -> void:
	if _pull_mode != PullMode.NONE:
		_finish_pull_reclaim()
	elif _sword != null and is_instance_valid(_sword) and _sword.state == TetherSword.State.FLYING:
		_pending_cooldown = COOLDOWN_MISS_SEC
		_sword.start_return(false)
