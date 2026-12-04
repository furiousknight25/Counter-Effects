extends Timer
@onready var progress_bar: ProgressBar = get_node_or_null("ProgressBar")

var round_start : bool = false

func _on_timeout():
	Music.transition_to_shop()

func _process(_delta: float) -> void:
	if round_start and progress_bar != null and wait_time > 0.0:
		progress_bar.value = lerp(0.0, 100.0, time_left / wait_time)

func _ready() -> void:
	SignalBus.connect("reset", reset)
	SignalBus.connect("ball_hit", start_round)

func reset() -> void:
	round_start = false
	if progress_bar != null:
		progress_bar.value = 100
	stop()

var start_real = false
func start_round() -> void:
	
	if round_start == true:
		return
	if start_real:
		Music.move_up('mind')
	else:
		Music.the_beg()
	
	start_real = true
	start()
	round_start = true
