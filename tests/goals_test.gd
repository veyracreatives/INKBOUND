extends SceneTree
## Checks daily rewards, missions, the daily run id and achievements.
## The local save file is backed up and restored.
## Run: Godot --headless --path . -s res://tests/goals_test.gd

const PATH := "user://save.cfg"

var _fail := 0
var _started := false


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fail += 1


func _run() -> void:
	var save: Node = root.get_node("Save")
	var goals: Node = root.get_node("Goals")
	var backup := FileAccess.get_file_as_bytes(PATH) if FileAccess.file_exists(PATH) else PackedByteArray()
	save.reset_progress()
	await process_frame

	# Daily reward streak.
	_check(goals.reward_ready() and goals.streak_today() == 1, "a new player's first daily reward is day 1")
	var ink: int = goals.claim_reward()
	_check(ink == 20 and save.ink_balance() == 20 and save.total_drops == 0, "day 1 gives 20 ink to the wallet only")
	_check(not goals.reward_ready() and goals.claim_reward() == 0, "the reward can only be taken once a day")
	save.goals["claim_day"] = goals.local_day() - 1
	save.goals["streak"] = 6
	_check(goals.streak_today() == 7, "claiming on the next day continues the streak")
	_check(goals.claim_reward() == 250, "day 7 is the big chest")
	save.goals["claim_day"] = goals.local_day() - 3
	_check(goals.streak_today() == 1, "missing a day starts the streak again")

	# Missions.
	var list: Array = goals.missions()
	var kinds := {}
	for m in list:
		kinds[m.kind] = true
	_check(list.size() == 3 and kinds.size() == 3, "three different missions a day")
	goals.run_finished({"ink": 500, "islands": 200, "road_px": 1000.0, "endless": true, "meters": 5000,
		"level_won": true, "stars": 9, "daily": true})
	goals.run_finished({"ink": 0, "islands": 0, "endless": true, "meters": 10, "level_won": true, "stars": 0})
	goals.run_finished({"ink": 0, "islands": 0, "endless": true, "meters": 10, "level_won": true, "stars": 0})
	var all_done := true
	for m in goals.missions():
		all_done = all_done and goals.mission_done(m)
	_check(all_done, "big runs finish every mission kind")
	var before: int = save.ink_balance()
	var got: int = goals.claim_mission(0)
	_check(got > 0 and save.ink_balance() == before + got, "claiming a mission pays its ink")
	_check(goals.claim_mission(0) == 0, "a mission pays only once")

	# Daily run.
	var id: String = goals.daily_id()
	_check(id.length() == 8 and id.is_valid_int(), "the daily run id is today's date (%s)" % id)
	_check(goals.daily_seed() == goals.daily_seed(), "everyone gets the same daily world today")
	_check(goals.daily_best() == 5000, "today's best daily run is remembered")

	# Achievements.
	save.level_stars[1] = 3
	save.total_drops = 600
	goals.check_achievements()
	_check(goals.unlocked("first_level") and goals.unlocked("ink_500"), "finishing level 1 and 500 ink unlock achievements")
	_check(goals.unlocked("streak_7"), "a 7-day streak unlocks Every Day")
	var n: int = goals.unlocked_count()
	goals.check_achievements()
	_check(goals.unlocked_count() == n, "achievements unlock only once")
	var d: Dictionary = save.to_cloud()
	_check((d.get("goals", {}) as Dictionary).has("achievements"), "goals are saved to the cloud")

	if backup.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	else:
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		f.store_buffer(backup)
		f.close()
	print("RESULT: ", "PASS" if _fail == 0 else "FAIL (%d)" % _fail)
	quit(0 if _fail == 0 else 1)
