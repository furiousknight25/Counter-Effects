class_name InsurmountableAuraAbility
extends AbilityNode

const BONUS_MAX_HP: float = 20.0
const COOLDOWN_SEC: float = 30.0
const SFX_AURA: AudioStream = preload("res://assets/abilities/sfx/aura.ogg")

func get_bonus_max_hp() -> float:
	return BONUS_MAX_HP

func _physics_process(delta: float) -> void:
	tick_cooldown(delta)
	if owner_player == null or not is_instance_valid(owner_player):
		return
	if owner_player.freeze or owner_player.combat_locked or owner_player.ko_dead or owner_player.is_stunned():
		return
	if is_cooldown_ready() and owner_player.is_ability_just_pressed():
		if owner_player.status_controller != null:
			owner_player.status_controller.add_status("AURA", -1.0, 1, owner_player)
		start_cooldown(COOLDOWN_SEC)
		play_ability_sfx(SFX_AURA)
		emit_triggered({"event": "insurmountable_aura_activated"})
