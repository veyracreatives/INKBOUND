extends SceneTree
## Screenshots of the home screen and Settings in Spanish and Hindi (checks the translations
## and that Devanagari renders). Nothing is written to the save.
## Run: Godot --path . --resolution 450x975 -s res://tests/capture_lang.gd -- out=<folder>

var out_dir := "user://captures"
var frame := 0
var menu: Node
const LOCALES := ["hi", "es"]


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
	var i := frame / 200
	var f := frame % 200
	if i >= LOCALES.size():
		TranslationServer.set_locale("en")
		return true
	match f:
		2:
			TranslationServer.set_locale(LOCALES[i])
			root.get_node("Account").age_band = "teen"
			menu = (load("res://scenes/menu.tscn") as PackedScene).instantiate()
			root.add_child(menu)
		60:
			if menu.daily_panel.visible:
				menu.daily_panel.close()
		100:
			_shot("lang_%s_home" % LOCALES[i])
			menu.open_settings()
		150:
			_shot("lang_%s_settings" % LOCALES[i])
		190:
			menu.queue_free()
	return false
