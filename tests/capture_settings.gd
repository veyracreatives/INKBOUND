extends SceneTree
## Screenshots of the Settings sheet (volume sliders, colour-blind marks, version), the
## Credits, and a duel with the colour-blind marks on red attacks.
## Run: Godot --path . --resolution 450x975 -s res://tests/capture_settings.gd -- out=<folder>

var out_dir := "user://captures"
var frame := 0
var menu: Node
var d: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func _process(_delta: float) -> bool:
	frame += 1
	match frame:
		2:
			root.get_node("Account").age_band = "teen"
			menu = (load("res://scenes/menu.tscn") as PackedScene).instantiate()
			root.add_child(menu)
		60:
			if menu.daily_panel.visible:
				menu.daily_panel.close()
			menu.open_settings()
		100:
			_shot("s1_settings")
		110:
			menu.open_credits()
		150:
			_shot("s2_credits")
			return true
		160:
			menu.queue_free()
			root.get_node("Save").colorblind = true
			root.get_node("Session").duel_boss = "ice"
			root.get_node("Session").duel_mode = "medium"
			d = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
			root.add_child(d)
			d.persist = false
		500:
			d.attack_timer = 999.0
			d.shots.append(d._shot("shard", true, 0))
			d._launch("quake", true)
		540:
			_shot("s3_colorblind")
			root.get_node("Save").colorblind = false
			return true
	return false
