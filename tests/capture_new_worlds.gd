extends SceneTree
## Screenshots of the later worlds with their own hazards: a level in each of Candy Clouds,
## Haunted Hollow, Clockwork Town, Thunder Skies and Starlight Galaxy, with the camera moved
## up to the first gap that has the world's hazard in it (and a second shot a moment later, so
## gumdrops have changed size, ghosts faded, lightning struck...).
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_new_worlds.gd -- out=<folder>

const DT := 1.0 / 60.0
const LEVELS := [58, 68, 78, 88, 98]
const NAMES := ["candy", "haunted", "clock", "storm", "galaxy"]
const WORLD_TYPES := [4, 5, 6, 7, 8]

var main: Node2D
var out_dir := "user://captures"
var frame := 0
var idx := 0
var t0 := 0
var focus := Vector2.ZERO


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
	var k := frame - t0
	if k < 40:
		main.tick(DT)
		return false
	if k == 40:
		focus = _find_hazard()
	# Keep Inky safe while we look around: hazards keep moving, the camera stays on them.
	main.invuln = 5.0
	main.tick(DT)
	main.camera.position = Vector2(360.0, focus.y - 80.0)
	if k == 70:
		_shot("%s_a" % NAMES[idx])
	if k == 130:
		_shot("%s_b" % NAMES[idx])
		idx += 1
		if idx >= LEVELS.size():
			return true
		_begin()
	return false


func _find_hazard() -> Vector2:
	for hz in main.gen.hazards:
		if int(hz.type) == WORLD_TYPES[idx]:
			return hz.center()
	return main.inky.position + Vector2(0, -500)


func _begin() -> void:
	t0 = frame
	main.level = LEVELS[idx]
	main.new_run(7 + idx)
	main.state = main.State.TITLE
	main.start_playing()


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
