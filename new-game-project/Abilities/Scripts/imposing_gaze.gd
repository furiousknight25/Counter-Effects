class_name ImposingGazeAbility
extends AbilityNode

const BONUS_MOVE_SPEED_M: float = 0.5
const CHARGE_TIME_SEC: float = 2.5
const RESET_COOLDOWN_SEC: float = 2.0
const SFX_GAZE: AudioStream = preload("res://assets/abilities/sfx/gaze.ogg")
@onready var io0: Sprite2D = $ImposinggazeOpening1
@onready var io1: Sprite2D = $ImposinggazeOpening2
@onready var io2: Sprite2D = $ImposinggazeOpening3

var _charge_elapsed: float = 0.0

func get_bonus_move_speed_m() -> float:
	return BONUS_MOVE_SPEED_M

func is_visually_active() -> bool:
	return cooldown_remaining <= 0.001 and runtime_progress > 0.0

func on_round_reset() -> void:
	super.on_round_reset()
	_charge_elapsed = 0.0

func show_eye(idx : int):
	io0.hide()
	io1.hide()
	io2.hide()
	match idx:
		0: io0.show()
		1: io1.show()
		2: io2.show()

func _physics_process(delta: float) -> void:
	if cooldown_remaining > 0.0:
		tick_cooldown(delta)
		_charge_elapsed = 0.0
		runtime_progress = 0.0
		return
	if owner_player == null or not is_instance_valid(owner_player):
		return
	if owner_player.freeze or owner_player.combat_locked or owner_player.ko_dead or owner_player.is_stunned():
		_charge_elapsed = 0.0
		runtime_progress = 0.0
		return
	var opp := get_opponent()
	if opp == null or opp.ko_dead:
		_charge_elapsed = 0.0
		runtime_progress = 0.0
		return
	
	
	if _charge_elapsed / CHARGE_TIME_SEC > .60:
		show_eye(2)
	elif _charge_elapsed / CHARGE_TIME_SEC > .30:
		show_eye(1)
	elif _charge_elapsed / CHARGE_TIME_SEC > 0.0:
		show_eye(0)
	else:
		io0.hide()
		io1.hide()
		io2.hide()
	
	for i in get_children():
		if i is Node2D:
			i.global_position = owner_player.global_position - Vector2(0, 80)
	
	var dist := owner_player.global_position.distance_to(opp.global_position)
	if dist <= AbilityCatalog.CLOSE_RANGE_PX:
		_charge_elapsed += delta
		set_runtime_state(clampf(_charge_elapsed / CHARGE_TIME_SEC, 0.0, 1.0))
		if _charge_elapsed >= CHARGE_TIME_SEC:
			_charge_elapsed = 0.0
			set_runtime_state(0.0)
			var dmg := AbilityCatalog.scale_capped(3.5, 5.0, get_ink_power())
			opp.take_damage(dmg, owner_player, Vector2.ZERO, "imposing_gaze")
			start_cooldown(RESET_COOLDOWN_SEC)
			play_ability_sfx(SFX_GAZE)
			emit_triggered({
				"event": "imposing_gaze_proc",
				"target": opp.player_number,
				"damage": dmg,
			})
	else:
		_charge_elapsed = 0.0
		set_runtime_state(0.0)
