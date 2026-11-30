class_name Bosses
extends RefCounted
## The Boss Fights book: each duel's boss and how it fights.
##   hp           - health (a critical hit takes CRIT_DAMAGE, a perfect parry PARRY_DAMAGE)
##   hearts       - hits Inky can take (default 3)
##   attacks      - attack kinds and how often (weights):
##                    balls (parry or dodge; any may come RED = dodge only):
##                      "stone", "orb" (fast), "shard" (ice), "spear" (slow, charged - a perfect
##                      parry sends it back for triple damage), "knives" (a quick flurry of
##                      ice knives down your lane: parry them in rhythm)
##                    zones (always RED - dodge out of the marked lanes):
##                      "laser", "quake" (ice spikes race along the ground), "hail" (icicles fall
##                      on the shadowed lanes)
##                    "volley" (three quick throws across the lanes)
##                    "snowball" (a giant snowball rolling down a lane), "barrage" (three of them)
##                    "sword" (a giant ice sword sweeping across EVERY lane: parry it - a perfect
##                    parry knocks it back into the boss), "double_sword" (one each way)
##   red_chance   - chance a ball comes glowing RED (can't be parried, dodge it)
##   interval     - seconds between attacks [min, max]
##   stone_time   - seconds a ball takes to reach Inky (orbs/knives faster, spears slower)
##   laser_warn   - seconds a laser's lane glows before it fires
##   zone_time    - seconds from a quake / hail starting until it strikes
##   knives       - knives in a flurry;  quake_lanes / hail_lanes - lanes a quake / hail covers
##   seeker       - chance a shard follows Inky's lane until halfway, then locks on
##   freeze       - seconds Inky stays frozen after a red ice hit (can't move or parry)
##   phase2       - below half health: a second phase ("BLIZZARD!") - faster attacks, a storm,
##                  and "phase2_attacks" join in (e.g. "avalanche": hail, then a quake)
##   lanes        - 3 (default) or 5
##   rage         - the second phase is RAGE: the screen turns red, attacks come faster and in
##                  combos, and gusts of wind shove Inky a lane (an arrow shows first)
##   ultimate     - at 15% health: ABSOLUTE ZERO - every lane freezes but one; survive it and
##                  the boss is stunned for a while, taking double damage
##   heart_drop   - every this many seconds an ink heart floats down a lane (catch it: +1 heart)
##   tutorial     - teaches the moves first (see LESSONS) and can't be lost
##   reward       - ink for the first win (per difficulty)
## Bosses with "modes" are played on a difficulty; each mode's values override the base.
## Pictures: assets/boss/<sprite>_<pose>.png (640x800) - poses idle, cast, hurt and,
## optionally, raise (wind-up for ground/sky attacks) and slam. "anchors" are the staff
## tip in each picture (attacks start there), "face"/"card" crop the picture for the HUD
## and the boss list, "scale" sizes the picture in the arena.
## "lines" are what the boss says (a list = one at random). Each is spoken from
## assets/voice/<id>_<key>_<n>.mp3 (made by tools/audio/make_voice.py); the training
## lessons from <id>_lesson_<n>.mp3.

const CRIT_DAMAGE := 34
const PARRY_DAMAGE := 6

const ORDER := ["monk", "ice", "boss_3", "boss_4", "boss_5"]
const MODES := ["easy", "medium", "nightmare"]
const MODE_NAMES := {"easy": "EASY", "medium": "MEDIUM", "nightmare": "NIGHTMARE"}
const MODE_COLORS := {"easy": Color("#3ccf7a"), "medium": Color("#ff9f2e"), "nightmare": Color("#c0263f")}

## Painted arenas (assets/arena/<id>.png, 720x1280): "stage" is the platform the boss
## stands on when far away, "path" the path's corners (far left, far right, near right,
## near left), in the painting's pixels.
const ARENAS := {
	"meadow": {"stage": Vector2(360, 412), "path": [Vector2(275, 440), Vector2(445, 440), Vector2(690, 1280), Vector2(30, 1280)]},
	"ice": {"stage": Vector2(360, 404), "path": [Vector2(292, 432), Vector2(428, 432), Vector2(735, 1280), Vector2(-15, 1280)]},
}

const LIST := {
	"monk": {
		"name": "ELDER SUMI", "title": "Master of Ink", "sprite": "monk", "hp": 100, "tutorial": true,
		"attacks": {"stone": 4, "orb": 3, "laser": 2, "volley": 1}, "red_chance": 0.22,
		"interval": [1.5, 2.3], "stone_time": 1.5, "laser_warn": 1.15,
		"reward": 150, "color": Color("#6b4fd8"), "arena": "meadow", "music": "boss",
		"anchors": {"cast": Vector2(390, 460)}, "face": Rect2(220, 220, 200, 200), "card": Rect2(130, 140, 380, 450),
		"lines": {"hit": ["Too slow, little one!", "Ho ho! Eyes open!"], "parried": ["Good!", "Well parried!"]},
	},
	"ice": {
		"name": "GLACIUS", "title": "The Ice Wizard", "sprite": "ice", "needs": "monk",
		"blurb": "Shards, knives, quakes and blizzards", "color": Color("#2f8fe0"), "arena": "ice",
		"music": "boss_ice", "scale": 1.2, "phase2": true,
		"anchors": {"idle": Vector2(433, 276), "cast": Vector2(342, 221), "raise": Vector2(386, 47),
			"slam": Vector2(414, 766), "hurt": Vector2(350, 306)},
		"face": Rect2(215, 285, 200, 200), "card": Rect2(110, 30, 420, 560),
		# What Inky says over the final blow (by difficulty).
		"finisher": {"easy": "Winter's over, Glacius.", "medium": "This ink... doesn't freeze.",
			"nightmare": "I never imagined this day would come..."},
		"lines": {
			"start": ["Little blot of ink... I'll freeze you solid!", "Winter has come for you, ink drop!"],
			"hit": ["Too slow!", "Brrr-illiant!", "Chilly, isn't it?", "Feel the frost!"],
			"parried": ["What?!", "Impossible!", "Lucky shot..."],
			"frozen": ["Stay... frozen!", "Hold still, little drop!"],
			"avalanche": "AVALANCHE!",
			"start_nightmare": "So... you seek my TRUE power. Then FREEZE, little drop!",
			"sword": ["Taste my blade!", "I'll cut you in two!"],
			"sword_back": ["My own blade?!", "You DARE?!"],
			"rage": "ENOUGH! Now you face my FURY!",
			"absolute": "ABSOLUTE... ZERO!",
			"stunned": "Impossible... my power...!",
			"won_nightmare": "Kneel before the eternal WINTER!",
			"lost_nightmare": "No... the ice... is cracking...!",
			"phase": "ENOUGH! Feel the BLIZZARD!",
			"low": "No... ink can't melt ice!",
			"won": "Winter... always... wins.",
			"lost": "The thaw... has come...",
		},
		"modes": {
			"easy": {
				"hp": 120, "hearts": 4, "reward": 200,
				"attacks": {"shard": 5, "knives": 3, "quake": 2, "hail": 2, "spear": 1},
				"phase2_attacks": {"shard": 3, "knives": 3, "quake": 3, "hail": 3, "spear": 2},
				"red_chance": 0.15, "interval": [1.5, 2.2], "stone_time": 1.35, "laser_warn": 1.2,
				"zone_time": 1.3, "knives": 2, "quake_lanes": 1, "hail_lanes": 1, "seeker": 0.0, "freeze": 0.0,
			},
			"medium": {
				"hp": 160, "hearts": 3, "reward": 350,
				"attacks": {"shard": 4, "knives": 3, "quake": 3, "hail": 3, "spear": 2},
				"phase2_attacks": {"shard": 3, "knives": 3, "quake": 3, "hail": 3, "spear": 2, "avalanche": 2},
				"red_chance": 0.25, "interval": [1.1, 1.7], "stone_time": 1.12, "laser_warn": 0.95,
				"zone_time": 1.05, "knives": 3, "quake_lanes": 2, "hail_lanes": 2, "seeker": 0.35, "freeze": 0.45,
			},
			"nightmare": {
				# 5 lanes, a long hard fight, the giant sword and snowballs, RAGE below half
				# health (gusts, double slashes, barrages) and Absolute Zero at 15%.
				"hp": 1400, "hearts": 3, "reward": 1000, "lanes": 5, "rage": true, "ultimate": true, "heart_drop": 32.0,
				"attacks": {"shard": 4, "knives": 3, "snowball": 3, "sword": 2, "quake": 3, "hail": 3, "spear": 2, "avalanche": 1},
				"phase2_attacks": {"shard": 3, "knives": 3, "snowball": 2, "barrage": 2, "sword": 2, "double_sword": 2, "quake": 3,
					"hail": 3, "spear": 2, "avalanche": 2},
				"red_chance": 0.3, "interval": [0.95, 1.45], "stone_time": 1.0, "laser_warn": 0.9, "zone_time": 1.25,
				"knives": 4, "quake_lanes": 2, "hail_lanes": 2, "seeker": 0.5, "freeze": 0.6, "sword_warn": 1.0,
			},
		},
	},
}

## The training lessons with Elder Sumi. A step with a "task" waits until the player has
## done it "count" times; the monk only uses "attack" during it.
const LESSONS := [
	{"say": "Ho ho, little one. You came! Your training starts now."},
	{"say": "Bosses won't sit still for your roads. To reach them, you must dodge and parry!"},
	{"say": "First, DODGE. Swipe left or right to hop lanes. Dodge my stones!", "task": "dodge", "count": 3, "attack": "stone"},
	{"say": "Nimble! Now PARRY. Tap the screen just before a stone hits you.", "task": "parry", "count": 3, "attack": "stone"},
	{"say": "The real secret: tap at the very LAST moment for a PERFECT PARRY. It flies right back at me!",
		"task": "perfect", "count": 2, "attack": "stone"},
	{"say": "My ink orbs are fast... but they can be parried too. Show me!", "task": "parry", "count": 2, "attack": "orb"},
	{"say": "Now the most important rule. Anything that glows RED can never be parried. Red means DODGE!",
		"task": "red", "count": 3, "attack": "red"},
	{"say": "Every dodge and parry brings you closer. Fill the bar and you'll land a CRITICAL HIT!"},
	{"say": "Now, show me everything you've learned. Spar with me!", "task": "spar"},
]
const LESSON_WIN := "Splendid! The bullies won't stand a chance. You're ready for the real bosses, little ink!"

const TASK_TEXT := {"dodge": "Dodge the stones", "parry": "Parry the attacks", "perfect": "Perfect parry",
	"red": "Dodge the RED attacks"}


## A boss's settings, with the chosen difficulty's values on top (no mode: its first one).
static func info(id: String, mode := "") -> Dictionary:
	var base: Dictionary = LIST.get(id, {})
	if not base.has("modes"):
		return base
	var modes: Dictionary = base.modes
	if mode == "" or not modes.has(mode):
		mode = String(modes.keys()[0])
	var d := base.duplicate()
	d.merge(modes[mode], true)
	d["mode"] = mode
	return d


static func exists(id: String) -> bool:
	return LIST.has(id)


static func has_modes(id: String) -> bool:
	return LIST.get(id, {}).has("modes")


## Can this difficulty be played yet? Locked modes are coming later; the next mode
## opens once the one before it is beaten.
static func mode_open(id: String, mode: String, done: Dictionary) -> bool:
	var modes: Dictionary = LIST.get(id, {}).get("modes", {})
	if not modes.has(mode) or modes[mode].get("locked", false):
		return false
	var i := MODES.find(mode)
	return i <= 0 or done.get(done_key(id, MODES[i - 1]), false)


## The boss can be fought once the duel it needs has been won.
static func boss_open(id: String, done: Dictionary) -> bool:
	var need := String(LIST.get(id, {}).get("needs", ""))
	return exists(id) and (need == "" or done.get(need, false) or _any_mode_done(need, done))


static func _any_mode_done(id: String, done: Dictionary) -> bool:
	for m in MODES:
		if done.get(done_key(id, m), false):
			return true
	return false


## Where a win is remembered in Save.goals.duels.
static func done_key(id: String, mode := "") -> String:
	return id if mode == "" else "%s_%s" % [id, mode]


## An arena's painting (null when there isn't one).
static func arena_texture(arena: String) -> Texture2D:
	var path := "res://assets/arena/%s.png" % arena
	if not _textures.has(path):
		_textures[path] = load(path) if arena != "" and ResourceLoader.exists(path) else null
	return _textures[path]


## Loaded once and kept: a texture loaded inside a draw call and then let go is freed
## straight away and shows up blank white.
static var _textures := {}


## A boss picture. A pose the boss has no picture for falls back to "cast", then "idle".
static func texture(id: String, pose: String) -> Texture2D:
	var sprite := String(LIST.get(id, {}).get("sprite", id))
	for p in [pose, "cast", "idle"]:
		var path := "res://assets/boss/%s_%s.png" % [sprite, p]
		if not _textures.has(path):
			_textures[path] = load(path) if ResourceLoader.exists(path) else null
		if _textures[path] != null:
			return _textures[path]
	return null
