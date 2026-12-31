class_name DiscombobulateAbility
extends AbilityNode

const BONUS_MOVE_SPEED_M: float = 1.0
const EXTRA_DAMAGE: float = 5.0
const BASE_KNOCKBACK_M: float = 2.0
const KNOCKBACK_SPEED_PER_PX: float = 4.5
const WALL_SLAM_STUN_SEC: float = 1.0
const WALL_SLAM_WATCH_SEC: float = 1.1

func get_bonus_move_speed_m() -> float:
	return BONUS_MOVE_SPEED_M

func is_visually_active() -> bool:
	return owner_player != null and owner_player.player_ability_manager != null and owner_player.player_ability_manager.is_discombobulate_charged()

func on_bat_hit_opponent(opponent: Player, hit_info: Dictionary) -> void:
	if opponent == null or opponent.ko_dead:
		return
	if not bool(hit_info.get("charged_discombobulate", false)):
		return
	if owner_player != null and owner_player.status_controller != null:
		owner_player.status_controller.remove_status("DISCOMBOBULATE")

	hit_info["damage"] = float(hit_info.get("damage", 10.0)) + EXTRA_DAMAGE
	var ink_pow := get_ink_power()
	var knock_px := AbilityCatalog.scale_uncapped(BASE_KNOCKBACK_M * AbilityCatalog.METER_PX, ink_pow)
	var dir := (hit_info.get("dir", Vector2.RIGHT) as Vector2).normalized()
	if dir.length_squared() < 0.001:
		dir = (opponent.global_position - owner_player.global_position).normalized()
	var kb := dir * (knock_px * KNOCKBACK_SPEED_PER_PX)
	if opponent.is_on_floor() and kb.y > -120.0:
		kb.y = -220.0
	hit_info["knockback"] = kb

	opponent.arm_wall_slam_stun(WALL_SLAM_STUN_SEC, WALL_SLAM_WATCH_SEC)
	emit_triggered({
		"event": "discombobulate_hit",
		"target": opponent.player_number,
		"extra_damage": EXTRA_DAMAGE,
		"knockback_m": knock_px / AbilityCatalog.METER_PX,
	})
