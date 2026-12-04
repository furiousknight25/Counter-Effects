class_name InkPatternUpgrade extends BallUpgrade

@export_enum("Default", "Line", "Circle") var ink_pattern

func upgrade_ball(ball : Ball) -> void:
	ball.ink_pattern = ink_pattern
	
