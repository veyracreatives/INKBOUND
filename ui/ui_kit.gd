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


## Text with a dark outline, centred horizontally on x.
static func draw_text(ci: CanvasItem, text: String, center_x: float, baseline: float, font_size: int,
		col: Color = Color.WHITE, outline: int = 0, weight: int = 900) -> void:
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


static func draw_glow(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(glow_texture(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


## The button tap sound. (Looked up by path: this script also loads in tools where the
## Music service doesn't exist.)
static func tap() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var music: Node = tree.root.get_node_or_null("Music") if tree != null else null
	if music != null:
		music.sfx("tap", randf_range(0.95, 1.08), -4.0)
