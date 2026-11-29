extends SceneTree
## Screenshots of the XP on the result cards and the level-up burst.
## Progress is faked in memory only (nothing is written).
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_xp.gd -- out=<folder>

var out_dir := "user://captures"
var frame := 0
var hud: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_delta: float) -> bool:
	frame += 1
	match frame:
		1:
			var bg := ColorRect.new()
			bg.color = Color("#7fb6e8")
			bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			root.add_child(bg)
			hud = (load("res://ui/hud.gd") as GDScript).new()
			root.add_child(hud)
		3:
			hud.configure_run(7, false, "", 3)
			hud.set_mode("won", 0)
			hud.show_level_complete(7, 3, 18, 20, false, true)
			# 90 XP (level 1, 10 short of level 2) -> 226 XP: crosses into level 2.
			hud.show_xp(90, 226, [["Inks", 36], ["Stars", 100]])
		40:
			_shot("x1_win_counting")
		75:
			_shot("x2_level_up")
		110:
			_shot("x3_level_up_confetti")
		200:
			_shot("x4_win_done")
			hud.configure_run(0, false, "", 3)
			hud.set_mode("over", 0)
			hud.show_game_over(312, 418, 9, false, "Gravity: 1, Inky: 0.", "fell")
			hud.show_xp(400, 428, [["Inks", 18], ["Run", 10]])
		300:
			_shot("x5_over")
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
