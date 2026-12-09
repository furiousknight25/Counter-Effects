class_name CharacterSelectScreen
extends Control

signal character_locked(player_num: int, character_id: String)
signal all_players_locked(selections: Dictionary)

const CHAR_NAME_FONT := preload("res://assets/system/font/synthet.otf")

const SLOTS: Array[Dictionary] = [
	{"id": "cass", "display_name": "CASS", "panel_path": "cass"},
	{"id": "saint", "display_name": "SAINT", "panel_path": "saint"},
]

const P1_ACCENT := Color(0.909, 0.644, 0.298, 1.0)
const P2_ACCENT := Color(0.254, 0.664, 0.546, 1.0)
const SHARED_ACCENT := Color(0.95, 0.95, 1.0, 1.0)
const IDLE_BORDER := Color(0.75, 0.75, 0.78, 0.65)
const PUCK_HOVER_MODULATE := Color(0.9, 0.9, 0.95, 0.92)
const PUCK_LOCKED_MODULATE := Color(1.15, 1.15, 1.15, 1.0)

const LOCK_DROP_PX: float = 26.0
const PUCK_TWEEN_SEC: float = 0.14
const LAUNCH_DELAY_SEC: float = 0.5
const ENTRY_GRACE_SEC: float = 0.15
const HOLD_REPEAT_SEC: float = 0.22
const MARQUEE_SPEED_PX: float = 110.0
const TV_BLACKOUT_SEC: float = 1.0
const TV_BLIP_OPEN_SEC: float = 0.25

const BG_SWAY_MAX_X: float = 5.0
const BG_SWAY_MAX_Y: float = 3.0
const BG_SWAY_ROT_RAD: float = 0.0015

@onready var bg_sprite: Sprite2D = get_node_or_null("BackgroundRoot/BackgroundSprite") as Sprite2D
@onready var p1_puck: Sprite2D = get_node_or_null("Player1Puck") as Sprite2D
@onready var p2_puck: Sprite2D = get_node_or_null("Player2Puck") as Sprite2D
@onready var marquee_box_1: RichTextLabel = get_node_or_null("ScrollingCharname") as RichTextLabel
@onready var marquee_box_2: RichTextLabel = get_node_or_null("ScrollingCharname2") as RichTextLabel
@onready var tv_overlay: Node2D = get_node_or_null("TvTurnOnOverlay") as Node2D
@onready var tv_top_shutter: Polygon2D = get_node_or_null("TvTurnOnOverlay/TopShutter") as Polygon2D
@onready var tv_bottom_shutter: Polygon2D = get_node_or_null("TvTurnOnOverlay/BottomShutter") as Polygon2D

var _framework_control: Node = null
var _player_count: int = 2
var _joined_players: Array[bool] = [true, true, false, false]
var _zoom_matching: bool = false
var _standalone_mode: bool = true

var _active_players: Array[int] = []
var _slot_panels: Array[Panel] = []
var _slot_styles: Array[StyleBoxFlat] = []
var _pucks: Dictionary = {}
var _puck_rest_y: Dictionary = {}
var _puck_tweens: Dictionary = {}

var _selected_index: Dictionary = {1: 0, 2: 0}
var _locked: Dictionary = {1: false, 2: false}
var _hold_dir: Dictionary = {1: 0, 2: 0}
var _hold_timer: Dictionary = {1: 0.0, 2: 0.0}

var _marquee_tracks: Dictionary = {}
var _marquee_offset: Dictionary = {1: 0.0, 2: 0.0}
var _marquee_cycle_w: Dictionary = {1: 240.0, 2: 240.0}

var _noise: FastNoiseLite = null
var _noise_time: float = 0.0
var _entry_grace: float = 0.0
var _tv_intro_remaining: float = 0.0
var _tv_tween: Tween = null
var _launching: bool = false
var _launch_timer: float = 0.0
var _initialized: bool = false


func _ready() -> void:
	_setup_background_noise()
	_collect_slots_and_pucks()
	_setup_marquees()
	if not _initialized:
		CoopInput.ensure_default_assignments()
		var default_joined: Array[bool] = [true, true, false, false]
		setup(null, 2, default_joined, false)


func _exit_tree() -> void:
	if _tv_tween != null and _tv_tween.is_valid():
		_tv_tween.kill()
	_tv_tween = null


func setup(p_framework_control: Node, new_player_count: int, joined_players: Array[bool], zoom_match: bool) -> void:
	_framework_control = p_framework_control
	_standalone_mode = (_framework_control == null)
	_player_count = new_player_count
	_joined_players = joined_players.duplicate()
	_zoom_matching = zoom_match
	_initialized = true
	_entry_grace = ENTRY_GRACE_SEC
	_launching = false
	_launch_timer = 0.0

	_active_players.clear()
	for i in range(mini(2, _joined_players.size())):
		if _joined_players[i]:
			_active_players.append(i + 1)
	if _active_players.is_empty():
		_active_players = [1]

	for p_num in [1, 2]:
		var active: bool = p_num in _active_players
		_selected_index[p_num] = 0
		_locked[p_num] = false
		_hold_dir[p_num] = 0
		_hold_timer[p_num] = 0.0
		var puck := _pucks.get(p_num, null) as Sprite2D
		if puck != null:
			puck.visible = active

	_refresh_visuals(true)
	_start_tv_turn_on()


func _start_tv_turn_on() -> void:
	if _tv_tween != null and _tv_tween.is_valid():
		_tv_tween.kill()
		_tv_tween = null
	if tv_overlay == null or tv_top_shutter == null or tv_bottom_shutter == null:
		_tv_intro_remaining = 0.0
		return
	tv_overlay.visible = true
	tv_top_shutter.position = Vector2.ZERO
	tv_bottom_shutter.position = Vector2.ZERO
	_tv_intro_remaining = TV_BLACKOUT_SEC + TV_BLIP_OPEN_SEC
	if not is_inside_tree():
		return
	_tv_tween = create_tween()
	_tv_tween.tween_interval(TV_BLACKOUT_SEC)
	var open_step := _tv_tween.tween_property(tv_top_shutter, "position:y", -542.0, TV_BLIP_OPEN_SEC)
	open_step.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tv_tween.parallel().tween_property(tv_bottom_shutter, "position:y", 542.0, TV_BLIP_OPEN_SEC).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tv_tween.tween_callback(func():
		if is_instance_valid(tv_overlay):
			tv_overlay.visible = false
		_tv_tween = null
	)


func _setup_background_noise() -> void:
	_noise = FastNoiseLite.new()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.seed = 4207
	_noise.frequency = 0.14


func _collect_slots_and_pucks() -> void:
	_slot_panels.clear()
	_slot_styles.clear()
	for i in range(SLOTS.size()):
		var panel := get_node_or_null(String(SLOTS[i]["panel_path"])) as Panel
		_slot_panels.append(panel)
		if panel == null:
			_slot_styles.append(null)
			continue
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		for child in panel.get_children():
			if child is Control:
				(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var base_style := panel.get_theme_stylebox("panel") as StyleBoxFlat
		var sb := base_style.duplicate() as StyleBoxFlat if base_style != null else StyleBoxFlat.new()
		sb.set_border_width_all(3)
		panel.add_theme_stylebox_override("panel", sb)
		_slot_styles.append(sb)
		if not panel.mouse_entered.is_connected(_on_slot_mouse_entered.bind(i)):
			panel.mouse_entered.connect(_on_slot_mouse_entered.bind(i))
		if not panel.gui_input.is_connected(_on_slot_gui_input.bind(i)):
			panel.gui_input.connect(_on_slot_gui_input.bind(i))

	_pucks[1] = p1_puck
	_pucks[2] = p2_puck
	if p1_puck != null:
		_puck_rest_y[1] = p1_puck.position.y
	if p2_puck != null:
		_puck_rest_y[2] = p2_puck.position.y


func _setup_marquees() -> void:
	_init_marquee_box(1, marquee_box_1, 0)
	_init_marquee_box(2, marquee_box_2, 2)


func _init_marquee_box(p_num: int, box: RichTextLabel, horizontal_align: int) -> void:
	if box == null:
		return
	box.text = ""
	box.scroll_active = false
	box.clip_contents = true
	var tracks: Array[Label] = []
	for idx in range(3):
		var lbl := Label.new()
		lbl.name = "MarqueeTrack_%d" % idx
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", CHAR_NAME_FONT)
		lbl.add_theme_font_size_override("font_size", 75)
		lbl.horizontal_alignment = horizontal_align as HorizontalAlignment
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size = Vector2(box.size.x, box.size.y)
		lbl.modulate = P1_ACCENT if p_num == 1 else P2_ACCENT
		box.add_child(lbl)
		tracks.append(lbl)
	_marquee_tracks[p_num] = tracks


func _process(delta: float) -> void:
	_tick_background_sway(delta)
	_tick_marquees(delta)

	if _tv_intro_remaining > 0.0:
		_tv_intro_remaining = maxf(0.0, _tv_intro_remaining - delta)
		if _entry_grace > 0.0:
			_entry_grace = maxf(0.0, _entry_grace - delta)
		return

	if _entry_grace > 0.0:
		_entry_grace = maxf(0.0, _entry_grace - delta)
		return

	if _launching:
		_launch_timer -= delta
		if _launch_timer <= 0.0:
			_commit_and_launch()
		return

	_handle_player_inputs(delta)


func _tick_background_sway(delta: float) -> void:
	pass

	#if bg_sprite == null or _noise == null:
	#	return
	#_noise_time += delta
	#var nx := _noise.get_noise_2d(_noise_time, 11.3)
	#var ny := _noise.get_noise_2d(_noise_time, 47.9)
	#var nrot := _noise.get_noise_2d(_noise_time, 93.1)
	#bg_sprite.position = Vector2(nx * BG_SWAY_MAX_X, ny * BG_SWAY_MAX_Y)
	#bg_sprite.rotation = nrot * BG_SWAY_ROT_RAD


func _tick_marquees(delta: float) -> void:
	for p_num in [1, 2]:
		var tracks: Array = _marquee_tracks.get(p_num, [])
		var box := marquee_box_1 if p_num == 1 else marquee_box_2
		if tracks.is_empty() or box == null:
			continue
		var active: bool = p_num in _active_players
		for lbl_var in tracks:
			(lbl_var as Label).visible = active
		if not active:
			continue
		var cycle_w := maxf(120.0, float(_marquee_cycle_w.get(p_num, 240.0)))
		var off := fposmod(float(_marquee_offset.get(p_num, 0.0)) + MARQUEE_SPEED_PX * delta, cycle_w)
		_marquee_offset[p_num] = off
		for i in range(tracks.size()):
			var lbl := tracks[i] as Label
			lbl.position = Vector2(off + float(i - 1) * cycle_w, 0.0)


func _handle_player_inputs(delta: float) -> void:
	if InputMap.has_action("ui_cancel") and Input.is_action_just_pressed("ui_cancel"):
		if Director != null and Director.has_method("suppress_exit_briefly"):
			Director.suppress_exit_briefly()
		if _try_handle_global_back():
			return

	for p_num in _active_players:
		var p_in := CoopInput.get_player(p_num)
		if p_in == null or not p_in.is_assigned():
			continue

		if _is_unready_just_pressed(p_in):
			if bool(_locked.get(p_num, false)):
				set_player_locked(p_num, false)
			elif _all_unlocked() and _framework_control != null and not p_in.is_arrow_keys():
				_return_to_player_select()
				return
			continue

		if bool(_locked.get(p_num, false)):
			continue

		var move_dir := _poll_horizontal_nav(p_num, p_in, delta)
		if move_dir != 0:
			move_selection(p_num, move_dir)

		if _is_confirm_just_pressed(p_in):
			set_player_locked(p_num, true)
			if _all_active_locked():
				_begin_launch()
				return


func _poll_horizontal_nav(p_num: int, p_in: PlayerInput, delta: float) -> int:
	if _is_any_just_pressed([p_in.LEFT, p_in.LEFT_DPAD]):
		_hold_dir[p_num] = -1
		_hold_timer[p_num] = HOLD_REPEAT_SEC
		return -1
	if _is_any_just_pressed([p_in.RIGHT, p_in.RIGHT_DPAD]):
		_hold_dir[p_num] = 1
		_hold_timer[p_num] = HOLD_REPEAT_SEC
		return 1

	var held := 0
	if _is_any_pressed([p_in.LEFT, p_in.LEFT_DPAD]):
		held -= 1
	if _is_any_pressed([p_in.RIGHT, p_in.RIGHT_DPAD]):
		held += 1
	if held == 0 or held != int(_hold_dir.get(p_num, 0)):
		_hold_dir[p_num] = held
		_hold_timer[p_num] = HOLD_REPEAT_SEC
		return 0

	var t := float(_hold_timer.get(p_num, 0.0)) - delta
	if t <= 0.0:
		_hold_timer[p_num] = HOLD_REPEAT_SEC
		return held
	_hold_timer[p_num] = t
	return 0


func _is_confirm_just_pressed(p_in: PlayerInput) -> bool:
	var actions: Array[String] = [p_in.JUMP, p_in.A]
	if p_in.HIT != "" and p_in.HIT != "left_click":
		actions.append(p_in.HIT)
	return _is_any_just_pressed(actions)


func _is_unready_just_pressed(p_in: PlayerInput) -> bool:
	return _is_any_just_pressed([p_in.B, p_in.START, p_in.CHARACTER_ABILITY])


func _try_handle_global_back() -> bool:
	if _framework_control == null:
		return false
	for p_num in _active_players:
		if bool(_locked.get(p_num, false)):
			set_player_locked(p_num, false)
			return true
	_return_to_player_select()
	return true


func _is_any_just_pressed(actions: Array[String]) -> bool:
	for act in actions:
		if act != "" and act != "unassigned" and InputMap.has_action(act) and Input.is_action_just_pressed(act):
			return true
	return false


func _is_any_pressed(actions: Array[String]) -> bool:
	for act in actions:
		if act != "" and act != "unassigned" and InputMap.has_action(act) and Input.is_action_pressed(act):
			return true
	return false


func _get_mouse_player_num() -> int:
	for p_num in _active_players:
		var p_in := CoopInput.get_player(p_num)
		if p_in != null and p_in.is_assigned() and p_in._current_control_name == "keyboard_wasd":
			return p_num
	return 0


func _on_slot_mouse_entered(slot_idx: int) -> void:
	if _tv_intro_remaining > 0.0 or _entry_grace > 0.0 or _launching:
		return
	var p_num := _get_mouse_player_num()
	if p_num <= 0 or bool(_locked.get(p_num, false)):
		return
	set_player_slot(p_num, slot_idx)


func _on_slot_gui_input(event: InputEvent, slot_idx: int) -> void:
	if _tv_intro_remaining > 0.0 or _entry_grace > 0.0 or _launching:
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed:
		return
	var p_num := _get_mouse_player_num()
	if p_num <= 0:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not bool(_locked.get(p_num, false)):
			set_player_slot(p_num, slot_idx)
			set_player_locked(p_num, true)
			if _all_active_locked():
				_begin_launch()


func move_selection(player_num: int, delta_dir: int) -> void:
	if not (player_num in _active_players) or bool(_locked.get(player_num, false)):
		return
	var cur := int(_selected_index.get(player_num, 0))
	var next := posmod(cur + delta_dir, SLOTS.size())
	set_player_slot(player_num, next)


func set_player_slot(player_num: int, slot_idx: int) -> void:
	if SLOTS.is_empty():
		return
	var clamped := posmod(slot_idx, SLOTS.size())
	_selected_index[player_num] = clamped
	_refresh_visuals(false)


func set_player_locked(player_num: int, is_locked: bool) -> void:
	if not (player_num in _active_players):
		return
	_locked[player_num] = is_locked
	if is_locked:
		var slot_idx := int(_selected_index.get(player_num, 0))
		character_locked.emit(player_num, String(SLOTS[slot_idx]["id"]))
	_refresh_visuals(false)


func get_selected_character_id(player_num: int) -> String:
	var idx := clampi(int(_selected_index.get(player_num, 0)), 0, maxi(0, SLOTS.size() - 1))
	return String(SLOTS[idx]["id"])


func _all_active_locked() -> bool:
	if _active_players.is_empty():
		return false
	for p_num in _active_players:
		if not bool(_locked.get(p_num, false)):
			return false
	return true


func _all_unlocked() -> bool:
	for p_num in _active_players:
		if bool(_locked.get(p_num, false)):
			return false
	return true


func _refresh_visuals(immediate: bool) -> void:
	_refresh_pucks(immediate)
	_refresh_slot_borders()
	_refresh_marquee_texts()


func _refresh_pucks(immediate: bool) -> void:
	for p_num in _active_players:
		var puck := _pucks.get(p_num, null) as Sprite2D
		if puck == null:
			continue
		var slot_idx := int(_selected_index.get(p_num, 0))
		var panel := _slot_panels[slot_idx] if slot_idx < _slot_panels.size() else null
		if panel == null:
			continue
		var target_x := panel.position.x + panel.size.x * 0.5
		var rest_y := float(_puck_rest_y.get(p_num, puck.position.y))
		var locked_flag := bool(_locked.get(p_num, false))
		var target_pos := Vector2(target_x, rest_y + (LOCK_DROP_PX if locked_flag else 0.0))
		puck.modulate = PUCK_LOCKED_MODULATE if locked_flag else PUCK_HOVER_MODULATE

		var prev_tw := _puck_tweens.get(p_num, null) as Tween
		if prev_tw != null and prev_tw.is_valid():
			prev_tw.kill()

		if immediate or not is_inside_tree():
			puck.position = target_pos
		else:
			var tw := create_tween()
			tw.set_trans(Tween.TRANS_CUBIC)
			tw.set_ease(Tween.EASE_OUT)
			tw.tween_property(puck, "position", target_pos, PUCK_TWEEN_SEC)
			_puck_tweens[p_num] = tw


func _refresh_slot_borders() -> void:
	for i in range(_slot_styles.size()):
		var sb := _slot_styles[i]
		if sb == null:
			continue
		var p1_on := (1 in _active_players) and int(_selected_index.get(1, -1)) == i
		var p2_on := (2 in _active_players) and int(_selected_index.get(2, -1)) == i
		var p1_lck := p1_on and bool(_locked.get(1, false))
		var p2_lck := p2_on and bool(_locked.get(2, false))

		if p1_lck and p2_lck:
			sb.border_color = SHARED_ACCENT
			sb.set_border_width_all(6)
		elif p1_lck:
			sb.border_color = P1_ACCENT
			sb.set_border_width_all(6)
		elif p2_lck:
			sb.border_color = P2_ACCENT
			sb.set_border_width_all(6)
		elif p1_on and p2_on:
			sb.border_color = SHARED_ACCENT
			sb.set_border_width_all(3)
		elif p1_on:
			sb.border_color = P1_ACCENT
			sb.set_border_width_all(3)
		elif p2_on:
			sb.border_color = P2_ACCENT
			sb.set_border_width_all(3)
		else:
			sb.border_color = IDLE_BORDER
			sb.set_border_width_all(2)


func _refresh_marquee_texts() -> void:
	for p_num in [1, 2]:
		var tracks: Array = _marquee_tracks.get(p_num, [])
		var box := marquee_box_1 if p_num == 1 else marquee_box_2
		if tracks.is_empty() or box == null:
			continue
		if not (p_num in _active_players):
			continue
		var slot_idx := int(_selected_index.get(p_num, 0))
		var char_name := String(SLOTS[slot_idx]["display_name"])
		var locked_flag := bool(_locked.get(p_num, false))
		var unit := "%s // " % char_name if not locked_flag else "%s [LOCKED] // " % char_name
		var unit_size := CHAR_NAME_FONT.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 75)
		var unit_w := maxf(160.0, unit_size.x)
		var repeats := maxi(1, int(ceil((box.size.x + unit_w) / unit_w)))
		var full_phrase := unit.repeat(repeats)
		_marquee_cycle_w[p_num] = unit_w * float(repeats)
		for lbl_var in tracks:
			var lbl := lbl_var as Label
			lbl.text = full_phrase
			lbl.size = Vector2(_marquee_cycle_w[p_num], box.size.y)
			lbl.modulate = (P1_ACCENT if p_num == 1 else P2_ACCENT) if locked_flag else Color(0.92, 0.92, 0.96, 0.85)


func _begin_launch() -> void:
	if _launching:
		return
	_launching = true
	_launch_timer = LAUNCH_DELAY_SEC
	var selections: Dictionary = {}
	for p_num in _active_players:
		selections[p_num] = get_selected_character_id(p_num)
	all_players_locked.emit(selections)


func _commit_and_launch() -> void:
	for p_num in _active_players:
		if PvPManager != null and PvPManager.has_method("set_player_character"):
			PvPManager.set_player_character(p_num, get_selected_character_id(p_num))

	if _framework_control != null and _framework_control.has_method("launch_match"):
		_framework_control.launch_match(_player_count, _joined_players, _zoom_matching)
	elif is_inside_tree():
		get_tree().change_scene_to_file("res://Managers/game_state_manager.tscn")


func _return_to_player_select() -> void:
	if _framework_control != null and _framework_control.has_method("return_to_player_select"):
		_framework_control.return_to_player_select()
