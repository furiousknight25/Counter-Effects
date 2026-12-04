# This node manages the player select screen and launches the shared-camera game scene.
class_name FrameworkControl extends Control

# Temporary macOS mapping fix for the club's 8BitDo Ultimate 2C controllers.
# Standard controls work, but some extra buttons are mapped incorrectly.
# If controller compatibility becomes an issue, replace this with
# a more robust, platform-specific mapping system. (Easy I am just lazy)
const EIGHTBITDO_ULTIMATE_2C_MAC = "03003919c82d00001d30000001000000,8BitDo Ultimate 2C Wired Controller,a:b0,b:b1,y:b4,x:b3,start:b11,back:b10,leftstick:b13,rightstick:b14,leftshoulder:b6,rightshoulder:b7,dpup:b11,dpleft:b13,dpdown:b12,dpright:b14,leftx:a0,lefty:a1,rightx:a2,righty:a3,lefttrigger:a5,righttrigger:a4,platform:Mac OS X"

## The game starts with this screen to connect players before starting.
const PLAYER_SELECT_SCREEN = preload("uid://d2he756o6q1d4")

## Scene instantiated once players finish joining.
@export_file("*.tscn") var GAME_SCENE : String

## Determines the minimum number of players your game can have. Ranges from 1 to 4.
@export_range(1, 4, 1) var minimum_players: int = 1

## Determines the max number of players your game can have. Ranges from 1 to 4.
@export_range(1, 4, 1) var maximum_players: int = 4

## Allows players to connect to the game with WASD controls.
@export var allow_wasd: bool = true
## Allows players to connect to the game with arrow key controls (debug scheme).
@export var allow_arrow_keys: bool = true
## Allows players to connect to the game with a controller.
@export var allow_controller: bool = true

## Retained for PlayerSelectScreen / Game2D compatibility (single shared camera does not zoom).
@export var zoom_matching: bool = false

var player_count: int = 2
var player_select_screen : PlayerSelectScreen
var game_scene : Game

func _ready() -> void:
	if OS.get_name() == "macOS":
		Input.add_joy_mapping(EIGHTBITDO_ULTIMATE_2C_MAC, true)
	var shared_cam := get_node_or_null("/root/Camera")
	Cameras.P1 = shared_cam
	Cameras.P2 = shared_cam
	Cameras.P3 = shared_cam
	Cameras.P4 = shared_cam
	start_player_select()

func _reset_camera() -> void:
	var shared_cam := get_node_or_null("/root/Camera")
	if shared_cam is CameraShake:
		(shared_cam as CameraShake).reset_shake()
	elif shared_cam is Camera2D:
		(shared_cam as Camera2D).offset = Vector2.ZERO

func _clear_active_screens() -> void:
	if game_scene != null:
		game_scene.queue_free()
		await game_scene.tree_exited
		game_scene = null
	if player_select_screen != null:
		player_select_screen.queue_free()
		await player_select_screen.tree_exited
		player_select_screen = null

## Starts up player select in the single shared 256x192 viewport.
func start_player_select() -> void:
	player_count = 1
	await _clear_active_screens()
	_reset_camera()
	var pvp := get_node_or_null("/root/PvPManager")
	if pvp != null and pvp.has_method("reset_match"):
		pvp.reset_match()
	var am := get_node_or_null("/root/AbilityManager")
	if am != null and am.has_method("reset_match"):
		am.reset_match()

	player_select_screen = PLAYER_SELECT_SCREEN.instantiate() as PlayerSelectScreen
	player_select_screen.assign_framework_control(self)
	add_child(player_select_screen)
	player_select_screen.player_select_screen_start(minimum_players, maximum_players, allow_wasd, allow_arrow_keys, allow_controller)

## Starts up actual game with all players sharing the same scene and single camera.
func start_game(new_player_count: int, joined_players: Array[bool], zoom_match: bool) -> void:
	player_count = new_player_count
	await _clear_active_screens()
	_reset_camera()

	game_scene = (load(GAME_SCENE) as PackedScene).instantiate() as Game
	add_child(game_scene)
	game_scene.start(player_count, joined_players, zoom_match)
