extends Line2D
class_name VisualFollowLine
## HOW TO USE
# call the spawn_line function every frame to start displaying it, or call it whenever you want a new line
# you can change the width curve color fill, etc in the line settings to give it a unique look
# use the export variables to change more properties

@export var wiggle : float = 0.45
@export var delete_oldest_point_time : float = 4.0

var _elapsed : float = 0.0
var _expire_times : PackedFloat64Array = PackedFloat64Array()
var _head : int = 0

func spawn_line(pos : Vector2) -> void:
	add_point(to_local(pos + Vector2(randf_range(-wiggle, wiggle), randf_range(-wiggle, wiggle))))
	_expire_times.append(_elapsed + maxf(delete_oldest_point_time, 0.0))

func _process(delta : float) -> void:
	_elapsed += delta
	var count := get_point_count()
	if count == 0:
		if not _expire_times.is_empty():
			_expire_times.clear()
			_head = 0
		return

	while _head < _expire_times.size() and count > 0 and _expire_times[_head] <= _elapsed:
		remove_point(0)
		count -= 1
		_head += 1

	if _head >= _expire_times.size():
		_expire_times.clear()
		_head = 0
	elif _head >= 128:
		_expire_times = _expire_times.slice(_head)
		_head = 0
