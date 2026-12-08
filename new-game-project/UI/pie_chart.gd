extends Control
class_name InkPieChart
## Modular pie chart visualizing Player 1 vs Player 2 ink coverage.
## Assign custom radial TextureProgressBar nodes in the scene if replacing the procedural draw.

@export var p1_color: Color = Color("ee9900")
@export var p2_color: Color = Color("009384")
@export var bg_color: Color = Color(0.11, 0.12, 0.15, 0.92)
@export var border_color: Color = Color(0.05, 0.05, 0.07, 1.0)
@export var border_width: float = 4.0

var _p1_amount: float = 0.0
var _p2_amount: float = 0.0
var _reveal_progress: float = 1.0


func set_colors(p1_col: Color, p2_col: Color) -> void:
	p1_color = p1_col
	p2_color = p2_col
	queue_redraw()


func set_values(p1_amount: float, p2_amount: float, reveal_progress: float = 1.0) -> void:
	_p1_amount = maxf(0.0, p1_amount)
	_p2_amount = maxf(0.0, p2_amount)
	_reveal_progress = clampf(reveal_progress, 0.0, 1.0)
	queue_redraw()


func get_p1_ratio() -> float:
	var total := _p1_amount + _p2_amount
	if total <= 0.0001:
		return 0.5
	return clampf(_p1_amount / total, 0.0, 1.0)


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - border_width
	if radius <= 2.0:
		return

	draw_circle(center, radius, bg_color)

	var p1_frac := get_p1_ratio()
	var sweep := TAU * _reveal_progress
	if sweep > 0.001:
		var start_ang := -PI * 0.5
		var p1_span := sweep * p1_frac
		var p2_span := sweep * (1.0 - p1_frac)
		if p1_span > 0.002:
			_draw_sector(center, radius, start_ang, start_ang + p1_span, p1_color)
		if p2_span > 0.002:
			_draw_sector(center, radius, start_ang + p1_span, start_ang + sweep, p2_color)

		# Crisp dividing lines between slices
		var p1_edge := Vector2(cos(start_ang), sin(start_ang)) * radius
		draw_line(center, center + p1_edge, border_color, 2.5, true)
		if _reveal_progress > 0.01 and p1_span > 0.002 and p2_span > 0.002:
			var mid_ang := start_ang + p1_span
			var mid_edge := Vector2(cos(mid_ang), sin(mid_ang)) * radius
			draw_line(center, center + mid_edge, border_color, 2.5, true)

	draw_arc(center, radius, 0.0, TAU, 72, border_color, border_width, true)


func _draw_sector(center: Vector2, radius: float, ang_from: float, ang_to: float, fill_color: Color) -> void:
	var arc_len := absf(ang_to - ang_from)
	var steps := maxi(8, int(ceil(arc_len / (TAU / 64.0))))
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	pts.append(center)
	cols.append(fill_color)
	for i in range(steps + 1):
		var a := lerpf(ang_from, ang_to, float(i) / float(steps))
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
		cols.append(fill_color)
	draw_polygon(pts, cols)
