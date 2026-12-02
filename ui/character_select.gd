extends Node3D
## The character screen: one character at a time on a little stage, alive with its idle
## animation and effects. Swipe or tap the arrows to browse; SELECT to play as it, or BUY /
## see how to unlock it.

const STAGE := Vector3(0.0, 0.0, 0.0)

var camera: Camera3D
var hero: Inky3D
var stage: MeshInstance3D
var ids: Array[String] = []
var index := 0
var name_label: Label
var tag_label: Label
var note_label: Label
var action: Button
var back_btn: Button
var left_btn: Button
var right_btn: Button
var wallet: ShopPanel.WalletPill
var dots: Control
var title: BrushTitle
var _drag_from := Vector2.INF
var _swap_t := 1.0


func _ready() -> void:
	Music.play("menu")
	for c in Characters.LIST:
		ids.append(String(c.id))
	index = maxi(0, ids.find(Characters.current()))
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -1
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e0d8ff")
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	var paper := ColorRect.new()
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://ui/paper_bg.gdshader")
	paper.material = pm
	bg.add_child(paper)
	var glow := Spotlight.new()
	glow.screen = self
	bg.add_child(glow)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
	add_child(sun)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 40.0
	camera.position = Vector3(0.0, 0.95, 3.5)
	add_child(camera)
	camera.make_current()
	camera.look_at(Vector3(0.0, 0.42, 0.0))
	# A round stage under the character.
	stage = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.95
	cyl.bottom_radius = 1.02
	cyl.height = 0.16
	stage.mesh = cyl
	stage.material_override = Inky3D.toon(Color("#fff4dc"), 0.2, 0.02)
	stage.position = Vector3(0.0, -0.08, 0.0)
	add_child(stage)
	var rim := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.93
	tor.outer_radius = 1.03
	rim.mesh = tor
	rim.material_override = Inky3D.toon(Color("#ffc93c"), 0.5)
	rim.position = Vector3(0.0, 0.0, 0.0)
	add_child(rim)
	hero = Inky3D.new()
	hero.char_id = ids[index]
	add_child(hero)
	_build_ui()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_show(false)


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.make_theme()
	ui.add_child(root)
	title = BrushTitle.new()
	title.text = "CHARACTERS"
	title.font_size = 104
	title.seed_value = 7
	root.add_child(title)
	back_btn = UiKit.secondary_button("‹ BACK", 34)
	back_btn.custom_minimum_size = Vector2(190, 84)
	back_btn.pressed.connect(func() -> void: Session.open_menu())
	root.add_child(back_btn)
	wallet = ShopPanel.WalletPill.new()
	wallet.custom_minimum_size = Vector2(230, 72)
	root.add_child(wallet)
	wallet.snap()
	name_label = _label("", 76, UiKit.INK_DARK)
	root.add_child(name_label)
	tag_label = _label("", 28, UiKit.MUTED)
	tag_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(tag_label)
	note_label = _label("", 26, UiKit.PURPLE)
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(note_label)
	action = UiKit.primary_button("SELECT", 50)
	action.pressed.connect(_act)
	root.add_child(action)
	left_btn = UiKit.secondary_button("‹", 60)
	left_btn.pressed.connect(func() -> void: _step(-1))
	root.add_child(left_btn)
	right_btn = UiKit.secondary_button("›", 60)
	right_btn.pressed.connect(func() -> void: _step(1))
	root.add_child(right_btn)
	dots = Control.new()
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.draw.connect(_draw_dots)
	root.add_child(dots)


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var top := UiKit.safe_top(get_viewport())
	back_btn.position = Vector2(20.0, top + 20.0)
	back_btn.size = back_btn.custom_minimum_size
	wallet.position = Vector2(vs.x - 250.0, top + 26.0)
	wallet.size = Vector2(230, 72)
	title.position = Vector2(20.0, top + 112.0)
	title.size = Vector2(vs.x - 40.0, 130.0)
	var by := vs.y
	action.size = Vector2(440, 128)
	action.position = Vector2(vs.x * 0.5 - 220.0, by - 200.0)
	dots.position = Vector2(0, by - 262.0)
	dots.size = Vector2(vs.x, 30)
	note_label.position = Vector2(40, by - 330.0)
	note_label.size = Vector2(vs.x - 80, 60)
	tag_label.position = Vector2(50, by - 420.0)
	tag_label.size = Vector2(vs.x - 100, 80)
	name_label.position = Vector2(0, by - 520.0)
	name_label.size = Vector2(vs.x, 96)
	for b in [left_btn, right_btn]:
		b.size = Vector2(104, 120)
	left_btn.position = Vector2(18.0, vs.y * 0.42 - 60.0)
	right_btn.position = Vector2(vs.x - 122.0, vs.y * 0.42 - 60.0)


func _process(delta: float) -> void:
	_swap_t = minf(1.0, _swap_t + delta * 3.0)
	var k := 1.0 - pow(1.0 - _swap_t, 3.0)
	hero.scale = Vector3.ONE * lerpf(0.55, 1.0, k)
	hero.rotation.y = (1.0 - k) * 1.2
	dots.queue_redraw()


func _step(d: int) -> void:
	index = (index + d + ids.size()) % ids.size()
	UiKit.tap()
	_show(true)


## Shows the current character (with a little pop-in when swapping).
func _show(animate: bool) -> void:
	var id := ids[index]
	var info := Characters.info(id)
	hero.set_character(id)
	if animate:
		_swap_t = 0.0
	name_label.text = String(info.name)
	var nc := Color(String(info.body))
	if nc.get_luminance() > 0.75:
		nc = Color(String(info.get("iris", "#5a8fd0")))
	name_label.add_theme_color_override("font_color", nc.darkened(0.25))
	tag_label.text = String(info.tag)
	var item_id := "char_" + id
	var it := Shop.item(item_id)
	var owned := Save.owns(item_id)
	var on := Characters.current() == id
	action.disabled = false
	if on:
		action.text = "SELECTED"
		action.disabled = true
		note_label.text = UiKit.t("Playing as %s") % String(info.name).capitalize()
	elif owned:
		action.text = "SELECT"
		note_label.text = ""
	elif Shop.sticker_page(item_id) >= 0:
		action.text = "LOCKED"
		action.disabled = true
		note_label.text = UiKit.t("Fill the %s sticker page to unlock!") % 			String(Worlds.info(Shop.sticker_page(item_id))["title"]).capitalize()
	elif Shop.boss_unlock(item_id) != "":
		action.text = "LOCKED"
		action.disabled = true
		var boss := String(Bosses.all().get(Shop.boss_unlock(item_id), {}).get("name", "the boss"))
		note_label.text = UiKit.t("Beat %s in Boss Fights to unlock!") % boss
	else:
		action.text = UiKit.t("BUY  %d") % int(it.price)
		action.disabled = Save.ink_balance() < int(it.price)
		note_label.text = "" if not action.disabled else UiKit.t("Collect %d more ink drops to unlock.") % (int(it.price) - Save.ink_balance())
	action.modulate.a = 0.55 if action.disabled and not on else 1.0


func _act() -> void:
	var id := ids[index]
	var item_id := "char_" + id
	if not Save.owns(item_id):
		if not Save.buy(item_id):
			return
		Music.sfx("buy")
		wallet.bump()
	else:
		Music.sfx("equip")
	Save.equip(item_id)
	Engage.event("character_pick", {"character": id})
	Save.vibrate(30)
	hero.poke()
	_show(false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		var pressed: bool = event.pressed
		if pressed:
			_drag_from = event.position
		elif _drag_from.is_finite():
			var dx: float = event.position.x - _drag_from.x
			if absf(dx) > 90.0:
				_step(-1 if dx > 0.0 else 1)
			elif event.position.distance_to(_drag_from) < 20.0:
				hero.poke()
				Music.sfx("tap", randf_range(0.95, 1.1), -4.0)
			_drag_from = Vector2.INF


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Session.open_menu()


func _draw_dots() -> void:
	var n := ids.size()
	var gap := minf(30.0, (dots.size.x - 60.0) / maxf(1.0, n - 1))
	var x0 := dots.size.x * 0.5 - (n - 1) * gap * 0.5
	for i in n:
		var c := Vector2(x0 + i * gap, 15)
		var owned := Save.owns("char_" + ids[i])
		var col := Color(String(Characters.info(ids[i]).body))
		dots.draw_circle(c, 11.0 if i == index else 8.0, UiKit.INK_DARK)
		dots.draw_circle(c, 8.0 if i == index else 5.5, col if owned else Color(0.6, 0.6, 0.65))


func _label(text: String, size_px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiKit.font(900))
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A soft spotlight glow behind the stage, tinted with the character's color.
class Spotlight:
	extends Control

	var screen: Node
	var t := 0.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var col := Color(String(Characters.info(screen.ids[screen.index]).body))
		var c := Vector2(size.x * 0.5, size.y * 0.4)
		for i in 6:
			var r := size.x * (0.62 - i * 0.08) + sin(t * 1.5) * 6.0
			draw_circle(c, r, Color(col, 0.06))
		for i in 12:
			var a := TAU * i / 12.0 + t * 0.12
			var p := PackedVector2Array([c, c + Vector2.from_angle(a - 0.06) * size.x, c + Vector2.from_angle(a + 0.06) * size.x])
			draw_colored_polygon(p, Color(1, 1, 1, 0.07))
