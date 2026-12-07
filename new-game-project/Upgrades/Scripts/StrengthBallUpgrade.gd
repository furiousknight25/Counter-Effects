class_name StrengthBallUpgrade extends BallUpgrade

@export var strength : float = 50.0

func upgrade_ball(ball : Ball) -> void:
	ball.strength = maxf(ball.strength + strength * Ball.WORLD_SCALE * 0.5, Ball.BASE_STRENGTH)
