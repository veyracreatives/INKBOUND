extends SceneTree
## Screenshots of Pyra chained up on the Boss Fights page (Glacius not yet beaten on Medium),
## then the chains snapping once he is: the rattle, the break, and "NEW BOSS UNLOCKED!".
## Leaves the save as it found it.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_unlock.gd -- out=<folder>

var out_dir := "user://captures"
var frame := 0
var screen: Node
var saved_goals := {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_delta: float) -> bool:
	frame += 1
	var save: Node = root.get_node("Save")
	match frame:
		1:
			saved_goals = save.goals.duplicate(true)
			save.goals["duels"] = {"monk": true, "ice_easy": true}
			save.goals["unlocks_seen"] = {"ice": true}
			screen = (load("res://scenes/boss_select.tscn") as PackedScene).instantiate()
			root.add_child(screen)
		50:
			_shot("u1_chained")
			screen.queue_free()
			save.goals["duels"] = {"monk": true, "ice_easy": true, "ice_medium": true}
			screen = (load("res://scenes/boss_select.tscn") as PackedScene).instantiate()
			root.add_child(screen)
		80:
			_shot("u2_rattle")
		120:
			_shot("u3_strain")
		128:
			_shot("u4_snap")
		140:
			_shot("u5_links_fly")
		175:
			_shot("u6_unlocked")
		260:
			_shot("u7_after")
			save.goals = saved_goals
			save.write()
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
