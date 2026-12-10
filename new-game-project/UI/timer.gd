extends Sprite2D
@onready var label: Label = $Label
@onready var end_game_timer: Timer = %EndGameTimer
func _on_timer_timeout() -> void:
	label.text = str(int(end_game_timer.time_left))
	visible = end_game_timer.time_left
