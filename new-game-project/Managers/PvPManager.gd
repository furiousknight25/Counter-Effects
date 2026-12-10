extends Node
## PvP Manager — Global Singleton
##
## Tracks per-round and cumulative scores for a PvP ink game.
##
## RULES:
##   P1 → hits ball → splats #EE9900 (Orange) ink | when P1 is hit → spawns #009384 (Teal) ink
##   P2 → hits ball → splats #009384 (Teal) ink   | when P2 is hit → spawns #EE9900 (Orange) ink
##
## At end-of-round evaluation the inking canvas counts pixels:
##   • P1 (#EE9900) pixel majority → P1 wins the round
##   • P2 (#009384) pixel majority → P2 wins the round
##
## Scores are exposed as global variables you can read from any script
## via  PvPManager.p1_score  /  PvPManager.p2_score  etc.

const P1_INK_COLOR : Color = Color("ee9900")
const P2_INK_COLOR : Color = Color("009384")

# ── Cumulative match scores (persist across rounds) ──────────────────────
var p1_score : int = 0        ## P1 (#EE9900 Orange)
var p2_score : int = 0        ## P2 (#009384 Teal)

# ── Current round result (set after each evaluation) ─────────────────────
var last_round_winner : int = 0   ## 0 = not evaluated yet, 1 = P1, 2 = P2
var round_number : int = 0

# ── Per-round & cumulative pixel counts (readable after evaluation) ──────
var last_white_pixels : int = 0   ## Alias for P1 round ink pixels
var last_black_pixels : int = 0   ## Alias for P2 round ink pixels
var last_p1_pixels : int = 0
var last_p2_pixels : int = 0
var p1_total_ink_pixels : int = 0
var p2_total_ink_pixels : int = 0
var p1_total_bat_damage : float = 0.0
var p2_total_bat_damage : float = 0.0

# ── Ball ownership tracking ──────────────────────────────────────────────
## Which player last hit the ball (1 or 2).  Defaults to 0 (nobody).
var last_hitter : int = 0

const WINS_TO_WIN_MATCH : int = 5
const MAX_ROUNDS : int = 9

const DEFAULT_CHARACTER_ID : String = "saint"
const CHARACTER_SCENES : Dictionary = {
	"saint": "res://Characters/Saint/saint.tscn",
	"cass": "res://Characters/Cass/cass.tscn",
}

var player_characters : Dictionary = {1: "saint", 2: "cass"}

func set_player_character(player_num: int, char_id: String) -> void:
	var key := char_id.strip_edges().to_lower()
	if not CHARACTER_SCENES.has(key):
		key = DEFAULT_CHARACTER_ID
	player_characters[player_num] = key

func get_player_character(player_num: int) -> String:
	return String(player_characters.get(player_num, DEFAULT_CHARACTER_ID if player_num != 2 else "cass"))

func get_character_scene_path(player_num: int) -> String:
	var char_id := get_player_character(player_num)
	return String(CHARACTER_SCENES.get(char_id, CHARACTER_SCENES[DEFAULT_CHARACTER_ID]))

# ── Shop turn tracking ──────────────────────────────────────────────────
## Which player gets to buy this shop visit (1 or 2). Set after each round.
## In Best-of-5, the round LOSER gets to shop so upgrades help them catch up.
var shop_turn : int = 0

# ── Helper: ink color for a given player hitting the ball ────────────────
## P1 hits → #EE9900 ink,  P2 hits → #009384 ink
static func get_hit_ink_color(player_num: int) -> Color:
	return P1_INK_COLOR if player_num == 1 else P2_INK_COLOR

## When a player is HIT (takes damage), the OPPOSITE color splats:
## P1 hit → #009384 ink,  P2 hit → #EE9900 ink
static func get_damage_ink_color(player_num: int) -> Color:
	return P2_INK_COLOR if player_num == 1 else P1_INK_COLOR

func get_round_loser() -> int:
	if last_round_winner == 1:
		return 2
	if last_round_winner == 2:
		return 1
	return 0

func is_match_over() -> bool:
	return p1_score >= WINS_TO_WIN_MATCH or p2_score >= WINS_TO_WIN_MATCH or round_number >= MAX_ROUNDS

func get_match_winner() -> int:
	if p1_score > p2_score:
		return 1
	if p2_score > p1_score:
		return 2
	return last_round_winner

# ── Round lifecycle ──────────────────────────────────────────────────────
func record_round_result(p1_pixels: int, p2_pixels: int, forced_winner_num: int = 0) -> void:
	last_white_pixels = p1_pixels
	last_black_pixels = p2_pixels
	last_p1_pixels = p1_pixels
	last_p2_pixels = p2_pixels
	p1_total_ink_pixels += maxi(0, p1_pixels)
	p2_total_ink_pixels += maxi(0, p2_pixels)
	round_number += 1

	if forced_winner_num == 1 or forced_winner_num == 2:
		last_round_winner = forced_winner_num
	elif p1_pixels >= p2_pixels:
		last_round_winner = 1
	else:
		last_round_winner = 2

	if last_round_winner == 1:
		p1_score += 1
	else:
		p2_score += 1

	# Catch-up rule: the round LOSER gets to buy from the shop.
	shop_turn = get_round_loser()
	SignalBus.score_updated.emit(p1_score, p2_score, round_number, shop_turn)

	print("[PvPManager] Round %d/%d — P1(#EE9900): %d (total=%d)  P2(#009384): %d (total=%d) → P%d wins!  Score: P1=%d  P2=%d  (P%d shops)" % [
		round_number, MAX_ROUNDS, p1_pixels, p1_total_ink_pixels, p2_pixels, p2_total_ink_pixels, last_round_winner, p1_score, p2_score, shop_turn
	])

func reset_match() -> void:
	p1_score = 0
	p2_score = 0
	round_number = 0
	last_round_winner = 0
	last_hitter = 0
	last_white_pixels = 0
	last_black_pixels = 0
	last_p1_pixels = 0
	last_p2_pixels = 0
	p1_total_ink_pixels = 0
	p2_total_ink_pixels = 0
	p1_total_bat_damage = 0.0
	p2_total_bat_damage = 0.0
	shop_turn = 0
	SignalBus.score_updated.emit(p1_score, p2_score, round_number, shop_turn)

func record_bat_damage(attacker_num: int, amount: float) -> void:
	if amount <= 0.0:
		return
	if attacker_num == 1:
		p1_total_bat_damage += amount
	elif attacker_num == 2:
		p2_total_bat_damage += amount

func get_player_bat_damage(player_num: int) -> float:
	if player_num == 1:
		return p1_total_bat_damage
	if player_num == 2:
		return p2_total_bat_damage
	return 0.0

func get_player_total_ink(player_num: int) -> int:
	if player_num == 1:
		return p1_total_ink_pixels
	if player_num == 2:
		return p2_total_ink_pixels
	return 0

func register_hit(player_num: int) -> void:
	last_hitter = player_num
