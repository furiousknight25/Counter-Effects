extends Node

@onready var P1: PlayerInput = PlayerInput.new()
@onready var P2: PlayerInput = PlayerInput.new()
@onready var P3: PlayerInput = PlayerInput.new()
@onready var P4: PlayerInput = PlayerInput.new()

## Returns player input based on given player_num. For example, write CoopInput.get_player(2).UP to detect P2's up input.
## An invalid player number defaults to P1.
func get_player(player_number: int) -> PlayerInput:
	# the reason this is a match case is because making an array lets devs access an array, which I don't want them to do
	match player_number:
		1: return P1
		2: return P2
		3: return P3
		4: return P4
	return P1

func reset_all() -> void:
	P1._unassign_inputs()
	P2._unassign_inputs()
	P3._unassign_inputs()
	P4._unassign_inputs()

## Ensures P1 and P2 have valid input mappings when launching a gameplay scene standalone
## (bypassing PlayerSelectScreen).
func ensure_default_assignments() -> void:
	if not P1.is_assigned():
		P1._assign_inputs("keyboard_wasd")
	if not P2.is_assigned():
		P2._assign_inputs("controller_1" if not Input.get_connected_joypads().is_empty() else "keyboard_arrow_keys")

func _register_key_action(action_name: String, keycodes: Array[int], join_action: String = "") -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for key in keycodes:
		var ev := InputEventKey.new()
		ev.keycode = key
		InputMap.action_add_event(action_name, ev)
		if join_action != "":
			InputMap.action_add_event(join_action, ev)

func _ready() -> void:
	if not InputMap.has_action("keyboard_wasd_join"):
		InputMap.add_action("keyboard_wasd_join")
	if not InputMap.has_action("left_click"):
		InputMap.add_action("left_click")
		var mouse_click := InputEventMouseButton.new()
		mouse_click.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("left_click", mouse_click)
	if not InputMap.has_action("right_click"):
		InputMap.add_action("right_click")
		var right_click := InputEventMouseButton.new()
		right_click.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("right_click", right_click)
	if not InputMap.has_action("middle_click"):
		InputMap.add_action("middle_click")
		var middle_click := InputEventMouseButton.new()
		middle_click.button_index = MOUSE_BUTTON_MIDDLE
		InputMap.action_add_event("middle_click", middle_click)

	# WASD + Mouse controls (arrow keys intentionally excluded).
	_register_key_action("keyboard_wasd_up", [KEY_W], "keyboard_wasd_join")
	_register_key_action("keyboard_wasd_down", [KEY_S], "keyboard_wasd_join")
	_register_key_action("keyboard_wasd_left", [KEY_A], "keyboard_wasd_join")
	_register_key_action("keyboard_wasd_right", [KEY_D], "keyboard_wasd_join")
	_register_key_action("keyboard_wasd_jump", [KEY_W, KEY_SPACE], "keyboard_wasd_join")
	_register_key_action("keyboard_wasd_a", [KEY_TAB, KEY_SPACE, KEY_B, KEY_J], "keyboard_wasd_join")
	_register_key_action("keyboard_wasd_b", [KEY_J], "keyboard_wasd_join")
	_register_key_action("keyboard_wasd_x", [KEY_G], "keyboard_wasd_join")
	_register_key_action("keyboard_wasd_y", [KEY_Y], "keyboard_wasd_join")
	_register_key_action("keyboard_wasd_start", [KEY_ESCAPE], "keyboard_wasd_join")
	_register_key_action("keyboard_wasd_select", [KEY_TAB], "keyboard_wasd_join")

	# Debug Arrow Keys scheme: move with Arrows, hit with K, jump with L, fixed right aim.
	if not InputMap.has_action("keyboard_arrow_keys_join"):
		InputMap.add_action("keyboard_arrow_keys_join")
	var no_keys: Array[int] = []
	_register_key_action("keyboard_arrow_keys_up", [KEY_UP], "keyboard_arrow_keys_join")
	_register_key_action("keyboard_arrow_keys_down", [KEY_DOWN], "keyboard_arrow_keys_join")
	_register_key_action("keyboard_arrow_keys_left", [KEY_LEFT], "keyboard_arrow_keys_join")
	_register_key_action("keyboard_arrow_keys_right", [KEY_RIGHT], "keyboard_arrow_keys_join")
	_register_key_action("keyboard_arrow_keys_hit", [KEY_K], "keyboard_arrow_keys_join")
	_register_key_action("keyboard_arrow_keys_jump", [KEY_L], "keyboard_arrow_keys_join")
	_register_key_action("keyboard_arrow_keys_character_ability", [KEY_SEMICOLON])
	_register_key_action("keyboard_arrow_keys_ability", [KEY_APOSTROPHE])
	_register_key_action("keyboard_arrow_keys_a", [KEY_L], "keyboard_arrow_keys_join")
	_register_key_action("keyboard_arrow_keys_b", [KEY_K], "keyboard_arrow_keys_join")
	_register_key_action("keyboard_arrow_keys_x", no_keys)
	_register_key_action("keyboard_arrow_keys_y", no_keys)
	_register_key_action("keyboard_arrow_keys_start", no_keys)
	_register_key_action("keyboard_arrow_keys_select", no_keys)
	
	# controller setup
	for i in range(1, 5):
		_ready_setup_controller(i)

# Sets up input maps for controller by number. Done with code because there's too many inputs for me to bother writing out.
## You should never use this.
func _ready_setup_controller(num: int) -> void:
	# I kinda prefer 0.1 but whatever
	var deadzone: float = 0.2
	
	InputMap.add_action("controller_" + str(num) + "_join")
	InputMap.add_action("controller_" + str(num) + "_join_alt")
	
	# an always-executes if statement makes it SO much easier to copy-paste
	# up
	if true:
		InputMap.add_action("controller_" + str(num) + "_up", deadzone)
		var input = InputEventJoypadMotion.new()
		input.axis = JOY_AXIS_LEFT_Y
		input.axis_value = -1.0
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_up", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
		var dpad_up = InputEventJoypadButton.new()
		dpad_up.button_index = JOY_BUTTON_DPAD_UP
		dpad_up.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_up", dpad_up)
	# down
	if true:
		InputMap.add_action("controller_" + str(num) + "_down", deadzone)
		var input = InputEventJoypadMotion.new()
		input.axis = JOY_AXIS_LEFT_Y
		input.axis_value = 1.0
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_down", input)
		InputMap.action_add_event("controller_" + str(num) + "_join_alt", input)
		var dpad_down = InputEventJoypadButton.new()
		dpad_down.button_index = JOY_BUTTON_DPAD_DOWN
		dpad_down.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_down", dpad_down)
	# left
	if true:
		InputMap.add_action("controller_" + str(num) + "_left", deadzone)
		var input = InputEventJoypadMotion.new()
		input.axis = JOY_AXIS_LEFT_X
		input.axis_value = -1.0
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_left", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
		var dpad_left = InputEventJoypadButton.new()
		dpad_left.button_index = JOY_BUTTON_DPAD_LEFT
		dpad_left.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_left", dpad_left)
	# right
	if true:
		InputMap.add_action("controller_" + str(num) + "_right", deadzone)
		var input = InputEventJoypadMotion.new()
		input.axis = JOY_AXIS_LEFT_X
		input.axis_value = 1.0
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_right", input)
		InputMap.action_add_event("controller_" + str(num) + "_join_alt", input)
		var dpad_right = InputEventJoypadButton.new()
		dpad_right.button_index = JOY_BUTTON_DPAD_RIGHT
		dpad_right.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_right", dpad_right)
	
	# "a"
	if true:
		InputMap.add_action("controller_" + str(num) + "_a")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_A
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_a", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	# "b"
	if true:
		InputMap.add_action("controller_" + str(num) + "_b")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_B
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_b", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	# "y"
	if true:
		InputMap.add_action("controller_" + str(num) + "_y")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_Y
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_y", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	# "x"
	if true:
		InputMap.add_action("controller_" + str(num) + "_x")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_X
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_x", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	
	# start
	if true:
		InputMap.add_action("controller_" + str(num) + "_start")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_START
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_start", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	# select
	if true:
		InputMap.add_action("controller_" + str(num) + "_select")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_BACK
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_select", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	
	# rs up
	if true:
		InputMap.add_action("controller_" + str(num) + "_rs_up", deadzone)
		var input = InputEventJoypadMotion.new()
		input.axis = JOY_AXIS_RIGHT_Y
		input.axis_value = -1.0
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_rs_up", input)
	# rs down
	if true:
		InputMap.add_action("controller_" + str(num) + "_rs_down", deadzone)
		var input = InputEventJoypadMotion.new()
		input.axis = JOY_AXIS_RIGHT_Y
		input.axis_value = 1.0
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_rs_down", input)
	# rs left
	if true:
		InputMap.add_action("controller_" + str(num) + "_rs_left", deadzone)
		var input = InputEventJoypadMotion.new()
		input.axis = JOY_AXIS_RIGHT_X
		input.axis_value = -1.0
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_rs_left", input)
	# rs right
	if true:
		InputMap.add_action("controller_" + str(num) + "_rs_right", deadzone)
		var input = InputEventJoypadMotion.new()
		input.axis = JOY_AXIS_RIGHT_X
		input.axis_value = 1.0
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_rs_right", input)
	
	# left bumper
	if true:
		InputMap.add_action("controller_" + str(num) + "_left_bumper")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_LEFT_SHOULDER
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_left_bumper", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	# right bumper
	if true:
		InputMap.add_action("controller_" + str(num) + "_right_bumper")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_RIGHT_SHOULDER
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_right_bumper", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	
	# left trigger
	if true:
		InputMap.add_action("controller_" + str(num) + "_left_trigger", deadzone)
		var input = InputEventJoypadMotion.new()
		input.axis = JOY_AXIS_TRIGGER_LEFT
		input.axis_value = 1.0
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_left_trigger", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	# jump (LT or A)
	if true:
		var jump_action := "controller_" + str(num) + "_jump"
		InputMap.add_action(jump_action, deadzone)
		var lt_input = InputEventJoypadMotion.new()
		lt_input.axis = JOY_AXIS_TRIGGER_LEFT
		lt_input.axis_value = 1.0
		lt_input.device = num - 1
		InputMap.action_add_event(jump_action, lt_input)
		var a_input = InputEventJoypadButton.new()
		a_input.button_index = JOY_BUTTON_A
		a_input.device = num - 1
		InputMap.action_add_event(jump_action, a_input)
	# right trigger
	if true:
		InputMap.add_action("controller_" + str(num) + "_right_trigger", deadzone)
		var input = InputEventJoypadMotion.new()
		input.axis = JOY_AXIS_TRIGGER_RIGHT
		input.axis_value = 1.0
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_right_trigger", input)
		InputMap.action_add_event("controller_" + str(num) + "_join_alt", input)
	
	# left 4
	if true:
		InputMap.add_action("controller_" + str(num) + "_left_4")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_PADDLE2
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_left_4", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	# right 4
	if true:
		InputMap.add_action("controller_" + str(num) + "_right_4")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_PADDLE1
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_right_4", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	
	# d-pad up
	if true:
		InputMap.add_action("controller_" + str(num) + "_dpad_up")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_DPAD_UP
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_dpad_up", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	# d-pad down
	if true:
		InputMap.add_action("controller_" + str(num) + "_dpad_down")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_DPAD_DOWN
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_dpad_down", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	# d-pad left
	if true:
		InputMap.add_action("controller_" + str(num) + "_dpad_left")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_DPAD_LEFT
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_dpad_left", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	# d-pad right
	if true:
		InputMap.add_action("controller_" + str(num) + "_dpad_right")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_DPAD_RIGHT
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_dpad_right", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	
	# click left stick
	if true:
		InputMap.add_action("controller_" + str(num) + "_ls_click")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_LEFT_STICK
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_ls_click", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
	# click right stick
	if true:
		InputMap.add_action("controller_" + str(num) + "_rs_click")
		var input = InputEventJoypadButton.new()
		input.button_index = JOY_BUTTON_RIGHT_STICK
		input.device = num - 1
		InputMap.action_add_event("controller_" + str(num) + "_rs_click", input)
		InputMap.action_add_event("controller_" + str(num) + "_join", input)
