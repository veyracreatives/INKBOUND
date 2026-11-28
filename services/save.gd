extends Node
## Local save data and player settings. Offline-first: the phone's save is the
## source of truth. Cloud save (Play Games) will be layered on top later.

const PATH := "user://save.cfg"
const SCARF_COLORS := [
	Color("#ff6a3d"), Color("#e8364f"), Color("#ffc93c"),
	Color("#3ccf7a"), Color("#a15cf0"), Color("#ff7ab8"),
]
const TUTORIAL_RUNS := 3

var best := 0
var runs := 0
var total_drops := 0
## Finished runs that count toward the first-time tutorial ("Show tutorial again" resets it).
var tutorial_runs := 0
var scarf := 0
var vibration := true
var narrator := true
var music := true
## Best stars per finished level (level number -> 1..3).
var level_stars := {}
## Failures in this app session only (not saved). Used by the narrator.
var session_fails := 0

var _cfg := ConfigFile.new()


func _ready() -> void:
	if _cfg.load(PATH) == OK:
		best = int(_cfg.get_value("stats", "best", 0))
		runs = int(_cfg.get_value("stats", "runs", 0))
		total_drops = int(_cfg.get_value("stats", "total_drops", 0))
		tutorial_runs = int(_cfg.get_value("stats", "tutorial_runs", mini(runs, TUTORIAL_RUNS)))
		scarf = int(_cfg.get_value("style", "scarf", 0))
		vibration = bool(_cfg.get_value("settings", "vibration", true))
		narrator = bool(_cfg.get_value("settings", "narrator", true))
		music = bool(_cfg.get_value("settings", "music", true))
		var ls: Dictionary = _cfg.get_value("levels", "stars", {})
		for k in ls:
			level_stars[int(k)] = int(ls[k])


func show_tutorial() -> bool:
	return tutorial_runs < TUTORIAL_RUNS


## Records a finished run. Returns true when it is a new personal best.
func submit_run(meters: int, drops: int) -> bool:
	runs += 1
	tutorial_runs += 1
	session_fails += 1
	total_drops += drops
	var new_best := meters > best
	if new_best:
		best = meters
	_write()
	return new_best


## Highest level the player may start (one past their best finished level).
func unlocked_level() -> int:
	var top := 0
	for k in level_stars:
		top = maxi(top, int(k))
	return mini(top + 1, Levels.COUNT)


func stars_for(n: int) -> int:
	return int(level_stars.get(n, 0))


func total_stars() -> int:
	var s := 0
	for k in level_stars:
		s += int(level_stars[k])
	return s


## Records a finished level; keeps the best star count.
func record_level(n: int, stars: int) -> void:
	tutorial_runs += 1
	if stars > stars_for(n):
		level_stars[n] = stars
	_write()


func scarf_color() -> Color:
	return SCARF_COLORS[clampi(scarf, 0, SCARF_COLORS.size() - 1)]


func set_scarf(index: int) -> void:
	scarf = clampi(index, 0, SCARF_COLORS.size() - 1)
	_write()


func set_vibration(on: bool) -> void:
	vibration = on
	_write()


func set_narrator(on: bool) -> void:
	narrator = on
	_write()


func set_music(on: bool) -> void:
	music = on
	_write()


func reset_tutorial() -> void:
	tutorial_runs = 0
	_write()


func vibrate(ms: int) -> void:
	if vibration:
		Input.vibrate_handheld(ms)


func _write() -> void:
	_cfg.set_value("stats", "best", best)
	_cfg.set_value("stats", "runs", runs)
	_cfg.set_value("stats", "total_drops", total_drops)
	_cfg.set_value("stats", "tutorial_runs", tutorial_runs)
	_cfg.set_value("style", "scarf", scarf)
	_cfg.set_value("settings", "vibration", vibration)
	_cfg.set_value("settings", "narrator", narrator)
	_cfg.set_value("settings", "music", music)
	_cfg.set_value("levels", "stars", level_stars)
	_cfg.save(PATH)
