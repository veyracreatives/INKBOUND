extends SceneTree
## Screenshots the start of a run in every world (and sunset/night laps).
## Run: Godot --path . --resolution 450x975 -s res://tests/capture_worlds.gd -- out=<folder>

const DT := 1.0 / 60.0
## World plan offsets: 0-4 = the five worlds by day, 6 = lap 2 (sunset), 12 = lap 3 (night).
const SHOTS := [0, 1, 2, 3, 4, 6, 12]

var main: Node2D
var out_dir := "user://captures"
var frame := 0
var shot := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		main.persist = false
		main.set_process(false)
		_begin()
	if frame < 2:
		return false
	main.tick(DT)
	if frame % 110 == 0:
		var img := root.get_texture().get_image()
		var path := out_dir.path_join("w%d.png" % SHOTS[shot])
		img.save_png(path)
		print("saved ", path)
		shot += 1
		if shot >= SHOTS.size():
			return true
		_begin()
	return false


func _begin() -> void:
	main.gen.start_world_offset = SHOTS[shot]
	main.new_run(42 + shot)
	main.state = main.State.TITLE
	main.start_playing()
