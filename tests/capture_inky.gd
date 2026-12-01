extends SceneTree
## A big, clean picture of Inky (for art references): Inky at the centre on white.
## Run: Godot --path . --resolution 720x720 -s res://tests/capture_inky.gd -- out=<file.png>

var out := "user://inky.png"
var frame := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = arg.substr(4)
	RenderingServer.set_default_clear_color(Color.WHITE)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		var inky: Node2D = (load("res://game/inky.gd") as GDScript).new()
		inky.set("dir", Vector2.UP)
		inky.scale = Vector2(7, 7)
		inky.position = Vector2(360, 400)
		root.add_child(inky)
	if frame == 20:
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return false
