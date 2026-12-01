extends SceneTree
## Screenshots of the redeem box on the daily page and the admin bar on the home screen.
## Admin is turned on in memory only (never written to the save).
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_admin.gd -- out=<folder>

var out_dir := "user://captures"
var frame := 0
var menu: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		1:
			root.get_node("Save").admin = true
			menu = (load("res://scenes/menu.tscn") as PackedScene).instantiate()
			root.add_child(menu)
		50:
			menu.account_panel.visible = false
		70:
			_shot("a1_home_admin")
			menu.open_daily()
		80:
			var sc: ScrollContainer = menu.daily_panel.find_children("*", "ScrollContainer", true, false)[0]
			sc.scroll_vertical = 5000
			menu.daily_panel.redeem_note.text = "Admin mode is ON! Turn it off any time from the home screen."
		95:
			_shot("a2_redeem")
			root.get_node("Save").admin = false
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
