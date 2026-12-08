class_name SpectralDoor
extends Node2D

const COLOR_FRAME := Color(0.15, 0.36, 0.35, 0.95)
const COLOR_CLOSED_FILL := Color(0.18, 0.42, 0.39, 0.55)
const COLOR_OPEN_FILL := Color(0.30, 0.95, 0.72, 0.88)
const DEFAULT_SUCTION_RADIUS_PX: float = 160.0

@onready var frame_poly: Polygon2D = get_node_or_null("FramePoly") as Polygon2D
@onready var panel_poly: Polygon2D = get_node_or_null("PanelPoly") as Polygon2D
@onready var direction_arrow: Polygon2D = get_node_or_null("DirectionArrow") as Polygon2D
@onready var suction_ring: Line2D = get_node_or_null("SuctionRing") as Line2D

var owner_player: Player = null
var forward_normal: Vector2 = Vector2.RIGHT
var suction_radius_px: float = DEFAULT_SUCTION_RADIUS_PX
var is_open: bool = false


func _ready() -> void:
	_build_suction_ring()
	_sync_visuals()


func setup(p_owner: Player, world_pos: Vector2, normal_dir: Vector2, p_suction_radius: float = DEFAULT_SUCTION_RADIUS_PX) -> void:
	owner_player = p_owner
	forward_normal = normal_dir.normalized() if normal_dir.length_squared() >= 0.001 else Vector2.RIGHT
	suction_radius_px = maxf(16.0, p_suction_radius)
	global_position = world_pos
	global_rotation = forward_normal.angle()
	_build_suction_ring()
	set_open(false)


func get_exit_normal() -> Vector2:
	return forward_normal.normalized() if forward_normal.length_squared() >= 0.001 else Vector2.RIGHT


func set_open(opened: bool) -> void:
	is_open = opened
	_sync_visuals()


func _build_suction_ring() -> void:
	if suction_ring == null:
		return
	suction_ring.clear_points()
	var segments := 36
	for i in range(segments + 1):
		var ang := TAU * (float(i) / float(segments))
		suction_ring.add_point(Vector2(cos(ang), sin(ang)) * suction_radius_px)


func _sync_visuals() -> void:
	if frame_poly != null:
		frame_poly.color = COLOR_FRAME
	if panel_poly != null:
		panel_poly.color = COLOR_OPEN_FILL if is_open else COLOR_CLOSED_FILL
	if direction_arrow != null:
		direction_arrow.visible = true
		direction_arrow.color = Color(0.85, 1.0, 0.92, 0.95) if is_open else Color(0.65, 0.85, 0.80, 0.65)
	if suction_ring != null:
		suction_ring.visible = is_open
