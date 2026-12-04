class_name PlayerCursor extends CharacterBody2D

@export var player_number: int = 1

@onready var sprite : Sprite2D = $"Sprite2D" as Sprite2D
## Assigns own player number to this node.
#@onready var area : PlayerCursorCustomMouseArea = $"Area2D" as PlayerCursorCustomMouseArea
@onready var player_cursor_custom_mouse_area: PlayerCursorCustomMouseArea = $PlayerCursorCustomMouseArea

## Rises all the way to 1
var accel: float = 0

## Speed at which the cursor reaches full acceleration.
const ACCEL_SPEED: int = 4

## Movement speed of the cursor when at full speed.
const SPEED: int = 240

func _ready() -> void:
	sprite.frame = player_number - 1
	player_cursor_custom_mouse_area.player_number = player_number
	deactivate()

## Used to show and start fetching inputs.
func activate(spawn_pos: Vector2) -> void:
	position = spawn_pos
	show()
	process_mode = Node.PROCESS_MODE_INHERIT

## Used to go away, loser.
func deactivate() -> void:
	accel = 0
	hide()
	process_mode = Node.PROCESS_MODE_DISABLED

func _physics_process(delta: float) -> void:
	var p_in := CoopInput.get_player(player_number)
	if not p_in.is_assigned():
		return
	var dir := Input.get_vector(p_in.LEFT, p_in.RIGHT, p_in.UP, p_in.DOWN)
	if dir != Vector2.ZERO:
		accel = move_toward(accel, 1, delta * ACCEL_SPEED)
	else:
		accel = 0
	velocity = accel * SPEED * dir
	move_and_slide()
