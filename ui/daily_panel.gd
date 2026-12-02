class_name DailyPanel
extends Control
## Full-screen "DAILY" page: the 7-day login reward, today's three missions and the daily
## run (same world for everyone today, with its own leaderboard).

signal closed
signal play_daily
signal open_board
signal admin_changed

var card: PanelContainer
var wallet: ShopPanel.WalletPill
var calendar: Calendar
var claim_btn: Button
var mission_box: VBoxContainer
var best_label: Label
var reset_label: Label
var code_edit: LineEdit
var code_note: Label
var redeem_edit: LineEdit
var redeem_note: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	card = PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = UiKit.CREAM
	bg.content_margin_left = 22
	bg.content_margin_right = 22
	bg.content_margin_bottom = 26
	bg.content_margin_top = 18
	card.add_theme_stylebox_override("panel", bg)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(card)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	var title := _label("DAILY", 54, UiKit.INK_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	wallet = ShopPanel.WalletPill.new()
	wallet.custom_minimum_size = Vector2(210, 72)
	head.add_child(wallet)
	var x := UiKit.secondary_button("", 30)
	x.custom_minimum_size = Vector2(76, 76)
	x.draw.connect(func() -> void:
		var c := x.size * 0.5 + Vector2(0, -3)
		x.draw_line(c + Vector2(-14, -14), c + Vector2(14, 14), UiKit.INK_DARK, 7.0, true)
		x.draw_line(c + Vector2(-14, 14), c + Vector2(14, -14), UiKit.INK_DARK, 7.0, true))
	x.pressed.connect(close)
	head.add_child(x)

	# Daily reward.
	v.add_child(_section("DAILY REWARD"))
	calendar = Calendar.new()
	calendar.custom_minimum_size = Vector2(0, 150)
	v.add_child(calendar)
	claim_btn = UiKit.primary_button("CLAIM", 44)
	claim_btn.custom_minimum_size = Vector2(360, 100)
	claim_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	claim_btn.pressed.connect(func() -> void:
		var ink := Goals.claim_reward()
		if ink > 0:
			wallet.bump()
			calendar.pop()
			Save.vibrate(50)
		_refresh())
	v.add_child(claim_btn)

	# Missions.
	v.add_child(_section("TODAY'S MISSIONS"))
	mission_box = VBoxContainer.new()
	mission_box.add_theme_constant_override("separation", 12)
	v.add_child(mission_box)
	reset_label = _label("", 24, UiKit.MUTED)
	reset_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(reset_label)

	# Daily run.
	v.add_child(_section("DAILY RUN"))
	var run := PanelContainer.new()
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color("#e3f3ff")
	rs.set_corner_radius_all(28)
	rs.set_border_width_all(4)
	rs.border_color = UiKit.INK_DARK
	rs.content_margin_left = 22
	rs.content_margin_right = 22
	rs.content_margin_top = 16
	rs.content_margin_bottom = 18
	run.add_theme_stylebox_override("panel", rs)
	v.add_child(run)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	run.add_child(rv)
	var tw: Dictionary = Goals.TWISTS[Goals.daily_twist()]
	var about := _label(UiKit.t("Today: %s! %s The same run for everyone. How far can you get?") % [UiKit.t(String(tw.name)), UiKit.t(String(tw.text))],
		26, UiKit.INK_DARK)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(about)
	best_label = _label("", 30, UiKit.INK_DARK)
	rv.add_child(best_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_child(row)
	var play := UiKit.primary_button("PLAY", 42)
	play.custom_minimum_size = Vector2(270, 96)
	play.pressed.connect(func() -> void: play_daily.emit())
	row.add_child(play)
	var board := UiKit.secondary_button("BOARD", 36)
	board.custom_minimum_size = Vector2(230, 96)
	board.pressed.connect(func() -> void: open_board.emit())
	row.add_child(board)
	# A friend's challenge code.
	var ch := PanelContainer.new()
	ch.add_theme_stylebox_override("panel", rs.duplicate())
	v.add_child(ch)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	ch.add_child(cv)
	cv.add_child(_label("FRIEND CHALLENGE", 32, UiKit.INK_DARK))
	var cabout := _label("Got a code from a friend? Play their exact run and beat their distance!", 24, UiKit.MUTED)
	cabout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(cabout)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 12)
	cv.add_child(crow)
	code_edit = LineEdit.new()
	code_edit.placeholder_text = "XXXX-XXXX-XXXX"
	code_edit.max_length = 16
	code_edit.custom_minimum_size = Vector2(0, 86)
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.add_theme_font_override("font", UiKit.font(900))
	code_edit.add_theme_font_size_override("font_size", 34)
	code_edit.text_submitted.connect(func(_t: String) -> void: _try_code())
	crow.add_child(code_edit)
	var go := UiKit.primary_button("PLAY", 36)
	go.custom_minimum_size = Vector2(170, 86)
	go.pressed.connect(_try_code)
	crow.add_child(go)
	code_note = _label("", 24, Color("#c0392b"))
	cv.add_child(code_note)
	# Redeem a code (the tester code turns on admin mode).
	var rd := PanelContainer.new()
	rd.add_theme_stylebox_override("panel", rs.duplicate())
	v.add_child(rd)
	var rv2 := VBoxContainer.new()
	rv2.add_theme_constant_override("separation", 10)
	rd.add_child(rv2)
	rv2.add_child(_label("REDEEM CODE", 32, UiKit.INK_DARK))
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 12)
	rv2.add_child(rrow)
	redeem_edit = LineEdit.new()
	redeem_edit.placeholder_text = "Paste a code"
	redeem_edit.custom_minimum_size = Vector2(0, 86)
	redeem_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	redeem_edit.add_theme_font_override("font", UiKit.font(800))
	redeem_edit.add_theme_font_size_override("font_size", 26)
	redeem_edit.text_submitted.connect(func(_t: String) -> void: _try_redeem())
	rrow.add_child(redeem_edit)
	var rgo := UiKit.primary_button("REDEEM", 32)
	rgo.custom_minimum_size = Vector2(190, 86)
	rgo.pressed.connect(_try_redeem)
	rrow.add_child(rgo)
	redeem_note = _label("", 24, Color("#c0392b"))
	redeem_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv2.add_child(redeem_note)
	Goals.changed.connect(func() -> void:
		if visible:
			_refresh())


func _try_redeem() -> void:
	if Admin.redeem(redeem_edit.text):
		redeem_edit.text = ""
		redeem_note.text = "Admin mode is ON! Turn it off any time from the home screen."
		redeem_note.add_theme_color_override("font_color", Color("#2e9e5b"))
		Music.sfx("unlock_fanfare", 1.0, -3.0)
		Save.vibrate(60)
		admin_changed.emit()
	else:
		redeem_note.text = "That code didn't work."
		redeem_note.add_theme_color_override("font_color", Color("#c0392b"))
		Music.sfx("ink_empty", 0.9)


func _try_code() -> void:
	var c := Challenge.decode(code_edit.text)
	if c.is_empty():
		code_note.text = "That code doesn't look right. Check it and try again!"
		return
	code_note.text = ""
	Session.play_challenge(c)


func open(safe_top := 0.0) -> void:
	(card.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_top = 18.0 + safe_top
	visible = true
	wallet.snap()
	_refresh()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.16)


func close() -> void:
	visible = false
	closed.emit()


func _process(_delta: float) -> void:
	if not visible:
		return
	var s := Goals.seconds_to_reset()
	reset_label.text = UiKit.t("New missions in %dh %02dm") % [s / 3600, (s % 3600) / 60]
	claim_btn.modulate.a = 0.5 if claim_btn.disabled else 1.0


func _refresh() -> void:
	var ready := Goals.reward_ready()
	var day := Goals.streak_today()
	claim_btn.disabled = not ready
	claim_btn.text = (UiKit.t("CLAIM  +%d") % Goals.STREAK_REWARDS[day - 1]) if ready else "COME BACK TOMORROW"
	calendar.today = day
	calendar.claimed_today = not ready
	calendar.queue_redraw()
	for c in mission_box.get_children():
		mission_box.remove_child(c)
		c.queue_free()
	var list := Goals.missions()
	for i in list.size():
		mission_box.add_child(_mission_row(i, list[i]))
	UiKit.pass_touches(card)
	var best := Goals.daily_best()
	best_label.text = (UiKit.t("Your best today: %d m") % best) if best > 0 else "You haven't played today's run yet."


func _mission_row(i: int, m: Dictionary) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	var done := Goals.mission_done(m)
	sb.bg_color = Color("#e8f7ec") if m.claimed else Color("#fff4dc")
	sb.set_corner_radius_all(26)
	sb.set_border_width_all(4 if done and not m.claimed else 3)
	sb.border_color = Color("#2e9e5b") if done else Color(UiKit.INK_DARK, 0.35)
	sb.content_margin_left = 20
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	var t := _label(Goals.mission_text(m), 27, UiKit.INK_DARK)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 30)
	bar.draw.connect(func() -> void:
		var r := Rect2(Vector2(0, 2), Vector2(bar.size.x * 0.62, 24))
		ProfileBadge.draw_xp_bar(bar, r, float(m.progress) / float(m.target))
		bar.draw_string(UiKit.font(800), Vector2(r.end.x + 12, 22), "%d / %d" % [int(m.progress), int(m.target)],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UiKit.MUTED))
	col.add_child(bar)
	var btn: Button
	if m.claimed:
		btn = UiKit.secondary_button("DONE", 28)
		btn.disabled = true
		btn.modulate.a = 0.55
	elif done:
		btn = UiKit.primary_button("+%d" % int(m.reward), 32)
		btn.pressed.connect(func() -> void:
			if Goals.claim_mission(i) > 0:
				wallet.bump()
				Save.vibrate(30)
			_refresh())
	else:
		btn = UiKit.secondary_button("+%d" % int(m.reward), 28)
		btn.disabled = true
		btn.modulate.a = 0.6
	btn.custom_minimum_size = Vector2(130, 76)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(btn)
	return p


func _section(t: String) -> Label:
	var l := _label(t, 30, UiKit.PURPLE)
	return l


func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiKit.font(900 if size >= 30 else 800))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


## Seven day tiles: claimed days get a tick, today glows, day 7 is a chest.
class Calendar:
	extends Control

	var today := 1
	var claimed_today := false
	var t := 0.0
	var _pop := 0.0

	func pop() -> void:
		_pop = 1.0

	func _process(delta: float) -> void:
		t += delta
		_pop = maxf(0.0, _pop - delta * 2.5)
		queue_redraw()

	func _draw() -> void:
		var n := 7
		var gap := 8.0
		var w := (size.x - gap * (n - 1)) / n
		for i in n:
			var day := i + 1
			var r := Rect2(Vector2(i * (w + gap), 10), Vector2(w, size.y - 20))
			var is_today := day == today
			var got := day < today or (is_today and claimed_today)
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(18)
			sb.set_border_width_all(5 if is_today else 3)
			if got:
				sb.bg_color = Color("#e8f7ec")
				sb.border_color = Color("#2e9e5b")
			elif is_today:
				sb.bg_color = Color("#fff1c4")
				sb.border_color = UiKit.ORANGE
			else:
				sb.bg_color = Color("#f3ead6")
				sb.border_color = Color(UiKit.INK_DARK, 0.3)
			var grow := (sin(t * 4.0) * 3.0 if is_today and not claimed_today else 0.0) + _pop * 8.0 * float(is_today)
			draw_style_box(sb, r.grow(grow))
			UiKit.draw_text(self, UiKit.t("DAY %d") % day, r.get_center().x, r.position.y + 28, 18, UiKit.MUTED)
			var c := r.get_center() + Vector2(0, 6)
			if day == 7:
				_chest(c, w * 0.34)
			else:
				ShopPanel.WalletPill.drop_icon(self, c, w * 0.16)
			UiKit.draw_text(self, "+%d" % Goals.STREAK_REWARDS[i], r.get_center().x, r.end.y - 12, 22,
				UiKit.INK_DARK)
			if got:
				var k := c + Vector2(w * 0.2, w * 0.12)
				draw_circle(k, 13, Color("#2e9e5b"))
				draw_polyline(PackedVector2Array([k + Vector2(-6, 0), k + Vector2(-1, 5), k + Vector2(6, -5)]),
					Color.WHITE, 3.0, true)

	func _chest(c: Vector2, s: float) -> void:
		var body := Rect2(c + Vector2(-s, -s * 0.3), Vector2(s * 2, s * 1.1))
		var lid := Rect2(c + Vector2(-s * 1.05, -s * 0.85), Vector2(s * 2.1, s * 0.6))
		draw_rect(body, Color("#c97a2a"))
		draw_rect(lid, Color("#e0902f"))
		draw_rect(body, UiKit.INK_DARK, false, 3.0)
		draw_rect(lid, UiKit.INK_DARK, false, 3.0)
		draw_rect(Rect2(c + Vector2(-s * 0.18, -s * 0.45), Vector2(s * 0.36, s * 0.5)), UiKit.GOLD)
