extends Node
## Local save data and player settings. Offline-first: the phone's save is always used,
## and when the player is signed in, Account mirrors the progress part to the cloud
## (see to_cloud() / merge_cloud()). Settings stay on each device.

## Emitted whenever progress or settings are written.
signal changed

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
## Default name: two word indexes into Profile.ADJECTIVES / Profile.NOUNS ("Brave Otter").
var name_a := -1
var name_b := -1
## A name the player typed ("" = use the default name above).
var custom_name := ""
## The unique leaderboard name this account has reserved online (names/<key>), "" if none.
var claimed_key := ""
## When the name was last changed by the player (unix seconds, 0 = never). Signed-in
## players may change it once a week.
var renamed_at := 0
var avatar := 0
## Which online account this progress belongs to ("" = guest progress, not yet claimed).
var save_owner := ""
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
		name_a = int(_cfg.get_value("profile", "name_a", -1))
		name_b = int(_cfg.get_value("profile", "name_b", -1))
		avatar = int(_cfg.get_value("profile", "avatar", 0))
		custom_name = String(_cfg.get_value("profile", "custom_name", ""))
		claimed_key = String(_cfg.get_value("profile", "claimed_key", ""))
		renamed_at = int(_cfg.get_value("profile", "renamed_at", 0))
		save_owner = String(_cfg.get_value("profile", "owner", ""))
		var ls: Dictionary = _cfg.get_value("levels", "stars", {})
		for k in ls:
			level_stars[int(k)] = int(ls[k])
	if name_a < 0 or name_b < 0:
		reroll_name()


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


## Records a finished level; keeps the best star count. Ink drops picked up count
## toward the player's lifetime total either way.
func record_level(n: int, stars: int, drops := 0) -> void:
	tutorial_runs += 1
	total_drops += drops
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


## A fresh random name ("Brave Otter").
func reroll_name() -> void:
	var a := name_a
	var b := name_b
	while a == name_a and b == name_b:
		a = randi() % Profile.ADJECTIVES.size()
		b = randi() % Profile.NOUNS.size()
	name_a = a
	name_b = b
	_write()


func set_save_owner(uid: String) -> void:
	save_owner = uid
	_write()


func set_avatar(index: int) -> void:
	avatar = clampi(index, 0, Profile.AVATARS.size() - 1)
	_write()


func player_name() -> String:
	return custom_name if custom_name != "" else default_name()


func default_name() -> String:
	return Profile.name_for(name_a, name_b)


## Sets the player's name. key is the reserved leaderboard name ("" while not reserved);
## changed_at is when the player changed it (0 when the game picked it).
func set_player_name(name: String, key: String, changed_at: int) -> void:
	custom_name = name
	claimed_key = key
	if changed_at > 0:
		renamed_at = changed_at
	_write()


## Wipes progress (stars, best, inks, runs) and the account's name, keeping settings and
## look. Used when signing out, so the next player on this phone starts clean.
func reset_progress() -> void:
	best = 0
	runs = 0
	total_drops = 0
	level_stars = {}
	save_owner = ""
	custom_name = ""
	claimed_key = ""
	renamed_at = 0
	reroll_name()


func reset_tutorial() -> void:
	tutorial_runs = 0
	_write()


func vibrate(ms: int) -> void:
	if vibration:
		Input.vibrate_handheld(ms)


## Progress that follows the player between devices.
func to_cloud() -> Dictionary:
	var ls := {}
	for k in level_stars:
		ls[str(k)] = int(level_stars[k])
	return {"best": best, "runs": runs, "total_drops": total_drops, "tutorial_runs": tutorial_runs,
		"scarf": scarf, "levels": ls, "name_a": name_a, "name_b": name_b, "avatar": avatar,
		"custom_name": custom_name, "claimed_key": claimed_key, "renamed_at": renamed_at}


## Replaces this phone's progress with an account's cloud save (signing in to an account
## whose progress is already online, after another account used this phone).
func load_cloud(d: Dictionary) -> void:
	best = 0
	runs = 0
	total_drops = 0
	level_stars = {}
	merge_cloud(d, true)


## Folds progress from the cloud into this device, keeping the best of both, so nothing
## earned on either side is lost. Returns true if anything here changed.
## With take_profile the cloud's name and look win (the account's own profile).
func merge_cloud(d: Dictionary, take_profile := false) -> bool:
	var before := to_cloud()
	if take_profile and int(d.get("name_a", -1)) >= 0 and int(d.get("name_b", -1)) >= 0:
		name_a = clampi(int(d["name_a"]), 0, Profile.ADJECTIVES.size() - 1)
		name_b = clampi(int(d["name_b"]), 0, Profile.NOUNS.size() - 1)
		avatar = clampi(int(d.get("avatar", 0)), 0, Profile.AVATARS.size() - 1)
		scarf = clampi(int(d.get("scarf", 0)), 0, SCARF_COLORS.size() - 1)
		custom_name = String(d.get("custom_name", ""))
		claimed_key = String(d.get("claimed_key", ""))
		renamed_at = int(d.get("renamed_at", 0))
	best = maxi(best, int(d.get("best", 0)))
	runs = maxi(runs, int(d.get("runs", 0)))
	total_drops = maxi(total_drops, int(d.get("total_drops", 0)))
	tutorial_runs = maxi(tutorial_runs, int(d.get("tutorial_runs", 0)))
	if scarf == 0:
		scarf = clampi(int(d.get("scarf", 0)), 0, SCARF_COLORS.size() - 1)
	var ls: Dictionary = d.get("levels", {})
	for k in ls:
		var n := int(k)
		level_stars[n] = maxi(int(level_stars.get(n, 0)), clampi(int(ls[k]), 0, 3))
	var moved := JSON.stringify(before) != JSON.stringify(to_cloud())
	_write()
	return moved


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
	_cfg.set_value("profile", "name_a", name_a)
	_cfg.set_value("profile", "name_b", name_b)
	_cfg.set_value("profile", "avatar", avatar)
	_cfg.set_value("profile", "owner", save_owner)
	_cfg.set_value("profile", "custom_name", custom_name)
	_cfg.set_value("profile", "claimed_key", claimed_key)
	_cfg.set_value("profile", "renamed_at", renamed_at)
	_cfg.save(PATH)
	changed.emit()
