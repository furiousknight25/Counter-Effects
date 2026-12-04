# @deprecated Legacy player upgrade removed from active gameplay. Use AbilityManager + Abilities/.
@abstract class_name PlayerUpgrade extends Upgrade

func do_upgrade() -> void:
	SignalBus.emit_signal("upgrade_player", self, PvPManager.shop_turn)

@abstract func upgrade_player(player : Player) -> void
