## Extend this class to set up a 2D coop game!
class_name Game2D extends Game

func start(player_count: int, joined_players: Array[bool], zoom_matching: bool) -> void:
	var stored_players = []
	
	# adds players to scene by player_num so they match their control scheme
	for i in joined_players.size():
		if joined_players[i]:
			var new_player : Player2D = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player2D
			if new_player ==  null:
				printerr("%s: Player scene in PLAYER_SCENE export does not inherit from Player2D. If you have set up your own player, replace the Player2D typecasting in this game_2d.gd with your custom class!" % self)
				return
			add_child(new_player)
			new_player.set_player_num(i + 1)
			stored_players.append(new_player)
	
	# All players share the single camera
	var shared_camera: Camera2D = Cameras.get_camera(1) as Camera2D
	for i in stored_players.size():
		stored_players[i].set_camera(shared_camera)
	
	number_of_players = player_count
