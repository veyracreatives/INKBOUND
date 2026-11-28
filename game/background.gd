class_name Background
extends Node2D
## Screen-space sky under the floating pages. Colours drift as you climb
## (dawn -> day -> sunset -> night) and clouds scroll slower than the world for depth.

const PALETTES := [
	[Color("#ffdcc4"), Color("#c6b9ff")],
	[Color("#aee8ff"), Color("#d9c9ff")],
	[Color("#ffc59e"), Color("#ff93bb")],
	[Color("#6a63c6"), Color("#2b2569")],
]
const METERS_PER_PALETTE := 300.0

var cam_y := 0.0
var meters := 0.0
var time := 0.0
var clouds: Array[Vector3] = []
var stars: Array[Vector2] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 16:
		clouds.append(Vector3(rng.randf_range(0.0, 760.0), rng.randf_range(0.0, 2200.0), rng.randf_range(0.6, 1.5)))
	for i in 70:
		stars.append(Vector2(rng.randf_range(0.0, 760.0), rng.randf_range(0.0, 2200.0)))


func set_view(y: float, m: float, delta: float) -> void:
	cam_y = y
	meters = m
	time += delta
	queue_redraw()


func _draw() -> void:
	var vs := get_viewport_rect().size
	var phase := meters / METERS_PER_PALETTE
	var i := int(phase) % PALETTES.size()
	var j := (i + 1) % PALETTES.size()
	var f := smoothstep(0.6, 1.0, phase - floorf(phase))
	var top := (PALETTES[i][0] as Color).lerp(PALETTES[j][0] as Color, f)
	var bot := (PALETTES[i][1] as Color).lerp(PALETTES[j][1] as Color, f)
	var night := 0.0
	if i == 3:
		night = 1.0 - f
	elif j == 3:
		night = f
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]),
		PackedColorArray([top, top, bot, bot]))
	var period := vs.y + 500.0
	if night > 0.01:
		for s in stars:
			var sy := fposmod(s.y - cam_y * 0.15, period) - 250.0
			var tw := 0.6 + 0.4 * sin(time * 2.0 + s.x)
			draw_circle(Vector2(s.x, sy), 2.2, Color(1, 1, 0.9, night * tw))
	var cloud_a := 0.55 - night * 0.35
	for c in clouds:
		var y := fposmod(c.y - cam_y * 0.35, period) - 250.0
		var x := fposmod(c.x + time * 6.0 * c.z, vs.x + 320.0) - 160.0
		_cloud(Vector2(x, y), c.z, cloud_a)


func _cloud(p: Vector2, s: float, a: float) -> void:
	var col := Color(1, 1, 1, a)
	draw_circle(p, 46.0 * s, col)
	draw_circle(p + Vector2(-50, 12) * s, 32.0 * s, col)
	draw_circle(p + Vector2(50, 10) * s, 36.0 * s, col)
	draw_circle(p + Vector2(18, -24) * s, 30.0 * s, col)
