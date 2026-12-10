extends Node

signal player_registered(player: Player)
signal shop_offers_ready(shop_player_num: int, round_num: int, offers: Array)
signal shop_pick_state_changed(shop_player_num: int, picks_remaining: int)

const METER_PX: float = AbilityCatalog.METER_PX
const METER_MIN: int = AbilityCatalog.POWER_METER_MIN
const METER_MAX: int = AbilityCatalog.POWER_METER_MAX
const CLOSE_RANGE_PX: float = AbilityCatalog.CLOSE_RANGE_PX
const FAR_RANGE_PX: float = AbilityCatalog.FAR_RANGE_PX

var players: Dictionary = {}
var _shop_offers: Array[Dictionary] = []
var _shop_buyer_num: int = 0
var _shop_picks_remaining: int = 0

func register_player(p: Player) -> void:
	if p == null or not is_instance_valid(p):
		return
	var p_num := p.player_number
	if p_num <= 0:
		return
	for existing_num in players.keys():
		if existing_num != p_num and players[existing_num] == p:
			players.erase(existing_num)
	players[p_num] = p
	p.ensure_ability_containers()
	p.recalculate_ability_stats()
	player_registered.emit(p)

func unregister_player(p: Player) -> void:
	if p == null:
		return
	for p_num in players.keys():
		if players[p_num] == p:
			players.erase(p_num)
			break

func get_player(player_num: int) -> Player:
	var p = players.get(player_num, null)
	if p != null and is_instance_valid(p):
		return p as Player
	if get_tree() != null:
		for node in get_tree().get_nodes_in_group("Player"):
			if node is Player and node.player_number == player_num and is_instance_valid(node):
				players[player_num] = node
				return node as Player
	return null

func reset_match() -> void:
	for p_num in [1, 2]:
		var p := get_player(p_num)
		if p != null:
			p.clear_abilities()
			if p.status_controller != null and p.status_controller.has_method("clear_all"):
				p.status_controller.clear_all()
			p.hp = p.max_hp
			p.hp_changed.emit(p.hp, p.max_hp)
	_shop_offers.clear()
	_shop_buyer_num = 0
	_shop_picks_remaining = 0

func get_all_abilities_metadata() -> Dictionary:
	return AbilityCatalog.get_all_abilities_metadata()

var _scene_override_cache: Dictionary = {}
func get_ability_metadata(ability_id: String) -> Dictionary:
	var meta := AbilityCatalog.get_ability_metadata(ability_id)
	var overrides := {}
	
	var scene_path := String(meta.get("scene_path", ""))
	var packed := load(scene_path) as PackedScene
	
	if packed != null:
		var ab := packed.instantiate() as AbilityNode
		overrides["name"] = ab.ability_name
		overrides["description"] = ab.description
		overrides["icon"] = ab.icon
		overrides["statuses_inflicted"] = Array(ab.statuses_inflicted)
		ab.free()
	_scene_override_cache[ability_id] = overrides
	
	var cached: Dictionary = _scene_override_cache[ability_id]
	for k in cached.keys():
		meta[k] = cached[k]
	
	return meta
	
func get_all_statuses_metadata() -> Dictionary:
	return AbilityCatalog.get_all_statuses_metadata()

func get_status_metadata(status_id: String) -> Dictionary:
	return AbilityCatalog.get_status_metadata(status_id)

func is_tier_allowed_for_round(tier: int, round_num: int) -> bool:
	if round_num <= 2 and tier == 3:
		return false
	if round_num >= 8 and tier == 1:
		return false
	return true

func roll_shop_offers(round_num: int = -1, shop_player_num: int = -1, count: int = 3) -> Array[Dictionary]:
	if round_num < 0:
		round_num = PvPManager.round_number
	if shop_player_num < 0:
		shop_player_num = PvPManager.shop_turn

	_shop_buyer_num = shop_player_num
	_shop_picks_remaining = 1 if shop_player_num > 0 else 0

	var buyer := get_player(shop_player_num)
	var buyer_has_active := buyer != null and buyer.active_ability != null and is_instance_valid(buyer.active_ability)
	var pool: Array[String] = []
	var fallback_actives: Array[String] = []
	for id_str in AbilityCatalog.ABILITY_ORDER:
		if buyer != null and buyer.has_ability(id_str):
			continue
		var meta :=get_ability_metadata(id_str)
		if not is_tier_allowed_for_round(int(meta.get("tier", 1)), round_num):
			continue
		if buyer_has_active and String(meta.get("slot_type", "passive")) == "active":
			fallback_actives.append(id_str)
			continue
		pool.append(id_str)
	if pool.size() < count and not fallback_actives.is_empty():
		pool.append_array(fallback_actives)

	pool.shuffle()
	_shop_offers.clear()
	for i in range(mini(count, pool.size())):
		_shop_offers.append(get_ability_metadata(pool[i]))

	shop_offers_ready.emit(_shop_buyer_num, round_num, get_shop_offers())
	shop_pick_state_changed.emit(_shop_buyer_num, _shop_picks_remaining)
	return get_shop_offers()

func get_shop_offers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in _shop_offers:
		out.append(entry.duplicate(true))
	return out

func get_shop_buyer() -> int:
	return _shop_buyer_num

func get_shop_picks_remaining() -> int:
	return _shop_picks_remaining

func buy_ability(player_num: int, ability_id: String) -> Dictionary:
	if _shop_picks_remaining <= 0:
		return {"ok": false, "reason": "no_picks_remaining"}
	if _shop_buyer_num > 0 and player_num != _shop_buyer_num:
		return {"ok": false, "reason": "not_shop_turn"}
	var p := get_player(player_num)
	if p == null:
		return {"ok": false, "reason": "player_not_found"}

	var res := p.equip_ability(ability_id)
	if not bool(res.get("ok", false)):
		return res

	_shop_picks_remaining -= 1
	SignalBus.emit_signal("ability_bought", player_num, ability_id)
	shop_pick_state_changed.emit(_shop_buyer_num, _shop_picks_remaining)
	return {"ok": true, "reason": "", "player": p, "ability": res.get("ability", null)}

func grant_ability(player_num: int, ability_id: String) -> bool:
	var p := get_player(player_num)
	if p == null:
		return false
	return bool(p.equip_ability(ability_id).get("ok", false))

func sell_ability(player_num: int, ability_id: String) -> Dictionary:
	var p := get_player(player_num)
	if p == null:
		return {"ok": false, "reason": "player_not_found"}
	var res := p.unequip_ability(ability_id)
	if not bool(res.get("ok", false)):
		return res
	SignalBus.emit_signal("ability_sold", player_num, ability_id)
	return {"ok": true, "reason": "", "player": p}

func finish_shop() -> void:
	_shop_picks_remaining = 0
	SignalBus.emit_signal("switch_scene", "next_level")
