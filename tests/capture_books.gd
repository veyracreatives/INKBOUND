extends SceneTree
## Screenshots of the "pick a book" screen, the opening animation and the Boss Fights page.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_books.gd -- out=<folder>

var out_dir := "user://captures"
var frame := 0
var screen: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_delta: float) -> bool:
	frame += 1
	match frame:
		1:
			screen = (load("res://scenes/play_select.tscn") as PackedScene).instantiate()
			root.add_child(screen)
		60:
			_shot("b1_books")
			screen.open_book("boss")
		100:
			_shot("b2_gliding")
		128:
			_shot("b3_cover")
		150:
			_shot("b4_pages")
		200:
			_shot("b5_glow")
		255:
			_shot("b6_diving")
			# Stop before the scene changes.
			screen.queue_free()
			var boss := (load("res://scenes/boss_select.tscn") as PackedScene).instantiate()
			root.add_child(boss)
		290:
			_shot("b7_boss_page")
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
