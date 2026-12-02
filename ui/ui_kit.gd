class_name UiKit
extends RefCounted
## Shared UI look: colours, fonts and button styles.

const INK_DARK := Color("#2a2350")
const ORANGE := Color("#ff7a3d")
const ORANGE_DARK := Color("#e0592a")
const CREAM := Color("#fff8e8")
const CREAM_DARK := Color("#efe3c8")
const PURPLE := Color("#6b4fa8")
const BLUE := Color("#2f6fe4")
const GOLD := Color("#ffc93c")
const MUTED := Color("#7d7396")
const FONT_FILE: FontFile = preload("res://assets/fonts/Nunito-VF.woff2")

static var _fonts := {}


static func font(weight: int = 800) -> Font:
	if not _fonts.has(weight):
		var fv := FontVariation.new()
		fv.base_font = FONT_FILE
		var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
		fv.variation_opentype = {tag: weight}
		_fonts[weight] = fv
	return _fonts[weight]


static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = font(800)
	th.default_font_size = 40
	return th


static func primary_button(text: String, font_size: int = 56) -> Button:
	return _button(text, font_size, ORANGE, ORANGE_DARK, Color.WHITE, 10)


static func secondary_button(text: String, font_size: int = 44) -> Button:
	return _button(text, font_size, CREAM, CREAM_DARK, INK_DARK, 0)


## Switches a button between the orange "on" look and the cream "off" look.
## Lets touches on cards, pictures and labels inside a scroll list reach the list, so a
## swipe anywhere scrolls it (buttons and text boxes still take their own taps).
static func pass_touches(node: Node) -> void:
	for c in node.get_children():
		if c is Control and not (c is BaseButton or c is LineEdit or c is ScrollContainer or c is Range):
			(c as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		pass_touches(c)


static func restyle(b: Button, primary: bool) -> void:
	var bg := ORANGE if primary else CREAM
	var down := ORANGE_DARK if primary else CREAM_DARK
	var fg := Color.WHITE if primary else INK_DARK
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_constant_override("outline_size", 10 if primary else 0)
	b.add_theme_stylebox_override("normal", _box(bg, false))
	b.add_theme_stylebox_override("hover", _box(bg, false))
	b.add_theme_stylebox_override("pressed", _box(down, true))
	b.add_theme_stylebox_override("hover_pressed", _box(down, true))


## Height (in game pixels) hidden by the status bar / camera hole on phones.
static func safe_top(vp: Viewport) -> float:
	if not OS.has_feature("mobile"):
		return 0.0
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.y <= 0:
		return 0.0
	return maxf(0.0, safe.position.y * vp.get_visible_rect().size.y / float(win.y))


static func card_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = CREAM
	s.set_corner_radius_all(40)
	s.set_border_width_all(6)
	s.border_color = INK_DARK
	s.shadow_color = Color(INK_DARK, 0.35)
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, 12)
	s.content_margin_left = 36
	s.content_margin_right = 36
	s.content_margin_top = 30
	s.content_margin_bottom = 34
	s.anti_aliasing = true
	return s


static func _button(text: String, font_size: int, bg: Color, bg_down: Color, fg: Color, outline: int) -> Button:
	var b := Button.new()
	b.button_down.connect(tap)
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font(900))
	b.add_theme_font_size_override("font_size", font_size)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_color_override("font_outline_color", INK_DARK)
	b.add_theme_constant_override("outline_size", outline)
	b.add_theme_stylebox_override("normal", _box(bg, false))
	b.add_theme_stylebox_override("hover", _box(bg, false))
	b.add_theme_stylebox_override("pressed", _box(bg_down, true))
	b.add_theme_stylebox_override("hover_pressed", _box(bg_down, true))
	b.add_theme_stylebox_override("disabled", _box(bg.darkened(0.15), false))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func() -> void: _squish(b, 0.93))
	b.button_up.connect(func() -> void: _squish(b, 1.0))
	return b


static func _box(c: Color, pressed: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(44)
	s.set_border_width_all(6)
	s.border_color = INK_DARK
	s.shadow_color = INK_DARK
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, 3 if pressed else 9)
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 8
	s.content_margin_bottom = 12
	s.anti_aliasing = true
	return s


static func _squish(b: Button, s: float) -> void:
	if not b.is_inside_tree():
		return
	b.create_tween().tween_property(b, "scale", Vector2(s, s), 0.08)


## Five-pointed star drawn on any canvas item.
static func draw_star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if r < 1.0:
		return
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI * 0.5 + PI * k / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.48))
	ci.draw_colored_polygon(pts, col)


## A star with a dark outline: gold when earned, pale when not.
static func draw_star_badge(ci: CanvasItem, c: Vector2, r: float, earned: bool) -> void:
	draw_star(ci, c, r * 1.42, INK_DARK)
	draw_star(ci, c, r, GOLD if earned else Color(1, 1, 1, 0.55))


## A golden padlock of height about 2 * r, centred on c.
static func draw_lock(ci: CanvasItem, c: Vector2, r: float) -> void:
	var body := Rect2(c + Vector2(-r * 0.8, -r * 0.15), Vector2(r * 1.6, r * 1.15))
	ci.draw_arc(c + Vector2(0, -r * 0.2), r * 0.52, PI, TAU, 16, INK_DARK, r * 0.5, true)
	ci.draw_arc(c + Vector2(0, -r * 0.2), r * 0.52, PI, TAU, 16, Color("#c9cbd6"), r * 0.24, true)
	ci.draw_rect(body.grow(r * 0.14), INK_DARK)
	ci.draw_rect(body, GOLD)
	ci.draw_rect(Rect2(body.position + Vector2(0, body.size.y * 0.62), Vector2(body.size.x, body.size.y * 0.38)),
		Color("#e0a92a"))
	ci.draw_circle(c + Vector2(0, r * 0.3), r * 0.17, INK_DARK)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.07, r * 0.3), Vector2(r * 0.14, r * 0.38)), INK_DARK)


## Translated text for the current language (keys live in translations/strings.csv).
## Works in static code too, unlike Object.tr().
static func t(s: String) -> String:
	return String(TranslationServer.translate(s))


## "1 day" / "3 days" in English, the "(s)" key in other languages (no plural tables).
static func plural(en_one: String, en_many: String, key: String, n: int) -> String:
	if TranslationServer.get_locale().begins_with("en"):
		return (en_one if n == 1 else en_many) % n
	return t(key) % n


## Text with a dark outline, centred horizontally on x.
static func draw_text(ci: CanvasItem, text: String, center_x: float, baseline: float, font_size: int,
		col: Color = Color.WHITE, outline: int = 0, weight: int = 900) -> void:
	text = t(text)
	var f := font(weight)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var p := Vector2(center_x - w * 0.5, baseline)
	if outline > 0:
		ci.draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, INK_DARK)
	ci.draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)


## Rounded, outlined plate like the menu buttons (for drawn, non-Button plaques).
static func draw_plate(ci: CanvasItem, r: Rect2, bg: Color, pressed: bool = false) -> void:
	ci.draw_style_box(_box(bg, pressed), r)


static var _watercolor: ShaderMaterial
static var _glow: Texture2D


## Shared watercolour-on-paper material for the Blender house art.
static func watercolor() -> ShaderMaterial:
	if _watercolor == null:
		var nz := FastNoiseLite.new()
		nz.frequency = 0.012
		nz.fractal_octaves = 4
		var tex := ImageTexture.create_from_image(nz.get_seamless_image(256, 256))
		_watercolor = ShaderMaterial.new()
		_watercolor.shader = preload("res://ui/watercolor.gdshader")
		_watercolor.set_shader_parameter("noise", tex)
	return _watercolor


## Soft round glow (white centre fading to clear), tinted when drawn.
static func glow_texture() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.55))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_glow = t
	return _glow


static var _paper: Texture2D


## Aged paper: cream with soft fibrous blotches (512x512, for parchment plaques).
static func paper_texture() -> Texture2D:
	if _paper == null:
		var nz := FastNoiseLite.new()
		nz.seed = 7
		nz.frequency = 0.008
		nz.fractal_octaves = 5
		var fine := FastNoiseLite.new()
		fine.seed = 3
		fine.frequency = 0.09
		var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
		var base := Color("#f6ead0")
		for y in 512:
			for x in 512:
				var n := nz.get_noise_2d(x, y) * 0.5 + 0.5
				var g := fine.get_noise_2d(x, y) * 0.5 + 0.5
				var c := base.darkened(0.16 * n * n + 0.05 * g)
				img.set_pixel(x, y, Color(c.r, c.g * 0.995, c.b * 0.97, 1.0))
		_paper = ImageTexture.create_from_image(img)
	return _paper


## A torn piece of parchment: rough edges, a drop shadow, paper grain, an inked rim.
## tint colours the paper (white = plain cream). rough = how torn the edges are.
static func draw_parchment(ci: CanvasItem, r: Rect2, tint := Color.WHITE, seed_value := 1, rough := 5.0,
		shadow := true) -> void:
	var pts := PackedVector2Array()
	var step := 16.0
	var sides := [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end],
		[r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]
	var i := 0
	for sd in sides:
		var a: Vector2 = sd[0]
		var b: Vector2 = sd[1]
		var n := maxi(2, int(a.distance_to(b) / step))
		var nrm := (b - a).normalized().orthogonal()
		for k in n:
			var h := sin(float(i * 12.9898 + seed_value * 78.233)) * 43758.5453
			var j := (h - floorf(h) - 0.5) * 2.0 * rough
			pts.append(a.lerp(b, float(k) / n) - nrm * j)
			i += 1
	if shadow:
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(5, 8))
		ci.draw_colored_polygon(sh, Color(0.1, 0.05, 0.15, 0.35))
	var uvs := PackedVector2Array()
	var span := maxf(r.size.x, r.size.y)
	var off := Vector2(fmod(seed_value * 0.137, 0.5), fmod(seed_value * 0.291, 0.5))
	for p in pts:
		uvs.append(off + (p - r.position) / span * 0.5)
	ci.draw_colored_polygon(pts, tint, uvs, paper_texture())
	var rim := pts.duplicate()
	rim.append(pts[0])
	ci.draw_polyline(rim, Color(0.45, 0.3, 0.18, 0.35), 6.0, true)
	ci.draw_polyline(rim, Color(0.18, 0.12, 0.1, 0.85), 2.5, true)


static var _vignette: Texture2D


## Clear in the middle, darkening towards the edges (stretch it over a picture, tint it).
static func vignette_texture() -> Texture2D:
	if _vignette == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0))
		g.set_color(1, Color(1, 1, 1, 1))
		g.add_point(0.55, Color(1, 1, 1, 0))
		g.add_point(0.85, Color(1, 1, 1, 0.45))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.05, 1.05)
		t.width = 128
		t.height = 128
		_vignette = t
	return _vignette


static func draw_vignette(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_texture_rect(vignette_texture(), r, false, col)


static func draw_glow(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(glow_texture(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


## The button tap sound. (Looked up by path: this script also loads in tools where the
## Music service doesn't exist.)
static func tap() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var music: Node = tree.root.get_node_or_null("Music") if tree != null else null
	if music != null:
		music.sfx("tap", randf_range(0.95, 1.08), -4.0)
