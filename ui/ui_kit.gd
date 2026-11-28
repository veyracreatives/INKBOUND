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
