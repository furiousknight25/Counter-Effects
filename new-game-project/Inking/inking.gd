extends Control
class_name Inking
# --- Persistent Canvas Data ---

const INK_CANVAS_SIZE := Vector2i(270, 270)
const ARENA_SIZE := Vector2(1080.0, 1080.0)
const INK_SCAN_MARGIN := 14
const INVERT_SWEEP_DURATION_SEC := 3.0
const SHOP_TRANSITION_DELAY_SEC := 4.0

const CAM_ARENA_POS := Vector3(5.2, 0.10, 0.06)
const CAM_ARENA_TARGET := Vector3(-8.5, 0.10, 0.06)
const CAM_ARENA_FOV := 32.0
const CAM_SHOP_POS := Vector3(-7.7, -1.55, -2.0)
const CAM_SHOP_TARGET := Vector3(-9.8, -1.55, -2.0)
const CAM_SHOP_FOV := 64.0

@onready var yin_2: ProgressBar = $Node2D/Tally/Yin2
@onready var yin_p: Path2D = $Node2D/Tally/Yin2/Yin
@onready var yang_2: ProgressBar = $Node2D/Tally/Yang2
@onready var yang_p: Path2D = $Node2D/Tally/Yang2/Yang

@onready var texture_rect: TextureRect = $TextureRect
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var tally: Panel = $Node2D/Tally
@onready var ying_tang_tally: Node2D = $Node2D/Tally/YingTangTally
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

var canvas_image: Image # Fallback 2D canvas when GL bridge is unavailable.
var canvas_texture: ImageTexture
var round_epoch: int = 0
var _circle_cache: Dictionary = {}
var painting_locked: bool = false
var _evaluating: bool = false
var _waiting_for_shop: bool = false
var _ink_owner_grid: PackedByteArray = PackedByteArray()

@export var spray_speed = 10.0

var spray_spots

func _process(delta: float) -> void:
	if Input.is_key_pressed(KEY_P):
		splat_bug()
	if _use_gl_renderer and gl_bridge != null:
		_gl_time += delta
		var t := minf(delta * 4.5, 1.0)
		_cam_pos = _cam_pos.lerp(_target_cam_pos, t)
		_cam_target = _cam_target.lerp(_target_cam_target, t)
		_cam_fov = lerpf(_cam_fov, _target_cam_fov, t)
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

func set_camera_mode(mode: String, immediate: bool = false) -> void:
	if mode.to_lower() == "shop":
		_target_cam_pos = CAM_SHOP_POS
		_target_cam_target = CAM_SHOP_TARGET
		_target_cam_fov = CAM_SHOP_FOV
		if is_gl_active():
			gl_bridge.set_object_visible("doorl", false)
			gl_bridge.set_object_visible("doorl.001", false)
	else:
		_target_cam_pos = CAM_ARENA_POS
		_target_cam_target = CAM_ARENA_TARGET
		_target_cam_fov = CAM_ARENA_FOV
		if is_gl_active():
			for door_name in ["doorl", "doorl.001", "doorl.002", "doorl.003"]:
				gl_bridge.set_object_visible(door_name, true)
	if immediate:
		_cam_pos = _target_cam_pos
		_cam_target = _target_cam_target
		_cam_fov = _target_cam_fov

func configure_level_objects(level_index: int) -> void:
	if not is_gl_active():
		return
	var alt := (level_index % 2) == 1
	gl_bridge.set_object_visible("doorl", not alt)
	gl_bridge.set_object_visible("doorl.001", not alt)
	gl_bridge.set_object_visible("doorl.002", alt)
	gl_bridge.set_object_visible("doorl.003", alt)

func upsert_gl_enemy(id: int, archetype_id: String, world_pos: Vector2, rot_euler: Vector3, hurt_flash: float, scale_3d: float) -> void:
	if not is_gl_active():
		return
	var arena_px := get_global_transform().affine_inverse() * world_pos
	gl_bridge.upsert_enemy(id, archetype_id, arena_px, rot_euler, hurt_flash, scale_3d)

func remove_gl_enemy(id: int) -> void:
	if is_gl_active():
		gl_bridge.remove_enemy(id)

func clear_gl_enemies() -> void:
	if is_gl_active():
		gl_bridge.clear_enemies()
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

func splat_player(pos: Vector2, hit_dir: Vector2, ink_color: Color = Color.BLACK):
	if painting_locked:
		return
	var epoch := round_epoch
	var origin := _world_to_ink_pos(pos)
	for i in 12:
		_run_ink_droplet(Vector2.UP.rotated(randf_range(-0.5, 0.5)) * randf_range(1, 40), origin, create_circle_image(int(randf_range(2, 5))), 0.8, ink_color, epoch)
	for i in 6:
		_run_ink_droplet(-hit_dir.rotated(randf_range(-0.3, 0.3)) * randf_range(1, 30), origin, create_circle_image(int(randf_range(2, 4))), 0.4, ink_color, epoch)

func splat_ball(pos: Vector2, hit_dir: Vector2, ink_color: Color = Color.WHITE, radius_scale: float = 1.0):
	if painting_locked:
		return
	var epoch := round_epoch
	var origin := _world_to_ink_pos(pos)
	var min_r := maxi(1, int(round(1.0 * radius_scale)))
	var max_r := maxi(min_r, int(round(8.0 * radius_scale)))
	for i in 20:
		_run_ink_droplet(hit_dir.rotated(randf_range(-0.5, 0.5)) * randf_range(1, 35), origin, create_circle_image(int(randf_range(min_r, max_r))), randf_range(0.2, 0.6), ink_color, epoch)

func splat_ball_line(pos: Vector2, hit_dir: Vector2, ink_color: Color = Color.WHITE):
	if painting_locked:
		return
	var origin := _world_to_ink_pos(pos)
	for i in 24:
		_stamp_ink_pixel(origin + (hit_dir * i * 5.0), ink_color, create_circle_image(int(randf_range(4, 6))))

func splat_line(start_world: Vector2, end_world: Vector2, width_px: float, ink_color: Color) -> void:
	if painting_locked:
		return
	var diff := end_world - start_world
	var dist := diff.length()
	var radius_px := maxf(4.0, width_px * 0.5)
	if dist < 0.001:
		_stamp_circle_arena(start_world, radius_px, ink_color)
		return
	var step := maxf(10.0, radius_px * 0.55)
	var count := maxi(1, int(ceil(dist / step)))
	for i in range(count + 1):
		var t := float(i) / float(count)
		_stamp_circle_arena(start_world.lerp(end_world, t), radius_px, ink_color)

func splat_acrylic_dollop(world_pos: Vector2, radius_px: float, ink_color: Color) -> void:
	if painting_locked:
		return
	_stamp_circle_arena(world_pos, radius_px, ink_color)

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
		_stamp_ink_pixel(Vector2(randf_range(0, INK_CANVAS_SIZE.x), randf_range(0, INK_CANVAS_SIZE.y)), Color.WHITE, circle)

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
	var is_white := paint_color.r > 0.5
	_mark_ink_grid_circle(ink_pos, grid_r, 1 if is_white else 2)
	if _use_gl_renderer and gl_bridge != null:
		gl_bridge.splat_ink(ink_pos * scale_px, radius_px, is_white)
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
	var draw_col := Color(1, 1, 1, 1) if is_white else Color(0, 0, 0, 1)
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
	var owner_num := 1 if paint_color.r > 0.5 else 2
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
	var tinted_stamp_image = stamp_image_data.duplicate()
	for y in range(stamp_size.y):
		for x in range(stamp_size.x):
			var pixel_color = tinted_stamp_image.get_pixel(x, y)
			if pixel_color.a > 0.05:
				tinted_stamp_image.set_pixel(x, y, Color(paint_color.r, paint_color.g, paint_color.b, pixel_color.a))
	var draw_pos = Vector2i(ink_pos - Vector2(stamp_size) / 2.0)
	canvas_image.blend_rect(
		tinted_stamp_image,
		Rect2i(Vector2i.ZERO, stamp_size),
		draw_pos
	)
	canvas_texture.update(canvas_image)
#endregion

func _finish_round_evaluation(white_pixels: int, black_pixels: int, forced_winner_num: int = 0, eval_epoch: int = -1, skip_wait: bool = false) -> void:
	if eval_epoch < 0:
		eval_epoch = round_epoch
	if Music != null:
		Music.mute_perc_and_chop()
	PvPManager.record_round_result(white_pixels, black_pixels, forced_winner_num)
	$Win.play()
	SignalBus.emit_signal("round_ended", PvPManager.last_round_winner)
	ying_tang_tally.trans_out(PvPManager.last_round_winner == 2)
	if not skip_wait and is_inside_tree():
		_waiting_for_shop = true
		await get_tree().create_timer(SHOP_TRANSITION_DELAY_SEC).timeout
		_waiting_for_shop = false
		if eval_epoch != round_epoch or not is_inside_tree():
			return
	_evaluating = false
	SignalBus.emit_signal("switch_scene", "shop")

func _count_fallback_canvas_pixels() -> Vector2i:
	if canvas_image == null:
		return Vector2i.ZERO
	var black_pixels := 0
	var white_pixels := 0
	var max_y := maxi(canvas_image.get_height() - INK_SCAN_MARGIN, INK_SCAN_MARGIN)
	var max_x := maxi(canvas_image.get_width() - INK_SCAN_MARGIN, INK_SCAN_MARGIN)
	for y in range(INK_SCAN_MARGIN, max_y):
		for x in range(INK_SCAN_MARGIN, max_x):
			var brightness := canvas_image.get_pixel(x, y).v
			if brightness < 0.1:
				black_pixels += 1
			elif brightness > 0.9:
				white_pixels += 1
	return Vector2i(white_pixels, black_pixels)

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
	var total_white := 0
	var total_black := 0
	if _use_gl_renderer and gl_bridge != null:
		gl_bridge.set_invert_sweep(1.0)
		gl_bridge.render_frame(_gl_time)
		var counts: Dictionary = gl_bridge.get_ink_counts()
		total_white = int(counts.get("white", 0))
		total_black = int(counts.get("black", 0))
	else:
		var bw := _count_fallback_canvas_pixels()
		total_white = bw.x
		total_black = bw.y
	if tally != null:
		tally.set_bw(total_black, total_white)
	_finish_round_evaluation(total_white, total_black, forced_winner_num, round_epoch, true)

func iterate_pixels(forced_winner_num: int = 0):
	if _evaluating:
		return
	_evaluating = true
	painting_locked = true
	var eval_epoch := round_epoch
	SignalBus.emit_signal("round_end_tally_started")
	ying_tang_tally.trans_in()
	if forced_winner_num == 0 and Music != null and Music.current_song != null and Music.current_song.master_track != null and Music.current_song.master_track.playing:
		await Music.current_bar
	if eval_epoch != round_epoch or not is_inside_tree():
		_evaluating = false
		return
	$Buildup.play()

	if _use_gl_renderer and gl_bridge != null:
		gl_bridge.render_frame(_gl_time)
		var counts: Dictionary = gl_bridge.get_ink_counts()
		var total_white := int(counts.get("white", 0))
		var total_black := int(counts.get("black", 0))
		gl_bridge.set_invert_sweep(0.0)
		var elapsed := 0.0
		while elapsed < INVERT_SWEEP_DURATION_SEC:
			await get_tree().process_frame
			if eval_epoch != round_epoch or not is_inside_tree():
				_evaluating = false
				return
			elapsed = minf(elapsed + get_process_delta_time(), INVERT_SWEEP_DURATION_SEC)
			var frac := elapsed / INVERT_SWEEP_DURATION_SEC
			gl_bridge.set_invert_sweep(frac)
			tally.set_bw(int(total_black * frac), int(total_white * frac))
		gl_bridge.set_invert_sweep(1.0)
		tally.set_bw(total_black, total_white)
		_finish_round_evaluation(total_white, total_black, forced_winner_num, eval_epoch, false)
		return

	var final_image := canvas_image
	var black_pixels := 0
	var white_pixels := 0
	var max_y := maxi(final_image.get_height() - INK_SCAN_MARGIN, INK_SCAN_MARGIN)
	var max_x := maxi(final_image.get_width() - INK_SCAN_MARGIN, INK_SCAN_MARGIN)
	var cur_y := INK_SCAN_MARGIN
	var fallback_elapsed := 0.0

	while cur_y < max_y or fallback_elapsed < INVERT_SWEEP_DURATION_SEC:
		await get_tree().process_frame
		if eval_epoch != round_epoch or not is_inside_tree():
			_evaluating = false
			return
		fallback_elapsed = minf(fallback_elapsed + get_process_delta_time(), INVERT_SWEEP_DURATION_SEC)
		var frac := fallback_elapsed / INVERT_SWEEP_DURATION_SEC
		var target_y := clampi(
			INK_SCAN_MARGIN + int(round(frac * float(max_y - INK_SCAN_MARGIN))),
			INK_SCAN_MARGIN,
			max_y
		)
		while cur_y < target_y:
			for x in range(INK_SCAN_MARGIN, max_x):
				var color := final_image.get_pixel(x, cur_y)
				if color.a > 0.1:
					var brightness := color.v
					if brightness < 0.1:
						black_pixels += 1
						canvas_image.set_pixel(x, cur_y, Color(1.0, 1.0, 1.0, color.a))
					elif brightness > 0.9:
						white_pixels += 1
						canvas_image.set_pixel(x, cur_y, Color(0.0, 0.0, 0.0, color.a))
			cur_y += 1
		tally.set_bw(black_pixels, white_pixels)
		canvas_texture.update(canvas_image)

	tally.set_bw(black_pixels, white_pixels)
	canvas_texture.update(canvas_image)
	_finish_round_evaluation(white_pixels, black_pixels, forced_winner_num, eval_epoch, false)

func close():
	animation_player.play("close")

func open():
	animation_player.play("open")

func reset(image : Image = null):
	round_epoch += 1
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
	_evaluating = false
	_waiting_for_shop = false
	painting_locked = false
	if _use_gl_renderer and gl_bridge != null:
		gl_bridge.set_invert_sweep(0.0)
		set_camera_mode("shop")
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
