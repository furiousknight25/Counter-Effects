## Instances of this class are created by CoopInput to store corresponding inputs based on given input controller.
class_name PlayerInput extends Node

## Primary horizontal movement & vertical menu directions.
@onready var UP: String = ""
## Down direction on left joystick, or S
@onready var DOWN: String = ""
## Left direction on left joystick, or A
@onready var LEFT: String = ""
## Right direction on left joystick, or D
@onready var RIGHT: String = ""

## Jump input: W/Space for WASD+Mouse, Left Trigger (L2) or A for controller.
@onready var JUMP: String = ""
## Hit / Primary attack input: Left Mouse Button for WASD+Mouse, Right Trigger (R2) for controller.
@onready var HIT: String = ""
## Character Signature Ability input: Right Mouse Button for WASD+Mouse, Right Bumper (R1/RB) for controller.
@onready var CHARACTER_ABILITY: String = ""
## Equipped Shop Active Ability input: Middle Mouse Button for WASD+Mouse, Left Bumper (L1/LB) for controller.
@onready var ABILITY: String = ""
## Short on-screen interact prompt for this control scheme.
var interact_hint: String = "LMB"

## Bottom face button. Xbox A, Nintendo B, Sony Cross
@onready var A: String = ""
## Right face button. Xbox B, Nintendo A, Sony Circle
@onready var B: String = ""
## Right face button. Xbox X, Nintendo Y, Sony Square
@onready var X: String = ""
## Top face button. Xbox Y, Nintendo X, Sony Triangle
@onready var Y: String = ""

## Start button on controller, or esc/backspace
@onready var START: String = ""
## Select button on controller, or tab/enter
@onready var SELECT: String = ""

## Up direction on right joystick. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var UP_RIGHT_STICK: String = ""
## Down direction on right joystick. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var DOWN_RIGHT_STICK: String = ""
## Left direction on right joystick. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var LEFT_RIGHT_STICK: String = ""
## Right direction on right joystick. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var RIGHT_RIGHT_STICK: String = ""

## Clicking down on the left joystick (sometimes called L3). Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var CLICK_LEFT_STICK: String = ""
## Clicking down on the right joystick (sometimes called R3). Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var CLICK_RIGHT_STICK: String = ""

## Up direction on d-pad. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var UP_DPAD: String = ""
## Down direction on d-pad. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var DOWN_DPAD: String = ""
## Left direction on d-pad. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var LEFT_DPAD: String = ""
## Right direction on d-pad. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var RIGHT_DPAD: String = ""

## The left bumper (L1) on a controller. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var LEFT_BUMPER: String = ""
## The right bumper (R1) on a controller. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var RIGHT_BUMPER: String = ""
## The left trigger (L2) on a controller. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var LEFT_TRIGGER: String = ""
## The right trigger (R2) on a controller. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var RIGHT_TRIGGER: String = ""
## (L4) on a controller. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var L4: String = ""
## (R4) on a controller. Exclusive to controllers, so if you use these inputs, disable keyboard inputs for your game.
@onready var R4: String = ""


## Current assigned input name.
var _current_control_name: String = ""

const ACCEPTED_INPUT_NAMES: Array[String] = [
	"keyboard_wasd",
	"keyboard_arrow_keys",
	"controller_1",
	"controller_2",
	"controller_3",
	"controller_4"
]

func is_assigned() -> bool:
	return _current_control_name != ""

func is_controller() -> bool:
	return _current_control_name.contains("controller")

func is_arrow_keys() -> bool:
	return _current_control_name == "keyboard_arrow_keys"

func get_move_x() -> float:
	if LEFT == "" or RIGHT == "":
		return 0.0
	return Input.get_axis(LEFT, RIGHT)

## Returns normalized aim direction for the current control scheme, or fallback_dir if idle.
func get_aim_direction(origin_global_pos: Vector2, canvas_mouse_global_pos: Vector2, fallback_dir: Vector2) -> Vector2:
	if is_arrow_keys():
		return Vector2.RIGHT
	if is_controller():
		var stick := Input.get_vector(LEFT_RIGHT_STICK, RIGHT_RIGHT_STICK, UP_RIGHT_STICK, DOWN_RIGHT_STICK)
		if stick.length() > 0.2:
			return stick.normalized()
		return fallback_dir
	var mouse_delta := canvas_mouse_global_pos - origin_global_pos
	if mouse_delta.length_squared() > 1.0:
		return mouse_delta.normalized()
	return fallback_dir

func _unassign_inputs() -> void:
	_current_control_name = ""
	UP = ""
	DOWN = ""
	LEFT = ""
	RIGHT = ""
	JUMP = ""
	HIT = ""
	CHARACTER_ABILITY = ""
	ABILITY = ""
	interact_hint = "LMB"
	A = ""
	B = ""
	X = ""
	Y = ""
	START = ""
	SELECT = ""
	UP_RIGHT_STICK = ""
	DOWN_RIGHT_STICK = ""
	LEFT_RIGHT_STICK = ""
	RIGHT_RIGHT_STICK = ""
	UP_DPAD = ""
	DOWN_DPAD = ""
	LEFT_DPAD = ""
	RIGHT_DPAD = ""
	LEFT_BUMPER = ""
	RIGHT_BUMPER = ""
	LEFT_TRIGGER = ""
	RIGHT_TRIGGER = ""
	L4 = ""
	R4 = ""
	CLICK_LEFT_STICK = ""
	CLICK_RIGHT_STICK = ""

func _clear_controller_exclusive_inputs() -> void:
	UP_RIGHT_STICK = "unassigned"
	DOWN_RIGHT_STICK = "unassigned"
	LEFT_RIGHT_STICK = "unassigned"
	RIGHT_RIGHT_STICK = "unassigned"
	UP_DPAD = "unassigned"
	DOWN_DPAD = "unassigned"
	LEFT_DPAD = "unassigned"
	RIGHT_DPAD = "unassigned"
	LEFT_BUMPER = "unassigned"
	RIGHT_BUMPER = "unassigned"
	LEFT_TRIGGER = "unassigned"
	RIGHT_TRIGGER = "unassigned"
	L4 = "unassigned"
	R4 = "unassigned"
	CLICK_LEFT_STICK = "unassigned"
	CLICK_RIGHT_STICK = "unassigned"

## YOU SHOULD NEVER USE THIS. Run when a new player joins, and inputs must be assigned for their control type.
func _assign_inputs(input_type: String) -> void:
	if ACCEPTED_INPUT_NAMES.has(input_type):
		_current_control_name = input_type
		UP = input_type + "_up"
		DOWN = input_type + "_down"
		LEFT = input_type + "_left"
		RIGHT = input_type + "_right"
		A = input_type + "_a"
		B = input_type + "_b"
		X = input_type + "_x"
		Y = input_type + "_y"
		START = input_type + "_start"
		SELECT = input_type + "_select"
		# triggers controller-exclusive inputs
		if input_type.contains("controller"):
			UP_RIGHT_STICK = input_type + "_rs_up"
			DOWN_RIGHT_STICK = input_type + "_rs_down"
			LEFT_RIGHT_STICK = input_type + "_rs_left"
			RIGHT_RIGHT_STICK = input_type + "_rs_right"
			UP_DPAD = input_type + "_dpad_up"
			DOWN_DPAD = input_type + "_dpad_down"
			LEFT_DPAD = input_type + "_dpad_left"
			RIGHT_DPAD = input_type + "_dpad_right"
			LEFT_BUMPER = input_type + "_left_bumper"
			RIGHT_BUMPER = input_type + "_right_bumper"
			LEFT_TRIGGER = input_type + "_left_trigger"
			RIGHT_TRIGGER = input_type + "_right_trigger"
			L4 = input_type + "_left_4"
			R4 = input_type + "_right_4"
			CLICK_LEFT_STICK = input_type + "_ls_click"
			CLICK_RIGHT_STICK = input_type + "_rs_click"
			JUMP = input_type + "_jump"
			HIT = RIGHT_TRIGGER
			CHARACTER_ABILITY = RIGHT_BUMPER
			ABILITY = LEFT_BUMPER
			interact_hint = "RT"
		elif input_type == "keyboard_arrow_keys":
			_clear_controller_exclusive_inputs()
			JUMP = input_type + "_jump"
			HIT = input_type + "_hit"
			CHARACTER_ABILITY = input_type + "_character_ability"
			ABILITY = input_type + "_ability"
			interact_hint = "K"
		else:
			_clear_controller_exclusive_inputs()
			JUMP = input_type + "_jump"
			HIT = "left_click"
			CHARACTER_ABILITY = "right_click"
			ABILITY = "middle_click"
			interact_hint = "LMB"
