class_name AcrylicWoundsAbility
extends AbilityNode

const BLEED_INTERVAL_SEC: float = 0.6
const BASE_DOLLOP_RADIUS_M: float = 2.0 / 6.0
const SFX_WOUND: AudioStream = preload("res://assets/abilities/sfx/wound.ogg")

var _bleed_timer: float = 0.0

func on_round_reset() -> void:
	super.on_round_reset()
	_bleed_timer = 0.0

func is_visually_active() -> bool:
	var opp := get_opponent()
	return opp != null and not opp.ko_dead and opp.has_status("WOUND")

func on_bat_hit_opponent(opponent: Player, _hit_info: Dictionary) -> void:
	if opponent == null or opponent.ko_dead or opponent.status_controller == null:
		return
	var wound_dur := AbilityCatalog.scale_capped(3.0, 6.0, get_ink_power())
	opponent.status_controller.add_status("WOUND", wound_dur, 1, owner_player)
	play_ability_sfx(SFX_WOUND)
	emit_triggered({
		"event": "acrylic_wounds_inflicted",
		"target": opponent.player_number,
		"duration": wound_dur,
	})

func _physics_process(delta: float) -> void:
	if owner_player == null or not is_instance_valid(owner_player):
		return
	if owner_player.freeze or owner_player.combat_locked or owner_player.ko_dead:
		_bleed_timer = 0.0
		return
	var opp := get_opponent()
	if opp == null or opp.ko_dead or not opp.has_status("WOUND"):
		_bleed_timer = 0.0
		return

	_bleed_timer += delta
	if _bleed_timer >= BLEED_INTERVAL_SEC:
		_bleed_timer -= BLEED_INTERVAL_SEC
		var ink := get_inking()
		if ink != null:
			var radius_px := AbilityCatalog.scale_uncapped(BASE_DOLLOP_RADIUS_M * AbilityCatalog.METER_PX, get_bat_power())
			var offset := Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0))
			ink.splat_acrylic_dollop(opp.global_position + offset, radius_px, PvPManager.get_hit_ink_color(owner_player_num))
			emit_triggered({
				"event": "acrylic_wounds_bleed",
				"target": opp.player_number,
				"radius_px": radius_px,
			})
