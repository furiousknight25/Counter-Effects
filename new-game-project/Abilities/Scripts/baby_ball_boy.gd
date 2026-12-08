class_name BabyBallBoyAbility
extends AbilityNode

const BABY_BALL_SCENE := preload("res://Abilities/Scenes/BabyBall.tscn")
const SFX_GIGGLE: AudioStream = preload("res://assets/abilities/sfx/babyballboy.ogg")
const CHANNEL_TIME_SEC: float = 2.0
const BABY_LIFETIME_SEC: float = 7.0
const COOLDOWN_SEC: float = 14.0

var _channel_elapsed: float = 0.0
var _spawned_baby: BabyBall = null

func on_round_reset() -> void:
	super.on_round_reset()
	_channel_elapsed = 0.0
	_despawn_active_baby()

func on_unequipped() -> void:
	_channel_elapsed = 0.0
	is_channeling = false
	_despawn_active_baby()

func on_owner_stunned() -> void:
	if is_channeling:
		is_channeling = false
		_channel_elapsed = 0.0
		set_runtime_state(0.0)
		emit_triggered({"event": "baby_ball_boy_interrupted"})

func _despawn_active_baby() -> void:
	if _spawned_baby != null and is_instance_valid(_spawned_baby):
		_spawned_baby.despawn()
	_spawned_baby = null

func _physics_process(delta: float) -> void:
	tick_cooldown(delta)
	if owner_player == null or not is_instance_valid(owner_player):
		return
	if owner_player.freeze or owner_player.combat_locked or owner_player.ko_dead:
		if is_channeling:
			is_channeling = false
			_channel_elapsed = 0.0
			set_runtime_state(0.0)
		return
	if owner_player.is_stunned():
		on_owner_stunned()
		return

	if is_channeling:
		_channel_elapsed += delta
		set_runtime_state(clampf(_channel_elapsed / CHANNEL_TIME_SEC, 0.0, 1.0))
		if _channel_elapsed >= CHANNEL_TIME_SEC:
			is_channeling = false
			_channel_elapsed = 0.0
			set_runtime_state(0.0)
			_spawn_baby_ball()
	elif is_cooldown_ready() and owner_player.is_ability_just_pressed():
		is_channeling = true
		_channel_elapsed = 0.0
		set_runtime_state(0.0)
		start_cooldown(COOLDOWN_SEC)
		emit_triggered({"event": "baby_ball_boy_channel_start"})

func _spawn_baby_ball() -> void:
	_despawn_active_baby()
	var parent_node := owner_player.get_parent()
	if parent_node == null:
		return
	var baby := BABY_BALL_SCENE.instantiate() as BabyBall
	if baby == null:
		return
	var aim := owner_player.get_aim_direction().normalized()
	if aim.length_squared() < 0.001:
		aim = Vector2.RIGHT
	var spawn_world := owner_player.global_position + aim * 52.0
	var spawn_local: Vector2 = (parent_node as Node2D).to_local(spawn_world) if parent_node is Node2D else spawn_world
	spawn_local.x = clampf(spawn_local.x, 95.0, 985.0)
	spawn_local.y = clampf(spawn_local.y, 95.0, 985.0)
	baby.lifetime = BABY_LIFETIME_SEC
	baby.owner_player_num = owner_player_num
	parent_node.add_child(baby)
	baby.position = spawn_local
	baby.baby_giggled.connect(func(by_p: int):
		play_ability_sfx(SFX_GIGGLE)
		emit_triggered({"event": "baby_giggled", "hitter": by_p, "position": baby.global_position})
	)
	_spawned_baby = baby
	emit_triggered({
		"event": "baby_ball_boy_spawned",
		"position": baby.global_position,
		"lifetime": BABY_LIFETIME_SEC,
	})
