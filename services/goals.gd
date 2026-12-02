extends Node
## Daily rewards (a 7-day login streak), daily missions, the daily run and achievements.
## Progress lives in Save (so it syncs with the account); rewards go to the ink wallet as
## bonus ink, so the leaderboards still count real pickups only.
##
## The game reports each finished run with run_finished(); everything else is checked
## from the save. New achievements and finished missions pop up as a banner at the top.

signal changed

const STREAK_REWARDS := [20, 30, 40, 60, 80, 100, 250]

## kind: [targets...], [rewards...] (same order). "daily" has one target.
const MISSIONS := {
	"ink": {"targets": [30, 50, 80], "rewards": [30, 40, 60], "text": "Collect %d ink drops"},
	"levels": {"targets": [1, 2, 3], "rewards": [30, 40, 60], "text": "Finish %d levels"},
	"endless_m": {"targets": [150, 250, 400], "rewards": [30, 45, 60], "text": "Reach %d m in one endless run"},
	"stars": {"targets": [3, 6], "rewards": [30, 50], "text": "Earn %d stars in levels"},
	"islands": {"targets": [15, 30, 50], "rewards": [30, 40, 60], "text": "Connect %d islands"},
	"runs": {"targets": [2, 3], "rewards": [25, 35], "text": "Play %d endless runs"},
	"daily": {"targets": [1], "rewards": [40], "text": "Play today's daily run"},
}

## id: [name, how to get it, ink reward, icon]. Order is the order shown.
const ACHIEVEMENTS := [
	["first_level", "First Steps", "Finish level 1", 20, "flag"],
	["boss_1", "Boss Buster", "Beat the first boss", 100, "crown"],
	["world_3", "Explorer", "Reach the third world", 150, "flag"],
	["boss_all", "Champion", "Beat all 5 bosses", 500, "crown"],
	["stars_30", "Star Collector", "Earn 30 stars", 100, "star"],
	["stars_all", "Superstar", "Earn all 150 stars", 500, "star"],
	["ink_500", "Ink Saver", "Collect 500 ink drops", 50, "drop"],
	["ink_2500", "Ink Hoarder", "Collect 2,500 ink drops", 150, "drop"],
	["ink_10000", "Ink Tycoon", "Collect 10,000 ink drops", 400, "drop"],
	["endless_300", "Long Road", "Reach 300 m in endless", 60, "road"],
	["endless_1000", "Marathon", "Reach 1,000 m in endless", 250, "road"],
	["runs_25", "Never Give Up", "Play 25 endless runs", 80, "heart"],
	["road_10k", "Road Builder", "Draw 10 km of road", 200, "pencil"],
	["streak_7", "Every Day", "Claim 7 daily rewards in a row", 150, "calendar"],
	["missions_20", "Go-Getter", "Finish 20 daily missions", 150, "check"],
	["daily_5", "Daily Racer", "Play 5 daily runs", 80, "clock"],
	["level_10", "Rising Star", "Reach player level 10", 100, "level"],
	["shopper", "New Look", "Buy something in the shop", 30, "bag"],
]

var _banner: GoalBanner


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_banner = GoalBanner.new()
	layer.add_child(_banner)
	Save.changed.connect(_on_save_changed)
	_ensure_missions.call_deferred()


# ------------------------------------------------------------------ days

## Today's number in the player's own time zone (days since 1970).
static func local_day() -> int:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	return int(floor((Time.get_unix_time_from_system() + bias * 60.0) / 86400.0))


## Today's date in UTC as "20261130": the daily run is the same for everyone worldwide.
static func daily_id() -> String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system())).replace("-", "")


static func daily_seed() -> int:
	return (int(daily_id()) * 7919 + 13) & 0x7FFFFFFF


## Each day's run has a twist (index into TWISTS, never 0 for the daily).
const TWISTS := [
	{"id": "", "name": "CLASSIC", "text": "A regular endless run."},
	{"id": "forks", "name": "FORK FRENZY", "text": "Paths split all the time. Pick wisely!"},
	{"id": "bridges", "name": "TILE TIME", "text": "Piano-tile bridges everywhere!"},
	{"id": "critters", "name": "CRITTER DAY", "text": "Lots of lost critters to rescue!"},
	{"id": "rivals", "name": "RIVAL RUSH", "text": "A rival boss every 500 m!"},
	{"id": "wobbly", "name": "WOBBLY ISLANDS", "text": "Crumbling and sliding islands galore!"},
	{"id": "mix", "name": "HAZARD MIX", "text": "Every world's hazards, right from the start!"},
]


static func daily_twist() -> int:
	return 1 + (daily_seed() / 7) % (TWISTS.size() - 1)


## Seconds until the next local midnight (missions and the daily reward reset then).
static func seconds_to_reset() -> int:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var local := Time.get_unix_time_from_system() + bias * 60.0
	return int(86400.0 - fposmod(local, 86400.0))


# ------------------------------------------------------------------ daily reward

## True when today's reward hasn't been taken yet.
func reward_ready() -> bool:
	return Save.goals.get("claim_day", -1) != local_day()


## The streak day today's claim would be (1..7).
func streak_today() -> int:
	var last := int(Save.goals.get("claim_day", -100))
	var s := int(Save.goals.get("streak", 0))
	if last == local_day():
		return s
	return (s % 7) + 1 if last == local_day() - 1 else 1


## Takes today's reward. Returns the ink given (0 if already taken today).
func claim_reward() -> int:
	if not reward_ready():
		return 0
	var day := streak_today()
	var ink: int = STREAK_REWARDS[day - 1]
	Save.goals["streak"] = day
	Save.goals["claim_day"] = local_day()
	Save.goals["best_streak"] = maxi(int(Save.goals.get("best_streak", 0)), day)
	Save.add_bonus(ink)
	Music.sfx("reward")
	check_achievements()
	changed.emit()
	return ink


# ------------------------------------------------------------------ missions

func missions() -> Array:
	_ensure_missions()
	return Save.goals.get("missions", [])


## Picks today's 3 missions (the same all day; new ones after midnight).
func _ensure_missions() -> void:
	if int(Save.goals.get("mission_day", -1)) == local_day():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = local_day() * 2654435761 + 97
	var kinds := MISSIONS.keys()
	for i in range(kinds.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = tmp
	var list := []
	for k in kinds.slice(0, 3):
		var m: Dictionary = MISSIONS[k]
		var pick := rng.randi_range(0, (m.targets as Array).size() - 1)
		list.append({"kind": k, "target": m.targets[pick], "reward": m.rewards[pick], "progress": 0, "claimed": false})
	Save.goals["missions"] = list
	Save.goals["mission_day"] = local_day()
	Save.write()


static func mission_text(m: Dictionary) -> String:
	var t := UiKit.t(String(MISSIONS[m.kind].text))
	return t % int(m.target) if t.contains("%d") else t


static func mission_done(m: Dictionary) -> bool:
	return int(m.progress) >= int(m.target)


## Collects a finished mission's ink. Returns the ink given.
func claim_mission(i: int) -> int:
	var list := missions()
	if i < 0 or i >= list.size():
		return 0
	var m: Dictionary = list[i]
	if m.claimed or not mission_done(m):
		return 0
	m.claimed = true
	Save.goals["missions_done"] = int(Save.goals.get("missions_done", 0)) + 1
	Save.add_bonus(int(m.reward))
	Music.sfx("mission")
	check_achievements()
	changed.emit()
	return int(m.reward)


## Something the player can collect right now (for the red dot on the daily button).
func anything_to_claim() -> bool:
	if reward_ready():
		return true
	for m in missions():
		if mission_done(m) and not m.claimed:
			return true
	return false


# ------------------------------------------------------------------ runs

## Called by the game when a run ends. r: ink, islands, road_px, endless (bool), meters,
## level_won (bool), stars, daily (bool).
func run_finished(r: Dictionary) -> void:
	var list := missions()
	var before := []
	for m in list:
		before.append(mission_done(m))
	for m in list:
		match String(m.kind):
			"ink":
				m.progress = int(m.progress) + int(r.get("ink", 0))
			"islands":
				m.progress = int(m.progress) + int(r.get("islands", 0))
			"levels":
				if r.get("level_won", false):
					m.progress = int(m.progress) + 1
			"stars":
				m.progress = int(m.progress) + int(r.get("stars", 0))
			"endless_m":
				if r.get("endless", false):
					m.progress = maxi(int(m.progress), int(r.get("meters", 0)))
			"runs":
				if r.get("endless", false):
					m.progress = int(m.progress) + 1
			"daily":
				if r.get("daily", false):
					m.progress = 1
		m.progress = mini(int(m.progress), int(m.target))
	for i in list.size():
		if mission_done(list[i]) and not before[i]:
			_banner.show_goal("MISSION DONE!", mission_text(list[i]), "+%d" % int(list[i].reward), "check")
			Music.sfx("mission")
	Save.goals["road_px"] = float(Save.goals.get("road_px", 0.0)) + float(r.get("road_px", 0.0))
	if r.get("daily", false):
		Save.goals["daily_runs"] = int(Save.goals.get("daily_runs", 0)) + 1
		var id := daily_id()
		var best: Dictionary = Save.goals.get("daily_best", {})
		if String(best.get("id", "")) != id or int(r.get("meters", 0)) > int(best.get("meters", 0)):
			Save.goals["daily_best"] = {"id": id, "meters": int(r.get("meters", 0))}
			Account.push_daily(int(r.get("meters", 0)))
	Save.write()
	check_achievements()
	changed.emit()


## The player's best daily run today (meters), 0 if none yet.
func daily_best() -> int:
	var best: Dictionary = Save.goals.get("daily_best", {})
	return int(best.get("meters", 0)) if String(best.get("id", "")) == daily_id() else 0


# ------------------------------------------------------------------ achievements

static func achievement(id: String) -> Array:
	for a in ACHIEVEMENTS:
		if a[0] == id:
			return a
	return []


func unlocked(id: String) -> bool:
	return id in Save.goals.get("achievements", [])


func unlocked_count() -> int:
	return (Save.goals.get("achievements", []) as Array).size()


## [current, goal] for an achievement, so the list can show a progress bar.
func progress(id: String) -> Array:
	var bosses := 0
	for w in 5:
		if Save.stars_for((w + 1) * 10) > 0:
			bosses += 1
	match id:
		"first_level":
			return [mini(Save.stars_for(1), 1), 1]
		"boss_1":
			return [mini(bosses, 1), 1]
		"world_3":
			return [1 if Save.stars_for(20) > 0 else 0, 1]
		"boss_all":
			return [bosses, 5]
		"stars_30":
			return [Save.total_stars(), 30]
		"stars_all":
			return [Save.total_stars(), Levels.COUNT * 3]
		"ink_500":
			return [Save.total_drops, 500]
		"ink_2500":
			return [Save.total_drops, 2500]
		"ink_10000":
			return [Save.total_drops, 10000]
		"endless_300":
			return [Save.best, 300]
		"endless_1000":
			return [Save.best, 1000]
		"runs_25":
			return [Save.runs, 25]
		"road_10k":
			return [int(float(Save.goals.get("road_px", 0.0)) * Tuning.METERS_PER_PX), 10000]
		"streak_7":
			return [int(Save.goals.get("best_streak", 0)), 7]
		"missions_20":
			return [int(Save.goals.get("missions_done", 0)), 20]
		"daily_5":
			return [int(Save.goals.get("daily_runs", 0)), 5]
		"level_10":
			return [Profile.level(), 10]
		"shopper":
			return [1 if Save.spent > 0 or Save.owned.size() > 0 else 0, 1]
	return [0, 1]


## Unlocks anything newly earned, pays its ink and shows the banner.
func check_achievements() -> void:
	var have: Array = Save.goals.get("achievements", [])
	var fresh := []
	for a in ACHIEVEMENTS:
		if a[0] in have:
			continue
		var p := progress(a[0])
		if int(p[0]) >= int(p[1]):
			fresh.append(a)
	if fresh.is_empty():
		return
	for a in fresh:
		have.append(a[0])
		Save.add_bonus(int(a[3]))
		_banner.show_goal("ACHIEVEMENT!", String(a[1]), "+%d" % int(a[3]), String(a[4]))
	Save.goals["achievements"] = have
	Music.sfx("achievement")
	Save.write()
	changed.emit()


var _checking := false


func _on_save_changed() -> void:
	# Purchases, level-ups and stars can unlock achievements outside of runs too.
	if _checking:
		return
	_checking = true
	check_achievements.call_deferred()
	(func() -> void: _checking = false).call_deferred()
