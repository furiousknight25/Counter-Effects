extends Node2D

@export var body_to_observe : Node2D
@export var velocity_arrow_multiplier := .5
@export var accel_arrow_multiplier := 5
@export var hide_text : bool
@export var hide_vectors : bool

@onready var velocity_text = $velocity_text
@onready var acceleration_text = $acceleration_text
@onready var velocity_arrow = $velocity
@onready var acceleration_arrow = $acceleration

var velocity : Vector2
var acceleration : Vector2
var old_acceleration : Vector2
var _vis_initialized : bool = false
var _last_hide_text : bool = false
var _last_hide_vectors : bool = false

# ): I ussualy like acceleration to be red but raycast modulate didnt like it, the sacrafices for programming cleanliness

func _sync_visibility() -> void:
	if _vis_initialized and _last_hide_text == hide_text and _last_hide_vectors == hide_vectors:
		return
	_vis_initialized = true
	_last_hide_text = hide_text
	_last_hide_vectors = hide_vectors
	velocity_text.visible = !hide_text
	acceleration_text.visible = !hide_text
	velocity_arrow.visible = !hide_vectors
	acceleration_arrow.visible = !hide_vectors

func _process(_delta):
	_sync_visibility()
	if hide_text and hide_vectors:
		return

	if body_to_observe is RigidBody2D:
		velocity = body_to_observe.linear_velocity
	elif body_to_observe is CharacterBody2D:
		velocity = body_to_observe.velocity
	else:
		print('nonvalid object to observe eat a fucking burger please')
		return
	acceleration = velocity - old_acceleration
	old_acceleration = velocity
	global_position = body_to_observe.global_position
	if !hide_text:
		velocity_text.text = 'velocity: ' + '(' + var_to_str(snappedf(velocity.x, .01)) + ', ' + var_to_str(snappedf(velocity.y, .01)) + ')'
		acceleration_text.text = 'accel: ' + '(' + var_to_str(snappedf(acceleration.x, .01)) + ', ' + var_to_str(snappedf(acceleration.y, .01)) + ')'
	if !hide_vectors:
		velocity_arrow.set_point_position(1, velocity * velocity_arrow_multiplier)
		acceleration_arrow.set_point_position(1, acceleration * accel_arrow_multiplier)
