extends SceneTree
## Screenshots of endless runs' forks (both lanes, the bonus flag, the lane not taken
## sinking away) and piano-tile bridges (waiting, half crossed with a wrong tap).
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_endless_features.gd -- out=<folder>

var main: Node2D
var out_dir := "user://captures"
var frame := 0
var fork_isl: Island
var br: Dictionary


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)


func _look(y: float) -> void:
	main.camera.position = Vector2(360.0, y)
	main.camera.reset_smoothing()
	main.world.queue_redraw()


func _process(_delta: float) -> bool:
	frame += 1
	match frame:
		2:
			main.persist = false
			main.set_process(false)
			main.level = 0
			main.new_run(5)
			main.state = main.State.TITLE
			main.start_playing()
			main.gen.ensure_until(-40000.0)
			for isl in main.gen.islands:
				if isl.fork >= 0:
					fork_isl = isl
					break
			br = main.gen.bridges[0] if not main.gen.bridges.is_empty() else {}
			print("forks from island ", fork_isl.id if fork_isl else -1, ", bridges ", main.gen.bridges.size())
		4:
			if fork_isl:
				_look(fork_isl.center.y - 120.0)
		8:
			_shot("e1_fork")
			if fork_isl:
				main.gen.choose(fork_isl)
				for isl in main.gen.islands:
					if isl.dropped:
						isl.drop_t = 0.35
				main.world.queue_redraw()
		12:
			_shot("e2_fork_chosen")
			if not br.is_empty():
				_look(float(br.rows[2].pos.y))
		16:
			_shot("e3_bridge")
			if not br.is_empty():
				for i in 3:
					br.rows[i].hit = true
				br.next = 3
				br.rows[3].crack = (int(br.rows[3].lane) + 1) % 3
				br.rows[3].crack_t = 0.15
				main.world.queue_redraw()
		20:
			_shot("e4_bridge_tapping")
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
