class_name GameStateManager extends Game2D

const ARENA_SIZE := Vector2(1080.0, 1080.0)
const ARENA_CAMERA_POS := Vector2(960.0, 540.0)
const DEFAULT_CAMERA_PAN_SEC := 0.85
const PLAYER_SPAWN_OFFSET_X := 72.0
const TUTORIAL_LEVEL_PATH := "res://Levels/Level Scenes/Tutorial.tscn"
const LEVELS_MANIFEST_PATH := "res://OpenGL/subway_levels.json"
const PLAYER_SPAWN_HALF_EXTENTS := Vector2(24.0, 46.0)
const BALL_SPAWN_HALF_EXTENTS := Vector2(24.0, 24.0)
const WIN_OVERLAY_SCENE_PATH := "res://UI/WinOverlay.tscn"
const WIN_OVERLAY_SCRIPT_PATH := "res://UI/win_overlay.gd"

var level_idx : int = 0
var level_dif_time = [50, 40, 30, 20, 20]
@export var scenes : Dictionary[String, PackedScene]
@export var rouge_like_levels : Array[PackedScene] = []
@export var forced_level_id : String = ""
@export var character_overrides : Dictionary[int, String] = {}
var current_level_id : String = ""
@onready var arena_root: Node2D = $ArenaRoot
@onready var transition_manager: TransitionManager = $TransitionManager
@export var active_level: Level
@onready var ball: Ball = $ArenaRoot/Ball
var players: Array[Player] = []
var player: Player:
	get:
		return players[0] if !players.is_empty() else null
@onready var inking: Inking = $ArenaRoot/Inking
@onready var animation_player: AnimationPlayer = $ArenaRoot/Inking/AnimationPlayer
@onready var end_game_timer: Timer = $EndGameTimer
@onready var debug_skip_button: Button = get_node_or_null("UILayer/DebugSkipButton")
@onready var ui_layer: CanvasLayer = get_node_or_null("UILayer") as CanvasLayer
@onready var tally_overlay: Control = get_node_or_null("UILayer/TallyOverlay") as Control
@onready var shop_scene: Control = get_node_or_null("SHOPSCENE")
@onready var shop_ui: Control = get_node_or_null("SHOPSCENE/Control/ShopUI") if has_node("SHOPSCENE/Control/ShopUI") else get_node_or_null("UILayer/ShopUI")

signal done_anim

var _switching : bool = false
var _match_finished : bool = false
var win_overlay: Control = null
var arena_world: Node2D = null
var _camera2d_tween: Tween = null
var _level_defs: Array[Dictionary] = []
var _active_level_def: Dictionary = {}
var _level_bag: Array[String] = []

func _ensure_arena_world() -> Node2D:
	if arena_world != null and is_instance_valid(arena_world):
		return arena_world
	arena_world = arena_root.get_node_or_null("ArenaWorld") as Node2D
	if arena_world == null:
		arena_world = Node2D.new()
		arena_world.name = "ArenaWorld"
		arena_root.add_child(arena_world)
	return arena_world

func _sync_arena_world_offset() -> void:
	if arena_world == null or inking == null:
		return
	var scroll_y: float = inking.get_camera_2d_scroll_offset_y()
	arena_world.position.y = scroll_y
	if is_instance_valid(ball) and ball.visual_follow_line != null:
		ball.visual_follow_line.position.y = scroll_y

func _kill_camera2d_tween() -> void:
	if _camera2d_tween != null and _camera2d_tween.is_valid():
		_camera2d_tween.kill()
	_camera2d_tween = null

func _reset_camera2d() -> void:
	_kill_camera2d_tween()
	var cam := get_node_or_null("/root/Camera") as Camera2D
	if cam != null:
		cam.position = ARENA_CAMERA_POS

func _get_shop_camera2d_pos() -> Vector2:
	if shop_scene != null:
		var center_y := shop_scene.position.y + shop_scene.size.y * 0.5
		return Vector2(ARENA_CAMERA_POS.x, center_y)
	return Vector2(ARENA_CAMERA_POS.x, 3626.0)

## Tweens the global 2D camera toward the shop or arena in sync with the 3D Inking pan.
func _pan_views(to_shop: bool) -> void:
	var duration := inking.camera_pan_duration_sec if inking != null else DEFAULT_CAMERA_PAN_SEC
	var target_cam_pos := _get_shop_camera2d_pos() if to_shop else ARENA_CAMERA_POS
	var cam := get_node_or_null("/root/Camera") as Camera2D
	_kill_camera2d_tween()
	if cam != null:
		if duration <= 0.01 or not is_inside_tree():
			cam.position = target_cam_pos
		else:
			_camera2d_tween = create_tween()
			_camera2d_tween.set_trans(Tween.TRANS_CUBIC)
			_camera2d_tween.set_ease(Tween.EASE_IN_OUT)
			_camera2d_tween.tween_property(cam, "position", target_cam_pos, duration)
	if inking != null:
		if to_shop:
			await inking.pan_to_shop()
		else:
			await inking.pan_to_arena()
	elif _camera2d_tween != null and _camera2d_tween.is_valid():
		await _camera2d_tween.finished
	if _camera2d_tween != null and _camera2d_tween.is_valid() and _camera2d_tween.is_running():
		await _camera2d_tween.finished
	if not is_inside_tree():
		return
	_camera2d_tween = null
	if cam != null and is_instance_valid(cam):
		cam.position = target_cam_pos

func _ready() -> void:
	_reset_camera2d()
	var world_parent := _ensure_arena_world()
	if is_instance_valid(ball) and ball.get_parent() != world_parent:
		ball.reparent(world_parent, false)
	if is_instance_valid(active_level) and active_level.name != "Shop" and active_level.get_parent() != world_parent:
		active_level.reparent(world_parent, false)
	SignalBus.connect("switch_scene", switch_scene)
	SignalBus.connect("player_ko", _on_player_ko)
	if SignalBus.has_signal("round_end_tally_started"):
		SignalBus.connect("round_end_tally_started", _on_round_tally_started)
	if inking != null and inking.has_signal("tally_revealed"):
		inking.connect("tally_revealed", _on_tally_revealed)
	if debug_skip_button != null:
		debug_skip_button.visible = Director != null and Director.debug_mode
		debug_skip_button.pressed.connect(debug_skip_phase)
	_ensure_win_overlay()
	# Standalone fallback when launching game_state_manager.tscn directly (debug).
	if players.is_empty() and PLAYER_SCENE != "" and get_parent() == get_tree().root:
		CoopInput.ensure_default_assignments()
		var default_joined: Array[bool] = [true, true, false, false]
		start(2, default_joined, false)

func _exit_tree() -> void:
	_reset_camera2d()
	if Music != null and Music.has_method("stop_music"):
		Music.stop_music()

func _process(_delta: float) -> void:
	_sync_arena_world_offset()
	var allow_debug := not _match_finished and Director != null and Director.debug_mode
	if debug_skip_button != null and debug_skip_button.visible != allow_debug:
		debug_skip_button.visible = allow_debug
	if allow_debug and InputMap.has_action("debug_skip") and Input.is_action_just_pressed("debug_skip"):
		debug_skip_phase()

func debug_skip_phase() -> void:
	if _switching or _match_finished or (Director != null and not Director.debug_mode):
		return
	if active_level != null and active_level.name == "Final":
		return
	if active_level != null and active_level.name == "Shop":
		switch_scene("next_level")
		return
	if end_game_timer != null:
		end_game_timer.reset()
	if inking != null:
		inking.debug_skip_round_evaluation()

func _get_player_packed_scene(player_num: int) -> PackedScene:
	var scene_path := ""
	if character_overrides.has(player_num):
		var override_id := String(character_overrides[player_num]).strip_edges().to_lower()
		if PvPManager != null:
			scene_path = String(PvPManager.CHARACTER_SCENES.get(override_id, ""))
	if scene_path == "" and PvPManager != null and PvPManager.has_method("get_character_scene_path"):
		scene_path = PvPManager.get_character_scene_path(player_num)
	if scene_path != "" and ResourceLoader.exists(scene_path):
		var ps := load(scene_path) as PackedScene
		if ps != null:
			return ps
	return super._get_player_packed_scene(player_num)

func start(player_count: int, joined_players: Array[bool], zoom_matching: bool) -> void:
	_match_finished = false
	var overlay := _ensure_win_overlay()
	if overlay != null and overlay.has_method("hide_win"):
		overlay.call("hide_win")
	if debug_skip_button != null:
		debug_skip_button.disabled = false
	var am_clean := get_node_or_null("/root/AbilityManager")
	for old_p in players:
		if is_instance_valid(old_p):
			if am_clean != null and am_clean.has_method("unregister_player"):
				am_clean.unregister_player(old_p)
			if old_p.get_parent() != null:
				old_p.get_parent().remove_child(old_p)
			old_p.queue_free()
	players.clear()
	CoopInput.ensure_default_assignments()
	super.start(player_count, joined_players, zoom_matching)
	var world_parent := _ensure_arena_world()
	var chosen_level_id := select_next_level_id(forced_level_id)
	if active_level != null:
		_active_level_def = _apply_level_definition(active_level, chosen_level_id)
	else:
		_active_level_def = get_level_definition(chosen_level_id)
	if inking != null:
		inking.configure_level_objects(level_idx)
		if inking.has_method("configure_level_props"):
			inking.configure_level_props(chosen_level_id)

	var active_colliders: Array = _active_level_def.get("colliders", [])
	var round_spawns := _compute_round_spawns(active_level, active_colliders)
	for child in get_children():
		if child is Player:
			var p := child as Player
			p.reparent(world_parent, false)
			players.append(p)
			p.position = _player_spawn_from_dict(round_spawns, p.player_number)
			p.invince_time = 0.5
			p._apply_player_appearance()
			var am := get_node_or_null("/root/AbilityManager")
			if am != null and am.has_method("register_player"):
				am.register_player(p)
	if ball != null:
		ball.position = round_spawns["ball"] as Vector2

func _on_player_ko(_ko_player_num: int, _attacker_num: int) -> void:
	if _switching:
		return
	if end_game_timer != null:
		end_game_timer.reset()
	for p in players:
		if is_instance_valid(p):
			p.set_combat_locked(true)
	for b in get_tree().get_nodes_in_group("Ball"):
		if is_instance_valid(b) and b.has_method("set_state_freezing"):
			b.set_state_freezing()
	if ball != null and ball.has_method("drop_the_ball"):
		ball.drop_the_ball(0.0, -15.75)
	if inking != null:
		# Round winner is decided solely by painted ink coverage even after a KO.
		inking.iterate_pixels(0)

func _on_round_tally_started() -> void:
	for p in players:
		if is_instance_valid(p):
			p.set_combat_locked(true)
			p.velocity = Vector2.ZERO
			p.set_physics_process(true)
	for b in get_tree().get_nodes_in_group("Ball"):
		if is_instance_valid(b) and b.has_method("set_state_freezing"):
			b.set_state_freezing()

func _on_tally_revealed(winner_num: int, _p1_px: int, _p2_px: int) -> void:
	var loser_num := 2 if winner_num == 1 else 1
	for p in players:
		if is_instance_valid(p) and p.player_number == loser_num and p.has_method("start_despawn_drop"):
			p.start_despawn_drop()

func _ensure_win_overlay() -> Control:
	if win_overlay != null and is_instance_valid(win_overlay):
		return win_overlay
	if ui_layer == null:
		ui_layer = get_node_or_null("UILayer") as CanvasLayer
	var existing := get_node_or_null("UILayer/WinOverlay") as Control
	if existing == null and ResourceLoader.exists(WIN_OVERLAY_SCENE_PATH):
		var ps := load(WIN_OVERLAY_SCENE_PATH) as PackedScene
		if ps != null:
			existing = ps.instantiate() as Control
			if existing != null:
				existing.name = "WinOverlay"
				existing.visible = false
				if ui_layer != null:
					ui_layer.add_child(existing)
	if existing != null and not existing.has_method("show_win") and ResourceLoader.exists(WIN_OVERLAY_SCRIPT_PATH):
		existing.set_script(load(WIN_OVERLAY_SCRIPT_PATH))
	win_overlay = existing
	return win_overlay

func _present_match_win_overlay() -> void:
	if _match_finished:
		return
	_match_finished = true
	_switching = false
	if end_game_timer != null:
		end_game_timer.reset()
	if shop_ui != null and shop_ui.has_method("close_shop"):
		shop_ui.close_shop()
	for p in players:
		if is_instance_valid(p):
			p.set_combat_locked(true)
			p.set_freeze(true)
			p.velocity = Vector2.ZERO
	for b in get_tree().get_nodes_in_group("Ball"):
		if is_instance_valid(b):
			if b != ball and b.has_method("despawn"):
				b.despawn()
			elif b.has_method("set_state_freezing"):
				b.set_state_freezing()
	if debug_skip_button != null:
		debug_skip_button.disabled = true
		debug_skip_button.visible = false
	if tally_overlay != null and tally_overlay.has_method("hide_all"):
		tally_overlay.hide_all()
	var winner := PvPManager.get_match_winner() if PvPManager != null else 1
	var overlay := _ensure_win_overlay()
	if overlay != null:
		if ui_layer != null:
			ui_layer.move_child(overlay, ui_layer.get_child_count() - 1)
		if overlay.has_method("show_win"):
			overlay.call("show_win", winner, true)
	SignalBus.match_ended.emit(winner)

func switch_scene(location : String):
	if _switching or _match_finished:
		return
	if PvPManager != null and PvPManager.is_match_over():
		_present_match_win_overlay()
		return
	_switching = true

	var from_shop := (active_level != null and active_level.name == "Shop")
	var pre_match_over := PvPManager != null and PvPManager.is_match_over()
	var shop_pan_flow := (location.to_lower() == "shop" and not pre_match_over) or (from_shop and location == "next_level" and not pre_match_over)

	disable_scene(shop_pan_flow)
	if not shop_pan_flow:
		await done_anim
		if not is_inside_tree():
			_switching = false
			return

	var loaded_scene : Level = null
	var going_to_final := false

	match location:
		"next_level":
			if PvPManager.is_match_over():
				going_to_final = true
				loaded_scene = scenes.get("final").instantiate()
			else:
				loaded_scene = _instantiate_tutorial_level()
		"shop":
			if PvPManager.is_match_over():
				going_to_final = true
				SignalBus.match_ended.emit(PvPManager.get_match_winner())
				loaded_scene = scenes.get("final").instantiate()
			else:
				loaded_scene = scenes.get("shop").instantiate()
		"Level_1":
			loaded_scene = _instantiate_tutorial_level()

	if loaded_scene == null:
		_switching = false
		return

	var entering_shop := (location.to_lower() == "shop" and not going_to_final)
	var next_level_id := ""
	var next_colliders: Array = []
	if not entering_shop and not going_to_final:
		next_level_id = select_next_level_id(forced_level_id)
		_active_level_def = _apply_level_definition(loaded_scene, next_level_id)
		next_colliders = _active_level_def.get("colliders", [])
	else:
		_active_level_def = {}

	var base_player_pos : Vector2 = loaded_scene.player.position if loaded_scene.player != null else Vector2(135.0, 883.0)
	var target_pos : Vector2 = resolve_safe_spawn_pos(base_player_pos, PLAYER_SPAWN_HALF_EXTENTS, next_colliders) if not next_colliders.is_empty() else base_player_pos
	var round_spawns := _compute_round_spawns(loaded_scene, next_colliders)
	var safe_ball_pos : Vector2 = round_spawns["ball"] as Vector2

	var world_parent := _ensure_arena_world()

	if shop_pan_flow:
		if entering_shop:
			var am := get_node_or_null("/root/AbilityManager")
			if am != null and am.has_method("roll_shop_offers"):
				am.roll_shop_offers(PvPManager.round_number, PvPManager.shop_turn)
			if shop_ui != null and shop_ui.has_method("show_preview"):
				shop_ui.show_preview()
			if inking != null:
				await inking.play_train_leave_animation()
				if not is_inside_tree():
					loaded_scene.queue_free()
					_switching = false
					return
				inking.shop()
			if Music != null and Music.has_method("enter_shop"):
				Music.enter_shop(inking.camera_pan_duration_sec if inking != null else 0.8)
			await _pan_views(true)
			if not is_inside_tree():
				loaded_scene.queue_free()
				_switching = false
				return
			_sync_arena_world_offset()

			# Keep upper-level arena sprites anchored in ArenaWorld above the shop view.
			loaded_scene.position = Vector2.ZERO
			arena_root.add_child(loaded_scene)
			if is_instance_valid(active_level):
				active_level.queue_free()
			active_level = loaded_scene
		else:
			loaded_scene.position = Vector2.ZERO
			world_parent.add_child(loaded_scene)
			if is_instance_valid(active_level):
				active_level.queue_free()
			active_level = loaded_scene

			SignalBus.emit_signal("reset")
			if ball != null and loaded_scene.ball != null:
				ball.set_state_freezing()
				ball.position = safe_ball_pos

			for p in players:
				if is_instance_valid(p):
					var p_safe := _player_spawn_from_dict(round_spawns, p.player_number)
					p.reset_for_round()
					p.set_combat_locked(false)
					p.set_freeze(true)
					p.position = p_safe

			if loaded_scene.starting_image != null:
				SignalBus.emit_signal("reset_ink", loaded_scene.starting_image)
			else:
				SignalBus.emit_signal("reset_ink", null)
			if inking != null:
				inking.configure_level_objects(level_idx)
				if inking.has_method("configure_level_props"):
					inking.configure_level_props(next_level_id)
			if Music != null and Music.has_method("exit_shop"):
				Music.exit_shop(inking.camera_pan_duration_sec if inking != null else 0.8)
			await _pan_views(false)
			if not is_inside_tree():
				_switching = false
				return
			_sync_arena_world_offset()
			if inking != null:
				if inking.has_method("start_train_arrive_animation"):
					inking.start_train_arrive_animation()
				else:
					inking.play_train_arrive_animation()

		if not is_inside_tree():
			_switching = false
			return
		start_scene(true)
	else:
		for p in players:
			if is_instance_valid(p):
				var offset_x : float = (p.player_number - 1) * PLAYER_SPAWN_OFFSET_X
				if p.player_number == 1:
					offset_x = 72.0
				else:
					offset_x = 900.0
				var p_dest := target_pos + Vector2(offset_x, 0) if entering_shop else _player_spawn_from_dict(round_spawns, p.player_number)
				p.pos_tween(p_dest, not entering_shop)

		loaded_scene.position = Vector2(ARENA_SIZE.x, 0.0)
		world_parent.add_child(loaded_scene)
		transition_manager.node1 = active_level
		transition_manager.node2 = loaded_scene

		_reset_camera2d()
		if inking != null:
			inking.set_camera_mode("arena")
			if inking.has_method("reset_train_pose"):
				inking.reset_train_pose()
			inking.configure_level_objects(level_idx)
			if not entering_shop and inking.has_method("configure_level_props"):
				inking.configure_level_props("" if going_to_final else next_level_id)

		transition_manager.transition_scenes()
		await transition_manager.transition_finished
		if not is_inside_tree():
			_switching = false
			return

		if is_instance_valid(active_level):
			active_level.queue_free()
		active_level = loaded_scene

		if loaded_scene.starting_image != null:
			SignalBus.emit_signal("reset_ink", loaded_scene.starting_image)
		else:
			SignalBus.emit_signal("reset_ink", null)

		if Music != null:
			if entering_shop and Music.has_method("enter_shop"):
				Music.enter_shop()
			elif not entering_shop and Music.has_method("exit_shop"):
				Music.exit_shop()

		start_scene(false)

	if not entering_shop and ball != null:
		ball.position = safe_ball_pos

	if going_to_final:
		SignalBus.emit_signal("final")

	_switching = false
	if entering_shop and shop_ui != null and shop_ui.has_method("open_shop"):
		shop_ui.open_shop()

func disable_scene(skip_curtain: bool = false):
	if shop_ui != null and shop_ui.has_method("close_shop"):
		shop_ui.close_shop()
	if not skip_curtain and animation_player != null:
		animation_player.play("close")
	for p in players:
		if is_instance_valid(p):
			p.set_combat_locked(false)
			p.set_freeze(true)
	for b in get_tree().get_nodes_in_group("Ball"):
		if is_instance_valid(b):
			if b != ball and b.has_method("despawn"):
				b.despawn()
			elif b.has_method("set_state_freezing"):
				b.set_state_freezing()

func start_scene(skip_curtain: bool = false):
	if not skip_curtain and animation_player != null:
		animation_player.play("open")
	var in_shop := (active_level != null and active_level.name == "Shop")
	for p in players:
		if is_instance_valid(p):
			if not in_shop:
				p.reset_for_round()
			p.set_combat_locked(in_shop)
			p.set_freeze(in_shop)
	if ball != null:
		if in_shop:
			ball.set_state_freezing()
		else:
			ball.set_state_moving()
			ball.velocity = Vector2.ZERO
			ball.speed = 0

func _ensure_level_defs() -> Array[Dictionary]:
	if not _level_defs.is_empty():
		return _level_defs
	if inking != null and inking.has_method("get_level_definitions"):
		var from_ink: Array[Dictionary] = inking.get_level_definitions()
		if not from_ink.is_empty():
			_level_defs = from_ink
			return _level_defs
	if FileAccess.file_exists(LEVELS_MANIFEST_PATH):
		var f := FileAccess.open(LEVELS_MANIFEST_PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				var raw = (parsed as Dictionary).get("levels", [])
				if raw is Array:
					for item in raw:
						if item is Dictionary:
							_level_defs.append(item as Dictionary)
	return _level_defs


func get_available_level_ids() -> Array[String]:
	var ids: Array[String] = []
	for d in _ensure_level_defs():
		var lid := str(d.get("id", ""))
		if lid != "":
			ids.append(lid)
	return ids


func get_level_definition(level_id: String) -> Dictionary:
	for d in _ensure_level_defs():
		if str(d.get("id", "")) == level_id:
			return d
	return {}


func select_next_level_id(explicit_id: String = "") -> String:
	var ids := get_available_level_ids()
	if ids.is_empty():
		current_level_id = ""
		return ""

	var chosen := ""
	if explicit_id != "" and ids.has(explicit_id):
		chosen = explicit_id
	else:
		if _level_bag.is_empty():
			for lid in ids:
				_level_bag.append(lid)
			_level_bag.shuffle()
			if _level_bag.size() > 1 and _level_bag[_level_bag.size() - 1] == current_level_id:
				var swap_idx := randi() % (_level_bag.size() - 1)
				var tmp := _level_bag[_level_bag.size() - 1]
				_level_bag[_level_bag.size() - 1] = _level_bag[swap_idx]
				_level_bag[swap_idx] = tmp
		chosen = str(_level_bag.pop_back())

	current_level_id = chosen
	level_idx = maxi(0, ids.find(chosen))
	return chosen


func _apply_level_definition(level_node: Level, level_id: String) -> Dictionary:
	if level_node == null:
		return {}
	var old_container := level_node.get_node_or_null("PropColliders")
	if old_container != null:
		level_node.remove_child(old_container)
		old_container.queue_free()

	var def := get_level_definition(level_id)
	if def.is_empty():
		return {}

	var container := Node2D.new()
	container.name = "PropColliders"
	level_node.add_child(container)

	var colliders = def.get("colliders", [])
	if colliders is Array:
		for col_var in colliders:
			if not (col_var is Dictionary):
				continue
			var col_dict := col_var as Dictionary
			var obj_name := str(col_dict.get("object", "Prop"))
			var center_arr = col_dict.get("center_px", [0.0, 0.0])
			var size_arr = col_dict.get("size_px", [32.0, 32.0])
			var rot_rad := float(col_dict.get("rotation_rad", 0.0))

			var body := StaticBody2D.new()
			body.name = "PropBody_%s" % obj_name.replace(".", "_")
			body.position = Vector2(float(center_arr[0]), float(center_arr[1]))
			body.rotation = rot_rad
			body.collision_layer = 1
			body.collision_mask = 0
			body.set_meta("prop_object", obj_name)
			body.add_to_group("LevelPropColliders")

			var shape_node := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2(maxf(8.0, float(size_arr[0])), maxf(8.0, float(size_arr[1])))
			shape_node.shape = rect
			body.add_child(shape_node)
			container.add_child(body)

	return def


func _find_overlapping_prop(pos: Vector2, half_extents: Vector2, colliders: Array) -> Dictionary:
	for col_var in colliders:
		if not (col_var is Dictionary):
			continue
		var col_dict := col_var as Dictionary
		var center_arr = col_dict.get("center_px", [0.0, 0.0])
		var size_arr = col_dict.get("size_px", [0.0, 0.0])
		var rot := float(col_dict.get("rotation_rad", 0.0))
		var center := Vector2(float(center_arr[0]), float(center_arr[1]))
		var half_size := Vector2(float(size_arr[0]) * 0.5, float(size_arr[1]) * 0.5)
		var local := (pos - center).rotated(-rot)
		var limit := half_size + half_extents + Vector2(4.0, 4.0)
		if absf(local.x) < limit.x and absf(local.y) < limit.y:
			return col_dict
	return {}


func _compute_round_spawns(level_node: Level, colliders: Array) -> Dictionary:
	var base_p: Vector2 = level_node.player.position if (level_node != null and level_node.player != null) else Vector2(194.0, 675.0)
	var base_b: Vector2 = level_node.ball.position if (level_node != null and level_node.ball != null) else Vector2(540.0, 562.0)

	var left_x := clampf(base_p.x, 96.0, ARENA_SIZE.x * 0.5 - 96.0)
	var right_x := ARENA_SIZE.x - left_x
	var p1_pos := resolve_safe_spawn_pos(Vector2(left_x, base_p.y), PLAYER_SPAWN_HALF_EXTENTS, colliders)
	var p2_pos := resolve_safe_spawn_pos(Vector2(right_x, base_p.y), PLAYER_SPAWN_HALF_EXTENTS, colliders)

	var last_winner := PvPManager.last_round_winner if PvPManager != null else 0
	var ball_desired := Vector2(ARENA_SIZE.x * 0.5, base_b.y)
	if last_winner == 1 or last_winner == 2:
		var loser_num := 2 if last_winner == 1 else 1
		var loser_pos := p1_pos if loser_num == 1 else p2_pos
		var offset_toward_center := 150.0 if loser_num == 1 else -150.0
		var ball_y := clampf(minf(loser_pos.y - 40.0, base_b.y), 140.0, ARENA_SIZE.y - 120.0)
		ball_desired = Vector2(loser_pos.x + offset_toward_center, ball_y)

	var ball_pos := resolve_safe_spawn_pos(ball_desired, BALL_SPAWN_HALF_EXTENTS, colliders)
	return {"p1": p1_pos, "p2": p2_pos, "ball": ball_pos}


func _player_spawn_from_dict(spawns: Dictionary, p_num: int) -> Vector2:
	return spawns.get("p2" if p_num == 2 else "p1", Vector2(194.0, 675.0)) as Vector2


func resolve_safe_spawn_pos(desired_pos: Vector2, half_extents: Vector2, colliders: Array) -> Vector2:
	var candidate := Vector2(
		clampf(desired_pos.x, 48.0, ARENA_SIZE.x - 48.0),
		clampf(desired_pos.y, 90.0, ARENA_SIZE.y - 60.0)
	)
	if colliders.is_empty():
		return candidate

	for _step in range(12):
		var hit := _find_overlapping_prop(candidate, half_extents, colliders)
		if hit.is_empty():
			return candidate
		var aabb = hit.get("aabb_px", null)
		var top_y: float = float(aabb[1]) if (aabb is Array and aabb.size() >= 4) else (float(hit["center_px"][1]) - float(hit["size_px"][1]) * 0.5)
		var next_y := top_y - half_extents.y - 4.0
		if next_y < 85.0:
			break
		candidate.y = next_y

	if _find_overlapping_prop(candidate, half_extents, colliders).is_empty():
		return candidate

	var xs := [candidate.x, 152.0, 224.0, 340.0, 460.0, 540.0, 680.0, 800.0, 882.0, 960.0]
	var ys := [865.0, 790.0, 700.0, 560.0, 430.0, 300.0, 180.0]
	for sy in ys:
		for sx in xs:
			var test := Vector2(sx, sy)
			if _find_overlapping_prop(test, half_extents, colliders).is_empty():
				return test

	return candidate


func _instantiate_tutorial_level() -> Level:
	var tutorial_packed := scenes.get("0", null) as PackedScene
	if tutorial_packed == null and ResourceLoader.exists(TUTORIAL_LEVEL_PATH):
		tutorial_packed = load(TUTORIAL_LEVEL_PATH) as PackedScene
	return tutorial_packed.instantiate() as Level if tutorial_packed != null else null

func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	if anim_name == "close":
		emit_signal("done_anim")
