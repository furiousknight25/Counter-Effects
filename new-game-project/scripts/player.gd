class_name Player extends Player2D
const WORLD_SCALE : float = 4.5
const METER_PX : float = 64.0
const DEFAULT_BASE_HP : float = 100.0

signal hp_changed(current_hp: float, max_hp_value: float)
signal power_changed(bat_power_val: int, ink_power_val: int)
signal abilities_changed(abilities: Array)
signal statuses_changed(statuses: Array)
signal ability_added(ability_node: AbilityNode)
signal ability_removed(ability_id: String)

@export_group("possible variables that could be affected by 'effects'")
@export var jump_strength : int =  420
@export var speed : int = 450
@export var gravity : float = 980.0 * WORLD_SCALE
@export var slowdown_speed = 12.0
@export var hit_time_frame : float = 0.1
@export var cooldown_time : float = .6
@export var invince_time = .5
@export var base_bat_damage : float = 5.0
@export var aim_visual_length : float = 72.0
@export var character_id : String = "saint"
@export var hud_portrait : Texture2D = null

var cooldown_on : bool = false
var can_hit : bool = false
var _aim_dir : Vector2 = Vector2.RIGHT

var base_speed : float = 675.0
var max_hp : float = DEFAULT_BASE_HP
var hp : float = DEFAULT_BASE_HP

var bat_power : int:
	get:
		return player_ability_manager.bat_power if player_ability_manager != null else 0
var ink_power : int:
	get:
		return player_ability_manager.ink_power if player_ability_manager != null else 0
var abilities_root : Node:
	get:
		return _get_ability_manager()
var status_controller : Node:
	get:
		var pam := _get_ability_manager()
		return pam.status_controller if pam != null else null
var owned_abilities : Array[AbilityNode]:
	get:
		var pam := _get_ability_manager()
		return pam.get_abilities() if pam != null else []
var active_ability : AbilityNode:
	get:
		var pam := _get_ability_manager()
		return pam.get_active_ability() if pam != null else null

var ko_dead : bool = false
var combat_locked : bool = false
var is_aiming_active : bool = false

var _hit_balls_this_swing : Array = []
var _hit_opponent_this_swing : bool = false
var _swing_epoch : int = 0
var _invince_epoch : int = 0
var _gun_cursor_epoch : int = 0
var _pam_signals_bound : bool = false
var _drop_despawning : bool = false
var _drop_vel_y : float = 0.0
var _drop_elapsed : float = 0.0

const P2_RECOLOR_SHADER = preload("res://shaders/p2_recolor.gdshader")
const ARROW_CURSOR_TEX = preload("res://assets/UI/dirindicator.png")
const GUN_CURSOR_TEX = preload("res://assets/gun.png")
const STUN_ICON_TEX = preload("res://assets/abilities/statuseffects/stun.PNG")

var _stun_indicator: Sprite2D = null

@onready var sprite: AnimatedSprite2D = $Sprite2D
@onready var weapon: Area2D = $Weapon
@onready var animation_tree: PlayerAnim = $AnimationTree
@onready var collision_shape_2d: CollisionShape2D = $CollisionShape2D
@onready var player_ability_manager: PlayerAbilityManager = $PlayerAbilityManager
@onready var arrow: Sprite2D = $Arrow
@onready var health_bar_ui: TextureProgressBar = get_node_or_null("TextureProgressBar") as TextureProgressBar
@onready var ability_charge_bar: TextureProgressBar = get_node_or_null("AbilityCharge") as TextureProgressBar

var _cached_inking: Inking = null
var _cached_ball: Ball = null

var buff_jump = 0.0
var jump_length = .1
var coyote_time = .1

var airspeed_multiplier : float = 1.0
var freeze = false
var invince = false

func _ready() -> void:
	base_speed = float(speed)
	ensure_ability_containers()
	# Collision setup:
	# Layer 1: Environment, Layer 2: Ball, Layer 3: Player
	set_collision_layer_value(1, false)
	set_collision_layer_value(2, false)
	set_collision_layer_value(3, true) # Layer 3: Player
	set_collision_mask_value(1, true)  # Layer 1: Environment
	set_collision_mask_value(2, false) # Ball manages its own collisions
	set_collision_mask_value(3, false) # Disable player-player collision (pass through each other)
	_aim_dir = _get_default_aim_dir()
	_apply_player_appearance()
	_init_ability_charge_bar()
	_init_stun_indicator()
	
	var am := get_node_or_null("/root/AbilityManager")
	if am != null and am.has_method("register_player"):
		am.register_player(self)

func _init_stun_indicator() -> void:
	if _stun_indicator != null and is_instance_valid(_stun_indicator):
		return
	_stun_indicator = Sprite2D.new()
	_stun_indicator.name = "StunIndicator"
	_stun_indicator.texture = STUN_ICON_TEX
	_stun_indicator.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stun_indicator.z_index = 30
	_stun_indicator.scale = Vector2(2.4, 2.4)
	_stun_indicator.position = Vector2(0.0, -76.0)
	_stun_indicator.visible = false
	add_child(_stun_indicator)

func _sync_stun_indicator() -> void:
	if _stun_indicator == null or not is_instance_valid(_stun_indicator):
		return
	var pam := _get_ability_manager()
	var stunned := not freeze and not ko_dead and pam != null and pam.is_stunned()
	_stun_indicator.visible = stunned
	if stunned:
		_stun_indicator.position = Vector2(0.0, -76.0 + sin(float(Time.get_ticks_msec()) * 0.02) * 3.0)


func _init_ability_charge_bar() -> void:
	if ability_charge_bar == null:
		ability_charge_bar = get_node_or_null("AbilityCharge") as TextureProgressBar
	if ability_charge_bar == null:
		return
	ability_charge_bar.min_value = 0.0
	ability_charge_bar.max_value = 100.0
	ability_charge_bar.step = 0.1
	_sync_ability_charge_ui()

func _get_default_aim_dir() -> Vector2:
	var p_in := _get_player_input()
	if p_in != null and p_in.is_arrow_keys():
		return Vector2.RIGHT
	return Vector2.LEFT if player_number == 2 else Vector2.RIGHT

func _get_ability_manager() -> PlayerAbilityManager:
	if player_ability_manager == null or not is_instance_valid(player_ability_manager):
		player_ability_manager = get_node_or_null("PlayerAbilityManager") as PlayerAbilityManager
		if player_ability_manager == null:
			player_ability_manager = PlayerAbilityManager.new()
			player_ability_manager.name = "PlayerAbilityManager"
			add_child(player_ability_manager)
	return player_ability_manager

func ensure_ability_containers() -> void:
	var pam := _get_ability_manager()
	if not _pam_signals_bound:
		_pam_signals_bound = true
		pam.power_changed.connect(func(b: int, i: int): power_changed.emit(b, i))
		pam.abilities_changed.connect(func(a: Array): abilities_changed.emit(a))
		pam.statuses_changed.connect(func(s: Array):
			statuses_changed.emit(s)
			_sync_stun_indicator()
		)
		pam.ability_added.connect(func(ab: AbilityNode): ability_added.emit(ab))
		pam.ability_removed.connect(func(id: String): ability_removed.emit(id))
	pam.setup(self)

func set_player_num(player_num: int) -> void:
	var prev_num := player_number
	super.set_player_num(player_num)
	_aim_dir = _get_default_aim_dir()
	_apply_player_appearance()
	if is_inside_tree() and prev_num != player_number:
		var am := get_node_or_null("/root/AbilityManager")
		if am != null and am.has_method("register_player"):
			am.register_player(self)

func _apply_player_appearance() -> void:
	if sprite == null:
		return
	var mat := material as ShaderMaterial
	if mat != null:
		mat = mat.duplicate() as ShaderMaterial
		material = mat
		mat.set_shader_parameter("outline_color", PvPManager.get_hit_ink_color(player_number))
func set_freeze(yes: bool, _pos = Vector2.ZERO):
	if yes:
		freeze = true
		clear_gun_cursor_override()
		if player_ability_manager != null:
			player_ability_manager.clear_discombobulate_charge()
		_on_character_freeze()
		collision_shape_2d.set_deferred("disabled", true)
	if !yes and not ko_dead:
		freeze = false
		collision_shape_2d.set_deferred("disabled", false)

func set_combat_locked(locked: bool) -> void:
	combat_locked = locked
	if locked:
		if player_ability_manager != null:
			player_ability_manager.clear_discombobulate_charge()
		is_aiming_active = false
		can_hit = false

func reset_for_round() -> void:
	_swing_epoch += 1
	_invince_epoch += 1
	_drop_despawning = false
	_drop_vel_y = 0.0
	_drop_elapsed = 0.0
	z_index = 0
	rotation = 0.0
	scale = Vector2.ONE
	clear_gun_cursor_override()
	ko_dead = false
	combat_locked = false
	invince = false
	cooldown_on = false
	can_hit = false
	is_aiming_active = false
	velocity = Vector2.ZERO
	visible = true
	modulate = Color.WHITE
	if health_bar_ui != null:
		health_bar_ui.visible = true
	if ability_charge_bar != null:
		ability_charge_bar.visible = true
	if weapon != null:
		weapon.visible = true
	if collision_shape_2d != null:
		collision_shape_2d.set_deferred("disabled", false)
	if player_ability_manager != null:
		player_ability_manager.on_round_reset()
	_on_character_round_reset()
	_sync_ability_charge_ui()
	hp = max_hp
	hp_changed.emit(hp, max_hp)

func pos_tween(pos, unfreeze_on_finish: bool = true):
	var tween = get_tree().create_tween()
	tween.tween_property(self, "position", pos, 1.6)
	$Jump.play("jump")
	await tween.finished
	if not is_inside_tree():
		return
	if unfreeze_on_finish:
		set_freeze(false)
		velocity = Vector2(-25.0 * WORLD_SCALE, 2.0 * WORLD_SCALE)

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("plus"):
		ink_power += 1
	
	if Input.is_action_just_pressed("minus"):
		bat_power += 1
	
	if _drop_despawning:
		_tick_despawn_drop(delta)
		return
	if freeze or ko_dead:
		if arrow != null:
			arrow.visible = false
		if _stun_indicator != null:
			_stun_indicator.visible = false
		_sync_ability_charge_ui()
		return
	var pam := _get_ability_manager()
	pam.tick_wall_slam(delta)
	var stunned := pam.is_stunned()
	_sync_stun_indicator()
	if not combat_locked and not stunned:
		_tick_character_ability(delta)
		weapon_c(delta)
	else:
		pam.clear_discombobulate_charge()
		can_hit = false
		_update_aim_arrow(_aim_dir)
		if stunned:
			pam.on_owner_stunned()
			_on_character_stunned()
	if combat_locked or stunned or not _apply_character_movement_override(delta):
		movement(delta, combat_locked or stunned)
	_sync_ability_charge_ui()

## Virtual character extension hooks (overridden cleanly by character subclasses).
func _get_ability_charge_display() -> Dictionary:
	return {"ratio": 1.0, "tint": Color.WHITE}

func _sync_ability_charge_ui() -> void: #ALSO HANDLES BAR
	if ability_charge_bar == null:
		ability_charge_bar = get_node_or_null("AbilityCharge") as TextureProgressBar
	if ability_charge_bar == null:
		return
	var info := _get_ability_charge_display()
	ability_charge_bar.value = clampf(float(info.get("ratio", 1.0)), 0.0, 1.0) * 100.0
	ability_charge_bar.tint_progress = info.get("tint", Color.WHITE) as Color

func start_despawn_drop() -> void:
	if _drop_despawning:
		return
	_drop_despawning = true
	_drop_vel_y = -945.0 # Matches Ball.drop_the_ball (-15.75 px/frame at 60fps)
	_drop_elapsed = 0.0
	combat_locked = true
	can_hit = false
	is_aiming_active = false
	velocity = Vector2.ZERO
	visible = true
	z_index = 25
	clear_gun_cursor_override()
	_clear_discombobulate_charge()
	_on_character_freeze()
	if collision_shape_2d != null:
		collision_shape_2d.set_deferred("disabled", true)
	if arrow != null:
		arrow.visible = false
	if weapon != null:
		weapon.visible = false
	if health_bar_ui != null:
		health_bar_ui.visible = false
	if ability_charge_bar != null:
		ability_charge_bar.visible = false

func _tick_despawn_drop(delta: float) -> void:
	_drop_elapsed += delta
	_drop_vel_y += (0.2 * WORLD_SCALE * 3600.0) * delta
	position.y += _drop_vel_y * delta
	if _drop_elapsed >= 1.75 or global_position.y > 1400.0:
		visible = false
		_drop_despawning = false

func _can_bat_swing() -> bool:
	return true

func _tick_character_ability(_delta: float) -> void:
	pass

func _apply_character_movement_override(_delta: float) -> bool:
	return false

func _on_character_round_reset() -> void:
	pass

func _on_character_freeze() -> void:
	pass

func _on_character_knockout() -> void:
	pass

func _on_character_stunned() -> void:
	pass

#region Input Helpers
func _get_player_input() -> PlayerInput:
	if CoopInput != null:
		return CoopInput.get_player(player_number)
	return null

func get_move_axis() -> float:
	var p_in := _get_player_input()
	if p_in != null and p_in.is_assigned():
		return p_in.get_move_x()
	return 0.0

func is_jump_just_pressed() -> bool:
	var p_in := _get_player_input()
	return p_in != null and p_in.JUMP != "" and Input.is_action_just_pressed(p_in.JUMP) 
	

func is_jump_pressed() -> bool:
		var p_in := _get_player_input()
		return p_in != null and (p_in.JUMP != "" and Input.is_action_pressed(p_in.JUMP)) 
		

func is_jump_just_released() -> bool: 
	var p_in := _get_player_input()
	return p_in != null and (p_in.JUMP != "" and Input.is_action_just_released(p_in.JUMP)) 
	


func is_hit_just_pressed() -> bool:
	var p_in := _get_player_input()
	return p_in != null and p_in.HIT != "" and Input.is_action_just_pressed(p_in.HIT)

func is_hit_pressed() -> bool:
	var p_in := _get_player_input()
	return p_in != null and p_in.HIT != "" and Input.is_action_pressed(p_in.HIT)

func is_ability_just_pressed() -> bool:
	var p_in := _get_player_input()
	return p_in != null and p_in.ABILITY != "" and Input.is_action_just_pressed(p_in.ABILITY)

func is_ability_pressed() -> bool:
	var p_in := _get_player_input()
	return p_in != null and p_in.ABILITY != "" and Input.is_action_pressed(p_in.ABILITY)

func is_ability_just_released() -> bool:
	var p_in := _get_player_input()
	return p_in != null and p_in.ABILITY != "" and Input.is_action_just_released(p_in.ABILITY)

func is_character_ability_just_pressed() -> bool:
	var p_in := _get_player_input()
	return p_in != null and p_in.CHARACTER_ABILITY != "" and Input.is_action_just_pressed(p_in.CHARACTER_ABILITY)

func is_character_ability_pressed() -> bool:
	var p_in := _get_player_input()
	return p_in != null and p_in.CHARACTER_ABILITY != "" and Input.is_action_pressed(p_in.CHARACTER_ABILITY)

func is_character_ability_just_released() -> bool:
	var p_in := _get_player_input()
	return p_in != null and p_in.CHARACTER_ABILITY != "" and Input.is_action_just_released(p_in.CHARACTER_ABILITY)

func get_interact_hint() -> String:
	var p_in := _get_player_input()
	return p_in.interact_hint if p_in != null and p_in.is_assigned() else "LMB"

func get_aim_direction() -> Vector2:
	var p_in := _get_player_input()
	if p_in != null and p_in.is_assigned():
		_aim_dir = p_in.get_aim_direction(global_position, get_global_mouse_position(), _aim_dir)
	return _aim_dir

func has_ability(ability_id: String) -> bool:
	return _get_ability_manager().has_ability(ability_id)

func get_ability_node(ability_id: String) -> Node:
	return _get_ability_manager().get_ability_node(ability_id)

func has_status(status_id: String) -> bool:
	return _get_ability_manager().has_status(status_id)

func get_active_statuses() -> Array:
	return _get_ability_manager().get_active_statuses()

func set_gun_cursor_active() -> void:
	_gun_cursor_epoch += 1
	if arrow != null and GUN_CURSOR_TEX != null:
		arrow.texture = GUN_CURSOR_TEX

func release_gun_cursor_after_delay(delay_sec: float = 1.0) -> void:
	_gun_cursor_epoch += 1
	var local_epoch := _gun_cursor_epoch
	if arrow != null and GUN_CURSOR_TEX != null:
		arrow.texture = GUN_CURSOR_TEX
	if delay_sec <= 0.0 or not is_inside_tree():
		_restore_arrow_cursor(local_epoch)
		return
	_await_gun_cursor_restore(local_epoch, delay_sec)

func _await_gun_cursor_restore(local_epoch: int, delay_sec: float) -> void:
	await get_tree().create_timer(delay_sec).timeout
	_restore_arrow_cursor(local_epoch)

func _restore_arrow_cursor(local_epoch: int) -> void:
	if not is_inside_tree() or local_epoch != _gun_cursor_epoch:
		return
	if arrow != null and ARROW_CURSOR_TEX != null:
		arrow.texture = ARROW_CURSOR_TEX

func clear_gun_cursor_override() -> void:
	_gun_cursor_epoch += 1
	if arrow != null and ARROW_CURSOR_TEX != null:
		arrow.texture = ARROW_CURSOR_TEX

func is_stunned() -> bool:
	return _get_ability_manager().is_stunned()

func get_opponent() -> Player:
	var target_num := 2 if player_number == 1 else 1
	var am := get_node_or_null("/root/AbilityManager")
	if am != null and am.has_method("get_player"):
		var opp_from_am = am.get_player(target_num)
		if opp_from_am is Player and opp_from_am != self and is_instance_valid(opp_from_am):
			return opp_from_am as Player
	for node in get_tree().get_nodes_in_group("Player"):
		if node is Player and node != self and is_instance_valid(node) and node.player_number == target_num:
			return node as Player
	for node in get_tree().get_nodes_in_group("Player"):
		if node is Player and node != self and is_instance_valid(node):
			return node as Player
	return null

func get_abilities() -> Array[AbilityNode]:
	return _get_ability_manager().get_abilities()

func get_active_ability() -> AbilityNode:
	return _get_ability_manager().get_active_ability()

func can_equip_ability(ability_id: String) -> Dictionary:
	return _get_ability_manager().can_equip_ability(ability_id)

func equip_ability(ability_id: String) -> Dictionary:
	return _get_ability_manager().equip_ability(ability_id)

func unequip_ability(ability_id: String) -> Dictionary:
	return _get_ability_manager().unequip_ability(ability_id)

func clear_abilities() -> void:
	_get_ability_manager().clear_abilities()

func recalculate_ability_stats() -> void:
	_get_ability_manager().recalculate_stats()

func _sync_hp_from_ability_stats(bonus_max_hp_val: float) -> void:
	var prev_max := max_hp
	max_hp = maxf(1.0, DEFAULT_BASE_HP + bonus_max_hp_val)
	if max_hp > prev_max:
		hp = minf(max_hp, hp + (max_hp - prev_max))
	else:
		hp = minf(hp, max_hp)
	hp_changed.emit(hp, max_hp)

func get_effective_speed() -> float:
	return _get_ability_manager().get_effective_speed(base_speed, METER_PX)

func get_effective_swing_mult() -> float:
	return _get_ability_manager().get_effective_swing_mult()

func arm_wall_slam_stun(stun_dur: float, watch_window: float = 0.9) -> void:
	_get_ability_manager().arm_wall_slam_stun(stun_dur, watch_window)
#endregion

#region Safe Getters
func get_inking() -> Inking:
	if _cached_inking != null and is_instance_valid(_cached_inking):
		return _cached_inking
	var nodes = get_tree().get_nodes_in_group("Inking")
	if nodes.size() > 0:
		_cached_inking = nodes[0] as Inking
		return _cached_inking
	return null

func get_ball() -> Ball:
	if _cached_ball != null and is_instance_valid(_cached_ball):
		return _cached_ball
	var nodes = get_tree().get_nodes_in_group("Ball")
	if nodes.size() > 0:
		_cached_ball = nodes[0] as Ball
		return _cached_ball
	for node in get_tree().get_nodes_in_group("Hitable"):
		if node is Ball:
			_cached_ball = node
			return _cached_ball
	return null

func get_dir_to_ball() -> Vector2:
	var b = get_ball()
	if b != null and is_instance_valid(b):
		var diff = b.global_position - global_position
		if diff.length_squared() > 0.001:
			return diff.normalized()
	return Vector2.LEFT if (sprite != null and sprite.flip_h) else Vector2.RIGHT
#endregion

func _clear_discombobulate_charge() -> void:
	if player_ability_manager != null:
		player_ability_manager.clear_discombobulate_charge()

func _update_aim_arrow(dir: Vector2) -> void:
	if arrow == null:
		return
	var show_arrow := not freeze and not ko_dead and not combat_locked
	arrow.visible = show_arrow
	if not show_arrow:
		return
	var aim := dir.normalized() if dir.length_squared() >= 0.001 else Vector2.RIGHT
	arrow.position = aim * aim_visual_length
	arrow.rotation = aim.angle() + PI * 0.5

func weapon_c(delta: float) -> void:
	var dir := get_aim_direction()
	weapon.rotation = lerp_angle(weapon.rotation, dir.angle(), delta * 12.0)
	_update_aim_arrow(dir)

	var pam := _get_ability_manager()
	var can_swing := _can_bat_swing()
	if is_aiming_active or not can_swing:
		pam.clear_discombobulate_charge()
		can_hit = false
		weapon.modulate = Color(1.0, 1.0, 1.0, 0.25) if not can_swing else Color.WHITE
		return

	var bat_cmd := pam.handle_bat_input(delta, cooldown_on, is_hit_just_pressed(), is_hit_pressed())
	if bool(bat_cmd.get("swing", false)):
		swing(bool(bat_cmd.get("charged", false)))

	if can_hit:
		_check_hit_targets(dir)

	if can_hit:
		weapon.modulate = Color.GRAY
	elif pam.is_discombobulate_charged():
		weapon.modulate = Color(1.0, 0.78, 0.35, 1.0)
	else:
		weapon.modulate = Color.WHITE

func swing(charged_discombobulate: bool = false) -> void:
	if cooldown_on or combat_locked or ko_dead or is_stunned() or not _can_bat_swing():
		return
	_swing_epoch += 1
	var local_epoch := _swing_epoch
	var swing_mult := get_effective_swing_mult()
	var hit_dir := get_aim_direction()
	weapon.rotation = hit_dir.angle()
	$Weapon/CPUParticles2D.restart()
	cooldown_on = true
	_hit_balls_this_swing.clear()
	_hit_opponent_this_swing = false
	animation_tree.anim_hit(-hit_dir)
	await get_tree().create_timer(0.05 / swing_mult).timeout
	if not is_inside_tree() or local_epoch != _swing_epoch or combat_locked or ko_dead or is_stunned():
		if local_epoch == _swing_epoch:
			_finish_swing(local_epoch)
		return
	can_hit = true
	velocity += -hit_dir * (120.0 * WORLD_SCALE)
	_check_hit_targets(hit_dir, charged_discombobulate)
	var total_cooldown := cooldown_time / swing_mult
	var active_window := minf(maxf(0.0, hit_time_frame), total_cooldown)
	var remaining_cd := maxf(0.0, total_cooldown - active_window)
	var tween = get_tree().create_tween()
	arrow.self_modulate = Color.BLACK
	tween.tween_property(arrow, "self_modulate", Color.WHITE, total_cooldown)
	if active_window > 0.0:
		await get_tree().create_timer(active_window).timeout
		if not is_inside_tree() or local_epoch != _swing_epoch:
			return
	_end_hit_window(local_epoch)
	if remaining_cd > 0.0:
		await get_tree().create_timer(remaining_cd).timeout
		if not is_inside_tree() or local_epoch != _swing_epoch:
			return
	_finish_swing(local_epoch)

func _end_hit_window(expected_epoch: int) -> void:
	if expected_epoch != _swing_epoch:
		return
	can_hit = false
	_hit_balls_this_swing.clear()
	_hit_opponent_this_swing = false
	_get_ability_manager().consume_current_swing_charged()

func _finish_swing(expected_epoch: int) -> void:
	if expected_epoch != _swing_epoch:
		return
	cooldown_on = false
	_end_hit_window(expected_epoch)

func _check_hit_targets(aim_dir: Vector2, charged_swing: bool = false) -> void:
	if not can_hit or weapon == null:
		return
	var pam := _get_ability_manager()
	var use_charged := charged_swing or pam.consume_current_swing_charged()
	var bodies := weapon.get_overlapping_bodies()
	for body in bodies:
		if not is_instance_valid(body):
			continue
		if body.is_in_group("Ball") and body.has_method("hit_ball") and not (body in _hit_balls_this_swing):
			_hit_balls_this_swing.append(body)
			var dir := aim_dir.normalized() if aim_dir.length_squared() >= 0.001 else (body.global_position - global_position).normalized()
			PvPManager.register_hit(player_number)
			body.hit_ball(dir, 0.1, self)
			pam.notify_bat_hit_ball(body, dir)
		elif body is Player and body != self and not _hit_opponent_this_swing and not body.ko_dead and PvPManager.last_hitter != 0:
			_hit_opponent_this_swing = true
			var opp := body as Player
			var hit_dir := aim_dir.normalized() if aim_dir.length_squared() >= 0.001 else (opp.global_position - global_position).normalized()
			var bat_dmg := AbilityCatalog.get_bat_damage(bat_power)
			var hit_info := {
				"damage": bat_dmg,
				"knockback": hit_dir * (95.0 * WORLD_SCALE),
				"dir": hit_dir,
				"charged_discombobulate": use_charged,
				"source": "bat",
			}
			pam.notify_bat_hit_opponent(opp, hit_info)
			opp.take_damage(float(hit_info["damage"]), self, hit_info["knockback"] as Vector2, "bat")

func movement(delta: float, lock_inputs: bool = false) -> void:
	var direction := 0.0 if lock_inputs else get_move_axis()
	var eff_speed := get_effective_speed()

	if direction != 0.0 and not is_on_floor():
		velocity.x = lerp(velocity.x, eff_speed * direction * airspeed_multiplier, 12.0 * delta)
	elif direction != 0.0:
		velocity.x = lerp(velocity.x, eff_speed * direction, 12.0 * delta)

	var slam_launched := player_ability_manager != null and player_ability_manager.is_wall_slam_armed()
	if is_on_floor() and velocity.length() > 2.0 and direction == 0.0 and not slam_launched:
		velocity.x = lerp(velocity.x, 0.0, slowdown_speed * delta)
		if abs(velocity.x) < .01:
			velocity.x = 0
	if not lock_inputs:
		if is_jump_just_pressed():
			buff_jump = 0.2
		if is_on_floor():
			coyote_time = 0.1
		if coyote_time > 0.0 and buff_jump > 0.0:
			animation_tree.jump_anim()
			jump_length = 0.2
			coyote_time = 0.0
			buff_jump = 0.0
			velocity.y -= jump_strength
		if is_jump_just_released():
			jump_length = 0.0
		if jump_length > 0.0 and is_jump_pressed():
			velocity.y -= (1400.0 * WORLD_SCALE) * delta
			jump_length -= delta
	else:
		buff_jump = 0.0
		jump_length = 0.0

	velocity.y += gravity * delta
	move_and_slide()

	if player_ability_manager != null and not ko_dead:
		var hit_wall := is_on_wall()
		var hit_normal := get_wall_normal() if hit_wall else Vector2.ZERO
		if not hit_wall:
			for ci in range(get_slide_collision_count()):
				var col := get_slide_collision(ci)
				if col != null and absf(col.get_normal().x) >= 0.45:
					hit_wall = true
					hit_normal = col.get_normal()
					break
		if player_ability_manager.check_wall_slam(hit_wall):
			modulate = Color(1.0, 0.92, 0.35, 1.0)
			var stun_tween := get_tree().create_tween()
			stun_tween.tween_property(self, "modulate", Color.WHITE, 0.25)
			var cam := get_node_or_null("/root/Camera")
			if cam != null and cam.has_method("add_trauma"):
				cam.add_trauma(0.45, -hit_normal * 8.0)

func _start_invince() -> void:
	_invince_epoch += 1
	var local_epoch := _invince_epoch
	invince = true
	await get_tree().create_timer(invince_time).timeout
	if not is_inside_tree() or local_epoch != _invince_epoch:
		return
	invince = false

func hit(direction: Vector2):
	if not invince and not ko_dead and not combat_locked:
		$SoundController/Ink2.play()
		var ink := get_inking()
		if ink != null:
			var damage_color := PvPManager.get_damage_ink_color(player_number)
			ink.splat_player(global_position, direction.normalized(), damage_color)
		modulate = Color("ff0000")
		var tween := get_tree().create_tween()
		tween.tween_property(self, "modulate", Color.WHITE, 0.5)
		velocity += direction
		_start_invince()

func on_ball_hit(amount: float, attacker: Player, impulse: Vector2, hit_dir: Vector2, source: String = "ball") -> bool:
	if invince or ko_dead or combat_locked:
		return false
	if not take_damage(amount, attacker, impulse, source):
		return false
	$SoundController/Ink2.play()
	var ink := get_inking()
	if ink != null:
		var damage_color := PvPManager.get_damage_ink_color(player_number)
		var dir := hit_dir.normalized() if hit_dir.length_squared() >= 0.001 else Vector2.UP
		ink.splat_player(global_position, dir, damage_color)
	if not ko_dead:
		_start_invince()
	return true

func take_damage(amount: float, attacker: Player = null, impulse: Vector2 = Vector2.ZERO, source: String = "generic") -> bool:
	if ko_dead or combat_locked or amount <= 0.0:
		return false
	if player_ability_manager != null and player_ability_manager.try_consume_aura_shield(source, amount):
		modulate = Color(0.65, 0.9, 1.0, 1.0)
		var shield_tween := get_tree().create_tween()
		shield_tween.tween_property(self, "modulate", Color.WHITE, 0.25)
		return false

	var before_hp := hp
	hp = maxf(0.0, hp - amount)
	var actual_dmg := before_hp - hp
	if actual_dmg > 0.0 and attacker != null and attacker != self and (source == "bat" or source == "saint_sword"):
		if PvPManager != null and PvPManager.has_method("record_bat_damage"):
			PvPManager.record_bat_damage(attacker.player_number, actual_dmg)
	velocity += impulse
	hp_changed.emit(hp, max_hp)
	modulate = Color("ff3030")
	var tween := get_tree().create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.25)

	if hp <= 0.0:
		_on_knockout(attacker, impulse, source)
	return true

func _on_knockout(attacker: Player, impulse: Vector2, source: String = "generic") -> void:
	if ko_dead:
		return
	ko_dead = true
	combat_locked = true
	can_hit = false
	clear_gun_cursor_override()
	_clear_discombobulate_charge()
	_on_character_knockout()
	is_aiming_active = false
	velocity = Vector2.ZERO
	if collision_shape_2d != null:
		collision_shape_2d.set_deferred("disabled", true)
	if source == "bat":
		var ink := get_inking()
		if ink != null:
			var damage_color := PvPManager.get_damage_ink_color(player_number)
			var burst_dir := impulse.normalized() if impulse.length_squared() >= 0.001 else Vector2.UP
			if ink.has_method("splat_ko"):
				ink.splat_ko(global_position, burst_dir, damage_color)
			else:
				ink.splat_player(global_position, burst_dir, damage_color)
	start_despawn_drop()
	var attacker_num := attacker.player_number if attacker != null else 0
	SignalBus.emit_signal("player_ko", player_number, attacker_num)
