class_name Background
extends Node2D
## Screen-space sky under the floating pages. With a WorldPlan it follows the
## current world and time of day (fading into the next world near its end) and
## shows far-away islands of that world drifting slowly for depth.

var plan: WorldPlan
var cam_y := 0.0
var meters := 0.0
var time := 0.0
var clouds: Array[Vector3] = []
var stars: Array[Vector2] = []
var far: Array[Vector3] = []
var _far_world := -1
var _far_tex: Array[Texture2D] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 14:
		clouds.append(Vector3(rng.randf_range(0.0, 760.0), rng.randf_range(0.0, 2200.0), rng.randf_range(0.6, 1.5)))
	for i in 80:
		stars.append(Vector2(rng.randf_range(0.0, 760.0), rng.randf_range(0.0, 2200.0)))
	for i in 5:
		far.append(Vector3(rng.randf_range(40.0, 680.0), rng.randf_range(0.0, 2400.0), rng.randf_range(0.15, 0.22)))


func set_view(y: float, m: float, delta: float) -> void:
	cam_y = y
	meters = m
	time += delta
	queue_redraw()


func _draw() -> void:
	var vs := get_viewport_rect().size
	var top := Color("#bfe8ff")
	var bot := Color("#e9d4ff")
	var night := 0.0
	var world := 0
	if plan != null:
		var now := plan.at(meters)
		var nxt := plan.entry(plan.segment_at(meters) + 1)
		var f := plan.blend(meters)
		var a := Worlds.sky(now.x, now.y)
		var b := Worlds.sky(nxt.x, nxt.y)
		top = (a[0] as Color).lerp(b[0], f)
		bot = (a[1] as Color).lerp(b[1], f)
		night = lerpf(1.0 if now.y == 2 else 0.0, 1.0 if nxt.y == 2 else 0.0, f)
		world = now.x if f < 0.5 else nxt.x
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]),
		PackedColorArray([top, top, bot, bot]))
	var period := vs.y + 500.0
	if night > 0.01:
		for s in stars:
			var sy := fposmod(s.y - cam_y * 0.12, period) - 250.0
			var tw := 0.6 + 0.4 * sin(time * 2.0 + s.x)
			draw_circle(Vector2(s.x, sy), 2.2, Color(1, 1, 0.9, night * tw))
	if plan != null:
		_draw_far_islands(world, vs, bot, night)
	var cloud_a := 0.5 - night * 0.32
	for c in clouds:
		var y := fposmod(c.y - cam_y * 0.35, period) - 250.0
		var x := fposmod(c.x + time * 6.0 * c.z, vs.x + 320.0) - 160.0
		_cloud(Vector2(x, y), c.z, cloud_a)


func _draw_far_islands(world: int, vs: Vector2, haze: Color, night: float) -> void:
	if not IslandArt.available():
		return
	if world != _far_world:
		_far_world = world
		_far_tex.clear()
		for e in IslandArt.variants(Worlds.id(world)):
			_far_tex.append(IslandArt.texture(String(e["file"])))
	if _far_tex.is_empty():
		return
	var period := vs.y + 900.0
	var tint := Color(1, 1, 1).lerp(haze, 0.8 + 0.1 * night)
	tint.a = 0.35
	for i in far.size():
		var f := far[i]
		var tex := _far_tex[i % _far_tex.size()]
		var sz := tex.get_size() * f.z
		var y := fposmod(f.y - cam_y * f.z * 0.6, period) - 450.0
		var x := f.x + sin(time * 0.2 + i) * 12.0
		draw_texture_rect(tex, Rect2(Vector2(x - sz.x * 0.5, y), sz), false, tint)


func _cloud(p: Vector2, s: float, a: float) -> void:
	var col := Color(1, 1, 1, a)
	draw_circle(p, 46.0 * s, col)
	draw_circle(p + Vector2(-50, 12) * s, 32.0 * s, col)
	draw_circle(p + Vector2(50, 10) * s, 36.0 * s, col)
	draw_circle(p + Vector2(18, -24) * s, 30.0 * s, col)
