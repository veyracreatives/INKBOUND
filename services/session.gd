extends Node
## What the player chose to play (endless or a specific level) and scene switching.

const GAME := "res://scenes/main.tscn"
const LEVELS := "res://scenes/levels.tscn"
const HOUSE := "res://scenes/house.tscn"
const MENU := "res://scenes/menu.tscn"

var mode := "endless"
var level := 1
## World (house) shown on the level select screens.
var world := 0
## Set when a boss falls for the first time: the world select celebrates opening this world.
var celebrate_world := -1
## The level just won: {"level", "stars", "prev", "first"}; the house animates it on return.
var last_result := {}
## After the return animation, walk straight into the next level (the NEXT button).
var auto_next := false
## The daily page has greeted the player this app session.
var daily_shown := false


func is_level() -> bool:
	return mode == "level"


func play_endless() -> void:
	mode = "endless"
	Transition.go_to(GAME)


## Today's daily run: an endless run on the same world for everyone (Goals.daily_seed()).
func play_daily() -> void:
	mode = "daily"
	Transition.go_to(GAME)


func is_daily() -> bool:
	return mode == "daily"


func play_level(n: int) -> void:
	mode = "level"
	last_result = {}
	auto_next = false
	level = clampi(n, 1, Levels.COUNT)
	Transition.go_to(GAME)


## World select. Without a world it shows the house of the next level to play.
func open_levels(w: int = -1) -> void:
	world = w if w >= 0 else Levels.world_of(Save.unlocked_level())
	Transition.go_to(LEVELS)


## Inside a world's house, where its ten levels are picked.
func open_house(w: int) -> void:
	world = w
	Transition.go_to(HOUSE)


func open_menu() -> void:
	Transition.go_to(MENU)
