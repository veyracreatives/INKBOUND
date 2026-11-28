extends SceneTree
## Screenshots of the level system: level map, a normal level, the boss fight,
## the dizzy boss, the finishing move and the level-complete screen.
## Run: Godot --path . --resolution 450x975 -s res://tests/capture_levels.gd -- out=<folder>

const DT := 1.0 / 60.0

var out_dir := "user://captures"
var frame := 0
var stage := 0
var node: Node
var t := 0.0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)
	node = (load("res://scenes/levels.tscn") as PackedScene).instantiate()
	root.add_child(node)


func _process(_delta: float) -> bool:
	frame += 1
	match stage:
		0:
			if frame == 40:
				_shot("l1_map")
				node.queue_free()
				_start_game(3)
				stage = 1
				t = 0.0
		1:
			_play()
			if t >= 2.5:
				_shot("l2_level")
				node.queue_free()
				_start_game(10)
				stage = 2
				t = 0.0
		2:
			_play()
			if absf(t - 6.0) < DT * 0.5:
				_shot("l3_boss")
			if absf(t - 6.5) < DT * 0.5:
				node.boss.damage(1.0)
			if absf(t - 8.8) < DT * 0.5:
				_shot("l4_dizzy")
				node._start_finisher()
				stage = 3
				t = 0.0
		3:
			node.tick(DT)
			t += DT
			if absf(t - 0.6) < DT * 0.5:
				_shot("l5_finisher")
			if t > 5.0:
				_shot("l6_complete")
				return true
	return false


func _start_game(lvl: int) -> void:
	var session := root.get_node("Session")
	session.mode = "level"
	session.level = lvl
	node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(node)
	node.persist = false
	node.set_process(false)


## Minimal auto-pilot: when the road end gets close, draw straight to the next island.
func _play() -> void:
	t += DT
	var main = node
	if not main.is_playing():
		main.tick(DT)
		return
	var remaining: float = main.track.length() - main.inky_d
	var isl: Island = main.gen.get_island(main.target_id)
	if not main.drawing and remaining < 520.0 and isl != null:
		var a: Vector2 = main.track.end_point()
		main.begin_stroke(a)
		var b := isl.road[2]
		for k in range(1, 21):
			main.set_finger(a.lerp(b, k / 20.0))
		main._advance_pen(DT)
	main.tick(DT)


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
