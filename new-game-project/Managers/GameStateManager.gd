class_name GameStateManager extends Game2D

const ARENA_SIZE := Vector2(1080.0, 1080.0)
const PLAYER_SPAWN_OFFSET_X := 72.0
const TUTORIAL_LEVEL_PATH := "res://Levels/Level Scenes/Tutorial.tscn"

# @deprecated Multi-level progression is deprecated; only Tutorial is active for now.
var level_idx : int = 0
# @deprecated Multi-level round duration table kept inert while using Tutorial only.
var level_dif_time = [50, 40, 30, 20, 20]
@export var scenes : Dictionary[String, PackedScene]

# @deprecated Multi-level roguelike pool disabled; use Tutorial level only.
@export var rouge_like_levels : Array[PackedScene] = []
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
@onready var shop_ui: Control = get_node_or_null("UILayer/ShopUI")

signal done_anim

var _switching : bool = false
var arena_world: Node2D = null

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

func _ready() -> void:
	var world_parent := _ensure_arena_world()
	if is_instance_valid(ball) and ball.get_parent() != world_parent:
		ball.reparent(world_parent, false)
	if is_instance_valid(active_level) and active_level.name != "Shop" and active_level.get_parent() != world_parent:
		active_level.reparent(world_parent, false)
	SignalBus.connect("switch_scene", switch_scene)
	SignalBus.connect("player_ko", _on_player_ko)
	if debug_skip_button != null:
		debug_skip_button.visible = Director != null and Director.debug_mode
		debug_skip_button.pressed.connect(debug_skip_phase)
	# Standalone fallback when launching game_state_manager.tscn directly (debug).
	if players.is_empty() and PLAYER_SCENE != "" and get_parent() == get_tree().root:
		CoopInput.ensure_default_assignments()
		var default_joined: Array[bool] = [true, true, false, false]
		start(2, default_joined, false)

func _process(_delta: float) -> void:
	_sync_arena_world_offset()
	var allow_debug := Director != null and Director.debug_mode
	if debug_skip_button != null and debug_skip_button.visible != allow_debug:
		debug_skip_button.visible = allow_debug
	if allow_debug and InputMap.has_action("debug_skip") and Input.is_action_just_pressed("debug_skip"):
		debug_skip_phase()

func debug_skip_phase() -> void:
	if _switching or (Director != null and not Director.debug_mode):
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

func start(player_count: int, joined_players: Array[bool], zoom_matching: bool) -> void:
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
	var spawn_pos : Vector2 = active_level.player.position if (active_level != null and active_level.player != null) else Vector2(216.0, 304.0)
	for child in get_children():
		if child is Player:
			var p := child as Player
			p.reparent(world_parent, false)
			players.append(p)
			var offset_x : float = (p.player_number - 1) * PLAYER_SPAWN_OFFSET_X
			p.position = spawn_pos + Vector2(offset_x, 0)
			p.invince_time = 0.5
			p._apply_player_appearance()
			var am := get_node_or_null("/root/AbilityManager")
			if am != null and am.has_method("register_player"):
				am.register_player(p)
	if active_level != null and active_level.ball != null and ball != null:
		ball.position = active_level.ball.position

func _on_player_ko(ko_player_num: int, attacker_num: int) -> void:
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
	var winner_num := attacker_num if ((attacker_num == 1 or attacker_num == 2) and attacker_num != ko_player_num) else (2 if ko_player_num == 1 else 1)
	if inking != null:
		inking.iterate_pixels(winner_num)

func switch_scene(location : String):
	if _switching:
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
				Music.transition_to_open_your_mind()
		"shop":
			if PvPManager.is_match_over():
				going_to_final = true
				SignalBus.match_ended.emit(PvPManager.get_match_winner())
				loaded_scene = scenes.get("final").instantiate()
			else:
				loaded_scene = scenes.get("shop").instantiate()
		"Level_1":
			# @deprecated Legacy multi-level trigger kept compatible; routes to Tutorial.
			loaded_scene = _instantiate_tutorial_level()

	if loaded_scene == null:
		_switching = false
		return

	var entering_shop := (location.to_lower() == "shop" and not going_to_final)
	var target_pos : Vector2 = loaded_scene.player.position if loaded_scene.player != null else Vector2(135.0, 883.0)

	var world_parent := _ensure_arena_world()

	if shop_pan_flow:
		if entering_shop:
			if inking != null:
				await inking.play_train_leave_animation()
				if not is_inside_tree():
					loaded_scene.queue_free()
					_switching = false
					return
				inking.shop()
				await inking.pan_to_shop()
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

			if ball != null and loaded_scene.ball != null:
				ball.set_state_freezing()
				ball.position = loaded_scene.ball.position

			for p in players:
				if is_instance_valid(p):
					var offset_x : float = (p.player_number - 1) * PLAYER_SPAWN_OFFSET_X
					p.reset_for_round()
					p.set_combat_locked(false)
					p.set_freeze(true)
					p.position = target_pos + Vector2(offset_x, 0)

			if loaded_scene.starting_image != null:
				SignalBus.emit_signal("reset_ink", loaded_scene.starting_image)
			else:
				SignalBus.emit_signal("reset_ink", null)
			if inking != null:
				inking.configure_level_objects(level_idx)
				await inking.pan_to_arena()
				if not is_inside_tree():
					_switching = false
					return
				_sync_arena_world_offset()
				await inking.play_train_arrive_animation()

		if not is_inside_tree():
			_switching = false
			return
		start_scene(true)
	else:
		for p in players:
			if is_instance_valid(p):
				var offset_x : float = (p.player_number - 1) * PLAYER_SPAWN_OFFSET_X
				p.pos_tween(target_pos + Vector2(offset_x, 0), not entering_shop)

		loaded_scene.position = Vector2(ARENA_SIZE.x, 0.0)
		world_parent.add_child(loaded_scene)
		transition_manager.node1 = active_level
		transition_manager.node2 = loaded_scene

		if inking != null:
			inking.set_camera_mode("arena")
			inking.configure_level_objects(level_idx)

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

		start_scene(false)

	if not entering_shop and ball != null:
		if loaded_scene.ball != null:
			ball.position = loaded_scene.ball.position
		else:
			ball.position = Vector2(-200, -200)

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

func _instantiate_tutorial_level() -> Level:
	var tutorial_packed := scenes.get("0", null) as PackedScene
	if tutorial_packed == null and ResourceLoader.exists(TUTORIAL_LEVEL_PATH):
		tutorial_packed = load(TUTORIAL_LEVEL_PATH) as PackedScene
	return tutorial_packed.instantiate() as Level if tutorial_packed != null else null

func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	if anim_name == "close":
		emit_signal("done_anim")
