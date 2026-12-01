class_name Levels
extends RefCounted
## Level mode: 100 hand-tuned-by-formula levels, 10 per world, a boss every 10th.

const COUNT := 100
const BOSS_EVERY := 10
const BOSSES := [
	{"name": "THE ERASER", "body": Color("#6a2fa0"), "shot": "stone", "shot_color": Color("#8d8aa0")},
	{"name": "CRAYON CRUSHER", "body": Color("#b0452f"), "shot": "crayon", "shot_color": Color("#3fa7ff")},
	{"name": "FROST SMUDGE", "body": Color("#3f55c0"), "shot": "snowball", "shot_color": Color("#ffffff")},
	{"name": "TIDE BLOT", "body": Color("#1f8790"), "shot": "coconut", "shot_color": Color("#7a5038")},
	{"name": "THE ERASER KING", "body": Color("#8a1f4c"), "shot": "fireball", "shot_color": Color("#ff8a2a")},
	{"name": "THE SOUR SMUDGE", "body": Color("#d9468a"), "shot": "gumball", "shot_color": Color("#ff5fa8")},
	{"name": "THE PHANTOM BLOT", "body": Color("#4a3a8a"), "shot": "pumpkin", "shot_color": Color("#ff8a2a")},
	{"name": "THE TICK-TOCK TYRANT", "body": Color("#8a5a2a"), "shot": "cog", "shot_color": Color("#c9a24a")},
	{"name": "THE STORM SCRIBBLE", "body": Color("#34408a"), "shot": "bolt", "shot_color": Color("#ffe14d")},
	{"name": "THE COSMIC ERASER", "body": Color("#2a1a5a"), "shot": "star", "shot_color": Color("#ffd86b")},
]


static func is_boss(n: int) -> bool:
	return n % BOSS_EVERY == 0


static func world_of(n: int) -> int:
	return int((n - 1) / BOSS_EVERY) % Worlds.LIST.size()


## Day for the first levels of a world, sunset after, night for the last two (and the boss).
static func time_of(n: int) -> int:
	var k := (n - 1) % BOSS_EVERY
	if k < 4:
		return 0
	return 1 if k < 8 else 2


## Islands to cross after the start island (the last one is the goal / boss arena).
static func islands(n: int) -> int:
	if is_boss(n):
		return 9
	return mini(5 + (n - 1) % BOSS_EVERY + int((n - 1) / BOSS_EVERY), 18)


static func difficulty(n: int) -> float:
	if n > 50:
		# The later worlds: their own hazard is the new challenge, so the classic ones ease off
		# at the start of each world and build back up through it.
		return 0.5 + 0.035 * ((n - 1) % BOSS_EVERY)
	return clampf((n - 1) / 45.0, 0.0, 0.85)


static func speed_bonus(n: int) -> float:
	return minf(n * 3.0, 150.0)


static func boss(n: int) -> Dictionary:
	return BOSSES[world_of(n)]


static func world_title(n: int) -> String:
	return String(Worlds.info(world_of(n))["title"])
