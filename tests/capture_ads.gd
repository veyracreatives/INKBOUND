extends SceneTree
## Screenshots of the ad flows: a boss fight on the last heart (beaten-up Inky), the
## "Not done yet?" revive offer, the stand-in test ad, Glacius's taunt after the revive,
## and the endless "Keep running?" continue with the golden shield after it.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_ads.gd -- out=<folder>

const DT := 1.0 / 60.0

var out_dir := "user://captures"
var frame := 0
var d: Node
var m: Node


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
	if d != null and is_instance_valid(d):
		if d.state == d.State.PLAY:
			d.attack_timer = 999.0
		d.tick(DT)
	match frame:
		2:
			root.get_node("Session").duel_boss = "ice"
			root.get_node("Session").duel_mode = "medium"
			d = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
			root.add_child(d)
			d.persist = false
			d.set_process(false)
		240:
			d.hearts = 1
		300:
			_shot("a1_last_heart")
		310:
			d.invuln = 0.0
			d._hit(false, false)
		360:
			_shot("a2_revive_offer")
		370:
			for c in d.hud.get_children():
				if c.has_method("_pick"):
					c._pick(true)
		420:
			_shot("a3_test_ad")
		700:
			root.get_node("Ads")._finish(true)
		760:
			_shot("a4_after_ad")
		780:
			d.queue_free()
			d = null
			m = (load("res://scenes/main.tscn") as PackedScene).instantiate()
			root.add_child(m)
		820:
			m.persist = false
			m.level = 0
			m.new_run(1)
			m.state = m.State.TITLE
			m.start_playing()
		1160:
			_shot("a5_continue_offer")
		1170:
			root.get_node("Ads").instant = true
			for c in m.hud.get_children():
				if c.has_method("_pick"):
					c._pick(true)
		1230:
			_shot("a6_golden_shield")
			return true
	return false
