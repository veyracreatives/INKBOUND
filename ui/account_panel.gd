class_name AccountPanel
extends Control
## The sign-in card shown over the menu: the first-launch age check, the choice of
## Google / email / guest, the email form, and the delete-account confirmation.
## Players under 13 only ever see the age check and play as a guest on the device.

signal closed

var card: PanelContainer
var body: VBoxContainer
var note: Label
var page := ""
var year := 0
var year_label: Label
var age_next: Button
var email_edit: LineEdit
var pass_edit: LineEdit
var _buttons: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.2, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.card_style())
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.offset_left = -320.0
	card.offset_right = 320.0
	add_child(card)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	card.add_child(body)
	Account.changed.connect(_refresh_busy)
	Account.message.connect(_on_message)


## Opens on a page: "age", "choose", "email" or "delete".
func open(which: String) -> void:
	visible = true
	_show(which)
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.9, 0.9)
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)


func close() -> void:
	visible = false
	closed.emit()


func _show(which: String) -> void:
	page = which
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	_buttons.clear()
	match which:
		"age":
			_page_age()
		"choose":
			_page_choose()
		"email":
			_page_email()
		"delete":
			_page_delete()
	note = _text("", 28, UiKit.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)
	_center_card.call_deferred()


func _center_card() -> void:
	card.size = Vector2.ZERO
	card.reset_size()
	card.offset_top = -card.size.y * 0.5
	card.offset_bottom = card.size.y * 0.5
	card.offset_left = -320.0
	card.offset_right = 320.0
	card.pivot_offset = card.size * 0.5


# ------------------------------------------------------------------ pages

func _page_age() -> void:
	body.add_child(_text("Hi there!", 60, UiKit.INK_DARK))
	body.add_child(_text("What year were you born?", 36, UiKit.INK_DARK))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	for step in [-10, -1]:
		row.add_child(_step_button(step))
	year_label = _text("- - - -", 64, UiKit.INK_DARK)
	year_label.custom_minimum_size = Vector2(200, 100)
	row.add_child(year_label)
	for step in [1, 10]:
		row.add_child(_step_button(step))
	age_next = _button("CONTINUE", true, _age_done)
	age_next.disabled = true
	body.add_child(age_next)
	body.add_child(_text("We only use this to pick the right options for you.", 26, UiKit.MUTED))


func _step_button(step: int) -> Button:
	var b := UiKit.secondary_button(("«" if step == -10 else "‹") if step < 0 else ("›" if step == 1 else "»"), 44)
	b.custom_minimum_size = Vector2(84, 92)
	b.pressed.connect(func() -> void:
		var now := int(Time.get_datetime_dict_from_system()["year"])
		if year == 0:
			year = now - 10
		year = clampi(year + step, now - 100, now)
		year_label.text = str(year)
		age_next.disabled = false
		Save.vibrate(8))
	return b


func _age_done() -> void:
	Account.set_birth_year(year)
	if Account.is_child():
		_show_done("You're all set!", "Your progress is saved right here on this device.")
	else:
		_show("choose")


func _show_done(title: String, text: String) -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	_buttons.clear()
	body.add_child(_text(title, 56, UiKit.INK_DARK))
	var t := _text(text, 32, UiKit.INK_DARK)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)
	body.add_child(_button("LET'S PLAY!", true, close))
	note = _text("", 28, UiKit.MUTED)
	body.add_child(note)
	_center_card.call_deferred()


func _page_choose() -> void:
	body.add_child(_text("Save your progress", 50, UiKit.INK_DARK))
	var sub := _text("Keep your stars safe and play on any phone.", 30, UiKit.INK_DARK)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(sub)
	var online := Account.configured()
	var g := _google_button()
	g.disabled = not online
	body.add_child(g)
	var e := _button("USE EMAIL", false, func() -> void: _show("email"))
	e.disabled = not online
	body.add_child(e)
	var already_guest := Account.provider == "anon" and Account.is_cloud()
	var guest := _button("STAY A GUEST" if already_guest else "PLAY AS GUEST", false, _guest)
	body.add_child(guest)
	var hint := "You can sign in any time from Settings." if online else "Online sign-in is coming soon. Your progress is saved on this phone."
	var h := _text(hint, 26, UiKit.MUTED)
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(h)


func _page_email() -> void:
	body.add_child(_text("Use email", 50, UiKit.INK_DARK))
	email_edit = _edit("Email", false)
	email_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	body.add_child(email_edit)
	pass_edit = _edit("Password (6+ characters)", true)
	body.add_child(pass_edit)
	body.add_child(_button("SIGN IN", true, func() -> void: _email(false)))
	body.add_child(_button("CREATE ACCOUNT", false, func() -> void: _email(true)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	body.add_child(row)
	row.add_child(_link("Forgot password?", func() -> void:
		Account.send_password_reset(email_edit.text)))
	row.add_child(_link("Back", func() -> void: _show("choose")))


func _page_delete() -> void:
	body.add_child(_text("Delete account?", 50, UiKit.INK_DARK))
	var t := _text("This deletes your online account and its saved progress. What's on this phone stays.", 30, UiKit.INK_DARK)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)
	var del := _button("DELETE", true, func() -> void:
		if await Account.delete_account():
			close())
	body.add_child(del)
	body.add_child(_button("CANCEL", false, close))


# ------------------------------------------------------------------ actions

func _guest() -> void:
	await Account.play_as_guest()
	close()


func _email(create: bool) -> void:
	var ok: bool
	if create:
		ok = await Account.sign_up_email(email_edit.text, pass_edit.text)
	else:
		ok = await Account.sign_in_email(email_edit.text, pass_edit.text)
	if ok:
		close()


func _google() -> void:
	if not Account.google_available():
		note.text = "Google sign-in isn't available on this device yet."
		return
	Account.sign_in_google()
	while Account.busy:
		await Account.changed
	if Account.provider == "google":
		close()


func _on_message(text: String) -> void:
	if visible and note != null and is_instance_valid(note):
		note.text = text


func _refresh_busy() -> void:
	for b in _buttons:
		if is_instance_valid(b):
			b.modulate.a = 0.5 if Account.busy else 1.0
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE if Account.busy else Control.MOUSE_FILTER_STOP
	if Account.busy and note != null and is_instance_valid(note):
		note.text = "One moment..."


# ------------------------------------------------------------------ widgets

func _text(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiKit.font(900 if size >= 40 else 800))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.custom_minimum_size.x = 540
	return l


func _button(t: String, primary: bool, on_press: Callable) -> Button:
	var b := UiKit.primary_button(t, 44) if primary else UiKit.secondary_button(t, 38)
	b.custom_minimum_size = Vector2(500, 100 if primary else 92)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(on_press)
	_buttons.append(b)
	return b


func _google_button() -> Button:
	var b := UiKit.secondary_button("CONTINUE WITH GOOGLE", 32)
	b.custom_minimum_size = Vector2(540, 96)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for key in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := b.get_theme_stylebox(key).duplicate() as StyleBoxFlat
		sb.content_margin_left = 84
		b.add_theme_stylebox_override(key, sb)
	b.pressed.connect(_google)
	b.draw.connect(func() -> void:
		var c := Vector2(46, b.size.y * 0.5)
		var r := 20.0
		var cols := [Color("#ea4335"), Color("#fbbc05"), Color("#34a853"), Color("#4285f4")]
		for i in 4:
			b.draw_arc(c, r, -PI * 0.25 + i * PI * 0.5 - (0.0 if i < 3 else 0.35), -PI * 0.25 + (i + 1) * PI * 0.5, 10, cols[i], 8.0, true)
		b.draw_line(c, c + Vector2(r + 4, 0), cols[3], 8.0))
	_buttons.append(b)
	return b


func _edit(placeholder: String, secret: bool) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.secret = secret
	e.custom_minimum_size = Vector2(500, 88)
	e.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	e.add_theme_font_override("font", UiKit.font(800))
	e.add_theme_font_size_override("font_size", 34)
	e.add_theme_color_override("font_color", UiKit.INK_DARK)
	e.add_theme_color_override("font_placeholder_color", UiKit.MUTED)
	var s := StyleBoxFlat.new()
	s.bg_color = Color.WHITE
	s.set_corner_radius_all(24)
	s.set_border_width_all(5)
	s.border_color = UiKit.INK_DARK
	s.content_margin_left = 24
	s.content_margin_right = 24
	e.add_theme_stylebox_override("normal", s)
	var f := s.duplicate() as StyleBoxFlat
	f.border_color = UiKit.ORANGE
	e.add_theme_stylebox_override("focus", f)
	return e


func _link(t: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UiKit.font(800))
	b.add_theme_font_size_override("font_size", 30)
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(key, UiKit.BLUE)
	b.pressed.connect(on_press)
	return b
