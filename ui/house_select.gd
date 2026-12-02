extends Control
## World select: one floating house per world. Swipe left or right to browse the houses;
## a house opens once the boss of the world before it is beaten. Tap an open house (or
## its ENTER plaque) to go inside and pick one of its ten levels.
## Right after a boss falls, this screen celebrates: it slides to the new house, the
## padlock pops off and its windows light up.

const SWIPE_START := 22.0
const CELEBRATE_SLIDE := 0.7
const CELEBRATE_POP := 1.6
const CELEBRATE_DONE := 2.8

var sky: SkyView
var weather: Weather
var art: ArtLayer
var deck: Deck
var safe_top := 0.0
## Scroll position in pages (fractional while dragging or settling).
var pos := 0.0
var target := 0
var t := 0.0
## World being unlocked by the celebration (-1: none) and the time since its lock popped.
var unlock_w := -1
var unlock_t := -1.0
var _celebrate_clock := -1.0
var _press := false
var _press_at := Vector2.ZERO
var _press_pos := 0.0
var _dragging := false
var _last_x := 0.0
var _vel := 0.0
var _weather_world := -1
var _leaving := false


func _ready() -> void:
	safe_top = UiKit.safe_top(get_viewport())
	Music.play("houses")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.make_theme()
	sky = SkyView.new()
	add_child(sky)
	weather = Weather.new()
	add_child(weather)
	art = ArtLayer.new()
	art.screen = self
	art.material = UiKit.watercolor()
	add_child(art)
	deck = Deck.new()
	deck.screen = self
	add_child(deck)
	var back := UiKit.secondary_button("<", 44)
	back.position = Vector2(22, safe_top + 30.0)
	back.size = Vector2(90, 84)
	back.pressed.connect(func() -> void:
		if _celebrate_clock < 0.0:
			Session.open_play())
	add_child(back)
	target = clampi(Session.world, 0, Worlds.LIST.size() - 1)
	var cw := Session.celebrate_world
	Session.celebrate_world = -1
	if cw > 0 and cw < Worlds.LIST.size():
		unlock_w = cw
		target = cw - 1
		_celebrate_clock = 0.0
	pos = target


static func is_open(w: int) -> bool:
	return Save.unlocked_level() > w * Levels.BOSS_EVERY


## Open as shown right now (the house being unlocked stays shut until its lock pops).
func shown_open(w: int) -> bool:
	if w == unlock_w and unlock_t < 0.0:
		return false
	return is_open(w)


## How lit a house's windows are (0 for locked houses).
func lights(w: int) -> float:
	if w == unlock_w:
		return clampf(unlock_t / 0.9, 0.0, 1.0) if unlock_t >= 0.0 else 0.0
	return 1.0 if is_open(w) else 0.0


## Where card w's house is drawn: {"tex", "rect", "scale"}, or {} without art.
func house_geom(w: int) -> Dictionary:
	var a := HouseArt.world(Worlds.id(w))
	if not a.has("house"):
		return {}
	var vs := get_viewport_rect().size
	var top := safe_top + 330.0
	var area_h := vs.y - 300.0 - top
	var tex := HouseArt.texture(String(a["house"]["file"]))
	var ts := Vector2(tex.get_size())
	var s := minf((vs.x - 24.0) / ts.x, area_h / ts.y)
	if w == deck.pressed_w:
		s *= 1.0 + 0.12 * clampf(deck.press_t / 0.3, 0.0, 1.0)
	var jig := sin(t * 55.0) * 10.0 * float(deck.shake.get(w, 0.0))
	var center := Vector2(vs.x * 0.5 + (w - pos) * vs.x + jig, top + area_h * 0.5 + sin(t * 1.6 + w) * 9.0)
	return {"tex": tex, "rect": Rect2(center - ts * s * 0.5, ts * s), "scale": s, "fx": a["house"].get("fx", [])}


func _process(delta: float) -> void:
	t += delta
	if _celebrate_clock >= 0.0:
		_celebrate(delta)
	if not _dragging:
		pos = lerpf(pos, float(target), 1.0 - exp(-(6.0 if _celebrate_clock >= 0.0 else 11.0) * delta))
		if absf(pos - target) < 0.001:
			pos = target
	var i := clampi(floori(pos), 0, Worlds.LIST.size() - 1)
	var j := clampi(i + 1, 0, Worlds.LIST.size() - 1)
	var f := clampf(pos - i, 0.0, 1.0)
	var a := Worlds.sky(i, 0)
	var b := Worlds.sky(j, 0)
	sky.set_colors((a[0] as Color).lerp(b[0], f), (a[1] as Color).lerp(b[1], f))
	var near := clampi(roundi(pos), 0, Worlds.LIST.size() - 1)
	if near != _weather_world:
		_weather_world = near
		weather.set_state(String(Worlds.info(near)["weather"]), 0.0)
	weather.advance(delta, 0.0)
	deck.tick(delta)
	art.queue_redraw()


func _celebrate(delta: float) -> void:
	var before := _celebrate_clock
	_celebrate_clock += delta
	if before < CELEBRATE_SLIDE and _celebrate_clock >= CELEBRATE_SLIDE:
		target = unlock_w
	if before < CELEBRATE_POP and _celebrate_clock >= CELEBRATE_POP:
		unlock_t = 0.0
		Save.vibrate(70)
		var g := house_geom(unlock_w)
		if not g.is_empty():
			deck.confetti_burst((g["rect"] as Rect2).get_center())
	if unlock_t >= 0.0:
		unlock_t += delta
	if _celebrate_clock >= CELEBRATE_DONE:
		_celebrate_clock = -1.0


func _input(event: InputEvent) -> void:
	if _leaving or _celebrate_clock >= 0.0:
		return
	var w := get_viewport_rect().size.x
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_press = true
			_dragging = false
			_press_at = mb.position
			_press_pos = pos
			_last_x = mb.position.x
			_vel = 0.0
		elif _press:
			_press = false
			if _dragging:
				_dragging = false
				var goal := roundi(pos - clampf(_vel * 0.12, -0.6, 0.6))
				target = clampi(goal, 0, Worlds.LIST.size() - 1)
				get_viewport().set_input_as_handled()
			else:
				_tap(mb.position)
	elif event is InputEventMouseMotion and _press:
		var mm := event as InputEventMouseMotion
		var dx := mm.position.x - _press_at.x
		if not _dragging and absf(dx) > SWIPE_START:
			_dragging = true
		if _dragging:
			var p := _press_pos - dx / w
			var last := float(Worlds.LIST.size() - 1)
			if p < 0.0:
				p *= 0.35
			elif p > last:
				p = last + (p - last) * 0.35
			pos = p
			var step := (mm.position.x - _last_x) / w
			_vel = lerpf(_vel, step / maxf(get_process_delta_time(), 0.001), 0.4)
			_last_x = mm.position.x


func _tap(p: Vector2) -> void:
	if p.y < safe_top + 130.0 and p.x < 140.0:
		return  # the back button handles it
	if deck.arrow_rect(-1).has_point(p):
		_go(-1)
	elif deck.arrow_rect(1).has_point(p):
		_go(1)
	elif deck.plaque_rect().has_point(p) or deck.house_rect().has_point(p):
		_enter(target)


func _go(step: int) -> void:
	target = clampi(target + step, 0, Worlds.LIST.size() - 1)
	Save.vibrate(10)


func _enter(w: int) -> void:
	if absf(pos - w) > 0.15:
		return
	if not is_open(w):
		deck.nope(w)
		Save.vibrate(30)
		return
	_leaving = true
	Save.vibrate(15)
	deck.press(w)
	Session.open_house(w)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _celebrate_clock < 0.0:
		Session.open_play()


## The house pictures, drawn through the watercolour material.
class ArtLayer:
	extends Control

	var screen

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		for w in Worlds.LIST.size():
			if absf(w - float(screen.pos)) > 1.05:
				continue
			var g: Dictionary = screen.house_geom(w)
			if g.is_empty():
				continue
			var k := 1.0 if screen.shown_open(w) else 0.0
			if w == screen.unlock_w and screen.unlock_t >= 0.0:
				k = clampf(float(screen.unlock_t) / 0.6, 0.0, 1.0)
			var tint := Color(0.7, 0.68, 0.8).lerp(Color.WHITE, k)
			draw_texture_rect(g["tex"], g["rect"], false, tint)


## Everything over the houses: titles, effects, locks, plaques, dots and confetti.
class Deck:
	extends Control

	var screen
	var t := 0.0
	var shake := {}
	var pressed_w := -1
	var press_t := 0.0
	var confetti: Array[Dictionary] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func tick(delta: float) -> void:
		t += delta
		press_t += delta
		for k in shake.keys():
			shake[k] = maxf(0.0, float(shake[k]) - delta)
		for c in confetti:
			c["v"] += Vector2(0, 900.0) * delta
			c["v"] *= 1.0 - 1.6 * delta
			c["p"] += c["v"] * delta
			c["rot"] += c["spin"] * delta
			c["life"] -= delta
		confetti = confetti.filter(func(c: Dictionary) -> bool: return c["life"] > 0.0)
		queue_redraw()

	func nope(w: int) -> void:
		shake[w] = 0.45

	func press(w: int) -> void:
		pressed_w = w
		press_t = 0.0

	func confetti_burst(at: Vector2) -> void:
		var cols := [UiKit.GOLD, UiKit.ORANGE, Color("#3a7bf0"), Color("#4fb36b"), Color("#ff8fb1"), Color.WHITE]
		for i in 70:
			var a := randf_range(-PI * 0.95, -PI * 0.05)
			confetti.append({"p": at, "v": Vector2(cos(a), sin(a)) * randf_range(400.0, 1100.0),
				"rot": randf() * TAU, "spin": randf_range(-12.0, 12.0), "col": cols[i % cols.size()],
				"life": randf_range(1.4, 2.4), "size": randf_range(9.0, 16.0)})

	func _layout() -> Dictionary:
		var vs := size
		var top: float = screen.safe_top
		return {
			"title": top + 205.0,
			"plaque": Rect2(vs.x * 0.5 - 200.0, vs.y - 268.0, 400.0, 112.0),
			"info": vs.y - 112.0,
			"dots": vs.y - 52.0,
		}

	func plaque_rect() -> Rect2:
		return _layout()["plaque"]

	func house_rect() -> Rect2:
		var top: float = screen.safe_top + 330.0
		return Rect2(40.0, top, size.x - 80.0, size.y - 300.0 - top)

	func arrow_rect(dir: int) -> Rect2:
		var y: float = _layout()["dots"]
		var x := size.x * 0.5 + dir * 200.0
		return Rect2(x - 50.0, y - 50.0, 100.0, 100.0)

	func _draw() -> void:
		var pos: float = screen.pos
		for w in Worlds.LIST.size():
			var off := (w - pos) * size.x
			if absf(off) < size.x * 1.05:
				_card(w, off)
		_dots(pos)
		for c in confetti:
			var a := clampf(float(c["life"]) / 0.4, 0.0, 1.0)
			var sz: float = c["size"]
			draw_set_transform(c["p"], c["rot"], Vector2(1.0, 0.55))
			draw_rect(Rect2(-sz * 0.5, -sz * 0.5, sz, sz), Color(c["col"], a))
		draw_set_transform_matrix(Transform2D.IDENTITY)

	func _card(w: int, off: float) -> void:
		var l := _layout()
		var info := Worlds.info(w)
		var cx := size.x * 0.5 + off
		var open: bool = screen.shown_open(w)
		var jiggle := sin(t * 55.0) * 10.0 * float(shake.get(w, 0.0))
		# Title on two lines, the second one underlined with the world's colour.
		var words := String(info["title"]).split(" ", false, 1)
		var y0: float = l["title"]
		UiKit.draw_text(self, UiKit.t("WORLD %d") % (w + 1), cx, y0 - 118.0, 30, Color.WHITE, 10)
		UiKit.draw_text(self, words[0], cx, y0 - 46.0, 78, Color.WHITE, 20)
		if words.size() > 1:
			UiKit.draw_text(self, words[1], cx, y0 + 34.0, 78, Color.WHITE, 20)
		var accent: Color = info["accent"]
		var swoosh := PackedVector2Array()
		for k in 13:
			var f := k / 12.0
			swoosh.append(Vector2(cx - 150.0 + 300.0 * f, y0 + 58.0 + sin(f * PI) * 10.0 - f * 6.0))
		draw_polyline(swoosh, UiKit.INK_DARK, 16.0, true)
		draw_polyline(swoosh, accent, 9.0, true)
		# Living house: smoke, lights, ripples... then the padlock.
		var g: Dictionary = screen.house_geom(w)
		if not g.is_empty():
			var rect: Rect2 = g["rect"]
			HouseFx.draw(self, g["fx"], rect.position, g["scale"], t + w * 3.0, screen.lights(w))
			var lock_at := rect.get_center() + Vector2(0, 30)
			if not open:
				UiKit.draw_lock(self, lock_at, 46.0)
			elif w == screen.unlock_w:
				_lock_pop(lock_at, float(screen.unlock_t))
		# Plaque: ENTER, or a lock with what opens the house.
		var r: Rect2 = l["plaque"]
		r.position.x += off + jiggle
		var down := w == pressed_w and press_t < 0.15
		if open:
			if w == screen.unlock_w:
				var k := clampf(float(screen.unlock_t) / 0.45, 0.0, 1.0)
				var sc := 1.0 + 0.25 * sin(k * PI)
				r = Rect2(r.get_center() - r.size * sc * 0.5, r.size * sc)
			UiKit.draw_plate(self, r, UiKit.ORANGE, down)
			UiKit.draw_text(self, "ENTER", r.get_center().x, r.get_center().y + 20.0, 58, Color.WHITE, 12)
		else:
			UiKit.draw_plate(self, r, UiKit.CREAM, false)
			UiKit.draw_lock(self, Vector2(r.position.x + 70.0, r.get_center().y - 4.0), 26.0)
			UiKit.draw_text(self, "LOCKED", r.get_center().x + 36.0, r.position.y + 74.0, 50, UiKit.INK_DARK)
		# Progress line under the plaque.
		var iy: float = l["info"]
		if w == screen.unlock_w and open:
			var k2 := clampf(float(screen.unlock_t) / 0.35, 0.0, 1.0)
			var bounce := 1.0 + 0.3 * sin(k2 * PI)
			UiKit.draw_text(self, "NEW WORLD!", cx, iy + 10.0, int(44 * bounce), UiKit.GOLD, 12)
		elif open:
			var got := 0
			for n in range(w * Levels.BOSS_EVERY + 1, (w + 1) * Levels.BOSS_EVERY + 1):
				got += Save.stars_for(n)
			var text := "%d / %d" % [got, Levels.BOSS_EVERY * 3]
			UiKit.draw_star_badge(self, Vector2(cx - 70.0, iy - 12.0), 16.0, true)
			UiKit.draw_text(self, text, cx + 26.0, iy, 38, Color.WHITE, 10)
		else:
			var boss_name := String(Levels.BOSSES[maxi(0, w - 1)]["name"])
			UiKit.draw_text(self, UiKit.t("Beat %s to open") % boss_name, cx, iy, 30, Color.WHITE, 9, 800)

	## The padlock springs open, jumps off the house and tumbles away.
	func _lock_pop(at: Vector2, ut: float) -> void:
		if ut < 0.0 or ut > 1.2:
			return
		var flash := clampf(1.0 - ut / 0.35, 0.0, 1.0)
		if flash > 0.0:
			UiKit.draw_glow(self, at, 260.0 * (1.2 - flash * 0.5), Color(1, 0.95, 0.7, flash))
			draw_arc(at, 60.0 + 260.0 * (1.0 - flash), 0.0, TAU, 40, Color(1, 1, 1, flash), 8.0, true)
		var p := at + Vector2(140.0 * ut, -420.0 * ut + 900.0 * ut * ut)
		draw_set_transform(p, ut * 7.0, Vector2.ONE * (1.0 + 0.3 * sin(minf(ut / 0.25, 1.0) * PI)))
		UiKit.draw_lock(self, Vector2.ZERO, 46.0)
		draw_set_transform_matrix(Transform2D.IDENTITY)

	func _dots(pos: float) -> void:
		var y: float = _layout()["dots"]
		var n := Worlds.LIST.size()
		for i in n:
			var c := Vector2(size.x * 0.5 + (i - (n - 1) * 0.5) * 38.0, y)
			var k := clampf(1.0 - absf(pos - i), 0.0, 1.0)
			draw_circle(c, 13.0, UiKit.INK_DARK)
			draw_circle(c, 9.0, Color.WHITE.lerp(UiKit.GOLD, k) if k > 0.0 else Color(1, 1, 1, 0.6))
		for dir in [-1, 1]:
			var at: Vector2 = arrow_rect(dir).get_center()
			var active: bool = (dir < 0 and pos > 0.5) or (dir > 0 and pos < n - 1.5)
			var col := Color.WHITE if active else Color(1, 1, 1, 0.35)
			var pts := PackedVector2Array([at + Vector2(-10 * dir, -20), at + Vector2(12 * dir, 0), at + Vector2(-10 * dir, 20)])
			draw_polyline(pts, UiKit.INK_DARK, 16.0, true)
			draw_polyline(pts, col, 8.0, true)
