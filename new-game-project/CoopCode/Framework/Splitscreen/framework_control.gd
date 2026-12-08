# This node manages the controller/keyboard input select screen, CharacterSelectScreen, and GameStateManager launch.
class_name FrameworkControl extends Control

# Temporary macOS mapping fix for the club's 8BitDo Ultimate 2C controllers.
const EIGHTBITDO_ULTIMATE_2C_MAC = "03003919c82d00001d30000001000000,8BitDo Ultimate 2C Wired Controller,a:b0,b:b1,y:b4,x:b3,start:b11,back:b10,leftstick:b13,rightstick:b14,leftshoulder:b6,rightshoulder:b7,dpup:b11,dpleft:b13,dpdown:b12,dpright:b14,leftx:a0,lefty:a1,rightx:a2,righty:a3,lefttrigger:a5,righttrigger:a4,platform:Mac OS X"

const CHARACTER_SELECT_SCREEN = preload("res://UI/character_select_screen.tscn")

const BLINK_PERIOD_SEC: float = 0.85
const JOIN_DEBOUNCE_SEC: float = 0.14
const READY_GRACE_SEC: float = 0.22

const WASD_JOIN_KEYS: Array[int] = [
	KEY_W, KEY_A, KEY_S, KEY_D,
	KEY_SPACE, KEY_E, KEY_Q, KEY_F, KEY_G, KEY_J, KEY_Y, KEY_TAB,
]
const ARROW_JOIN_KEYS: Array[int] = [
	KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
	KEY_K, KEY_L, KEY_SEMICOLON, KEY_APOSTROPHE,
]

## Scene instantiated once players finish joining & character selection.
@export_file("*.tscn") var GAME_SCENE: String

## Determines the minimum number of players your game can have. Ranges from 1 to 4.
@export_range(1, 4, 1) var minimum_players: int = 2

## Determines the max number of players your game can have. Ranges from 1 to 4.
@export_range(1, 4, 1) var maximum_players: int = 2

## Allows players to connect to the game with WASD controls.
@export var allow_wasd: bool = true
## Allows players to connect to the game with arrow key controls.
@export var allow_arrow_keys: bool = true
## Allows players to connect to the game with a controller.
@export var allow_controller: bool = true

## Retained for Game2D compatibility (single shared camera does not zoom).
@export var zoom_matching: bool = false

var player_count: int = 0
var character_select_screen: Control
var game_scene: Game

@onready var title_banner: CanvasItem = get_node_or_null("Nyb") as CanvasItem
@onready var keyboard_sprite: Sprite2D = get_node_or_null("Keyboard") as Sprite2D
@onready var controller_sprite: Sprite2D = get_node_or_null("Controller") as Sprite2D
@onready var p1_puck: Sprite2D = get_node_or_null("Player1Puck") as Sprite2D
@onready var p2_puck: Sprite2D = get_node_or_null("Player2Puck") as Sprite2D
@onready var status_label: Label = get_node_or_null("PressAnyButtonBlinkingText") as Label

var _assigned_controls: Array[String] = ["", ""]
var _puck_rest_y: Dictionary = {1: 987.0, 2: 1078.0}
var _input_select_active: bool = false
var _blink_time: float = 0.0
var _join_debounce: float = 0.0
var _ready_grace: float = 0.0
var _block_action_poll_this_frame: bool = false


func _ready() -> void:
	if OS.get_name() == "macOS":
		Input.add_joy_mapping(EIGHTBITDO_ULTIMATE_2C_MAC, true)
	var shared_cam := get_node_or_null("/root/Camera")
	Cameras.P1 = shared_cam
	Cameras.P2 = shared_cam
	Cameras.P3 = shared_cam
	Cameras.P4 = shared_cam
	if p1_puck != null:
		_puck_rest_y[1] = p1_puck.position.y
	if p2_puck != null:
		_puck_rest_y[2] = p2_puck.position.y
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
	if character_select_screen != null:
		character_select_screen.queue_free()
		await character_select_screen.tree_exited
		character_select_screen = null


func _set_input_select_visible(vis: bool) -> void:
	for node in [keyboard_sprite, controller_sprite, p1_puck, p2_puck, status_label]:
		if node != null:
			node.visible = vis
	if vis:
		_refresh_input_select_visuals()


## Starts input selection directly using the Framework Control UI nodes.
func start_player_select() -> void:
	player_count = 0
	await _clear_active_screens()
	_reset_camera()
	if title_banner != null:
		title_banner.visible = true

	var pvp := get_node_or_null("/root/PvPManager")
	if pvp != null and pvp.has_method("reset_match"):
		pvp.reset_match()
	var am := get_node_or_null("/root/AbilityManager")
	if am != null and am.has_method("reset_match"):
		am.reset_match()

	CoopInput.reset_all()
	var slot_cap := clampi(maximum_players, 1, 2)
	_assigned_controls = []
	for _i in range(slot_cap):
		_assigned_controls.append("")

	_input_select_active = true
	_blink_time = 0.0
	_join_debounce = JOIN_DEBOUNCE_SEC
	_ready_grace = READY_GRACE_SEC
	_block_action_poll_this_frame = false
	_set_input_select_visible(true)


func _process(delta: float) -> void:
	if not _input_select_active:
		return

	_blink_time += delta
	_join_debounce = maxf(0.0, _join_debounce - delta)
	_ready_grace = maxf(0.0, _ready_grace - delta)
	_update_prompt_blink()

	if _block_action_poll_this_frame:
		_block_action_poll_this_frame = false
		return

	# Action-based polling handles virtual / remapped joypad or headless Input.action_press calls.
	if _join_debounce <= 0.0:
		if not Input.is_key_pressed(KEY_ESCAPE):
			if allow_wasd and Input.is_action_just_pressed("keyboard_wasd_join"):
				try_join_device("keyboard_wasd")
			if allow_arrow_keys and Input.is_action_just_pressed("keyboard_arrow_keys_join"):
				try_join_device("keyboard_arrow_keys")
		for dev_idx in range(1, 5):
			var ctrl_name := "controller_%d" % dev_idx
			if not allow_controller:
				break
			if Input.is_action_just_pressed("%s_join" % ctrl_name) or Input.is_action_just_pressed("%s_join_alt" % ctrl_name):
				try_join_device(ctrl_name)


func _input(event: InputEvent) -> void:
	if not _input_select_active or event.is_echo():
		return

	if event is InputEventKey:
		var kev := event as InputEventKey
		if not kev.pressed:
			return
		var key := kev.keycode

		if key == KEY_ESCAPE or key == KEY_BACKSPACE:
			if _unjoin_latest_keyboard_or_any():
				if key == KEY_ESCAPE and Director != null and Director.has_method("suppress_exit_briefly"):
					Director.suppress_exit_briefly()
				_block_action_poll_this_frame = true
				get_viewport().set_input_as_handled()
			return

		if (key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER) and _is_ready_to_continue() and _ready_grace <= 0.0:
			if _p1_uses_keyboard() or key in [KEY_ENTER, KEY_KP_ENTER]:
				if confirm_input_select():
					get_viewport().set_input_as_handled()
				return

		if _join_debounce <= 0.0:
			if key in WASD_JOIN_KEYS:
				if try_join_device("keyboard_wasd") > 0:
					_block_action_poll_this_frame = true
					get_viewport().set_input_as_handled()
			elif key in ARROW_JOIN_KEYS:
				if try_join_device("keyboard_arrow_keys") > 0:
					_block_action_poll_this_frame = true
					get_viewport().set_input_as_handled()
		return

	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed or jb.device < 0 or jb.device >= 4:
			return
		var ctrl_name := "controller_%d" % (jb.device + 1)
		var existing_p := _find_player_by_control(ctrl_name)
		if existing_p > 0:
			if jb.button_index in [JOY_BUTTON_B, JOY_BUTTON_BACK] and _join_debounce <= 0.0:
				unjoin_player(existing_p)
				_block_action_poll_this_frame = true
				get_viewport().set_input_as_handled()
			elif existing_p == 1 and jb.button_index in [JOY_BUTTON_A, JOY_BUTTON_START] and _is_ready_to_continue() and _ready_grace <= 0.0:
				if confirm_input_select():
					get_viewport().set_input_as_handled()
			return

		if allow_controller and _join_debounce <= 0.0:
			if try_join_device(ctrl_name) > 0:
				_block_action_poll_this_frame = true
				get_viewport().set_input_as_handled()
		return

	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.device < 0 or jm.device >= 4:
			return
		if absf(jm.axis_value) >= 0.55 and jm.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var ctrl_name := "controller_%d" % (jm.device + 1)
			if allow_controller and _join_debounce <= 0.0 and _find_player_by_control(ctrl_name) == 0:
				if try_join_device(ctrl_name) > 0:
					_block_action_poll_this_frame = true
					get_viewport().set_input_as_handled()


func get_assigned_slots() -> Array[String]:
	return _assigned_controls.duplicate()


func try_join_device(control_name: String) -> int:
	if not _is_control_allowed(control_name):
		return 0
	if _assigned_controls.has(control_name):
		return 0
	var open_idx := _assigned_controls.find("")
	if open_idx < 0:
		return 0

	var p_num := open_idx + 1
	_assigned_controls[open_idx] = control_name
	CoopInput.get_player(p_num)._assign_inputs(control_name)
	_recompute_player_count()
	_join_debounce = JOIN_DEBOUNCE_SEC
	_ready_grace = READY_GRACE_SEC
	_refresh_input_select_visuals()
	return p_num


func unjoin_player(player_num: int) -> bool:
	var idx := player_num - 1
	if idx < 0 or idx >= _assigned_controls.size():
		return false
	if _assigned_controls[idx] == "":
		return false
	_assigned_controls[idx] = ""
	CoopInput.get_player(player_num)._unassign_inputs()
	_recompute_player_count()
	_join_debounce = JOIN_DEBOUNCE_SEC
	_ready_grace = READY_GRACE_SEC
	_refresh_input_select_visuals()
	return true


func confirm_input_select() -> bool:
	if not _is_ready_to_continue():
		return false
	var joined: Array[bool] = [false, false, false, false]
	for i in range(mini(_assigned_controls.size(), 4)):
		joined[i] = (_assigned_controls[i] != "")
	_input_select_active = false
	_set_input_select_visible(false)
	start_game(maxi(player_count, 1), joined, zoom_matching)
	return true


func _unjoin_latest_keyboard_or_any() -> bool:
	if _join_debounce > 0.0:
		return false
	for idx in range(_assigned_controls.size() - 1, -1, -1):
		if _assigned_controls[idx].begins_with("keyboard"):
			return unjoin_player(idx + 1)
	for idx in range(_assigned_controls.size() - 1, -1, -1):
		if _assigned_controls[idx] != "":
			return unjoin_player(idx + 1)
	return false


func _find_player_by_control(control_name: String) -> int:
	var idx := _assigned_controls.find(control_name)
	return idx + 1 if idx >= 0 else 0


func _is_control_allowed(control_name: String) -> bool:
	if control_name == "keyboard_wasd":
		return allow_wasd
	if control_name == "keyboard_arrow_keys":
		return allow_arrow_keys
	if control_name in ["controller_1", "controller_2", "controller_3", "controller_4"]:
		return allow_controller
	return false


func _recompute_player_count() -> void:
	var cnt := 0
	for s in _assigned_controls:
		if s != "":
			cnt += 1
	player_count = cnt


func _is_ready_to_continue() -> bool:
	return player_count >= clampi(minimum_players, 1, 2)


func _p1_uses_keyboard() -> bool:
	return _assigned_controls.size() > 0 and _assigned_controls[0].begins_with("keyboard")


func _is_keyboard_control(control_name: String) -> bool:
	return control_name.begins_with("keyboard")


func _update_prompt_blink() -> void:
	if status_label == null:
		return
	if not _input_select_active:
		status_label.visible = false
		return
	var blink_on := fposmod(_blink_time, BLINK_PERIOD_SEC) < (BLINK_PERIOD_SEC * 0.58)
	status_label.visible = blink_on
	if _is_ready_to_continue():
		var confirm_key := "SPACE / ENTER" if _p1_uses_keyboard() else "A / START"
		status_label.text = "READY - PRESS %s" % confirm_key
		status_label.modulate = Color(0.95, 1.0, 0.72, 1.0)
	elif player_count > 0:
		status_label.text = "P2 PRESS ANY BUTTON"
		status_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		status_label.text = "PRESS ANY BUTTON"
		status_label.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _refresh_input_select_visuals() -> void:
	_update_prompt_blink()

	var has_kbd := false
	var has_pad := false
	for ctrl in _assigned_controls:
		if ctrl == "":
			continue
		if _is_keyboard_control(ctrl):
			has_kbd = true
		else:
			has_pad = true

	if keyboard_sprite != null:
		keyboard_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0) if has_kbd else Color(0.62, 0.62, 0.66, 0.85)
	if controller_sprite != null:
		controller_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0) if has_pad else Color(0.62, 0.62, 0.66, 0.85)

	var pucks := {1: p1_puck, 2: p2_puck}
	var kbd_x := keyboard_sprite.position.x if keyboard_sprite != null else 709.0
	var pad_x := controller_sprite.position.x if controller_sprite != null else 1231.0

	for p_num in [1, 2]:
		var puck := pucks.get(p_num, null) as Sprite2D
		if puck == null:
			continue
		var ctrl := _assigned_controls[p_num - 1] if (p_num - 1) < _assigned_controls.size() else ""
		var rest_y := float(_puck_rest_y.get(p_num, puck.position.y))
		if ctrl == "":
			var rest_x := kbd_x if p_num == 1 else pad_x
			puck.position = Vector2(rest_x, rest_y)
			puck.modulate = Color.WHITE
			puck.visible = false
			continue

		var target_x := kbd_x if _is_keyboard_control(ctrl) else pad_x
		puck.position = Vector2(target_x, rest_y)
		puck.modulate = Color.WHITE
		puck.visible = true


## Opens character selection after controller/input joining succeeds.
func start_game(new_player_count: int, joined_players: Array[bool], zoom_match: bool) -> void:
	player_count = new_player_count
	_input_select_active = false
	await _clear_active_screens()
	_reset_camera()
	if title_banner != null:
		title_banner.visible = false
	_set_input_select_visible(false)

	character_select_screen = CHARACTER_SELECT_SCREEN.instantiate() as Control
	add_child(character_select_screen)
	if character_select_screen != null and character_select_screen.has_method("setup"):
		character_select_screen.setup(self, player_count, joined_players, zoom_match)


func return_to_player_select() -> void:
	await start_player_select()


## Starts up the gameplay stage after character selections are locked.
func launch_match(new_player_count: int, joined_players: Array[bool], zoom_match: bool) -> void:
	player_count = new_player_count
	_input_select_active = false
	await _clear_active_screens()
	_reset_camera()
	if title_banner != null:
		title_banner.visible = false
	_set_input_select_visible(false)

	game_scene = (load(GAME_SCENE) as PackedScene).instantiate() as Game
	add_child(game_scene)
	game_scene.start(player_count, joined_players, zoom_match)
