# @deprecated Legacy ball upgrade removed from active gameplay. Use AbilityManager + Abilities/.
@abstract class_name BallUpgrade extends Upgrade

func do_upgrade() -> void:
	SignalBus.emit_signal("upgrade_ball", self, PvPManager.shop_turn)

@abstract func upgrade_ball(ball : Ball) -> void
