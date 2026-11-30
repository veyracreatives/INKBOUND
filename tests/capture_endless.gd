extends SceneTree
## Screenshots of the endless extras: spinner, drifting blot, paper plane warning and
## flight, power-up bubbles, the shield, the propeller cap and the best-distance line.
## Nothing is saved (persist is off; the best distance is faked in memory).
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_endless.gd -- out=<folder>

const DT := 1.0 / 60.0

var main: Node2D
var out_dir := "user://captures"
var frame := 0
var plane: Hazard


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 1:
		root.get_node("Save").best = 30
		main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(main)
		return false
	if frame == 2:
		main.persist = false
		main.set_process(false)
		main.new_run(12)
		main.start_playing()
		var p: Vector2 = main.inky.position
		var sp := Hazard.new()
		sp.type = Hazard.Type.SPINNER
		sp.radius = 24.0
		sp.arm = 80.0
		sp.home = Vector2(470, p.y - 330)
		sp.pos = sp.home
		sp.speed = 1.6
		main.gen.hazards.append(sp)
		var db := Hazard.new()
		db.type = Hazard.Type.BLOT
		db.radius = 30.0
		db.home = Vector2(200, p.y - 520)
		db.pos = db.home
		db.move = Vector2(70, 0)
		db.speed = 1.8
		main.gen.hazards.append(db)
		plane = Hazard.new()
		plane.type = Hazard.Type.PLANE
		plane.size = Vector2(70, 34)
		plane.pos = Vector2(-200, p.y - 180)
		plane.x_min = -80.0
		plane.x_max = 800.0
		plane.dir = 1.0
		plane.fly_time = 1.6
		plane.rest = 2.0
		plane.clock = 2.8
		main.gen.hazards.append(plane)
		var kinds := ["shield", "heli", "magnet", "golden"]
		for i in kinds.size():
			var pu := PowerUp.new()
			pu.kind = kinds[i]
			pu.pos = Vector2(110 + i * 165, p.y - 760)
			main.gen.powerups.append(pu)
		main.activate_power("shield", p)
	main.tick(DT)
	match frame:
		20:
			_shot("e1_warning_shield")
		50:
			_shot("e2_plane")
			main.activate_power("golden", main.inky.position)
			main.activate_power("heli", main.inky.position)
		100:
			_shot("e3_flying")
		400:
			_shot("e4_landed")
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
