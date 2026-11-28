class_name Worlds
extends RefCounted
## The five worlds of the sketchbook and how they look at day, sunset and night.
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
