# @deprecated Legacy physical shop pickup replaced by AbilityManager & custom Shop UI.
class_name UpgradeItem extends Node2D

@export var upgrade_resource_1 : Upgrade
@export var upgrade_resource_2 : Upgrade
@export var texture : Texture2D

@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var label: Label = $Label
@onready var description: Label = $Description

var upgrade_name : String
var can_obtain : bool = false
var overlapping_players: Array[Player] = []

var upgrades_dict : Dictionary[String, Array] = {
	"moon_boots" : ["res://Upgrades/Resources/AirSpeed.tres", "res://Upgrades/Resources/IncreaseGravity.tres"],
	"ball_trail" : ["res://Upgrades/Resources/BallTrail.tres"],
	"stronger_ball" : ["res://Upgrades/Resources/BiggerBall.tres" , "res://Upgrades/Resources/SlowerBall.tres"],
	"linear_speed_up" : ["res://Upgrades/Resources/SpeedOverTime.tres"],
	"line_pattern" : ["res://Upgrades/Resources/LinePattern.tres"]
}
var upgrade_dict_textures : Dictionary[String, Texture2D] = {
	"moon_boots" : preload("res://Upgrades/Assets/pixil-frame-017.png"),
	"ball_trail" : preload("res://Upgrades/Assets/pixil-frame-021.png"),
	"stronger_ball" : preload("res://Upgrades/Assets/pixil-frame-023.png"),
	"linear_speed_up" : preload("res://Upgrades/Assets/image10.png"),
	"line_pattern" : preload("res://Upgrades/Assets/pixil-frame-026.png")
}

func _ready() -> void:
	SignalBus.connect("remove_upgrades", queue_free)

func _process(_delta: float) -> void:
	if can_obtain:
		var pressed := false
		# PvP: only the round loser (shop_turn) can purchase via their CoopInput HIT action.
		for p in overlapping_players:
			if is_instance_valid(p) and p.player_number == PvPManager.shop_turn and p.is_hit_just_pressed():
				pressed = true
				break
		if pressed:
			call_upgrades()
			SignalBus.emit_signal("upgrade_taken", upgrade_name)
			SignalBus.emit_signal("remove_upgrades")

func setup():
	sprite_2d.texture = texture
	label.visible = false
	description.visible = false
	
	if upgrade_resource_2:
		description.text = upgrade_resource_1.description + "\n\n" + upgrade_resource_2.description
	else:
		description.text = upgrade_resource_1.description

func call_upgrades():
	if upgrade_resource_1:
		upgrade_resource_1.do_upgrade()
	if upgrade_resource_2:
		upgrade_resource_2.do_upgrade()

func _on_area_2d_body_entered(body: Node2D) -> void:
	if body is Player:
		if not overlapping_players.has(body):
			overlapping_players.append(body)
		_update_prompt()
		can_obtain = true

func _on_area_2d_body_exited(body: Node2D) -> void:
	if body is Player:
		overlapping_players.erase(body)
		if overlapping_players.is_empty():
			label.visible = false
			description.visible = false
			can_obtain = false
		else:
			_update_prompt()

func _update_prompt() -> void:
	# PvP: Only show the purchase prompt to the player whose turn it is to shop.
	var buyer: Player = null
	for p in overlapping_players:
		if is_instance_valid(p) and p.player_number == PvPManager.shop_turn:
			buyer = p
			break

	label.visible = true
	description.visible = true
	if buyer == null:
		label.text = "P%d'S PICK" % PvPManager.shop_turn
		return

	label.text = buyer.get_interact_hint()

func set_upgrade(key : String):
	upgrade_name = key
	upgrade_resource_1 = load(upgrades_dict[key][0])
	sprite_2d.set_deferred("texture", upgrade_dict_textures[key])
	if upgrades_dict[key].size() > 1:
		upgrade_resource_2 = load(upgrades_dict[key][1])
	else:
		upgrade_resource_2 = null
	setup()
