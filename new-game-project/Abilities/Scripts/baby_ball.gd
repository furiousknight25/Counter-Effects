class_name BabyBall
extends Ball

signal baby_giggled(by_player_num: int)

@export var lifetime: float = 7.0

var owner_player_num: int = 0
var _age: float = 0.0

func _ready() -> void:
	is_baby_ball = true
	ink_radius_multiplier = 0.75
	base_speed = BASE_SPEED
	speed = BASE_SPEED
	super._ready()

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_age += delta
	if _age >= lifetime:
		despawn()

func hit_ball(direction: Vector2, freeze_length: float = 0.0) -> void:
	super.hit_ball(direction, freeze_length)
	baby_giggled.emit(PvPManager.last_hitter)

func despawn() -> void:
	_freeze_epoch += 1
	clear_boozled()
	_clear_all_wall_exceptions()
	if is_inside_tree():
		queue_free()

func reset() -> void:
	despawn()
