extends Node
## PvP Manager — Global Singleton
##
## Tracks per-round and cumulative scores for a PvP ink game.
##
## RULES:
##   P1 → hits ball → splats WHITE ink    | when P1 is hit → spawns BLACK ink
##   P2 → hits ball → splats BLACK ink    | when P2 is hit → spawns WHITE ink
##
## At end-of-round evaluation the inking canvas counts pixels:
##   • White pixel majority → P1 wins the round
##   • Black pixel majority → P2 wins the round
##
## Scores are exposed as global variables you can read from any script
## via  PvPManager.p1_score  /  PvPManager.p2_score  etc.

# ── Cumulative match scores (persist across rounds) ──────────────────────
var p1_score : int = 0        ## White-ink player
var p2_score : int = 0        ## Black-ink player

# ── Current round result (set after each evaluation) ─────────────────────
var last_round_winner : int = 0   ## 0 = not evaluated yet, 1 = P1, 2 = P2
var round_number : int = 0

# ── Per-round pixel counts (readable after evaluation) ───────────────────
var last_white_pixels : int = 0
var last_black_pixels : int = 0

# ── Ball ownership tracking ──────────────────────────────────────────────
## Which player last hit the ball (1 or 2).  Defaults to 0 (nobody).
var last_hitter : int = 0

const WINS_TO_WIN_MATCH : int = 5
const MAX_ROUNDS : int = 9

# ── Shop turn tracking ──────────────────────────────────────────────────
## Which player gets to buy this shop visit (1 or 2). Set after each round.
## In Best-of-5, the round LOSER gets to shop so upgrades help them catch up.
var shop_turn : int = 0

# ── Helper: ink color for a given player hitting the ball ────────────────
## P1 hits → WHITE ink,  P2 hits → BLACK ink
static func get_hit_ink_color(player_num: int) -> Color:
	return Color.WHITE if player_num == 1 else Color.BLACK

## When a player is HIT (takes damage), the OPPOSITE color splats:
## P1 hit → BLACK ink,  P2 hit → WHITE ink
static func get_damage_ink_color(player_num: int) -> Color:
	return Color.BLACK if player_num == 1 else Color.WHITE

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
func record_round_result(white_pixels: int, black_pixels: int, forced_winner_num: int = 0) -> void:
	last_white_pixels = white_pixels
	last_black_pixels = black_pixels
	round_number += 1

	if forced_winner_num == 1 or forced_winner_num == 2:
		last_round_winner = forced_winner_num
	elif white_pixels >= black_pixels:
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

	print("[PvPManager] Round %d/%d — White: %d  Black: %d → P%d wins!  Score: P1=%d  P2=%d  (P%d shops)" % [
		round_number, MAX_ROUNDS, white_pixels, black_pixels, last_round_winner, p1_score, p2_score, shop_turn
	])

func reset_match() -> void:
	p1_score = 0
	p2_score = 0
	round_number = 0
	last_round_winner = 0
	last_hitter = 0
	last_white_pixels = 0
	last_black_pixels = 0
	shop_turn = 0
	SignalBus.score_updated.emit(p1_score, p2_score, round_number, shop_turn)

func register_hit(player_num: int) -> void:
	last_hitter = player_num
