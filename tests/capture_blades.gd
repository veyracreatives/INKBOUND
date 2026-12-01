extends SceneTree
## Screenshots of Inky's blades: the shop's BLADE tab (Frost earned, Ember still locked),
## the Ember Blade in a fight with a perfect parry's impact frame, a hit's impact frame,
## and the victory card handing over a new blade. Leaves the save as it found it.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_blades.gd -- out=<folder>

const DT := 1.0 / 60.0

var out_dir := "user://captures"
var frame := 0
var d: Node
var shop: Control
var saved_goals := {}
var saved_eq := {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_delta: float) -> bool:
	frame += 1
	var save: Node = root.get_node("Save")
	if d != null and is_instance_valid(d):
		if d.state == d.State.PLAY:
			d.attack_timer = 999.0
		d.tick(DT)
	match frame:
		1:
			saved_goals = save.goals.duplicate(true)
			saved_eq = save.equipped.duplicate()
			var duels: Dictionary = save.goals.get("duels", {}).duplicate()
			duels["ice_nightmare"] = true
			duels.erase("fire_nightmare")
			save.goals["duels"] = duels
			shop = load("res://ui/shop_panel.gd").new()
			root.add_child(shop)
		3:
			shop.cat = "brush"
			shop.open("shop")
			shop.select("brush_frost")
		40:
			_shot("x1_shop_frost")
			shop.select("brush_ember")
		60:
			_shot("x2_shop_ember_locked")
			shop.queue_free()
			save.equipped["brush"] = "brush_frost"
			root.get_node("Session").duel_boss = "fire"
			root.get_node("Session").duel_mode = "medium"
			d = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
			root.add_child(d)
			d.persist = false
			d.set_process(false)
		300:
			d.invuln = 0.0
			_shot("x3_frost_blade_idle")
			d.brush_id = "brush_ember"
			d.slash_t = 0.0
			d.slash_perfect = true
			d._impact(Vector2(d.lane_x(d.lane), d.inky_y() - 60.0), Color("#ffc93c"), 0.1, 1.0)
		302:
			_shot("x4_perfect_impact")
		306:
			_shot("x5_perfect_swing")
		360:
			d._hit()
		362:
			_shot("x6_hit_impact")
		372:
			_shot("x7_knocked_back")
		400:
			d.earned_brush = "brush_ember"
			d.hud.show_result(true, true)
		440:
			_shot("x8_new_blade")
			save.goals = saved_goals
			save.equipped = saved_eq
			save.write()
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
