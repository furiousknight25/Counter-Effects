extends Panel

const CARD_ID_SCENE := preload("res://UI/card_id.tscn")
const CIRCLE_ICON_TEX := preload("res://UI/circle.png")
const POWERBARS_TEX := preload("res://assets/UI/powerbars.PNG")
const BAT_BAR_COLOR := Color(0.9372549, 0.5058824, 0.15294118, 1.0)
const INK_BAR_COLOR := Color(0.2627451, 0.4627451, 0.88235295, 1.0)
const CARD_HALF_SIZE := Vector2(204.0, 275.0)
const POPUP_SCALE := 0.85
const SCREEN_SIZE := Vector2(1920.0, 1080.0)
const HOVER_POPUP_NAME := "SidebarHoverCardID"
const UNLIT_POINT_COLOR := Color(0.22, 0.24, 0.28, 0.65)

@export var player_num: int = 1

var player: Player = null
var _default_portrait: Texture2D = null
var _preview_bat_gain: int = 0
var _preview_ink_gain: int = 0
var _preview_pulse_time: float = 0.0
var _bat_preview_rect: ColorRect = null
var _ink_preview_rect: ColorRect = null

@onready var powerbars_tex: TextureRect = get_node_or_null("POWER/Powerbars") as TextureRect
@onready var bat_progress: ProgressBar = get_node_or_null("POWER/BatProgress") as ProgressBar
@onready var ink_progress: ProgressBar = get_node_or_null("POWER/InkProgress") as ProgressBar
@onready var bat_label: Label = get_node_or_null("POWER/BatValueLabel") as Label
@onready var ink_label: Label = get_node_or_null("POWER/InkValueLabel") as Label
@onready var ability_column: VBoxContainer = get_node_or_null("AbilityColumn") as VBoxContainer
@onready var player_icon: TextureRect = get_node_or_null("PlayerIcon") as TextureRect
@onready var point_circles: HBoxContainer = get_node_or_null("PointCircles") as HBoxContainer

@onready var controller: Control = $Controller
@onready var keyboard: Control = $Keyboard

func _ready() -> void:
	_ensure_powerbar_nodes()
	if player_icon != null:
		_default_portrait = player_icon.texture
		player_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		player_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_init_point_circles()
	if SignalBus != null and not SignalBus.score_updated.is_connected(_on_score_updated):
		SignalBus.score_updated.connect(_on_score_updated)
	if SignalBus != null and SignalBus.has_signal("shop_item_preview_changed") and not SignalBus.shop_item_preview_changed.is_connected(_on_shop_item_preview_changed):
		SignalBus.shop_item_preview_changed.connect(_on_shop_item_preview_changed)
	set_process(false)
	if PvPManager != null:
		_sync_point_circles(PvPManager.p1_score if player_num == 1 else PvPManager.p2_score)
	else:
		_sync_point_circles(0)
	if ability_column != null:
		if ability_column.has_signal("ability_hovered") and not ability_column.ability_hovered.is_connected(_on_ability_hovered):
			ability_column.ability_hovered.connect(_on_ability_hovered)
		if ability_column.has_signal("ability_unhovered") and not ability_column.ability_unhovered.is_connected(_on_ability_unhovered):
			ability_column.ability_unhovered.connect(_on_ability_unhovered)
	
	var am := get_node_or_null("/root/AbilityManager")
	if am != null:
		if not am.player_registered.is_connected(_on_player_registered):
			am.player_registered.connect(_on_player_registered)
		bind_player(am.get_player(player_num))
	else:
		_sync_bars(0, 0)
		_sync_abilities([])


func _get_or_create_hover_popup() -> Node:
	var host: Node = get_parent() if get_parent() != null else self
	var popup := host.get_node_or_null(HOVER_POPUP_NAME)
	if popup == null:
		popup = CARD_ID_SCENE.instantiate()
		popup.name = HOVER_POPUP_NAME
		if popup is CanvasItem:
			(popup as CanvasItem).z_index = 100
		if popup is Node2D:
			(popup as Node2D).scale = Vector2.ONE * POPUP_SCALE
		host.add_child(popup)
		if popup.has_method("clear_card"):
			popup.clear_card()
	return popup


func _on_ability_hovered(ability_data: Variant, slot_control: Control) -> void:
	var popup := _get_or_create_hover_popup()
	if popup == null:
		return
	popup.set_meta("active_slot", slot_control)
	if popup.has_method("set_ability"):
		popup.set_ability(ability_data)
	if popup is Node2D and slot_control != null:
		var slot_rect := slot_control.get_global_rect()
		var scaled_half := CARD_HALF_SIZE * POPUP_SCALE
		var place_right := slot_rect.get_center().x < (SCREEN_SIZE.x * 0.5)
		var px := (slot_rect.end.x + 16.0 + scaled_half.x) if place_right else (slot_rect.position.x - 16.0 - scaled_half.x)
		px = clampf(px, scaled_half.x + 8.0, SCREEN_SIZE.x - scaled_half.x - 8.0)
		var py := clampf(slot_rect.get_center().y, scaled_half.y + 16.0, SCREEN_SIZE.y - scaled_half.y - 16.0)
		(popup as Node2D).position = Vector2(px, py)


func _on_ability_unhovered(slot_control: Control) -> void:
	var host: Node = get_parent() if get_parent() != null else self
	var popup := host.get_node_or_null(HOVER_POPUP_NAME)
	if popup == null:
		return
	var active_slot: Variant = popup.get_meta("active_slot", null)
	if active_slot == null or active_slot == slot_control:
		popup.set_meta("active_slot", null)
		if popup.has_method("clear_card"):
			popup.clear_card()


func _on_player_registered(registered_player: Player) -> void:
	if registered_player != null and is_instance_valid(registered_player) and registered_player.player_number == player_num:
		bind_player(registered_player)


func bind_player(new_player: Player) -> void:
	if player == new_player and is_instance_valid(player):
		_sync_portrait()
		_sync_bars(player.bat_power, player.ink_power)
		_sync_abilities(player.owned_abilities)

		
		return

	if player != null and is_instance_valid(player):
		if player.power_changed.is_connected(_on_power_changed):
			player.power_changed.disconnect(_on_power_changed)
		if player.abilities_changed.is_connected(_on_abilities_changed):
			player.abilities_changed.disconnect(_on_abilities_changed)
		if player.tree_exiting.is_connected(_on_player_tree_exiting):
			player.tree_exiting.disconnect(_on_player_tree_exiting)

	player = new_player

	if player != null and is_instance_valid(player):
		if not player.power_changed.is_connected(_on_power_changed):
			player.power_changed.connect(_on_power_changed)
		if not player.abilities_changed.is_connected(_on_abilities_changed):
			player.abilities_changed.connect(_on_abilities_changed)
		if not player.tree_exiting.is_connected(_on_player_tree_exiting):
			player.tree_exiting.connect(_on_player_tree_exiting)
		_sync_portrait()
		_sync_bars(player.bat_power, player.ink_power)
		_sync_abilities(player.owned_abilities)
		var using_controller = CoopInput.get_player(player_num).is_controller()
		controller.visible = using_controller
		keyboard.visible = !using_controller
	else:
		_sync_portrait()
		_sync_bars(0, 0)
		_sync_abilities([])


func _on_player_tree_exiting() -> void:
	player = null
	_sync_portrait()
	_sync_bars(0, 0)
	_sync_abilities([])


func _on_power_changed(bat_power_val: int, ink_power_val: int) -> void:
	_sync_bars(bat_power_val, ink_power_val)


func _on_abilities_changed(abilities: Array) -> void:
	_sync_abilities(abilities)


func _sync_portrait() -> void:
	if player_icon == null:
		return
	if player != null and is_instance_valid(player) and player.hud_portrait != null:
		player_icon.texture = player.hud_portrait
	else:
		player_icon.texture = _default_portrait


func _ensure_powerbar_nodes() -> void:
	var power_root := get_node_or_null("POWER") as Control
	if power_root == null:
		return
	power_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	for legacy_name in ["BATBAR", "INKBAR"]:
		var old_node := power_root.get_node_or_null(legacy_name)
		if old_node != null:
			power_root.remove_child(old_node)
			old_node.queue_free()
	var old_sprite := get_node_or_null("Powerbars")
	if old_sprite != null:
		remove_child(old_sprite)
		old_sprite.queue_free()

	if powerbars_tex == null or not is_instance_valid(powerbars_tex):
		powerbars_tex = TextureRect.new()
		powerbars_tex.name = "Powerbars"
		powerbars_tex.texture = POWERBARS_TEX
		powerbars_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		powerbars_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		powerbars_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		power_root.add_child(powerbars_tex)

	bat_progress = _ensure_single_progress_bar(power_root, bat_progress, "BatProgress", BAT_BAR_COLOR)
	ink_progress = _ensure_single_progress_bar(power_root, ink_progress, "InkProgress", INK_BAR_COLOR)
	_bat_preview_rect = _ensure_preview_rect(bat_progress, _bat_preview_rect, "BatPreviewRect", BAT_BAR_COLOR)
	_ink_preview_rect = _ensure_preview_rect(ink_progress, _ink_preview_rect, "InkPreviewRect", INK_BAR_COLOR)
	bat_label = _ensure_single_value_label(power_root, bat_label, "BatValueLabel")
	ink_label = _ensure_single_value_label(power_root, ink_label, "InkValueLabel")


func _ensure_preview_rect(bar: ProgressBar, current: ColorRect, node_name: String, base_color: Color) -> ColorRect:
	if bar == null or not is_instance_valid(bar):
		return null
	if current != null and is_instance_valid(current):
		return current
	var existing := bar.get_node_or_null(node_name) as ColorRect
	if existing != null:
		return existing
	var rect := ColorRect.new()
	rect.name = node_name
	rect.color = base_color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.visible = false
	bar.add_child(rect)
	return rect


func _on_shop_item_preview_changed(target_player_num: int, bat_gain: int, ink_gain: int) -> void:
	if target_player_num != player_num:
		return
	set_power_preview(bat_gain, ink_gain)


func set_power_preview(bat_gain: int, ink_gain: int) -> void:
	_preview_bat_gain = maxi(0, bat_gain)
	_preview_ink_gain = maxi(0, ink_gain)
	_preview_pulse_time = 0.0
	_update_preview_bars()


func _update_preview_rect(bar: ProgressBar, rect: ColorRect, gain: int) -> bool:
	if bar == null or rect == null or not is_instance_valid(bar) or not is_instance_valid(rect):
		return false
	if gain <= 0:
		rect.visible = false
		return false
	var max_p := maxf(1.0, bar.max_value)
	var base_val := clampf(bar.value, 0.0, max_p)
	var target_val := clampf(base_val + float(gain), 0.0, max_p)
	if target_val <= base_val + 0.001:
		rect.visible = false
		return false
	var h := bar.size.y
	var y_bottom := h * (1.0 - base_val / max_p)
	var y_top := h * (1.0 - target_val / max_p)
	rect.position = Vector2(0.0, y_top)
	rect.size = Vector2(bar.size.x, maxf(0.0, y_bottom - y_top))
	rect.visible = true
	return true


func _update_preview_bars() -> void:
	var show_bat := _update_preview_rect(bat_progress, _bat_preview_rect, _preview_bat_gain)
	var show_ink := _update_preview_rect(ink_progress, _ink_preview_rect, _preview_ink_gain)
	var active := show_bat or show_ink
	set_process(active)
	if active:
		_apply_preview_pulse()


func _apply_preview_pulse() -> void:
	var t := 0.5 + 0.5 * sin(_preview_pulse_time * 7.0)
	if _bat_preview_rect != null and _bat_preview_rect.visible:
		_bat_preview_rect.color = BAT_BAR_COLOR.lerp(Color.WHITE, t)
	if _ink_preview_rect != null and _ink_preview_rect.visible:
		_ink_preview_rect.color = INK_BAR_COLOR.lerp(Color.WHITE, t)


func _process(delta: float) -> void:
	_preview_pulse_time += delta
	_apply_preview_pulse()


func _ensure_single_progress_bar(parent_node: Control, current: ProgressBar, node_name: String, fill_color: Color) -> ProgressBar:
	if current != null and is_instance_valid(current):
		return current
	var bar := ProgressBar.new()
	bar.name = node_name
	bar.z_index = 1
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.max_value = float(AbilityCatalog.POWER_METER_MAX)
	bar.step = 1.0
	bar.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = fill_color
	bar.add_theme_stylebox_override("fill", fill_sb)
	parent_node.add_child(bar)
	return bar


func _ensure_single_value_label(parent_node: Control, current: Label, node_name: String) -> Label:
	if current != null and is_instance_valid(current):
		return current
	var lbl := Label.new()
	lbl.name = node_name
	lbl.z_index = 2
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = "0"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ls := LabelSettings.new()
	ls.font_size = 54
	ls.outline_size = 6
	ls.outline_color = Color(0, 0, 0, 0.65)
	lbl.label_settings = ls
	parent_node.add_child(lbl)
	return lbl


func _sync_bars(bat_val: int, ink_val: int) -> void:
	var max_p := float(AbilityCatalog.POWER_METER_MAX)
	var bat_clamped := clampi(bat_val, 0, AbilityCatalog.POWER_METER_MAX)
	var ink_clamped := clampi(ink_val, 0, AbilityCatalog.POWER_METER_MAX)
	if bat_progress != null:
		bat_progress.max_value = max_p
		bat_progress.value = float(bat_clamped)
	if ink_progress != null:
		ink_progress.max_value = max_p
		ink_progress.value = float(ink_clamped)
	if bat_label != null:
		bat_label.text = str(bat_clamped)
	if ink_label != null:
		ink_label.text = str(ink_clamped)
	_update_preview_bars()


func _sync_abilities(abilities: Array) -> void:
	if ability_column != null and ability_column.has_method("update_abilities"):
		ability_column.update_abilities(abilities)

func _init_point_circles() -> void:
	if point_circles == null:
		point_circles = get_node_or_null("PointCircles") as HBoxContainer
	if point_circles == null:
		return
	for child in point_circles.get_children():
		child.queue_free()
	var total := PvPManager.WINS_TO_WIN_MATCH if PvPManager != null else 5
	for i in range(total):
		var icon := TextureRect.new()
		icon.texture = CIRCLE_ICON_TEX
		icon.custom_minimum_size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.self_modulate = UNLIT_POINT_COLOR
		point_circles.add_child(icon)

func _on_score_updated(p1_score: int, p2_score: int, _round_number: int, _shop_turn: int) -> void:
	_sync_point_circles(p1_score if player_num == 1 else p2_score)

func _sync_point_circles(score_val: int) -> void:
	if point_circles == null:
		return
	var active_col: Color = PvPManager.get_hit_ink_color(player_num) if PvPManager != null else Color("ee9900")
	var items := point_circles.get_children()
	for i in range(items.size()):
		var c := items[i] as CanvasItem
		if c != null:
			c.self_modulate = active_col if i < score_val else UNLIT_POINT_COLOR
