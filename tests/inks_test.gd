extends SceneTree
## Bouncy ink saves Inky from exactly two falls; ice ink speeds him up; road songs are
## valid; a recorded ghost replays where you were. Nothing is written to the save.
## Run: Godot --headless --path . -s res://tests/inks_test.gd

const DT := 1.0 / 60.0

var failures: Array[String] = []
var frame := 0
var main: Node2D


func _process(_d: float) -> bool:
	frame += 1
	if frame == 1:
		main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(main)
		return false
	if frame < 3:
		return false
	main.persist = false
	main.set_process(false)
	_songs()
	_bouncy()
	_ice()
	_ghost()
	for f in failures:
		print("FAIL: ", f)
	print("RESULT: ", "PASS" if failures.is_empty() else "FAIL")
	return true


func _start(seed_value: int) -> void:
	main.level = 0
	main.new_run(seed_value)
	main.state = main.State.TITLE
	main.start_playing()


func _songs() -> void:
	var RS: GDScript = load("res://game/road_songs.gd")
	for id in RS.SONGS:
		var ns: Array = RS.notes(id)
		if ns.size() < 12:
			failures.append("song %s is too short" % id)
		for n in ns:
			if n != null and (int(n) < -12 or int(n) > 12):
				failures.append("song %s has a note out of range: %d" % [id, n])
				break
	for w in RS.WORLDS:
		for id in w.songs:
			if not RS.SONGS.has(id):
				failures.append("world song missing: " + String(id))
		if not ResourceLoader.exists("res://assets/notes/%s.wav" % w.instrument):
			failures.append("instrument sound missing: " + String(w.instrument))
	print("songs: %d, all valid" % RS.SONGS.size())


func _bouncy() -> void:
	_start(21)
	main.activate_power("bouncy", main.inky.position)
	var t := 0.0
	var islands_before: int = main.target_id
	while main.is_playing() and t < 40.0:
		main.tick(DT)
		t += DT
	print("bouncy, never drawing: fell after %.1fs, %d islands reached, springs left %d" % [t, main.target_id - islands_before, main.bounce_charges])
	if main.bounce_charges != 0 or main.target_id - islands_before < 2:
		failures.append("bouncy ink should spring Inky onto two islands before he falls")
	if main.is_playing():
		failures.append("after its two springs, Inky should fall as usual")


func _ice() -> void:
	_start(22)
	for i in 60:
		main.tick(DT)
	var normal: float = main.speed
	main.activate_power("ice", main.inky.position)
	main.tick(DT)
	print("speed %.0f -> %.0f with ice ink" % [normal, main.speed])
	if main.speed < normal * 1.25:
		failures.append("ice ink should make Inky faster")


func _ghost() -> void:
	_start(23)
	for i in 300:
		main.tick(DT)
	var rec: PackedFloat32Array = main.ghost_rec
	if rec.size() < 3 * 10:
		failures.append("the run should be recorded for the ghost (%d values)" % rec.size())
		return
	# Replay it: the ghost should be where Inky was.
	main.ghost = rec
	var mid := int(rec.size() / 6) * 3
	main.run_time = rec[mid]
	var g: Vector2 = main.ghost_pos()
	var want := Vector2(rec[mid + 1], rec[mid + 2] + main.start_y)
	print("ghost at %s, recorded %s" % [g, want])
	if g.distance_to(want) > 2.0:
		failures.append("the ghost isn't replaying the recorded run")
