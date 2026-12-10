class_name StatusController
extends Node

signal statuses_changed(statuses: Array)

var owner_player: Player = null
var _statuses: Dictionary = {}

func _ready() -> void:
	_resolve_owner_player()

func _resolve_owner_player() -> Player:
	if owner_player != null and is_instance_valid(owner_player):
		return owner_player
	var p := get_parent()
	if p is Player:
		owner_player = p as Player
	elif p != null and p.get_parent() is Player:
		owner_player = p.get_parent() as Player
	return owner_player

func _physics_process(delta: float) -> void:
	if _statuses.is_empty():
		return
	var expired: Array[String] = []
	for sid in _statuses.keys():
		var entry: Dictionary = _statuses[sid]
		var rem := float(entry.get("remaining", -1.0))
		if rem > 0.0:
			rem -= delta
			entry["remaining"] = rem
			if rem <= 0.0:
				expired.append(String(sid))
	if not expired.is_empty():
		for sid in expired:
			_statuses.erase(sid)
		_emit_changed()

func has_status(status_id: String) -> bool:
	return _statuses.has(status_id)

func get_stacks(status_id: String) -> int:
	if not _statuses.has(status_id):
		return 0
	return int((_statuses[status_id] as Dictionary).get("stacks", 0))

func get_remaining(status_id: String) -> float:
	if not _statuses.has(status_id):
		return 0.0
	return float((_statuses[status_id] as Dictionary).get("remaining", -1.0))

func add_status(status_id: String, duration: float = -1.0, stacks_to_add: int = 1, source: Player = null, custom_meta: Dictionary = {}) -> int:
	var meta := AbilityCatalog.get_status_metadata(status_id)
	for k in custom_meta.keys():
		meta[k] = custom_meta[k]
	var is_debuff := bool(meta.get("is_debuff", true))

	if is_debuff and has_status("AURA"):
		return 0

	if status_id == "AURA":
		clear_debuffs()

	if status_id == "SLOW" and _statuses.has("SLOW"):
		var existing_meta: Dictionary = (_statuses["SLOW"] as Dictionary).get("metadata", {})
		var prev_slow := float(existing_meta.get("slow_pct", 0.3))
		var next_slow := float(meta.get("slow_pct", 0.3))
		meta["slow_pct"] = maxf(prev_slow, next_slow)

	var max_stacks := int(meta.get("max_stacks", 99))
	var current_stacks := get_stacks(status_id)
	var new_stacks := clampi(current_stacks + maxi(1, stacks_to_add), 1, max_stacks)
	var final_dur := duration
	if is_equal_approx(final_dur, -2.0):
		final_dur = float(meta.get("default_duration", -1.0))

	var entry := {
		"id": status_id,
		"stacks": new_stacks,
		"remaining": final_dur,
		"duration": final_dur,
		"source_player_num": source.player_number if source != null else 0,
		"is_debuff": is_debuff,
		"metadata": meta,
	}
	_statuses[status_id] = entry
	_emit_changed()
	return new_stacks

func remove_status(status_id: String) -> bool:
	if not _statuses.has(status_id):
		return false
	_statuses.erase(status_id)
	_emit_changed()
	return true

func try_consume_aura_shield() -> bool:
	if not has_status("AURA"):
		return false
	_statuses.erase("AURA")
	_emit_changed()
	return true

func clear_debuffs() -> void:
	var to_remove: Array[String] = []
	for sid in _statuses.keys():
		var entry: Dictionary = _statuses[sid]
		if bool(entry.get("is_debuff", true)):
			to_remove.append(String(sid))
	if to_remove.is_empty():
		return
	for sid in to_remove:
		_statuses.erase(sid)
	_emit_changed()

func clear_all() -> void:
	if _statuses.is_empty():
		return
	_statuses.clear()
	_emit_changed()

func get_move_speed_multiplier() -> float:
	if has_status("SLOW"):
		var meta: Dictionary = (_statuses["SLOW"] as Dictionary).get("metadata", {})
		var slow_pct := clampf(float(meta.get("slow_pct", 0.3)), 0.0, 0.95)
		return 1.0 - slow_pct
	return 1.0

func set_status_stacks( id: String, stacks : int, duration : float = -1.0, source : Player = null):
	if stacks <= 0:
		remove_status(id)
		return 0
	if _statuses.has(id):
		var entry: Dictionary = _statuses[id]
		var meta: Dictionary = entry.get("metadata", {})
		var max_stacks := int(meta.get("max_stacks", 99))
		var clamped := clampi(stacks, 1, max_stacks)
		entry["stacks"] = clamped
		if not is_equal_approx(duration, -2.0):
			entry["remaining"] = duration
			entry["duration"] = duration
		_emit_changed()
		return clamped
	return add_status(id, duration, stacks, source)

func get_active_statuses() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sid in _statuses.keys():
		out.append((_statuses[sid] as Dictionary).duplicate(true))
	return out

func _emit_changed() -> void:
	_resolve_owner_player()
	statuses_changed.emit(get_active_statuses())
