extends SceneTree
## Visual check that mirrored islands line up with their road and landing pad.
## Mirrors every island, then frames islands 1-4 and saves screenshots.
## Run: Godot --path . --resolution 450x975 -s res://tests/capture_flip.gd -- out=<folder>

var main: Node2D
var out_dir := "user://captures"
var frame := 0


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
		main.gen.debug_force_flip = true
		main.new_run(7)
		main.gen.ensure_until(-4000.0)
		main.state = main.State.PAUSED
		_aim(2)
	if frame == 3 or frame == 13:
		main.tick(1.0 / 60.0)
	if frame == 12:
		_shot("flip_a")
		_aim(4)
	if frame == 22:
		_shot("flip_b")
		return true
	return false


func _aim(island_id: int) -> void:
	var isl: Island = main.gen.get_island(island_id)
	main.camera.position = Vector2(360.0, isl.center.y)


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
