extends SceneTree
## Screenshots of the training duel: VS intro, the monk's lesson bubble, a stone coming in,
## a laser warning, a perfect parry, the critical hit and the result.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_duel.gd -- out=<folder>

const DT := 1.0 / 60.0

var out_dir := "user://captures"
var frame := 0
var d: Node
var shots_taken := {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 1:
		root.get_node("Session").duel_boss = "monk"
		d = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
		root.add_child(d)
		d.persist = false
		d.set_process(false)
		return false
	d.tick(DT)
	if frame == 45:
		_shot("d1_vs")
	if frame == 230:
		_shot("d2_lesson")
	if frame > 230 and frame < 5000:
		_drive()
	return frame > 5000 or shots_taken.size() >= 9


func _drive() -> void:
	if d.state == d.State.TALK:
		if frame % 40 == 0:
			d.continue_talk()
		return
	for s in d.shots:
		if s.kind == "stone" and s.state == "fly" and not s.red and not shots_taken.has("d3_stone") and float(s.t) > float(s.travel) * 0.6:
			_shot("d3_stone")
		if not s.get("zone", false) and s.state == "fly" and s.red and not shots_taken.has("d3b_red") and float(s.t) > float(s.travel) * 0.55:
			_shot("d3b_red")
		if s.kind == "orb" and s.state == "fly" and not shots_taken.has("d3c_orb") and float(s.t) > float(s.travel) * 0.5:
			_shot("d3c_orb")
		if s.kind == "laser" and not s.fired and float(s.t) > float(s.warn) * 0.7 and not shots_taken.has("d4_laser"):
			_shot("d4_laser")
	if d.slowmo > 0.3 and not shots_taken.has("d5_perfect"):
		_shot("d5_perfect")
	if d.state == d.State.CRIT and d.crit_t > 0.6 and not shots_taken.has("d6_crit"):
		_shot("d6_crit")
	if d.state == d.State.WON and not shots_taken.has("d7_win"):
		if not shots_taken.has("_win_wait"):
			shots_taken["_win_wait"] = frame
		elif frame - int(shots_taken["_win_wait"]) > 40:
			shots_taken.erase("_win_wait")
			_shot("d7_win")
	load("res://tests/duel_test.gd")._bot(d)


func _shot(name: String) -> void:
	shots_taken[name] = true
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
