class_name NameEditor
extends Control
## Small card for changing the player's name: type one or roll a random one.
## Signed-in players reserve it on the leaderboards (unique, once a week).

signal closed

var card: PanelContainer
var edit: LineEdit
var note: Label
var save_button: Button
var dice: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.2, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.card_style())
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	card.add_child(v)
	v.add_child(_text("YOUR NAME", 50, UiKit.INK_DARK))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	edit = LineEdit.new()
	edit.max_length = NameFilter.MAX_LEN
	edit.custom_minimum_size = Vector2(440, 92)
	edit.placeholder_text = "Type a name"
	edit.add_theme_font_override("font", UiKit.font(900))
	edit.add_theme_font_size_override("font_size", 38)
	edit.add_theme_color_override("font_color", UiKit.INK_DARK)
	edit.add_theme_color_override("font_placeholder_color", UiKit.MUTED)
	var s := StyleBoxFlat.new()
	s.bg_color = Color.WHITE
	s.set_corner_radius_all(24)
	s.set_border_width_all(5)
	s.border_color = UiKit.INK_DARK
	s.content_margin_left = 24
	s.content_margin_right = 24
	edit.add_theme_stylebox_override("normal", s)
	var f := s.duplicate() as StyleBoxFlat
	f.border_color = UiKit.ORANGE
	edit.add_theme_stylebox_override("focus", f)
	edit.text_changed.connect(func(_t: String) -> void: _check())
	edit.text_submitted.connect(func(_t: String) -> void: _save())
	row.add_child(edit)
	dice = UiKit.secondary_button("", 30)
	dice.custom_minimum_size = Vector2(92, 92)
	dice.tooltip_text = "Random name"
	dice.draw.connect(_draw_dice)
	dice.pressed.connect(func() -> void:
		edit.text = Profile.name_for(randi() % Profile.ADJECTIVES.size(), randi() % Profile.NOUNS.size())
		Save.vibrate(8)
		_check())
	row.add_child(dice)
	note = _text("", 27, UiKit.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	save_button = UiKit.primary_button("SAVE", 48)
	save_button.custom_minimum_size = Vector2(360, 100)
	save_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	save_button.pressed.connect(_save)
	v.add_child(save_button)
	var cancel := UiKit.secondary_button("CANCEL", 36)
	cancel.custom_minimum_size = Vector2(300, 84)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel.pressed.connect(close)
	v.add_child(cancel)


func open() -> void:
	visible = true
	edit.text = Save.player_name()
	var wait := Account.rename_wait_days()
	edit.editable = wait == 0
	dice.disabled = wait > 0
	_check()
	await get_tree().process_frame
	card.reset_size()
	card.position = Vector2((size.x - card.size.x) * 0.5, maxf(40.0, size.y * 0.24 - card.size.y * 0.5 + 160.0))
	if wait == 0:
		edit.grab_focus()
		edit.caret_column = edit.text.length()


func close() -> void:
	edit.release_focus()
	visible = false
	closed.emit()


## Live hint under the field.
func _check() -> void:
	var wait := Account.rename_wait_days()
	if wait > 0:
		note.text = UiKit.plural("You can change your name again in %d day.", "You can change your name again in %d days.", "You can change your name again in %d day(s).", wait)
		note.add_theme_color_override("font_color", UiKit.MUTED)
		save_button.disabled = true
		return
	var bad := NameFilter.problem(edit.text)
	save_button.disabled = bad != "" or edit.text.strip_edges() == Save.player_name()
	if bad != "" and edit.text.strip_edges().length() >= NameFilter.MIN_LEN:
		note.text = bad
		note.add_theme_color_override("font_color", Color("#c0392b"))
	elif Account.is_ranked():
		note.text = "Names are unique. After this change, you can change it again in a week." if Save.renamed_at > 0 \
			else "Names are unique. Your first change is free, then once a week."
		note.add_theme_color_override("font_color", UiKit.MUTED)
	else:
		note.text = "Sign in to reserve your name on the leaderboards."
		note.add_theme_color_override("font_color", UiKit.MUTED)


func _process(_delta: float) -> void:
	if visible:
		save_button.modulate.a = 0.45 if save_button.disabled else 1.0
		dice.modulate.a = 0.45 if dice.disabled else 1.0


func _save() -> void:
	if save_button.disabled:
		return
	save_button.disabled = true
	note.text = "Saving..."
	var err := await Account.rename(edit.text)
	if err == "":
		Save.vibrate(20)
		close()
	else:
		note.text = err
		note.add_theme_color_override("font_color", Color("#c0392b"))
		save_button.disabled = false


func _draw_dice() -> void:
	var c := dice.size * 0.5 + Vector2(0, -3)
	var r := Rect2(c - Vector2(24, 24), Vector2(48, 48))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.WHITE
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(4)
	sb.border_color = UiKit.INK_DARK
	dice.draw_style_box(sb, r)
	for p in [Vector2(-11, -11), Vector2(11, -11), Vector2(0, 0), Vector2(-11, 11), Vector2(11, 11)]:
		dice.draw_circle(c + p, 4.5, UiKit.INK_DARK)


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
