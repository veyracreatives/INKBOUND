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


## The difficulty a card starts on: the first open one not beaten yet (else the hardest open).
func _default_mode(id: String, done: Dictionary) -> String:
	var best := "easy"
	for m in Bosses.MODES:
		var mode := String(m)
		if not (Bosses.LIST[id].modes as Dictionary).has(mode) or not Bosses.mode_open(id, mode, done):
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
	title.position = Vector2(20.0, top + 104.0)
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


func _process(delta: float) -> void:
	t += delta
	_toast_t = maxf(0.0, _toast_t - delta)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var done: Dictionary = Save.goals.get("duels", {})
	for c in _cards:
		var r: Rect2 = c.rect
		if not r.has_point(event.position):
			continue
		var id := String(c.id)
		if id == "":
			_say("More bosses are on their way!")
			return
		if not Bosses.boss_open(id, done):
			_say("Finish %s's training first!" % String(Bosses.info(String(Bosses.info(id).get("needs", ""))).get("name", "")).capitalize())
			Music.sfx("ink_empty", 0.9)
			return
		if not Bosses.has_modes(id):
			_fight(id, "")
			return
		var lay := _boss_layout(id, r)
		for mode in lay.chips:
			if (lay.chips[mode] as Rect2).grow(6.0).has_point(event.position):
				var mi := Bosses.info(id, mode)
				if Bosses.mode_open(id, mode, done):
					selected[id] = mode
					UiKit.tap()
				elif mi.get("locked", false):
					_say("%s is coming soon..." % String(Bosses.MODE_NAMES[mode]).capitalize())
				else:
					var prev := String(Bosses.MODES[maxi(0, Bosses.MODES.find(mode) - 1)])
					_say("Beat %s first!" % String(Bosses.MODE_NAMES[prev]).capitalize())
					Music.sfx("ink_empty", 0.9)
				return
		if (lay.fight as Rect2).grow(8.0).has_point(event.position):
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
		if (Bosses.LIST[id].modes as Dictionary).has(String(m)):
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
	draw_string(UiKit.font(800), Vector2(x, r.position.y + 140), "Dodge and parry", HORIZONTAL_ALIGNMENT_LEFT, -1, 24,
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
	draw_string_outline(f, Vector2(x, r.position.y + 54), "BOSS %d" % maxi(1, Bosses.ORDER.find(id)), HORIZONTAL_ALIGNMENT_LEFT, -1,
		22, 6, UiKit.INK_DARK)
	draw_string(f, Vector2(x, r.position.y + 54), "BOSS %d" % maxi(1, Bosses.ORDER.find(id)), HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
		Color("#ffb36b"))
	var bname := String(info.name).capitalize()
	draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, -0.18, Vector2(x - 6, r.position.y + 118)))
	draw_string_outline(f, Vector2.ZERO, bname, HORIZONTAL_ALIGNMENT_LEFT, -1, 62, 16, UiKit.INK_DARK)
	draw_string(f, Vector2.ZERO, bname, HORIZONTAL_ALIGNMENT_LEFT, -1, 62, Color.WHITE)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_string_outline(f, Vector2(x, r.position.y + 156), String(info.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 8,
		UiKit.INK_DARK)
	draw_string(f, Vector2(x, r.position.y + 156), String(info.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("#bff3ff"))
	draw_multiline_string(UiKit.font(800), Vector2(x, r.position.y + 192), String(info.get("blurb", "")), HORIZONTAL_ALIGNMENT_LEFT,
		r.end.x - x - 22.0, 22, 2, Color(1, 1, 1, 0.9))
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
	var fr: Rect2 = lay.fight
	var pulse := 1.0 + (0.03 * sin(t * 4.0) if open else 0.0)
	var fr2 := Rect2(fr.get_center() - fr.size * 0.5 * pulse, fr.size * pulse)
	_gold_button(fr2, "Fight", open)
	if not open:
		UiKit.draw_lock(self, Vector2(r.end.x - 50, r.position.y + 50), 22.0)
		UiKit.draw_text(self, "Finish training to unlock", r.get_center().x, fr.position.y - 14, 22, Color("#ffd7a0"), 6)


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
	draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, -0.18, at))
	draw_string(UiKit.font(900), Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)
