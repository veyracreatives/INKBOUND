extends SceneTree
## Renders the real game in a window and saves screenshots (title, gameplay, game over).
## Run: Godot --path . --resolution 450x975 -s res://tests/capture.gd -- out=<folder>

const DT := 1.0 / 60.0

var main: Node2D
var out_dir := "user://captures"
var frame := 0
var step := 0
var finger := Vector2.ZERO
var target := Vector2.ZERO


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	frame += 1
	if step == -1:
		return false
	if frame == 1 and step == 0:
		main.persist = false
		main.set_process(false)
		main.new_run(5)
	match step:
		0:
			main.tick(DT)
			if frame == 40:
				_shot("1_title")
				main.start_playing()
				step = 1
				frame = 0
		1:
			# Let Inky run, then draw a bridge to the next island, partially.
			main.tick(DT)
			if frame == 150:
				finger = main.track.end_point()
				main.begin_stroke(finger)
				var isl: Island = main.gen.get_island(main.target_id)
				target = isl.road[2]
			if frame > 150 and main.drawing:
				finger = finger.move_toward(finger.lerp(target, 0.5) + Vector2(60, 0), 9.0)
				main.set_finger(finger)
			if frame == 185:
				_shot("2_drawing")
			if frame > 185 and main.drawing:
				main.set_finger(target)
			if frame == 260:
				_shot("3_running")
				step = 2
				frame = 0
		2:
			# Stop drawing: Inky falls at the next gap.
			main.tick(DT)
			if main.is_over() and frame > 0:
				step = 3
				frame = 0
			if frame > 1200:
				step = 3
				frame = 0
		3:
			main.tick(DT)
			if frame == 30:
				_shot("4_game_over")
				return true
	return false


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path, " ", img.get_size())
