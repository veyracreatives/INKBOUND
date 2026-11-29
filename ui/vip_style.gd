class_name VipStyle
extends RefCounted
## The golden look for VIP players: gold plates with a moving shine, a gold ring around
## the portrait and a little crown. Used by the profile badge, profile card and the
## leaderboards, so everyone can see who's VIP.

const GOLD := Color("#ffd34d")
const GOLD_LIGHT := Color("#fff1b0")
const GOLD_DEEP := Color("#c98a12")
const BROWN := Color("#6b4300")


## A gold rounded plate with a light sweeping across it.
static func plate(ci: CanvasItem, r: Rect2, t: float, radius := -1) -> void:
	var rad := int(r.size.y * 0.5) if radius < 0 else radius
	var sb := StyleBoxFlat.new()
	sb.bg_color = GOLD
	sb.set_corner_radius_all(rad)
	sb.set_border_width_all(5)
	sb.border_color = GOLD_DEEP
	sb.shadow_color = Color(0.5, 0.32, 0.0, 0.25)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 4)
	ci.draw_style_box(sb, r)
	var hi := StyleBoxFlat.new()
	hi.bg_color = Color(GOLD_LIGHT, 0.55)
	hi.set_corner_radius_all(maxi(2, rad - 6))
	ci.draw_style_box(hi, Rect2(r.position + Vector2(8, 6), Vector2(r.size.x - 16, r.size.y * 0.32)))
	# Shine: a slanted band that sweeps across every few seconds.
	var k := fposmod(t * 0.45, 1.6) - 0.3
	var x := r.position.x + r.size.x * k
	var band := PackedVector2Array([Vector2(x, r.position.y + 5), Vector2(x + 22, r.position.y + 5),
		Vector2(x + 6, r.end.y - 5), Vector2(x - 16, r.end.y - 5)])
	if x > r.position.x + 10 and x < r.end.x - 30:
		ci.draw_colored_polygon(band, Color(1, 1, 1, 0.45))


## Gold ring drawn around a portrait at c with radius r.
static func ring(ci: CanvasItem, c: Vector2, r: float, t: float) -> void:
	ci.draw_circle(c, r + 5.0, GOLD_DEEP)
	ci.draw_arc(c, r + 2.5, 0.0, TAU, 40, GOLD, 5.0, true)
	var a := t * 1.4
	ci.draw_arc(c, r + 2.5, a, a + 0.7, 10, GOLD_LIGHT, 3.0, true)


## A small crown sitting with its base centred at c, w wide.
static func crown(ci: CanvasItem, c: Vector2, w: float, t := 0.0) -> void:
	var h := w * 0.62
	var pts := PackedVector2Array([
		c + Vector2(-w * 0.5, 0), c + Vector2(-w * 0.5, -h * 0.75), c + Vector2(-w * 0.25, -h * 0.35),
		c + Vector2(0, -h), c + Vector2(w * 0.25, -h * 0.35), c + Vector2(w * 0.5, -h * 0.75), c + Vector2(w * 0.5, 0)])
	ci.draw_colored_polygon(pts, GOLD)
	var outline := pts.duplicate()
	outline.append(pts[0])
	ci.draw_polyline(outline, GOLD_DEEP, maxf(2.0, w * 0.08), true)
	ci.draw_rect(Rect2(c + Vector2(-w * 0.5, -h * 0.18), Vector2(w, h * 0.18)), GOLD_DEEP)
	for p in [Vector2(-w * 0.5, -h * 0.75), Vector2(0, -h), Vector2(w * 0.5, -h * 0.75)]:
		ci.draw_circle(c + p, w * 0.09, Color("#ff5a7a"))
	var twinkle := 0.5 + 0.5 * sin(t * 4.0)
	UiKit.draw_star(ci, c + Vector2(w * 0.32, -h * 1.05), w * 0.14 * twinkle, Color(1, 1, 1, 0.9))


## The "VIP" chip: a gold pill with a crown and the letters.
static func chip(ci: CanvasItem, r: Rect2, t: float) -> void:
	plate(ci, r, t)
	crown(ci, Vector2(r.position.x + r.size.y * 0.6, r.position.y + r.size.y * 0.72), r.size.y * 0.55, t)
	UiKit.draw_text(ci, "VIP", r.position.x + r.size.x * 0.6, r.position.y + r.size.y * 0.7, int(r.size.y * 0.55), BROWN)
