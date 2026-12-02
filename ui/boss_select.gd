extends Control
## Inside the Boss Fights book: the list of duels on a painted parchment page. First the
## training fight with Elder Sumi (who teaches dodging and parrying), then the real
## bosses - each on its arena painting, with a chip per difficulty (EASY first; the next
## one opens when the one before it is beaten) and a FIGHT button - and the bosses still
## to come.

var t := 0.0
var back_btn: Button
var story_btn: Button
var title: BrushTitle
## The difficulty chosen on each boss card: {boss id: mode}.
var selected := {}
var _cards: Array = []
var _toast := ""
var _toast_t := 0.0
var _page: Texture2D
## The list scrolls when it's taller than the screen: drag it (a flick keeps it going).
var scroll := 0.0
var _scroll_v := 0.0
var _content_bottom := 0.0
var _pressing := false
var _dragging := false
var _press_pos := Vector2.ZERO
var _press_scroll := 0.0
var _last_drag_y := 0.0
var _title_y := 0.0
## The list's scroll as a transform (card drawing helpers draw relative to it).
var _base := Transform2D.IDENTITY
## A boss that just opened: its chains break (once): {"id", "t"}; and the flying links.
var _unlock := {}
var _links: Array = []


func _ready() -> void:
	Music.play("boss")
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiKit.make_theme()
	var pg := "res://assets/arena/parchment.png"
	_page = load(pg) if ResourceLoader.exists(pg) else null
	title = BrushTitle.new()
	title.text = "Boss Fights"
	title.font_size = 110
	title.ink = UiKit.INK_DARK
	title.seed_value = 11
	add_child(title)
	back_btn = UiKit.secondary_button("‹ BACK", 34)
	back_btn.custom_minimum_size = Vector2(190, 84)
	back_btn.pressed.connect(func() -> void: Session.open_play())
	add_child(back_btn)
	story_btn = UiKit.secondary_button("STORY", 30)
	story_btn.custom_minimum_size = Vector2(170, 84)
	story_btn.pressed.connect(func() -> void: Session.open_story())
	add_child(story_btn)
	var done: Dictionary = Save.goals.get("duels", {})
	for id in Bosses.ORDER:
		if Bosses.has_modes(String(id)):
			selected[id] = _default_mode(String(id), done)
	resized.connect(_layout)
	_layout()
	# A boss opened since this list was last seen: break its chains.
	var seen: Dictionary = Save.goals.get("unlocks_seen", {})
	for id in Bosses.ORDER:
		var bid := String(id)
		if Bosses.exists(bid) and Bosses.all()[bid].has("needs") and Bosses.boss_open(bid, done) and not seen.get(bid, false):
			seen[bid] = true
			Save.goals["unlocks_seen"] = seen
			Save.write()
			_unlock = {"id": bid, "t": -0.4}
			break


## The difficulty a card starts on: the first open one not beaten yet (else the hardest open).
func _default_mode(id: String, done: Dictionary) -> String:
	var best := "easy"
	for m in Bosses.MODES:
		var mode := String(m)
		if not (Bosses.all()[id].modes as Dictionary).has(mode) or not Bosses.mode_open(id, mode, done):
			continue
		best = mode
		if not done.get(Bosses.done_key(id, mode), false):
			return mode
	return best


func _layout() -> void:
	var top := UiKit.safe_top(get_viewport())
	back_btn.position = Vector2(20.0, top + 20.0)
	back_btn.size = back_btn.custom_minimum_size
	story_btn.position = Vector2(size.x - 190.0, top + 20.0)
	story_btn.size = story_btn.custom_minimum_size
	_title_y = top + 104.0
	title.position = Vector2(20.0, _title_y - scroll)
	title.size = Vector2(size.x - 40.0, 150.0)
	_cards.clear()
	var y := top + 262.0
	var soon := 0
	for i in Bosses.ORDER.size():
		var id := String(Bosses.ORDER[i])
		if not Bosses.exists(id):
			soon += 1
			continue
		var h := 210.0 if id == "monk" else 470.0
		_cards.append({"id": id, "rect": Rect2(Vector2(28.0, y), Vector2(size.x - 56.0, h))})
		y += h + 22.0
	if soon > 0:
		_cards.append({"id": "", "soon": soon, "rect": Rect2(Vector2(28.0, y), Vector2(size.x - 56.0, 150.0))})
		y += 150.0
	_content_bottom = y + 60.0


func _process(delta: float) -> void:
	t += delta
	_toast_t = maxf(0.0, _toast_t - delta)
	_unlock_step(delta)
	if not _pressing:
		# A flick keeps scrolling and slows down.
		scroll += _scroll_v * delta
		_scroll_v *= exp(-4.0 * delta)
	scroll = clampf(scroll, 0.0, _max_scroll())
	title.position.y = _title_y - scroll
	queue_redraw()


func _max_scroll() -> float:
	return maxf(0.0, _content_bottom - size.y)


func _gui_input(event: InputEvent) -> void:
	if not _unlock.is_empty():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressing = true
			_dragging = false
			_press_pos = event.position
			_press_scroll = scroll
			_last_drag_y = event.position.y
			_scroll_v = 0.0
		elif _pressing:
			_pressing = false
			if not _dragging:
				_tap(event.position + Vector2(0, scroll))
		return
	if event is InputEventMouseMotion and _pressing:
		if not _dragging and absf(event.position.y - _press_pos.y) > 14.0:
			_dragging = true
		if _dragging:
			scroll = clampf(_press_scroll - (event.position.y - _press_pos.y), 0.0, _max_scroll())
			_scroll_v = -(event.position.y - _last_drag_y) / maxf(get_process_delta_time(), 0.001)
			_last_drag_y = event.position.y


## A tap on the list (in list coordinates, scroll included).
func _tap(at: Vector2) -> void:
	var done: Dictionary = Save.goals.get("duels", {})
	for c in _cards:
		var r: Rect2 = c.rect
		if not r.has_point(at):
			continue
		var id := String(c.id)
		if id == "":
			_say("More bosses are on their way!")
			return
		if not Bosses.boss_open(id, done):
			_say(UiKit.t("%s to unlock!") % Bosses.unlock_text(id))
			Music.sfx("chain_rattle", 1.0, -4.0)
			Music.sfx("ink_empty", 0.9)
			return
		if not Bosses.has_modes(id):
			_fight(id, "")
			return
		var lay := _boss_layout(id, r)
		for mode in lay.chips:
			if (lay.chips[mode] as Rect2).grow(6.0).has_point(at):
				var mi := Bosses.info(id, mode)
				if Bosses.mode_open(id, mode, done):
					selected[id] = mode
					UiKit.tap()
				elif mi.get("locked", false):
					_say(UiKit.t("%s is coming soon...") % String(Bosses.MODE_NAMES[mode]).capitalize())
				else:
					var prev := String(Bosses.MODES[maxi(0, Bosses.MODES.find(mode) - 1)])
					_say(UiKit.t("Beat %s first!") % String(Bosses.MODE_NAMES[prev]).capitalize())
					Music.sfx("ink_empty", 0.9)
				return
		if (lay.fight as Rect2).grow(8.0).has_point(at):
			_fight(id, String(selected.get(id, "easy")))
		return


func _fight(id: String, mode: String) -> void:
	Save.vibrate(20)
	Music.sfx("vs_slam", 1.2, -6.0)
	Session.play_duel(id, mode)


func _say(text: String) -> void:
	_toast = text
	_toast_t = 2.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Session.open_play()


## Where the difficulty chips and the FIGHT button sit on a boss card.
func _boss_layout(id: String, r: Rect2) -> Dictionary:
	var f := UiKit.font(900)
	var chips := {}
	var modes: Array = []
	for m in Bosses.MODES:
		if (Bosses.all()[id].modes as Dictionary).has(String(m)):
			modes.append(String(m))
	var widths: Array = []
	var total := 0.0
	for mode in modes:
		var w := f.get_string_size(String(Bosses.MODE_NAMES[mode]).capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 64.0
		widths.append(w)
		total += w
	total += 12.0 * (modes.size() - 1)
	var x := r.get_center().x - total * 0.5
	for i in modes.size():
		chips[modes[i]] = Rect2(Vector2(x, r.end.y - 160.0), Vector2(widths[i], 54))
		x += float(widths[i]) + 12.0
	return {"chips": chips, "fight": Rect2(Vector2(r.get_center().x - 150.0, r.end.y - 92.0), Vector2(300, 76))}


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	var s := size
	if _page != null:
		var sc := maxf(s.x / _page.get_width(), s.y / _page.get_height())
		var sz := _page.get_size() * sc
		draw_texture_rect(_page, Rect2((s - sz) * 0.5, sz), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, s), Color("#f3e6c8"))
	# A brush swoosh under the title.
	var top := UiKit.safe_top(get_viewport())
	var sw := PackedVector2Array()
	for i in 20:
		var u := i / 19.0
		sw.append(Vector2(lerpf(s.x * 0.2, s.x * 0.8, u), top + 232.0 + sin(u * PI) * 10.0 - u * 8.0))
	_base = Transform2D(0.0, Vector2(0, -scroll))
	draw_set_transform_matrix(_base)
	draw_polyline(sw, Color(1.0, 0.62, 0.2, 0.75), 9.0, true)
	var done: Dictionary = Save.goals.get("duels", {})
	for c in _cards:
		var id := String(c.id)
		var r: Rect2 = c.rect
		if id == "":
			_draw_soon(r, int(c.soon))
		elif Bosses.has_modes(id):
			_draw_boss_card(id, r, done)
		else:
			_draw_training(id, r, done)
	_base = Transform2D.IDENTITY
	draw_set_transform_matrix(_base)
	# Petals drifting down the page.
	for i in 14:
		var seed := float(i) * 7.31
		var u2 := fposmod(t * (0.04 + fmod(seed, 0.03)) + fmod(seed * 0.21, 1.0), 1.0)
		var p := Vector2(fmod(seed * 97.0, s.x) + sin(t + seed) * 20.0, s.y * (u2 * 1.1 - 0.05))
		draw_set_transform(p, t * 1.5 + seed, Vector2(1.0, 0.55))
		draw_circle(Vector2.ZERO, 6.0, Color(1.0, 0.72, 0.8, 0.8))
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if _toast_t > 0.0:
		var a := clampf(_toast_t / 0.3, 0.0, 1.0)
		var tr := Rect2(Vector2(40, s.y - 170), Vector2(s.x - 80, 84))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.08, 0.15, 0.92 * a)
		sb.set_corner_radius_all(42)
		sb.set_border_width_all(4)
		sb.border_color = Color(Color("#ffd7a0"), a)
		draw_style_box(sb, tr)
		UiKit.draw_text(self, _toast, tr.get_center().x, tr.get_center().y + 11, 30, Color(Color("#ffd7a0"), a))


func _draw_training(id: String, r: Rect2, done: Dictionary) -> void:
	var info := Bosses.info(id)
	var won: bool = done.get(id, false)
	var lift := 0.0 if won else sin(t * 3.0) * 2.0
	r.position.y += lift
	UiKit.draw_parchment(self, r, Color(0.94, 0.9, 1.0), 2, 5.0)
	UiKit.draw_glow(self, r.position + Vector2(110, r.size.y * 0.5), 140.0, Color(0.75, 0.6, 1.0, 0.4))
	var tex := Bosses.texture(id, "idle")
	if tex != null:
		var cr: Rect2 = info.get("card", Rect2(130, 140, 380, 450))
		var h := r.size.y + 10.0
		draw_texture_rect_region(tex, Rect2(r.position + Vector2(18, -14), Vector2(h * cr.size.x / cr.size.y, h)), cr)
	var f := UiKit.font(900)
	var x := r.position.x + 214.0
	_pill(Rect2(Vector2(x, r.position.y + 20), Vector2(130, 38)), "Training", Color("#8a6ad8"), Color.WHITE)
	_slanted(String(info.name).capitalize(), Vector2(x, r.position.y + 106), 44, UiKit.INK_DARK)
	draw_string(UiKit.font(800), Vector2(x, r.position.y + 140), UiKit.t("Dodge and parry"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24,
		Color("#7a5ac8"))
	if won:
		_pill(Rect2(Vector2(x, r.position.y + 150), Vector2(118, 36)), "Done ✓", Color("#e6f7e9"), Color("#2e8b4a"), Color("#2e8b4a"))
	else:
		_pill(Rect2(Vector2(x, r.position.y + 150), Vector2(100, 36)), "New!", Color("#ff9f2e"), Color.WHITE)
	var ax := r.end.x - 46.0
	var ay := r.get_center().y
	draw_colored_polygon(PackedVector2Array([Vector2(ax - 12, ay - 22), Vector2(ax + 16, ay), Vector2(ax - 12, ay + 22)]), Color("#7a5ac8"))


func _draw_boss_card(id: String, r: Rect2, done: Dictionary) -> void:
	var info := Bosses.info(id)
	var open := Bosses.boss_open(id, done)
	# The arena painting as the card's picture, in an inked frame.
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0.1, 0.05, 0.15, 0.35)
	shadow.set_corner_radius_all(26)
	draw_style_box(shadow, Rect2(r.position + Vector2(6, 10), r.size))
	var arena := Bosses.arena_texture(String(info.get("arena", "")))
	if arena != null:
		var src := Rect2(Vector2(0, 40), Vector2(arena.get_width(), arena.get_width() * r.size.y / r.size.x))
		draw_texture_rect_region(arena, r, src, Color.WHITE if open else Color(0.4, 0.4, 0.5))
	else:
		draw_rect(r, Color(info.get("color", Color("#2f8fe0"))).darkened(0.3))
	draw_rect(r, Color(0.02, 0.05, 0.15, 0.25))
	UiKit.draw_vignette(self, r, Color(0.02, 0.04, 0.12, 0.7))
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.set_corner_radius_all(26)
	frame.set_border_width_all(6)
	frame.border_color = Color("#f6ead0")
	draw_style_box(frame, r)
	var ol := StyleBoxFlat.new()
	ol.draw_center = false
	ol.set_corner_radius_all(30)
	ol.set_border_width_all(4)
	ol.border_color = UiKit.INK_DARK
	draw_style_box(ol, r.grow(3.0))
	# The boss.
	var tex := Bosses.texture(id, "cast")
	if tex != null:
		var h := r.size.y * 0.78
		var w := h * tex.get_width() / tex.get_height()
		var bc := Vector2(r.position.x + w * 0.42 + 4.0, r.position.y + h * 0.5 + 2.0 + sin(t * 2.0) * 4.0)
		UiKit.draw_glow(self, bc, h * 0.5, Color(0.6, 0.9, 1.0, 0.35 + 0.1 * sin(t * 2.0)))
		draw_texture_rect(tex, Rect2(bc - Vector2(w, h) * 0.5, Vector2(w, h)), false, Color.WHITE if open else Color(0.35, 0.35, 0.45))
	var f := UiKit.font(900)
	var x := r.position.x + r.size.x * 0.5
	draw_string_outline(f, Vector2(x, r.position.y + 54), UiKit.t("BOSS %d") % maxi(1, Bosses.ORDER.find(id)), HORIZONTAL_ALIGNMENT_LEFT, -1,
		22, 6, UiKit.INK_DARK)
	draw_string(f, Vector2(x, r.position.y + 54), UiKit.t("BOSS %d") % maxi(1, Bosses.ORDER.find(id)), HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
		Color("#ffb36b"))
	var bname := String(info.name).capitalize()
	draw_set_transform_matrix(_base * Transform2D(0.0, Vector2.ONE, -0.18, Vector2(x - 6, r.position.y + 118)))
	draw_string_outline(f, Vector2.ZERO, bname, HORIZONTAL_ALIGNMENT_LEFT, -1, 62, 16, UiKit.INK_DARK)
	draw_string(f, Vector2.ZERO, bname, HORIZONTAL_ALIGNMENT_LEFT, -1, 62, Color.WHITE)
	draw_set_transform_matrix(_base)
	draw_string_outline(f, Vector2(x, r.position.y + 156), String(info.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 8,
		UiKit.INK_DARK)
	draw_string(f, Vector2(x, r.position.y + 156), String(info.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("#bff3ff"))
	# On Nightmare, the blurb says what beating it wins.
	var prize := Shop.brush_for_boss(id)
	var blurb := String(info.get("blurb", ""))
	var bcol := Color(1, 1, 1, 0.9)
	if open and prize != "" and selected.get(id, "") == "nightmare":
		blurb = ("Prize: the %s - yours!" if Save.owns(prize) else "Win to earn the %s for Inky!") % String(Shop.item(prize).name)
		bcol = Color("#ffd27a")
	draw_multiline_string(UiKit.font(800), Vector2(x, r.position.y + 192), blurb, HORIZONTAL_ALIGNMENT_LEFT,
		r.end.x - x - 22.0, 22, 2, bcol)
	# Difficulty chips and the FIGHT button.
	var lay := _boss_layout(id, r)
	for mode in lay.chips:
		var cr: Rect2 = lay.chips[mode]
		var won: bool = done.get(Bosses.done_key(id, mode), false)
		var mopen := open and Bosses.mode_open(id, mode, done)
		var sel: bool = selected.get(id, "") == mode and mopen
		var col: Color = Bosses.MODE_COLORS[mode]
		var bg := Color("#f6ead0").lerp(col, 0.25) if mopen else Color(0.75, 0.72, 0.8)
		if sel:
			UiKit.draw_glow(self, cr.get_center(), cr.size.x * 0.7, Color(1, 0.85, 0.3, 0.6))
		var cs := StyleBoxFlat.new()
		cs.bg_color = bg
		cs.set_corner_radius_all(27)
		cs.set_border_width_all(5 if sel else 3)
		cs.border_color = Color("#ffb020") if sel else UiKit.INK_DARK
		draw_style_box(cs, cr)
		var label := String(Bosses.MODE_NAMES[mode]).capitalize()
		var tc := col.darkened(0.45) if mopen else Color(0.35, 0.3, 0.45)
		draw_string(f, cr.position + Vector2(18, 36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, tc)
		if won:
			UiKit.draw_text(self, "✓", cr.end.x - 24, cr.position.y + 37, 26, tc)
		elif not mopen:
			UiKit.draw_lock(self, Vector2(cr.end.x - 24, cr.get_center().y), 10.0)
	# The Nightmare prize, a little blade poking out of the Nightmare chip.
	if open and prize != "" and lay.chips.has("nightmare"):
		var nc: Rect2 = lay.chips.nightmare
		Shop.draw_brush(self, nc.position + Vector2(nc.size.x - 18.0, 4.0), -1.15, 0.6, prize, t, false)
	var fr: Rect2 = lay.fight
	var pulse := 1.0 + (0.03 * sin(t * 4.0) if open else 0.0)
	var fr2 := Rect2(fr.get_center() - fr.size * 0.5 * pulse, fr.size * pulse)
	_gold_button(fr2, "Fight", open)
	var breaking: bool = not _unlock.is_empty() and _unlock.id == id
	if not open or (breaking and float(_unlock.t) < 0.85):
		_draw_chains(r, id, float(_unlock.t) if breaking else -1.0)
		if not breaking:
			UiKit.draw_text(self, Bosses.unlock_text(id) + " to unlock", r.get_center().x, r.end.y - 22, 24, Color("#ffd7a0"), 8)
	if breaking:
		_draw_unlock_fx(r)


## The chains break: rattle, snap, links flying, the padlock falling, a flash and a banner.
func _unlock_step(delta: float) -> void:
	if _unlock.is_empty():
		for l in _links:
			l.t = float(l.t) + delta
		return
	var before: float = _unlock.t
	_unlock.t = before + delta
	var now: float = _unlock.t
	if before < 0.0 and now >= 0.0:
		# Scroll the card into view and start rattling.
		for c in _cards:
			if c.id == _unlock.id:
				scroll = clampf((c.rect as Rect2).get_center().y - size.y * 0.5, 0.0, _max_scroll())
		Music.sfx("chain_rattle")
	if before < 0.85 and now >= 0.85:
		Music.sfx("chain_break")
		Save.vibrate(120)
		for c in _cards:
			if c.id == _unlock.id:
				var r: Rect2 = c.rect
				for i in 26:
					var a := randf() * TAU
					_links.append({"p": r.get_center() + Vector2(randf_range(-r.size.x * 0.4, r.size.x * 0.4), randf_range(-r.size.y * 0.3, r.size.y * 0.3)),
						"v": Vector2(cos(a), sin(a)) * randf_range(250.0, 750.0) + Vector2(0, -250.0), "rot": randf() * TAU,
						"spin": randf_range(-12.0, 12.0), "t": 0.0, "lock": i == 0})
	if before < 1.15 and now >= 1.15:
		Music.sfx("unlock_fanfare")
	for l in _links:
		l.t = float(l.t) + delta
		l.v = (l.v as Vector2) + Vector2(0, 1400.0 * delta)
		l.p = (l.p as Vector2) + (l.v as Vector2) * delta
		l.rot = float(l.rot) + float(l.spin) * delta
	_links = _links.filter(func(l: Dictionary) -> bool: return float(l.t) < 1.6)
	if now > 3.2:
		_unlock = {}


## Iron chains wrapped across a locked card, with a big padlock. shake: the unlock's time
## (the chains rattle harder before they snap), or -1 when just locked.
func _draw_chains(r: Rect2, id: String, shake_t: float) -> void:
	var shake := Vector2.ZERO
	if shake_t >= 0.0:
		var k := clampf(shake_t / 0.85, 0.0, 1.0)
		shake = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (2.0 + 9.0 * k)
	draw_rect(r, Color(0.05, 0.03, 0.1, 0.45))
	var lines := [[r.position + Vector2(-10, 40), r.end + Vector2(10, -60)], [Vector2(r.position.x - 10, r.end.y - 40), Vector2(r.end.x + 10, r.position.y + 60)],
		[Vector2(r.position.x - 10, r.get_center().y + 30), Vector2(r.end.x + 10, r.get_center().y + 30)]]
	for ln in lines:
		_draw_chain((ln[0] as Vector2) + shake, (ln[1] as Vector2) + shake)
	_draw_padlock(r.get_center() + Vector2(0, 30) + shake * 1.4, 1.0)


## A chain of iron links from a to b.
func _draw_chain(a: Vector2, b: Vector2) -> void:
	var d := b - a
	var n := int(d.length() / 26.0)
	var dirn := d.normalized()
	var ang := dirn.angle()
	for i in n:
		var c := a + dirn * (i + 0.5) * 26.0
		var flat := i % 2 == 0
		draw_set_transform_matrix(_base * Transform2D(ang, c))
		var w := 18.0 if flat else 16.0
		var h := 11.0 if flat else 4.0
		var pts := PackedVector2Array()
		for j in 16:
			var u := j * TAU / 16.0
			pts.append(Vector2(cos(u) * w, sin(u) * h))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.12, 0.1, 0.14), 8.0, true)
		draw_polyline(pts, Color("#8d8a9a") if flat else Color("#6d6a7a"), 4.5, true)
		if flat:
			draw_line(Vector2(-w * 0.5, -h + 2), Vector2(w * 0.3, -h + 2), Color(1, 1, 1, 0.5), 2.0, true)
		draw_set_transform_matrix(_base)


## A heavy padlock.
func _draw_padlock(c: Vector2, sc: float) -> void:
	var sh := Vector2(0, -30) * sc
	draw_arc(c + sh, 22.0 * sc, PI, TAU, 20, Color(0.12, 0.1, 0.14), 14.0 * sc, true)
	draw_arc(c + sh, 22.0 * sc, PI, TAU, 20, Color("#9a97a8"), 8.0 * sc, true)
	draw_line(c + sh + Vector2(-22, 0) * sc, c + Vector2(-22, -8) * sc, Color("#9a97a8"), 8.0 * sc)
	draw_line(c + sh + Vector2(22, 0) * sc, c + Vector2(22, -8) * sc, Color("#9a97a8"), 8.0 * sc)
	var body := Rect2(c + Vector2(-38, -14) * sc, Vector2(76, 60) * sc)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#d9a63a")
	sb.set_corner_radius_all(int(12 * sc))
	sb.set_border_width_all(int(4 * sc))
	sb.border_color = Color(0.12, 0.1, 0.14)
	draw_style_box(sb, body)
	draw_rect(Rect2(body.position + Vector2(6, 6) * sc, Vector2(body.size.x - 12 * sc, 10 * sc)), Color(1, 1, 1, 0.3))
	draw_circle(c + Vector2(0, 10) * sc, 8.0 * sc, Color(0.15, 0.1, 0.1))
	draw_rect(Rect2(c + Vector2(-3, 12) * sc, Vector2(6, 16) * sc), Color(0.15, 0.1, 0.1))


## The unlock's light show over the card: a flash, the banner, and the flying links.
func _draw_unlock_fx(r: Rect2) -> void:
	var tt: float = _unlock.t
	if tt >= 0.85 and tt < 1.3:
		var fk := (tt - 0.85) / 0.45
		draw_rect(r.grow(10.0), Color(1, 0.97, 0.85, 0.85 * (1.0 - fk)))
		UiKit.draw_glow(self, r.get_center(), r.size.x * (0.6 + fk), Color(1.0, 0.85, 0.4, 0.7 * (1.0 - fk)))
	for l in _links:
		var a := 1.0 - clampf(float(l.t) / 1.6, 0.0, 1.0)
		if l.lock:
			draw_set_transform_matrix(_base * Transform2D(float(l.rot) * 0.2, l.p as Vector2))
			_draw_padlock(Vector2.ZERO, 0.9 * a + 0.1)
			draw_set_transform_matrix(_base)
			continue
		draw_set_transform_matrix(_base * Transform2D(float(l.rot), l.p as Vector2))
		var pts := PackedVector2Array()
		for j in 13:
			var u := j * TAU / 12.0
			pts.append(Vector2(cos(u) * 16.0, sin(u) * 9.0))
		draw_polyline(pts, Color(0.12, 0.1, 0.14, a), 7.0, true)
		draw_polyline(pts, Color(0.6, 0.58, 0.68, a), 4.0, true)
		draw_set_transform_matrix(_base)
	if tt >= 1.1:
		var bk := clampf((tt - 1.1) / 0.3, 0.0, 1.0)
		var fade := 1.0 - clampf((tt - 2.7) / 0.5, 0.0, 1.0)
		# Pops up from small with a little overshoot (never wider than the page), riding the card's top edge.
		var sc := 0.4 + 0.6 * (1.0 + 2.2 * pow(bk - 1.0, 3.0) + 1.2 * pow(bk - 1.0, 2.0))
		fade *= clampf(bk * 3.0, 0.0, 1.0)
		var c := Vector2(r.get_center().x, r.position.y + 14.0)
		draw_set_transform_matrix(_base * Transform2D(-0.05, Vector2(sc, sc), 0.0, c))
		var f := UiKit.font(900)
		var txt := "NEW BOSS UNLOCKED!"
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.05, 0.15, 0.9 * fade)
		sb.set_corner_radius_all(16)
		sb.set_border_width_all(4)
		sb.border_color = Color(1.0, 0.8, 0.3, fade)
		draw_style_box(sb, Rect2(Vector2(-w * 0.5 - 24, -44), Vector2(w + 48, 64)))
		draw_string(f, Vector2(-w * 0.5, 4), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1.0, 0.85, 0.35, fade))
		draw_set_transform_matrix(_base)


## A gold, hexagon-ended button like a painted sign.
func _gold_button(r: Rect2, text: String, on: bool) -> void:
	var c := r.get_center()
	var hw := r.size.x * 0.5
	var hh := r.size.y * 0.5
	var pts := PackedVector2Array([Vector2(c.x - hw + 26, c.y - hh), Vector2(c.x + hw - 26, c.y - hh), Vector2(c.x + hw, c.y),
		Vector2(c.x + hw - 26, c.y + hh), Vector2(c.x - hw + 26, c.y + hh), Vector2(c.x - hw, c.y)])
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p + Vector2(0, 7))
	draw_colored_polygon(sh, Color("#8a5a12") if on else Color(0.3, 0.3, 0.35))
	draw_colored_polygon(pts, Color("#ffc23c") if on else Color(0.6, 0.6, 0.65))
	var hi := PackedVector2Array([pts[0], pts[1], Vector2(c.x + hw - 13, c.y - hh * 0.5), Vector2(c.x - hw + 13, c.y - hh * 0.5)])
	draw_colored_polygon(hi, Color(1, 1, 1, 0.3))
	var o := pts.duplicate()
	o.append(pts[0])
	draw_polyline(o, UiKit.INK_DARK, 5.0, true)
	for sx in [-1.0, 1.0]:
		for i in 3:
			var a := Vector2(c.x + sx * (hw + 12), c.y + (i - 1) * 14.0)
			draw_line(a, a + Vector2(sx * (10.0 - absf(i - 1) * 3.0), (i - 1) * 6.0), Color("#ffb020") if on else Color(0.6, 0.6, 0.65), 4.0, true)
	var f := UiKit.font(900)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	draw_string(f, Vector2(c.x - w * 0.5, c.y + 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, UiKit.INK_DARK)


func _draw_soon(r: Rect2, n: int) -> void:
	UiKit.draw_parchment(self, r, Color(0.9, 0.86, 0.95), 17, 5.0)
	var tiles := mini(n, 3)
	var tw := (r.size.x - 40.0 - 16.0 * (tiles - 1)) / tiles
	for i in tiles:
		var tr := Rect2(Vector2(r.position.x + 20.0 + i * (tw + 16.0), r.position.y + 18.0), Vector2(tw, 70))
		var ts := StyleBoxFlat.new()
		ts.bg_color = Color(0.8, 0.75, 0.88, 0.6)
		ts.set_corner_radius_all(14)
		ts.set_border_width_all(3)
		ts.border_color = Color(0.45, 0.38, 0.6, 0.7)
		draw_style_box(ts, tr)
		UiKit.draw_lock(self, tr.get_center(), 16.0)
	UiKit.draw_text(self, "Coming soon", r.get_center().x, r.end.y - 22, 28, Color("#6a5a8a"))


func _pill(r: Rect2, text: String, bg: Color, fg: Color, border := UiKit.INK_DARK) -> void:
	var ts := StyleBoxFlat.new()
	ts.bg_color = bg
	ts.set_corner_radius_all(int(r.size.y * 0.5))
	ts.set_border_width_all(3)
	ts.border_color = border
	draw_style_box(ts, r)
	UiKit.draw_text(self, text, r.get_center().x, r.get_center().y + 8, 22, fg)


func _slanted(text: String, at: Vector2, fs: int, col: Color) -> void:
	draw_set_transform_matrix(_base * Transform2D(0.0, Vector2.ONE, -0.18, at))
	draw_string(UiKit.font(900), Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_set_transform_matrix(_base)
