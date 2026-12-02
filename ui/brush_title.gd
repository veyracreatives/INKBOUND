class_name BrushTitle
extends Control
## Hand-painted brush lettering: the text is drawn crisp into an offscreen texture (with a
## slant, a little wobble per letter, ink splatters and drips), then painted on screen
## through brush_text.gdshader. Used for the INKBOUND logo and its subtitle.

const SHADER: Shader = preload("res://ui/brush_text.gdshader")

var text := "INKBOUND"
var font_size := 170
var ink := UiKit.INK_DARK
var splatter := true
var dashes := false
var seed_value := 3
var _vp: SubViewport
var _rect: TextureRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	text = UiKit.t(text)
	var f := UiKit.font(900)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pad := Vector2(font_size * (1.6 if dashes else 0.45), font_size * 0.42)
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.size = Vector2i(int(w + pad.x * 2.0), int(font_size * 1.25 + pad.y * 2.0))
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	var painter := Painter.new()
	painter.owner_title = self
	painter.pad = pad
	painter.size = Vector2(_vp.size)
	_vp.add_child(painter)
	_rect = TextureRect.new()
	_rect.texture = _vp.get_texture()
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("ink", ink)
	m.set_shader_parameter("seed", float(seed_value) * 7.3)
	_rect.material = m
	add_child(_rect)
	_refresh.call_deferred()


func _refresh() -> void:
	await get_tree().process_frame
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


class Painter:
	extends Control

	var owner_title
	var pad := Vector2.ZERO

	func _draw() -> void:
		var t: BrushTitle = owner_title
		var f := UiKit.font(900)
		var rng := RandomNumberGenerator.new()
		rng.seed = t.seed_value
		var x := pad.x
		var base := pad.y + t.font_size * 0.98
		var white := Color.WHITE
		var spots: Array[Vector2] = []
		# Scripts like Devanagari need shaping across letters: paint the word in one go.
		var shaped := false
		for i in t.text.length():
			if t.text.unicode_at(i) >= 0x0900:
				shaped = true
				break
		if shaped:
			var ww := f.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t.font_size).x
			draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, -0.2, Vector2(x + ww * 0.5, base)))
			draw_string(f, Vector2(-ww * 0.5, 0), t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t.font_size, white)
			spots.append(Vector2(x + ww * 0.5, base))
			x += ww
		for i in (0 if shaped else t.text.length()):
			var ch := t.text.substr(i, 1)
			var cw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, t.font_size).x
			var lift := rng.randf_range(-0.05, 0.05) * t.font_size
			var rot := rng.randf_range(-0.07, 0.07)
			var sc := rng.randf_range(0.94, 1.08)
			var xf := Transform2D(rot, Vector2(sc, sc), -0.2, Vector2(x + cw * 0.5, base + lift))
			draw_set_transform_matrix(xf)
			draw_string(f, Vector2(-cw * 0.5, 0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, t.font_size, white)
			spots.append(Vector2(x + cw * 0.5, base + lift))
			x += cw * 0.94
		draw_set_transform_matrix(Transform2D.IDENTITY)
		if t.splatter:
			for k in 16:
				var s: Vector2 = spots[rng.randi() % spots.size()]
				var a := rng.randf_range(0.0, TAU)
				var d := rng.randf_range(0.55, 0.85) * t.font_size
				var r := rng.randf_range(0.02, 0.055) * t.font_size
				draw_circle(s + Vector2(cos(a) * d, sin(a) * d * 0.7 - t.font_size * 0.3), r, white)
			# Two drips running off the bottom of letters.
			for k in [1, spots.size() - 2]:
				var s2: Vector2 = spots[k]
				var len := rng.randf_range(0.22, 0.38) * t.font_size
				var top := s2 + Vector2(rng.randf_range(-0.15, 0.15) * t.font_size, -0.06 * t.font_size)
				draw_line(top, top + Vector2(0, len), white, 0.07 * t.font_size, true)
				draw_circle(top + Vector2(0, len), 0.06 * t.font_size, white)
		if t.dashes:
			var y := pad.y + t.font_size * 0.62
			var w := t.font_size * 1.15
			for side in [-1.0, 1.0]:
				var x0: float = (pad.x - t.font_size * 0.35) if side < 0 else (x + t.font_size * 0.35)
				var x1: float = x0 + side * w
				draw_line(Vector2(minf(x0, x1), y), Vector2(maxf(x0, x1), y + side * 2.0), white, t.font_size * 0.11, true)
