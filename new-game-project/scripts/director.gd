extends Node

#NOTE this is a global that I have in all of my projects, it saves development time by quite a lot
var fullscreen := false 
var textures = []
var debug_mode = true
var _exit_suppressed_until_frame: int = -1

func suppress_exit_briefly(frame_window: int = 2) -> void:
	_exit_suppressed_until_frame = maxi(_exit_suppressed_until_frame, int(Engine.get_process_frames()) + frame_window)

func _process(_delta):
	
	if Input.is_action_just_pressed("exit") and int(Engine.get_process_frames()) > _exit_suppressed_until_frame:
		get_tree().quit()
	
	if Input.is_action_just_pressed("fullscreen"):
		if !fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			fullscreen = true
		else:
			fullscreen = false
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	
	if Input.is_action_just_pressed('restart') and get_tree().current_scene != null:
		PvPManager.reset_match()
		CoopInput.reset_all()
		var am := get_node_or_null("/root/AbilityManager")
		if am != null and am.has_method("reset_match"):
			am.reset_match()
		get_tree().reload_current_scene()
