class_name AbilityNode
extends Node

signal cooldown_changed(remaining: float, total: float)
signal progress_changed(progress: float, stacks: int)
signal triggered(payload: Dictionary)

@export var ability_id: String = ""
@export var ability_name: String = ""
@export var category: String = "GENERIC"
@export var tier: int = 1
@export var slot_type: String = "passive"
@export var bat_power_gain: int = 0
@export var ink_power_gain: int = 0
@export_multiline var description: String = ""
@export var statuses_inflicted: PackedStringArray = []
@export var icon: Texture2D = null

var owner_player: Player = null
var owner_player_num: int = 0
var is_active_ability: bool = false
var cooldown_duration: float = 0.0
var cooldown_remaining: float = 0.0
var is_channeling: bool = false
var is_aiming: bool = false
var runtime_stacks: int = 0
var runtime_progress: float = 0.0
var _sfx_player: AudioStreamPlayer = null
var last_played_sfx_path: String = ""

func setup(p_owner: Player, p_ability_id: String = "") -> void:
		owner_player = p_owner
		if p_owner != null:
			owner_player_num = p_owner.player_number
		if p_ability_id != "":
			ability_id = p_ability_id
		var meta := AbilityCatalog.get_ability_metadata(ability_id)
		if not meta.is_empty():
			if ability_name.strip_edges() == "":
				ability_name = String(meta.get("name", ability_id))
			category = String(meta.get("category", category))
			tier = int(meta.get("tier", tier))
			slot_type = String(meta.get("slot_type", slot_type))
			bat_power_gain = int(meta.get("bat_power_gain", bat_power_gain))
			ink_power_gain = int(meta.get("ink_power_gain", ink_power_gain))
			if description.strip_edges() == "":
				description = String(meta.get("description", ""))
			if statuses_inflicted.is_empty():
				var raw_statuses: Array = meta.get("statuses_inflicted", [])
				var packed := PackedStringArray()
				for st in raw_statuses:
					packed.append(String(st))
				statuses_inflicted = packed
			if icon == null:
				var icon_path := String(meta.get("icon_path", ""))
				if icon_path != "" and ResourceLoader.exists(icon_path):
					icon = load(icon_path) as Texture2D
			cooldown_duration = float(meta.get("cooldown", 0.0))
		is_active_ability = (slot_type == "active")
		on_equipped()


func on_equipped() -> void:
	pass

func on_unequipped() -> void:
	pass

func on_round_reset() -> void:
	cooldown_remaining = 0.0
	is_channeling = false
	is_aiming = false
	set_runtime_state(0.0, 0)
	cooldown_changed.emit(0.0, get_effective_cooldown())

func on_owner_stunned() -> void:
	pass

func on_bat_hit_ball(_ball_node: Node, _hit_dir: Vector2) -> void:
	pass

func on_bat_hit_opponent(_opponent: Player, _hit_info: Dictionary) -> void:
	pass

func get_bonus_max_hp() -> float:
	return 0.0

func get_bonus_move_speed_m() -> float:
	return 0.0

func get_bonus_swing_speed_mult() -> float:
	return 0.0

func get_bonus_air_jumps() -> int:
	return 0

func is_visually_active() -> bool:
	if is_active_ability:
		return is_cooldown_ready()
	return true

func get_effective_cooldown() -> float:
	return cooldown_duration

func is_cooldown_ready() -> bool:
	return cooldown_remaining <= 0.001

func get_bat_power() -> int:
	return owner_player.bat_power if owner_player != null else 0

func get_ink_power() -> int:
	return owner_player.ink_power if owner_player != null else 0

func get_opponent() -> Player:
	if owner_player != null and is_instance_valid(owner_player):
		return owner_player.get_opponent()
	return null

func get_inking() -> Inking:
	if owner_player != null and is_instance_valid(owner_player):
		return owner_player.get_inking()
	return null

func set_runtime_state(progress: float, stacks: int = runtime_stacks) -> void:
	if not is_equal_approx(runtime_progress, progress) or runtime_stacks != stacks:
		runtime_progress = progress
		runtime_stacks = stacks
		progress_changed.emit(runtime_progress, runtime_stacks)

func tick_cooldown(delta: float) -> void:
	if cooldown_remaining <= 0.0:
		return
	cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	cooldown_changed.emit(cooldown_remaining, get_effective_cooldown())

func start_cooldown(custom_duration: float = -1.0) -> void:
	var cd := custom_duration if custom_duration >= 0.0 else get_effective_cooldown()
	cooldown_remaining = maxf(0.0, cd)
	cooldown_changed.emit(cooldown_remaining, cd)

func emit_triggered(payload: Dictionary = {}) -> void:
	triggered.emit(payload)

## Plays an ability SFX stream using a shared per-ability AudioStreamPlayer.
func play_ability_sfx(stream: AudioStream, volume_db: float = -4.0) -> void:
	if stream == null:
		return
	last_played_sfx_path = stream.resource_path
	if not is_inside_tree():
		return
	if _sfx_player == null or not is_instance_valid(_sfx_player):
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.name = "AbilitySfxPlayer"
		_sfx_player.bus = "Master"
		add_child(_sfx_player)
	_sfx_player.stream = stream
	_sfx_player.volume_db = volume_db
	_sfx_player.play()
