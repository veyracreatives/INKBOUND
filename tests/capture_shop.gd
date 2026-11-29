extends SceneTree
## Screenshots of the menu buttons, the full-screen shop (each tab, paid looks, VIP
## banner), the inventory, and the golden VIP profile / leaderboard.
## Wallet, owned items, Play prices and VIP are faked in memory only (nothing is written).
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_shop.gd -- out=<folder>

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
	var store := root.get_node("Store")
	match frame:
		1:
			root.get_node("Account").age_band = "teen"
			save.total_drops = 1650
			save.spent = 400
			save.owned = ["inky_cherry", "track_lime", "ribbon_sky"]
			save.equipped = {"inky": "inky_blue", "ribbon": "ribbon_orange", "track": "track_blue"}
			save.vip = false
			store.prices = {"vip_monthly": "₹249.00", "look_inky_gold": "₹89.00", "look_inky_galaxy": "₹129.00",
				"look_inky_rainbow": "₹149.00", "look_ribbon_gold": "₹59.00", "look_ribbon_lava": "₹89.00",
				"look_ribbon_rainbow": "₹99.00", "look_track_gold": "₹79.00", "look_track_lava": "₹99.00",
				"look_track_galaxy": "₹119.00", "look_track_rainbow": "₹129.00"}
			menu = (load("res://scenes/menu.tscn") as PackedScene).instantiate()
			root.add_child(menu)
		60:
			_shot("s1_menu")
			menu.open_shop()
		90:
			menu.shop_panel.select("inky_cherry")
		110:
			_shot("s2_shop_inky")
			menu.shop_panel.select("inky_rainbow")
		130:
			_shot("s3_shop_paid_look")
			menu.shop_panel.tab_buttons["track"].pressed.emit()
			menu.shop_panel.select("track_galaxy")
		160:
			_shot("s4_shop_track")
			menu.shop_panel.close()
			menu.open_inventory()
		190:
			_shot("s5_inventory")
			menu.shop_panel.close()
			save.vip = true
			save.bonus_drops = 300
		230:
			_shot("s6_menu_vip")
			menu.open_shop()
		260:
			_shot("s7_shop_vip")
			menu.shop_panel.close()
			menu.profile_card.open()
		300:
			_shot("s8_profile_vip")
			menu.profile_card.close()
			menu.board_panel.open()
		304:
			var b = menu.board_panel
			b._loading += 1
			var rows := []
			var names := ["Cosmic Quill", "Turbo Bean", "Sneaky Gecko", "Royal Falcon", "Lucky Doodle", "Gentle Yeti"]
			for i in names.size():
				rows.append({"uid": "u%d" % i, "name": names[i], "avatar": i % 8, "level": 20 - i * 2,
					"value": 5000 - i * 700, "vip": i == 1 or i == 3})
			b._cache["inks"] = {"ok": true, "rank": 0, "rows": rows}
			b._show("inks")
		350:
			_shot("s9_board_vip")
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
