extends Control
## Arena-centered round tally pie chart + BigDots winner reveal + end-of-match stats panel.

const P1_INK := Color("ee9900")
const P2_INK := Color("009384")
const BLINK_PERIOD_SEC := 0.80

@onready var pie_chart: Control = get_node_or_null("ArenaRegion/PieChart") as Control
@onready var winner_banner: Label = get_node_or_null("ArenaRegion/WinnerBanner") as Label
@onready var final_stats_panel: PanelContainer = get_node_or_null("ArenaRegion/FinalStatsPanel") as PanelContainer
@onready var final_winner_label: Label = get_node_or_null("ArenaRegion/FinalStatsPanel/Margin/VBox/FinalWinnerLabel") as Label
@onready var final_score_label: Label = get_node_or_null("ArenaRegion/FinalStatsPanel/Margin/VBox/FinalScoreLabel") as Label
@onready var final_p1_total_label: Label = get_node_or_null("ArenaRegion/FinalStatsPanel/Margin/VBox/TotalsRow/FinalP1TotalLabel") as Label
@onready var final_p2_total_label: Label = get_node_or_null("ArenaRegion/FinalStatsPanel/Margin/VBox/TotalsRow/FinalP2TotalLabel") as Label
@onready var final_pie_chart: Control = get_node_or_null("ArenaRegion/FinalStatsPanel/Margin/VBox/FinalPieChart") as Control

var _inking: Node = null
var _blinking: bool = false
var _blink_elapsed: float = 0.0
var _final_blinking: bool = false
var _final_blink_elapsed: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide_all()

	if SignalBus != null:
		if not SignalBus.reset.is_connected(_on_signal_reset):
			SignalBus.reset.connect(_on_signal_reset)
		if not SignalBus.reset_ink.is_connected(_on_reset_ink):
			SignalBus.reset_ink.connect(_on_reset_ink)
		if not SignalBus.switch_scene.is_connected(_on_switch_scene):
			SignalBus.switch_scene.connect(_on_switch_scene)
		if not SignalBus.final.is_connected(_on_final_signal):
			SignalBus.final.connect(_on_final_signal)

	call_deferred("_bind_inking")


func _bind_inking() -> void:
	var nodes := get_tree().get_nodes_in_group("Inking")
	if nodes.is_empty():
		return
	var ink := nodes[0]
	if _inking == ink:
		return
	_inking = ink
	if ink.has_signal("tally_started") and not ink.is_connected("tally_started", _on_tally_started):
		ink.connect("tally_started", _on_tally_started)
	if ink.has_signal("tally_progress") and not ink.is_connected("tally_progress", _on_tally_progress):
		ink.connect("tally_progress", _on_tally_progress)
	if ink.has_signal("tally_revealed") and not ink.is_connected("tally_revealed", _on_tally_revealed):
		ink.connect("tally_revealed", _on_tally_revealed)


func _process(delta: float) -> void:
	if _blinking and winner_banner != null:
		_blink_elapsed += delta
		var phase := fposmod(_blink_elapsed, BLINK_PERIOD_SEC) / BLINK_PERIOD_SEC
		winner_banner.visible = phase < 0.62
	if _final_blinking and final_winner_label != null:
		_final_blink_elapsed += delta
		var f_phase := fposmod(_final_blink_elapsed, BLINK_PERIOD_SEC) / BLINK_PERIOD_SEC
		final_winner_label.visible = f_phase < 0.62


func hide_round_tally() -> void:
	_blinking = false
	_blink_elapsed = 0.0
	if pie_chart != null:
		pie_chart.visible = false
	if winner_banner != null:
		winner_banner.visible = false


func hide_all() -> void:
	hide_round_tally()
	_final_blinking = false
	_final_blink_elapsed = 0.0
	if final_stats_panel != null:
		final_stats_panel.visible = false


func _on_signal_reset() -> void:
	hide_round_tally()
	if PvPManager != null and not PvPManager.is_match_over():
		_final_blinking = false
		if final_stats_panel != null:
			final_stats_panel.visible = false


func _on_reset_ink(_image: Image) -> void:
	hide_round_tally()


func _on_switch_scene(_location: String) -> void:
	hide_round_tally()


func _on_tally_started(p1_px: int, p2_px: int, _predicted_winner: int) -> void:
	_final_blinking = false
	if final_stats_panel != null:
		final_stats_panel.visible = false
	_blinking = false
	_blink_elapsed = 0.0
	if winner_banner != null:
		winner_banner.visible = false
	if pie_chart != null:
		pie_chart.visible = true
		if pie_chart.has_method("set_values"):
			pie_chart.set_values(float(p1_px), float(p2_px), 0.0)


func _on_tally_progress(progress: float, p1_px: int, p2_px: int) -> void:
	if pie_chart != null and pie_chart.has_method("set_values"):
		pie_chart.set_values(float(p1_px), float(p2_px), progress)


func _on_tally_revealed(winner_num: int, p1_px: int, p2_px: int) -> void:
	if pie_chart != null:
		if pie_chart.has_method("set_values"):
			pie_chart.set_values(float(p1_px), float(p2_px), 1.0)
		pie_chart.visible = false
	if winner_banner != null:
		var win_col := P1_INK if winner_num == 1 else P2_INK
		winner_banner.text = "PLAYER %d WINS" % winner_num
		winner_banner.add_theme_color_override("font_color", win_col)
		winner_banner.visible = true
	_blinking = true
	_blink_elapsed = 0.0


func _on_final_signal() -> void:
	var win := PvPManager.get_match_winner() if PvPManager != null else 1
	_show_final_stats(win)


func _show_final_stats(winner_num: int) -> void:
	hide_round_tally()
	if final_stats_panel == null:
		return
	var p1_total := PvPManager.p1_total_ink_pixels if PvPManager != null else 0
	var p2_total := PvPManager.p2_total_ink_pixels if PvPManager != null else 0
	var p1_pts := PvPManager.p1_score if PvPManager != null else 0
	var p2_pts := PvPManager.p2_score if PvPManager != null else 0
	var win_col := P1_INK if winner_num == 1 else P2_INK

	if final_winner_label != null:
		final_winner_label.text = "PLAYER %d WINS" % maxi(1, winner_num)
		final_winner_label.add_theme_color_override("font_color", win_col)
		final_winner_label.visible = true
	if final_score_label != null:
		final_score_label.text = "ROUNDS: %d - %d" % [p1_pts, p2_pts]
	if final_p1_total_label != null:
		final_p1_total_label.text = "P1 TOTAL INK\n%d px" % p1_total
	if final_p2_total_label != null:
		final_p2_total_label.text = "P2 TOTAL INK\n%d px" % p2_total
	if final_pie_chart != null and final_pie_chart.has_method("set_values"):
		final_pie_chart.set_values(float(p1_total), float(p2_total), 1.0)

	final_stats_panel.visible = true
	_final_blinking = true
	_final_blink_elapsed = 0.0
