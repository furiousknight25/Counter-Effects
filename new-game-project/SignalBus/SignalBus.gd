extends Node

#region GameStateManager Signals
@warning_ignore("unused_signal")
signal switch_scene(location : String)

@warning_ignore("unused_signal")
signal reset

@warning_ignore("unused_signal")
signal close

@warning_ignore("unused_signal")
signal final

@warning_ignore("unused_signal")
signal reset_ink(image : Image)
#endregion


#region Legacy Upgrade Signals (@deprecated — kept inert for scene/script compatibility)
@warning_ignore("unused_signal")
signal upgrade_player(upgrade : PlayerUpgrade, target_player_num : int)

@warning_ignore("unused_signal")
signal upgrade_ball(upgrade : BallUpgrade, target_player_num : int)

@warning_ignore("unused_signal")
signal switch_trail_color

@warning_ignore("unused_signal")
signal upgrade_taken(upgrade_name : String)

@warning_ignore("unused_signal")
signal remove_upgrades()
#endregion

#region Ability, HP & Combat Signals (Backend -> Frontend UI Hooks)
@warning_ignore("unused_signal")
signal player_ko(player_num: int, attacker_num: int)

# @deprecated Legacy Yin-Yang counter signal kept inert for script compatibility.
@warning_ignore("unused_signal")
signal round_end_tally_started

@warning_ignore("unused_signal")
signal ability_bought(player_num: int, ability_id: String)

@warning_ignore("unused_signal")
signal ability_sold(player_num: int, ability_id: String)

@warning_ignore("unused_signal")
signal shop_item_preview_changed(player_num: int, bat_gain: int, ink_gain: int)
#endregion


@warning_ignore("unused_signal")
signal ball_hit

## PvP: emitted when a specific player hits the ball (player_num = 1 or 2)
@warning_ignore("unused_signal")
signal ball_hit_by_player(player_num: int)

## PvP: emitted after round evaluation with the winner (1 = P1/white, 2 = P2/black)
@warning_ignore("unused_signal")
signal round_ended(winner: int)

## PvP / UI Hook: emitted whenever cumulative score, round number, or shop owner updates.
@warning_ignore("unused_signal")
signal score_updated(p1_score: int, p2_score: int, round_number: int, shop_turn: int)

## PvP / UI Hook: emitted when a player reaches the Best-of-5 win threshold.
@warning_ignore("unused_signal")
signal match_ended(winner: int)


@warning_ignore("unused_signal")
signal enable_door
