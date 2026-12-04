class_name BiggerBall extends BallUpgrade

@export var new_scale : float = 1.0

func upgrade_ball(ball : Ball) -> void:
	ball.scale = Vector2(new_scale, new_scale)
