extends SceneTree
## Screenshots of hats on the home-screen Inky, the HATS tab of the shop, and a run with a
## hat, rainbow ink, a ghost to race and the new power-ups. Nothing is written to the save.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_hats.gd -- out=<folder>

var out_dir := "user://captures"
var frame := 0
var menu: Node
var main: Node2D
const HATS := ["hat_crown", "hat_wizard", "hat_santa", "glasses_star", "hat_party", "hat_top"]


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_d: float) -> bool:
	frame += 1
	var save := root.get_node("Save")
	if frame == 1:
		save.admin = true
		save.equipped["hat"] = "hat_crown"
		menu = (load("res://scenes/menu.tscn") as PackedScene).instantiate()
		root.add_child(menu)
	if frame == 40:
		menu.account_panel.visible = false
		menu.admin_bar.visible = false
	for i in HATS.size():
		if frame == 60 + i * 12:
			menu.inky.set_hat(HATS[i])
		if frame == 68 + i * 12:
			_shot("h%d_%s" % [i, HATS[i]])
	if frame == 140:
		menu.open_shop()
		menu.shop_panel.cat = "hat"
		menu.shop_panel.selected = "hat_wizard"
		menu.shop_panel._refresh()
	if frame == 170:
		_shot("h7_shop")
		menu.queue_free()
		main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(main)
	if frame == 173:
		main.persist = false
		main.set_process(false)
		main.inky.hat_id = "hat_top"
		main.level = 0
		main.new_run(12)
		main.state = main.State.TITLE
		main.start_playing()
	if frame > 173 and frame < 300:
		main.tick(1.0 / 60.0)
		if frame == 200:
			main.activate_power("rainbow", main.inky.position)
			main.bounce_charges = 2
			main.ice_t = 0.0
			# A ghost a little ahead of Inky.
			var g := PackedFloat32Array()
			for k in 200:
				g.append_array([k * 0.2, 360.0 + sin(k * 0.3) * 60.0, -k * 80.0 - 150.0])
			main.ghost = g
			main.ghost_label = "BEST RUN"
		if frame >= 205 and frame < 280:
			# Draw a wiggly road ahead.
			var isl: Island = main.gen.get_island(main.target_id)
			if isl != null and frame == 205:
				main.begin_stroke(main.track.end_point())
			if isl != null and main.drawing:
				main.set_finger(main.track.end_point().lerp(isl.entry(), 0.08) + Vector2(sin(frame * 0.3) * 30.0, 0))
	if frame == 300:
		_shot("h8_run")
		save.admin = false
		return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
