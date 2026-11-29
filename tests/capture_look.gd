extends SceneTree
## Screenshots of gameplay wearing shop looks (Galaxy Inky, Gold ribbon, Rainbow track).
## The looks are set in memory only (nothing is written).
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_look.gd -- out=<folder>

const DT := 1.0 / 60.0

var main: Node2D
var out_dir := "user://captures"
var frame := 0
var finger := Vector2.ZERO
var target := Vector2.ZERO


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 1:
		var save := root.get_node("Save")
		save.owned = ["inky_galaxy", "ribbon_gold", "track_rainbow"]
		save.equipped = {"inky": "inky_galaxy", "ribbon": "ribbon_gold", "track": "track_rainbow"}
		main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(main)
		return false
	if frame == 2:
		main.persist = false
		main.set_process(false)
		main.new_run(5)
		main.start_playing()
	main.tick(DT)
	if frame == 150:
		finger = main.track.end_point()
		main.begin_stroke(finger)
		target = (main.gen.get_island(main.target_id) as Island).road[2]
	if frame > 150 and main.drawing:
		finger = finger.move_toward(finger.lerp(target, 0.5) + Vector2(60, 0), 9.0)
		main.set_finger(finger)
	if frame == 190:
		_shot("g1_drawing")
	if frame > 190 and main.drawing:
		main.set_finger(target)
	if frame == 250:
		_shot("g2_running")
		return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
