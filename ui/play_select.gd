extends Node3D
## "Pick a book" screen after PLAY: the Adventure book (the 50-level worlds) and the Boss
## Fights book. Both float in 3D with their painted covers and their own aura. Tapping one
## sends the other away, glides the chosen book forward, swings its cover open, flips a
## few pages and dives into the glowing paper - one smooth timeline.

const BOOK: PackedScene = preload("res://assets/models/book.glb")
const LOOKS := {
	"adventure": {"cover": Color("#2f8f5b"), "trim": Color("#ffc93c"), "gem": Color("#49c6ff"), "page": Color("#fff4dc"),
		"aura": Color("#ffd86b"), "title": "ADVENTURE", "sub": "10 worlds  •  100 levels",
		"art": "res://assets/books/cover_adventure.png"},
	"boss": {"cover": Color("#3b1d52"), "trim": Color("#c9a24a"), "gem": Color("#ff3b4e"), "page": Color("#f3e3ff"),
		"aura": Color("#b13cff"), "title": "BOSS FIGHTS", "sub": "", "art": "res://assets/books/cover_boss.png"},
}
## Each book turned a little towards the middle (its outer edge further away).
const SPOTS := {"adventure": Vector3(-0.66, 0.0, 0.0), "boss": Vector3(0.66, 0.0, 0.0)}
const TURN := {"adventure": -0.3, "boss": 0.3}
const SCALE := 1.02

var camera: Camera3D
var books := {}
var mats := {}
var aura: AuraLayer
var front: FrontLayer
var labels := {}
var flash: ColorRect
var back_btn: Button
var t := 0.0
var chosen := ""
var _cam_home := Vector3(0.0, 0.92, 3.6)
var hint: Label


func _ready() -> void:
	Music.play("menu")
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -1
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d8c8ff")
	env.ambient_light_energy = 0.5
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
	aura = AuraLayer.new()
	aura.screen = self
	bg.add_child(aura)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, -30.0, 0.0)
	sun.light_energy = 1.0
	add_child(sun)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 42.0
	camera.position = _cam_home
	add_child(camera)
	camera.make_current()
	camera.look_at(Vector3(0.0, 0.92, 0.0))

	for kind in ["adventure", "boss"]:
		# A pivot at the book's centre, so it turns and moves around its middle.
		var holder := Node3D.new()
		holder.scale = Vector3.ONE * SCALE
		holder.position = SPOTS[kind]
		holder.rotation.y = TURN[kind]
		add_child(holder)
		var b := BOOK.instantiate() as Node3D
		b.position = Vector3(-0.5, 0.0, 0.0)
		holder.add_child(b)
		books[kind] = holder
		mats[kind] = _paint(b, LOOKS[kind])

	var ui := CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.make_theme()
	ui.add_child(root)
	front = FrontLayer.new()
	front.screen = self
	root.add_child(front)
	var title := BrushTitle.new()
	title.text = "PICK A BOOK"
	title.font_size = 120
	title.seed_value = 4
	title.name = "Title"
	root.add_child(title)
	for kind in ["adventure", "boss"]:
		labels[kind] = BookLabel.new()
		labels[kind].look = LOOKS[kind].duplicate()
		if kind == "boss":
			labels[kind].look.sub = _boss_count_text()
		labels[kind].kind = kind
		root.add_child(labels[kind])
	hint = Label.new()
	hint.text = "Tap a book to open it"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font", UiKit.font(800))
	hint.add_theme_font_size_override("font_size", 30)
	hint.add_theme_color_override("font_color", UiKit.MUTED)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint)
	back_btn = UiKit.secondary_button("‹ BACK", 34)
	back_btn.custom_minimum_size = Vector2(190, 84)
	back_btn.pressed.connect(func() -> void:
		if chosen == "":
			Session.open_menu())
	root.add_child(back_btn)
	flash = ColorRect.new()
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(1, 1, 0.95, 0.0)
	root.add_child(flash)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var top := UiKit.safe_top(get_viewport())
	var title: Control = front.get_parent().get_node("Title")
	title.position = Vector2(20.0, top + 120.0)
	title.size = Vector2(vs.x - 40.0, 150.0)
	back_btn.position = Vector2(20.0, top + 20.0)
	back_btn.size = back_btn.custom_minimum_size
	hint.position = Vector2(0.0, vs.y - 230.0)
	hint.size = Vector2(vs.x, 50.0)


## Gives the book's parts cartoon materials in this book's colours. (No ink outline here:
## on these meshes the outline pass stops the paper background from drawing.)
func _paint(b: Node3D, look: Dictionary) -> Dictionary:
	var cover := Inky3D.toon(look.cover, 0.35)
	var trim := Inky3D.toon(look.trim, 0.8)
	var gem := Inky3D.toon(look.gem, 1.0)
	var page := Inky3D.toon(look.page, 0.1, 0.0)
	var light := Inky3D.toon(look.page, 0.0, 0.0)
	var edge := Inky3D.toon((look.page as Color).darkened(0.22), 0.0, 0.0)
	var ribbon := Inky3D.toon(look.gem, 0.4, 0.0)
	# The painted picture on the cover (unlit, so the painting keeps its colours).
	var art := StandardMaterial3D.new()
	art.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	art.albedo_texture = load(String(look.art)) if ResourceLoader.exists(String(look.art)) else null
	art.albedo_color = Color(0.97, 0.97, 0.97)
	art.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Loose pages: paper on both sides.
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = look.page
	leaf.roughness = 1.0
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		var m: Material = cover
		if n.begins_with("Frame") or n.begins_with("Corner") or n.begins_with("BackCorner") or n.begins_with("SpineBand") \
				or n == "Emblem" or n == "Clasp":
			m = trim
		elif n == "Gem":
			m = gem
		elif n == "Pages":
			m = page
		elif n.begins_with("PageEdge"):
			m = edge
		elif n == "PageFront":
			m = light
		elif n == "CoverArt":
			m = art
		elif n.begins_with("LeafPage"):
			m = leaf
		elif n == "Ribbon":
			m = ribbon
		(mi as MeshInstance3D).material_override = m
	return {"gem": gem, "light": light, "look": look}


func _process(delta: float) -> void:
	t += delta
	for kind in books:
		var b: Node3D = books[kind]
		if chosen == "":
			var off := 0.0 if kind == "adventure" else 1.7
			b.position.y = SPOTS[kind].y + sin(t * 1.4 + off) * 0.045
			b.rotation.z = sin(t * 0.9 + off) * 0.022
			b.rotation.y = TURN[kind] + sin(t * 0.6 + off) * 0.06
			b.rotation.x = sin(t * 0.75 + off * 0.7) * 0.03
		# Gems pulse.
		var g: Color = mats[kind].look.gem
		mats[kind].gem.set_shader_parameter("albedo", g.lerp(Color.WHITE, 0.15 + 0.15 * sin(t * 3.0 + (0.0 if kind == "adventure" else 1.0))))
		var lab: BookLabel = labels[kind]
		var base := camera.unproject_position(b.position + Vector3(0.0, -0.1, 0.0))
		lab.position = base - Vector2(150, 0)
		lab.size = Vector2(300, 110)
	hint.modulate.a = (0.55 + 0.45 * sin(t * 2.5)) if chosen == "" else maxf(0.0, hint.modulate.a - delta * 4.0)
	aura.queue_redraw()
	front.queue_redraw()


## Screen centre of a book (for auras and taps).
func book_screen(kind: String) -> Vector2:
	var b: Node3D = books[kind]
	return camera.unproject_position(b.position + Vector3(0.0, 0.68 * b.scale.y, 0.0))


func book_screen_size(kind: String) -> float:
	var b: Node3D = books[kind]
	var a := camera.unproject_position(b.position)
	var top := camera.unproject_position(b.position + Vector3(0.0, 1.36 * b.scale.y, 0.0))
	return a.distance_to(top)


func _unhandled_input(event: InputEvent) -> void:
	if chosen != "" or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	for kind in books:
		var c := book_screen(kind)
		var h := book_screen_size(kind)
		if absf(event.position.x - c.x) < h * 0.42 and absf(event.position.y - c.y) < h * 0.6:
			open_book(kind)
			return


## "1 boss  •  more on the way" (counts the real bosses in the book).
func _boss_count_text() -> String:
	var n := 0
	for id in Bosses.ORDER:
		if Bosses.exists(String(id)) and Bosses.has_modes(String(id)):
			n += 1
	return UiKit.plural("%d boss  •  more on the way", "%d bosses  •  more on the way", "Bosses: %d  •  more on the way", n)


## The opening animation, then on into the book's screen. One timeline whose steps overlap,
## so it flows: a squash on the tap, the other book drifts away, the chosen one glides to
## the middle, the cover swings open, three pages flip, the paper lights up, and the camera
## eases into it.
func open_book(kind: String) -> void:
	chosen = kind
	Save.vibrate(25)
	Music.sfx("connect", 0.85)
	var b: Node3D = books[kind]
	var other: Node3D = books["boss" if kind == "adventure" else "adventure"]
	var cover := b.find_child("Cover", true, false) as Node3D
	var leaves: Array = []
	for i in 3:
		var lf := b.find_child("Leaf%d" % i, true, false) as Node3D
		if lf != null:
			leaves.append(lf)
	var tw := create_tween().set_parallel(true)
	# The tap: a little squash and back.
	tw.tween_property(b, "scale", Vector3.ONE * SCALE * 0.93, 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector3.ONE * 0.95, 0.7).set_delay(0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# The other book drifts off to the side, shrinking.
	var away := other.position + Vector3(signf(other.position.x) * 2.4, -0.5, -0.8)
	tw.tween_property(other, "position", away, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(other, "scale", Vector3.ONE * 0.45, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(other, "rotation:y", other.rotation.y + signf(other.position.x) * 0.8, 0.65).set_trans(Tween.TRANS_SINE)
	for k in labels:
		tw.tween_property(labels[k], "modulate:a", 0.0, 0.3)
	tw.tween_property(back_btn, "modulate:a", 0.0, 0.3)
	# The chosen book glides to the middle (a bit right, so the open spread is centred).
	tw.tween_property(b, "position", Vector3(0.48, 0.0, 0.3), 0.8).set_delay(0.05).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(b, "rotation", Vector3.ZERO, 0.8).set_delay(0.05).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)
	# The cover swings open as it arrives.
	if cover != null:
		tw.tween_callback(func() -> void: Music.sfx("page_turn", 0.85)).set_delay(0.6)
		tw.tween_property(cover, "rotation:y", deg_to_rad(-170.0), 1.05).set_delay(0.6) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	# A few pages flip after it.
	for i in leaves.size():
		var at := 0.95 + i * 0.13
		tw.tween_callback(func() -> void: Music.sfx("page_turn", randf_range(1.0, 1.2), -6.0)).set_delay(at)
		tw.tween_property(leaves[i], "rotation:y", deg_to_rad(-166.0 + i * 2.0), 0.75).set_delay(at) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# The paper lights up.
	tw.tween_callback(func() -> void: Music.sfx("powerup", 0.8)).set_delay(1.15)
	tw.tween_method(func(k: float) -> void:
		var look: Dictionary = mats[kind].look
		mats[kind].light.set_shader_parameter("albedo", (look.page as Color).lerp(Color(1.6, 1.5, 1.2), k))
		front.glow = k, 0.0, 1.0, 0.9).set_delay(1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void: front.burst(book_screen(kind), LOOKS[kind].aura)).set_delay(1.75)
	# Then the camera eases into the pages and everything fades to white.
	var page_center := Vector3(0.48, 0.0, 0.3) + Vector3(0.04, 0.68, 0.0)
	tw.tween_property(camera, "position", page_center + Vector3(0.0, 0.0, 0.55), 0.95).set_delay(1.8) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(camera, "fov", 28.0, 0.95).set_delay(1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(flash, "color:a", 1.0, 0.45).set_delay(2.3)
	await tw.finished
	if kind == "adventure":
		Session.open_levels(-1, Color(1, 1, 0.95))
	else:
		Session.open_boss(Color(1, 1, 0.95))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and chosen == "":
		Session.open_menu()


## Behind the books: each book's aura (warm rays for Adventure, a dark smoky glow for Boss
## Fights).
class AuraLayer:
	extends Control

	var screen

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var t: float = screen.t
		for kind in ["adventure", "boss"]:
			if screen.chosen != "" and screen.chosen != kind:
				continue
			var c: Vector2 = screen.book_screen(kind)
			var h: float = screen.book_screen_size(kind)
			var col: Color = screen.LOOKS[kind].aura
			if kind == "adventure":
				for i in 12:
					var a := t * 0.25 + i * TAU / 12.0
					var r1 := h * 0.95
					draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a - 0.08), sin(a - 0.08)) * r1,
						c + Vector2(cos(a + 0.08), sin(a + 0.08)) * r1]), Color(col, 0.18))
				UiKit.draw_glow(self, c, h * 0.85, Color(col, 0.75))
			else:
				for i in 7:
					var a2 := t * (0.6 + i * 0.07) + i * 1.3
					var wob := Vector2(cos(a2), sin(a2 * 1.3)) * h * 0.12
					UiKit.draw_glow(self, c + wob, h * (0.55 + 0.08 * sin(t * 2.0 + i)), Color(col.lerp(Color("#ff2a4a"), float(i % 2) * 0.6), 0.35))
				UiKit.draw_glow(self, c, h * 0.8, Color(0.25, 0.05, 0.35, 0.55))


## In front: sparkles for Adventure, rising embers for Boss Fights, and the light
## bursting out of an opened book.
class FrontLayer:
	extends Control

	var screen
	var glow := 0.0
	var _bursts: Array = []

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func burst(c: Vector2, col: Color) -> void:
		for i in 60:
			var a := randf() * TAU
			_bursts.append({"p": c, "v": Vector2(cos(a), sin(a)) * randf_range(200.0, 700.0), "life": 1.0, "c": col})

	func _process(delta: float) -> void:
		for b in _bursts:
			b.p += b.v * delta
			b.v *= 1.0 - 1.5 * delta
			b.life -= delta * 1.2
		_bursts = _bursts.filter(func(b: Dictionary) -> bool: return b.life > 0.0)

	func _draw() -> void:
		var t: float = screen.t
		for kind in ["adventure", "boss"]:
			if screen.chosen != "" and screen.chosen != kind:
				continue
			var c: Vector2 = screen.book_screen(kind)
			var h: float = screen.book_screen_size(kind)
			for i in 14:
				var seed := float(i) * 12.9898
				var u := fposmod(t * (0.12 + fmod(seed, 0.07)) + fmod(seed * 0.37, 1.0), 1.0)
				var x := c.x + (fmod(seed * 7.13, 1.0) - 0.5) * h * 0.95 + sin(t * 1.5 + seed) * 10.0
				var y := c.y + h * 0.55 - u * h * 1.25
				var a := sin(u * PI)
				if kind == "adventure":
					UiKit.draw_star(self, Vector2(x, y), 7.0 * a + 2.0, Color(1.0, 0.95, 0.6, a))
				else:
					draw_circle(Vector2(x, y), 4.0 * a + 1.5, Color(1.0, 0.35 + 0.3 * fmod(seed, 1.0), 0.25, a))
		if glow > 0.02 and screen.chosen != "":
			var cc: Vector2 = screen.book_screen(screen.chosen)
			var hh: float = screen.book_screen_size(screen.chosen)
			for i in 16:
				var ang: float = screen.t * 0.6 + i * TAU / 16.0
				draw_colored_polygon(PackedVector2Array([cc, cc + Vector2(cos(ang - 0.05), sin(ang - 0.05)) * hh * 2.0 * glow,
					cc + Vector2(cos(ang + 0.05), sin(ang + 0.05)) * hh * 2.0 * glow]), Color(1, 0.97, 0.8, 0.25 * glow))
			UiKit.draw_glow(self, cc, hh * 1.4 * glow, Color(1, 0.97, 0.85, 0.85 * glow))
		for b in _bursts:
			UiKit.draw_star(self, b.p, 9.0 * b.life, Color(b.c, b.life))


## The name plate under a book.
class BookLabel:
	extends Control

	var look := {}
	var kind := ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var boss := kind == "boss"
		var r := Rect2(Vector2(10, 6), Vector2(size.x - 20, 64))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#2a1840") if boss else Color("#fff4dc")
		sb.set_corner_radius_all(32)
		sb.set_border_width_all(5)
		sb.border_color = (look.trim as Color) if boss else UiKit.INK_DARK
		sb.shadow_color = Color(0.1, 0.05, 0.2, 0.3)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 5)
		draw_style_box(sb, r)
		UiKit.draw_text(self, String(look.title), size.x * 0.5, 50, 32, Color("#ffd7a0") if boss else UiKit.INK_DARK)
		UiKit.draw_text(self, String(look.sub), size.x * 0.5, 102, 22, Color("#8a6ad8") if boss else UiKit.MUTED, 0, 800)
