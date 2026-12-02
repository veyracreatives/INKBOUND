class_name ProfileCard
extends Control
## The player's profile: portrait and name (both changeable), level and XP, lifetime
## stats, and whether they're on the leaderboards.

signal closed
signal sign_in_requested
signal achievements_requested

var card: PanelContainer
var portrait: Control
var name_label: Label
var name_note: Label
var vip_chip: Control
var name_editor: NameEditor
var level_label: Label
var xp_bar: Control
var xp_label: Label
var stat_labels := {}
var picks: Array[AvatarIcon] = []
var account_note: Label
var badges: Control
var badges_btn: Button
var sign_in_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.2, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close())
	add_child(dim)
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.card_style())
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	card.add_child(v)

	# Portrait + name.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	v.add_child(top)
	portrait = Control.new()
	portrait.custom_minimum_size = Vector2(170, 170)
	portrait.draw.connect(func() -> void:
		var tt := Time.get_ticks_msec() / 1000.0
		if Save.vip:
			VipStyle.ring(portrait, Vector2(85, 85), 80, tt)
		AvatarIcon.paint(portrait, Vector2(85, 85), 80 if Save.vip else 85, Save.avatar)
		if Save.vip:
			VipStyle.crown(portrait, Vector2(40, 34), 54, tt)
		AvatarIcon.paint_level(portrait, Vector2(140, 142), 30, Profile.level()))
	top.add_child(portrait)
	var nv := VBoxContainer.new()
	nv.alignment = BoxContainer.ALIGNMENT_CENTER
	nv.add_theme_constant_override("separation", 12)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nv)
	vip_chip = Control.new()
	vip_chip.custom_minimum_size = Vector2(150, 50)
	vip_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vip_chip.draw.connect(func() -> void:
		VipStyle.chip(vip_chip, Rect2(Vector2.ZERO, vip_chip.size), Time.get_ticks_msec() / 1000.0))
	nv.add_child(vip_chip)
	name_label = _text("", 44, UiKit.INK_DARK)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.custom_minimum_size.x = 360
	nv.add_child(name_label)
	var rename := UiKit.secondary_button("CHANGE NAME", 28)
	rename.custom_minimum_size = Vector2(270, 76)
	rename.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rename.pressed.connect(func() -> void: name_editor.open())
	nv.add_child(rename)
	name_note = _text("", 22, UiKit.MUTED)
	name_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_note.custom_minimum_size.x = 360
	nv.add_child(name_note)

	# Avatar colors.
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	for i in Profile.AVATARS.size():
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(70, 70)
		for key in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
		var icon := AvatarIcon.new()
		icon.index = i
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.add_child(icon)
		picks.append(icon)
		b.pressed.connect(func() -> void:
			Save.set_avatar(i)
			Save.vibrate(8)
			_refresh())
		row.add_child(b)

	# Level and XP.
	level_label = _text("", 40, UiKit.INK_DARK)
	v.add_child(level_label)
	xp_bar = Control.new()
	xp_bar.custom_minimum_size = Vector2(560, 38)
	xp_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	xp_bar.draw.connect(func() -> void:
		var info := Profile.level_info(Profile.xp())
		ProfileBadge.draw_xp_bar(xp_bar, Rect2(Vector2.ZERO, xp_bar.size), float(info["into"]) / float(info["need"])))
	v.add_child(xp_bar)
	xp_label = _text("", 26, UiKit.MUTED)
	v.add_child(xp_label)

	# Lifetime stats.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(grid)
	for key in ["inks", "endless", "stars", "levels"]:
		grid.add_child(_stat(key))

	# Achievements: the latest badges and a button to see them all.
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(brow)
	badges = Control.new()
	badges.custom_minimum_size = Vector2(250, 64)
	badges.draw.connect(func() -> void:
		var have: Array = Save.goals.get("achievements", [])
		var shown := have.slice(maxi(0, have.size() - 4))
		for i in 4:
			var c := Vector2(32 + i * 62, 32)
			if i < shown.size():
				BadgeIcon.draw(badges, c, 28, String(Goals.achievement(shown[i])[4]))
			else:
				badges.draw_circle(c, 28, Color(UiKit.INK_DARK, 0.12)))
	brow.add_child(badges)
	badges_btn = UiKit.secondary_button("", 26)
	badges_btn.custom_minimum_size = Vector2(290, 70)
	badges_btn.pressed.connect(func() -> void: achievements_requested.emit())
	brow.add_child(badges_btn)

	# Account.
	account_note = _text("", 27, UiKit.INK_DARK)
	account_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(account_note)
	sign_in_button = UiKit.secondary_button("SIGN IN", 34)
	sign_in_button.custom_minimum_size = Vector2(320, 84)
	sign_in_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sign_in_button.pressed.connect(func() -> void:
		close()
		sign_in_requested.emit())
	v.add_child(sign_in_button)
	var done := UiKit.primary_button("DONE", 50)
	done.custom_minimum_size = Vector2(360, 104)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(close)
	v.add_child(done)
	name_editor = NameEditor.new()
	name_editor.visible = false
	add_child(name_editor)
	name_editor.closed.connect(func() -> void:
		name_label.pivot_offset = name_label.size * 0.5
		name_label.scale = Vector2(1.12, 1.12)
		create_tween().tween_property(name_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_refresh())


func _process(_delta: float) -> void:
	if visible and Save.vip:
		portrait.queue_redraw()
		vip_chip.queue_redraw()


func open() -> void:
	visible = true
	_refresh()
	await get_tree().process_frame
	card.reset_size()
	card.position = (size - card.size) * 0.5
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.9, 0.9)
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)


func close() -> void:
	visible = false
	closed.emit()


func _refresh() -> void:
	name_label.text = Save.player_name()
	var wait := Account.rename_wait_days()
	name_note.text = (UiKit.plural("Next change in %d day", "Next change in %d days", "Next change in %d day(s)", wait)) if wait > 0 else ""
	name_note.visible = wait > 0
	var info := Profile.level_info(Profile.xp())
	level_label.text = UiKit.t("LEVEL %d") % int(info["level"])
	xp_label.text = UiKit.t("%d / %d XP to level %d") % [int(info["into"]), int(info["need"]), int(info["level"]) + 1]
	(stat_labels["inks"] as Label).text = _num(Save.total_drops)
	(stat_labels["endless"] as Label).text = "%d m" % Save.best
	(stat_labels["stars"] as Label).text = "%d / %d" % [Save.total_stars(), Levels.COUNT * 3]
	(stat_labels["levels"] as Label).text = "%d / %d" % [Save.level_stars.size(), Levels.COUNT]
	for i in picks.size():
		picks[i].selected = i == Save.avatar
	if Account.is_child():
		account_note.text = "Your progress is saved on this phone."
		sign_in_button.visible = false
	elif Account.is_ranked():
		account_note.text = UiKit.t("You're on the leaderboards as %s.") % Save.player_name()
		sign_in_button.visible = false
	else:
		account_note.text = "Sign in with Google or email to join the leaderboards."
		sign_in_button.visible = Account.can_sign_in()
	vip_chip.visible = Save.vip
	badges_btn.text = UiKit.t("ACHIEVEMENTS %d/%d") % [Goals.unlocked_count(), Goals.ACHIEVEMENTS.size()]
	badges.queue_redraw()
	name_label.add_theme_color_override("font_color", VipStyle.BROWN if Save.vip else UiKit.INK_DARK)
	portrait.queue_redraw()
	xp_bar.queue_redraw()


func _stat(key: String) -> Control:
	var captions := {"inks": "INKS COLLECTED", "endless": "ENDLESS BEST", "stars": "STARS", "levels": "LEVELS DONE"}
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#fff4dc")
	sb.set_corner_radius_all(22)
	sb.set_border_width_all(4)
	sb.border_color = UiKit.INK_DARK
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(272, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var value := _text("0", 42, UiKit.INK_DARK)
	value.custom_minimum_size.x = 0
	v.add_child(value)
	var cap := _text(String(captions[key]), 21, UiKit.MUTED)
	cap.custom_minimum_size.x = 0
	v.add_child(cap)
	stat_labels[key] = value
	return p


static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


func _text(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiKit.font(900 if size >= 36 else 800))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.custom_minimum_size.x = 560
	return l
