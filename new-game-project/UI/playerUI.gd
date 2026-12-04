extends Panel

@export var player_num: int = 1

var player: Player = null

@onready var bat_bar: Line2D = get_node_or_null("POWER/BATBAR") as Line2D
@onready var ink_bar: Line2D = get_node_or_null("POWER/INKBAR") as Line2D
@onready var ability_column: VBoxContainer = get_node_or_null("AbilityColumn") as VBoxContainer


func _ready() -> void:
	var am := get_node_or_null("/root/AbilityManager")
	if am != null:
		if not am.player_registered.is_connected(_on_player_registered):
			am.player_registered.connect(_on_player_registered)
		bind_player(am.get_player(player_num))
	else:
		_sync_bars(0, 0)
		_sync_abilities([])


func _on_player_registered(registered_player: Player) -> void:
	if registered_player != null and is_instance_valid(registered_player) and registered_player.player_number == player_num:
		bind_player(registered_player)


func bind_player(new_player: Player) -> void:
	if player == new_player and is_instance_valid(player):
		_sync_bars(player.bat_power, player.ink_power)
		_sync_abilities(player.owned_abilities)
		return

	if player != null and is_instance_valid(player):
		if player.power_changed.is_connected(_on_power_changed):
			player.power_changed.disconnect(_on_power_changed)
		if player.abilities_changed.is_connected(_on_abilities_changed):
			player.abilities_changed.disconnect(_on_abilities_changed)
		if player.tree_exiting.is_connected(_on_player_tree_exiting):
			player.tree_exiting.disconnect(_on_player_tree_exiting)

	player = new_player

	if player != null and is_instance_valid(player):
		if not player.power_changed.is_connected(_on_power_changed):
			player.power_changed.connect(_on_power_changed)
		if not player.abilities_changed.is_connected(_on_abilities_changed):
			player.abilities_changed.connect(_on_abilities_changed)
		if not player.tree_exiting.is_connected(_on_player_tree_exiting):
			player.tree_exiting.connect(_on_player_tree_exiting)
		_sync_bars(player.bat_power, player.ink_power)
		_sync_abilities(player.owned_abilities)
	else:
		_sync_bars(0, 0)
		_sync_abilities([])


func _on_player_tree_exiting() -> void:
	player = null
	_sync_bars(0, 0)
	_sync_abilities([])


func _on_power_changed(bat_power_val: int, ink_power_val: int) -> void:
	_sync_bars(bat_power_val, ink_power_val)


func _on_abilities_changed(abilities: Array) -> void:
	_sync_abilities(abilities)


func _sync_bars(bat_val: int, ink_val: int) -> void:
	if bat_bar != null and bat_bar.has_method("update_bar"):
		bat_bar.update_bar(bat_val)
	if ink_bar != null and ink_bar.has_method("update_bar"):
		ink_bar.update_bar(ink_val)


func _sync_abilities(abilities: Array) -> void:
	if ability_column != null and ability_column.has_method("update_abilities"):
		ability_column.update_abilities(abilities)
