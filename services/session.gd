extends Node
## What the player chose to play (endless or a specific level) and scene switching.

const GAME := "res://scenes/main.tscn"
const LEVELS := "res://scenes/levels.tscn"
const MENU := "res://scenes/menu.tscn"

var mode := "endless"
var level := 1


func is_level() -> bool:
	return mode == "level"


func play_endless() -> void:
	mode = "endless"
	Transition.go_to(GAME)


func play_level(n: int) -> void:
	mode = "level"
	level = clampi(n, 1, Levels.COUNT)
	Transition.go_to(GAME)


func open_levels() -> void:
	Transition.go_to(LEVELS)


func open_menu() -> void:
	Transition.go_to(MENU)
