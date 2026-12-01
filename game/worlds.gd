class_name Worlds
extends RefCounted
## The ten worlds of the sketchbook and how they look at day, sunset and night.
## Island art for each world comes from tools/blender/make_islands.py.

const WORLD_METERS := 320.0
## Over the last stretch of a world the sky fades into the next one.
const BLEND_METERS := 45.0

const LIST := [
	{"id": "meadow", "title": "DOODLE MEADOW", "top": Color("#bfe8ff"), "bottom": Color("#e9d4ff"),
		"weather": "petals", "accent": Color("#3fae5a"), "road": Color(0.22, 0.2, 0.42, 0.5), "band": Color(1, 1, 0.9, 0.22)},
	{"id": "desert", "title": "CRAYON DESERT", "top": Color("#ffe3a6"), "bottom": Color("#ff9f7c"),
		"weather": "dust", "accent": Color("#f0892a"), "road": Color(0.42, 0.24, 0.12, 0.55), "band": Color(1, 0.95, 0.85, 0.25)},
	{"id": "frost", "title": "FROSTY PEAKS", "top": Color("#dcf1ff"), "bottom": Color("#a7b6ff"),
		"weather": "snow", "accent": Color("#3f8fe0"), "road": Color(0.3, 0.4, 0.62, 0.55), "band": Color(0.6, 0.75, 0.95, 0.22)},
	{"id": "lagoon", "title": "WATERCOLOR LAGOON", "top": Color("#a6f4ff"), "bottom": Color("#7cc0ff"),
		"weather": "bubbles", "accent": Color("#18b39a"), "road": Color(0.2, 0.3, 0.32, 0.5), "band": Color(1, 0.95, 0.78, 0.3)},
	{"id": "ember", "title": "EMBER VOLCANO", "top": Color("#6b3f7c"), "bottom": Color("#ff8b5e"),
		"weather": "embers", "accent": Color("#e0503a"), "road": Color(1.0, 0.82, 0.55, 0.75), "band": Color(1, 0.6, 0.3, 0.18)},
	# The later worlds each bring a hazard of their own (see Hazard and WorldGen).
	{"id": "candy", "title": "CANDY CLOUDS", "top": Color("#ffd1ec"), "bottom": Color("#c9f3ff"),
		"weather": "sprinkles", "accent": Color("#ff5fa8"), "road": Color(0.45, 0.2, 0.4, 0.5), "band": Color(1, 0.95, 1, 0.3),
		"hazard": "GUMDROPS", "hint": "Gumdrops swell and shrink - slip past when they're small!"},
	{"id": "haunted", "title": "HAUNTED HOLLOW", "top": Color("#3d2f6b"), "bottom": Color("#7fb8b0"),
		"weather": "wisps", "accent": Color("#8a6cf0"), "road": Color(0.88, 0.88, 1.0, 0.6), "band": Color(0.7, 1, 0.9, 0.16),
		"hazard": "GHOSTS", "hint": "Ghosts only hurt while you can see them - wait for them to fade!"},
	{"id": "clock", "title": "CLOCKWORK TOWN", "top": Color("#ffe9c2"), "bottom": Color("#d4b083"),
		"weather": "steam", "accent": Color("#c98a2e"), "road": Color(0.35, 0.22, 0.1, 0.55), "band": Color(1, 0.9, 0.7, 0.25),
		"hazard": "GEARS", "hint": "Gears chew up your ink - draw around their teeth!"},
	{"id": "storm", "title": "THUNDER SKIES", "top": Color("#5f6f9a"), "bottom": Color("#b9c3e0"),
		"weather": "rain", "accent": Color("#4a6cf0"), "road": Color(0.15, 0.18, 0.35, 0.55), "band": Color(0.85, 0.9, 1, 0.22),
		"hazard": "LIGHTNING", "hint": "When a cloud crackles, lightning strikes below it - keep your ink clear!"},
	{"id": "galaxy", "title": "STARLIGHT GALAXY", "top": Color("#120f3a"), "bottom": Color("#4b2a8a"),
		"weather": "stars", "accent": Color("#b07cff"), "road": Color(0.92, 0.88, 1.0, 0.65), "band": Color(0.8, 0.7, 1, 0.2),
		"hazard": "PLANETS", "hint": "Moons circle each planet - time your road between them!"},
]
const TIMES := ["DAY", "SUNSET", "NIGHT"]
const TIME_TINT := [Color(1, 1, 1), Color(1.0, 0.9, 0.84), Color(0.72, 0.76, 0.98)]


static func info(world: int) -> Dictionary:
	return LIST[world % LIST.size()]


static func id(world: int) -> String:
	return String(info(world)["id"])


## Sky gradient (top, bottom) for a world at a time of day.
static func sky(world: int, time: int) -> Array:
	var w := info(world)
	var top: Color = w["top"]
	var bottom: Color = w["bottom"]
	match time:
		1:
			top = top.lerp(Color("#ffb08a"), 0.45)
			bottom = bottom.lerp(Color("#ff74a8"), 0.45)
		2:
			top = top.lerp(Color("#232060"), 0.75)
			bottom = bottom.lerp(Color("#4b3a8c"), 0.6)
	return [top, bottom]
