extends Node

@onready var P1: Node
@onready var P2: Node
@onready var P3: Node
@onready var P4: Node

## Returns the shared game camera. All players share the single Camera autoload.
func get_camera(_player_number: int = 1) -> Node:
	if P1 != null and is_instance_valid(P1):
		return P1
	return get_node_or_null("/root/Camera")
