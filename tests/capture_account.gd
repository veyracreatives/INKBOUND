extends SceneTree
## Screenshots of the account screens: age check, sign-in choice, email form, settings.
## Account state is faked in memory only (nothing is written).
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_account.gd -- out=<folder>

var out_dir := "user://captures"
var frame := 0
var menu: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_delta: float) -> bool:
	frame += 1
	var acc := root.get_node("Account")
	match frame:
		1:
			acc.age_band = ""
			acc.provider = ""
			menu = (load("res://scenes/menu.tscn") as PackedScene).instantiate()
			root.add_child(menu)
		45:
			_shot("a1_age")
			menu.account_panel.year = 1998
			menu.account_panel.year_label.text = "1998"
			menu.account_panel.age_next.disabled = false
		50:
			_shot("a2_age_year")
			acc.age_band = "teen"
			menu.account_panel._show("choose")
		80:
			_shot("a3_choose")
			menu.account_panel._show("email")
		110:
			_shot("a4_email")
			menu.account_panel._show("delete")
		140:
			_shot("a5_delete")
			menu.account_panel.close()
			menu.open_settings()
		180:
			_shot("a6_settings")
			acc.age_band = "child"
			menu.close_sheets()
			menu.account_panel._show_done("You're all set!", "Your progress is saved right here on this device.")
			menu.account_panel.visible = true
		210:
			_shot("a7_child_done")
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
