class_name VoyeurAbility
extends AbilityNode

const MAX_STACKS: int = 10
const SPEED_PER_STACK_M: float = 0.3
const GAIN_INTERVAL_SEC: float = 0.5
const DECAY_INTERVAL_SEC: float = 0.25
@onready var end_game_timer: Timer = %EndGameTimer

var _gain_timer: float = 0.0
var _decay_timer: float = 0.0

func _sync_status() -> void:
	if owner_player != null and owner_player.status_controller != null:
		owner_player.status_controller.set_status_stacks("VOYEUR", runtime_stacks, -1.0, owner_player)

func get_bonus_move_speed_m() -> float:
	return float(runtime_stacks) * SPEED_PER_STACK_M

func get_bonus_air_jumps() -> int:
	return 1

func is_visually_active() -> bool:
	return runtime_stacks > 0

func on_round_reset() -> void:
	super.on_round_reset()
	_gain_timer = 0.0
	_decay_timer = 0.0
	if owner_player != null and owner_player.status_controller != null:
		owner_player.status_controller.remove_status("VOYEUR")

func on_unequipped() -> void:
	if owner_player != null and owner_player.status_controller != null:
		owner_player.status_controller.remove_status("VOYEUR")

func _physics_process(delta: float) -> void:
	if owner_player == null or not is_instance_valid(owner_player):
		return
	if owner_player.freeze or owner_player.combat_locked or owner_player.ko_dead:
		return
	var opp := get_opponent()
	if opp == null or opp.ko_dead:
		return

	var dist := owner_player.global_position.distance_to(opp.global_position)
	var changed := false
	if end_game_timer != null:
		if end_game_timer.time_left < end_game_timer.wait_time / 2:
			ink_power_gain = tier + 1
		if end_game_timer.time_left < end_game_timer.wait_time / 3:
			ink_power_gain = tier + 2
		else:
			ink_power_gain = tier

	if dist >= AbilityCatalog.FAR_RANGE_PX:
		
		_decay_timer = 0.0
		if runtime_stacks < MAX_STACKS:
			_gain_timer += delta
			while _gain_timer >= GAIN_INTERVAL_SEC and runtime_stacks < MAX_STACKS:
				_gain_timer -= GAIN_INTERVAL_SEC
				runtime_stacks += 1
				changed = true
	elif dist <= AbilityCatalog.CLOSE_RANGE_PX:
		_gain_timer = 0.0
		if runtime_stacks > 0:
			_decay_timer += delta
			while _decay_timer >= DECAY_INTERVAL_SEC and runtime_stacks > 0:
				_decay_timer -= DECAY_INTERVAL_SEC
				runtime_stacks -= 1
				changed = true
	else:
		_gain_timer = 0.0
		_decay_timer = 0.0

	if changed:
		_sync_status()
		owner_player.recalculate_ability_stats()
	set_runtime_state(float(runtime_stacks) / float(MAX_STACKS), runtime_stacks)
