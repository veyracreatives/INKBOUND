extends SceneTree
## Screenshots of the five later worlds on the world carousel (unlocked, and one still locked)
## and the inside of two of their houses. Progress is faked in memory only.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_new_houses.gd -- out=<folder>

var out_dir := "user://captures"
var frame := 0
var node: Node
var session: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _stars(upto: int) -> void:
	var st := {}
	for n in range(1, upto + 1):
		st[n] = [3, 2, 1][n % 3]
	root.get_node("Save").level_stars = st


func _open(scene: String) -> void:
	if node != null:
		node.queue_free()
	node = (load(scene) as PackedScene).instantiate()
	root.add_child(node)


func _process(_delta: float) -> bool:
	frame += 1
	match frame:
		1:
			session = root.get_node("Session")
			_stars(80)
			session.world = 5
			_open("res://scenes/levels.tscn")
		60:
			_shot("h1_candy")
			node.target = 6
		110:
			_shot("h2_haunted")
			node.target = 7
		160:
			_shot("h3_clock")
			node.target = 8
		210:
			_shot("h4_storm")
			node.target = 9
		260:
			_shot("h5_galaxy_locked")
			session.world = 6
			_open("res://scenes/house.tscn")
		330:
			_shot("h6_haunted_inside")
			session.world = 9
			_stars(95)
			_open("res://scenes/house.tscn")
		400:
			_shot("h7_galaxy_inside")
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
