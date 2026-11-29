extends SceneTree
## Screenshots of the profile badge, profile card and leaderboards (with made-up rows).
## Progress is faked in memory only (nothing is written).
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_profile.gd -- out=<folder>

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
	var acc := root.get_node("Account")
	match frame:
		1:
			acc.age_band = "teen"
			acc.provider = "google"
			acc.uid = "me"
			save.total_drops = 1234
			save.best = 418
			save.runs = 12
			save.name_a = 1
			save.name_b = 2
			save.avatar = 0
			for i in range(1, 15):
				save.level_stars[i] = 3 if i % 3 else 2
			menu = (load("res://scenes/menu.tscn") as PackedScene).instantiate()
			root.add_child(menu)
		60:
			_shot("p1_menu")
			menu.profile_card.open()
		100:
			_shot("p2_profile")
			menu.profile_card.close()
			menu.board_panel.open()
		104:
			_fake_board()
		150:
			_shot("p3_board")
			menu.board_panel._cache["endless"] = {"ok": true, "rank": 0, "rows": []}
			menu.board_panel._pick_tab("endless")
		180:
			_shot("p4_board_empty")
			menu.board_panel.close()
			menu.profile_card.open()
		200:
			menu.profile_card.name_editor.open()
		230:
			_shot("p5_name_editor")
			menu.profile_card.name_editor.edit.text = "Sh1t Lord"
			menu.profile_card.name_editor._check()
		240:
			_shot("p6_name_bad")
			return true
	return false


func _fake_board() -> void:
	var b = menu.board_panel
	b._loading += 1
	var names_txt := ["Cosmic Quill", "Sparkly Pebble", "Sneaky Gecko", "Turbo Owl", "Lucky Doodle", "Gentle Yeti", "Mighty Inkling", "Magic Pixel", "Clever Lynx"]
	var rows := []
	var v := 9800
	for i in names_txt.size():
		rows.append({"uid": "u%d" % i, "name": String(names_txt[i]), "avatar": (i + 1) % 8,
			"level": 30 - i * 3, "value": v})
		v = int(v * 0.72)
	rows.insert(4, {"uid": "me", "name": "Brave Otter", "avatar": 0, "level": 9, "value": 1234})
	b._cache["inks"] = {"ok": true, "rank": 5, "rows": rows}
	b._show("inks")


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
