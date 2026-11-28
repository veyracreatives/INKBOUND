extends SceneTree
## Screenshots of the house level select: the world carousel, the new-world celebration,
## the return-from-a-level animation and the boss door tease.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_houses.gd -- out=<folder>
## Progress is faked in memory only (nothing is written to the save file).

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
			_stars(13)
			session.world = 0
			_open("res://scenes/levels.tscn")
		50:
			_shot("c1_meadow")
			node.target = 3
		110:
			_shot("c2_lagoon_locked")
			node.target = 4
		160:
			_shot("c3_ember_locked")
			# Celebration: the desert boss (level 20) was just beaten.
			_stars(20)
			session.world = 1
			session.celebrate_world = 2
			_open("res://scenes/levels.tscn")
		262:
			_shot("c4_unlock_pop")
		300:
			_shot("c5_unlocked")
		340:
			# Back from winning level 5 for the first time, with 3 stars.
			_stars(5)
			session.world = 0
			session.last_result = {"level": 5, "stars": 3, "prev": 0, "first": true}
			_open("res://scenes/house.tscn")
		385:
			_shot("c6_inky_out_stars")
		430:
			_shot("c7_door_unlocks")
		480:
			_shot("c8_after_return")
			# Boss tease: levels 1-9 done.
			_stars(9)
			_open("res://scenes/house.tscn")
		560:
			_shot("c9_boss_tease")
		600:
			return true
	return false


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
