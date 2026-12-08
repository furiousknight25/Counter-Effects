# @deprecated Legacy Yin-Yang counter animation/particles removed from active gameplay.
extends Node2D

@onready var yang_part: CPUParticles2D = get_node_or_null("Yang/YangPart") as CPUParticles2D
@onready var yin_part: CPUParticles2D = get_node_or_null("Yin/YinPart") as CPUParticles2D
@onready var yang: Sprite2D = get_node_or_null("Yang") as Sprite2D
@onready var yin: Sprite2D = get_node_or_null("Yin") as Sprite2D

const BASE_SYMBOL_SCALE := 0.32
const FALLBACK_CENTER_POS := Vector2(540.0, 540.0)
const HIDDEN_Y_OFFSET := -240.0

var dead = false
var _move_tween: Tween = null
var _spin_tween: Tween = null

func _ready() -> void:
	visible = false
	set_process(false)
	if yang_part != null:
		yang_part.emitting = false
	if yin_part != null:
		yin_part.emitting = false
	position = _get_hidden_pos()
	if SignalBus != null and not SignalBus.is_connected("reset", reset):
		SignalBus.connect("reset", reset)

func _get_arena_rect() -> Rect2:
	var inking := get_node_or_null("../../..") as Control
	if inking != null and is_instance_valid(inking):
		return inking.get_global_rect()
	return Rect2(Vector2.ZERO, Vector2(1080.0, 1080.0))

func _get_center_pos() -> Vector2:
	var rect := _get_arena_rect()
	if rect.size.x > 0.0 and rect.size.y > 0.0:
		return rect.get_center()
	return FALLBACK_CENTER_POS

func _get_hidden_pos() -> Vector2:
	var rect := _get_arena_rect()
	var center := _get_center_pos()
	return Vector2(center.x, rect.position.y + HIDDEN_Y_OFFSET)

func reset() -> void:
	_kill_tweens()
	rotation = 0.0
	position = _get_hidden_pos()
	if yang != null:
		yang.position = Vector2.ZERO
		yang.scale = Vector2.ONE * BASE_SYMBOL_SCALE
	if yin != null:
		yin.position = Vector2.ZERO
		yin.scale = Vector2.ONE * BASE_SYMBOL_SCALE

func _on_timer_timeout() -> void:
	if yang_part != null:
		yang_part.emitting = false
	if yin_part != null:
		yin_part.emitting = false

func _kill_tweens() -> void:
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()
	if _spin_tween != null and _spin_tween.is_valid():
		_spin_tween.kill()

func trans_in() -> void:
	pass

func trans_out(_black_won: bool) -> void:
	pass

func mark(_who: bool) -> void:
	pass

func _process(_delta: float) -> void:
	pass
