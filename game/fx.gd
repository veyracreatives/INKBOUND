class_name Fx
extends Node2D
## Lightweight particles and floating text, drawn above Inky.

class Part:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var life := 0.0
	var max_life := 1.0
	var color := Color.WHITE
	var size := 6.0

class FloatText:
	var pos := Vector2.ZERO
	var text := ""
	var life := 0.9
	var color := Color.WHITE

const MAX_PARTS := 220

var parts: Array[Part] = []
var popups: Array[FloatText] = []


func clear() -> void:
	parts.clear()
	popups.clear()


func burst(pos: Vector2, color: Color, count: int, speed: float, size: float = 7.0) -> void:
	for i in count:
		if parts.size() >= MAX_PARTS:
			return
		var p := Part.new()
		var a := randf() * TAU
		p.pos = pos
		p.vel = Vector2(cos(a), sin(a)) * speed * randf_range(0.35, 1.0)
		p.max_life = randf_range(0.35, 0.7)
		p.life = p.max_life
		p.color = color
		p.size = size * randf_range(0.6, 1.3)
		parts.append(p)


func popup(pos: Vector2, text: String, color: Color) -> void:
	var u := FloatText.new()
	u.pos = pos
	u.text = UiKit.t(text)
	u.color = color
	popups.append(u)


func advance(delta: float) -> void:
	for i in range(parts.size() - 1, -1, -1):
		var p := parts[i]
		p.life -= delta
		if p.life <= 0.0:
			parts.remove_at(i)
			continue
		p.pos += p.vel * delta
		p.vel *= exp(-4.0 * delta)
	for i in range(popups.size() - 1, -1, -1):
		var u := popups[i]
		u.life -= delta
		if u.life <= 0.0:
			popups.remove_at(i)
			continue
		u.pos.y -= 70.0 * delta
	queue_redraw()


func _draw() -> void:
	for p in parts:
		var k := p.life / p.max_life
		draw_circle(p.pos, p.size * k, Color(p.color, p.color.a * k))
	var font := UiKit.font(900)
	for u in popups:
		var a := clampf(u.life / 0.3, 0.0, 1.0)
		var at: Vector2 = u.pos + Vector2(-100, 0)
		draw_string_outline(font, at, u.text, HORIZONTAL_ALIGNMENT_CENTER, 200, 34, 10, Color(UiKit.INK_DARK, a))
		draw_string(font, at, u.text, HORIZONTAL_ALIGNMENT_CENTER, 200, 34, Color(u.color, a))
