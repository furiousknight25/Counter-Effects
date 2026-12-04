extends Line2D

@export var max_power: int = AbilityCatalog.POWER_METER_MAX

@onready var bar: Line2D = $BAR
@onready var text_edit: Label = $Circle/TextEdit


func update_bar(power: int) -> void:
	if bar == null:
		bar = get_node_or_null("BAR") as Line2D
	if text_edit == null:
		text_edit = get_node_or_null("Circle/TextEdit") as Label

	var cap := maxi(1, max_power)
	var clamped := clampi(power, 0, cap)
	if text_edit != null:
		text_edit.text = str(clamped)
	if bar == null:
		return

	bar.clear_points()
	if clamped <= 0 or points.is_empty():
		return

	if points.size() == 1:
		bar.add_point(points[0])
		return

	# Map discrete power (0..max_power) smoothly along any number of guide points,
	# keeping at least 2 points for power >= 1 so Line2D always renders a visible segment.
	var ratio := clampf(float(clamped) / float(cap), 0.0, 1.0)
	var target_idx := ratio * float(points.size() - 1)
	var full_idx := int(floor(target_idx))
	var frac := target_idx - float(full_idx)

	for i in range(mini(full_idx + 1, points.size())):
		bar.add_point(points[i])

	if full_idx + 1 < points.size() and frac > 0.001:
		bar.add_point(points[full_idx].lerp(points[full_idx + 1], frac))
