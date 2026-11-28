extends Control
## Inside a world house: a cut-away with three floors of level doors and the boss door
## in the attic. Inky waits by the next level's open, glowing door. Tap any open door:
## Inky runs (or hops floors) to it and steps through into the level.
##
## Coming back from a won level, Inky pops out of that door, the stars fly onto it and,
## on a first win, the next door unlocks and creaks open. With the NEXT button Inky then
## walks straight into it. Once only the boss is left, its door rattles and eyes peek out.

## Width (in Blender units) of the house's walls; the screen always shows all of it.
const WALL_SPAN := 7.9
const RUN_SPEED := 520.0
const BOSS := 9

var world := 0
var inside := {}
var art := {}
var tex: Texture2D
var open_tex: Texture2D
var boss_open_tex: Texture2D
var boss_leaf_tex: Texture2D
var doors: Array[Dictionary] = []
var s := 1.0
var origin := Vector2.ZERO
var safe_top := 0.0
var sky: SkyView
var weather: Weather
var house_layer: HouseLayer
var layer: DoorLayer
var fx_layer: FxLayer
var inky: Inky
var inky_door := 0
var inky_scale := 1.0
var busy := false
var unlocked := 1
var t := 0.0
var toast := ""
var toast_t := 0.0
## Door being walked into (drawn open).
var opening := -1
## Door Inky is stepping out of (drawn open) during the return animation.
var exit_door := -1
## Door shown as still locked until its unlock moment.
var hold_door := -1
## Door -> time it swung open (for the pop-in of its glowing doorway).
var reveal := {}
## Door -> stars shown while stars are flying in.
var star_show := {}
var _skip_to := 0


func _ready() -> void:
	safe_top = UiKit.safe_top(get_viewport())
	Music.play("houses")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.make_theme()
	world = clampi(Session.world, 0, Worlds.LIST.size() - 1)
	unlocked = Save.unlocked_level()
	art = HouseArt.world(Worlds.id(world))
	inside = art.get("inside", {})
	tex = HouseArt.texture(String(inside["file"]))
	open_tex = HouseArt.texture(String(art["open"]["file"]))
	boss_open_tex = HouseArt.texture(String(art["boss_open"]["file"]))
	boss_leaf_tex = HouseArt.texture(String(art["boss_closed"]["file"]))

	sky = SkyView.new()
	var sk := Worlds.sky(world, 0)
	sky.set_colors(sk[0], sk[1])
	add_child(sky)
	weather = Weather.new()
	weather.set_state(String(Worlds.info(world)["weather"]), 0.0)
	add_child(weather)
	house_layer = HouseLayer.new()
	house_layer.screen = self
	house_layer.material = UiKit.watercolor()
	add_child(house_layer)
	layer = DoorLayer.new()
	layer.screen = self
	add_child(layer)
	inky = Inky.new()
	layer.add_child(inky)
	fx_layer = FxLayer.new()
	fx_layer.screen = self
	add_child(fx_layer)
	var back := UiKit.secondary_button("<", 44)
	back.position = Vector2(22, safe_top + 30.0)
	back.size = Vector2(90, 84)
	back.pressed.connect(_back)
	add_child(back)
	_layout()
	resized.connect(_layout)
	inky_door = _start_door()
	inky.reset(_inky_spot(inky_door))
	inky.dir = Vector2.RIGHT
	var r := Session.last_result
	var auto := Session.auto_next
	Session.last_result = {}
	Session.auto_next = false
	if not r.is_empty() and Levels.world_of(int(r["level"])) == world:
		_play_return(r, auto)


func _layout() -> void:
	var vs := get_viewport_rect().size
	var ts := Vector2(tex.get_size())
	var ppu := float(inside.get("ppu", 128.0))
	var top := safe_top + 175.0
	var avail := vs.y - top - 20.0
	s = minf(avail / ts.y, (vs.x - 8.0) / (WALL_SPAN * ppu))
	var middle := HouseArt.v2(inside["doors"][1]["bottom"])
	# Stand the house on the bottom edge; any spare height becomes sky under the title.
	origin = Vector2(vs.x * 0.5 - middle.x * s, top + maxf(0.0, avail - ts.y * s + 26.0))
	doors.clear()
	for i in (inside["doors"] as Array).size():
		var d: Dictionary = inside["doors"][i]
		doors.append({
			"bottom": origin + HouseArt.v2(d["bottom"]) * s,
			"top": origin + HouseArt.v2(d["top"]) * s,
			"walk": origin + HouseArt.v2(d["walk"]) * s,
			"w": float(d["w"]) * s,
		})
	inky_scale = clampf(s * 1.6, 0.8, 1.4)
	inky.scale = Vector2.ONE * inky_scale
	if not busy:
		inky.position = _inky_spot(inky_door)


func level_of(i: int) -> int:
	return world * Levels.BOSS_EVERY + i + 1


func is_open(i: int) -> bool:
	return level_of(i) <= unlocked


## Door Inky waits at: the next level to play, or the boss door once all are done.
func _start_door() -> int:
	return clampi(unlocked - world * Levels.BOSS_EVERY - 1, 0, BOSS)


func current_door() -> int:
	var i := unlocked - world * Levels.BOSS_EVERY - 1
	return i if i >= 0 and i <= BOSS else -1


## How door i looks right now: "portal" (open, glowing), "tease" (boss door, closed and
## rattling), "locked", or "done" (closed, played before).
func door_mode(i: int) -> String:
	if i == opening or i == exit_door:
		return "portal"
	if not is_open(i) or i == hold_door:
		return "locked"
	if i == current_door():
		return "tease" if i == BOSS else "portal"
	return "done"


## Rattle of the boss door: [x offset, rotation].
func boss_rattle() -> Array:
	var c := fposmod(t, 3.2)
	if c > 0.55:
		return [0.0, 0.0]
	var k := sin(c / 0.55 * PI)
	return [sin(t * 62.0) * 3.0 * k, sin(t * 47.0) * 0.035 * k]


func star_pos(i: int, si: int) -> Vector2:
	var d: Dictionary = doors[i]
	var k := clampf(s / 0.7, 0.6, 1.4)
	return Vector2(d["bottom"].x + (si - 1) * 22.0 * k, d["top"].y - 4.0 * k - (5.0 * k if si == 1 else 0.0))


## Where Inky stands next to door i (to its left, on the floor in front of the wall).
func _inky_spot(i: int) -> Vector2:
	var d: Dictionary = doors[i]
	var p: Vector2 = d["walk"] - Vector2(float(d["w"]) * 0.95, 0.0)
	return p - Vector2(0, (Inky.R + 4.0) * inky_scale)


func _door_in(i: int) -> Vector2:
	var d: Dictionary = doors[i]
	return d["bottom"] - Vector2(0, (d["bottom"].y - d["top"].y) * 0.4)


func _process(delta: float) -> void:
	t += delta
	inky.advance(delta)
	weather.advance(delta, 0.0)
	toast_t = maxf(0.0, toast_t - delta)
	fx_layer.tick(delta)
	house_layer.queue_redraw()
	layer.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if busy:
			if _skip_to > 0:
				var n := _skip_to
				_skip_to = 0
				Session.play_level(n)
			return
		var p := (event as InputEventMouseButton).position
		if p.y < safe_top + 130.0 and p.x < 140.0:
			return
		var i := _door_at(p)
		if i >= 0:
			_pick(i)


func _door_at(p: Vector2) -> int:
	for i in doors.size():
		var d: Dictionary = doors[i]
		var b: Vector2 = d["bottom"]
		var tp: Vector2 = d["top"]
		var hw := float(d["w"]) * 0.5 + 14.0
		if Rect2(b.x - hw, tp.y - 30.0, hw * 2.0, b.y - tp.y + 50.0).has_point(p):
			return i
	return -1


func _pick(i: int) -> void:
	if not is_open(i):
		layer.nope(i)
		Save.vibrate(30)
		toast = "Finish level %d first!" % unlocked
		toast_t = 1.8
		return
	busy = true
	Save.vibrate(15)
	var tw := create_tween()
	_move_inky(tw, i)
	_enter_door(tw, i)


## Adds Inky's trip to door i to the tween: a run along the floor, or a hop between floors.
func _move_inky(tw: Tween, i: int) -> void:
	var goal := _inky_spot(i)
	var from := _inky_spot(inky_door)
	inky_door = i
	if absf(goal.y - from.y) < 4.0:
		var dist := absf(goal.x - from.x)
		if dist > 2.0:
			tw.tween_callback(func() -> void:
				inky.dir = Vector2.RIGHT if goal.x > from.x else Vector2.LEFT
				inky.run())
			tw.tween_property(inky, "position", goal, dist / RUN_SPEED)
	else:
		tw.tween_callback(func() -> void:
			inky.dir = Vector2.RIGHT if goal.x > from.x else Vector2.LEFT
			inky.cheer())
		var hop := func(k: float) -> void:
			inky.position = from.lerp(goal, k) + Vector2(0, -sin(k * PI) * (140.0 + absf(goal.y - from.y) * 0.35))
		tw.tween_method(hop, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		inky.mode = Inky.Mode.IDLE
		inky.dir = Vector2.RIGHT)


## Adds "the door swings open and Inky steps through" to the tween, then starts the level.
func _enter_door(tw: Tween, i: int) -> void:
	tw.tween_callback(func() -> void:
		opening = i
		reveal[i] = t
		inky.dir = Vector2.UP
		if i == BOSS:
			fx_layer.burst(_door_in(i), Color("#ff5a6a"), true)
			Save.vibrate(40))
	tw.tween_interval(0.18)
	tw.set_parallel(true)
	tw.tween_property(inky, "position", _door_in(i), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(inky, "scale", Vector2.ONE * inky_scale * 0.35, 0.32)
	tw.tween_property(inky, "modulate:a", 0.0, 0.32)
	tw.set_parallel(false)
	tw.tween_callback(func() -> void: Session.play_level(level_of(i)))


## Back from a won level: Inky steps out, the stars fly onto the door and, on a first win,
## the next door unlocks. With auto, Inky then goes straight into the next level.
func _play_return(r: Dictionary, auto: bool) -> void:
	var i := int(r["level"]) - world * Levels.BOSS_EVERY - 1
	if i < 0 or i > BOSS:
		return
	var stars := int(r["stars"])
	var prev := int(r["prev"])
	var j := i + 1 if bool(r["first"]) and i < BOSS else -1
	busy = true
	exit_door = i
	hold_door = j
	reveal[i] = t
	star_show[i] = prev
	inky_door = i
	inky.position = _door_in(i)
	inky.scale = Vector2.ONE * inky_scale * 0.35
	inky.modulate.a = 0.0
	inky.dir = Vector2.DOWN
	var next_door := i + 1 if auto and i < BOSS else -1
	if next_door >= 0:
		_skip_to = level_of(next_door)
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.set_parallel(true)
	tw.tween_property(inky, "position", _inky_spot(i), 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(inky, "scale", Vector2.ONE * inky_scale, 0.38)
	tw.tween_property(inky, "modulate:a", 1.0, 0.2)
	tw.set_parallel(false)
	tw.tween_callback(func() -> void:
		exit_door = -1
		inky.dir = Vector2.RIGHT
		inky.cheer()
		for k in stars:
			fx_layer.fly_star(inky.position + Vector2(0, -30), i, k, 0.08 + k * 0.24, k >= prev))
	tw.tween_interval(0.3 + stars * 0.24 + 0.35)
	if j >= 0:
		tw.tween_callback(func() -> void:
			hold_door = -1
			reveal[j] = t
			fx_layer.lock_pop(_door_in(j) + Vector2(0, 10))
			fx_layer.burst(_door_in(j), Color("#7ff0e0"), true)
			Save.vibrate(40))
		tw.tween_interval(0.55)
	if next_door >= 0:
		_move_inky(tw, next_door)
		tw.tween_callback(func() -> void: _skip_to = 0)
		_enter_door(tw, next_door)
	else:
		if j >= 0:
			_move_inky(tw, j)
		tw.tween_callback(func() -> void: busy = false)


func _back() -> void:
	if busy:
		return
	Session.open_levels(world)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


## The cut-away picture and the door sprites (open doorways, the rattling boss door),
## drawn through the watercolour material.
class HouseLayer:
	extends Control

	var screen

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var sc: float = screen.s
		var tex: Texture2D = screen.tex
		draw_texture_rect(tex, Rect2(screen.origin, Vector2(tex.get_size()) * sc), false)
		for i in screen.doors.size():
			var mode: String = screen.door_mode(i)
			var b: Vector2 = screen.doors[i]["bottom"]
			var boss: bool = i == screen.BOSS
			if mode == "portal":
				var key := "boss_open" if boss else "open"
				var otex: Texture2D = screen.boss_open_tex if boss else screen.open_tex
				var anchor := HouseArt.v2(screen.art[key]["anchor"])
				var k := 1.0
				if screen.reveal.has(i):
					k = clampf((float(screen.t) - float(screen.reveal[i])) / 0.35, 0.0, 1.0)
				var pop := Vector2(1.0, 0.75 + 0.25 * _back_out(k))
				var w := float(screen.doors[i]["w"])
				var pulse := 0.5 + 0.5 * sin(float(screen.t) * 3.0)
				UiKit.draw_glow(self, b - Vector2(0, w * 0.9), w * (1.5 + 0.15 * pulse), Color(0.6, 1.0, 0.95, 0.35 * k))
				draw_set_transform(b, 0.0, pop)
				draw_texture_rect(otex, Rect2(-anchor * sc, Vector2(otex.get_size()) * sc), false, Color(1, 1, 1, k))
				draw_set_transform_matrix(Transform2D.IDENTITY)
			elif mode == "tease":
				var rr: Array = screen.boss_rattle()
				var anchor2 := HouseArt.v2(screen.art["boss_closed"]["anchor"])
				var ltex: Texture2D = screen.boss_leaf_tex
				draw_set_transform(b + Vector2(rr[0], 0), rr[1], Vector2.ONE)
				draw_texture_rect(ltex, Rect2(-anchor2 * sc, Vector2(ltex.get_size()) * sc), false)
				draw_set_transform_matrix(Transform2D.IDENTITY)

	func _back_out(k: float) -> float:
		var c := 1.9
		var x := k - 1.0
		return 1.0 + (c + 1.0) * x * x * x + c * x * x


## Numbers, stars, locks, the boss's banner and peeking eyes, and the title.
class DoorLayer:
	extends Control

	var screen
	var shake := {}

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func nope(i: int) -> void:
		shake[i] = 0.45

	func _draw() -> void:
		for k in shake.keys():
			shake[k] = maxf(0.0, float(shake[k]) - get_process_delta_time())
		for i in screen.doors.size():
			_door(i)
		_header()

	func _door(i: int) -> void:
		var sc: float = screen.s
		var tt: float = screen.t
		var d: Dictionary = screen.doors[i]
		var b: Vector2 = d["bottom"]
		var tp: Vector2 = d["top"]
		var w: float = d["w"]
		var h := b.y - tp.y
		var n: int = screen.level_of(i)
		var boss: bool = i == screen.BOSS
		var mode: String = screen.door_mode(i)
		var jig := sin(tt * 55.0) * 7.0 * float(shake.get(i, 0.0))
		var k := clampf(sc / 0.7, 0.6, 1.4)
		if mode == "locked":
			var veil := PackedVector2Array()
			var r := w * 0.5
			veil.append(b + Vector2(-r, 0))
			veil.append(b + Vector2(r, 0))
			for s2 in 13:
				var a := PI * s2 / 12.0
				veil.append(tp + Vector2(0, r) + Vector2(cos(a) * r, -sin(a) * r))
			draw_colored_polygon(veil, Color(0.1, 0.06, 0.2, 0.38))
			UiKit.draw_lock(self, Vector2(b.x + jig, b.y - h * 0.5), 19.0 * k)
			UiKit.draw_text(self, str(n), b.x + jig, b.y - h * 0.8 + 10.0 * k, int(28 * k), Color(1, 1, 1, 0.75), int(8 * k))
		elif mode == "tease":
			_eyes(b, h, w, k)
			UiKit.draw_text(self, str(n), b.x + float(screen.boss_rattle()[0]), b.y - h * 0.22, int(40 * k), Color("#fff1c9"), int(11 * k))
		else:
			var col := Color.WHITE if mode == "portal" else Color("#fff1c9")
			UiKit.draw_text(self, str(n), b.x + jig, b.y - h * 0.64 + 16.0 * k, int(44 * k), col, int(12 * k))
		if mode == "done" or (mode == "portal" and screen.star_show.has(i)):
			var got: int = screen.star_show.get(i, Save.stars_for(n))
			for si in 3:
				UiKit.draw_star_badge(self, screen.star_pos(i, si), 9.0 * k, si < got)
		if boss:
			_boss_banner(b, tp, k, n, mode == "tease")

	## Two angry eyes peeking out of a slot in the boss door now and then.
	func _eyes(b: Vector2, h: float, w: float, k: float) -> void:
		var tt: float = screen.t
		var c := fposmod(tt, 3.2)
		var a := clampf((c - 0.9) / 0.25, 0.0, 1.0) * clampf((2.7 - c) / 0.25, 0.0, 1.0)
		var rr: Array = screen.boss_rattle()
		var at := b + Vector2(float(rr[0]), -h * 0.6)
		draw_set_transform(at, 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, w * 0.36, Color(0.05, 0.02, 0.1, 0.55 + 0.4 * a))
		draw_set_transform_matrix(Transform2D.IDENTITY)
		if a <= 0.0:
			return
		var look := sin(tt * 1.7) * w * 0.05
		var blink := 1.0 if absf(c - 1.9) > 0.07 else 0.15
		var boss_col: Color = Levels.boss(screen.level_of(screen.BOSS))["body"]
		for sx in [-1.0, 1.0]:
			var e: Vector2 = at + Vector2(sx * w * 0.15 + look, 0)
			UiKit.draw_glow(self, e, w * 0.2, Color(1.0, 0.3, 0.3, 0.6 * a))
			draw_set_transform(e, 0.0, Vector2(1.0, blink))
			draw_circle(Vector2.ZERO, w * 0.075, Color(1.0, 0.95, 0.6, a))
			draw_circle(Vector2(look * 0.3, 0), w * 0.035, Color(boss_col.darkened(0.4), a))
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_line(e + Vector2(-sx * w * 0.1, -w * 0.11), e + Vector2(sx * w * 0.06, -w * 0.06),
				Color(0.05, 0.02, 0.1, a), 3.0 * k, true)

	func _boss_banner(b: Vector2, tp: Vector2, k: float, n: int, angry: bool) -> void:
		var name := String(Levels.boss(n)["name"])
		var f := UiKit.font(900)
		var fs := int(26 * k)
		var tw := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var cy := tp.y - 48.0 * k
		var wob := sin(float(screen.t) * 9.0) * 2.0 if angry else 0.0
		var r := Rect2(b.x - tw * 0.5 - 22.0 * k, cy - 22.0 * k + wob, tw + 44.0 * k, 42.0 * k)
		var tail := 16.0 * k
		for sx in [-1.0, 1.0]:
			var ex: float = b.x + sx * (r.size.x * 0.5)
			var pts := PackedVector2Array([Vector2(ex, r.position.y + 8 * k), Vector2(ex + sx * tail * 2.0, r.position.y + 8 * k),
				Vector2(ex + sx * tail, r.get_center().y + 6 * k), Vector2(ex + sx * tail * 2.0, r.end.y + 8 * k), Vector2(ex, r.end.y + 8 * k)])
			draw_colored_polygon(pts, Color("#b83a4a").darkened(0.25))
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#d9475a")
		box.set_corner_radius_all(int(10 * k))
		box.set_border_width_all(int(4 * k))
		box.border_color = UiKit.INK_DARK
		draw_style_box(box, r)
		UiKit.draw_text(self, name, b.x, r.position.y + 31.0 * k, fs, Color.WHITE, int(6 * k))

	func _header() -> void:
		var top: float = screen.safe_top
		var info := Worlds.info(screen.world)
		var title := String(info["title"])
		var fs := 60
		while fs > 36 and UiKit.font(900).get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 260.0:
			fs -= 2
		UiKit.draw_text(self, title, size.x * 0.5, top + 92.0, fs, Color.WHITE, 16)
		var got := 0
		var w: int = screen.world
		for n in range(w * Levels.BOSS_EVERY + 1, (w + 1) * Levels.BOSS_EVERY + 1):
			got += Save.stars_for(n)
		UiKit.draw_star_badge(self, Vector2(size.x * 0.5 - 56.0, top + 136.0), 13.0, true)
		UiKit.draw_text(self, "%d / %d" % [got, Levels.BOSS_EVERY * 3], size.x * 0.5 + 20.0, top + 148.0, 32, Color.WHITE, 9)


## Flying stars, sparkle bursts, popping padlocks and the hint toast (above Inky).
class FxLayer:
	extends Control

	var screen
	var flyers: Array[Dictionary] = []
	var bursts: Array[Dictionary] = []
	var locks: Array[Dictionary] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func fly_star(from: Vector2, door: int, slot: int, delay: float, fresh: bool) -> void:
		flyers.append({"from": from, "door": door, "slot": slot, "t0": float(screen.t) + delay, "dur": 0.5,
			"fresh": fresh, "landed": false})

	func burst(at: Vector2, col: Color, big: bool) -> void:
		var bits: Array[Vector2] = []
		var n := 16 if big else 9
		for i in n:
			var a := TAU * i / float(n) + randf() * 0.3
			bits.append(Vector2(cos(a), sin(a)) * randf_range(0.7, 1.0))
		bursts.append({"p": at, "t0": float(screen.t), "col": col, "big": big, "bits": bits})

	func lock_pop(at: Vector2) -> void:
		locks.append({"p": at, "t0": float(screen.t)})

	func tick(_delta: float) -> void:
		var now: float = screen.t
		for f in flyers:
			if not f["landed"] and now >= float(f["t0"]) + float(f["dur"]):
				f["landed"] = true
				var door: int = f["door"]
				screen.star_show[door] = maxi(int(screen.star_show.get(door, 0)), int(f["slot"]) + 1)
				burst(screen.star_pos(door, f["slot"]), UiKit.GOLD, bool(f["fresh"]))
				Save.vibrate(12)
		flyers = flyers.filter(func(f: Dictionary) -> bool: return not f["landed"])
		bursts = bursts.filter(func(b: Dictionary) -> bool: return now - float(b["t0"]) < 0.6)
		locks = locks.filter(func(l: Dictionary) -> bool: return now - float(l["t0"]) < 1.0)
		queue_redraw()

	func _draw() -> void:
		var now: float = screen.t
		var k := clampf(float(screen.s) / 0.7, 0.6, 1.4)
		for f in flyers:
			var u := (now - float(f["t0"])) / float(f["dur"])
			if u < 0.0:
				continue
			var to: Vector2 = screen.star_pos(f["door"], f["slot"])
			var from: Vector2 = f["from"]
			var e := u * u * (3.0 - 2.0 * u)
			var p := from.lerp(to, e) + Vector2(0, -sin(u * PI) * 90.0)
			var sz := 9.0 * k * (1.0 + 0.8 * sin(u * PI))
			UiKit.draw_glow(self, p, sz * 3.0, Color(1.0, 0.9, 0.4, 0.6))
			UiKit.draw_star_badge(self, p, sz, true)
		for b in bursts:
			var u := (now - float(b["t0"])) / 0.6
			var col: Color = b["col"]
			var reach := (90.0 if b["big"] else 45.0) * k
			for v in b["bits"]:
				var bv: Vector2 = v
				var c: Vector2 = b["p"] + bv * reach * sqrt(u)
				UiKit.draw_star(self, c, 7.0 * k * (1.0 - u), Color(col, 1.0 - u))
			if b["big"]:
				UiKit.draw_glow(self, b["p"], reach * (0.6 + u), Color(col, 0.6 * (1.0 - u)))
		for l in locks:
			var u := now - float(l["t0"])
			var p: Vector2 = l["p"] + Vector2(70.0 * u, -260.0 * u + 700.0 * u * u)
			draw_set_transform(p, u * 8.0, Vector2.ONE * (1.0 + 0.4 * sin(minf(u / 0.2, 1.0) * PI)))
			UiKit.draw_lock(self, Vector2.ZERO, 19.0 * k)
			draw_set_transform_matrix(Transform2D.IDENTITY)
		if screen.toast_t > 0.0:
			var a := clampf(float(screen.toast_t) / 0.3, 0.0, 1.0)
			var r := Rect2(size.x * 0.5 - 250.0, size.y - 150.0, 500.0, 84.0)
			UiKit.draw_plate(self, r, Color(UiKit.CREAM, a))
			UiKit.draw_text(self, screen.toast, size.x * 0.5, r.position.y + 56.0, 36, Color(UiKit.INK_DARK, a), 0)
