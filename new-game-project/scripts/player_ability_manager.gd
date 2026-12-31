class_name PlayerAbilityManager
extends Node2D

signal power_changed(bat_power_val: int, ink_power_val: int)
signal abilities_changed(abilities: Array)
signal statuses_changed(statuses: Array)
signal ability_added(ability_node: AbilityNode)
signal ability_removed(ability_id: String)

const STATUS_CONTROLLER_SCENE := preload("res://Abilities/Scenes/StatusController.tscn")
const DISCOMBOBULATE_CHARGE_SEC: float = 0.4

var owner_player: Player = null
var status_controller: StatusController = null
var owned_abilities: Array[AbilityNode] = []
var active_ability: AbilityNode = null

var bat_power: int = 0
var ink_power: int = 0
var bonus_max_hp: float = 0.0
var bonus_move_speed_m: float = 0.0
var bonus_swing_speed_mult: float = 1.0
var bonus_air_jumps: int = 0

var _charging_bat: bool = false
var _bat_charge_time: float = 0.0
var _current_swing_charged: bool = false
var _wall_slam_timer: float = 0.0
var _wall_slam_stun_dur: float = 0.0

func _ready() -> void:
	if owner_player == null and get_parent() is Player:
		setup(get_parent() as Player)
	else:
		ensure_containers()

func setup(p_owner: Player) -> void:
	owner_player = p_owner
	ensure_containers()
	recalculate_stats()

func ensure_containers() -> void:
	if status_controller == null or not is_instance_valid(status_controller):
		status_controller = get_node_or_null("StatusController") as StatusController
	if status_controller == null:
		status_controller = STATUS_CONTROLLER_SCENE.instantiate() as StatusController
		status_controller.name = "StatusController"
		add_child(status_controller)
	if owner_player != null:
		status_controller.owner_player = owner_player
	if not status_controller.statuses_changed.is_connected(_on_status_controller_changed):
		status_controller.statuses_changed.connect(_on_status_controller_changed)

func _on_status_controller_changed(statuses: Array) -> void:
	statuses_changed.emit(statuses)

func get_active_statuses() -> Array:
	if status_controller != null:
		return status_controller.get_active_statuses()
	return []

func get_abilities() -> Array[AbilityNode]:
	return owned_abilities.duplicate()

func get_active_ability() -> AbilityNode:
	return active_ability

func has_ability(ability_id: String) -> bool:
	for child in get_children():
		if child is AbilityNode and (child as AbilityNode).ability_id == ability_id:
			return true
	return false

func get_ability_node(ability_id: String) -> AbilityNode:
	for child in get_children():
		if child is AbilityNode and (child as AbilityNode).ability_id == ability_id:
			return child as AbilityNode
	return null

func has_status(status_id: String) -> bool:
	return status_controller != null and status_controller.has_status(status_id)

func is_stunned() -> bool:
	return has_status("STUN")

func can_equip_ability(ability_id: String) -> Dictionary:
	var meta := AbilityCatalog.get_ability_metadata(ability_id)
	if meta.is_empty():
		return {"ok": false, "reason": "unknown_ability"}
	if has_ability(ability_id):
		return {"ok": false, "reason": "already_owned"}
	if String(meta.get("slot_type", "passive")) == "active" and active_ability != null and is_instance_valid(active_ability):
		return {"ok": false, "reason": "active_slot_full"}
	return {"ok": true, "reason": ""}

func equip_ability(ability_id: String) -> Dictionary:
	ensure_containers()
	var check := can_equip_ability(ability_id)
	if not bool(check.get("ok", false)):
		return check
	var meta := AbilityCatalog.get_ability_metadata(ability_id)
	var scene_path := String(meta.get("scene_path", ""))
	var node: AbilityNode = null
	if scene_path != "" and ResourceLoader.exists(scene_path):
		var packed := load(scene_path) as PackedScene
		if packed != null:
			node = packed.instantiate() as AbilityNode
	if node == null:
		node = AbilityNode.new()
	node.name = ability_id
	add_child(node)
	node.setup(owner_player, ability_id)
	recalculate_stats()
	ability_added.emit(node)
	abilities_changed.emit(get_abilities())
	return {"ok": true, "reason": "", "ability": node}

func unequip_ability(ability_id: String) -> Dictionary:
	var ab := get_ability_node(ability_id)
	if ab == null:
		return {"ok": false, "reason": "not_owned"}
	ab.on_unequipped()
	remove_child(ab)
	ab.queue_free()
	recalculate_stats()
	ability_removed.emit(ability_id)
	abilities_changed.emit(get_abilities())
	return {"ok": true, "reason": ""}

func clear_abilities() -> void:
	var had_any := false
	for child in get_children():
		if not (child is AbilityNode):
			continue
		var ab := child as AbilityNode
		had_any = true
		var ab_id := ab.ability_id
		ab.on_unequipped()
		remove_child(ab)
		ab.queue_free()
		if ab_id != "":
			ability_removed.emit(ab_id)
	recalculate_stats()
	if had_any:
		abilities_changed.emit(get_abilities())

func recalculate_stats() -> void:
	var prev_bat := bat_power
	var prev_ink := ink_power
	owned_abilities.clear()
	active_ability = null
	var new_bat := 0
	var new_ink := 0
	bonus_max_hp = 0.0
	bonus_move_speed_m = 0.0
	bonus_swing_speed_mult = 1.0
	bonus_air_jumps = 0

	for child in get_children():
		if not (child is AbilityNode):
			continue
		var ab := child as AbilityNode
		owned_abilities.append(ab)
		if ab.is_active_ability:
			active_ability = ab
		new_bat += ab.bat_power_gain
		new_ink += ab.ink_power_gain
		bonus_max_hp += ab.get_bonus_max_hp()
		bonus_move_speed_m += ab.get_bonus_move_speed_m()
		bonus_swing_speed_mult += ab.get_bonus_swing_speed_mult()
		bonus_air_jumps += ab.get_bonus_air_jumps()

	bat_power = clampi(new_bat, AbilityCatalog.POWER_METER_MIN, AbilityCatalog.POWER_METER_MAX)
	ink_power = clampi(new_ink, AbilityCatalog.POWER_METER_MIN, AbilityCatalog.POWER_METER_MAX)
	if bat_power != prev_bat or ink_power != prev_ink:
		power_changed.emit(bat_power, ink_power)
	if owner_player != null:
		owner_player._sync_hp_from_ability_stats(bonus_max_hp)

func on_round_reset() -> void:
	_charging_bat = false
	_bat_charge_time = 0.0
	_current_swing_charged = false
	_wall_slam_timer = 0.0
	_wall_slam_stun_dur = 0.0
	if status_controller != null:
		status_controller.clear_all()
	for ab in owned_abilities:
		if is_instance_valid(ab):
			ab.on_round_reset()
	recalculate_stats()

func on_owner_stunned() -> void:
	for ab in owned_abilities:
		if is_instance_valid(ab):
			ab.on_owner_stunned()

func notify_bat_hit_ball(ball_node: Node, hit_dir: Vector2) -> void:
	for ab in owned_abilities:
		if is_instance_valid(ab):
			ab.on_bat_hit_ball(ball_node, hit_dir)

func notify_bat_hit_opponent(opponent: Player, hit_info: Dictionary) -> void:
	for ab in owned_abilities:
		if is_instance_valid(ab):
			ab.on_bat_hit_opponent(opponent, hit_info)

func get_effective_speed(raw_base_speed: float, meter_px: float) -> float:
	var raw_speed := raw_base_speed + bonus_move_speed_m * meter_px
	if status_controller != null:
		raw_speed *= status_controller.get_move_speed_multiplier()
	return maxf(0.0, raw_speed)

func get_effective_swing_mult() -> float:
	return maxf(0.25, bonus_swing_speed_mult)

func get_bonus_air_jumps() -> int:
	return maxi(0, bonus_air_jumps)

func clear_discombobulate_charge() -> void:
	_charging_bat = false
	_bat_charge_time = 0.0
	if status_controller != null:
		status_controller.remove_status("DISCOMBOBULATE")

func is_discombobulate_charged() -> bool:
	return _charging_bat and (_bat_charge_time >= DISCOMBOBULATE_CHARGE_SEC or has_status("DISCOMBOBULATE"))

func consume_current_swing_charged() -> bool:
	var val := _current_swing_charged
	_current_swing_charged = false
	return val

func handle_bat_input(delta: float, cooldown_on: bool, hit_just_pressed: bool, hit_pressed: bool) -> Dictionary:
	var result := {"swing": false, "charged": false}
	if not has_ability("discombobulate"):
		if _charging_bat:
			clear_discombobulate_charge()
		if hit_just_pressed and not cooldown_on:
			result["swing"] = true
			_current_swing_charged = false
		return result

	if hit_just_pressed and not cooldown_on:
		_charging_bat = true
		_bat_charge_time = 0.0
	if _charging_bat:
		if hit_pressed and not cooldown_on:
			_bat_charge_time += delta
			if _bat_charge_time >= DISCOMBOBULATE_CHARGE_SEC and not has_status("DISCOMBOBULATE"):
				if status_controller != null:
					status_controller.add_status("DISCOMBOBULATE", -1.0, 1, owner_player)
		else:
			var charged := _bat_charge_time >= DISCOMBOBULATE_CHARGE_SEC or has_status("DISCOMBOBULATE")
			clear_discombobulate_charge()
			if not cooldown_on:
				result["swing"] = true
				result["charged"] = charged
				_current_swing_charged = charged
	return result

func is_wall_slam_armed() -> bool:
	return _wall_slam_timer > 0.0

func arm_wall_slam_stun(stun_dur: float, watch_window: float = 0.9) -> void:
	_wall_slam_stun_dur = maxf(_wall_slam_stun_dur, stun_dur)
	_wall_slam_timer = maxf(_wall_slam_timer, watch_window)

func tick_wall_slam(delta: float) -> void:
	if _wall_slam_timer > 0.0:
		_wall_slam_timer = maxf(0.0, _wall_slam_timer - delta)

func check_wall_slam(touching_wall: bool) -> bool:
	if _wall_slam_timer > 0.0 and touching_wall:
		_wall_slam_timer = 0.0
		var slam_stun := _wall_slam_stun_dur if _wall_slam_stun_dur > 0.0 else 1.0
		_wall_slam_stun_dur = 0.0
		if status_controller != null:
			status_controller.add_status("STUN", slam_stun, 1, null)
			return true
	return false

func try_consume_aura_shield(source: String, amount: float) -> bool:
	if status_controller == null or not status_controller.try_consume_aura_shield():
		return false
	var aura_ab := get_ability_node("insurmountable_aura")
	if aura_ab != null:
		aura_ab.emit_triggered({"blocked_source": source, "blocked_damage": amount})
	return true
