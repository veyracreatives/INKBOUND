extends SceneTree
## Screenshots of the daily page, achievements, the achievement banner, the profile card
## badges and the TODAY leaderboard. Progress is faked in memory only (nothing is written).
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_daily.gd -- out=<folder>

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
	var save := root.get_node("Save")
	var goals := root.get_node("Goals")
	match frame:
		1:
			root.get_node("Account").age_band = "teen"
			save.total_drops = 840
			save.level_stars = {1: 3, 2: 3, 3: 2, 4: 3, 5: 1, 6: 3, 7: 2, 8: 3, 9: 3, 10: 3}
			save.goals = {"claim_day": goals.local_day() - 1, "streak": 3, "achievements": ["first_level", "boss_1", "ink_500"],
				"road_px": 52000.0, "missions_done": 6}
			goals.missions()
			var list: Array = save.goals.missions
			list[0].progress = list[0].target
			list[1].progress = int(list[1].target / 2)
			root.get_node("Session").daily_shown = true
			menu = (load("res://scenes/menu.tscn") as PackedScene).instantiate()
			root.add_child(menu)
		60:
			_shot("d1_menu")
			menu.open_daily()
		100:
			_shot("d2_daily")
			menu.daily_panel.close()
			menu.profile_card.open()
		140:
			_shot("d3_profile")
			menu.profile_card.close()
			menu.achievements_panel.open()
		180:
			_shot("d4_achievements")
			menu.achievements_panel.close()
			goals._banner.show_goal("ACHIEVEMENT!", "Road Builder", "+200", "pencil")
		200:
			_shot("d5_banner")
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
