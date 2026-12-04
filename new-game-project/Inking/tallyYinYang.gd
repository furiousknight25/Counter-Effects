extends Node2D

@onready var yang_part: CPUParticles2D = $Yang/YangPart
@onready var yin_part: CPUParticles2D = $Yin/YinPart
@onready var yang: Sprite2D = $Yang
@onready var yin: Sprite2D = $Yin


const BASE_SYMBOL_SCALE := 0.32
const FALLBACK_CENTER_POS := Vector2(540.0, 540.0)
const HIDDEN_Y_OFFSET := -240.0

var dead = false
var _move_tween: Tween = null
var _spin_tween: Tween = null


func _ready() -> void:
	position = _get_hidden_pos()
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
	yang_part.emitting = false
	yin_part.emitting = false

func _kill_tweens() -> void:
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()
	if _spin_tween != null and _spin_tween.is_valid():
		_spin_tween.kill()

func trans_in():
	_kill_tweens()
	rotation = 0
	dead = false
	var center_pos := _get_center_pos()
	position.x = center_pos.x
	_move_tween = get_tree().create_tween()
	_move_tween.tween_property(self, "position", center_pos, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
func trans_out(black_won: bool):
	_kill_tweens()
	var dir_sign := 1.0 if black_won else -1.0
	_spin_tween = get_tree().create_tween()
	_spin_tween.tween_property(self, "rotation", rotation + TAU * 3.0 * dir_sign, 2.0)
	position.y += 40.0
	_move_tween = get_tree().create_tween()
	_move_tween.tween_property(self, "position", _get_hidden_pos(), 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	$"../Yin2".value = 0
	$"../Yang2".value = 0
		
func mark(who : bool):
	if who: #yang
		yang_part.emitting = true
		rotation -= .001
		yang.scale += Vector2(.001, .001)
		$"../Yang2".value = minf($"../Yang2".value + 1.0, $"../Yang2".max_value)
	else: #yin
		yin_part.emitting = true
		rotation += .001
		yin.scale += Vector2(.001, .001)
		$"../Yin2".value = minf($"../Yin2".value + 1.0, $"../Yin2".max_value)

func _process(delta: float) -> void:
	$"../Yin2".position.y = lerp($"../Yin2".position.y, position.y, delta * 12)
	$"../Yang2".position.y = lerp($"../Yang2".position.y, position.y, delta * 12)
	yin.scale = yin.scale.lerp(Vector2.ONE * BASE_SYMBOL_SCALE, delta * 102)
	yang.scale = yang.scale.lerp(Vector2.ONE * BASE_SYMBOL_SCALE, delta * 102)
