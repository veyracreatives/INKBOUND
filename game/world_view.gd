class_name WorldView
extends Node2D
## Draws the world: paper islands, printed roads, the player's ink, droplets,
## hazards, the glowing pen at the road's end and the first-run guide.

const SHADOW := Color(0.16, 0.08, 0.35, 0.22)
const OUTLINE := Color("#3b2f63")
const LINE_BLUE := Color(0.42, 0.6, 0.95, 0.3)
const MARGIN_RED := Color(0.95, 0.45, 0.5, 0.4)
const DOODLE := Color(0.45, 0.4, 0.65, 0.45)
const ROAD_BAND := Color(0.55, 0.45, 0.25, 0.13)
const ROAD_DASH := Color("#8d82ad")
const PAD := Color(0.55, 0.45, 0.25, 0.16)
const INK_DARK := Color("#14327a")
const INK := Color("#2f6fe4")
const INK_SHINE := Color(0.72, 0.86, 1.0, 0.8)
const GOLD := Color("#ffc93c")
const DROP := Color("#49c6ff")
const DROP_DARK := Color("#1a64b8")
const BLOT := Color("#3d1d63")
const DANGER := Color(1.0, 0.3, 0.4)
const ERASER := Color("#ff92b6")
const ERASER_DARK := Color("#c2457a")
const SLEEVE := Color("#4f86e8")

var main: Node
var time := 0.0
## The drawn road's look (a shop "track" item).
var track_id := Save.equipped_id("track")
var _eraser_box := StyleBoxFlat.new()
var _tile_box := StyleBoxFlat.new()
var _sleeve_box := StyleBoxFlat.new()


func _ready() -> void:
	_eraser_box.bg_color = ERASER
	_eraser_box.set_corner_radius_all(14)
	_eraser_box.set_border_width_all(4)
	_eraser_box.border_color = OUTLINE
	_eraser_box.anti_aliasing = true
	_sleeve_box.bg_color = SLEEVE
	_sleeve_box.corner_radius_top_right = 14
	_sleeve_box.corner_radius_bottom_right = 14
	_sleeve_box.set_border_width_all(4)
	_sleeve_box.border_color = OUTLINE


func _draw() -> void:
	if main == null:
		return
	var gen: WorldGen = main.gen
	var track: Track = main.track
	var cam: Vector2 = main.camera.position
	var vs := get_viewport_rect().size
	var top := cam.y - vs.y * 0.5 - 150.0
	var bottom := cam.y + vs.y * 0.5 + 150.0
	var target_id: int = main.target_id
	var playing: bool = main.is_playing()

	# Far (higher) islands first, so nearer islands overlap their hanging cliffs.
	for i in range(gen.islands.size() - 1, -1, -1):
		var isl := gen.islands[i]
		if isl.bottom() < top or isl.top() > bottom:
			continue
		if isl.texture != null:
			_draw_sprite_island(isl, playing and isl.id == target_id)
		else:
			_draw_island(isl, playing and isl.id == target_id)
	_draw_bridges(top, bottom)
	_draw_best_line(top, bottom)
	for hz in gen.hazards:
		if hz.type == Hazard.Type.ERASER and hz.pos.y > top and hz.pos.y < bottom:
			_draw_rail(hz)
	_draw_ink(track)
	for dp in gen.droplets:
		if dp.pos.y > top and dp.pos.y < bottom:
			_draw_droplet(dp)
	for pu in gen.powerups:
		if pu.pos.y > top and pu.pos.y < bottom:
			_draw_powerup(pu)
	for c in gen.critters:
		if c.pos.y > top - 80.0 and c.pos.y < bottom + 80.0:
			_draw_critter(c)
	_draw_ghost_race(top, bottom)
	var inky_pos: Vector2 = main.inky.position
	for hz in gen.hazards:
		if hz.pos.y > top - 200.0 and hz.pos.y < bottom + 200.0:
			match hz.type:
				Hazard.Type.BLOT:
					_draw_blot(hz, inky_pos)
				Hazard.Type.SPINNER:
					_draw_spinner(hz, inky_pos)
				Hazard.Type.PLANE:
					_draw_plane(hz, top, bottom)
				Hazard.Type.GUMDROP:
					_draw_gumdrop(hz, inky_pos)
				Hazard.Type.GHOST:
					_draw_ghost(hz, inky_pos)
				Hazard.Type.GEAR:
					_draw_gear(hz, inky_pos)
				Hazard.Type.BOLT:
					_draw_bolt(hz)
				Hazard.Type.PLANET:
					_draw_planet(hz, inky_pos)
				_:
					_draw_eraser(hz, inky_pos)
	if playing:
		_draw_pen(track, gen, target_id)


func _draw_sprite_island(isl: Island, is_target: bool) -> void:
	if isl.dropped:
		_draw_dropped(isl)
		return
	var r := isl.sprite_rect
	var shake := Vector2.ZERO
	if isl.crumble and not isl.connected:
		var left := Tuning.CRUMBLE_TIME - isl.crumble_t
		if left < 2.0 and isl.crumble_t > 0.0:
			shake = Vector2(sin(time * 55.0), cos(time * 47.0)) * (2.0 - left) * 3.0
	r.position += shake
	if isl.flip:
		# Mirror in place: a negative-size rect would be drawn shifted by its width.
		draw_set_transform(Vector2(r.end.x, r.position.y), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect(isl.texture, Rect2(Vector2.ZERO, r.size), false)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(isl.texture, r, false)
	if isl.crumble and not isl.connected:
		_draw_cracks(isl, shake)
	if isl.slide_amp > 0.0 and not isl.connected:
		_draw_slide_arrows(isl)
	var w := Worlds.info(isl.world)
	var band: Color = w["band"]
	var dash: Color = w["road"]
	draw_polyline(isl.road, band, 34.0, true)
	for k in range(0, isl.road.size() - 1, 2):
		draw_line(isl.road[k], isl.road[k + 1], dash, 4.5, true)
	_draw_pad(isl, is_target, dash)
	if isl.bonus and not isl.connected:
		_draw_bonus_flag(Vector2(isl.center.x, isl.top() + 36.0))


func _draw_pad(isl: Island, is_target: bool, ring: Color) -> void:
	var e := isl.entry()
	draw_circle(e, 24.0, Color(1, 1, 1, 0.22))
	draw_arc(e, 24.0, 0.0, TAU, 28, ring, 3.0, true)
	if is_target:
		var pulse := 0.5 + 0.5 * sin(time * 6.0)
		draw_arc(e, 32.0 + 12.0 * pulse, 0.0, TAU, 36, Color(GOLD, 1.0 - 0.6 * pulse), 6.0, true)
		draw_circle(e, 12.0, Color(GOLD, 0.85))


func _draw_island(isl: Island, is_target: bool) -> void:
	draw_set_transform(Vector2(14, 30))
	draw_colored_polygon(isl.polygon, SHADOW)
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(isl.polygon, isl.edge)
	if isl.inner.size() > 2:
		draw_colored_polygon(isl.inner, isl.paper)
	for seg in isl.lines:
		draw_polyline(seg, LINE_BLUE, 2.0, true)
	if isl.margin.size() > 1:
		draw_polyline(isl.margin, MARGIN_RED, 2.5, true)
	draw_polyline(isl.outline, OUTLINE, 4.0, true)
	for dd in isl.doodles:
		_draw_doodle(dd)
	# Printed pencil road.
	draw_polyline(isl.road, ROAD_BAND, 34.0, true)
	for k in range(0, isl.road.size() - 1, 2):
		draw_line(isl.road[k], isl.road[k + 1], ROAD_DASH, 4.0, true)
	# Landing pad where your ink should arrive.
	var e := isl.entry()
	draw_circle(e, 24.0, PAD)
	draw_arc(e, 24.0, 0.0, TAU, 28, ROAD_DASH, 3.0, true)
	if is_target:
		var pulse := 0.5 + 0.5 * sin(time * 6.0)
		draw_arc(e, 32.0 + 12.0 * pulse, 0.0, TAU, 36, Color(GOLD, 1.0 - 0.6 * pulse), 6.0, true)
		draw_circle(e, 12.0, Color(GOLD, 0.85))


func _draw_doodle(dd: Dictionary) -> void:
	var p: Vector2 = dd["pos"]
	var s: float = dd["s"]
	var rot: float = dd["rot"]
	match int(dd["type"]):
		0:
			var st := Shapes.star(p, 13.0 * s, rot)
			st.append(st[0])
			draw_polyline(st, DOODLE, 2.5, true)
		1:
			for i in 3:
				var a := rot + (i - 1) * 0.45 - PI * 0.5
				draw_line(p, p + Vector2(cos(a), sin(a)) * 16.0 * s, DOODLE, 3.0, true)
		2:
			for i in 5:
				var a2 := rot + TAU * i / 5.0
				draw_circle(p + Vector2(cos(a2), sin(a2)) * 7.0 * s, 5.5 * s, Color(1.0, 0.6, 0.75, 0.5))
			draw_circle(p, 4.5 * s, Color(1.0, 0.8, 0.3, 0.7))
		_:
			var sp := PackedVector2Array()
			for i in 22:
				var a3 := rot + i * 0.5
				sp.append(p + Vector2(cos(a3), sin(a3)) * (1.0 + i * 0.75) * s)
			draw_polyline(sp, DOODLE, 2.5, true)


func _draw_ink(track: Track) -> void:
	var run := PackedVector2Array()
	for j in track.size():
		if track.kinds[j] == Track.Kind.INK:
			if run.is_empty() and j > 0:
				run.append(track.points[j - 1])
			run.append(track.points[j])
		elif not run.is_empty():
			run.append(track.points[j])
			_ink_stroke(run)
			run = PackedVector2Array()
	if not run.is_empty():
		_ink_stroke(run)


func _ink_stroke(run: PackedVector2Array) -> void:
	# Golden ink power-up: the road shines gold while drawing is free.
	var look: String = track_id
	if main.golden_t > 0.0:
		look = "track_gold"
	elif main.rainbow_t > 0.0:
		look = "track_rainbow"
	elif main.ice_t > 0.0:
		look = "ribbon_icicle"
	Shop.draw_track(self, run, look, time)


func _draw_droplet(dp: Droplet) -> void:
	var p := dp.pos + Vector2(0, sin(time * 3.0 + dp.phase) * 5.0)
	draw_circle(p + Vector2(0, -6), 30.0, Color(DROP, 0.16 + 0.08 * sin(time * 4.0 + dp.phase)))
	draw_colored_polygon(Shapes.drop(p, 17.0), DROP_DARK)
	draw_colored_polygon(Shapes.drop(p, 13.0), DROP)
	draw_circle(p + Vector2(-5, -3), 4.0, Color(1, 1, 1, 0.85))


func _draw_rail(hz: Hazard) -> void:
	var y := hz.pos.y
	var col := Color(ERASER_DARK, 0.45)
	var x := hz.x_min - hz.size.x * 0.5
	var x_end := hz.x_max + hz.size.x * 0.5
	while x < x_end:
		draw_line(Vector2(x, y), Vector2(minf(x + 14.0, x_end), y), col, 5.0, true)
		x += 26.0
	draw_circle(Vector2(hz.x_min - hz.size.x * 0.5, y), 7.0, col)
	draw_circle(Vector2(hz.x_max + hz.size.x * 0.5, y), 7.0, col)


func _draw_blot(hz: Hazard, look_at: Vector2) -> void:
	var c := hz.pos
	var r := hz.radius
	draw_arc(c, r * 1.55 + 4.0 * sin(time * 5.0), 0.0, TAU, 36, Color(DANGER, 0.35), 4.0, true)
	var pts := PackedVector2Array()
	var n := 22
	for k in n:
		var a := TAU * k / n
		var spike := (1.32 if k % 2 == 0 else 0.95) + 0.06 * sin(time * 5.0 + k)
		pts.append(c + Vector2(cos(a), sin(a)) * r * spike)
	draw_colored_polygon(pts, BLOT)
	_angry_eyes(c + Vector2(0, -r * 0.1), r * 0.3, r * 0.22, look_at)


## Spinner: an arm turning around a pivot with a blot at each end.
func _draw_spinner(hz: Hazard, look_at: Vector2) -> void:
	var ends := hz.spinner_ends()
	draw_arc(hz.home, hz.arm, 0.0, TAU, 48, Color(DANGER, 0.18), 3.0, true)
	draw_line(ends[0], ends[1], OUTLINE, 9.0, true)
	draw_line(ends[0], ends[1], Color("#6b4fa8"), 5.0, true)
	draw_circle(hz.home, 13.0, OUTLINE)
	draw_circle(hz.home, 8.0, Color("#ffc93c"))
	for e in ends:
		var b := Hazard.new()
		b.pos = e
		b.radius = hz.radius
		_draw_blot(b, look_at)


## Paper plane: a warning arrow at the screen edge just before it swoops across.
func _draw_plane(hz: Hazard, top: float, bottom: float) -> void:
	if hz.pos.y < top or hz.pos.y > bottom:
		return
	var warn := hz.plane_warning()
	if warn >= 0.0 and warn < 1.1:
		var edge_x := 26.0 if hz.dir > 0 else Tuning.WORLD_WIDTH - 26.0
		var blink := 0.5 + 0.5 * sin(time * 18.0)
		var x := 0.0
		while x < Tuning.WORLD_WIDTH:
			draw_line(Vector2(x, hz.pos.y), Vector2(x + 14.0, hz.pos.y), Color(1, 1, 1, 0.35 * blink), 3.0)
			x += 30.0
		draw_circle(Vector2(edge_x, hz.pos.y), 20.0, Color(DANGER, 0.8 * blink + 0.2))
		UiKit.draw_text(self, "!", edge_x, hz.pos.y + 11.0, 30, Color.WHITE)
	if not hz.flying():
		return
	var d := hz.dir
	var c := hz.pos + Vector2(0, sin(time * 9.0) * 4.0)
	if hz.look == "comet":
		# A comet: a blazing head and a long glittering tail.
		for k in 8:
			var tp := c - Vector2(d * (18.0 + k * 20.0), 0)
			draw_circle(tp, 22.0 - k * 2.4, Color(0.75, 0.6, 1.0, 0.32 - k * 0.035))
		for k in 5:
			var sp := c - Vector2(d * (30.0 + k * 34.0 + fposmod(time * 160.0, 34.0)), sin(time * 20.0 + k * 2.0) * 10.0)
			draw_circle(sp, 3.0, Color(1, 1, 0.85, 0.8 - k * 0.14))
		UiKit.draw_glow(self, c, 60.0, Color(0.85, 0.75, 1.0, 0.6))
		draw_circle(c, 20.0, OUTLINE)
		draw_circle(c, 17.0, Color("#fff4c2"))
		draw_circle(c + Vector2(d * 4.0, -4.0), 8.0, Color.WHITE)
		return
	var body := PackedVector2Array([c + Vector2(38 * d, 0), c + Vector2(-32 * d, -18), c + Vector2(-22 * d, 0),
		c + Vector2(-32 * d, 16)])
	draw_colored_polygon(PackedVector2Array([body[0] + Vector2(6, 10), body[1] + Vector2(6, 10), body[2] + Vector2(6, 10),
		body[3] + Vector2(6, 10)]), SHADOW)
	draw_colored_polygon(body, Color("#fffaf0"))
	var o := body.duplicate()
	o.append(body[0])
	draw_polyline(o, OUTLINE, 3.0, true)
	draw_line(c + Vector2(38 * d, 0), c + Vector2(-22 * d, 0), Color(OUTLINE, 0.6), 2.0, true)
	for k in 3:
		var tx := c.x - d * (48.0 + k * 22.0)
		draw_line(Vector2(tx, c.y - 6 + k * 6), Vector2(tx - d * 14.0, c.y - 6 + k * 6), Color(1, 1, 1, 0.6 - k * 0.15), 3.0)


func _draw_powerup(pu: PowerUp) -> void:
	var p := pu.pos + Vector2(0, sin(time * 2.6 + pu.phase) * 7.0)
	var col: Color = PowerUp.COLORS[pu.kind]
	UiKit.draw_glow(self, p, 70.0, Color(col, 0.45 + 0.15 * sin(time * 4.0 + pu.phase)))
	draw_circle(p, 31.0, Color(1, 1, 1, 0.9))
	draw_circle(p, 28.0, Color(col, 0.25))
	draw_arc(p, 31.0, 0.0, TAU, 32, col.darkened(0.25), 3.5, true)
	PowerUp.draw_icon(self, p, 21.0, pu.kind, time)
	draw_arc(p + Vector2(-6, -6), 20.0, PI * 1.05, PI * 1.5, 8, Color(1, 1, 1, 0.8), 3.0, true)


## A dashed gold line across the world where this run's best distance is.
func _draw_best_line(top: float, bottom: float) -> void:
	var y: float = main.best_line_y()
	if y == INF or y < top or y > bottom:
		return
	var x := 0.0
	while x < Tuning.WORLD_WIDTH:
		draw_line(Vector2(x, y), Vector2(x + 22.0, y), Color(GOLD, 0.9), 5.0, true)
		x += 38.0
	var label: String = main.best_line_label()
	var f := UiKit.font(900)
	var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var r := Rect2(Vector2(16, y - 44), Vector2(w + 26, 38))
	var sb := StyleBoxFlat.new()
	sb.bg_color = GOLD
	sb.set_corner_radius_all(19)
	sb.set_border_width_all(3)
	sb.border_color = OUTLINE
	draw_style_box(sb, r)
	draw_string(f, r.position + Vector2(13, 28), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, OUTLINE)


func _draw_eraser(hz: Hazard, look_at: Vector2) -> void:
	var rect := Rect2(hz.pos - hz.size * 0.5, hz.size)
	var shadow := rect
	shadow.position += Vector2(8, 12)
	draw_rect(shadow, SHADOW)
	draw_style_box(_eraser_box, rect)
	var sleeve := Rect2(rect.position + Vector2(rect.size.x * 0.66, 0), Vector2(rect.size.x * 0.34, rect.size.y))
	draw_style_box(_sleeve_box, sleeve)
	_angry_eyes(rect.position + Vector2(rect.size.x * 0.33, rect.size.y * 0.45), 11.0, 7.5, look_at)


## Cracks across a crumbling island (more as it runs out of time) and a countdown ring.
func _draw_cracks(isl: Island, off: Vector2) -> void:
	var k := clampf(isl.crumble_t / Tuning.CRUMBLE_TIME, 0.0, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = isl.id * 977 + 3
	var n := 3 + int(k * 6.0)
	var col := Color("#3a2a20", 0.75)
	for i in n:
		var p := isl.center + off + Vector2(rng.randf_range(-0.7, 0.7) * isl.half.x, rng.randf_range(-0.6, 0.6) * isl.half.y)
		var a := rng.randf() * TAU
		var pts := PackedVector2Array([p])
		for s in 4:
			a += rng.randf_range(-0.9, 0.9)
			p += Vector2.from_angle(a) * rng.randf_range(14.0, 28.0)
			pts.append(p)
		draw_polyline(pts, col, 3.5, true)
	var e := isl.entry() + off + Vector2(0, 46)
	draw_circle(e, 22.0, Color(1, 1, 1, 0.85))
	draw_arc(e, 22.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - k), 30, Color("#ff6a3d"), 6.0, true)
	UiKit.draw_text(self, str(ceili(Tuning.CRUMBLE_TIME - isl.crumble_t)), e.x, e.y + 9.0, 24, OUTLINE)


## Little arrows either side of a sliding island.
func _draw_slide_arrows(isl: Island) -> void:
	var y := isl.center.y
	var a := 0.55 + 0.35 * sin(time * 4.0)
	for sx in [-1.0, 1.0]:
		var x: float = isl.center.x + sx * (isl.half.x + 22.0)
		var tip := Vector2(x + sx * 16.0, y)
		draw_colored_polygon(PackedVector2Array([tip, Vector2(x, y - 14.0), Vector2(x, y + 14.0)]), Color(GOLD, a))


## A fork lane not taken: the island sinks and fades away.
func _draw_dropped(isl: Island) -> void:
	var k := isl.drop_t
	if k > 1.1:
		return
	var off := Vector2(0.0, k * k * 520.0)
	var a := clampf(1.0 - k, 0.0, 1.0)
	var r := isl.sprite_rect
	if isl.flip:
		draw_set_transform(Vector2(r.end.x, r.position.y) + off, 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect(isl.texture, Rect2(Vector2.ZERO, r.size), false, Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(isl.texture, Rect2(r.position + off, r.size), false, Color(1, 1, 1, a))


## The ghost race: a see-through Inky replaying your best run, with a label.
func _draw_ghost_race(top: float, bottom: float) -> void:
	if main.ghost.is_empty() or main.state != main.State.PLAYING:
		return
	var p: Vector2 = main.ghost_pos()
	if not p.is_finite() or p.y < top - 100.0 or p.y > bottom + 100.0:
		return
	var done: bool = main.ghost_done()
	var a := 0.22 if done else 0.42
	var bob := sin(time * 6.0) * 4.0
	var c := p + Vector2(0, -14.0 + bob)
	var body := Color("#c9b8ff")
	draw_colored_polygon(Shapes.drop(c + Vector2(0, 4), Inky.R + 3.5), Color("#6a5aa8", a))
	draw_colored_polygon(Shapes.drop(c + Vector2(0, 4), Inky.R), Color(body, a))
	for sx in [-1.0, 1.0]:
		draw_circle(c + Vector2(sx * 9.0, -2.0), 5.0, Color(1, 1, 1, a + 0.2))
		draw_circle(c + Vector2(sx * 9.0, -1.0), 2.6, Color("#2a2148", a + 0.2))
	var tag: String = "GHOST FELL HERE" if done else String(main.ghost_label)
	UiKit.draw_text(self, tag, c.x, c.y - Inky.R - 22.0, 20, Color(1, 1, 1, 0.85 if not done else 0.6), 5)


## A lost critter waving for help, or (once rescued) hopping off happily.
func _draw_critter(c) -> void:
	var p: Vector2 = c.pos
	if c.found:
		var k := (time - float(c.found_at)) / 0.9
		if k > 1.0:
			return
		p += Vector2(0, -sin(k * PI) * 90.0 - k * 60.0)
		Stickers.draw(self, p, 0.8 * (1.0 - k * 0.5), c.id, time)
		return
	draw_circle(p + Vector2(0, 30), 26.0, Color(SHADOW, 0.25))
	UiKit.draw_glow(self, p, 90.0, Color(1, 0.85, 0.95, 0.45 + 0.2 * sin(time * 4.0)))
	Stickers.draw(self, p, 1.05, c.id, time + float(c.phase))
	# A little "help!" bubble.
	var b := p + Vector2(42, -62)
	draw_circle(b, 17.0, Color.WHITE)
	draw_arc(b, 17.0, 0.0, TAU, 20, OUTLINE, 2.5, true)
	UiKit.draw_text(self, "!", b.x, b.y + 8.0, 24, Color("#ff5a8a"))


## A gold pennant with a star over the bonus lane of a fork.
func _draw_bonus_flag(at: Vector2) -> void:
	var wave := sin(time * 5.0) * 4.0
	draw_line(at, at + Vector2(0, -70), OUTLINE, 5.0, true)
	var flag := PackedVector2Array([at + Vector2(2, -70), at + Vector2(66, -58 + wave), at + Vector2(2, -42)])
	draw_colored_polygon(flag, GOLD)
	var o := flag.duplicate()
	o.append(flag[0])
	draw_polyline(o, OUTLINE, 3.0, true)
	UiKit.draw_text(self, "★", at.x + 24.0, at.y - 47.0 + wave * 0.5, 22, OUTLINE)
	UiKit.draw_text(self, "BONUS", at.x, at.y + 22.0, 22, GOLD, 6)


## Piano-tile bridges: rows of three glassy tiles. The next row's lit tile pulses, the one
## after shows faintly, later rows are hidden; tapped tiles stay lit, wrong taps crack.
func _draw_bridges(top: float, bottom: float) -> void:
	var cols: Array = main.TILE_COLORS
	var gen: WorldGen = main.gen
	for br in gen.bridges:
		var nxt := int(br.next)
		var done: bool = br.done
		for i in br.rows.size():
			var row: Dictionary = br.rows[i]
			var y: float = row.pos.y
			if y < top - 80.0 or y > bottom + 80.0:
				continue
			for ln in 3:
				var c := Vector2(WorldGen.TILE_X[ln], y)
				var lit: bool = ln == int(row.lane)
				var col: Color = cols[i % cols.size()]
				var size := Vector2(128, 62)
				var fill := Color(1, 1, 1, 0.22)
				var edge := Color(1, 1, 1, 0.55)
				var glow := 0.0
				if lit and row.hit:
					fill = col
					edge = col.darkened(0.45)
					size *= 0.94
					glow = 0.4
				elif lit and not done and i == nxt:
					var pulse := 0.5 + 0.5 * sin(time * 9.0)
					fill = col.lerp(Color.WHITE, 0.15 * pulse)
					edge = Color.WHITE
					glow = 0.55 + 0.35 * pulse
					size *= 1.0 + 0.05 * pulse
				elif lit and not done and i == nxt + 1:
					fill = Color(col, 0.55)
					edge = Color(col.lightened(0.4), 0.8)
				elif int(row.crack) == ln:
					var ck: float = row.crack_t
					fill = Color(1.0, 0.3, 0.35, 0.8 * (1.0 - ck / 0.7))
					edge = Color(0.4, 0.05, 0.1, 1.0 - ck / 0.7)
					c += Vector2(sin(time * 60.0) * 5.0, ck * ck * 120.0)
				elif done:
					fill = Color(1, 1, 1, 0.1)
					edge = Color(1, 1, 1, 0.25)
				var rect := Rect2(c - size * 0.5, size)
				if glow > 0.0:
					UiKit.draw_glow(self, c, size.x * 0.9, Color(col, glow))
				var sh := rect
				sh.position += Vector2(6, 10)
				draw_rect(sh, Color(SHADOW, SHADOW.a * fill.a * 2.0))
				_tile_box.bg_color = fill
				_tile_box.set_corner_radius_all(14)
				_tile_box.set_border_width_all(4)
				_tile_box.border_color = edge
				draw_style_box(_tile_box, rect)
				# A piano-key shine along the top.
				draw_rect(Rect2(rect.position + Vector2(10, 7), Vector2(rect.size.x - 20, 8)), Color(1, 1, 1, 0.35 * fill.a))
				if int(row.crack) == ln:
					draw_line(c + Vector2(-30, -20), c + Vector2(4, 4), edge, 3.0)
					draw_line(c + Vector2(4, 4), c + Vector2(26, -16), edge, 3.0)
					draw_line(c + Vector2(4, 4), c + Vector2(-6, 26), edge, 3.0)
				if lit and not done and i == nxt:
					UiKit.draw_text(self, "TAP", c.x, c.y + 10.0, 26, Color.WHITE, 6)


## Gumdrop: a sugar-coated jelly sweet that swells and shrinks, with an angry face.
func _draw_gumdrop(hz: Hazard, look_at: Vector2) -> void:
	var r := hz.gum_radius()
	var c := hz.pos
	var hues := [Color("#ff5fa8"), Color("#ffb03a"), Color("#7ad94f"), Color("#5fb8ff"), Color("#b07cff")]
	var col: Color = hues[int(absf(hz.home.x * 0.37 + hz.home.y * 0.11)) % hues.size()]
	var big := clampf((r / hz.radius - 0.72) / 0.46, 0.0, 1.0)
	draw_arc(c, hz.radius * 1.25, 0.0, TAU, 40, Color(DANGER, 0.12 + 0.25 * big), 3.0, true)
	draw_set_transform(c + Vector2(6, r * 0.9), 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, r, SHADOW)
	draw_set_transform(Vector2.ZERO)
	# A dome with a flat bottom.
	var pts := PackedVector2Array()
	for k in 25:
		var a := PI + PI * k / 24.0
		pts.append(c + Vector2(cos(a) * r, sin(a) * r * 1.05 + r * 0.35))
	pts.append(c + Vector2(r, r * 0.55))
	pts.append(c + Vector2(-r, r * 0.55))
	draw_colored_polygon(pts, OUTLINE)
	var inner := PackedVector2Array()
	for q in pts:
		inner.append(c + (q - c) * 0.88 + Vector2(0, r * 0.02))
	draw_colored_polygon(inner, col)
	draw_circle(c + Vector2(-r * 0.35, -r * 0.35), r * 0.2, Color(1, 1, 1, 0.55))
	# Sugar crystals.
	for k in 7:
		var sp := c + Vector2(cos(k * 2.3) * r * 0.55, -r * 0.3 + sin(k * 1.7) * r * 0.4)
		draw_rect(Rect2(sp, Vector2(3.5, 3.5)), Color(1, 1, 1, 0.8))
	_angry_eyes(c + Vector2(0, r * 0.05), r * 0.28, r * 0.18, look_at)


## Ghost: a sheet with a wavy hem that fades in and out. A faint dotted ring while gone.
func _draw_ghost(hz: Hazard, look_at: Vector2) -> void:
	var a := hz.ghost_alpha()
	var c := hz.pos + Vector2(0, sin(time * 3.0 + hz.phase) * 5.0)
	var r := hz.radius
	if a < 0.05:
		for k in 16:
			var ang := TAU * k / 16.0 + time * 0.5
			draw_circle(c + Vector2(cos(ang), sin(ang)) * r, 2.5, Color(0.85, 0.9, 1.0, 0.35))
		return
	var flicker := a if a > 0.95 else a * (0.75 + 0.25 * sin(time * 40.0))
	UiKit.draw_glow(self, c, r * 2.4, Color(0.7, 1.0, 0.95, 0.35 * flicker))
	var body := PackedVector2Array()
	for k in 17:
		var ang2 := PI + PI * k / 16.0
		body.append(c + Vector2(cos(ang2), sin(ang2)) * r)
	for k in 9:
		var x := r - 2.0 * r * k / 8.0
		body.append(c + Vector2(x, r * 1.05 + (8.0 if k % 2 == 0 else -2.0) + sin(time * 6.0 + k) * 3.0))
	var o := body.duplicate()
	o.append(body[0])
	draw_colored_polygon(body, Color(0.97, 0.98, 1.0, 0.92 * flicker))
	draw_polyline(o, Color(OUTLINE, flicker), 3.0, true)
	var look := (look_at - c).normalized() * r * 0.08
	for sx in [-1.0, 1.0]:
		draw_set_transform(c + Vector2(sx * r * 0.32, -r * 0.15) + look, 0.0, Vector2(1.0, 1.5))
		draw_circle(Vector2.ZERO, r * 0.13, Color(0.1, 0.08, 0.2, flicker))
		draw_set_transform(Vector2.ZERO)
	draw_arc(c + Vector2(0, r * 0.32), r * 0.16, 0.0, TAU, 14, Color(0.1, 0.08, 0.2, flicker), 3.0, true)
	if a < 1.0:
		var fading := hz.clock < Hazard.GHOST_SOLID + Hazard.GHOST_FADE
		UiKit.draw_text(self, "boo" if fading else "...", c.x, c.y - r - 14.0, 22, Color(1, 1, 1, 0.8 * a))


## Gear: a brass cog spinning on a bolt; its teeth chew up ink.
func _draw_gear(hz: Hazard, look_at: Vector2) -> void:
	var c := hz.pos
	var r := hz.radius
	var teeth := maxi(8, int(r / 5.5))
	var pts := PackedVector2Array()
	for k in teeth * 4:
		var ang := hz.phase + TAU * k / (teeth * 4.0)
		var outer := (k % 4) < 2
		pts.append(c + Vector2.from_angle(ang) * (r if outer else r * 0.8))
	var sh := PackedVector2Array()
	for q in pts:
		sh.append(q + Vector2(6, 9))
	draw_colored_polygon(sh, SHADOW)
	draw_colored_polygon(pts, OUTLINE)
	var inner := PackedVector2Array()
	for q in pts:
		inner.append(c + (q - c) * 0.9)
	draw_colored_polygon(inner, Color("#d9a441"))
	draw_circle(c, r * 0.6, Color("#b8822e"))
	for k in 5:
		var hp := c + Vector2.from_angle(hz.phase + TAU * k / 5.0) * r * 0.42
		draw_circle(hp, r * 0.11, Color("#7a5420"))
	draw_circle(c, r * 0.22, OUTLINE)
	draw_circle(c, r * 0.15, Color("#efe0b8"))
	draw_arc(c, r * 0.68, -2.4, -1.2, 10, Color(1, 1, 1, 0.35), 4.0, true)
	_angry_eyes(c + Vector2(0, -r * 0.02), r * 0.3, r * 0.14, look_at)


## Bolt: a storm cloud. It crackles (a dashed column and sparks), then lightning strikes.
func _draw_bolt(hz: Hazard) -> void:
	var c := hz.pos
	var charge := hz.bolt_charge()
	var striking := hz.bolt_striking()
	var dark := 0.3 if charge < 0.0 and not striking else 0.55
	if charge >= 0.0:
		var blink := 0.5 + 0.5 * sin(time * (14.0 + 20.0 * charge))
		var y := c.y + 26.0
		while y < c.y + hz.reach:
			draw_line(Vector2(c.x, y), Vector2(c.x, minf(y + 16.0, c.y + hz.reach)), Color(1.0, 0.92, 0.4, 0.3 + 0.5 * charge * blink), 4.0)
			y += 28.0
		draw_rect(Rect2(c.x - 26.0, c.y + 20.0, 52.0, hz.reach - 20.0), Color(1.0, 0.95, 0.5, 0.08 + 0.12 * charge))
		for k in 4:
			var sp := c + Vector2(sin(time * 30.0 + k * 1.7) * 34.0, 26.0 + absf(cos(time * 23.0 + k)) * 10.0)
			draw_line(sp, sp + Vector2(sin(time * 50.0 + k) * 8.0, 9.0), Color(1, 1, 0.6, charge), 2.5, true)
	if striking:
		var k2 := (hz.clock - Hazard.BOLT_REST - Hazard.BOLT_CHARGE) / Hazard.BOLT_STRIKE
		var a := 1.0 - k2 * 0.6
		UiKit.draw_glow(self, c + Vector2(0, hz.reach * 0.5), hz.reach * 0.6, Color(1.0, 0.95, 0.5, 0.5 * a))
		var zig := PackedVector2Array([c + Vector2(0, 20)])
		var steps := 9
		for i in range(1, steps + 1):
			var yy := c.y + 20.0 + (hz.reach - 20.0) * i / steps
			var jag := 0.0 if i == steps else (18.0 if i % 2 == 0 else -18.0) * (0.6 + 0.4 * sin(time * 60.0 + i))
			zig.append(Vector2(c.x + jag, yy))
		draw_polyline(zig, Color(1.0, 0.85, 0.2, a), 16.0, true)
		draw_polyline(zig, Color(1, 1, 0.92, a), 7.0, true)
		draw_circle(Vector2(c.x, c.y + hz.reach), 26.0 * a, Color(1, 1, 0.8, 0.6 * a))
	# The cloud.
	var cc := Color(0.42, 0.45, 0.62).lerp(Color(0.25, 0.26, 0.4), dark)
	for pass_i in 3:
		for k in 5:
			var off := Vector2(-40.0 + k * 20.0, (-8.0 if k % 2 == 1 else 4.0))
			var rr := 28.0 - absf(k - 2) * 3.0
			match pass_i:
				0:
					draw_circle(c + off + Vector2(4, 8), rr - 2.0, SHADOW)
				1:
					draw_circle(c + off, rr, OUTLINE)
				2:
					draw_circle(c + off, rr - 3.0, cc)
	for sx in [-1.0, 1.0]:
		var e := c + Vector2(sx * 12.0, 0.0)
		draw_line(e + Vector2(-7 * sx, -7), e + Vector2(6 * sx, -3), OUTLINE, 3.0, true)
		draw_circle(e + Vector2(0, 3), 4.0, Color(1, 1, 0.7) if charge >= 0.0 or striking else Color.WHITE)


## Planet: a little ringed world with moons orbiting it (dotted orbits show their paths).
func _draw_planet(hz: Hazard, look_at: Vector2) -> void:
	var c := hz.pos
	var r := hz.radius
	for m in hz.moons:
		var arm: float = m.arm
		var n := int(arm / 7.0)
		for k in n:
			draw_circle(c + Vector2.from_angle(TAU * k / n) * arm, 2.0, Color(0.85, 0.8, 1.0, 0.35))
	UiKit.draw_glow(self, c, r * 2.6, Color(0.7, 0.5, 1.0, 0.35))
	# Ring behind, the planet, ring in front.
	draw_set_transform(c, -0.35, Vector2(1.0, 0.32))
	draw_arc(Vector2.ZERO, r * 1.7, PI, TAU, 24, OUTLINE, 9.0, true)
	draw_arc(Vector2.ZERO, r * 1.7, PI, TAU, 24, Color("#ffd86b"), 5.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_circle(c, r + 3.0, OUTLINE)
	draw_circle(c, r, Color("#8a5cf0"))
	draw_arc(c, r * 0.7, 0.3, 1.4, 10, Color("#b48cff"), r * 0.25, true)
	draw_circle(c + Vector2(-r * 0.35, -r * 0.35), r * 0.22, Color(1, 1, 1, 0.4))
	_angry_eyes(c + Vector2(0, r * 0.05), r * 0.3, r * 0.17, look_at)
	draw_set_transform(c, -0.35, Vector2(1.0, 0.32))
	draw_arc(Vector2.ZERO, r * 1.7, 0.0, PI, 24, OUTLINE, 9.0, true)
	draw_arc(Vector2.ZERO, r * 1.7, 0.0, PI, 24, Color("#ffd86b"), 5.0, true)
	draw_set_transform(Vector2.ZERO)
	var mp := hz.moon_points()
	for i in mp.size():
		var mr: float = hz.moons[i].r
		var p: Vector2 = mp[i]
		draw_circle(p, mr + 3.0, OUTLINE)
		draw_circle(p, mr, Color("#e6e2f2"))
		draw_circle(p + Vector2(mr * 0.3, -mr * 0.2), mr * 0.28, Color("#b9b2cf"))
		draw_circle(p + Vector2(-mr * 0.35, mr * 0.3), mr * 0.18, Color("#b9b2cf"))


func _angry_eyes(c: Vector2, spread: float, r: float, look_at: Vector2) -> void:
	var look := (look_at - c).normalized() * r * 0.35
	for sx in [-1.0, 1.0]:
		var e: Vector2 = c + Vector2(spread * sx, 0)
		draw_circle(e, r, Color.WHITE)
		draw_circle(e + look, r * 0.5, Color("#1b1b2f"))
		draw_line(e + Vector2(-r * 1.1 * sx, -r * 1.3), e + Vector2(r * 0.9 * sx, -r * 0.7), OUTLINE, 3.0, true)


func _draw_pen(track: Track, gen: WorldGen, target_id: int) -> void:
	var end := track.end_point()
	var drawing: bool = main.drawing
	if not drawing:
		var hint: float = main.nib_hint
		var pulse := 0.5 + 0.5 * sin(time * 7.0)
		draw_arc(end, 22.0 + 14.0 * pulse + 24.0 * hint, 0.0, TAU, 36, Color(GOLD, 1.0 - 0.6 * pulse), 5.0, true)
		draw_circle(end, 13.0, INK_DARK)
		draw_circle(end, 7.5, GOLD)
	if main.show_guide():
		var isl := gen.get_island(target_id)
		if isl == null:
			return
		var b := isl.entry()
		var steps := maxi(2, int(end.distance_to(b) / 28.0))
		for s in range(1, steps):
			draw_circle(end.lerp(b, float(s) / steps), 4.5, Color(1, 1, 1, 0.9))
		var f := fposmod(time * 0.75, 1.0)
		var hand := end.lerp(b, smoothstep(0.0, 0.85, f))
		var a := 1.0 - smoothstep(0.85, 1.0, f)
		draw_circle(hand, 22.0, Color(1, 1, 1, 0.85 * a))
		draw_arc(hand, 22.0, 0.0, TAU, 28, Color(OUTLINE, a), 3.0, true)
