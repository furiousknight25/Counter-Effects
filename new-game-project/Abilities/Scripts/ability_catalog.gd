class_name AbilityCatalog
extends Object

const METER_PX: float = 64.0
const CLOSE_RANGE_M: float = 3.5
const FAR_RANGE_M: float = 5.5
const CLOSE_RANGE_PX: float = CLOSE_RANGE_M * METER_PX
const FAR_RANGE_PX: float = FAR_RANGE_M * METER_PX
const POWER_METER_MIN: int = 0
const POWER_METER_MAX: int = 10

const BASE_BAT_DAMAGE: float = 5.0
const MAX_BAT_DAMAGE: float = 13.0
const MIN_BALL_SPEED_RAMP: float = 1.0
const MAX_BALL_SPEED_RAMP: float = 1.6
const BASE_BALL_DAMAGE: float = 12.0
const MAX_BALL_DAMAGE: float = 18.0
const MIN_BALL_INK_WIDTH_MULT: float = 1.0
const MAX_BALL_INK_WIDTH_MULT: float = 2.0 * 1.7

const MIN_BABY_BALL_SPEED_RAMP: float = 1.0
const MAX_BABY_BALL_SPEED_RAMP: float = 1.3
const BASE_BABY_BALL_DAMAGE: float = 6.0
const MAX_BABY_BALL_DAMAGE: float = 11.0
const BABY_BALL_INK_WIDTH_RATIO: float = 0.75

const ABILITY_ORDER: PackedStringArray = [
	"rule_of_three",
	"discombobulate",
	"dueling_pistol",
	"imposing_gaze",
	"ballboozle",
	"acrylic_wounds",
	"voyeur",
	"evil_eye",
	"baby_ball_boy",
	"insurmountable_aura",
]

const ABILITIES: Dictionary = {
	"rule_of_three": {
		"id": "rule_of_three",
		"name": "Rule of Three",
		"category": "BAT",
		"tier": 3,
		"slot_type": "passive",
		"bat_power_gain": 3,
		"ink_power_gain": 0,
		"bonus_bat_power": 0,
		"bonus_ink_power": 0,
		"cooldown": 0.0,
		"cooldown_min": 0.0,
		"statuses_inflicted": ["STREAK", "STUN"],
		"description": "Increases bat swing speed by 15%. Hitting the opponent adds a [STREAK] stack; at 3 stacks, afflicts [STUN] for 1.0s.",
		"icon_path": "res://assets/abilities/rule_of_three.PNG",
		"scene_path": "res://Abilities/Scenes/rule_of_three.tscn",
	},
	"discombobulate": {
		"id": "discombobulate",
		"name": "Discombobulate",
		"category": "BAT",
		"tier": 2,
		"slot_type": "passive",
		"bat_power_gain": 2,
		"ink_power_gain": 0,
		"bonus_bat_power": 0,
		"bonus_ink_power": 0,
		"cooldown": 0.0,
		"cooldown_min": 0.0,
		"statuses_inflicted": ["DISCOMBOBULATE", "STUN"],
		"description": "Increases move speed by 1m/s. Hold HIT >= 0.8s to charge [DISCOMBOBULATE]; releasing deals +5 damage and 2m (+10%/INK) knockback, stunning 1.0s on wall slam.",
		"icon_path": "res://assets/abilities/discombobulate.PNG",
		"scene_path": "res://Abilities/Scenes/discombobulate.tscn",
	},
	"dueling_pistol": {
		"id": "dueling_pistol",
		"name": "Dueling Pistol",
		"category": "BAT",
		"tier": 2,
		"slot_type": "active",
		"bat_power_gain": 3,
		"ink_power_gain": 0,
		"bonus_bat_power": 1,
		"bonus_ink_power": 0,
		"cooldown": 12.0,
		"cooldown_min": 7.0,
		"statuses_inflicted": [],
		"description": "Passive: +1 BAT power. Active (12s->7s CD by BAT): Hold to aim (pauses bat swings), release to fire an instant ink sniper line (1m thick). Deals 14 dmg + knockback and boosts hit balls 1.1x.",
		"icon_path": "res://assets/abilities/duelingpistol.PNG",
		"scene_path": "res://Abilities/Scenes/dueling_pistol.tscn",
	},
	"imposing_gaze": {
		"id": "imposing_gaze",
		"name": "Imposing Gaze",
		"category": "BAT",
		"tier": 1,
		"slot_type": "passive",
		"bat_power_gain": 1,
		"ink_power_gain": 0,
		"bonus_bat_power": 0,
		"bonus_ink_power": 0,
		"cooldown": 2.0,
		"cooldown_min": 2.0,
		"statuses_inflicted": [],
		"description": "Increases move speed by 0.5m/s. Staying within 3.5m of the opponent charges for 2.5s to deal 3.5->5 damage (by INK), then resets for 2.0s.",
		"icon_path": "res://assets/abilities/imposinggaze.PNG",
		"scene_path": "res://Abilities/Scenes/imposing_gaze.tscn",
	},
	"ballboozle": {
		"id": "ballboozle",
		"name": "Ballboozle",
		"category": "INK",
		"tier": 3,
		"slot_type": "active",
		"bat_power_gain": 0,
		"ink_power_gain": 3,
		"bonus_bat_power": 0,
		"bonus_ink_power": 0,
		"cooldown": 9.0,
		"cooldown_min": 9.0,
		"statuses_inflicted": ["BALL_BOY", "BOOZLED"],
		"description": "Active (9s CD): Gain [BALL_BOY]. Next bat hit sends the ball at 1.25x speed with [BOOZLED] (1 interior wall phase, +1 per hit; hitting opponent adds +6->+8 bonus dmg by INK).",
		"icon_path": "res://assets/abilities/ballboozle.PNG",
		"scene_path": "res://Abilities/Scenes/ballboozle.tscn",
	},
	"acrylic_wounds": {
		"id": "acrylic_wounds",
		"name": "Acrylic Wounds",
		"category": "INK",
		"tier": 2,
		"slot_type": "passive",
		"bat_power_gain": 0,
		"ink_power_gain": 2,
		"bonus_bat_power": 0,
		"bonus_ink_power": 0,
		"cooldown": 0.0,
		"cooldown_min": 0.0,
		"statuses_inflicted": ["WOUND"],
		"description": "Bat hits inflict [WOUND] for 3->6s (by INK), bleeding ink dollops of radius 2m (+10%/BAT) every 0.6s.",
		"icon_path": "res://assets/abilities/acrylic_wounds.PNG",
		"scene_path": "res://Abilities/Scenes/acrylic_wounds.tscn",
	},
	"voyeur": {
		"id": "voyeur",
		"name": "Voyeur",
		"category": "INK",
		"tier": 2,
		"slot_type": "passive",
		"bat_power_gain": 0,
		"ink_power_gain": 3,
		"bonus_bat_power": 0,
		"bonus_ink_power": 1,
		"cooldown": 0.0,
		"cooldown_min": 0.0,
		"statuses_inflicted": [],
		"description": "Passive: +1 INK power and double jump. When >= 5.5m from opponent, gain +0.3m/s speed every 0.5s up to +3.0m/s (10 stacks). Below 3.5m, lose 1 stack every 0.25s.",
		"icon_path": "res://assets/abilities/voyeur.PNG",
		"scene_path": "res://Abilities/Scenes/voyeur.tscn",
	},
	"evil_eye": {
		"id": "evil_eye",
		"name": "Evil Eye",
		"category": "INK",
		"tier": 1,
		"slot_type": "passive",
		"bat_power_gain": 0,
		"ink_power_gain": 1,
		"bonus_bat_power": 0,
		"bonus_ink_power": 0,
		"cooldown": 0.0,
		"cooldown_min": 0.0,
		"statuses_inflicted": ["JINX", "SLOW"],
		"description": "While opponent stands on your ink, inflict 1 [JINX] every 0.5s (5s decay). At 5 stacks, consume for 5->8 dmg (by INK) and 30% [SLOW] for 3.0s.",
		"icon_path": "res://assets/abilities/evileye.PNG",
		"scene_path": "res://Abilities/Scenes/evil_eye.tscn",
	},
	"baby_ball_boy": {
		"id": "baby_ball_boy",
		"name": "Baby Ball Boy",
		"category": "GENERIC",
		"tier": 3,
		"slot_type": "active",
		"bat_power_gain": 0,
		"ink_power_gain": 0,
		"bonus_bat_power": 0,
		"bonus_ink_power": 0,
		"cooldown": 14.0,
		"cooldown_min": 14.0,
		"statuses_inflicted": [],
		"description": "Active (14s CD): Channel for 2.0s (interruptible only by [STUN]) to summon a secondary Baby Ball for 7.0s (0.75x ink width, halved scaling stats, giggles on hit).",
		"icon_path": "res://assets/abilities/baby ball boy.PNG",
		"scene_path": "res://Abilities/Scenes/baby_ball_boy.tscn",
	},
	"insurmountable_aura": {
		"id": "insurmountable_aura",
		"name": "Insurmountable Aura",
		"category": "GENERIC",
		"tier": 2,
		"slot_type": "active",
		"bat_power_gain": 0,
		"ink_power_gain": 0,
		"bonus_bat_power": 0,
		"bonus_ink_power": 0,
		"cooldown": 30.0,
		"cooldown_min": 30.0,
		"statuses_inflicted": ["AURA"],
		"description": "Passive: +20 max HP. Active (30s CD): Grant [AURA], cleanse all debuffs, block new debuffs, and negate the next damage hit.",
		"icon_path": "res://assets/abilities/insurmountable aura.PNG",
		"scene_path": "res://Abilities/Scenes/insurmountable_aura.tscn",
	},
}

const STATUSES: Dictionary = {
	"STREAK": {
		"id": "STREAK",
		"name": "Streak",
		"is_debuff": true,
		"max_stacks": 3,
		"default_duration": 6.0,
		"icon_path": "res://assets/abilities/statuseffects/streak.PNG",
		"description": "At 3 stacks, triggers [STUN] for 1.0s.",
	},
	"STUN": {
		"id": "STUN",
		"name": "Stun",
		"is_debuff": true,
		"max_stacks": 1,
		"default_duration": 1.0,
		"icon_path": "res://assets/abilities/statuseffects/stun.PNG",
		"description": "Blocks movement, jumping, bat swings, and ability inputs.",
	},
	"WOUND": {
		"id": "WOUND",
		"name": "Wound",
		"is_debuff": true,
		"max_stacks": 1,
		"default_duration": 3.0,
		"icon_path": "res://assets/abilities/statuseffects/wounded.PNG",
		"description": "Periodically bleeds attacker's ink onto the arena.",
	},
	"JINX": {
		"id": "JINX",
		"name": "Jinx",
		"is_debuff": true,
		"max_stacks": 5,
		"default_duration": 5.0,
		"icon_path": "res://assets/abilities/statuseffects/jinx.PNG",
		"description": "At 5 stacks, bursts for damage and applies [SLOW].",
	},
	"SLOW": {
		"id": "SLOW",
		"name": "Slow",
		"is_debuff": true,
		"max_stacks": 1,
		"default_duration": 3.0,
		"icon_path": "",
		"description": "Reduces movement speed by 30%.",
	},
	"DISCOMBOBULATE": {
		"id": "DISCOMBOBULATE",
		"name": "Discombobulate",
		"is_debuff": false,
		"max_stacks": 1,
		"default_duration": -1.0,
		"icon_path": "res://assets/abilities/statuseffects/discombobulate.PNG",
		"description": "Next bat swing deals extra damage, heavy knockback, and wall-slam stun.",
	},
	"BALL_BOY": {
		"id": "BALL_BOY",
		"name": "Ball Boy",
		"is_debuff": false,
		"max_stacks": 1,
		"default_duration": -1.0,
		"icon_path": "",
		"description": "Next bat hit empowers the ball with 1.25x speed and [BOOZLED].",
	},
	"BOOZLED": {
		"id": "BOOZLED",
		"name": "Boozled",
		"is_debuff": true,
		"max_stacks": 99,
		"default_duration": -1.0,
		"icon_path": "",
		"description": "Ball phases through interior walls and damages opponents on contact.",
	},
	"AURA": {
		"id": "AURA",
		"name": "Aura",
		"is_debuff": false,
		"max_stacks": 1,
		"default_duration": -1.0,
		"icon_path": "res://assets/abilities/statuseffects/aura.PNG",
		"description": "Immune to debuffs and prevents the next incoming damage hit.",
	},
	"VOYEUR": {
		"id": "VOYEUR",
		"name": "Voyeur",
		"is_debuff": false,
		"max_stacks": 10,
		"default_duration": -1.0,
		"icon_path": "res://assets/abilities/statuseffects/voyeur.PNG",
		"description": "Grants +0.3m/s move speed per stack while far from the opponent.",
	},

}

static func scale_capped(base_val: float, cap_val: float, meter: int) -> float:
	var t := clampf(float(meter) / float(POWER_METER_MAX), 0.0, 1.0)
	return lerpf(base_val, cap_val, t)

static func scale_uncapped(base_val: float, meter: int) -> float:
	var m := clampi(meter, POWER_METER_MIN, POWER_METER_MAX)
	return base_val * (1.0 + 0.1 * float(m))

static func get_bat_damage(bat_power: int) -> float:
	return scale_capped(BASE_BAT_DAMAGE, MAX_BAT_DAMAGE, bat_power)

static func get_ball_speed_ramp(bat_power: int, is_baby: bool = false) -> float:
	if is_baby:
		return scale_capped(MIN_BABY_BALL_SPEED_RAMP, MAX_BABY_BALL_SPEED_RAMP, bat_power)
	return scale_capped(MIN_BALL_SPEED_RAMP, MAX_BALL_SPEED_RAMP, bat_power)

static func get_ball_damage(ink_power: int, is_baby: bool = false) -> float:
	if is_baby:
		return scale_capped(BASE_BABY_BALL_DAMAGE, MAX_BABY_BALL_DAMAGE, ink_power)
	return scale_capped(BASE_BALL_DAMAGE, MAX_BALL_DAMAGE, ink_power)

static func get_ball_ink_width_mult(ink_power: int, is_baby: bool = false) -> float:
	var mult := scale_capped(MIN_BALL_INK_WIDTH_MULT, MAX_BALL_INK_WIDTH_MULT, ink_power)
	return mult * (BABY_BALL_INK_WIDTH_RATIO if is_baby else 1.0)

static func get_ability_metadata(ability_id: String) -> Dictionary:
	if not ABILITIES.has(ability_id):
		return {}
	return (ABILITIES[ability_id] as Dictionary).duplicate(true)

static func get_all_abilities_metadata() -> Dictionary:
	return ABILITIES.duplicate(true)

static func get_status_metadata(status_id: String) -> Dictionary:
	if not STATUSES.has(status_id):
		return {}
	return (STATUSES[status_id] as Dictionary).duplicate(true)

static func get_all_statuses_metadata() -> Dictionary:
	return STATUSES.duplicate(true)

static func get_status_icon_path(status_id: String) -> String:
	if not STATUSES.has(status_id):
		return ""
	return String((STATUSES[status_id] as Dictionary).get("icon_path", ""))
