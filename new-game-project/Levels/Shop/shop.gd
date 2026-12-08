extends Level

@onready var buy: AudioStreamPlayer = $buy

func _ready() -> void:
	SignalBus.connect("ability_bought", _on_ability_bought)
	var am := get_node_or_null("/root/AbilityManager")
	if am != null and am.has_method("roll_shop_offers"):
		if am.get_shop_offers().is_empty() or am.get_shop_picks_remaining() <= 0:
			am.roll_shop_offers(PvPManager.round_number, PvPManager.shop_turn)

func _on_ability_bought(_player_num: int, _ability_id: String) -> void:
	if has_node("AnimationPlayer"):
		$AnimationPlayer.play("thankyou")
	if buy != null:
		buy.play()
