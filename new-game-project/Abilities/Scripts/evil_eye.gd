class_name EvilEyeAbility
extends AbilityNode

const JINX_INTERVAL_SEC: float = 0.5
const JINX_DECAY_SEC: float = 5.0
const SLOW_DURATION_SEC: float = 3.0
const SFX_DETONATE: AudioStream = preload("res://assets/abilities/sfx/evileye.ogg")

var _tick_timer: float = 0.0

func on_round_reset() -> void:
	super.on_round_reset()
	_tick_timer = 0.0

func is_visually_active() -> bool:
	var opp := get_opponent()
	return opp != null and not opp.ko_dead and opp.has_status("JINX")

func _is_opponent_on_owner_ink(opp: Player, ink: Inking) -> bool:
	if ink.get_ink_owner_at(opp.global_position) == owner_player_num:
		return true
	if ink.get_ink_owner_at(opp.global_position + Vector2(0.0, 28.0)) == owner_player_num:
		return true
	return false

func _physics_process(delta: float) -> void:
	if owner_player == null or not is_instance_valid(owner_player):
		return
	if owner_player.freeze or owner_player.combat_locked or owner_player.ko_dead:
		_tick_timer = 0.0
		return
	var opp := get_opponent()
	var ink := get_inking()
	if opp == null or opp.ko_dead or ink == null or opp.status_controller == null:
		_tick_timer = 0.0
		return

	if _is_opponent_on_owner_ink(opp, ink):
		_tick_timer += delta
		if _tick_timer >= JINX_INTERVAL_SEC:
			_tick_timer -= JINX_INTERVAL_SEC
			var stacks: int = opp.status_controller.add_status("JINX", JINX_DECAY_SEC, 1, owner_player)
			if stacks >= 5:
				opp.status_controller.remove_status("JINX")
				set_runtime_state(0.0, 0)
				var dmg := AbilityCatalog.scale_capped(5.0, 8.0, get_ink_power())
				opp.take_damage(dmg, owner_player, Vector2.ZERO, "evil_eye")
				opp.status_controller.add_status("SLOW", SLOW_DURATION_SEC, 1, owner_player)
				play_ability_sfx(SFX_DETONATE)
				emit_triggered({
					"event": "evil_eye_detonate",
					"target": opp.player_number,
					"damage": dmg,
				})
			else:
				set_runtime_state(float(stacks) / 5.0, stacks)
	else:
		_tick_timer = 0.0
