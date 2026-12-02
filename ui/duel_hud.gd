class_name DuelHud
extends Control
## Everything drawn over a boss duel: the VS intro, the boss's health, the "closer" bar,
## hearts and combo, pop-up words (PERFECT!, DODGE!...), the monk's speech bubbles and
## the result card.

var duel
var t := 0.0
var _pops: Array = []
var _flash := 0.0
## The boss health bar's white trail (shows how much the last hits took).
var _hp_trail := 1.0
var _perfect_flash := false
var result: Control
var back_btn: Button
var _boss_face: Texture2D
var _face_rect := Rect2(220, 220, 200, 200)
## A big slanted banner across the screen ("BLIZZARD!"): {"text", "col", "t"}.
var _banner := {}
## Inky's side of the VS screen.
var _splash: Texture2D
var pause_ui: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.make_theme()
	_boss_face = Bosses.texture(duel.boss_id, "idle")
	_face_rect = duel.boss.get("face", _face_rect)
	var sp := "res://assets/arena/splash_inky.png"
	_splash = load(sp) if ResourceLoader.exists(sp) else null
	back_btn = UiKit.secondary_button("II", 34)
	back_btn.custom_minimum_size = Vector2(84, 84)
	back_btn.pressed.connect(func() -> void: duel.set_paused(true))
	add_child(back_btn)


func pop(text: String, col: Color, at := Vector2(-1, -1)) -> void:
	if at.x < 0.0:
		at = Vector2(size.x * 0.5, size.y * 0.5)
	_pops.append({"text": text, "col": col, "at": at, "t": 0.0})


func banner(text: String, col: Color) -> void:
	_banner = {"text": text, "col": col, "t": 0.0}


func parry_flash(perfect: bool) -> void:
	_flash = 1.0
	_perfect_flash = perfect


func show_result(won: bool, first: bool) -> void:
	result = Control.new()
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(result)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.05, 0.15, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result.add_child(dim)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.card_style())
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	result.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	v.add_child(_label("VICTORY!" if won else "DEFEATED", 64, UiKit.ORANGE if won else Color("#8a5cff")))
	var line := Bosses.LESSON_WIN if duel.tutorial and won else ("%s is beaten!" % String(duel.boss.name) if won else "Dodge, parry, and try again!")
	var l := _label(line, 28, UiKit.INK_DARK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 520
	v.add_child(l)
	var st: Dictionary = duel.stats
	v.add_child(_label(UiKit.t("Perfect parries: %d   •   Best combo: %d") % [int(st.perfect), duel.best_combo], 24, UiKit.MUTED))
	if won and first:
		v.add_child(_label(UiKit.t("+%d ink") % int(duel.boss.get("reward", 0)), 40, Color("#1a64b8")))
	if won and duel.earned_brush != "":
		# The Nightmare prize: a new blade, shown glinting, already in Inky's hand.
		var prize := Control.new()
		prize.custom_minimum_size = Vector2(520, 150)
		var bid: String = duel.earned_brush
		prize.draw.connect(func() -> void:
			var tt := Time.get_ticks_msec() / 1000.0
			UiKit.draw_glow(prize, Vector2(110, 80), 90.0, Color(Shop.brush_glow(bid), 0.5))
			Shop.draw_brush(prize, Vector2(70, 124), -0.9, 1.6, bid, tt, true)
			var f := UiKit.font(900)
			prize.draw_string(f, Vector2(190, 66), UiKit.t("NEW BLADE!"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("#b0304a"))
			prize.draw_string(f, Vector2(190, 108), String(Shop.item(bid).name), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UiKit.INK_DARK)
			prize.draw_string(UiKit.font(800), Vector2(190, 138), UiKit.t("Equipped! (Shop > BLADE)"), HORIZONTAL_ALIGNMENT_LEFT,
				330, 20, UiKit.MUTED))
		prize.set_process(true)
		var tick := Timer.new()
		tick.wait_time = 0.05
		tick.autostart = true
		tick.timeout.connect(prize.queue_redraw)
		prize.add_child(tick)
		v.add_child(prize)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	var again := UiKit.secondary_button("RETRY", 34)
	again.custom_minimum_size = Vector2(220, 92)
	again.pressed.connect(func() -> void: Session.play_duel(duel.boss_id, duel.mode))
	row.add_child(again)
	var go := UiKit.primary_button("CONTINUE", 38)
	go.custom_minimum_size = Vector2(260, 100)
	go.pressed.connect(func() -> void: Session.open_boss())
	row.add_child(go)
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.8, 0.8)
	card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Out of hearts: "Not done yet?" - watch a short ad to revive, or give up.
func offer_revive(left: int, total: int) -> void:
	var p := ContinuePanel.new()
	p.title = "NOT DONE YET?"
	p.subtitle = "Watch a short ad to jump back into the fight with full hearts."
	p.left_text = "1 revive this fight" if total == 1 else UiKit.t("%d of %d revives left") % [left, total]
	p.chosen.connect(func(watch: bool) -> void: duel.revive_choice(watch))
	add_child(p)


## The pause menu: resume, start the fight over, or leave it.
func show_pause(on: bool) -> void:
	if not on:
		if pause_ui != null:
			pause_ui.queue_free()
			pause_ui = null
		return
	if pause_ui != null:
		return
	pause_ui = Control.new()
	pause_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(pause_ui)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.12, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_ui.add_child(dim)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.card_style())
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	pause_ui.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	card.add_child(v)
	v.add_child(_label("PAUSED", 64, UiKit.INK_DARK))
	var sub := String(duel.boss.name)
	if duel.mode != "":
		sub += "  •  " + String(Bosses.MODE_NAMES.get(duel.mode, "")).capitalize()
	v.add_child(_label(sub, 28, UiKit.MUTED))
	var resume := UiKit.primary_button("RESUME", 48)
	resume.custom_minimum_size = Vector2(460, 108)
	resume.pressed.connect(func() -> void: duel.set_paused(false))
	v.add_child(resume)
	var restart := UiKit.secondary_button("RESTART FIGHT", 36)
	restart.custom_minimum_size = Vector2(460, 92)
	restart.pressed.connect(func() -> void: Session.play_duel(duel.boss_id, duel.mode))
	v.add_child(restart)
	var quit := UiKit.secondary_button("QUIT TO BOSS LIST", 36)
	quit.custom_minimum_size = Vector2(460, 92)
	quit.pressed.connect(func() -> void: Session.open_boss())
	v.add_child(quit)
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.85, 0.85)
	card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _label(text: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiKit.font(900))
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	return l


func _process(delta: float) -> void:
	t += delta
	_flash = maxf(0.0, _flash - delta * 3.0)
	var hp: float = duel.boss_hp / duel.boss_max
	_hp_trail = hp if hp > _hp_trail else move_toward(_hp_trail, hp, delta * (0.08 if _hp_trail - hp < 0.02 else 0.35))
	for p in _pops:
		p.t += delta
	_pops = _pops.filter(func(p: Dictionary) -> bool: return p.t < 1.0)
	if not _banner.is_empty():
		_banner.t = float(_banner.t) + delta
		if float(_banner.t) > 1.7:
			_banner = {}
	var top := UiKit.safe_top(get_viewport())
	back_btn.position = Vector2(size.x - 104.0, top + 18.0)
	back_btn.size = back_btn.custom_minimum_size
	back_btn.visible = duel.state != duel.State.INTRO and duel.state != duel.State.FINALE and duel.state != duel.State.REVIVE \
		and not duel.paused
	queue_redraw()


func _draw() -> void:
	var top := UiKit.safe_top(get_viewport())
	if duel.state == duel.State.INTRO:
		_draw_intro()
		return
	if duel.state == duel.State.FINALE:
		_draw_finale_text()
		return
	# A cinematic darkening at the edges; a red heartbeat on the last heart.
	UiKit.draw_vignette(self, Rect2(Vector2.ZERO, size), Color(0.02, 0.0, 0.08, 0.6))
	if not duel.tutorial and duel.hearts == 1 and duel.state == duel.State.PLAY:
		var beat := pow(absf(sin(t * 3.2)), 6.0)
		UiKit.draw_vignette(self, Rect2(Vector2.ZERO, size).grow(-10.0 * beat), Color(0.95, 0.05, 0.12, 0.35 + 0.45 * beat))
	# The boss plaque: torn parchment with the boss's seal, name, difficulty and health.
	var f := UiKit.font(900)
	var pl := Rect2(Vector2(14, top + 10), Vector2(size.x - 128, 126))
	UiKit.draw_parchment(self, pl, Color.WHITE, 5, 4.0)
	_draw_seal(pl.position + Vector2(58, pl.size.y * 0.5), 38.0)
	var nx := pl.position.x + 116.0
	draw_line(Vector2(nx - 14, pl.position.y + 18), Vector2(nx - 16, pl.end.y - 18), Color(UiKit.INK_DARK, 0.75), 3.0, true)
	var bname := String(duel.boss.name).capitalize()
	draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, -0.18, Vector2(nx, pl.position.y + 50)))
	draw_string(f, Vector2.ZERO, bname, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UiKit.INK_DARK)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var sub := "Training" if duel.tutorial else String(Bosses.MODE_NAMES.get(duel.mode, "")).capitalize()
	var sub_col: Color = Color("#6b4fd8") if duel.tutorial else Bosses.MODE_COLORS.get(duel.mode, UiKit.MUTED)
	draw_string(f, Vector2(nx + 2, pl.position.y + 80), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, sub_col.darkened(0.15))
	if duel.phase == 2:
		var sw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var ptxt := "•  RAGE" if duel.rage else ("•  Inferno" if duel.is_fire() else "•  Phase 2")
		var pcol := Color("#d8323f").lerp(Color("#ff8a3d"), 0.5 + 0.5 * sin(t * 8.0)) if duel.rage else Color("#2f8fe0")
		draw_string(f, Vector2(nx + sw + 14, pl.position.y + 80), ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, pcol)
		if duel.stun_t > 0.0:
			draw_string(f, Vector2(nx + sw + 120, pl.position.y + 80), UiKit.t("STUNNED"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#c9962e"))
	var bar := Rect2(Vector2(nx, pl.position.y + 92), Vector2(pl.end.x - nx - 22, 20))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.1, 0.08, 0.85)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(3)
	sb.border_color = UiKit.INK_DARK
	draw_style_box(sb, bar.grow(2.0))
	var k: float = duel.boss_hp / duel.boss_max
	var inner := Rect2(bar.position + Vector2(3, 3), bar.size - Vector2(6, 6))
	if _hp_trail > k:
		draw_rect(Rect2(inner.position, Vector2(inner.size.x * _hp_trail, inner.size.y)), Color(1, 0.93, 0.8))
	if k > 0.0:
		var hp := Rect2(inner.position, Vector2(inner.size.x * k, inner.size.y))
		draw_rect(hp, Color("#d8323f"))
		draw_rect(Rect2(hp.position, Vector2(hp.size.x, hp.size.y * 0.4)), Color("#ff6b6b"))
		draw_rect(Rect2(hp.position + Vector2(0, hp.size.y * 0.78), Vector2(hp.size.x, hp.size.y * 0.22)), Color("#9c1f2c"))
	# Hearts in ink (not in training).
	if not duel.tutorial:
		for i in duel.max_hearts:
			_heart(Vector2(44 + i * 54, size.y - 62), 1.0, i < duel.hearts)
	_draw_gauge()
	# Combo.
	if duel.combo >= 2:
		var cx := size.x * 0.5
		UiKit.draw_text(self, UiKit.t("x%d COMBO") % duel.combo, cx, size.y - 40, 34, Color("#ffc93c"), 10)
	# Parry flash.
	if _flash > 0.0:
		var col2 := Color(1.0, 0.85, 0.3, 0.35 * _flash) if _perfect_flash else Color(1, 1, 1, 0.18 * _flash)
		draw_rect(Rect2(Vector2.ZERO, size), col2)
	if duel.slowmo > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.2, 0.15, 0.5, 0.18))
	if duel.frozen > 0.0:
		_draw_frost_edges()
	if duel.rage:
		var rb := 0.5 + 0.5 * sin(t * 5.0)
		UiKit.draw_vignette(self, Rect2(Vector2.ZERO, size), Color(0.9, 0.02, 0.05, 0.45 + 0.3 * rb))
	if duel.ult_t >= 0.0:
		_draw_ult_countdown()
	if not duel.gust.is_empty():
		_draw_gust()
	if duel.inky_line_t > 0.0 and duel.inky_line != "":
		_draw_inky_line()
	if duel.taunt_t > 0.0 and duel.taunt != "":
		_draw_taunt()
	if not _banner.is_empty():
		_draw_banner()
	# Pop-up words.
	for p in _pops:
		var a: float = 1.0 - pow(p.t, 3.0)
		var sc := 1.0 + (1.0 - minf(p.t / 0.15, 1.0)) * 0.6
		var at: Vector2 = p.at + Vector2(0, -60.0 * p.t)
		draw_set_transform(at, 0.0, Vector2(sc, sc))
		var fs := 54 if p.text in ["PERFECT!", "CRITICAL!"] else 40
		var w := f.get_string_size(p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# Keep the word on screen (the outer lanes are near the edges).
		var half := w * 0.5 * sc + 16.0
		draw_set_transform(Vector2(clampf(at.x, half, size.x - half), at.y), 0.0, Vector2(sc, sc))
		draw_string_outline(f, Vector2(-w * 0.5, 0), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color(UiKit.INK_DARK, a))
		draw_string(f, Vector2(-w * 0.5, 0), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(p.col, a))
		draw_set_transform_matrix(Transform2D.IDENTITY)
	# Training: the monk's speech bubble / current task.
	if duel.tutorial and (duel.state == duel.State.TALK or duel.state == duel.State.WON):
		_draw_bubble(duel.said, duel.state == duel.State.TALK)
	elif duel.tutorial and duel.state == duel.State.PLAY:
		var l: Dictionary = duel.lesson()
		if l.has("task") and Bosses.TASK_TEXT.has(l.task):
			# The task on a strip of parchment, with a dot for each one done.
			var txt := String(Bosses.TASK_TEXT[l.task])
			var n := int(l.count)
			var tw := UiKit.font(900).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
			var w := tw + 60.0 + n * 30.0
			var pr := Rect2(Vector2((size.x - w) * 0.5, top + 150), Vector2(w, 64))
			UiKit.draw_parchment(self, pr, Color.WHITE, 8, 3.5)
			draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, -0.12, Vector2(pr.position.x + 24, pr.get_center().y + 10)))
			draw_string(UiKit.font(900), Vector2.ZERO, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UiKit.INK_DARK)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			for i in n:
				var dc := Vector2(pr.position.x + 40.0 + tw + i * 30.0, pr.get_center().y)
				draw_circle(dc, 10.0, UiKit.INK_DARK)
				if i >= duel.task_count:
					draw_circle(dc, 7.0, Color("#f6ead0"))


func _draw_bubble(text: String, tap_hint: bool) -> void:
	var r := Rect2(Vector2(20, size.y - 330), Vector2(size.x - 40, 230))
	UiKit.draw_parchment(self, r, Color.WHITE, 9, 4.5)
	if _boss_face != null:
		var face := Rect2(r.position + Vector2(18, -70), Vector2(150, 150))
		draw_circle(face.get_center(), 78, UiKit.INK_DARK)
		draw_circle(face.get_center(), 72, Color("#d9ccff"))
		draw_texture_rect_region(_boss_face, face, _face_rect.grow(10))
	var f := UiKit.font(800)
	draw_string(UiKit.font(900), r.position + Vector2(190, 44), String(duel.boss.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#6b4fd8"))
	# Sound bars while he talks.
	var nx := r.position.x + 200.0 + UiKit.font(900).get_string_size(String(duel.boss.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	for i in 4:
		var h := (6.0 + 14.0 * absf(sin(t * (9.0 + i * 2.3) + i))) if Music.voice_playing(0) else 5.0
		draw_line(Vector2(nx + i * 9.0, r.position.y + 35.0 - h * 0.5), Vector2(nx + i * 9.0, r.position.y + 35.0 + h * 0.5),
			Color("#6b4fd8"), 4.0)
	draw_multiline_string(f, r.position + Vector2(30, 112), text, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 60, 28, 3,
		UiKit.INK_DARK)
	if tap_hint:
		var a := 0.5 + 0.5 * sin(t * 4.0)
		UiKit.draw_text(self, "TAP TO CONTINUE", r.get_center().x, r.end.y - 18, 20, Color(UiKit.MUTED, a), 0, 800)


func _draw_intro() -> void:
	var k: float = duel.intro_t
	var s := size
	var slide := 1.0 - pow(1.0 - clampf(k / 0.45, 0.0, 1.0), 3.0)
	var mid := s.y * 0.5
	var tilt := 80.0
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.05, 0.03, 0.1))
	# Inky's half (top): the ink-wave painting, sliding in from the left.
	var lx := -s.x * (1.0 - slide)
	var top_poly := PackedVector2Array([Vector2(lx, 0), Vector2(lx + s.x, 0), Vector2(lx + s.x, mid - tilt), Vector2(lx, mid + tilt)])
	_paint_poly(top_poly, _splash, Vector2(lx, 0), 0.0)
	# The boss's half (bottom): its arena painting, sliding in from the right.
	var rx := s.x * (1.0 - slide)
	var bot_poly := PackedVector2Array([Vector2(rx, mid + tilt), Vector2(rx + s.x, mid - tilt), Vector2(rx + s.x, s.y), Vector2(rx, s.y)])
	var arena: Texture2D = duel.arena_texture()
	if arena != null:
		_paint_poly(bot_poly, arena, Vector2(rx, mid - tilt), 40.0)
	else:
		draw_colored_polygon(bot_poly, Color(duel.boss.get("color", Color("#6b4fd8"))).darkened(0.2))
	# The torn white brush stroke between the halves.
	if slide >= 1.0:
		var a := Vector2(-20, mid + tilt + 8)
		var b := Vector2(s.x + 20, mid - tilt - 8)
		draw_line(a, b, Color(1, 1, 1, 0.95), 22.0, true)
		draw_line(a + Vector2(0, -13), b + Vector2(0, -13), UiKit.INK_DARK, 4.0, true)
		draw_line(a + Vector2(0, 13), b + Vector2(0, 13), UiKit.INK_DARK, 4.0, true)
		for i in 14:
			var u := fmod(i * 0.137 + 0.05, 1.0)
			var p := a.lerp(b, u) + Vector2(0, sin(i * 7.7) * 34.0)
			draw_circle(p, 3.0 + fmod(i * 2.3, 6.0), Color(1, 1, 1, 0.9))
	var f := UiKit.font(900)
	# Inky, big, bobbing on the waves, and his name plaque.
	var bob := sin(t * 3.0) * 8.0
	var ic := Vector2(lx + s.x * 0.3, mid * 0.5 + bob)
	UiKit.draw_glow(self, ic, 190.0, Color(1, 1, 1, 0.45))
	AvatarIcon.paint_drop(self, ic, 118.0, Shop.color(Save.equipped_id("inky"), t * 0.2))
	var ip := Rect2(Vector2(lx + s.x * 0.56, mid * 0.16), Vector2(s.x * 0.4, 128))
	UiKit.draw_parchment(self, ip, Color.WHITE, 21, 5.0)
	_slanted(f, "INKY", Vector2(ip.get_center().x, ip.position.y + 66), 60, UiKit.INK_DARK)
	UiKit.draw_text(self, Save.player_name(), ip.get_center().x, ip.position.y + 104, 26, Color("#c9701e"))
	# The boss, big, on its own ground, and its name plaque.
	var tex := Bosses.texture(duel.boss_id, "cast")
	if tex != null:
		var bh := s.y * 0.44
		var bw := bh * tex.get_width() / tex.get_height()
		var bc := Vector2(rx + s.x * 0.52, mid - 20.0 + bh * 0.5 - sin(t * 2.0) * 6.0)
		UiKit.draw_glow(self, bc, bh * 0.55, Color(Color(duel.boss.get("color", Color.WHITE)).lightened(0.4), 0.45))
		draw_texture_rect(tex, Rect2(bc - Vector2(bw, bh) * 0.5, Vector2(bw, bh)), false)
	var bp := Rect2(Vector2(rx + s.x * 0.12, s.y - 250), Vector2(s.x * 0.76, 186))
	UiKit.draw_parchment(self, bp, Color.WHITE, 33, 5.0)
	_slanted(f, String(duel.boss.name), Vector2(bp.get_center().x, bp.position.y + 70), 58, UiKit.INK_DARK)
	var title := String(duel.boss.get("title", ""))
	UiKit.draw_text(self, title, bp.get_center().x, bp.position.y + 110, 28, Color(duel.boss.get("color", UiKit.MUTED)).darkened(0.2))
	var chip := "Training" if duel.tutorial else String(Bosses.MODE_NAMES.get(duel.mode, "")).capitalize()
	var chip_col: Color = Color("#b9a3f0") if duel.tutorial else Bosses.MODE_COLORS.get(duel.mode, UiKit.MUTED)
	var cw := f.get_string_size(chip, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 44.0
	var cr := Rect2(Vector2(bp.get_center().x - cw * 0.5, bp.position.y + 126), Vector2(cw, 40))
	var cs := StyleBoxFlat.new()
	cs.bg_color = chip_col
	cs.set_corner_radius_all(20)
	cs.set_border_width_all(3)
	cs.border_color = UiKit.INK_DARK
	draw_style_box(cs, cr)
	UiKit.draw_text(self, chip, cr.get_center().x, cr.get_center().y + 9, 24, UiKit.INK_DARK)
	# VS slams in, painted gold with a brush swoosh behind it.
	if k > 0.5:
		var kk := clampf((k - 0.5) / 0.25, 0.0, 1.0)
		var sc := lerpf(3.0, 1.0, kk)
		var vc := Vector2(s.x * 0.5, mid)
		draw_set_transform(vc, -0.12, Vector2(sc, sc))
		var sw := PackedVector2Array()
		for i in 18:
			var u := i / 17.0
			sw.append(Vector2(lerpf(-230, 230, u), sin(u * PI) * -26.0 + 30.0 - u * 20.0))
		draw_polyline(sw, Color(0.18, 0.75, 0.75, 0.85), 30.0, true)
		UiKit.draw_glow(self, Vector2.ZERO, 170.0, Color(1, 0.85, 0.3, 0.55))
		var vw := f.get_string_size("VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 170).x
		draw_string_outline(f, Vector2(-vw * 0.5 + 6, 66), "VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 170, 34, Color(0, 0, 0, 0.35))
		draw_string_outline(f, Vector2(-vw * 0.5, 60), "VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 170, 30, UiKit.INK_DARK)
		draw_string(f, Vector2(-vw * 0.5, 60), "VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 170, Color("#ffc93c"))
		draw_string(f, Vector2(-vw * 0.5, 60), "VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 170, Color(1, 0.95, 0.7, 0.0))
		draw_set_transform_matrix(Transform2D.IDENTITY)
		if kk >= 1.0 and k < 0.9:
			draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, 0.6 * (1.0 - (k - 0.75) / 0.15)))
	if k > 2.1:
		var word := "LESSON TIME!" if duel.tutorial else "FIGHT!"
		var kw := clampf((k - 2.1) / 0.2, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.35 * kw))
		var ww := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 110).x
		draw_set_transform(Vector2(s.x * 0.5, mid), -0.06, Vector2.ONE * lerpf(1.6, 1.0, kw))
		draw_string_outline(f, Vector2(-ww * 0.5, 36), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 110, 26, UiKit.INK_DARK)
		draw_string(f, Vector2(-ww * 0.5, 36), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 110, Color.WHITE)
		draw_set_transform_matrix(Transform2D.IDENTITY)


## A painting stretched over a shape: the picture covers the screen width, its top-left
## pinned at `at` (image_y skips that many pixels off the painting's top).
func _paint_poly(poly: PackedVector2Array, tex: Texture2D, at: Vector2, image_y: float) -> void:
	if tex == null:
		draw_colored_polygon(poly, Color("#2f6fe4"))
		return
	var sc := maxf(size.x / tex.get_width(), size.y / tex.get_height())
	var uvs := PackedVector2Array()
	for p in poly:
		var img := (p - at) / sc + Vector2(0, image_y)
		uvs.append(img / tex.get_size())
	draw_colored_polygon(poly, Color.WHITE, uvs, tex)


## Big hand-lettered text, slanted like a brush stroke, centred on x.
func _slanted(f: Font, text: String, at: Vector2, fs: int, col: Color) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_set_transform_matrix(Transform2D(-0.03, Vector2.ONE, -0.2, at))
	draw_string(f, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## A small rounded difficulty tag (EASY / MEDIUM / NIGHTMARE).
func _chip(at: Vector2, mode: String, fs: int) -> void:
	var f := UiKit.font(900)
	var label := String(Bosses.MODE_NAMES.get(mode, mode.to_upper()))
	var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(at, Vector2(w + fs * 1.4, fs * 1.6))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Bosses.MODE_COLORS.get(mode, UiKit.MUTED)
	sb.set_corner_radius_all(int(r.size.y * 0.5))
	sb.set_border_width_all(3)
	sb.border_color = UiKit.INK_DARK
	draw_style_box(sb, r)
	UiKit.draw_text(self, label, r.get_center().x, r.get_center().y + fs * 0.36, fs, Color.WHITE)


## The boss talking: a bubble next to its head.
func _draw_taunt() -> void:
	var f := UiKit.font(900)
	var fs := 26
	var text: String = duel.taunt
	var full := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w := minf(full, 360.0)
	var lines := ceilf(full / 300.0)
	var box := Vector2(w + 44.0, 24.0 + lines * (fs + 8.0))
	var head: Vector2 = duel.head_pos()
	var left := head.x > size.x * 0.5
	var pos := Vector2(head.x - box.x - 60.0 if left else head.x + 60.0, head.y - box.y - 40.0)
	pos.x = clampf(pos.x, 12.0, size.x - box.x - 12.0)
	pos.y = clampf(pos.y, UiKit.safe_top(get_viewport()) + 110.0, size.y - box.y - 12.0)
	var a := clampf(duel.taunt_t / 0.25, 0.0, 1.0)
	var r := Rect2(pos, box)
	var tail_base := Vector2(clampf(head.x, r.position.x + 30.0, r.end.x - 30.0), r.end.y - 4.0)
	var tip := tail_base.lerp(head, 0.5)
	draw_colored_polygon(PackedVector2Array([tail_base + Vector2(-18, 0), tail_base + Vector2(18, 0), tip]), Color(UiKit.INK_DARK, a))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Color("#f2fbff"), a)
	sb.set_corner_radius_all(22)
	sb.set_border_width_all(4)
	sb.border_color = Color(UiKit.INK_DARK, a)
	draw_style_box(sb, r)
	draw_colored_polygon(PackedVector2Array([tail_base + Vector2(-11, -2), tail_base + Vector2(11, -2), tip.lerp(tail_base, 0.3)]),
		Color(Color("#f2fbff"), a))
	var tc: Color = Color(duel.boss.get("color", UiKit.INK_DARK)).darkened(0.35)
	draw_multiline_string(f, r.position + Vector2(22, 16 + fs), text, HORIZONTAL_ALIGNMENT_CENTER, box.x - 44.0, fs, 3, Color(tc, a))


## "BLIZZARD!" / "AVALANCHE!": a slanted stripe that sweeps across the screen.
func _draw_banner() -> void:
	var k: float = _banner.t
	var slide := 1.0 - pow(1.0 - clampf(k / 0.25, 0.0, 1.0), 3.0)
	var out := clampf((k - 1.35) / 0.35, 0.0, 1.0)
	var y := size.y * 0.42
	var x := lerpf(-size.x, 0.0, slide) + out * size.x * 1.2
	var col: Color = _banner.col
	draw_set_transform(Vector2(x + size.x * 0.5, y), -0.08, Vector2.ONE)
	draw_rect(Rect2(Vector2(-size.x, -70), Vector2(size.x * 2.0, 140)), Color(0.05, 0.1, 0.25, 0.85))
	draw_rect(Rect2(Vector2(-size.x, -70), Vector2(size.x * 2.0, 8)), col)
	draw_rect(Rect2(Vector2(-size.x, 62), Vector2(size.x * 2.0, 8)), col)
	var f := UiKit.font(900)
	var text: String = _banner.text
	var fs := 92
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if tw > size.x - 60.0:
		# Long words shrink to fit the screen.
		fs = int(fs * (size.x - 60.0) / tw)
		tw = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(f, Vector2(-tw * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 20, UiKit.INK_DARK)
	draw_string(f, Vector2(-tw * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Frost creeping in from the screen edges while Inky is frozen.
func _draw_frost_edges() -> void:
	var a: float = clampf(duel.frozen / 0.2, 0.0, 1.0)
	for i in 14:
		var side := i % 4
		var u := fmod(i * 0.37, 1.0)
		var p := Vector2.ZERO
		match side:
			0:
				p = Vector2(u * size.x, 0)
			1:
				p = Vector2(size.x, u * size.y)
			2:
				p = Vector2(u * size.x, size.y)
			_:
				p = Vector2(0, u * size.y)
		UiKit.draw_glow(self, p, 160.0, Color(0.75, 0.93, 1.0, 0.45 * a))


## The boss's seal on the plaque: an ink drop on red for Elder Sumi, a snowflake on deep
## blue for Glacius.
func _draw_seal(c: Vector2, r: float) -> void:
	var ice: bool = duel.is_ice()
	var fire: bool = duel.is_fire()
	var col := Color("#1f3f8f") if ice else (Color("#4a1230") if fire else Color("#b8322f"))
	draw_circle(c + Vector2(2, 3), r + 3.0, Color(0, 0, 0, 0.25))
	draw_circle(c, r + 3.0, UiKit.INK_DARK)
	draw_circle(c, r, col)
	draw_arc(c, r - 6.0, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 2.0, true)
	var ink := Color("#f6ead0")
	if fire:
		# A flame.
		var fp := c + Vector2(0, r * 0.45)
		var outer := PackedVector2Array([fp + Vector2(-r * 0.42, 0), fp + Vector2(-r * 0.3, -r * 0.55), fp + Vector2(-r * 0.05, -r * 0.7),
			fp + Vector2(0, -r * 1.05), fp + Vector2(r * 0.22, -r * 0.62), fp + Vector2(r * 0.42, 0), fp + Vector2(0, r * 0.2)])
		draw_colored_polygon(outer, Color("#ff7a1a"))
		var inner := PackedVector2Array([fp + Vector2(-r * 0.2, 0), fp + Vector2(0, -r * 0.55), fp + Vector2(r * 0.2, 0), fp + Vector2(0, r * 0.1)])
		draw_colored_polygon(inner, Color("#ffe07a"))
	elif ice:
		for i in 6:
			var d := Vector2.from_angle(i * TAU / 6.0 - PI / 2.0)
			draw_line(c, c + d * r * 0.72, Color("#bfefff"), 4.0, true)
			var m := c + d * r * 0.45
			draw_line(m, m + d.rotated(0.7) * r * 0.22, Color("#bfefff"), 3.0, true)
			draw_line(m, m + d.rotated(-0.7) * r * 0.22, Color("#bfefff"), 3.0, true)
		draw_circle(c, r * 0.14, Color.WHITE)
	else:
		draw_colored_polygon(Shapes.drop(c + Vector2(0, r * 0.08), r * 0.52), ink)
		draw_circle(c + Vector2(-r * 0.15, 0), r * 0.1, col)


## A heart drawn in ink (empty: just the outline).
func _heart(c: Vector2, sc: float, full: bool) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := i * TAU / 32.0
		var x := 16.0 * pow(sin(a), 3.0)
		var y := -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))
		pts.append(c + Vector2(x, y) * 1.35 * sc)
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(3, 4))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.3))
	draw_colored_polygon(pts, Color("#d8323f") if full else Color(0.15, 0.1, 0.12, 0.45))
	if full:
		draw_circle(c + Vector2(-9, -8) * sc, 5.0 * sc, Color(1, 1, 1, 0.45))
	var o := pts.duplicate()
	o.append(pts[0])
	draw_polyline(o, UiKit.INK_DARK, 4.0, true)


## The "closer" gauge on the right: a gold blade that fills up, crossed swords on top.
func _draw_gauge() -> void:
	var cb := Rect2(Vector2(size.x - 52, size.y * 0.33), Vector2(30, size.y * 0.38))
	var ck: float = duel.closer
	if ck > 0.85:
		UiKit.draw_glow(self, cb.get_center(), 130.0, Color(1, 0.75, 0.25, 0.35 + 0.3 * sin(t * 10.0)))
	var tip := PackedVector2Array([Vector2(cb.position.x - 2, cb.end.y - 6), Vector2(cb.end.x + 2, cb.end.y - 6),
		Vector2(cb.get_center().x, cb.end.y + 26)])
	draw_colored_polygon(tip, Color("#c9962e"))
	var to := tip.duplicate()
	to.append(tip[0])
	draw_polyline(to, UiKit.INK_DARK, 4.0, true)
	var fr := StyleBoxFlat.new()
	fr.bg_color = Color(0.13, 0.09, 0.07, 0.85)
	fr.set_corner_radius_all(8)
	fr.set_border_width_all(4)
	fr.border_color = Color("#e0b04a")
	draw_style_box(fr, cb)
	var ol := StyleBoxFlat.new()
	ol.draw_center = false
	ol.set_corner_radius_all(10)
	ol.set_border_width_all(3)
	ol.border_color = UiKit.INK_DARK
	draw_style_box(ol, cb.grow(3.0))
	var n := 10
	var gap := 3.0
	var seg_h := (cb.size.y - 10.0 - gap * (n - 1)) / n
	for i in n:
		var y := cb.end.y - 5.0 - (i + 1) * seg_h - i * gap
		var seg := Rect2(Vector2(cb.position.x + 6, y), Vector2(cb.size.x - 12, seg_h))
		var fill := clampf(ck * n - i, 0.0, 1.0)
		draw_rect(seg, Color(0.3, 0.24, 0.18))
		if fill > 0.0:
			var col := Color("#ffe27a").lerp(Color("#f08a24"), float(i) / n)
			draw_rect(Rect2(Vector2(seg.position.x, seg.end.y - seg.size.y * fill), Vector2(seg.size.x, seg.size.y * fill)), col)
			draw_rect(Rect2(Vector2(seg.position.x, seg.end.y - seg.size.y * fill), Vector2(seg.size.x * 0.35, seg.size.y * fill)),
				Color(1, 1, 1, 0.35))
	# The emblem: crossed swords in a gold coin.
	var e := Vector2(cb.get_center().x, cb.position.y - 34)
	draw_circle(e + Vector2(2, 3), 30, Color(0, 0, 0, 0.3))
	draw_circle(e, 30, UiKit.INK_DARK)
	draw_circle(e, 26, Color("#f2c14e"))
	draw_circle(e + Vector2(-6, -6), 12, Color(1, 1, 1, 0.25))
	for sx in [-1.0, 1.0]:
		var a := e + Vector2(-13 * sx, 13)
		var b := e + Vector2(13 * sx, -13)
		draw_line(a, b, UiKit.INK_DARK, 5.0, true)
		draw_line(a + Vector2(-5, -5 * sx).rotated(0.0), a + Vector2(5, 5 * sx), UiKit.INK_DARK, 4.0, true)
	UiKit.draw_text(self, "CLOSER", cb.get_center().x, cb.end.y + 52, 18, Color.WHITE, 6)


## Absolute Zero: a big countdown and where to go.
func _draw_ult_countdown() -> void:
	var left: float = duel.ULT_TIME - duel.ult_t
	var n := int(ceilf(left))
	var f := UiKit.font(900)
	var frac := left - floorf(left)
	var sc := 1.0 + 0.5 * frac * frac
	var c := Vector2(size.x * 0.5, size.y * 0.45)
	draw_set_transform(c, 0.0, Vector2(sc, sc))
	var txt := str(n)
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 180).x
	draw_string_outline(f, Vector2(-w * 0.5, 60), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 180, 30, UiKit.INK_DARK)
	draw_string(f, Vector2(-w * 0.5, 60), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 180, Color("#dff6ff"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var top := UiKit.safe_top(get_viewport())
	var hint := "GET TO THE WARM LIGHT!"
	UiKit.draw_text(self, hint, size.x * 0.5, top + 200, 34, Color("#ffd86b"), 10)


## A gust about to shove Inky: a big wind arrow on the side it blows towards.
func _draw_gust() -> void:
	var gd: float = duel.gust.dir
	var k: float = 1.0 - clampf(float(duel.gust.t) / duel.GUST_WARN, 0.0, 1.0)
	var y := size.y * 0.6
	var x := size.x * 0.5 + gd * (40.0 + 30.0 * sin(t * 12.0))
	var a := 0.6 + 0.4 * sin(t * 14.0)
	for i in 3:
		var p := Vector2(x + gd * i * 46.0, y)
		draw_polyline(PackedVector2Array([p + Vector2(-gd * 30, -40), p, p + Vector2(-gd * 30, 40)]), Color(UiKit.INK_DARK, a), 18.0, true)
		draw_polyline(PackedVector2Array([p + Vector2(-gd * 30, -40), p, p + Vector2(-gd * 30, 40)]), Color(1, 1, 1, a), 10.0, true)
	UiKit.draw_text(self, "GUST!", size.x * 0.5, y - 70.0 - 10.0 * k, 46, Color("#dff6ff"), 12)


## Inky's shout: a little bubble over him.
func _draw_inky_line() -> void:
	var f := UiKit.font(900)
	var fs := 30
	var text: String = duel.inky_line
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 44.0
	var a := clampf(duel.inky_line_t / 0.25, 0.0, 1.0)
	var c := Vector2(clampf(duel.inky_x, w * 0.5 + 12.0, size.x - w * 0.5 - 12.0), duel.inky_y() - 170.0)
	var r := Rect2(c - Vector2(w * 0.5, 30), Vector2(w, 60))
	var tip := Vector2(duel.inky_x, duel.inky_y() - 92.0)
	draw_colored_polygon(PackedVector2Array([Vector2(c.x - 16, r.end.y - 4), Vector2(c.x + 16, r.end.y - 4), tip]), Color(UiKit.INK_DARK, a))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Color("#fff3c4"), a)
	sb.set_corner_radius_all(30)
	sb.set_border_width_all(4)
	sb.border_color = Color(UiKit.INK_DARK, a)
	draw_style_box(sb, r)
	draw_colored_polygon(PackedVector2Array([Vector2(c.x - 10, r.end.y - 6), Vector2(c.x + 10, r.end.y - 6), tip.lerp(Vector2(c.x, r.end.y), 0.35)]),
		Color(Color("#fff3c4"), a))
	UiKit.draw_text(self, text, c.x, c.y + 11, fs, Color(UiKit.INK_DARK, a))


## The final blow's words: cinema bars, Inky's line, then the boss's last words, typed out
## in white at the bottom.
func _draw_finale_text() -> void:
	var dark: float = duel.finale_dark()
	var bar := 110.0 * dark
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, bar)), Color.BLACK)
	draw_rect(Rect2(Vector2(0, size.y - bar), Vector2(size.x, bar)), Color.BLACK)
	var ft: float = duel.finale_t
	var who := ""
	var text := ""
	var start := 0.0
	if ft >= duel.FIN_SAY and ft < duel.FIN_BOSS:
		who = "INKY"
		text = duel.fin_line
		start = duel.FIN_SAY
	elif ft >= duel.FIN_BOSS and ft < duel.FIN_LIGHT:
		who = String(duel.boss.name)
		text = duel.taunt
		start = duel.FIN_BOSS
	if text == "":
		return
	var shown := text.left(int((ft - start) * 34.0))
	var f := UiKit.font(800)
	var y := size.y * 0.8
	UiKit.draw_text(self, who, size.x * 0.5, y - 50.0, 22, Color(0.75, 0.9, 0.82, 0.8 * dark), 0, 900)
	draw_multiline_string(f, Vector2(40, y), shown, HORIZONTAL_ALIGNMENT_CENTER, size.x - 80, 36, 3, Color(1, 1, 1, dark))
