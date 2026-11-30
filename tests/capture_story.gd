extends SceneTree
## Screenshots of every page of the Boss Fights story.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_story.gd -- out=<folder>

var out_dir := "user://captures"
var frame := 0
var story: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 1:
		story = (load("res://scenes/story.tscn") as PackedScene).instantiate()
		root.add_child(story)
		return false
	if frame % 90 == 0:
		var p: int = story.page
		story.typed = 999.0
		story.page_t = 2.0
		root.get_texture().get_image().save_png(out_dir.path_join("st%d.png" % (p + 1)))
		print("saved page ", p + 1)
		if p >= story.PAGES.size() - 1:
			return true
		story._turn()
	return false
