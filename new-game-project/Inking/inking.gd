extends Control
class_name Inking
# --- Persistent Canvas Data ---

const INK_CANVAS_SIZE := Vector2i(270, 270)
const ARENA_SIZE := Vector2(1080.0, 1080.0)
const INK_SCAN_MARGIN := 14
const INVERT_SWEEP_DURATION_SEC := 3.0
const TALLY_HOLD_AFTER_SWEEP_SEC := 2.0
const DRIP_STEP_INTERVAL_SEC := 0.08
const DRIP_STEPS := 3
const MAX_ACTIVE_DRIPS := 12
const LEVELS_MANIFEST_PATH := "res://OpenGL/subway_levels.json"
const BEHIND_GLASS_NON_PAINTABLE: Array[String] = [
	"Cube.007", "Cube.008", "Cube.009", "Cube.014", "Cube.018", "Cube.021",
	"Cube.029", "Cube.030", "Cube.031", "Cube.032", "Cube.033", "Cube.034",
	"Cube.035", "Cube.039", "Cube.040", "Cube.041", "Cube.042", "Cube.054",
	"Cylinder.003", "Cylinder.004", "Cylinder.005", "Paint_Layer_1", "Paint_Layer_6",
	"Plane.003", "Plane.007", "Plane.008", "Plane.009", "Plane.010", "Plane.011",
	"Plane.014", "Plane.018", "eyegraff", "garagedoor",
]

const P1_INK_COLOR := Color("ee9900")
const P2_INK_COLOR := Color("009384")

const CAM_ARENA_POS := Vector3(7.36, 5.63, 5.25)
const CAM_ARENA_TARGET := Vector3(-8.5, 5.63, 5.25)
const CAM_ARENA_FOV := 61.045

signal camera_pan_finished
signal tally_started(p1_pixels: int, p2_pixels: int, predicted_winner: int)
signal tally_progress(progress: float, p1_pixels: int, p2_pixels: int)
signal tally_revealed(winner_num: int, p1_pixels: int, p2_pixels: int)

@export var shop_pan_down_offset: float = 53.0
@export var camera_pan_duration_sec: float = 4.0
@export var arena_plane_distance: float = 10.0

# @deprecated Legacy Yin-Yang counter HUD nodes removed from Inking.tscn.
var yin_2: ProgressBar = null
var yin_p: Path2D = null
var yang_2: ProgressBar = null
var yang_p: Path2D = null

@onready var texture_rect: TextureRect = $TextureRect
@onready var animation_player: AnimationPlayer = $AnimationPlayer
var tally: Panel = null
var ying_tang_tally: Node2D = null
const TUTORIAL_LEVEL = preload("res://assets/tutorial_level.png")
const MONEY = preload("res://assets/money.png")

var gl_bridge: Node = null
var _use_gl_renderer: bool = false
var _gl_time: float = 0.0
var _cam_pos: Vector3 = CAM_ARENA_POS
var _cam_target: Vector3 = CAM_ARENA_TARGET
var _cam_fov: float = CAM_ARENA_FOV
var _target_cam_pos: Vector3 = CAM_ARENA_POS
var _target_cam_target: Vector3 = CAM_ARENA_TARGET
var _target_cam_fov: float = CAM_ARENA_FOV
var _cam_tween: Tween = null
var _is_camera_panning: bool = false
var _pan_epoch: int = 0

var canvas_image: Image # Fallback 2D canvas when GL bridge is unavailable.
var canvas_texture: ImageTexture
var round_epoch: int = 0
var _train_leave_started_epoch: int = -1
var _circle_cache: Dictionary = {}
var painting_locked: bool = false
var _evaluating: bool = false
var _waiting_for_shop: bool = false
var _ink_owner_grid: PackedByteArray = PackedByteArray()
var _levels_manifest: Dictionary = {}
var _active_level_id: String = ""
var _active_level_idx: int = 0
var _active_drips: Array[Dictionary] = []

@export var spray_speed = 10.0

var spray_spots

func _process(delta: float) -> void:
	if Input.is_key_pressed(KEY_P):
		splat_bug()
	_tick_active_drips(delta)
	if not _is_camera_panning:
		var t := minf(delta * 4.5, 1.0)
		_cam_pos = _cam_pos.lerp(_target_cam_pos, t)
		_cam_target = _cam_target.lerp(_target_cam_target, t)
		_cam_fov = lerpf(_cam_fov, _target_cam_fov, t)
	if _use_gl_renderer and gl_bridge != null:
		_gl_time += delta
		gl_bridge.set_camera(_cam_pos, _cam_target, _cam_fov)
		if Camera != null:
			gl_bridge.set_camera_shake(Camera.offset, Camera.rotation)
		var tex := gl_bridge.render_frame(_gl_time) as ImageTexture
		if texture_rect != null and tex != null and texture_rect.texture != tex:
			texture_rect.texture = tex

#region Setup
func _ready():
	_prewarm_circle_cache()
	_clear_ink_owner_grid()
	_init_gl_bridge()
	if not _use_gl_renderer and texture_rect != null:
		reset(TUTORIAL_LEVEL)
	SignalBus.connect("reset_ink", reset)

func _prewarm_circle_cache() -> void:
	for r in range(1, 21):
		create_circle_image(r)
	create_circle_image(48)

func _exit_tree() -> void:
	if gl_bridge != null and gl_bridge.has_method("shutdown"):
		gl_bridge.shutdown()

func _init_gl_bridge() -> void:
	if not ClassDB.class_exists("GLRenderBridge") or not ClassDB.can_instantiate("GLRenderBridge"):
		return
	var bridge := ClassDB.instantiate("GLRenderBridge") as Node
	if bridge == null:
		return
	bridge.name = "GLRenderBridge"
	add_child(bridge)
	if bridge.init_renderer(int(ARENA_SIZE.x), int(ARENA_SIZE.y)):
		gl_bridge = bridge
		_use_gl_renderer = true
		_setup_gl_level_props()
		if _active_level_id != "":
			configure_level_props(_active_level_id)
		set_camera_mode("arena", true)
		gl_bridge.render_frame(0.0)
		var gl_tex := gl_bridge.get_texture() as ImageTexture
		if texture_rect != null and gl_tex != null:
			texture_rect.texture = gl_tex
			texture_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		push_warning("[Inking] GLRenderBridge init failed; using 2D fallback: " + str(bridge.get_last_error()))
		bridge.queue_free()

func is_gl_active() -> bool:
	return _use_gl_renderer and gl_bridge != null

func get_shop_camera_pos() -> Vector3:
	return CAM_ARENA_POS - Vector3(0.0, shop_pan_down_offset, 0.0)

func get_shop_camera_target() -> Vector3:
	return CAM_ARENA_TARGET - Vector3(0.0, shop_pan_down_offset, 0.0)

## Converts vertical 3D camera panning into matching 2D screen-pixel Y offset for upper-level sprites.
func get_camera_2d_scroll_offset_y() -> float:
	var half_h := maxf(0.1, arena_plane_distance) * tan(deg_to_rad(_cam_fov) * 0.5)
	var px_per_unit := ARENA_SIZE.y / (2.0 * half_h)
	return (_cam_pos.y - CAM_ARENA_POS.y) * px_per_unit

func set_camera_mode(mode: String, immediate: bool = false) -> void:
	if _cam_tween != null and _cam_tween.is_valid():
		_cam_tween.kill()
		_cam_tween = null
	_is_camera_panning = false
	_pan_epoch += 1

	if mode.to_lower() == "shop":
		_target_cam_pos = get_shop_camera_pos()
		_target_cam_target = get_shop_camera_target()
		_target_cam_fov = CAM_ARENA_FOV
	else:
		_target_cam_pos = CAM_ARENA_POS
		_target_cam_target = CAM_ARENA_TARGET
		_target_cam_fov = CAM_ARENA_FOV
		configure_level_objects(_active_level_idx)
	if immediate:
		_cam_pos = _target_cam_pos
		_cam_target = _target_cam_target
		_cam_fov = _target_cam_fov
		if is_gl_active():
			gl_bridge.set_camera(_cam_pos, _cam_target, _cam_fov)

func pan_to_shop(immediate: bool = false) -> void:
	await _pan_camera_to(get_shop_camera_pos(), get_shop_camera_target(), CAM_ARENA_FOV, immediate)

func pan_to_arena(immediate: bool = false) -> void:
	configure_level_objects(_active_level_idx)
	await _pan_camera_to(CAM_ARENA_POS, CAM_ARENA_TARGET, CAM_ARENA_FOV, immediate)

func _pan_camera_to(goal_pos: Vector3, goal_target: Vector3, goal_fov: float, immediate: bool) -> void:
	if _cam_tween != null and _cam_tween.is_valid():
		_cam_tween.kill()
		_cam_tween = null
	_pan_epoch += 1
	var local_epoch := _pan_epoch
	_target_cam_pos = goal_pos
	_target_cam_target = goal_target
	_target_cam_fov = goal_fov

	if immediate or camera_pan_duration_sec <= 0.01 or not is_inside_tree():
		_is_camera_panning = false
		_cam_pos = goal_pos
		_cam_target = goal_target
		_cam_fov = goal_fov
		if is_gl_active():
			gl_bridge.set_camera(_cam_pos, _cam_target, _cam_fov)
		camera_pan_finished.emit()
		return

	_is_camera_panning = true
	_cam_tween = create_tween()
	_cam_tween.set_parallel(true)
	_cam_tween.set_trans(Tween.TRANS_EXPO)
	_cam_tween.set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_property(self, "_cam_pos", goal_pos, camera_pan_duration_sec)
	_cam_tween.tween_property(self, "_cam_target", goal_target, camera_pan_duration_sec)
	_cam_tween.tween_property(self, "_cam_fov", goal_fov, camera_pan_duration_sec)
	await _cam_tween.finished
	if local_epoch == _pan_epoch:
		_is_camera_panning = false
		_cam_tween = null
		camera_pan_finished.emit()

func start_train_leave_animation() -> void:
	if not is_gl_active() or not gl_bridge.has_method("play_scene_animation"):
		return
	if _train_leave_started_epoch == round_epoch:
		return
	_train_leave_started_epoch = round_epoch
	gl_bridge.play_scene_animation("train_leave", false)

func play_train_leave_animation() -> void:
	if not is_gl_active():
		return
	if _train_leave_started_epoch == round_epoch:
		if gl_bridge.has_method("is_scene_animation_playing") and bool(gl_bridge.is_scene_animation_playing()):
			await _wait_for_gl_clip("train_leave")
		return
	_train_leave_started_epoch = round_epoch
	await _play_gl_clip_once("train_leave")

func start_train_arrive_animation() -> void:
	if not is_gl_active():
		return
	if gl_bridge.has_method("play_scene_animation"):
		for clip_name in ["train_enter", "train_arrive"]:
			if gl_bridge.play_scene_animation(clip_name, false):
				return
	if gl_bridge.has_method("reset_scene_pose"):
		gl_bridge.reset_scene_pose()

func play_train_arrive_animation() -> void:
	if not is_gl_active():
		return
	if gl_bridge.has_method("play_scene_animation"):
		for clip_name in ["train_enter", "train_arrive"]:
			if gl_bridge.play_scene_animation(clip_name, false):
				await _wait_for_gl_clip(clip_name)
				return
	if gl_bridge.has_method("reset_scene_pose"):
		gl_bridge.reset_scene_pose()

func reset_train_pose() -> void:
	if is_gl_active() and gl_bridge.has_method("reset_scene_pose"):
		gl_bridge.reset_scene_pose()

func _play_gl_clip_once(clip_name: String) -> void:
	if not is_gl_active() or not gl_bridge.has_method("play_scene_animation"):
		return
	if not gl_bridge.play_scene_animation(clip_name, false):
		return
	await _wait_for_gl_clip(clip_name)

func _wait_for_gl_clip(clip_name: String) -> void:
	if not is_gl_active() or not is_inside_tree():
		return
	var local_epoch := round_epoch
	var max_wait := 8.0
	if gl_bridge.has_method("get_scene_animation_duration"):
		var dur := float(gl_bridge.get_scene_animation_duration(clip_name))
		if dur > 0.0:
			max_wait = clampf(dur + 0.25, 0.1, 15.0)
	var elapsed := 0.0
	while is_inside_tree() and local_epoch == round_epoch and elapsed < max_wait:
		if gl_bridge.has_method("is_scene_animation_playing") and not bool(gl_bridge.is_scene_animation_playing()):
			break
		await get_tree().process_frame
		elapsed += get_process_delta_time()

func configure_level_objects(level_index: int) -> void:
	_active_level_idx = level_index
	if not is_gl_active():
		return
	for door_name in ["leftdoor", "rightdoor", "doorl.002", "doorl.003"]:
		gl_bridge.set_object_visible(door_name, true)


func get_levels_manifest() -> Dictionary:
	if not _levels_manifest.is_empty():
		return _levels_manifest
	if not FileAccess.file_exists(LEVELS_MANIFEST_PATH):
		return {}
	var f := FileAccess.open(LEVELS_MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_levels_manifest = parsed as Dictionary
	return _levels_manifest


func get_level_definitions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var manifest := get_levels_manifest()
	var raw_levels = manifest.get("levels", [])
	if raw_levels is Array:
		for item in raw_levels:
			if item is Dictionary:
				out.append(item as Dictionary)
	return out


func _setup_gl_level_props() -> void:
	if not is_gl_active():
		return
	var manifest := get_levels_manifest()
	if manifest.is_empty():
		return
	var excluded = manifest.get("excluded_objects", [])
	if excluded is Array:
		for obj_name in excluded:
			var s := str(obj_name)
			gl_bridge.set_object_visible(s, false)
			gl_bridge.set_object_paintable(s, false)
	var all_props = manifest.get("all_level_objects", [])
	if all_props is Array:
		for obj_name in all_props:
			var s := str(obj_name)
			gl_bridge.set_object_paintable(s, false)
			if gl_bridge.has_method("set_object_foreground_prop"):
				gl_bridge.set_object_foreground_prop(s, true)
			gl_bridge.set_object_visible(s, false)
	_apply_glass_paint_rules()


func _apply_glass_paint_rules() -> void:
	if not is_gl_active():
		return
	gl_bridge.set_object_paintable("GLASS", true)
	for behind_obj in BEHIND_GLASS_NON_PAINTABLE:
		gl_bridge.set_object_paintable(behind_obj, false)


func configure_level_props(level_id: String) -> void:
	_active_level_id = level_id
	if not is_gl_active():
		return
	var manifest := get_levels_manifest()
	if manifest.is_empty():
		return

	var target_objs: Dictionary = {}
	for lvl_def in get_level_definitions():
		if str(lvl_def.get("id", "")) == level_id:
			var objs = lvl_def.get("objects", [])
			if objs is Array:
				for o in objs:
					target_objs[str(o)] = true
			break

	var excluded = manifest.get("excluded_objects", [])
	if excluded is Array:
		for obj_name in excluded:
			var s := str(obj_name)
			gl_bridge.set_object_visible(s, false)
			gl_bridge.set_object_paintable(s, false)

	var all_props = manifest.get("all_level_objects", [])
	if all_props is Array:
		for obj_name in all_props:
			var s := str(obj_name)
			gl_bridge.set_object_paintable(s, false)
			if gl_bridge.has_method("set_object_foreground_prop"):
				gl_bridge.set_object_foreground_prop(s, true)
			gl_bridge.set_object_visible(s, target_objs.has(s))
	_apply_glass_paint_rules()
#endregion

func _world_to_ink_pos(world_pos: Vector2) -> Vector2:
	var local_pos := get_global_transform().affine_inverse() * world_pos
	var scale_ratio := Vector2(INK_CANVAS_SIZE) / ARENA_SIZE
	return local_pos * scale_ratio

#region --- Shape Generation Utility Functions ---
func create_circle_image(radius: int) -> Image:
	var r := maxi(radius, 1)
	if _circle_cache.has(r):
		return _circle_cache[r]
	var img_size := r * 2
	var center := Vector2(r, r)
	var image := Image.create(img_size, img_size, false, Image.FORMAT_RGBA8)
	for y in range(img_size):
		for x in range(img_size):
			if center.distance_squared_to(Vector2(x, y)) <= r * r:
				image.set_pixel(x, y, Color(1, 1, 1, 1))
			else:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
	_circle_cache[r] = image
	return image

func spawned_spot(velocity: Vector2, world_pos: Vector2, shape: Image, damping_speed: float, color: Color) -> void:
	_run_ink_droplet(velocity, _world_to_ink_pos(world_pos), shape, damping_speed, color, round_epoch)

func _clear_ink_owner_grid() -> void:
	var total := INK_CANVAS_SIZE.x * INK_CANVAS_SIZE.y
	if _ink_owner_grid.size() != total:
		_ink_owner_grid.resize(total)
	_ink_owner_grid.fill(0)

func set_painting_locked(locked: bool) -> void:
	painting_locked = locked

func is_waiting_for_shop() -> bool:
	return _waiting_for_shop

func _mark_ink_grid_circle(ink_pos: Vector2, radius_ink_px: float, owner_num: int) -> void:
	if _ink_owner_grid.is_empty():
		_clear_ink_owner_grid()
	var w := INK_CANVAS_SIZE.x
	var h := INK_CANVAS_SIZE.y
	var r := maxf(1.0, radius_ink_px)
	var r_sq := r * r
	var min_x := clampi(int(floor(ink_pos.x - r)), 0, w - 1)
	var max_x := clampi(int(ceil(ink_pos.x + r)), 0, w - 1)
	var min_y := clampi(int(floor(ink_pos.y - r)), 0, h - 1)
	var max_y := clampi(int(ceil(ink_pos.y + r)), 0, h - 1)
	var val := 1 if owner_num == 1 else 2
	for y in range(min_y, max_y + 1):
		var dy := float(y) - ink_pos.y
		var row_off := y * w
		for x in range(min_x, max_x + 1):
			var dx := float(x) - ink_pos.x
			if dx * dx + dy * dy <= r_sq:
				_ink_owner_grid[row_off + x] = val

func get_ink_owner_at(world_pos: Vector2) -> int:
	if _ink_owner_grid.is_empty():
		return 0
	var ink_pos := _world_to_ink_pos(world_pos)
	var ix := clampi(int(round(ink_pos.x)), 0, INK_CANVAS_SIZE.x - 1)
	var iy := clampi(int(round(ink_pos.y)), 0, INK_CANVAS_SIZE.y - 1)
	return int(_ink_owner_grid[iy * INK_CANVAS_SIZE.x + ix])

func get_ink_owner_counts_around(world_pos: Vector2, radius_px: float = 24.0) -> Dictionary:
	if _ink_owner_grid.is_empty():
		return {"white": 0, "black": 0, "neutral": 0}
	var ink_pos := _world_to_ink_pos(world_pos)
	var scale_px := ARENA_SIZE.x / float(INK_CANVAS_SIZE.x)
	var r := maxf(1.0, radius_px / scale_px)
	var r_sq := r * r
	var w := INK_CANVAS_SIZE.x
	var h := INK_CANVAS_SIZE.y
	var min_x := clampi(int(floor(ink_pos.x - r)), 0, w - 1)
	var max_x := clampi(int(ceil(ink_pos.x + r)), 0, w - 1)
	var min_y := clampi(int(floor(ink_pos.y - r)), 0, h - 1)
	var max_y := clampi(int(ceil(ink_pos.y + r)), 0, h - 1)
	var white_cnt := 0
	var black_cnt := 0
	var neutral_cnt := 0
	for y in range(min_y, max_y + 1):
		var dy := float(y) - ink_pos.y
		var row_off := y * w
		for x in range(min_x, max_x + 1):
			var dx := float(x) - ink_pos.x
			if dx * dx + dy * dy <= r_sq:
				var o := int(_ink_owner_grid[row_off + x])
				if o == 1:
					white_cnt += 1
				elif o == 2:
					black_cnt += 1
				else:
					neutral_cnt += 1
	return {"white": white_cnt, "black": black_cnt, "neutral": neutral_cnt}

func _run_ink_droplet(velocity: Vector2, ink_pos: Vector2, shape: Image, damping_speed: float, color: Color, epoch: int) -> void:
	if painting_locked or epoch != round_epoch or not is_inside_tree():
		return
	if velocity.length_squared() < 0.1:
		return
	ink_pos += velocity
	velocity *= damping_speed
	_stamp_ink_pixel(ink_pos, color, shape)
	await get_tree().physics_frame
	if painting_locked or epoch != round_epoch or not is_inside_tree():
		return
	_run_ink_droplet(velocity, ink_pos, shape, damping_speed, color, epoch)

func splat_player(pos: Vector2, hit_dir: Vector2, ink_color: Color = P2_INK_COLOR):
	if painting_locked:
		return
	var epoch := round_epoch
	var origin := _world_to_ink_pos(pos)
	for i in 4:
		_run_ink_droplet(Vector2.UP.rotated(randf_range(-0.5, 0.5)) * randf_range(1, 40), origin, create_circle_image(int(randf_range(2, 5))), 0.8, ink_color, epoch)
	for i in 2:
		_run_ink_droplet(-hit_dir.rotated(randf_range(-0.3, 0.3)) * randf_range(1, 30), origin, create_circle_image(int(randf_range(2, 4))), 0.4, ink_color, epoch)

func splat_ball(pos: Vector2, hit_dir: Vector2, ink_color: Color = P1_INK_COLOR, radius_scale: float = 1.0):
	if painting_locked:
		return
	var epoch := round_epoch
	var origin := _world_to_ink_pos(pos)
	var min_r := maxi(1, int(round(1.0 * radius_scale)))
	var max_r := maxi(min_r, int(round(3.0 * radius_scale)))
	for i in 6:
		_run_ink_droplet(hit_dir.rotated(randf_range(-0.45, 0.45)) * randf_range(3.0, 10.0), origin, create_circle_image(int(randf_range(min_r, max_r))), randf_range(0.25, 0.45), ink_color, epoch)

func splat_ball_line(pos: Vector2, hit_dir: Vector2, ink_color: Color = P1_INK_COLOR):
	if painting_locked:
		return
	var origin := _world_to_ink_pos(pos)
	for i in 24:
		_stamp_ink_pixel(origin + (hit_dir * i * 5.0), ink_color, create_circle_image(int(randf_range(4, 6))))

func splat_line(start_world: Vector2, end_world: Vector2, width_px: float, ink_color: Color, stamp_start: bool = true) -> void:
	if painting_locked:
		return
	var diff := end_world - start_world
	var dist := diff.length()
	var radius_px := maxf(4.0, width_px * 0.5)
	if dist < 0.001:
		if stamp_start:
			_stamp_circle_arena(start_world, radius_px, ink_color)
		return
	var step := maxf(4.0, radius_px * 0.55)
	var count := maxi(1, int(ceil(dist / step)))
	var first_idx := 0 if stamp_start else 1
	for i in range(first_idx, count + 1):
		var t := float(i) / float(count)
		_stamp_circle_arena(start_world.lerp(end_world, t), radius_px, ink_color)

func splat_acrylic_dollop(world_pos: Vector2, radius_px: float, ink_color: Color) -> void:
	if painting_locked:
		return
	_stamp_circle_arena(world_pos, radius_px, ink_color)
	if _active_drips.size() >= MAX_ACTIVE_DRIPS:
		_active_drips.pop_front()
	_active_drips.append({
		"pos": world_pos,
		"radius": radius_px,
		"color": ink_color,
		"step": 0,
		"timer": DRIP_STEP_INTERVAL_SEC,
		"epoch": round_epoch,
	})


func _tick_active_drips(delta: float) -> void:
	if _active_drips.is_empty() or painting_locked:
		return
	for i in range(_active_drips.size() - 1, -1, -1):
		var drip := _active_drips[i]
		if int(drip.get("epoch", -1)) != round_epoch:
			_active_drips.remove_at(i)
			continue
		var timer := float(drip.get("timer", 0.0)) - delta
		drip["timer"] = timer
		while float(drip["timer"]) <= 0.0:
			drip["timer"] = float(drip["timer"]) + DRIP_STEP_INTERVAL_SEC
			var next_step := int(drip.get("step", 0)) + 1
			drip["step"] = next_step
			var next_pos := (drip.get("pos", Vector2.ZERO) as Vector2) + Vector2(0.0, randf_range(12.0, 18.0))
			drip["pos"] = next_pos
			var base_r := float(drip.get("radius", 16.0))
			var drip_r := maxf(3.5, base_r * (0.62 - 0.14 * float(next_step)))
			_stamp_circle_arena(next_pos, drip_r, drip.get("color", P1_INK_COLOR) as Color)
			if next_step >= DRIP_STEPS:
				_active_drips.remove_at(i)
				break

func splat_ko(world_pos: Vector2, burst_dir: Vector2, ink_color: Color) -> void:
	var was_locked := painting_locked
	painting_locked = false
	_stamp_circle_arena(world_pos, 96.0, ink_color)
	var origin := _world_to_ink_pos(world_pos)
	for i in 18:
		var ang := (float(i) / 18.0) * TAU + randf_range(-0.18, 0.18)
		var dir := Vector2.RIGHT.rotated(ang)
		if burst_dir.length_squared() > 0.001:
			dir = (dir * 0.7 + burst_dir.normalized() * 0.3).normalized()
		_stamp_ink_pixel(origin + dir * randf_range(6.0, 26.0), ink_color, create_circle_image(int(randf_range(5, 10))))
	painting_locked = was_locked
#endregion

func splat_bug():
	if painting_locked:
		return
	for i in 20:
		var circle = create_circle_image(int(randf_range(1, 8)))
		_stamp_ink_pixel(Vector2(randf_range(0, INK_CANVAS_SIZE.x), randf_range(0, INK_CANVAS_SIZE.y)), P1_INK_COLOR, circle)

static func _is_p1_ink_color(paint_color: Color) -> bool:
	# Both P1 (#EE9900, r=0.933) and legacy white have high red; P2 (#009384, r=0.0) and black have near-zero red.
	return paint_color.r > 0.45

static func _get_team_ink_color(owner_num: int) -> Color:
	return P1_INK_COLOR if owner_num == 1 else P2_INK_COLOR

#region --- Main Reusable Stamping Function ---
func stamp_image(world_pos: Vector2, paint_color: Color, stamp_image_data: Image):
	if painting_locked:
		return
	_stamp_ink_pixel(_world_to_ink_pos(world_pos), paint_color, stamp_image_data)

func _stamp_circle_arena(world_pos: Vector2, radius_px: float, paint_color: Color) -> void:
	if painting_locked:
		return
	var ink_pos := _world_to_ink_pos(world_pos)
	var scale_px := ARENA_SIZE / Vector2(INK_CANVAS_SIZE)
	var grid_r := maxf(1.0, radius_px / scale_px.x)
	var is_p1 := _is_p1_ink_color(paint_color)
	_mark_ink_grid_circle(ink_pos, grid_r, 1 if is_p1 else 2)
	if _use_gl_renderer and gl_bridge != null:
		gl_bridge.splat_ink(ink_pos * scale_px, radius_px, is_p1)
		return
	if canvas_image == null:
		return
	var w := canvas_image.get_width()
	var h := canvas_image.get_height()
	var r_sq := grid_r * grid_r
	var min_x := clampi(int(floor(ink_pos.x - grid_r)), 0, w - 1)
	var max_x := clampi(int(ceil(ink_pos.x + grid_r)), 0, w - 1)
	var min_y := clampi(int(floor(ink_pos.y - grid_r)), 0, h - 1)
	var max_y := clampi(int(ceil(ink_pos.y + grid_r)), 0, h - 1)
	var draw_col := _get_team_ink_color(1 if is_p1 else 2)
	for y in range(min_y, max_y + 1):
		var dy := float(y) - ink_pos.y
		for x in range(min_x, max_x + 1):
			var dx := float(x) - ink_pos.x
			if dx * dx + dy * dy <= r_sq:
				canvas_image.set_pixel(x, y, draw_col)
	if canvas_texture != null:
		canvas_texture.update(canvas_image)

func _stamp_ink_pixel(ink_pos: Vector2, paint_color: Color, stamp_image_data: Image):
	if painting_locked:
		return
	var base_r := float(stamp_image_data.get_width()) * 0.5 if stamp_image_data != null else 4.0
	var owner_num := 1 if _is_p1_ink_color(paint_color) else 2
	_mark_ink_grid_circle(ink_pos, maxf(1.0, base_r), owner_num)
	if _use_gl_renderer and gl_bridge != null:
		var scale_px := ARENA_SIZE / Vector2(INK_CANVAS_SIZE)
		var arena_px := ink_pos * scale_px
		var radius_px := maxf(base_r * scale_px.x, 4.0)
		gl_bridge.splat_ink(arena_px, radius_px, owner_num == 1)
		return
	if canvas_image == null or stamp_image_data == null:
		return
	var stamp_size = stamp_image_data.get_size()
	var team_col := _get_team_ink_color(owner_num)
	var tinted_stamp_image = stamp_image_data.duplicate()
	for y in range(stamp_size.y):
		for x in range(stamp_size.x):
			var pixel_color = tinted_stamp_image.get_pixel(x, y)
			if pixel_color.a > 0.05:
				tinted_stamp_image.set_pixel(x, y, Color(team_col.r, team_col.g, team_col.b, pixel_color.a))
	var draw_pos = Vector2i(ink_pos - Vector2(stamp_size) / 2.0)
	canvas_image.blend_rect(
		tinted_stamp_image,
		Rect2i(Vector2i.ZERO, stamp_size),
		draw_pos
	)
	canvas_texture.update(canvas_image)
#endregion

func _finish_round_evaluation(p1_pixels: int, p2_pixels: int, forced_winner_num: int = 0, _eval_epoch: int = -1, _skip_wait: bool = false) -> void:
	PvPManager.record_round_result(p1_pixels, p2_pixels, forced_winner_num)
	SignalBus.emit_signal("round_ended", PvPManager.last_round_winner)
	_waiting_for_shop = false
	_evaluating = false
	SignalBus.emit_signal("switch_scene", "shop")

static func _classify_fallback_pixel(pixel: Color) -> int:
	if pixel.a <= 0.1:
		return 0
	if (pixel.r > 0.45 and pixel.g > 0.35 and pixel.b < 0.25) or pixel.v > 0.9:
		return 1
	if pixel.b > 0.30 and pixel.g > 0.30 and pixel.r < 0.25:
		return 2
	return 0

func _count_fallback_canvas_pixels() -> Vector2i:
	if canvas_image == null:
		return Vector2i.ZERO
	var p1_pixels := 0
	var p2_pixels := 0
	var max_y := maxi(canvas_image.get_height() - INK_SCAN_MARGIN, INK_SCAN_MARGIN)
	var max_x := maxi(canvas_image.get_width() - INK_SCAN_MARGIN, INK_SCAN_MARGIN)
	for y in range(INK_SCAN_MARGIN, max_y):
		for x in range(INK_SCAN_MARGIN, max_x):
			var owner := _classify_fallback_pixel(canvas_image.get_pixel(x, y))
			if owner == 1:
				p1_pixels += 1
			elif owner == 2:
				p2_pixels += 1
	if p1_pixels == 0 and p2_pixels == 0 and not _ink_owner_grid.is_empty():
		for o in _ink_owner_grid:
			if o == 1:
				p1_pixels += 1
			elif o == 2:
				p2_pixels += 1
	return Vector2i(p1_pixels, p2_pixels)

func _apply_fallback_invert_rows(base_image: Image, prev_row_limit: int, next_row_limit: int) -> void:
	if canvas_image == null or base_image == null or canvas_texture == null:
		return
	var w := mini(canvas_image.get_width(), base_image.get_width())
	var h := mini(canvas_image.get_height(), base_image.get_height())
	var y_start := clampi(prev_row_limit, 0, h)
	var y_end := clampi(next_row_limit, 0, h)
	if y_end <= y_start:
		return
	for y in range(y_start, y_end):
		for x in range(w):
			var owner := _classify_fallback_pixel(base_image.get_pixel(x, y))
			if owner == 1:
				canvas_image.set_pixel(x, y, P2_INK_COLOR)
			elif owner == 2:
				canvas_image.set_pixel(x, y, P1_INK_COLOR)
	canvas_texture.update(canvas_image)

## Counts current P1 (#EE9900) / P2 (#009384) ink pixels from GL ScoreFBO (or 2D fallback canvas).
func _read_ink_pixel_counts() -> Vector2i:
	if _use_gl_renderer and gl_bridge != null:
		gl_bridge.set_invert_sweep(0.0)
		gl_bridge.render_frame(_gl_time)
		var counts: Dictionary = gl_bridge.get_ink_counts()
		return Vector2i(int(counts.get("white", 0)), int(counts.get("black", 0)))
	return _count_fallback_canvas_pixels()

func debug_skip_round_evaluation(forced_winner_num: int = 0) -> void:
	if _waiting_for_shop:
		round_epoch += 1
		_waiting_for_shop = false
		_evaluating = false
		SignalBus.emit_signal("switch_scene", "shop")
		return
	round_epoch += 1
	_evaluating = true
	painting_locked = true
	var counts := _read_ink_pixel_counts()
	var winner_preview := forced_winner_num if (forced_winner_num == 1 or forced_winner_num == 2) else (1 if counts.x >= counts.y else 2)
	SignalBus.emit_signal("round_end_tally_started")
	tally_started.emit(counts.x, counts.y, winner_preview)
	if _use_gl_renderer and gl_bridge != null:
		gl_bridge.set_invert_sweep(1.0)
	_finish_round_evaluation(counts.x, counts.y, forced_winner_num, round_epoch, true)

## Runs the round-end top-to-bottom ink invert sweep, pie tally, and winner reveal.
func iterate_pixels(forced_winner_num: int = 0):
	if _evaluating:
		return
	_evaluating = true
	painting_locked = true
	var eval_epoch := round_epoch
	var counts := _read_ink_pixel_counts()
	var p1_px := counts.x
	var p2_px := counts.y
	var predicted_winner := forced_winner_num if (forced_winner_num == 1 or forced_winner_num == 2) else (1 if p1_px >= p2_px else 2)

	SignalBus.emit_signal("round_end_tally_started")
	tally_started.emit(p1_px, p2_px, predicted_winner)
	start_train_leave_animation()

	var fallback_base: Image = canvas_image.duplicate() if (not _use_gl_renderer and canvas_image != null) else null
	var prev_rows := 0
	var sweep_elapsed := 0.0
	while sweep_elapsed < INVERT_SWEEP_DURATION_SEC:
		if not is_inside_tree() or eval_epoch != round_epoch:
			return
		await get_tree().process_frame
		if not is_inside_tree() or eval_epoch != round_epoch:
			return
		sweep_elapsed += get_process_delta_time()
		var progress := clampf(sweep_elapsed / INVERT_SWEEP_DURATION_SEC, 0.0, 1.0)
		if _use_gl_renderer and gl_bridge != null:
			gl_bridge.set_invert_sweep(progress)
		elif fallback_base != null:
			var next_rows := int(round(progress * float(canvas_image.get_height())))
			_apply_fallback_invert_rows(fallback_base, prev_rows, next_rows)
			prev_rows = next_rows
		tally_progress.emit(progress, p1_px, p2_px)

	if _use_gl_renderer and gl_bridge != null:
		gl_bridge.set_invert_sweep(1.0)
	elif fallback_base != null:
		_apply_fallback_invert_rows(fallback_base, prev_rows, canvas_image.get_height())

	PvPManager.record_round_result(p1_px, p2_px, forced_winner_num)
	var final_winner: int = PvPManager.last_round_winner
	SignalBus.emit_signal("round_ended", final_winner)
	tally_revealed.emit(final_winner, p1_px, p2_px)

	var hold_elapsed := 0.0
	while hold_elapsed < TALLY_HOLD_AFTER_SWEEP_SEC:
		if not is_inside_tree() or eval_epoch != round_epoch:
			return
		await get_tree().process_frame
		if not is_inside_tree() or eval_epoch != round_epoch:
			return
		hold_elapsed += get_process_delta_time()

	_waiting_for_shop = false
	_evaluating = false
	SignalBus.emit_signal("switch_scene", "shop")

func close():
	animation_player.play("close")

func open():
	animation_player.play("open")

func reset(image : Image = null):
	round_epoch += 1
	_train_leave_started_epoch = -1
	_active_drips.clear()
	_evaluating = false
	_waiting_for_shop = false
	painting_locked = false
	_clear_ink_owner_grid()
	if _use_gl_renderer and gl_bridge != null:
		gl_bridge.set_invert_sweep(0.0)
		gl_bridge.reset_ink()
		var gl_tex := gl_bridge.get_texture() as ImageTexture
		if texture_rect != null and gl_tex != null:
			texture_rect.texture = gl_tex
			texture_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return

	if image == null:
		canvas_image = Image.create(INK_CANVAS_SIZE.x, INK_CANVAS_SIZE.y, false, Image.FORMAT_RGBA8)
		canvas_image.fill(Color.BLACK)
	else:
		canvas_image = image.duplicate()
		if canvas_image.get_size() != INK_CANVAS_SIZE:
			canvas_image.resize(INK_CANVAS_SIZE.x, INK_CANVAS_SIZE.y, Image.INTERPOLATE_NEAREST)
	canvas_texture = ImageTexture.create_from_image(canvas_image)
	if texture_rect != null:
		texture_rect.texture = canvas_texture
		texture_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func shop():
	round_epoch += 1
	_train_leave_started_epoch = -1
	_active_drips.clear()
	_evaluating = false
	_waiting_for_shop = false
	painting_locked = true
	if _use_gl_renderer and gl_bridge != null:
		gl_bridge.set_invert_sweep(0.0)
		return
	var shop_epoch := round_epoch
	var shop_img := MONEY.duplicate()
	if shop_img.get_size() != INK_CANVAS_SIZE:
		shop_img.resize(INK_CANVAS_SIZE.x, INK_CANVAS_SIZE.y, Image.INTERPOLATE_NEAREST)
	for y in range(INK_CANVAS_SIZE.y):
		for x in range(INK_CANVAS_SIZE.x):
			canvas_image.set_pixel(x, y, shop_img.get_pixel(x, y))
		if y % 10 == 0:
			canvas_texture.update(canvas_image)
			await get_tree().physics_frame
			if shop_epoch != round_epoch or not is_inside_tree():
				return
	canvas_texture.update(canvas_image)

func _on_end_game_timer_timeout() -> void:
	iterate_pixels()
