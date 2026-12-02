class_name PowerUp
extends RefCounted
## A power-up bubble floating in a gap (endless mode). Inky grabs it by running through.
##   shield  - a bubble that blocks one hit (15 s)
##   heli    - a propeller cap: Inky flies up 50-100 m and lands on an island
##   magnet  - pulls nearby ink drops in (10 s)
##   golden  - drawing costs no ink (8 s)
##   bouncy  - two springs: instead of falling, Inky boings onto the next island
##   rainbow - every ink drop counts double, on a rainbow road (8 s)
##   ice     - Inky zooms 35% faster and ink costs half (7 s)

const KINDS := ["shield", "heli", "magnet", "golden", "bouncy", "rainbow", "ice"]
const WEIGHTS := [30, 20, 25, 25, 18, 15, 15]
const NAMES := {"shield": "SHIELD!", "heli": "FLY!", "magnet": "MAGNET!", "golden": "GOLDEN INK!",
	"bouncy": "BOUNCY INK!", "rainbow": "RAINBOW INK!  x2 DROPS", "ice": "ICE INK!  ZOOM!"}
const COLORS := {"shield": Color("#49b6ff"), "heli": Color("#ff7a3d"), "magnet": Color("#e8364f"),
	"golden": Color("#ffc93c"), "bouncy": Color("#7ad94f"), "rainbow": Color("#ff5fd2"), "ice": Color("#7fd6ff")}
const DURATION := {"shield": 15.0, "magnet": 10.0, "golden": 8.0, "rainbow": 8.0, "ice": 7.0}
const BOUNCES := 2
const PICKUP := 52.0

var pos := Vector2.ZERO
var kind := "shield"
var phase := 0.0


static func pick(rng: RandomNumberGenerator) -> String:
	var total := 0
	for w in WEIGHTS:
		total += w
	var r := rng.randi_range(0, total - 1)
	for i in KINDS.size():
		r -= WEIGHTS[i]
		if r < 0:
			return KINDS[i]
	return KINDS[0]


## Draws a power-up icon (used in the world and in the HUD).
static func draw_icon(ci: CanvasItem, c: Vector2, r: float, kind: String, t: float) -> void:
	var col: Color = COLORS.get(kind, Color.WHITE)
	var ink := Color("#2a2350")
	match kind:
		"shield":
			var pts := PackedVector2Array([c + Vector2(-r * 0.75, -r * 0.6), c + Vector2(0, -r * 0.85),
				c + Vector2(r * 0.75, -r * 0.6), c + Vector2(r * 0.6, r * 0.25), c + Vector2(0, r * 0.85),
				c + Vector2(-r * 0.6, r * 0.25)])
			ci.draw_colored_polygon(pts, col)
			var o := pts.duplicate()
			o.append(pts[0])
			ci.draw_polyline(o, ink, maxf(2.0, r * 0.12), true)
			ci.draw_circle(c + Vector2(-r * 0.2, -r * 0.25), r * 0.15, Color(1, 1, 1, 0.7))
		"heli":
			ci.draw_arc(c + Vector2(0, r * 0.35), r * 0.62, PI, TAU, 16, col, r * 0.5, true)
			ci.draw_line(c + Vector2(0, -r * 0.05), c + Vector2(0, -r * 0.45), ink, maxf(2.0, r * 0.12), true)
			var w := absf(cos(t * 14.0))
			ci.draw_line(c + Vector2(-r * 0.95 * w, -r * 0.5), c + Vector2(r * 0.95 * w, -r * 0.5), ink, maxf(2.0, r * 0.16), true)
			ci.draw_circle(c + Vector2(0, -r * 0.5), r * 0.12, col)
		"magnet":
			ci.draw_arc(c + Vector2(0, -r * 0.05), r * 0.55, 0.0, PI, 16, col, r * 0.36, false)
			for s in [-1.0, 1.0]:
				ci.draw_rect(Rect2(c + Vector2(s * r * 0.55 - r * 0.18, -r * 0.6), Vector2(r * 0.36, r * 0.55)), col)
				ci.draw_rect(Rect2(c + Vector2(s * r * 0.55 - r * 0.18, -r * 0.75), Vector2(r * 0.36, r * 0.2)), Color.WHITE)
		"golden":
			ci.draw_colored_polygon(Shapes.drop(c + Vector2(0, r * 0.25), r * 0.5), col)
		"bouncy":
			# A spring with a little pad on top.
			var sq := 1.0 + 0.15 * sin(t * 9.0)
			var pts := PackedVector2Array()
			for i in 13:
				var k := float(i) / 12.0
				pts.append(c + Vector2((r * 0.45) * (1.0 if i % 2 == 0 else -1.0), r * 0.55 - k * r * 0.95 * sq))
			ci.draw_polyline(pts, ink, maxf(3.0, r * 0.2), true)
			ci.draw_polyline(pts, col, maxf(2.0, r * 0.12), true)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.6, r * 0.55 - r * 0.95 * sq - r * 0.18), Vector2(r * 1.2, r * 0.22)), col)
		"rainbow":
			var bands := [Color("#ff4d4d"), Color("#ffa53d"), Color("#ffe14d"), Color("#4dd96b"), Color("#4da6ff"), Color("#9b5cff")]
			for i in bands.size():
				ci.draw_arc(c + Vector2(0, r * 0.35), r * (0.8 - i * 0.1), PI, TAU, 18, bands[i], r * 0.11, true)
		"ice":
			for i in 3:
				var a := PI * i / 3.0 + t * 0.6
				var d := Vector2.from_angle(a) * r * 0.75
				ci.draw_line(c - d, c + d, col, maxf(2.0, r * 0.16), true)
				for s in [-1.0, 1.0]:
					var tip: Vector2 = c + d * s * 0.6
					ci.draw_line(tip, tip + (d * s).rotated(0.6) * 0.3, col, maxf(1.5, r * 0.1), true)
					ci.draw_line(tip, tip + (d * s).rotated(-0.6) * 0.3, col, maxf(1.5, r * 0.1), true)
			ci.draw_circle(c, r * 0.16, Color.WHITE)
			ci.draw_circle(c + Vector2(-r * 0.15, r * 0.1), r * 0.12, Color(1, 1, 1, 0.8))
			UiKit.draw_star(ci, c + Vector2(r * 0.45, -r * 0.45), r * 0.25 * (0.8 + 0.2 * sin(t * 6.0)), Color.WHITE)
