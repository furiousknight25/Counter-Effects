class_name WinOverlay
extends Control

const SLIDE_DURATION_SEC: float = 0.55
const SCREEN_WIDTH: float = 1920.0
const CHARACTER_RESULTS := {
	"cass": preload("res://assets/UI/results/cass.PNG"),
	"saint": preload("res://assets/UI/results/saint.PNG"),
}

@export var slide_duration_sec: float = SLIDE_DURATION_SEC

@onready var pwins_label: RichTextLabel = get_node_or_null("PWINS") as RichTextLabel
@onready var stats_label: RichTextLabel = get_node_or_null("STATS") as RichTextLabel
@onready var character_rect: TextureRect = get_node_or_null("TextureRect") as TextureRect
@onready var cass_sprite: Sprite2D = get_node_or_null("Cass") as Sprite2D
@onready var saint_sprite: Sprite2D = get_node_or_null("Saint") as Sprite2D

var _slide_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resolve_nodes()
	if cass_sprite != null:
		cass_sprite.visible = false
	if saint_sprite != null:
		saint_sprite.visible = false
	if character_rect != null:
		character_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		character_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		character_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if get_parent() == get_tree().root:
		show_win(1, false)
	else:
		visible = false


func _resolve_nodes() -> void:
	if pwins_label == null:
		pwins_label = get_node_or_null("PWINS") as RichTextLabel
	if stats_label == null:
		stats_label = get_node_or_null("STATS") as RichTextLabel
	if character_rect == null:
		character_rect = get_node_or_null("TextureRect") as TextureRect
	if cass_sprite == null:
		cass_sprite = get_node_or_null("Cass") as Sprite2D
	if saint_sprite == null:
		saint_sprite = get_node_or_null("Saint") as Sprite2D


func _resolve_character_texture(char_id: String) -> Texture2D:
	var key := char_id.strip_edges().to_lower()
	if CHARACTER_RESULTS.has(key):
		return CHARACTER_RESULTS[key] as Texture2D
	if key == "cass" and cass_sprite != null and cass_sprite.texture != null:
		return cass_sprite.texture
	if saint_sprite != null and saint_sprite.texture != null:
		return saint_sprite.texture
	return CHARACTER_RESULTS["saint"] as Texture2D


func update_content(winner_num: int) -> void:
	_resolve_nodes()
	var win := 2 if winner_num == 2 else 1

	if pwins_label != null:
		pwins_label.text = "P%d WINS" % win

	var bat_done := 0
	var ink_done := 0
	var char_id := "saint"
	if PvPManager != null:
		if PvPManager.has_method("get_player_bat_damage"):
			bat_done = int(round(PvPManager.get_player_bat_damage(win)))
		if PvPManager.has_method("get_player_total_ink"):
			ink_done = int(PvPManager.get_player_total_ink(win))
		else:
			ink_done = PvPManager.p1_total_ink_pixels if win == 1 else PvPManager.p2_total_ink_pixels
		if PvPManager.has_method("get_player_character"):
			char_id = PvPManager.get_player_character(win)

	if stats_label != null:
		stats_label.text = "%d : BAT DONE\n%d : INK DONE" % [bat_done, ink_done]

	if character_rect != null:
		character_rect.texture = _resolve_character_texture(char_id)
		character_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		character_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		character_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func show_win(winner_num: int, animate: bool = true) -> void:
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
		_slide_tween = null

	update_content(winner_num)
	if cass_sprite != null:
		cass_sprite.visible = false
	if saint_sprite != null:
		saint_sprite.visible = false

	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true

	var start_x := get_viewport_rect().size.x if get_viewport() != null else SCREEN_WIDTH
	if start_x <= 0.0:
		start_x = SCREEN_WIDTH

	if not animate or slide_duration_sec <= 0.01 or not is_inside_tree():
		position = Vector2.ZERO
		return

	position = Vector2(start_x, 0.0)
	_slide_tween = create_tween()
	_slide_tween.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(self, "position:x", 0.0, slide_duration_sec)


func hide_win() -> void:
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
		_slide_tween = null
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
