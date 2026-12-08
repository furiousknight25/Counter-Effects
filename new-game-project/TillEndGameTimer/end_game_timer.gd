extends Timer
@onready var progress_bar: ProgressBar = get_node_or_null("ProgressBar")

var round_start: bool = false
var _music_started: bool = false


func _ready() -> void:
	SignalBus.connect("reset", reset)
	SignalBus.connect("ball_hit", start_round)


func _on_timeout() -> void:
	pass


func _process(_delta: float) -> void:
	if round_start and progress_bar != null and wait_time > 0.0:
		progress_bar.value = lerp(0.0, 100.0, time_left / wait_time)


func reset() -> void:
	round_start = false
	if progress_bar != null:
		progress_bar.value = 100
	stop()


func start_round() -> void:
	if round_start:
		return
	if not _music_started:
		_music_started = true
		if Music != null and Music.has_method("start_battle_music"):
			Music.start_battle_music()
	start()
	round_start = true
