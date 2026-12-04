class_name Target extends StaticBody2D

## Ideally, the game increments a living_targets variable by 1 each time this signal is emitted.
signal targetSpawned
## Ideally, the game reduces living_targets by 1 each time this signal is emitted, and checks if living_targets is 0 (or less) only when this signal is emitted.
signal targetBroken
# Implementing both signals like proposed above should be a smooth way to track when the player beats the level.
var _cached_inking: Inking = null
## Loses 1 health per hit; breaks at 0 health.
@export var health = 5
## Determines both the hitbox and the sprite.
@export_enum("circle", "kite",  "square") var shape: int = 0
var speed = 1.0
var dead = false
var _beeping = false
var col 

func _get_inking() -> Inking:
	if _cached_inking != null and is_instance_valid(_cached_inking):
		return _cached_inking
	_cached_inking = get_tree().get_first_node_in_group("Inking") as Inking
	return _cached_inking

func _ready():
	emit_signal("targetSpawned")
	var packed = load("res://scenes/target_collision_shapes/" + str(shape) + ".tscn")
	if packed != null:
		col = packed.instantiate()
		add_child(col)
		beep()

var off = false
func beep():
	if _beeping or dead or not is_inside_tree():
		return
	_beeping = true
	while is_inside_tree() and not dead and health > 0 and col != null and is_instance_valid(col) and col.get_child_count() > 0:
		await get_tree().create_timer(maxf(health * 0.1, 0.08)).timeout
		if not is_inside_tree() or dead or col == null or not is_instance_valid(col) or col.get_child_count() == 0:
			break
		$Beep.play()
		off = not off
		var anim_sprite := col.get_child(0) as AnimatedSprite2D
		if anim_sprite != null:
			if off:
				anim_sprite.play("off")
			else:
				anim_sprite.play("on")
	_beeping = false

#ALL things that CAN be hit should have this function
func hit(_vel : Vector2):
	if dead:
		return
	$hit.play()
	health -= 1
	if health == 1:
		$mad.play()
	var hit_color = PvPManager.get_hit_ink_color(PvPManager.last_hitter)
	var ink := _get_inking()
	if ink != null:
		ink.stamp_image(global_position, hit_color, ink.create_circle_image(maxi(20 - (health * 3), 2)))

	if health <= 0 and not dead:
		dead = true
		if ink != null:
			for i in 16:
				ink.spawned_spot(Vector2(randf_range(-45.0, 45.0), randf_range(-15.0, 15.0)), global_position, ink.create_circle_image(int(randf_range(3, 6))), randf_range(0.2, 0.4), hit_color)
		emit_signal("targetBroken")
		hide()
		if col != null and col is CollisionShape2D:
			col.set_deferred("disabled", true)
		await get_tree().create_timer(0.5).timeout
		if is_inside_tree():
			queue_free()

func splash():
	pass
