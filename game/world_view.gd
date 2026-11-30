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
				_:
					_draw_eraser(hz, inky_pos)
	if playing:
		_draw_pen(track, gen, target_id)


func _draw_sprite_island(isl: Island, is_target: bool) -> void:
	var r := isl.sprite_rect
	if isl.flip:
		# Mirror in place: a negative-size rect would be drawn shifted by its width.
		draw_set_transform(Vector2(r.end.x, r.position.y), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect(isl.texture, Rect2(Vector2.ZERO, r.size), false)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(isl.texture, r, false)
	var w := Worlds.info(isl.world)
	var band: Color = w["band"]
	var dash: Color = w["road"]
	draw_polyline(isl.road, band, 34.0, true)
	for k in range(0, isl.road.size() - 1, 2):
		draw_line(isl.road[k], isl.road[k + 1], dash, 4.5, true)
	_draw_pad(isl, is_target, dash)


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
	Shop.draw_track(self, run, "track_gold" if main.golden_t > 0.0 else track_id, time)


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
	var label := "BEST %d m" % int(main.best_at_start)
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
