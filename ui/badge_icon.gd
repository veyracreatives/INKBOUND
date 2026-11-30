class_name BadgeIcon
extends RefCounted
## Round achievement medallions with a small drawn symbol. Locked ones are grey.

const COLORS := {
	"flag": Color("#3ccf7a"), "crown": Color("#ffc93c"), "star": Color("#ffb020"), "drop": Color("#49a8ff"),
	"road": Color("#8b5cf6"), "heart": Color("#ff5a7a"), "pencil": Color("#ff8a2a"), "calendar": Color("#2fb7c4"),
	"check": Color("#2e9e5b"), "clock": Color("#5b7cff"), "level": Color("#ff6a3d"), "bag": Color("#e8509a"),
}


static func draw(ci: CanvasItem, c: Vector2, r: float, icon: String, earned := true) -> void:
	var col: Color = COLORS.get(icon, UiKit.ORANGE)
	if not earned:
		col = Color("#c9c3d6")
	ci.draw_circle(c, r, UiKit.INK_DARK if earned else Color("#8f88a3"))
	ci.draw_circle(c, r * 0.88, col)
	ci.draw_circle(c, r * 0.72, col.lightened(0.25))
	ci.draw_arc(c + Vector2(-r * 0.12, -r * 0.12), r * 0.6, PI * 1.05, PI * 1.55, 10, Color(1, 1, 1, 0.55), r * 0.08, true)
	var ink := UiKit.INK_DARK if earned else Color("#8f88a3")
	var w := Color.WHITE if earned else Color("#efeaf6")
	var s := r * 0.42
	match icon:
		"flag":
			ci.draw_line(c + Vector2(-s * 0.6, s), c + Vector2(-s * 0.6, -s), ink, s * 0.22, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.5, -s), c + Vector2(s, -s * 0.55),
				c + Vector2(-s * 0.5, -s * 0.1)]), w)
		"crown":
			VipStyle.crown(ci, c + Vector2(0, s * 0.55), s * 2.0)
		"star":
			UiKit.draw_star(ci, c, s * 1.15, w)
		"drop":
			ci.draw_colored_polygon(Shapes.drop(c + Vector2(0, s * 0.3), s * 0.75), w)
		"road":
			var pts := PackedVector2Array()
			for i in 9:
				var f := i / 8.0
				pts.append(c + Vector2(lerpf(-s, s, f), sin(f * TAU) * s * 0.45))
			ci.draw_polyline(pts, w, s * 0.4, true)
		"heart":
			ci.draw_circle(c + Vector2(-s * 0.42, -s * 0.2), s * 0.5, w)
			ci.draw_circle(c + Vector2(s * 0.42, -s * 0.2), s * 0.5, w)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.9, 0), c + Vector2(s * 0.9, 0), c + Vector2(0, s)]), w)
		"pencil":
			ci.draw_line(c + Vector2(-s * 0.7, s * 0.7), c + Vector2(s * 0.7, -s * 0.7), w, s * 0.45, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.85, s * 0.45), c + Vector2(-s * 0.45, s * 0.85),
				c + Vector2(-s, s)]), ink)
		"calendar":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.85, -s * 0.6), Vector2(s * 1.7, s * 1.5)), w)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.85, -s * 0.6), Vector2(s * 1.7, s * 0.4)), ink)
			UiKit.draw_text(ci, "7", c.x, c.y + s * 0.75, int(s * 1.1), ink)
		"check":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.7, 0), c + Vector2(-s * 0.15, s * 0.55),
				c + Vector2(s * 0.8, -s * 0.6)]), w, s * 0.38, true)
		"clock":
			ci.draw_circle(c, s * 0.95, w)
			ci.draw_line(c, c + Vector2(0, -s * 0.65), ink, s * 0.18, true)
			ci.draw_line(c, c + Vector2(s * 0.5, 0), ink, s * 0.18, true)
		"level":
			UiKit.draw_text(ci, "10", c.x, c.y + s * 0.5, int(s * 1.3), w)
		"bag":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.7, -s * 0.2), c + Vector2(s * 0.7, -s * 0.2),
				c + Vector2(s * 0.85, s * 0.85), c + Vector2(-s * 0.85, s * 0.85)]), w)
			ci.draw_arc(c + Vector2(0, -s * 0.2), s * 0.4, PI, TAU, 10, w, s * 0.18, true)
