extends Control

const BEAT_INTERVAL_SEC := 0.45

@onready var _3: Label = $"3"
@onready var _2: Label = $"2"
@onready var _1: Label = $"1"
@onready var go: Label = $GO
@onready var audio_stream_player: AudioStreamPlayer = $AudioStreamPlayer

var playing: int = -1
var _countdown_epoch: int = 0


func _ready() -> void:
	pass


func start_countdown() -> void:
	_countdown_epoch += 1
	var local_epoch := _countdown_epoch
	playing = 0
	for _step in range(6):
		if not is_inside_tree() or local_epoch != _countdown_epoch:
			return
		beat_hit()
		await get_tree().create_timer(BEAT_INTERVAL_SEC).timeout


func beat_hit() -> void:
	if has_node("Polygon2D"):
		$Polygon2D.visible = not $Polygon2D.visible

	match playing:
		0:
			_3.show()
			playing += 1
			audio_stream_player.pitch_scale = 1.2
			audio_stream_player.play()
		1:
			_2.show()
			playing += 1
			audio_stream_player.play()
		2:
			_1.show()
			playing += 1
			audio_stream_player.play()
		3:
			playing += 1
			_3.hide()
			_2.hide()
			_1.hide()
			go.show()
			audio_stream_player.pitch_scale = 0.5
			audio_stream_player.play()
		4:
			playing += 1
		5:
			go.hide()
			playing = -1
