extends SceneTree
## Renders the 3D menu and saves screenshots: idle, poke reaction, scarf picker, settings.
## Run: Godot --path . --resolution 450x975 -s res://tests/capture_menu.gd -- out=<folder>

var menu: Node3D
var out_dir := "user://captures"
var frame := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)
	menu = (load("res://scenes/menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)


func _process(_delta: float) -> bool:
	frame += 1
	match frame:
		60:
			_shot("m1_menu")
			menu.poke_inky()
		75:
			_shot("m2_poke")
		140:
			menu.open_style()
			menu._pick_scarf(3)
		200:
			_shot("m3_style")
			menu.close_sheets()
			menu.open_settings()
		250:
			_shot("m4_settings")
			menu._pick_scarf(0)
			return true
	return false


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path, " ", img.get_size())
