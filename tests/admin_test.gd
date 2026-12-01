extends SceneTree
## Admin mode: a wrong code is refused; with admin on, an endless run where the player
## never draws keeps going (Inky is carried on), ink stays full, every level and shop look
## is open, and nothing is saved (best, runs, stars). Turning it off restores everything.
## Run: Godot --headless --path . -s res://tests/admin_test.gd
## (The real code isn't in the repo; pass it with -- code=... to check it too.)

const DT := 1.0 / 60.0

var failures: Array[String] = []
var frame := 0
var main: Node2D
var save: Node


func _initialize() -> void:
	save = root.get_node("Save")


func _process(_d: float) -> bool:
	frame += 1
	if frame < 2:
		return false
	var A: GDScript = load("res://game/admin.gd")
	var was_admin: bool = save.admin
	var best_before: int = save.best
	var runs_before: int = save.runs
	var stars_before: Dictionary = save.level_stars.duplicate()
	if A.redeem("INKADMIN-not-the-code"):
		failures.append("a wrong code turned admin on")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("code="):
			if not A.redeem(arg.substr(5)):
				failures.append("the real code was refused")
			else:
				print("real code accepted")
	save.admin = true
	if save.unlocked_level() != 100 or not save.owns("inky_rainbow") or not save.owns("track_brass"):
		failures.append("admin should open every level and look")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main.set_process(false)
	# _ready ran with admin on: persist must be off.
	if main.persist:
		failures.append("admin runs must not be saved")
	main.level = 0
	main.new_run(9)
	main.state = main.State.TITLE
	main.start_playing()
	var t := 0.0
	var low_ink := INF
	while t < 40.0 and main.is_playing():
		main.tick(DT)
		low_ink = minf(low_ink, main.ink)
		t += DT
	print("admin run, never drawing: %s after %.0fs, %d m, lowest ink %d" % ["alive" if main.is_playing() else "ended", t, main.score(), low_ink])
	if not main.is_playing():
		failures.append("Inky died in admin mode (%s)" % main.death_reason)
	if main.score() < 100:
		failures.append("admin mode should carry Inky on when the road runs out")
	main._finish_run()
	if save.best != best_before or save.runs != runs_before or save.level_stars != stars_before:
		failures.append("admin run changed the real save")
	save.admin = false
	if save.unlocked_level() == 100 and stars_before.size() < 99:
		failures.append("turning admin off should restore the real unlocks")
	save.set_admin(was_admin)
	for f in failures:
		print("FAIL: ", f)
	print("RESULT: ", "PASS" if failures.is_empty() else "FAIL")
	return true
