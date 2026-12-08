# @deprecated Legacy Yin-Yang ink tally HUD panel removed from active gameplay.
extends Panel

@onready var white_l: Label = get_node_or_null("White") as Label
@onready var black_l: Label = get_node_or_null("Black") as Label
@onready var ying_tang_tally: Node2D = get_node_or_null("YingTangTally") as Node2D

var black := 0
var white := 0

func _ready() -> void:
	visible = false
	set_process(false)
	if SignalBus != null and not SignalBus.is_connected("reset", reset):
		SignalBus.connect("reset", reset)

func _process(_delta: float) -> void:
	pass

func set_bw(b, w) -> void:
	black = b
	white = w

func reset() -> void:
	position.y = -140.0
