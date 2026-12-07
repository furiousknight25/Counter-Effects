class_name BabyBall
extends Ball

signal baby_giggled(by_player_num: int)

@export var lifetime: float = 7.0

var owner_player_num: int = 0
var _age: float = 0.0

func _ready() -> void:
	is_baby_ball = true
	ink_radius_multiplier = AbilityCatalog.BABY_BALL_INK_WIDTH_RATIO
	base_speed = BABY_BASE_SPEED
	speed = BABY_BASE_SPEED
	strength = BASE_STRENGTH * 0.5
	super._ready()

func _get_min_post_hit_speed() -> float:
	return BABY_MIN_POST_HIT_SPEED

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_age += delta
	if _age >= lifetime:
		despawn()

func hit_ball(direction: Vector2, freeze_length: float = 0.0, hitter: Player = null) -> void:
	super.hit_ball(direction, freeze_length, hitter)
	baby_giggled.emit(last_hitter_num)

func despawn() -> void:
	_freeze_epoch += 1
	clear_boozled()
	_clear_all_wall_exceptions()
	if is_inside_tree():
		queue_free()

func reset() -> void:
	despawn()
