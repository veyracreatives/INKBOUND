class_name AvatarIcon
extends Control
## A round portrait of an ink-drop face in one of the Profile.AVATARS colors.

var index := 0:
	set(v):
		index = v
		queue_redraw()
var selected := false:
	set(v):
		selected = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	if selected:
		draw_circle(size * 0.5, r, UiKit.ORANGE)
		r -= 6.0
	paint(self, size * 0.5, r, index)


## Draws the portrait: cream disc, ink ring and the drop face, at c with radius r.
static func paint(ci: CanvasItem, c: Vector2, r: float, color_index: int) -> void:
	var col := Profile.avatar_color(color_index)
	ci.draw_circle(c, r, UiKit.INK_DARK)
	ci.draw_circle(c, r * 0.9, Color("#fff4dc"))
	ci.draw_circle(c + Vector2(0, r * 0.55), r * 0.62, Color(col, 0.18))
	paint_drop(ci, c + Vector2(0, r * 0.2), r * 0.5, col)


## An ink-drop face: the round part centred at dc with radius rad, point on top.
static func paint_drop(ci: CanvasItem, dc: Vector2, rad: float, col: Color) -> void:
	var r := rad * 2.0
	var apex := dc + Vector2(0, -rad * 1.76)
	var phi := acos(clampf(rad / dc.distance_to(apex), -1.0, 1.0))
	var pts := PackedVector2Array([apex])
	var a0 := -PI * 0.5 + phi
	var a1 := -PI * 0.5 - phi + TAU
	for i in 25:
		var a := lerpf(a0, a1, i / 24.0)
		pts.append(dc + Vector2(cos(a), sin(a)) * rad)
	var outline := pts.duplicate()
	outline.append(apex)
	ci.draw_colored_polygon(pts, col)
	ci.draw_polyline(outline, col.darkened(0.45), maxf(2.0, r * 0.06), true)
	# Shine, eyes, blush and smile.
	ci.draw_circle(dc + Vector2(-rad * 0.5, -rad * 0.45), rad * 0.16, Color(1, 1, 1, 0.6))
	for side in [-1.0, 1.0]:
		var e := dc + Vector2(side * rad * 0.36, -rad * 0.08)
		ci.draw_set_transform(e, 0.0, Vector2(1.0, 1.25))
		ci.draw_circle(Vector2.ZERO, rad * 0.22, Color.WHITE)
		ci.draw_circle(Vector2(side * rad * 0.03, rad * 0.04), rad * 0.13, UiKit.INK_DARK)
		ci.draw_circle(Vector2(side * rad * 0.03 - rad * 0.05, -rad * 0.04), rad * 0.05, Color.WHITE)
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		ci.draw_circle(dc + Vector2(side * rad * 0.62, rad * 0.25), rad * 0.12, Color(1.0, 0.45, 0.55, 0.55))
	ci.draw_arc(dc + Vector2(0, rad * 0.2), rad * 0.2, 0.25, PI - 0.25, 10, UiKit.INK_DARK, maxf(2.0, r * 0.05), true)


## The little orange level bubble that sits on a portrait.
static func paint_level(ci: CanvasItem, c: Vector2, r: float, level: int) -> void:
	ci.draw_circle(c, r, UiKit.INK_DARK)
	ci.draw_circle(c, r - 3.0, UiKit.ORANGE)
	var fs := int(r * (1.05 if level < 10 else (0.85 if level < 100 else 0.68)))
	UiKit.draw_text(ci, str(level), c.x, c.y + fs * 0.36, fs, Color.WHITE)
