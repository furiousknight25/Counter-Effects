extends Level

@onready var buy: AudioStreamPlayer = $buy

func _ready() -> void:
	SignalBus.connect("ability_bought", _on_ability_bought)
	var am := get_node_or_null("/root/AbilityManager")
	if am != null and am.has_method("roll_shop_offers"):
		am.roll_shop_offers(PvPManager.round_number, PvPManager.shop_turn)

func _on_ability_bought(_player_num: int, _ability_id: String) -> void:
	if Music != null and Music.has_method("move_up"):
		Music.move_up("shop")
	if has_node("AnimationPlayer"):
		$AnimationPlayer.play("thankyou")
	if buy != null:
		buy.play()
