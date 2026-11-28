extends Node3D
## Main menu: 3D Inky on a floating sketchbook page, gooey ink buttons,
## scarf customisation and settings.
## Touch Inky to make them hop; drag sideways to spin them; their eyes follow your finger.

const GAME_SCENE := "res://scenes/main.tscn"
const DROPLET: PackedScene = preload("res://assets/models/droplet.glb")
const PAPER: Shader = preload("res://game3d/paper.gdshader")
const POKE_LINES := [
	"Hehe! That tickles!", "Boop!", "Draw me a road!", "Again! Again!",
	"I'm ready!", "Careful, I'm wet ink!", "Let's go!",
]
const CAM_HOME := Vector3(0.0, 1.45, 5.6)
const LOOK_HOME := Vector3(0.0, 0.27, 0.0)
const CAM_CLOSE := Vector3(0.0, 1.35, 4.5)
const LOOK_CLOSE := Vector3(0.0, -0.45, 0.0)

var camera: Camera3D
var inky: Inky3D
var home_island: MeshInstance3D
var far_islands: Array[MeshInstance3D] = []
var far_base: Array[Vector3] = []
var droplets: Array[Node3D] = []
var background: Background
var goo: GooLayer
var title_box: Control
var menu_box: Control
var best_pill: Label
var bubble: Label
var style_sheet: PanelContainer
var settings_sheet: PanelContainer
var swatches: Array[SwatchButton] = []
var vib_toggle: Button
var narr_toggle: Button
var tutorial_button: Button
var safe_top := 0.0
var t := 0.0
var zoom := 0.0
var zoom_target := 0.0
var pressing := false
var press_pos := Vector2.ZERO
var moved := false
var idle_look := 0.0
var bubble_t := 0.0


func _ready() -> void:
	safe_top = UiKit.safe_top(get_viewport())
	Music.play("menu")
	_build_world()
	_build_ui()


# ------------------------------------------------------------------ world

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -1
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8a6ff")
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	background = Background.new()
	bg_layer.add_child(background)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	sun.light_color = Color("#fff3e0")
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)

	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 30.0
	add_child(camera)
	camera.make_current()
	camera.position = CAM_HOME
	camera.look_at(LOOK_HOME)

	home_island = _island(Vector2(1.25, 1.0), 0.3, 11, Color("#fffaf0"), Color("#f0dfbd"), true)
	var far := [
		[Vector3(-2.4, -1.6, -5.5), Vector2(1.0, 0.75), Color("#f3f8ff"), Color("#cfdcf5"), 0.5],
		[Vector3(2.5, 0.4, -8.5), Vector2(1.1, 0.8), Color("#fff3f6"), Color("#f2cfd9"), -0.4],
		[Vector3(-1.3, 2.6, -12.0), Vector2(1.2, 0.9), Color("#f3fff4"), Color("#cde8cf"), 0.2],
		[Vector3(1.8, -2.9, -4.0), Vector2(0.7, 0.55), Color("#fffbe8"), Color("#efe0a8"), 0.9],
	]
	for i in far.size():
		var f: Array = far[i]
		var mi := _island(f[1], 0.22, 20 + i, f[2], f[3], false)
		mi.position = f[0]
		mi.rotation = Vector3(0.3, f[4], 0.0)
		far_islands.append(mi)
		far_base.append(f[0])

	inky = Inky3D.new()
	inky.position = Vector3(0.0, 0.0, 0.15)
	add_child(inky)

	for i in 3:
		var d := DROPLET.instantiate() as Node3D
		add_child(d)
		d.scale = Vector3.ONE * 0.26
		var mi := d.find_child("Droplet", true, false) as MeshInstance3D
		if mi != null:
			mi.material_override = Inky3D.toon(Color("#49c6ff"), 0.9, 0.06)
		droplets.append(d)


func _island(half: Vector2, thick: float, seed_value: int, paper: Color, edge: Color, road: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = IslandMesh.build(IslandMesh.blob(half, seed_value), thick)
	var top := ShaderMaterial.new()
	top.shader = PAPER
	top.set_shader_parameter("paper", paper)
	top.set_shader_parameter("show_road", road)
	top.set_shader_parameter("margin_x", -half.x * 0.62)
	top.set_shader_parameter("light_scale", 0.12)
	mi.set_surface_override_material(0, top)
	mi.set_surface_override_material(1, Inky3D.toon(edge, 0.0, 0.02))
	mi.set_surface_override_material(2, Inky3D.toon(edge.darkened(0.25), 0.0))
	add_child(mi)
	return mi


# ------------------------------------------------------------------ UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.make_theme()
	layer.add_child(root)

	goo = GooLayer.new()
	root.add_child(goo)

	title_box = _full(root)
	var logo := _label("INKBOUND", 118, Color.WHITE, 22)
	_place_wide(logo, 0.06, safe_top - 10.0, safe_top + 130.0)
	title_box.add_child(logo)
	var sub := _label("DRAW OR DIE", 48, UiKit.ORANGE, 14)
	_place_wide(sub, 0.06, safe_top + 118.0, safe_top + 184.0)
	title_box.add_child(sub)

	best_pill = _label("", 32, UiKit.INK_DARK, 0)
	best_pill.text = "LEVEL %d   -   BEST %d m" % [Save.unlocked_level(), Save.best] if Save.best > 0 or Save.total_stars() > 0 else "NEW HERE? TAP PLAY!"
	_place_center(best_pill, 0.06, Vector2(430, 64))
	best_pill.offset_top += safe_top + 240.0
	best_pill.offset_bottom += safe_top + 240.0
	title_box.add_child(best_pill)

	menu_box = _full(root)
	var play := _goo_button("PLAY", 76, Color("#ff7a3d"), Vector2(440, 132), 0.665, 0.0)
	play.pressed.connect(_on_play)
	var endless := _goo_button("ENDLESS", 46, Color("#18b39a"), Vector2(330, 100), 0.775, 0.0)
	endless.pressed.connect(_on_endless)
	var style := _goo_button("STYLE", 44, Color("#9b6cf0"), Vector2(236, 100), 0.88, -132.0)
	style.pressed.connect(open_style)
	var settings := _goo_button("SETTINGS", 38, Color("#2f6fe4"), Vector2(236, 100), 0.88, 132.0)
	settings.pressed.connect(open_settings)
	goo.add_target(best_pill, UiKit.GOLD)

	bubble = _label("", 32, UiKit.INK_DARK, 0)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color.WHITE
	bs.set_corner_radius_all(30)
	bs.set_border_width_all(5)
	bs.border_color = UiKit.INK_DARK
	bs.content_margin_left = 26
	bs.content_margin_right = 26
	bs.content_margin_top = 12
	bs.content_margin_bottom = 14
	bubble.add_theme_stylebox_override("normal", bs)
	bubble.visible = false
	root.add_child(bubble)

	_build_style_sheet(root)
	_build_settings_sheet(root)


func _goo_button(text: String, font_size: int, col: Color, sz: Vector2, anchor_y: float, x: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	for key in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
	b.add_theme_font_override("font", UiKit.font(900))
	b.add_theme_font_size_override("font_size", font_size)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, Color.WHITE)
	b.add_theme_color_override("font_outline_color", UiKit.INK_DARK)
	b.add_theme_constant_override("outline_size", 12)
	_place_center(b, anchor_y, sz)
	b.offset_left += x
	b.offset_right += x
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2(1.08, 0.86), 0.08)
		goo.splash(b)
		Save.vibrate(12))
	b.button_up.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))
	menu_box.add_child(b)
	goo.add_target(b, col)
	return b


func _sheet(root: Control, title: String) -> Array:
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UiKit.card_style())
	sheet.anchor_left = 0.5
	sheet.anchor_right = 0.5
	sheet.anchor_top = 1.0
	sheet.anchor_bottom = 1.0
	sheet.offset_left = -320.0
	sheet.offset_right = 320.0
	sheet.offset_top = -620.0
	sheet.offset_bottom = -50.0
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sheet.visible = false
	root.add_child(sheet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	sheet.add_child(v)
	v.add_child(_label(title, 52, UiKit.INK_DARK, 0))
	return [sheet, v]


func _build_style_sheet(root: Control) -> void:
	var made := _sheet(root, "INKY'S SCARF")
	style_sheet = made[0]
	var v: VBoxContainer = made[1]
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 18)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(grid)
	for i in Save.SCARF_COLORS.size():
		var sw := SwatchButton.new()
		sw.swatch = Save.SCARF_COLORS[i]
		sw.selected = i == Save.scarf
		sw.pressed.connect(_pick_scarf.bind(i))
		grid.add_child(sw)
		swatches.append(sw)
	var done := UiKit.primary_button("DONE", 52)
	done.custom_minimum_size = Vector2(380, 112)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(close_sheets)
	v.add_child(done)


func _build_settings_sheet(root: Control) -> void:
	var made := _sheet(root, "SETTINGS")
	settings_sheet = made[0]
	var v: VBoxContainer = made[1]
	vib_toggle = _setting_row(v, "Vibration", Save.vibration, func(on: bool) -> void:
		Save.set_vibration(on)
		Save.vibrate(30))
	_setting_row(v, "Music", Save.music, func(on: bool) -> void:
		Save.set_music(on)
		Music.refresh())
	narr_toggle = _setting_row(v, "Narrator jokes", Save.narrator, func(on: bool) -> void: Save.set_narrator(on))
	tutorial_button = UiKit.secondary_button("SHOW TUTORIAL AGAIN", 32)
	tutorial_button.custom_minimum_size = Vector2(540, 92)
	tutorial_button.pressed.connect(func() -> void:
		Save.reset_tutorial()
		tutorial_button.text = "TUTORIAL IS BACK ON!")
	v.add_child(tutorial_button)
	var ver := _label("Version %s" % ProjectSettings.get_setting("application/config/version", "0.1.0"), 26, UiKit.MUTED, 0)
	v.add_child(ver)
	var done := UiKit.primary_button("DONE", 52)
	done.custom_minimum_size = Vector2(380, 112)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(close_sheets)
	v.add_child(done)


func _setting_row(parent: VBoxContainer, text: String, value: bool, on_change: Callable) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	parent.add_child(row)
	var l := _label(text, 38, UiKit.INK_DARK, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := UiKit.secondary_button("", 36)
	b.custom_minimum_size = Vector2(170, 84)
	b.toggle_mode = true
	b.button_pressed = value
	_show_toggle(b)
	b.toggled.connect(func(on: bool) -> void:
		_show_toggle(b)
		on_change.call(on))
	row.add_child(b)
	return b


func _show_toggle(b: Button) -> void:
	b.text = "ON" if b.button_pressed else "OFF"
	UiKit.restyle(b, b.button_pressed)


# ------------------------------------------------------------------ actions

func _on_play() -> void:
	inky.poke()
	Save.vibrate(20)
	Session.open_levels()


func _on_endless() -> void:
	inky.poke()
	Save.vibrate(20)
	Session.play_endless()


func open_style() -> void:
	_open(style_sheet)
	zoom_target = 1.0


func open_settings() -> void:
	_open(settings_sheet)
	zoom_target = 0.5


func close_sheets() -> void:
	style_sheet.visible = false
	settings_sheet.visible = false
	menu_box.visible = true
	title_box.visible = true
	zoom_target = 0.0


func _open(sheet: PanelContainer) -> void:
	menu_box.visible = false
	title_box.visible = false
	sheet.visible = true
	sheet.pivot_offset = Vector2(sheet.size.x * 0.5, sheet.size.y)
	sheet.scale = Vector2(0.9, 0.9)
	sheet.modulate.a = 0.0
	var tw := sheet.create_tween().set_parallel(true)
	tw.tween_property(sheet, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(sheet, "modulate:a", 1.0, 0.18)


func _pick_scarf(i: int) -> void:
	Save.set_scarf(i)
	inky.set_scarf_color(Save.scarf_color())
	inky.poke()
	Save.vibrate(15)
	for k in swatches.size():
		swatches[k].selected = k == i
		swatches[k].queue_redraw()


func poke_inky() -> void:
	inky.poke()
	Save.vibrate(15)
	_say(POKE_LINES[randi() % POKE_LINES.size()])


func _say(text: String) -> void:
	bubble.text = text
	bubble.visible = true
	bubble.reset_size()
	bubble.pivot_offset = bubble.size * Vector2(0.5, 1.0)
	bubble.scale = Vector2(0.5, 0.5)
	bubble.create_tween().tween_property(bubble, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bubble_t = 1.8


# ------------------------------------------------------------------ input + frame

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pressing = true
			moved = false
			press_pos = event.position
			inky.look_at_screen(event.position, camera)
			idle_look = 2.5
		else:
			pressing = false
			inky.release()
			if not moved and not style_sheet.visible and not settings_sheet.visible:
				var head := camera.unproject_position(inky.global_position + Vector3(0, 0.7, 0))
				if event.position.distance_to(head) < 170.0:
					poke_inky()
	elif event is InputEventMouseMotion:
		inky.look_at_screen(event.position, camera)
		idle_look = 2.5
		if pressing:
			if event.position.distance_to(press_pos) > 14.0:
				moved = true
			if moved:
				inky.drag_yaw(event.relative.x)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if style_sheet.visible or settings_sheet.visible:
			close_sheets()
		else:
			get_tree().quit()


func _process(delta: float) -> void:
	t += delta
	zoom = lerpf(zoom, zoom_target, 1.0 - exp(-6.0 * delta))
	var z := smoothstep(0.0, 1.0, zoom)
	var sway := Vector3(sin(t * 0.3) * 0.08, sin(t * 0.45) * 0.04, 0.0)
	camera.position = CAM_HOME.lerp(CAM_CLOSE, z) + sway
	camera.look_at(LOOK_HOME.lerp(LOOK_CLOSE, z))

	var bob := sin(t * 0.8) * 0.035
	home_island.position.y = bob
	inky.position.y = bob
	for i in far_islands.size():
		far_islands[i].position = far_base[i] + Vector3(0.0, sin(t * 0.5 + i * 1.7) * 0.12, 0.0)
	for i in droplets.size():
		var a := t * 0.55 + TAU * i / droplets.size()
		droplets[i].position = Vector3(cos(a) * 1.35, 0.95 + sin(t * 1.4 + i) * 0.18 + i * 0.12, sin(a) * 0.9 - 0.2)
		droplets[i].rotation.y = t * 1.5 + i

	idle_look -= delta
	if idle_look <= 0.0:
		inky.look_target = Vector2(randf_range(-0.8, 0.8), randf_range(-0.4, 0.6))
		idle_look = randf_range(1.2, 2.6)

	title_box.position.y = sin(t * 1.6) * 6.0
	background.set_view(-t * 30.0, 0.0, delta)

	if bubble.visible:
		bubble_t -= delta
		var head := camera.unproject_position(inky.global_position + Vector3(0, 1.75, 0))
		bubble.position = head - Vector2(bubble.size.x * 0.5, bubble.size.y)
		if bubble_t <= 0.0:
			bubble.visible = false


# ------------------------------------------------------------------ helpers

func _full(parent: Control) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


func _label(text: String, font_size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UiKit.font(900))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", UiKit.INK_DARK)
		l.add_theme_constant_override("outline_size", outline)
	return l


func _place_wide(c: Control, anchor_y: float, top: float, bottom: float) -> void:
	c.anchor_left = 0.0
	c.anchor_right = 1.0
	c.anchor_top = anchor_y
	c.anchor_bottom = anchor_y
	c.offset_left = 0.0
	c.offset_right = 0.0
	c.offset_top = top
	c.offset_bottom = bottom


func _place_center(c: Control, anchor_y: float, sz: Vector2) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = anchor_y
	c.anchor_bottom = anchor_y
	c.offset_left = -sz.x * 0.5
	c.offset_right = sz.x * 0.5
	c.offset_top = -sz.y * 0.5
	c.offset_bottom = sz.y * 0.5
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
