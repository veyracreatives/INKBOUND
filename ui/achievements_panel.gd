class_name AchievementsPanel
extends Control
## Full-screen list of all achievements: badge, name, how to get it, progress and reward.

signal closed

var card: PanelContainer
var list: VBoxContainer
var count_label: Label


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
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := Label.new()
	title.text = "ACHIEVEMENTS"
	title.add_theme_font_override("font", UiKit.font(900))
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", UiKit.INK_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var x := UiKit.secondary_button("", 30)
	x.custom_minimum_size = Vector2(76, 76)
	x.draw.connect(func() -> void:
		var c := x.size * 0.5 + Vector2(0, -3)
		x.draw_line(c + Vector2(-14, -14), c + Vector2(14, 14), UiKit.INK_DARK, 7.0, true)
		x.draw_line(c + Vector2(-14, 14), c + Vector2(14, -14), UiKit.INK_DARK, 7.0, true))
	x.pressed.connect(close)
	head.add_child(x)
	count_label = Label.new()
	count_label.add_theme_font_override("font", UiKit.font(800))
	count_label.add_theme_font_size_override("font_size", 26)
	count_label.add_theme_color_override("font_color", UiKit.MUTED)
	v.add_child(count_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)


func open(safe_top := 0.0) -> void:
	(card.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_top = 18.0 + safe_top
	visible = true
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	for a in Goals.ACHIEVEMENTS:
		var row := Row.new()
		row.data = a
		row.custom_minimum_size = Vector2(0, 112)
		list.add_child(row)
	count_label.text = UiKit.t("%d of %d unlocked") % [Goals.unlocked_count(), Goals.ACHIEVEMENTS.size()]
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.16)


func close() -> void:
	visible = false
	closed.emit()


class Row:
	extends Control

	var data: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var id := String(data[0])
		var got := Goals.unlocked(id)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#fff4dc") if got else Color("#f1ece2")
		sb.set_corner_radius_all(28)
		sb.set_border_width_all(4 if got else 3)
		sb.border_color = Color("#2e9e5b") if got else Color(UiKit.INK_DARK, 0.25)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		BadgeIcon.draw(self, Vector2(60, size.y * 0.5), 40, String(data[4]), got)
		var f := UiKit.font(900)
		var x := 118.0
		var w := size.x - x - 130.0
		draw_string(f, Vector2(x, 44), String(data[1]), HORIZONTAL_ALIGNMENT_LEFT, w, 30,
			UiKit.INK_DARK if got else UiKit.MUTED)
		draw_string(UiKit.font(800), Vector2(x, 74), String(data[2]), HORIZONTAL_ALIGNMENT_LEFT, w, 22, UiKit.MUTED)
		var p := Goals.progress(id)
		if not got and int(p[1]) > 1:
			var r := Rect2(Vector2(x, 84), Vector2(w * 0.7, 16))
			ProfileBadge.draw_xp_bar(self, r, float(p[0]) / float(p[1]))
			draw_string(UiKit.font(800), Vector2(r.end.x + 8, 99), "%s / %s" % [ProfileCard._num(mini(int(p[0]), int(p[1]))),
				ProfileCard._num(int(p[1]))], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiKit.MUTED)
		var reward := "+%d" % int(data[3])
		var rw := f.get_string_size(reward, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		ShopPanel.WalletPill.drop_icon(self, Vector2(size.x - rw - 48, size.y * 0.5 + 2), 12.0)
		draw_string(f, Vector2(size.x - rw - 24, size.y * 0.5 + 12), reward, HORIZONTAL_ALIGNMENT_LEFT, -1, 28,
			Color("#2e9e5b") if got else UiKit.INK_DARK)
