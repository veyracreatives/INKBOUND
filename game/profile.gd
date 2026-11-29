class_name Profile
extends RefCounted
## The player's public profile: a two-word name, an avatar color, and XP / level, which
## come from progress (so they follow the save between phones and can't drift apart).

## Names are only ever built from these lists (the save keeps two indexes), so nothing
## rude or personal can reach the leaderboards. Append new words at the end only.
const ADJECTIVES := [
	"Swift", "Brave", "Sneaky", "Jolly", "Mighty", "Sunny", "Cosmic", "Fuzzy",
	"Lucky", "Zippy", "Clever", "Bouncy", "Wild", "Happy", "Sparkly", "Dizzy",
	"Rapid", "Silly", "Bold", "Gentle", "Speedy", "Misty", "Frosty", "Blazing",
	"Shiny", "Quiet", "Giant", "Tiny", "Royal", "Magic", "Turbo", "Dapper",
]
const NOUNS := [
	"Inkling", "Fox", "Otter", "Comet", "Panda", "Quill", "Dragon", "Pebble",
	"Rocket", "Squid", "Owl", "Tiger", "Puffin", "Doodle", "Sprout", "Falcon",
	"Koala", "Wizard", "Ninja", "Pirate", "Cactus", "Muffin", "Badger", "Whale",
	"Robin", "Gecko", "Yeti", "Pixel", "Raccoon", "Meteor", "Lynx", "Bean",
]
## Avatar colors (Inky's ink in different paints).
const AVATARS := [
	Color("#3b7bff"), Color("#ff6a3d"), Color("#e8364f"), Color("#ffc93c"),
	Color("#3ccf7a"), Color("#a15cf0"), Color("#ff7ab8"), Color("#1fb5b0"),
]

## XP for each thing the player has done.
const XP_PER_DROP := 2
const XP_PER_STAR := 50
const XP_PER_RUN := 10


static func name_for(a: int, b: int) -> String:
	if a < 0 or b < 0:
		return "New Inkling"
	return "%s %s" % [ADJECTIVES[a % ADJECTIVES.size()], NOUNS[b % NOUNS.size()]]


static func avatar_color(i: int) -> Color:
	return AVATARS[clampi(i, 0, AVATARS.size() - 1)]


static func xp() -> int:
	return Save.total_drops * XP_PER_DROP + Save.total_stars() * XP_PER_STAR + Save.runs * XP_PER_RUN


## XP needed to go from level n to n + 1 (100, 160, 220, ...).
static func xp_to_next(n: int) -> int:
	return 100 + (n - 1) * 60


## {"level", "into" (XP inside this level), "need" (XP this level takes)}.
static func level_info(total: int) -> Dictionary:
	var n := 1
	var left := total
	while left >= xp_to_next(n):
		left -= xp_to_next(n)
		n += 1
	return {"level": n, "into": left, "need": xp_to_next(n)}


static func level() -> int:
	return int(level_info(xp())["level"])
