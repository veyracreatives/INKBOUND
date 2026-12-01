class_name StickerPanel
extends Control
## Full-screen sticker book: a page per world with its three critters (found ones in
## color, the rest as mystery shapes) and the look that filling the page earns.

signal closed

var card: PanelContainer
var count_label: Label
var pages: VBoxContainer
var _slots: Array[Control] = []
var t := 0.0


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
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	card.add_child(outer)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	outer.add_child(head)
	var back := UiKit.secondary_button("‹", 44)
	back.custom_minimum_size = Vector2(96, 84)
	back.pressed.connect(close)
	head.add_child(back)
	var title := _label("STICKER BOOK", 46, UiKit.INK_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	count_label = _label("", 32, UiKit.MUTED)
	head.add_child(count_label)
	var about := _label("Little critters are lost on the islands! Walk Inky past one to rescue it. "
		+ "Fill a page to earn its look in the shop.", 25, UiKit.MUTED)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outer.add_child(about)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	pages = VBoxContainer.new()
	pages.add_theme_constant_override("separation", 18)
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pages)


func open(safe_top := 0.0) -> void:
	(card.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_top = 18.0 + safe_top
	visible = true
	_refresh()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.16)


func close() -> void:
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	for s in _slots:
		s.queue_redraw()


func _refresh() -> void:
	count_label.text = "%d / %d" % [Stickers.found_count(), Stickers.count_all()]
	for c in pages.get_children():
		pages.remove_child(c)
		c.queue_free()
	_slots.clear()
	for w in Stickers.PAGES.size():
		pages.add_child(_page(w))
	UiKit.pass_touches(pages)


func _page(w: int) -> Control:
	var info := Worlds.info(w)
	var done := Stickers.page_done(w)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = (info["top"] as Color).lerp(Color.WHITE, 0.55)
	sb.set_corner_radius_all(28)
	sb.set_border_width_all(4 if done else 3)
	sb.border_color = Color("#e0a412") if done else Color(UiKit.INK_DARK, 0.35)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var name := _label(String(info["title"]), 30, UiKit.INK_DARK)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name)
	top.add_child(_label("%d / 3" % Stickers.page_count(w), 28, Color("#2e9e5b") if done else UiKit.MUTED))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for i in 3:
		var id := String(Stickers.PAGES[w][i][0])
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(190, 190)
		var tilt: float = [-0.06, 0.04, -0.02][i]
		slot.draw.connect(func() -> void: _draw_slot(slot, id, tilt))
		row.add_child(slot)
		_slots.append(slot)
	var reward := Shop.item(Stickers.REWARDS[w])
	var rr := HBoxContainer.new()
	rr.add_theme_constant_override("separation", 12)
	v.add_child(rr)
	var sw := Control.new()
	sw.custom_minimum_size = Vector2(44, 44)
	sw.draw.connect(func() -> void:
		sw.draw_circle(Vector2(22, 22), 20, UiKit.INK_DARK)
		sw.draw_circle(Vector2(22, 22), 16, Shop.color(String(reward.id))))
	rr.add_child(sw)
	var what := "%s %s" % [String(reward.get("name", "")), String(Shop.TITLES[Shop.category_of(String(reward.id))]).to_lower()]
	var txt := ("Earned: " + what + "  ✓") if done else ("Fill the page to earn: " + what)
	var rl := _label(txt, 24, Color("#2e9e5b") if done else UiKit.INK_DARK)
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rr.add_child(rl)
	return p


func _draw_slot(slot: Control, id: String, tilt: float) -> void:
	var c := slot.size * 0.5 + Vector2(0, -10)
	var found := Stickers.has(id)
	slot.draw_set_transform(c, tilt, Vector2.ONE)
	# A die-cut sticker: white with a dark rim and a soft shadow.
	slot.draw_circle(Vector2(4, 7), 72.0, Color(0, 0, 0, 0.12))
	slot.draw_circle(Vector2.ZERO, 72.0, UiKit.INK_DARK if found else Color(UiKit.INK_DARK, 0.25))
	slot.draw_circle(Vector2.ZERO, 68.0, Color.WHITE if found else Color(1, 1, 1, 0.55))
	slot.draw_set_transform_matrix(Transform2D.IDENTITY)
	Stickers.draw(slot, c + Vector2(0, 4), 1.35, id, t, not found)
	var name := String(Stickers.info(id).get("name", "")) if found else "???"
	UiKit.draw_text(slot, name, slot.size.x * 0.5, slot.size.y - 4.0, 24, UiKit.INK_DARK if found else UiKit.MUTED)


func _label(text: String, size_px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiKit.font(900))
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l
