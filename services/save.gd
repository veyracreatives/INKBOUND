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
## Sound effects (separate from music).
var sound := true
## Volumes, 0..1 (0 = off): the music, sound effects and voices.
var music_volume := 1.0
var sfx_volume := 1.0
var voice_volume := 1.0
## Colour-blind help: a ✕ on red attacks.
var colorblind := false
## Musical roads: drawing plays a tune ("auto" = each world's songs, or a song id).
var road_music := true
var road_song := "auto"
## Race a see-through replay of your best run (endless) / today's best (daily).
var ghost_race := true
## Daily reminder notification, anonymous usage stats, and the language ("" = the phone's).
var reminder := true
var share_stats := true
var language := ""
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
## Shop: items bought (ids from Shop.ITEMS), the look in use per category, and ink drops
## spent. The spendable balance is total_drops - spent, so spending never lowers the
## lifetime total the leaderboards use.
var owned: Array = []
var equipped := {"inky": "", "ribbon": "", "track": "", "hat": "", "brush": "", "character": ""}
var spent := 0
## VIP (the Google Play subscription, kept up to date by Store): double ink to spend and
## a golden profile. bonus_drops is the extra ink VIP has earned (wallet only; the
## leaderboards count real pickups).
var vip := false
var bonus_drops := 0
## Daily rewards, missions, achievements and their counters (see services/goals.gd).
var goals := {}
## Which online account this progress belongs to ("" = guest progress, not yet claimed).
var save_owner := ""
## Failures in this app session only (not saved). Used by the narrator.
var session_fails := 0
## Admin (tester) mode, see Admin. Kept on this device only, never sent to the cloud.
var admin := false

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
		sound = bool(_cfg.get_value("settings", "sound", true))
		music_volume = float(_cfg.get_value("settings", "music_volume", 1.0 if music else 0.0))
		sfx_volume = float(_cfg.get_value("settings", "sfx_volume", 1.0 if sound else 0.0))
		voice_volume = float(_cfg.get_value("settings", "voice_volume", 1.0 if sound else 0.0))
		colorblind = bool(_cfg.get_value("settings", "colorblind", false))
		road_music = bool(_cfg.get_value("settings", "road_music", true))
		road_song = String(_cfg.get_value("settings", "road_song", "auto"))
		ghost_race = bool(_cfg.get_value("settings", "ghost_race", true))
		reminder = bool(_cfg.get_value("settings", "reminder", true))
		share_stats = bool(_cfg.get_value("settings", "share_stats", true))
		language = String(_cfg.get_value("settings", "language", ""))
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
		owned = Array(_cfg.get_value("shop", "owned", []))
		var eq: Dictionary = _cfg.get_value("shop", "equipped", {})
		for cat in equipped:
			equipped[cat] = String(eq.get(cat, ""))
		spent = int(_cfg.get_value("shop", "spent", 0))
		vip = bool(_cfg.get_value("shop", "vip", false))
		bonus_drops = int(_cfg.get_value("shop", "bonus_drops", 0))
		goals = _cfg.get_value("goals", "data", {})
		admin = bool(_cfg.get_value("dev", "admin", false))
	if equipped.ribbon == "":
		# Saves from before the shop: keep the scarf color picked in the old style menu.
		equipped.ribbon = Shop.OLD_SCARVES[clampi(scarf, 0, Shop.OLD_SCARVES.size() - 1)]
	if name_a < 0 or name_b < 0:
		reroll_name()
	apply_language()


func show_tutorial() -> bool:
	return tutorial_runs < TUTORIAL_RUNS


## Records a finished run. Returns true when it is a new personal best.
func submit_run(meters: int, drops: int) -> bool:
	runs += 1
	tutorial_runs += 1
	session_fails += 1
	total_drops += drops
	_vip_bonus(drops)
	var new_best := meters > best
	if new_best:
		best = meters
	_write()
	return new_best


## Highest level the player may start (one past their best finished level).
func unlocked_level() -> int:
	if admin:
		return Levels.COUNT
	var top := 0
	for k in level_stars:
		top = maxi(top, int(k))
	return mini(top + 1, Levels.COUNT)


## A level that wasn't finished: ink drops picked up still count toward the lifetime total.
func record_fail(drops: int) -> void:
	if drops > 0:
		total_drops += drops
		_vip_bonus(drops)
		_write()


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
	_vip_bonus(drops)
	if stars > stars_for(n):
		level_stars[n] = stars
	_write()


func scarf_color() -> Color:
	return Shop.color(equipped_id("ribbon"))


# ------------------------------------------------------------------ shop

## Ink drops the player can spend (VIP's extra ink included).
func ink_balance() -> int:
	if admin:
		return 999999
	return maxi(0, total_drops + bonus_drops - spent)


## Admin mode on or off (see Admin). Changes nothing else in the save.
func set_admin(on: bool) -> void:
	admin = on
	_write()


## VIP doubles the ink drops picked up (the extra goes to the wallet).
func _vip_bonus(drops: int) -> void:
	if vip and drops > 0:
		bonus_drops += drops


## Ink from rewards (daily, missions, achievements): wallet only, like VIP's bonus.
func add_bonus(ink: int) -> void:
	bonus_drops += maxi(0, ink)
	_write()


func write() -> void:
	_write()


func set_vip(on: bool) -> void:
	if vip != on:
		vip = on
		_write()


## Adds a paid look the player bought with money (from Store), optionally putting it on.
func grant(id: String, wear := true) -> void:
	if Shop.item(id).is_empty():
		return
	if not id in owned:
		owned.append(id)
	if wear:
		equipped[Shop.category_of(id)] = id
	_write()


func owns(id: String) -> bool:
	if admin and not Shop.item(id).is_empty():
		return true
	var page := Shop.sticker_page(id)
	if page >= 0:
		return Stickers.page_done(page)
	var boss := Shop.boss_unlock(id)
	if boss != "":
		var done: Dictionary = goals.get("duels", {})
		for m in Bosses.MODES:
			if done.get(Bosses.done_key(boss, m), false):
				return true
		return bool(done.get(boss, false))
	var earn := Shop.earned_by(id)
	if earn != "":
		# Earned by beating that boss on Nightmare.
		return bool((goals.get("duels", {}) as Dictionary).get(Bosses.done_key(earn, "nightmare"), false))
	return id in owned or (int(Shop.item(id).get("price", -1)) == 0 and not Shop.is_money(id))


## Buys an item with ink drops and puts it on. False if it can't be bought.
func buy(id: String) -> bool:
	var it := Shop.item(id)
	if it.is_empty() or owns(id) or Shop.is_money(id) or int(it.price) < 0 or ink_balance() < int(it.price):
		return false
	spent += int(it.price)
	owned.append(id)
	equipped[Shop.category_of(id)] = id
	_write()
	return true


## Puts on an owned item.
func equip(id: String) -> void:
	if owns(id):
		equipped[Shop.category_of(id)] = id
		_write()


## The item in use for a category, falling back to the free default.
func equipped_id(cat: String) -> String:
	var id := String(equipped.get(cat, ""))
	return id if id != "" and owns(id) and Shop.category_of(id) == cat else Shop.default_id(cat)


func _reset_shop() -> void:
	owned = []
	spent = 0
	bonus_drops = 0
	goals = {}
	equipped = {"inky": "", "ribbon": "", "track": "", "brush": ""}


func set_scarf(index: int) -> void:
	scarf = clampi(index, 0, SCARF_COLORS.size() - 1)
	_write()


func set_vibration(on: bool) -> void:
	vibration = on
	_write()


func set_narrator(on: bool) -> void:
	narrator = on
	_write()


func set_sound(on: bool) -> void:
	sound = on
	_write()


func set_music(on: bool) -> void:
	music = on
	_write()


## One of the volume sliders moved ("music", "sfx" or "voice"); 0 turns it off.
func set_volume(which: String, v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	match which:
		"music":
			var was := music
			music_volume = v
			music = v > 0.0
			if music != was:
				Music.refresh()
			else:
				Music.volumes_changed()
		"sfx":
			sfx_volume = v
			sound = v > 0.0 or voice_volume > 0.0
		"voice":
			voice_volume = v
			sound = v > 0.0 or sfx_volume > 0.0
	_write()


func set_road_music(on: bool) -> void:
	road_music = on
	_write()


func set_reminder(on: bool) -> void:
	reminder = on
	_write()


func set_share_stats(on: bool) -> void:
	share_stats = on
	_write()


## Languages the game is translated into (locale code -> its own name). "" = the phone's.
const LANGUAGES := {"": "Auto", "en": "English", "es": "Español", "pt": "Português", "fr": "Français",
	"de": "Deutsch", "id": "Bahasa Indonesia", "hi": "हिन्दी"}


func set_language(code: String) -> void:
	language = code
	_write()
	apply_language()


## Uses the chosen language, or the phone's when it's one we have (else English).
func apply_language() -> void:
	var code := language
	if code == "":
		code = OS.get_locale_language()
		if not LANGUAGES.has(code):
			code = "en"
	TranslationServer.set_locale(code)


func set_ghost_race(on: bool) -> void:
	ghost_race = on
	_write()


## Ghost runs live in their own small files (on this device only).
func save_ghost(kind: String, data: Dictionary) -> void:
	var f := FileAccess.open("user://ghost_%s.json" % kind, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))


func load_ghost(kind: String) -> Dictionary:
	var path := "user://ghost_%s.json" % kind
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


func set_road_song(id: String) -> void:
	road_song = id
	_write()


func set_colorblind(on: bool) -> void:
	colorblind = on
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
	_reset_shop()
	reroll_name()


func reset_tutorial() -> void:
	tutorial_runs = 0
	_write()


func vibrate(ms: int) -> void:
	if vibration:
		Input.vibrate_handheld(ms)


## Fight haptics: each kind is a pattern of pulses [ms, strength 0..1, pause after ms], so a
## parry is a crisp tick, a hit a heavy thump, and the final blow a rumble that builds.
const BUZZ := {
	"tap": [[10, 0.2, 0]],
	"parry": [[22, 0.45, 0]],
	"perfect": [[28, 0.85, 45], [18, 0.5, 0]],
	"thud": [[35, 0.6, 0]],
	"hit": [[90, 1.0, 50], [45, 0.55, 0]],
	"heavy": [[55, 1.0, 30], [120, 0.7, 0]],
	"phase": [[120, 0.7, 90], [160, 1.0, 0]],
	"finale_build": [[25, 0.15, 70], [25, 0.25, 70], [30, 0.35, 65], [30, 0.45, 60], [35, 0.55, 55], [35, 0.65, 50],
		[40, 0.75, 45], [45, 0.85, 0]],
	"finale_cut": [[200, 1.0, 0]],
	"finale_break": [[260, 1.0, 90], [160, 0.75, 90], [320, 0.5, 0]],
}


func buzz(kind: String) -> void:
	if not vibration or not BUZZ.has(kind):
		return
	var at := 0.0
	for step in BUZZ[kind]:
		var ms := int(step[0])
		var amp := float(step[1])
		if at <= 0.0:
			Input.vibrate_handheld(ms, amp)
		else:
			get_tree().create_timer(at, true, false, true).timeout.connect(func() -> void: Input.vibrate_handheld(ms, amp))
		at += (ms + int(step[2])) / 1000.0


## Progress that follows the player between devices.
func to_cloud() -> Dictionary:
	var ls := {}
	for k in level_stars:
		ls[str(k)] = int(level_stars[k])
	return {"best": best, "runs": runs, "total_drops": total_drops, "tutorial_runs": tutorial_runs,
		"scarf": scarf, "levels": ls, "name_a": name_a, "name_b": name_b, "avatar": avatar,
		"custom_name": custom_name, "claimed_key": claimed_key, "renamed_at": renamed_at,
		"owned": owned, "equipped": equipped, "spent": spent, "bonus_drops": bonus_drops, "goals": goals}


## Replaces this phone's progress with an account's cloud save (signing in to an account
## whose progress is already online, after another account used this phone).
func load_cloud(d: Dictionary) -> void:
	best = 0
	runs = 0
	total_drops = 0
	level_stars = {}
	_reset_shop()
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
		var eq: Dictionary = d.get("equipped", {})
		for cat in equipped:
			if String(eq.get(cat, "")) != "":
				equipped[cat] = String(eq[cat])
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
	# Purchases from either side are kept.
	for id in d.get("owned", []):
		if not String(id) in owned and not Shop.item(String(id)).is_empty():
			owned.append(String(id))
	spent = maxi(spent, int(d.get("spent", 0)))
	bonus_drops = maxi(bonus_drops, int(d.get("bonus_drops", 0)))
	_merge_goals(d.get("goals", {}), take_profile)
	var moved := JSON.stringify(before) != JSON.stringify(to_cloud())
	_write()
	return moved


## Goals from the cloud: achievements are combined, counters keep the higher value, and
## the daily streak / missions come from whichever side claimed most recently.
func _merge_goals(g: Variant, take_all: bool) -> void:
	if not g is Dictionary or (g as Dictionary).is_empty():
		return
	var c: Dictionary = g
	if take_all or goals.is_empty():
		goals = c.duplicate(true)
		return
	var ach: Array = goals.get("achievements", [])
	for a in c.get("achievements", []):
		if not a in ach:
			ach.append(a)
	goals["achievements"] = ach
	for k in ["missions_done", "best_streak", "daily_runs", "road_px"]:
		goals[k] = maxf(float(goals.get(k, 0)), float(c.get(k, 0))) if k == "road_px" \
			else maxi(int(goals.get(k, 0)), int(c.get(k, 0)))
	if int(c.get("claim_day", -1)) > int(goals.get("claim_day", -1)):
		goals["claim_day"] = c.claim_day
		goals["streak"] = c.get("streak", 0)
	if int(c.get("mission_day", -1)) > int(goals.get("mission_day", -1)):
		goals["mission_day"] = c.mission_day
		goals["missions"] = c.get("missions", [])
	# Boss duels won (on any device) and the story stay won / seen.
	var duels: Dictionary = goals.get("duels", {})
	var cd: Variant = c.get("duels", {})
	if cd is Dictionary:
		for k in cd:
			if cd[k]:
				duels[k] = true
	goals["duels"] = duels
	if c.get("story_seen", false):
		goals["story_seen"] = true
	var db: Dictionary = c.get("daily_best", {})
	var mine: Dictionary = goals.get("daily_best", {})
	if String(db.get("id", "")) > String(mine.get("id", "")) or (db.get("id", "") == mine.get("id", "")
			and int(db.get("meters", 0)) > int(mine.get("meters", 0))):
		goals["daily_best"] = db


func _write() -> void:
	_cfg.set_value("stats", "best", best)
	_cfg.set_value("stats", "runs", runs)
	_cfg.set_value("stats", "total_drops", total_drops)
	_cfg.set_value("stats", "tutorial_runs", tutorial_runs)
	_cfg.set_value("style", "scarf", scarf)
	_cfg.set_value("settings", "vibration", vibration)
	_cfg.set_value("settings", "narrator", narrator)
	_cfg.set_value("settings", "music", music)
	_cfg.set_value("settings", "sound", sound)
	_cfg.set_value("settings", "music_volume", music_volume)
	_cfg.set_value("settings", "sfx_volume", sfx_volume)
	_cfg.set_value("settings", "voice_volume", voice_volume)
	_cfg.set_value("settings", "colorblind", colorblind)
	_cfg.set_value("settings", "road_music", road_music)
	_cfg.set_value("settings", "road_song", road_song)
	_cfg.set_value("settings", "ghost_race", ghost_race)
	_cfg.set_value("settings", "reminder", reminder)
	_cfg.set_value("settings", "share_stats", share_stats)
	_cfg.set_value("settings", "language", language)
	_cfg.set_value("levels", "stars", level_stars)
	_cfg.set_value("profile", "name_a", name_a)
	_cfg.set_value("profile", "name_b", name_b)
	_cfg.set_value("profile", "avatar", avatar)
	_cfg.set_value("profile", "owner", save_owner)
	_cfg.set_value("profile", "custom_name", custom_name)
	_cfg.set_value("profile", "claimed_key", claimed_key)
	_cfg.set_value("profile", "renamed_at", renamed_at)
	_cfg.set_value("shop", "owned", owned)
	_cfg.set_value("shop", "equipped", equipped)
	_cfg.set_value("shop", "spent", spent)
	_cfg.set_value("shop", "vip", vip)
	_cfg.set_value("shop", "bonus_drops", bonus_drops)
	_cfg.set_value("dev", "admin", admin)
	_cfg.set_value("goals", "data", goals)
	_cfg.save(PATH)
	changed.emit()
