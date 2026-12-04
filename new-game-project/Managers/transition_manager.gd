class_name TransitionManager extends Node

signal transition_finished

const SLIDE_DISTANCE : float = 1080.0

var node1 : Node2D
var node2 : Node2D

func transition_scenes():
	SignalBus.emit_signal("reset")
	
	var transition_tween : Tween = create_tween().set_parallel(true)
	if is_instance_valid(node1):
		transition_tween.tween_property(node1, "position", Vector2(-SLIDE_DISTANCE, 0), 2.0).set_trans(Tween.TRANS_QUINT)
	transition_tween.tween_property(node2, "position", Vector2(0, 0), 2.0).set_trans(Tween.TRANS_QUINT)
	await transition_tween.finished
	transition_finished.emit()
	SignalBus.emit_signal("enable_door")
