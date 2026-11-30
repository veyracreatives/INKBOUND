class_name WorldGen
extends RefCounted
## Endless procedural world: islands going up the screen, with gaps between them
## containing ink droplets and (as difficulty rises) blots and erasers. Endless runs add
## drifting blots, spinners and paper planes further up, plus power-up bubbles.

const PAPERS := [
	[Color("#fffaf0"), Color("#f0dfbd")],
	[Color("#f3f8ff"), Color("#cfdcf5")],
	[Color("#fff3f6"), Color("#f2cfd9")],
	[Color("#f3fff4"), Color("#cde8cf")],
	[Color("#fffbe8"), Color("#efe0a8")],
]

## y of the first island's entry; distances (meters) are measured from here.
const START_Y := 140.0

var rng := RandomNumberGenerator.new()
var plan := WorldPlan.new()
## Debug/testing: begin the run this many worlds into the plan.
var start_world_offset := 0
## Debug/testing: mirror every island (to check mirrored drawing lines up).
var debug_force_flip := false
## Level mode (0 = endless). The run ends at island goal_id.
var level := 0
var goal_id := -1
var boss_level := false
## Drops placed this run (for level stars).
var droplets_total := 0
var islands: Array[Island] = []
var hazards: Array[Hazard] = []
var droplets: Array[Droplet] = []
var powerups: Array[PowerUp] = []
var next_id := 0
var _last_power := -10
var _last_file := ""


func reset(seed_value: int) -> void:
	rng.seed = seed_value
	plan.reset(seed_value, start_world_offset)
	droplets_total = 0
	goal_id = -1
	boss_level = false
	if level > 0:
		plan.fixed = Vector2i(Levels.world_of(level), Levels.time_of(level))
		goal_id = Levels.islands(level)
		boss_level = Levels.is_boss(level)
	islands.clear()
	hazards.clear()
	droplets.clear()
	powerups.clear()
	_last_power = -10
	next_id = 0
	_last_file = ""
	_add_island(null)


func meters_at(y: float) -> float:
	return (START_Y - y) * Tuning.METERS_PER_PX


func difficulty(island_id: int) -> float:
	if level > 0:
		return clampf(Levels.difficulty(level) + island_id * 0.015, 0.0, 1.0)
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
	while last().top() > y_top and (goal_id < 0 or last().id < goal_id):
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
	var kept_p: Array[PowerUp] = []
	for pu in powerups:
		if pu.pos.y - 60.0 < y:
			kept_p.append(pu)
	powerups = kept_p


func _add_island(prev: Island) -> void:
	if IslandArt.available():
		_add_sprite_island(prev)
	else:
		_add_drawn_island(prev)


## Island built from a Blender-rendered sprite of the current world.
func _add_sprite_island(prev: Island) -> void:
	var isl := Island.new()
	isl.id = next_id
	next_id += 1
	var d := difficulty(isl.id)
	var a := Vector2(Tuning.WORLD_WIDTH * 0.5, START_Y)
	var desired_x := a.x
	var gap := 0.0
	if prev != null:
		a = prev.exit()
		gap = lerpf(110.0, 235.0, d) + rng.randf_range(-20.0, 40.0)
		desired_x = clampf(a.x + rng.randf_range(-1.0, 1.0) * lerpf(110.0, 250.0, d), 120.0, Tuning.WORLD_WIDTH - 120.0)
	var world_now := plan.at(meters_at(a.y - gap - 200.0))
	isl.world = world_now.x
	var wid := Worlds.id(isl.world)
	var art: Dictionary
	isl.goal = isl.id == goal_id
	isl.arena = isl.goal and boss_level
	if prev == null or isl.arena:
		art = IslandArt.start(wid)
	else:
		var pool := IslandArt.variants(wid)
		art = pool[rng.randi() % pool.size()]
		if String(art["file"]) == _last_file and pool.size() > 1:
			art = pool[(pool.find(art) + 1) % pool.size()]
	_last_file = String(art["file"])
	var sc := 1.0 if prev == null else rng.randf_range(lerpf(0.98, 0.86, d), lerpf(1.08, 0.96, d))
	if isl.arena:
		sc = 0.8
	isl.flip = prev != null and (rng.randf() < 0.5 or debug_force_flip)
	var size := Vector2(float(art["size"][0]), float(art["size"][1])) * sc
	var local := PackedVector2Array()
	for p in art["poly"]:
		var v := Vector2(float(p[0]), float(p[1])) * sc
		if isl.flip:
			v.x = size.x - v.x
		local.append(v)
	var lo := local[0]
	var hi := local[0]
	for v in local:
		lo = lo.min(v)
		hi = hi.max(v)
	var wl := hi.x - lo.x
	var cxl := (lo.x + hi.x) * 0.5
	# Horizontal placement: road strip near the desired entry, island kept on screen.
	var ox := desired_x - cxl + rng.randf_range(-0.12, 0.12) * wl
	ox = clampf(ox, 10.0 - lo.x, Tuning.WORLD_WIDTH - 10.0 - hi.x)
	var corridor := wl * (0.15 if prev == null else 0.2)
	var entry_lx := clampf(desired_x - ox, cxl - corridor, cxl + corridor)
	var span_e := _span_at(local, entry_lx)
	# The next island's cliff hangs below its top, so the gap is measured to the cliff bottom.
	var cliff := size.y - span_e.y
	var entry_y := a.y - gap - cliff if prev != null else START_Y
	var oy := entry_y - (span_e.y - 26.0)
	var exit_lx := cxl + rng.randf_range(-corridor, corridor)
	var span_x := _span_at(local, exit_lx)
	var origin := Vector2(ox, oy)
	var entry := Vector2(entry_lx, span_e.y - 26.0) + origin
	var exit := Vector2(exit_lx, span_x.x + 26.0) + origin
	isl.polygon = PackedVector2Array()
	for v in local:
		isl.polygon.append(v + origin)
	isl.sprite_rect = Rect2(origin, size)
	isl.texture = IslandArt.texture(String(art["file"]))
	isl.half = (hi - lo) * 0.5
	isl.center = (lo + hi) * 0.5 + origin
	isl.road = _road(entry, exit, entry.y - exit.y, cxl + ox, wl * 0.95)
	islands.append(isl)
	if prev != null:
		_fill_gap(prev, isl, d, cliff)
		if rng.randf() < 0.6 and isl.road.size() > 6:
			var dp := Droplet.new()
			dp.pos = isl.road[rng.randi_range(2, isl.road.size() - 3)]
			dp.phase = rng.randf() * TAU
			droplets.append(dp)
			droplets_total += 1


## Top and bottom (y) of a polygon along a vertical line at x.
static func _span_at(poly: PackedVector2Array, x: float) -> Vector2:
	var seg := PackedVector2Array([Vector2(x, -100000.0), Vector2(x, 100000.0)])
	var hits := Geometry2D.intersect_polyline_with_polygon(seg, poly)
	if hits.is_empty():
		return Vector2.ZERO
	var piece: PackedVector2Array = hits[0]
	return Vector2(minf(piece[0].y, piece[piece.size() - 1].y), maxf(piece[0].y, piece[piece.size() - 1].y))


## Procedural fallback island (used if the sprite set is missing).
func _add_drawn_island(prev: Island) -> void:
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


## Places drops and hazards in the open air between two islands
## (below the next island's hanging cliff, if it has one).
func _fill_gap(prev: Island, isl: Island, d: float, cliff: float = 0.0) -> void:
	var a := prev.exit()
	var b := isl.entry() + Vector2(0.0, cliff)
	var ab := b - a
	var gap_len := ab.length()
	var perp := Vector2(-ab.y, ab.x).normalized()
	var has_blot := false
	var blot_pos := Vector2.ZERO
	var blot_ok := isl.id >= Tuning.BLOT_FROM_ISLAND
	var eraser_ok := isl.id >= Tuning.ERASER_FROM_ISLAND
	if level > 0:
		blot_ok = level >= 2 and isl.id >= 2 and not boss_level
		eraser_ok = level >= 4 and isl.id >= 3 and not boss_level
	var endless := level == 0
	var spinner_ok := endless and isl.id >= Tuning.SPINNER_FROM_ISLAND
	if spinner_ok and gap_len > 260.0 and rng.randf() < lerpf(0.18, 0.4, d):
		var sp := Hazard.new()
		sp.type = Hazard.Type.SPINNER
		sp.radius = rng.randf_range(22.0, 27.0)
		sp.arm = rng.randf_range(70.0, 92.0)
		sp.home = a.lerp(b, rng.randf_range(0.42, 0.58))
		sp.home.x = clampf(sp.home.x, 60.0 + sp.arm, Tuning.WORLD_WIDTH - 60.0 - sp.arm)
		sp.pos = sp.home
		sp.speed = rng.randf_range(1.3, 2.1) * (1.0 if rng.randf() < 0.5 else -1.0)
		sp.phase = rng.randf() * TAU
		hazards.append(sp)
		has_blot = true
		blot_pos = sp.home
	elif blot_ok and gap_len > 200.0 and rng.randf() < lerpf(0.3, 0.7, d):
		var hz := Hazard.new()
		hz.type = Hazard.Type.BLOT
		hz.radius = rng.randf_range(28.0, 36.0 + 10.0 * d)
		hz.pos = a.lerp(b, rng.randf_range(0.42, 0.58)) + perp * rng.randf_range(-18.0, 18.0)
		hz.pos.x = clampf(hz.pos.x, 80.0, Tuning.WORLD_WIDTH - 80.0)
		if endless and isl.id >= Tuning.DRIFT_FROM_ISLAND and rng.randf() < lerpf(0.3, 0.6, d):
			# A drifting blot: swings sideways or up and down.
			hz.move = Vector2(rng.randf_range(55.0, 85.0), 0.0) if rng.randf() < 0.65 else Vector2(0.0, rng.randf_range(40.0, 60.0))
			hz.pos.x = clampf(hz.pos.x, 80.0 + hz.move.x, Tuning.WORLD_WIDTH - 80.0 - hz.move.x)
			hz.home = hz.pos
			hz.speed = rng.randf_range(1.4, 2.2)
			hz.phase = rng.randf() * TAU
		hazards.append(hz)
		has_blot = true
		blot_pos = hz.pos
	if eraser_ok and absf(ab.y) > 230.0 and rng.randf() < lerpf(0.2, 0.55, d):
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
	if endless and isl.id >= Tuning.PLANE_FROM_ISLAND and absf(ab.y) > 240.0 and rng.randf() < lerpf(0.15, 0.32, d):
		var pl := Hazard.new()
		pl.type = Hazard.Type.PLANE
		pl.size = Vector2(70, 34)
		pl.pos = Vector2(-200.0, a.lerp(b, rng.randf_range(0.3, 0.7)).y)
		pl.dir = 1.0 if rng.randf() < 0.5 else -1.0
		pl.x_min = -80.0 if pl.dir > 0 else Tuning.WORLD_WIDTH + 80.0
		pl.x_max = Tuning.WORLD_WIDTH + 80.0 if pl.dir > 0 else -80.0
		pl.fly_time = rng.randf_range(1.4, 1.9)
		pl.rest = rng.randf_range(1.8, 3.0)
		pl.clock = rng.randf() * (pl.fly_time + pl.rest)
		hazards.append(pl)
	if endless and isl.id >= Tuning.POWER_FROM_ISLAND and isl.id - _last_power >= 3 and rng.randf() < Tuning.POWER_CHANCE:
		var pu := PowerUp.new()
		pu.kind = PowerUp.pick(rng)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		pu.pos = a.lerp(b, rng.randf_range(0.35, 0.65)) + perp * side * rng.randf_range(40.0, 100.0)
		if has_blot and pu.pos.distance_to(blot_pos) < 120.0:
			pu.pos += perp * side * 90.0
		pu.pos.x = clampf(pu.pos.x, 60.0, Tuning.WORLD_WIDTH - 60.0)
		pu.phase = rng.randf() * TAU
		powerups.append(pu)
		_last_power = isl.id
	var count := 1 + (1 if rng.randf() < 0.55 + 0.3 * d else 0) + (1 if boss_level else 0)
	droplets_total += count
	for k in count:
		var dp := Droplet.new()
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		dp.pos = a.lerp(b, rng.randf_range(0.3, 0.7)) + perp * side * rng.randf_range(50.0, 130.0)
		if has_blot and dp.pos.distance_to(blot_pos) < 95.0:
			dp.pos += perp * side * 80.0
		dp.pos.x = clampf(dp.pos.x, 50.0, Tuning.WORLD_WIDTH - 50.0)
		dp.phase = rng.randf() * TAU
		droplets.append(dp)
