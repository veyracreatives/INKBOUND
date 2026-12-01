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
var critters: Array = []
var next_id := 0
var _last_power := -10
var _last_file := ""
## Endless tile bridges: {"to": island id, "rows": [{"pos", "lane", "hit", "crack", "crack_t"}],
## "next": the next row to tap, "done"}.
var bridges: Array = []
## Hazards/drops/power-ups of each fork lane ("fork:lane"), removed when that lane isn't taken.
var fork_items := {}
var _fork_seq := 0
var _last_feature := 0
## The run's twist (daily runs and challenges), see Goals.TWISTS: "" none.
var twist := ""
## How the gap being filled should be: "" normal, "calm" (no hazards), "bonus" (extra ink).
var _gap_mode := ""
const LANE_X := [185.0, 535.0]
const TILE_X := [210.0, 360.0, 510.0]
const MIX := ["candy", "haunted", "clock", "storm", "galaxy"]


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
	critters.clear()
	_last_power = -10
	next_id = 0
	_last_file = ""
	bridges.clear()
	fork_items.clear()
	_fork_seq = 0
	_last_feature = 0
	_gap_mode = ""
	_add_island(null)


func meters_at(y: float) -> float:
	return (START_Y - y) * Tuning.METERS_PER_PX


func difficulty(island_id: int) -> float:
	if level > 0:
		return clampf(Levels.difficulty(level) + island_id * 0.015, 0.0, 1.0)
	return minf(pow(clampf((island_id - 2) / Tuning.ENDLESS_DIFFICULTY_ISLANDS, 0.0, 1.0), Tuning.ENDLESS_DIFFICULTY_CURVE),
		Tuning.ENDLESS_DIFFICULTY_MAX)


func last() -> Island:
	return islands[islands.size() - 1]


func get_island(island_id: int) -> Island:
	var any: Island = null
	for isl in islands:
		if isl.id == island_id:
			if not isl.dropped:
				return isl
			any = isl
	return any


## The islands you can draw to next (two at a fork, else one).
func candidates(island_id: int) -> Array[Island]:
	var out: Array[Island] = []
	for isl in islands:
		if isl.id == island_id and not isl.dropped:
			out.append(isl)
	return out


## A fork lane was taken: the other lane's islands drop away, with their hazards and drops.
func choose(isl: Island) -> void:
	if isl == null or isl.fork < 0:
		return
	for other in islands:
		if other.fork == isl.fork and other.lane != isl.lane and not other.dropped:
			other.dropped = true
			other.drop_t = 0.0
	var key := "%d:%d" % [isl.fork, 1 - isl.lane]
	var items: Dictionary = fork_items.get(key, {})
	for h in items.get("h", []):
		hazards.erase(h)
	for dp in items.get("d", []):
		droplets.erase(dp)
	for pu in items.get("p", []):
		powerups.erase(pu)
	fork_items.erase(key)
	fork_items.erase("%d:%d" % [isl.fork, isl.lane])


## The tile bridge leading to this island (if it has one and it isn't crossed yet).
func bridge_to(island_id: int) -> Dictionary:
	for br in bridges:
		if int(br.to) == island_id and not br.done:
			return br
	return {}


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
	var kept_c: Array = []
	for c in critters:
		if c.pos.y - 80.0 < y:
			kept_c.append(c)
	critters = kept_c


func _add_island(prev: Island) -> void:
	if not IslandArt.available():
		_add_drawn_island(prev)
		return
	if prev != null and level == 0 and next_id - _last_feature >= Tuning.FEATURE_SPACING:
		var r := rng.randf()
		if next_id >= Tuning.FORK_FROM_ISLAND and r < _fork_chance():
			_add_fork(prev)
			_last_feature = next_id
			return
		if next_id >= Tuning.BRIDGE_FROM_ISLAND and r > 1.0 - Tuning.BRIDGE_CHANCE * (2.5 if twist == "bridges" else 1.0):
			# The island before a bridge must stay put (the tiles start from it).
			prev.crumble = false
			_add_bridge(prev)
			_last_feature = next_id
			return
		if next_id >= Tuning.STONES_FROM_ISLAND and r >= _fork_chance() and r < _fork_chance() + Tuning.STONES_CHANCE:
			_add_stones(prev)
			_last_feature = next_id
			return
	var isl := _add_sprite_island(prev)
	if level == 0 and isl.id >= Tuning.SPECIAL_FROM_ISLAND and isl.id - _last_feature >= 2:
		var r2 := rng.randf()
		var k := 2.2 if twist == "wobbly" else 1.0
		if r2 < Tuning.CRUMBLE_CHANCE * k:
			isl.crumble = true
		elif r2 < (Tuning.CRUMBLE_CHANCE + Tuning.SLIDE_CHANCE) * k:
			_make_slide(isl)


func _fork_chance() -> float:
	return Tuning.FORK_CHANCE * (2.0 if twist == "forks" else 1.0)


## Stepping stones: three or four tiny islands close together, zig-zagging up.
func _add_stones(prev: Island) -> void:
	var p := prev
	var n := rng.randi_range(3, 4)
	var side := -1.0 if prev.exit().x > Tuning.WORLD_WIDTH * 0.5 else 1.0
	for i in n:
		var x := clampf(p.exit().x + side * rng.randf_range(110.0, 170.0), 140.0, Tuning.WORLD_WIDTH - 140.0)
		side = -side
		_gap_mode = "calm"
		p = _add_sprite_island(p, {"x": x, "scale": 0.45, "gap": rng.randf_range(70.0, 105.0)})
		p.stone = true
	_gap_mode = ""


## Sets an island sliding side to side, as far as the screen allows.
func _make_slide(isl: Island) -> void:
	var lo := INF
	var hi := -INF
	for v in isl.polygon:
		lo = minf(lo, v.x)
		hi = maxf(hi, v.x)
	var room := minf(lo - 12.0, Tuning.WORLD_WIDTH - 12.0 - hi)
	var amp := minf(rng.randf_range(70.0, 120.0), room)
	if amp < 45.0:
		return
	isl.slide_amp = amp
	isl.slide_speed = rng.randf_range(1.1, 1.7)
	isl.slide_t = rng.randf() * TAU
	isl.slide_off = sin(isl.slide_t) * amp
	isl.shift(Vector2(isl.slide_off, 0.0))
	for dp in droplets:
		if isl.contains(dp.pos):
			isl.riders.append(dp)
	for c in critters:
		if isl.contains(c.pos):
			isl.riders.append(c)


## Moves sliding islands (until they're reached).
func update(delta: float) -> void:
	for isl in islands:
		if isl.slide_amp <= 0.0 or isl.connected or isl.dropped:
			continue
		isl.slide_t += delta * isl.slide_speed
		var off := sin(isl.slide_t) * isl.slide_amp
		isl.shift(Vector2(off - isl.slide_off, 0.0))
		isl.slide_off = off


## A fork: the road splits into two lanes (one or two islands each) that merge into one
## island again. One lane is calm; the other ("bonus") has extra ink and a power-up, and
## its usual hazards.
func _add_fork(prev: Island) -> void:
	_fork_seq += 1
	var fid := _fork_seq
	var length := 1 if rng.randf() < 0.6 else 2
	var bonus_lane := rng.randi() % 2
	var base := next_id
	var ends: Array[Island] = []
	for ln in 2:
		var p := prev
		var h0 := hazards.size()
		var d0 := droplets.size()
		var p0 := powerups.size()
		for s in length:
			next_id = base + s
			_gap_mode = "bonus" if ln == bonus_lane else "calm"
			p = _add_sprite_island(p, {"x": LANE_X[ln], "scale": 0.7, "lane": ln, "fork": fid, "bonus": ln == bonus_lane})
		_gap_mode = ""
		ends.append(p)
		fork_items["%d:%d" % [fid, ln]] = {"h": hazards.slice(h0), "d": droplets.slice(d0), "p": powerups.slice(p0)}
	next_id = base + length
	# The lanes merge: an island in the middle, above both lanes' ends.
	var hi: Island = ends[0] if ends[0].exit().y < ends[1].exit().y else ends[1]
	var lo: Island = ends[1] if hi == ends[0] else ends[0]
	var h1 := hazards.size()
	var d1 := droplets.size()
	var p1 := powerups.size()
	var merge := _add_sprite_island(hi, {"x": Tuning.WORLD_WIDTH * 0.5})
	var hi_items: Dictionary = fork_items["%d:%d" % [fid, hi.lane]]
	hi_items.h.append_array(hazards.slice(h1))
	hi_items.d.append_array(droplets.slice(d1))
	hi_items.p.append_array(powerups.slice(p1))
	var h2 := hazards.size()
	var d2 := droplets.size()
	var p2 := powerups.size()
	_gap_mode = "calm" if not lo.bonus else ""
	_fill_gap(lo, merge, difficulty(merge.id), merge.cliff)
	_gap_mode = ""
	var lo_items: Dictionary = fork_items["%d:%d" % [fid, lo.lane]]
	lo_items.h.append_array(hazards.slice(h2))
	lo_items.d.append_array(droplets.slice(d2))
	lo_items.p.append_array(powerups.slice(p2))


## A piano-tile bridge: rows of three tiles across a long gap. One tile in each row lights
## up; tap it to hop Inky onto it. Miss a row and he falls.
func _add_bridge(prev: Island) -> void:
	var rows := rng.randi_range(5, 8)
	var gap := rows * Tuning.BRIDGE_ROW + 90.0
	var a := prev.exit()
	var isl := _add_sprite_island(prev, {"x": Tuning.WORLD_WIDTH * 0.5, "gap": gap, "no_gap": true})
	var br := {"to": isl.id, "rows": [], "next": 0, "done": false}
	var last := -1
	var run := 0
	for i in rows:
		var ln := rng.randi() % 3
		if ln == last:
			run += 1
			if run >= 2:
				ln = (ln + 1 + rng.randi() % 2) % 3
				run = 0
		else:
			run = 0
		last = ln
		var pos := Vector2(TILE_X[ln], a.y - 100.0 - i * Tuning.BRIDGE_ROW)
		br.rows.append({"pos": pos, "lane": ln, "hit": false, "crack": -1, "crack_t": 0.0})
	bridges.append(br)


## Island built from a Blender-rendered sprite of the current world.
func _add_sprite_island(prev: Island, opt := {}) -> Island:
	var isl := Island.new()
	isl.id = next_id
	next_id += 1
	isl.fork = int(opt.get("fork", -1))
	isl.lane = int(opt.get("lane", -1))
	isl.bonus = bool(opt.get("bonus", false))
	var d := difficulty(isl.id)
	var a := Vector2(Tuning.WORLD_WIDTH * 0.5, START_Y)
	var desired_x := a.x
	var gap := 0.0
	if prev != null:
		a = prev.exit()
		gap = lerpf(110.0, 235.0, d) + rng.randf_range(-20.0, 40.0)
		desired_x = clampf(a.x + rng.randf_range(-1.0, 1.0) * lerpf(110.0, 250.0, d), 120.0, Tuning.WORLD_WIDTH - 120.0)
		if opt.has("gap"):
			gap = float(opt.gap)
		if opt.has("x"):
			desired_x = float(opt.x)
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
	if opt.has("scale"):
		sc = float(opt.scale) * rng.randf_range(0.96, 1.03)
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
	var ox := desired_x - cxl + (0.0 if opt.has("x") else rng.randf_range(-0.12, 0.12) * wl)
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
	isl.cliff = cliff
	islands.append(isl)
	if prev != null and not opt.get("no_gap", false):
		_fill_gap(prev, isl, d, cliff)
		if rng.randf() < 0.6 and isl.road.size() > 6:
			var dp := Droplet.new()
			dp.pos = isl.road[rng.randi_range(2, isl.road.size() - 3)]
			dp.phase = rng.randf() * TAU
			droplets.append(dp)
			droplets_total += 1
		if not isl.arena and not opt.has("fork") and not opt.has("scale") and isl.road.size() > 8 \
				and rng.randf() < Tuning.CRITTER_CHANCE * (3.0 if twist == "critters" else 1.0):
			_add_critter(isl)
	return isl


## A lost critter (for the sticker book) beside the island's road.
func _add_critter(isl: Island) -> void:
	var k := rng.randi_range(3, isl.road.size() - 4)
	var along := (isl.road[k + 1] - isl.road[k - 1]).normalized()
	var side := along.orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
	var pos := isl.road[k] + side * 52.0
	if not isl.contains(pos):
		pos = isl.road[k] - side * 52.0
	var c := Stickers.Critter.new()
	c.pos = pos
	c.phase = rng.randf() * TAU
	c.id = Stickers.pick(isl.world, rng)
	critters.append(c)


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


## Drops in a line along the way from a to b (side shifts them off the line).
func _drop_trail(a: Vector2, b: Vector2, perp: Vector2, n: int, side: float) -> void:
	for k in n:
		var dp := Droplet.new()
		dp.pos = a.lerp(b, lerpf(0.22, 0.78, (k + 0.5) / n)) + perp * side
		dp.pos.x = clampf(dp.pos.x, 50.0, Tuning.WORLD_WIDTH - 50.0)
		dp.phase = rng.randf() * TAU
		droplets.append(dp)
		droplets_total += 1


## Which worlds bring their own hazard.
const WORLD_HAZARD := {"candy": Hazard.Type.GUMDROP, "haunted": Hazard.Type.GHOST, "clock": Hazard.Type.GEAR,
	"storm": Hazard.Type.BOLT, "galaxy": Hazard.Type.PLANET}


## The world's own hazard(s) for a gap from a to b (gears sometimes come in meshing pairs).
func _world_hazards(wid: String, a: Vector2, b: Vector2, perp: Vector2, d: float, gap_len: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	var hz := Hazard.new()
	hz.type = WORLD_HAZARD[wid]
	var mid := a.lerp(b, rng.randf_range(0.42, 0.58)) + perp * rng.randf_range(-20.0, 20.0)
	hz.pos = mid
	match wid:
		"candy":
			hz.radius = rng.randf_range(34.0, 40.0 + 8.0 * d)
			hz.speed = rng.randf_range(1.6, 2.4)
			hz.phase = rng.randf() * TAU
			if d > 0.35 and rng.randf() < 0.4:
				hz.move = Vector2(rng.randf_range(45.0, 75.0), 0.0)
		"haunted":
			hz.radius = rng.randf_range(32.0, 38.0)
			hz.move = Vector2(rng.randf_range(50.0, 90.0), rng.randf_range(30.0, 50.0))
			hz.speed = rng.randf_range(0.8, 1.2)
			hz.phase = rng.randf() * TAU
			hz.clock = rng.randf() * (Hazard.GHOST_SOLID + Hazard.GHOST_FADE * 2.0 + Hazard.GHOST_GONE)
		"clock":
			hz.radius = rng.randf_range(46.0, 56.0 + 6.0 * d)
			hz.speed = rng.randf_range(0.9, 1.6) * (1.0 if rng.randf() < 0.5 else -1.0)
			hz.phase = rng.randf() * TAU
		"storm":
			# The column stays inside the gap's height, so it never reaches the islands' roads.
			var dy := absf(b.y - a.y)
			if dy < 280.0:
				return out
			hz.reach = clampf(dy * 0.55, 160.0, 300.0)
			hz.pos = mid - Vector2(0, hz.reach * 0.5)
			hz.clock = rng.randf() * (Hazard.BOLT_REST + Hazard.BOLT_CHARGE + Hazard.BOLT_STRIKE)
			hz.radius = 40.0
		"galaxy":
			hz.radius = rng.randf_range(24.0, 30.0)
			var spin := 1.0 if rng.randf() < 0.5 else -1.0
			hz.moons.append({"arm": rng.randf_range(74.0, 86.0), "r": rng.randf_range(14.0, 17.0),
				"speed": spin * rng.randf_range(1.3, 1.9), "phase": rng.randf() * TAU})
			if d > 0.3 and rng.randf() < 0.6:
				hz.moons.append({"arm": rng.randf_range(108.0, 120.0), "r": rng.randf_range(12.0, 15.0),
					"speed": -spin * rng.randf_range(0.9, 1.3), "phase": rng.randf() * TAU})
	# Shrink it to fit the gap, leaving room to draw in and out past it. Too small a gap: none.
	var room := gap_len * 0.5 - 80.0
	match wid:
		"candy":
			hz.move.x = minf(hz.move.x, maxf(0.0, room - hz.radius * 1.18))
			hz.radius = minf(hz.radius, room / 1.18)
			if hz.radius < 26.0:
				return out
		"haunted":
			var m := clampf(room - hz.radius, 0.0, hz.move.length())
			hz.move = hz.move.normalized() * m if hz.move.length() > 0.0 else Vector2.ZERO
			if room < hz.radius + 10.0:
				return out
		"clock":
			hz.radius = minf(hz.radius, room)
			if hz.radius < 34.0:
				return out
		"galaxy":
			if hz.moons.size() > 1 and float(hz.moons[1].arm) + float(hz.moons[1].r) > room:
				hz.moons.remove_at(1)
			var m0: Dictionary = hz.moons[0]
			m0.arm = minf(float(m0.arm), room - float(m0.r))
			if float(m0.arm) < hz.radius + float(m0.r) + 22.0:
				return out
	var reach := hz.danger_radius() if hz.type != Hazard.Type.BOLT else 40.0
	var lo := 70.0 + minf(reach, 150.0) * 0.5
	hz.pos.x = clampf(hz.pos.x, lo, Tuning.WORLD_WIDTH - lo)
	hz.home = hz.pos
	out.append(hz)
	if wid == "clock" and gap_len > 420.0 and rng.randf() < 0.3 + 0.35 * d:
		# A second gear meshing with the first, turning the other way.
		var g2 := Hazard.new()
		g2.type = Hazard.Type.GEAR
		g2.radius = rng.randf_range(34.0, 44.0)
		g2.speed = -hz.speed * hz.radius / g2.radius
		g2.phase = rng.randf() * TAU
		var side := 1.0 if hz.pos.x < Tuning.WORLD_WIDTH * 0.5 else -1.0
		g2.pos = hz.pos + Vector2(side * (hz.radius + g2.radius) * 0.92, rng.randf_range(-18.0, 18.0))
		g2.home = g2.pos
		out.append(g2)
	return out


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
	if _gap_mode == "calm":
		# The calm lane of a fork: a couple of drops on the way, nothing in the way.
		_drop_trail(a, b, perp, 2, 0.0)
		return
	var spinner_ok := endless and isl.id >= Tuning.SPINNER_FROM_ISLAND
	# The later worlds' own hazards (gumdrops, ghosts, gears, lightning, planets) come first.
	var wid := Worlds.id(isl.world)
	var world_hz := false
	var mix_from := 3 if twist == "mix" else Tuning.MIX_HAZARDS_FROM_ISLAND
	if endless and not WORLD_HAZARD.has(wid) and isl.id >= mix_from and rng.randf() < (0.6 if twist == "mix" else 0.3):
		# Endless mixes the later worlds' hazards into the early worlds for variety.
		wid = MIX[rng.randi() % MIX.size()]
	if WORLD_HAZARD.has(wid) and not boss_level and gap_len > 200.0:
		var chance := lerpf(0.35, 0.6, d) if isl.id >= Tuning.BLOT_FROM_ISLAND else 0.0
		if level > 0:
			# Gentle on the world's first level, then more and more of them.
			var k := (level - 1) % Levels.BOSS_EVERY
			chance = lerpf(0.5, 0.9, k / 8.0) if isl.id >= 1 else 0.0
		if rng.randf() < chance:
			for hz in _world_hazards(wid, a, b, perp, d, gap_len):
				hazards.append(hz)
				blot_pos = hz.center()
			has_blot = true
			world_hz = true
	if wid == "galaxy" and absf(ab.y) > 240.0 and not boss_level and rng.randf() < lerpf(0.2, 0.4, d):
		# Comets streak across now and then and cut the ink (they never hurt Inky).
		var cm := Hazard.new()
		cm.type = Hazard.Type.PLANE
		cm.look = "comet"
		cm.size = Vector2(80, 36)
		cm.pos = Vector2(-200.0, a.lerp(b, rng.randf_range(0.25, 0.75)).y)
		cm.dir = 1.0 if rng.randf() < 0.5 else -1.0
		cm.x_min = -80.0 if cm.dir > 0 else Tuning.WORLD_WIDTH + 80.0
		cm.x_max = Tuning.WORLD_WIDTH + 80.0 if cm.dir > 0 else -80.0
		cm.fly_time = rng.randf_range(1.0, 1.4)
		cm.rest = rng.randf_range(2.6, 3.6)
		cm.clock = rng.randf() * (cm.fly_time + cm.rest)
		hazards.append(cm)
	if world_hz:
		pass
	elif spinner_ok and gap_len > 260.0 and rng.randf() < lerpf(0.18, 0.4, d):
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
	if eraser_ok and not world_hz and absf(ab.y) > 230.0 and rng.randf() < lerpf(0.2, 0.55, d):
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
	if _gap_mode == "bonus":
		# The bonus lane: a trail of ink right along the way, and a power-up off to one side.
		_drop_trail(a, b, perp, 5, 0.0)
		if endless and isl.id >= Tuning.POWER_FROM_ISLAND:
			_last_power = isl.id - 3
	var power_chance := 0.7 if _gap_mode == "bonus" else Tuning.POWER_CHANCE
	if endless and isl.id >= Tuning.POWER_FROM_ISLAND and isl.id - _last_power >= 3 and rng.randf() < power_chance:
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
