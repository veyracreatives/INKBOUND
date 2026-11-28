extends Control
## Level map: five worlds of ten levels each, a boss at every 10th.
## Finish a level to unlock the next; stars show your best result.

var scroll: ScrollContainer
var sections: Array[Control] = []
var safe_top := 0.0


func _ready() -> void:
	safe_top = UiKit.safe_top(get_viewport())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.make_theme()
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	var bg := Background.new()
	bg_layer.add_child(bg)
	_build()
	_scroll_to_current.call_deferred()


func _build() -> void:
	var header := _label("LEVELS", 84, Color.WHITE, 18)
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.offset_top = safe_top + 20.0
	header.offset_bottom = safe_top + 120.0
	add_child(header)
	var stars := _label("%d / %d STARS" % [Save.total_stars(), Levels.COUNT * 3], 30, UiKit.GOLD, 10)
	stars.set_anchors_preset(Control.PRESET_TOP_WIDE)
	stars.offset_top = safe_top + 110.0
	stars.offset_bottom = safe_top + 150.0
	add_child(stars)

	var back := UiKit.secondary_button("<", 44)
	back.position = Vector2(22, safe_top + 34.0)
	back.size = Vector2(90, 84)
	back.pressed.connect(func() -> void: Session.open_menu())
	add_child(back)

	scroll = ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_top = safe_top + 170.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 30)
	scroll.add_child(list)

	var unlocked := Save.unlocked_level()
	for w in Worlds.LIST.size():
		var info := Worlds.info(w)
		var card := PanelContainer.new()
		var style := UiKit.card_style()
		style.bg_color = (info["top"] as Color).lerp(Color.WHITE, 0.35)
		card.add_theme_stylebox_override("panel", style)
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.custom_minimum_size = Vector2(660, 0)
		list.add_child(card)
		sections.append(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		card.add_child(v)
		v.add_child(_label("WORLD %d" % (w + 1), 26, UiKit.PURPLE, 0))
		v.add_child(_label(String(info["title"]), 44, UiKit.INK_DARK, 0))
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 6)
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(grid)
		for i in Levels.BOSS_EVERY:
			var n := w * Levels.BOSS_EVERY + i + 1
			var b := LevelButton.new()
			b.number = n
			b.stars = Save.stars_for(n)
			b.locked = n > unlocked
			b.boss = Levels.is_boss(n)
			b.current = n == unlocked
			b.tint = info["accent"]
			b.pressed.connect(_pick.bind(b))
			grid.add_child(b)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 80)
	list.add_child(pad)


func _pick(b: LevelButton) -> void:
	if b.locked:
		b.nope()
		Save.vibrate(30)
		return
	Save.vibrate(15)
	Session.play_level(b.number)


func _scroll_to_current() -> void:
	var w := Levels.world_of(Save.unlocked_level())
	if w < sections.size():
		scroll.scroll_vertical = int(sections[w].position.y) - 20


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Session.open_menu()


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
