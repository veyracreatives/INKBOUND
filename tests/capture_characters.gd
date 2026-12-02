extends SceneTree
## Screenshots of the character screen (every character), the home screen with a character
## picked, and all characters in their 2D run look. Nothing is written to the save.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_characters.gd -- out=<folder>

const STEP := 40

var out_dir := "user://captures"
var frame := 0
var node: Node
var lineup: Node2D
var count := 0
var done_at := 0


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


func _process(_d: float) -> bool:
	frame += 1
	var save := root.get_node("Save")
	if frame == 1:
		_open("res://scenes/characters.tscn")
		count = node.ids.size()
		done_at = 40 + count * STEP
	if frame > 1 and frame < done_at:
		var k := frame - 40
		if k >= 0 and k % STEP == 0 and k > 0:
			node._step(1)
		if k >= 0 and k % STEP == 30:
			_shot("c%02d_%s" % [k / STEP, node.ids[node.index]])
	if frame == done_at:
		save.equipped["character"] = "char_cog"
		save.admin = true
		_open("res://scenes/menu.tscn")
	if frame == done_at + 40:
		node.account_panel.visible = false
		node.admin_bar.visible = false
	if frame == done_at + 70:
		_shot("m1_menu_cog")
		save.admin = false
		save.equipped["character"] = ""
		node.queue_free()
		node = null
		lineup = Node2D.new()
		root.add_child(lineup)
		var bg := ColorRect.new()
		bg.color = Color("#bfe8ff")
		bg.size = Vector2(720, 1560)
		lineup.add_child(bg)
		var C: GDScript = load("res://game/characters.gd")
		var I: GDScript = load("res://game/inky.gd")
		for i in C.LIST.size():
			var k2: Node2D = I.new()
			k2.char_id = String(C.LIST[i].id)
			k2.position = Vector2(130 + (i % 3) * 230, 200 + (i / 3) * 290)
			k2.scale = Vector2(2.6, 2.6)
			k2.mode = I.Mode.RUN
			lineup.add_child(k2)
	if lineup != null:
		for k3 in lineup.get_children():
			if k3.has_method("advance"):
				k3.advance(1.0 / 60.0)
	if frame == done_at + 110:
		_shot("m2_lineup_2d")
		return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
