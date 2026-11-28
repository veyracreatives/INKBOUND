class_name Hud
extends CanvasLayer
## All on-screen UI: the in-game HUD plus title, pause and game-over screens.
## Laid out with anchors so it adapts to tall and short phones, and keeps clear
## of camera holes / notches using the display's safe area.

signal play_pressed
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal menu_pressed

var root: Control
var play_ui: Control
var score_label: Label
var ink_bar: InkBar
var pause_button: Button
var tip_label: Label
var pause_ui: Control
var over_ui: Control
var over_card: PanelContainer
var over_title: Label
var over_line: Label
var over_score: Label
var over_best: Label
var over_drops: Label
var safe_top := 0.0
var mode := ""


func _ready() -> void:
	layer = 10
	_compute_safe_area()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.make_theme()
	add_child(root)
	_build_play()
	_build_pause()
	_build_over()
	set_mode("title", 0)


func set_mode(m: String, best: int) -> void:
	mode = m
	play_ui.visible = m == "playing" or m == "paused" or m == "dying"
	pause_ui.visible = m == "paused"
	over_ui.visible = m == "over"
	pause_button.disabled = m != "playing"


func update_play(score: int, ink_frac: float, tip: String) -> void:
	score_label.text = "%d m" % score
	ink_bar.value = ink_frac
	if tip_label.text != tip:
		tip_label.text = tip


func ink_empty() -> void:
	ink_bar.shake()


func show_game_over(meters: int, best: int, drops: int, new_best: bool, line: String, reason: String) -> void:
	match reason:
		"blot":
			over_title.text = "Splat!"
		"eraser":
			over_title.text = "Erased!"
		_:
			over_title.text = "You fell!"
	over_line.text = "“%s”" % line
	over_line.visible = line != ""
	over_score.text = "%d m" % meters
	if new_best:
		over_best.text = "NEW BEST!"
		over_best.add_theme_color_override("font_color", UiKit.ORANGE)
	else:
		over_best.text = "Best: %d m" % best
		over_best.add_theme_color_override("font_color", UiKit.INK_DARK)
	over_drops.text = "Ink drops collected: %d" % drops
	over_card.pivot_offset = over_card.size * 0.5
	over_card.scale = Vector2(0.85, 0.85)
	over_card.modulate.a = 0.0
	var tw := over_card.create_tween().set_parallel(true)
	tw.tween_property(over_card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(over_card, "modulate:a", 1.0, 0.2)


# ------------------------------------------------------------------ builders

func _build_play() -> void:
	play_ui = _layer(root)
	score_label = _label("0 m", 76, Color.WHITE, 16)
	_place_wide(score_label, 0.0, safe_top + 14.0, safe_top + 118.0)
	play_ui.add_child(score_label)

	ink_bar = InkBar.new()
	ink_bar.position = Vector2(22, safe_top + 34.0)
	ink_bar.size = Vector2(220, 52)
	play_ui.add_child(ink_bar)

	pause_button = UiKit.secondary_button("II", 40)
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_button.offset_left = -118.0
	pause_button.offset_right = -22.0
	pause_button.offset_top = safe_top + 24.0
	pause_button.offset_bottom = safe_top + 120.0
	pause_button.pressed.connect(func() -> void: pause_pressed.emit())
	play_ui.add_child(pause_button)

	tip_label = _label("", 34, Color.WHITE, 12)
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place_wide(tip_label, 0.0, safe_top + 140.0, safe_top + 230.0)
	tip_label.offset_left = 40.0
	tip_label.offset_right = -40.0
	play_ui.add_child(tip_label)


func _build_pause() -> void:
	pause_ui = _dim(root, 0.55)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 28)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_place_center(box, 0.5, Vector2(440, 640))
	pause_ui.add_child(box)
	box.add_child(_label("Paused", 84, Color.WHITE, 18))
	var resume := UiKit.primary_button("RESUME", 56)
	resume.custom_minimum_size = Vector2(440, 124)
	resume.pressed.connect(func() -> void: resume_pressed.emit())
	box.add_child(resume)
	var restart := UiKit.secondary_button("RESTART", 44)
	restart.custom_minimum_size = Vector2(440, 108)
	restart.pressed.connect(func() -> void: restart_pressed.emit())
	box.add_child(restart)
	var menu := UiKit.secondary_button("MAIN MENU", 44)
	menu.custom_minimum_size = Vector2(440, 108)
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	box.add_child(menu)


func _build_over() -> void:
	over_ui = _dim(root, 0.45)
	over_card = PanelContainer.new()
	over_card.add_theme_stylebox_override("panel", UiKit.card_style())
	_place_center(over_card, 0.42, Vector2(600, 560))
	over_ui.add_child(over_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	over_card.add_child(v)
	over_title = _label("You fell!", 66, UiKit.ORANGE, 10)
	v.add_child(over_title)
	over_line = _label("", 30, UiKit.PURPLE, 0)
	over_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	over_line.custom_minimum_size = Vector2(520, 90)
	over_line.add_theme_font_override("font", UiKit.font(700))
	v.add_child(over_line)
	over_score = _label("0 m", 112, UiKit.INK_DARK, 0)
	v.add_child(over_score)
	over_best = _label("", 40, UiKit.INK_DARK, 0)
	v.add_child(over_best)
	over_drops = _label("", 30, UiKit.MUTED, 0)
	over_drops.add_theme_font_override("font", UiKit.font(700))
	v.add_child(over_drops)

	var retry := UiKit.primary_button("RETRY", 68)
	_place_center(retry, 0.8, Vector2(460, 140))
	retry.pressed.connect(func() -> void: restart_pressed.emit())
	over_ui.add_child(retry)
	var menu := UiKit.secondary_button("MAIN MENU", 40)
	_place_center(menu, 0.8, Vector2(340, 96))
	menu.offset_top += 130.0
	menu.offset_bottom += 130.0
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	over_ui.add_child(menu)


# ------------------------------------------------------------------ helpers

func _compute_safe_area() -> void:
	if not OS.has_feature("mobile"):
		return
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	var vp := get_viewport().get_visible_rect().size
	if win.y > 0:
		safe_top = maxf(0.0, safe.position.y * vp.y / float(win.y))


func _layer(parent: Control) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


func _dim(parent: Control, alpha: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.1, 0.06, 0.25, alpha)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(r)
	return r


func _label(text: String, font_size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UiKit.font(900))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", UiKit.INK_DARK)
		l.add_theme_constant_override("outline_size", outline)
	return l


func _place_wide(c: Control, anchor_y: float, top: float, bottom: float) -> void:
	c.anchor_left = 0.0
	c.anchor_right = 1.0
	c.anchor_top = anchor_y
	c.anchor_bottom = anchor_y
	c.offset_left = 0.0
	c.offset_right = 0.0
	c.offset_top = top
	c.offset_bottom = bottom


func _place_center(c: Control, anchor_y: float, sz: Vector2) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = anchor_y
	c.anchor_bottom = anchor_y
	c.offset_left = -sz.x * 0.5
	c.offset_right = sz.x * 0.5
	c.offset_top = -sz.y * 0.5
	c.offset_bottom = sz.y * 0.5
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
