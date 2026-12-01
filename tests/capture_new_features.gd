extends SceneTree
## Screenshots of the menu (daily button, sticker book button), the sticker book, the daily
## page with the challenge box, and an endless run showing a crumbling island, a sliding
## island, stepping stones, a lost critter and a mini-boss, plus the game-over challenge button.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_new_features.gd -- out=<folder>
## Progress is faked in memory only.

var out_dir := "user://captures"
var frame := 0
var node: Node
var main: Node2D


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _open(scene: String) -> void:
	if node != null:
		node.queue_free()
	node = (load(scene) as PackedScene).instantiate()
	root.add_child(node)


func _look(y: float) -> void:
	main.camera.position = Vector2(360.0, y)
	main.camera.reset_smoothing()
	main.world.queue_redraw()


func _find(pred: Callable) -> Island:
	for isl in main.gen.islands:
		if pred.call(isl):
			return isl
	return null


func _process(_delta: float) -> bool:
	frame += 1
	match frame:
		1:
			var save := root.get_node("Save")
			save.goals["stickers"] = ["bumble", "sprout", "hoppy", "pip", "boo", "comet", "orbit", "tock"]
			save.goals["story_seen"] = true
			_open("res://scenes/menu.tscn")
		70:
			_shot("f1_menu")
			node.open_stickers()
		100:
			_shot("f2_stickers")
			node.sticker_panel.close()
			node.daily_panel.open(0.0)
		130:
			node.daily_panel.code_edit.text = "83FC-DFWK-3D7P"
			var sc: ScrollContainer = node.daily_panel.find_children("*", "ScrollContainer", true, false)[0]
			sc.scroll_vertical = 2000
		140:
			_shot("f3_daily_challenge")
			node.queue_free()
			node = null
			main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
			root.add_child(main)
		143:
			main.persist = false
			main.set_process(false)
			main.level = 0
			main.new_run(4)
			main.state = main.State.TITLE
			main.start_playing()
			main.gen.ensure_until(-60000.0)
			var c := _find(func(i: Island) -> bool: return i.crumble)
			if c:
				c.crumble_t = 4.6
				_look(c.center.y)
		150:
			_shot("f4_crumble")
			var s := _find(func(i: Island) -> bool: return i.slide_amp > 0.0)
			if s:
				_look(s.center.y)
		156:
			_shot("f5_slide")
			var st := _find(func(i: Island) -> bool: return i.stone)
			if st:
				_look(st.center.y - 150.0)
		162:
			_shot("f6_stones")
			if not main.gen.critters.is_empty():
				_look(main.gen.critters[0].pos.y)
		168:
			_shot("f7_critter")
			main.boss.visible = true
			main.boss.setup(Levels.BOSSES[6], main, 0)
			main.mb_active = true
		230:
			main.boss.damage(0.4)
		240:
			_shot("f8_rival")
			main.mb_active = false
			main.boss.visible = false
			main.hud.show_game_over(1450, 1600, 120, false, "", "fell")
			main.hud.over_ui.visible = true
			main.hud.challenge_note("Code: 83FC-DFWK-3D7P")
		260:
			_shot("f9_over")
			return true
	if main != null and frame > 168 and frame < 240:
		main.boss.step(1.0 / 60.0)
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
