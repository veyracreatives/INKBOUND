extends SceneTree
## Debug: lists the first gaps of a level and the hazards in them.
## Run: Godot --headless --path . -s res://tests/debug_world_hazards.gd -- level=78 seed=179

var main: Node2D
var frame := 0


func _initialize() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame < 2:
		return false
	_run()
	return true


func _run() -> void:
	var lvl := 78
	var sd := 179
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("level="):
			lvl = int(arg.substr(6))
		if arg.begins_with("seed="):
			sd = int(arg.substr(5))
	main.persist = false
	main.set_process(false)
	main.level = lvl
	main.new_run(sd)
	main.state = main.State.TITLE
	main.start_playing()
	var gen: WorldGen = main.gen
	for i in range(0, 4):
		var isl: Island = gen.get_island(i)
		if isl == null:
			continue
		print("island %d: center %s half %s exit %s entry %s" % [i, isl.center, isl.half, isl.exit(), isl.entry()])
	for hz in gen.hazards:
		if hz.pos.y > gen.get_island(3).center.y:
			print("hazard type %d pos %s r %.0f danger %.0f center %s" % [hz.type, hz.pos, hz.radius, hz.danger_radius(), hz.center()])
	print("inky ", main.inky.position)
