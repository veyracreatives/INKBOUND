class_name WorldGen
extends RefCounted
## Endless procedural world: islands going up the screen, with gaps between them
## containing ink droplets and (as difficulty rises) blots and erasers.

const PAPERS := [
	[Color("#fffaf0"), Color("#f0dfbd")],
	[Color("#f3f8ff"), Color("#cfdcf5")],
	[Color("#fff3f6"), Color("#f2cfd9")],
	[Color("#f3fff4"), Color("#cde8cf")],
	[Color("#fffbe8"), Color("#efe0a8")],
]

var rng := RandomNumberGenerator.new()
var islands: Array[Island] = []
var hazards: Array[Hazard] = []
var droplets: Array[Droplet] = []
var next_id := 0


func reset(seed_value: int) -> void:
	rng.seed = seed_value
	islands.clear()
	hazards.clear()
	droplets.clear()
	next_id = 0
	_add_island(null)


func difficulty(island_id: int) -> float:
	return clampf((island_id - 2) / Tuning.DIFFICULTY_ISLANDS, 0.0, 1.0)


func last() -> Island:
	return islands[islands.size() - 1]


func get_island(island_id: int) -> Island:
	for isl in islands:
		if isl.id == island_id:
			return isl
	return null


## Generates islands until the world reaches up to y_top.
func ensure_until(y_top: float) -> void:
	while last().top() > y_top:
		_add_island(last())


## Forgets everything entirely below y (behind Inky), except islands from keep_id on.
func cull_below(y: float, keep_id: int) -> void:
	var kept: Array[Island] = []
	for isl in islands:
		if isl.top() < y or isl.id >= keep_id:
			kept.append(isl)
	islands = kept
	var kept_h: Array[Hazard] = []
	for hz in hazards:
		if hz.pos.y - 120.0 < y:
			kept_h.append(hz)
	hazards = kept_h
	var kept_d: Array[Droplet] = []
	for dp in droplets:
		if dp.pos.y - 60.0 < y:
			kept_d.append(dp)
	droplets = kept_d


func _add_island(prev: Island) -> void:
	var isl := Island.new()
	isl.id = next_id
	next_id += 1
	var d := difficulty(isl.id)
	var w: float
	var h: float
	var entry: Vector2
	if prev == null:
		w = 480.0
		h = 860.0
		entry = Vector2(360.0, 140.0)
	else:
		w = rng.randf_range(230.0, 360.0)
		h = rng.randf_range(lerpf(430.0, 270.0, d), lerpf(620.0, 400.0, d))
		var a := prev.exit()
		var gap := lerpf(180.0, 330.0, d) + rng.randf_range(-30.0, 60.0)
		var shift := rng.randf_range(-1.0, 1.0) * lerpf(110.0, 260.0, d)
		entry = Vector2(clampf(a.x + shift, 120.0, Tuning.WORLD_WIDTH - 120.0), a.y - gap)
	var cx := clampf(entry.x + rng.randf_range(-0.2, 0.2) * w, w * 0.5 + 14.0, Tuning.WORLD_WIDTH - w * 0.5 - 14.0)
	entry.x = clampf(entry.x, cx - w * 0.24, cx + w * 0.24)
	isl.half = Vector2(w, h) * 0.5
	isl.center = Vector2(cx, entry.y + 30.0 - isl.half.y)
	var exit_spread := 0.15 if prev == null else 0.24
	var exit := Vector2(cx + rng.randf_range(-exit_spread, exit_spread) * w, isl.center.y - isl.half.y + 30.0)
	isl.road = _road(entry, exit, h, cx, w)
	isl.polygon = _blob(isl.center, isl.half)
	var inset := Geometry2D.offset_polygon(isl.polygon, -14.0)
	if inset.size() > 0:
		isl.inner = inset[0]
	var pick: Array = PAPERS[0] if prev == null else PAPERS[rng.randi() % PAPERS.size()]
	isl.paper = pick[0]
	isl.edge = pick[1]
	_decorate(isl)
	islands.append(isl)
	if prev != null:
		_fill_gap(prev, isl, d)
		if rng.randf() < 0.6 and isl.road.size() > 6:
			var dp := Droplet.new()
			dp.pos = isl.road[rng.randi_range(2, isl.road.size() - 3)]
			dp.phase = rng.randf() * TAU
			droplets.append(dp)


func _road(a: Vector2, b: Vector2, h: float, cx: float, w: float) -> PackedVector2Array:
	var lim := w * 0.3
	var c1 := a + Vector2(rng.randf_range(-70.0, 70.0), -h * 0.42)
	var c2 := b + Vector2(rng.randf_range(-70.0, 70.0), h * 0.42)
	c1.x = clampf(c1.x, cx - lim, cx + lim)
	c2.x = clampf(c2.x, cx - lim, cx + lim)
	var n := maxi(8, int(h / 12.0))
	var pts := PackedVector2Array()
	for k in range(n + 1):
		pts.append(a.bezier_interpolate(c1, c2, b, float(k) / n))
	return pts


## A rounded-rectangle "page" with a slightly torn, wobbly edge.
func _blob(c: Vector2, half: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 48
	var wa := rng.randf_range(0.0, TAU)
	var wb := rng.randf_range(0.0, TAU)
	for k in n:
		var t := TAU * k / n
		var cs := cos(t)
		var sn := sin(t)
		var x := signf(cs) * pow(absf(cs), 0.55)
		var y := signf(sn) * pow(absf(sn), 0.55)
		var r := 1.0 + 0.035 * sin(t * 3.0 + wa) + 0.025 * sin(t * 5.0 + wb) + (rng.randf() - 0.5) * 0.02
		pts.append(c + Vector2(x * half.x, y * half.y) * r)
	return pts


func _decorate(isl: Island) -> void:
	isl.outline = isl.polygon.duplicate()
	isl.outline.append(isl.polygon[0])
	var base := isl.inner if isl.inner.size() > 2 else isl.polygon
	var left := isl.center.x - isl.half.x - 30.0
	var right := isl.center.x + isl.half.x + 30.0
	var y := isl.center.y - isl.half.y + 40.0
	while y < isl.center.y + isl.half.y:
		var seg := PackedVector2Array([Vector2(left, y), Vector2(right, y)])
		for piece in Geometry2D.intersect_polyline_with_polygon(seg, base):
			isl.lines.append(piece)
		y += 38.0
	var mx := isl.center.x - isl.half.x * 0.64
	var mseg := PackedVector2Array([Vector2(mx, isl.top() - 30.0), Vector2(mx, isl.bottom() + 30.0)])
	var m := Geometry2D.intersect_polyline_with_polygon(mseg, base)
	if m.size() > 0:
		isl.margin = m[0]
	var count := rng.randi_range(2, 5)
	var tries := 0
	while isl.doodles.size() < count and tries < 40:
		tries += 1
		var p := isl.center + Vector2(rng.randf_range(-0.62, 0.62) * isl.half.x, rng.randf_range(-0.72, 0.72) * isl.half.y)
		if not Geometry2D.is_point_in_polygon(p, base):
			continue
		var near := false
		for rp in isl.road:
			if rp.distance_to(p) < 48.0:
				near = true
				break
		if near:
			continue
		isl.doodles.append({
			"type": rng.randi_range(0, 3),
			"pos": p,
			"s": rng.randf_range(0.8, 1.3),
			"rot": rng.randf_range(-0.5, 0.5),
		})


func _fill_gap(prev: Island, isl: Island, d: float) -> void:
	var a := prev.exit()
	var b := isl.entry()
	var ab := b - a
	var gap_len := ab.length()
	var perp := Vector2(-ab.y, ab.x).normalized()
	var has_blot := false
	var blot_pos := Vector2.ZERO
	if isl.id >= Tuning.BLOT_FROM_ISLAND and gap_len > 230.0 and rng.randf() < lerpf(0.3, 0.7, d):
		var hz := Hazard.new()
		hz.type = Hazard.Type.BLOT
		hz.radius = rng.randf_range(28.0, 36.0 + 10.0 * d)
		hz.pos = a.lerp(b, rng.randf_range(0.42, 0.58)) + perp * rng.randf_range(-18.0, 18.0)
		hz.pos.x = clampf(hz.pos.x, 80.0, Tuning.WORLD_WIDTH - 80.0)
		hazards.append(hz)
		has_blot = true
		blot_pos = hz.pos
	if isl.id >= Tuning.ERASER_FROM_ISLAND and absf(ab.y) > 250.0 and rng.randf() < lerpf(0.2, 0.55, d):
		var ez := Hazard.new()
		ez.type = Hazard.Type.ERASER
		var t := 0.5
		if has_blot:
			t = 0.28 if rng.randf() < 0.5 else 0.72
		var p := a.lerp(b, t)
		var half_span := rng.randf_range(90.0, 150.0 + 30.0 * d)
		var c := clampf(p.x + rng.randf_range(-40.0, 40.0), 60.0 + half_span, Tuning.WORLD_WIDTH - 60.0 - half_span)
		ez.pos = Vector2(c, p.y)
		ez.x_min = c - half_span
		ez.x_max = c + half_span
		ez.speed = lerpf(110.0, 190.0, d) * rng.randf_range(0.85, 1.15)
		ez.phase = rng.randf()
		ez.dir = 1.0 if rng.randf() < 0.5 else -1.0
		ez.update(0.0)
		hazards.append(ez)
	var count := 1 + (1 if rng.randf() < 0.55 + 0.3 * d else 0)
	for k in count:
		var dp := Droplet.new()
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		dp.pos = a.lerp(b, rng.randf_range(0.3, 0.7)) + perp * side * rng.randf_range(50.0, 130.0)
		if has_blot and dp.pos.distance_to(blot_pos) < 95.0:
			dp.pos += perp * side * 80.0
		dp.pos.x = clampf(dp.pos.x, 50.0, Tuning.WORLD_WIDTH - 50.0)
		dp.phase = rng.randf() * TAU
		droplets.append(dp)
