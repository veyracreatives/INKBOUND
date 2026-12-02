extends Node
## What the player chose to play (endless or a specific level) and scene switching.

const GAME := "res://scenes/main.tscn"
const LEVELS := "res://scenes/levels.tscn"
const HOUSE := "res://scenes/house.tscn"
const MENU := "res://scenes/menu.tscn"
const PLAY := "res://scenes/play_select.tscn"
const BOSS := "res://scenes/boss_select.tscn"
const DUEL := "res://scenes/duel.tscn"
const STORY := "res://scenes/story.tscn"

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
## The boss of the duel being played (Bosses.LIST id).
var duel_boss := "monk"
## Its difficulty ("easy", "medium"...; "" for bosses without difficulties).
var duel_mode := ""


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


## A friend's challenge: {"seed", "meters", "twist"} from Challenge.decode().
var challenge := {}


func play_challenge(c: Dictionary) -> void:
	mode = "challenge"
	challenge = c
	Transition.go_to(GAME)


func is_challenge() -> bool:
	return mode == "challenge"


func play_level(n: int) -> void:
	mode = "level"
	last_result = {}
	auto_next = false
	level = clampi(n, 1, Levels.COUNT)
	Transition.go_to(GAME)


## World select. Without a world it shows the house of the next level to play.
func open_levels(w: int = -1, fade := Color("#2f6fe4")) -> void:
	world = w if w >= 0 else Levels.world_of(Save.unlocked_level())
	Transition.go_to(LEVELS, fade)


## The "pick a book" screen after PLAY: Adventure or Boss Fights.
func open_play() -> void:
	Transition.go_to(PLAY)


## The Boss Fights book. The first time, the story of Inky and Elder Sumi plays first.
func open_boss(fade := Color("#2f6fe4")) -> void:
	if not Save.goals.get("story_seen", false):
		Transition.go_to(STORY, fade)
		return
	Transition.go_to(BOSS, fade)


## The Boss Fights story (again).
func open_story() -> void:
	Transition.go_to(STORY)


## A boss duel (dodge and parry), on a difficulty for bosses that have them.
func play_duel(id: String, m := "") -> void:
	duel_boss = id
	duel_mode = m
	Transition.go_to(DUEL, Color("#1a0f29"))


## Inside a world's house, where its ten levels are picked.
func open_house(w: int) -> void:
	world = w
	Transition.go_to(HOUSE)


## The character screen (pick who you play as).
func open_characters() -> void:
	Transition.go_to("res://scenes/characters.tscn")


func open_menu() -> void:
	Transition.go_to(MENU)
