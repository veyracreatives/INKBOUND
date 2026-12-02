class_name ShopPanel
extends Control
## The shop (buy looks with ink drops, or the shimmering ones with money) and the
## inventory (put on looks you own). Full screen. Tabs: Inky's color, ribbon color, track
## color. A live preview shows Inky running on the track with the look being viewed tried
## on, and the shop opens with the VIP banner.

signal closed

const NOTES := {"inky": "Inky's color", "ribbon": "Ribbon color", "track": "Color of the road you draw",
	"hat": "What Inky wears on his head",
	"brush": "Inky's blade in boss fights"}

var mode := "shop"
var cat := "inky"
var selected := ""
var card: PanelContainer
var title: Label
var wallet: WalletPill
var preview: ShopPreview
var tab_buttons := {}
var grid: GridContainer
var scroll: ScrollContainer
var info_name: Label
var info_note: Label
var action: Button
var vip_banner: VipBanner
var top_margin := 30.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.2, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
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
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	title = _label("SHOP", 54, UiKit.INK_DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	wallet = WalletPill.new()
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

	vip_banner = VipBanner.new()
	vip_banner.custom_minimum_size = Vector2(0, 118)
	v.add_child(vip_banner)

	preview = ShopPreview.new()
	preview.custom_minimum_size = Vector2(0, 230)
	v.add_child(preview)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	for key in Shop.CATEGORIES:
		var b := UiKit.secondary_button(String(Shop.TITLES[key]), 23)
		b.custom_minimum_size = Vector2(0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for k in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			var st := b.get_theme_stylebox(k)
			if st != null:
				st = st.duplicate()
				st.content_margin_left = 8
				st.content_margin_right = 8
				b.add_theme_stylebox_override(k, st)
		b.pressed.connect(func() -> void:
			cat = key
			selected = Save.equipped_id(cat)
			Save.vibrate(8)
			_refresh())
		tabs.add_child(b)
		tab_buttons[key] = b

	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	center.add_child(grid)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	v.add_child(bar)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 0)
	iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(iv)
	info_name = _label("", 38, UiKit.INK_DARK)
	info_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	iv.add_child(info_name)
	info_note = _label("", 23, UiKit.MUTED)
	info_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	iv.add_child(info_note)
	action = UiKit.primary_button("BUY", 40)
	action.custom_minimum_size = Vector2(270, 100)
	action.pressed.connect(_act)
	bar.add_child(action)
	Store.changed.connect(func() -> void:
		if visible:
			_update_info()
			vip_banner.refresh())
	Store.message.connect(func(t: String) -> void:
		if visible:
			info_note.text = t)


## Opens as "shop" or "inventory".
func open(which: String, safe_top := 0.0) -> void:
	mode = which
	(card.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_top = 18.0 + safe_top
	title.text = "SHOP" if mode == "shop" else "INVENTORY"
	vip_banner.visible = mode == "shop"
	vip_banner.refresh()
	selected = Save.equipped_id(cat)
	visible = true
	wallet.snap()
	_refresh()
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.94, 0.94)
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.16)


func close() -> void:
	visible = false
	closed.emit()


func select(id: String) -> void:
	selected = id
	Save.vibrate(6)
	_update_info()
	for t in grid.get_children():
		t.queue_redraw()


func _refresh() -> void:
	for k in tab_buttons:
		UiKit.restyle(tab_buttons[k], k == cat)
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	for it in Shop.items(cat):
		if mode == "inventory" and not Save.owns(String(it.id)):
			continue
		var tile := ItemTile.new()
		tile.id = String(it.id)
		tile.panel = self
		grid.add_child(tile)
	scroll.scroll_vertical = 0
	_update_info()


func _update_info() -> void:
	var it := Shop.item(selected)
	preview.panel_hat = _preview_id("hat")
	preview.set_look(_preview_id("inky"), _preview_id("ribbon"), _preview_id("track"))
	preview.brush_id = _preview_id("brush") if cat == "brush" else ""
	if it.is_empty():
		info_name.text = ""
		info_note.text = ""
		action.visible = false
		return
	action.visible = true
	info_name.text = String(it.name)
	var note := String(NOTES[cat])
	if Shop.is_special(selected):
		note += ". Shimmers as you play!"
	info_note.text = note
	var price := int(it.price)
	if Shop.sticker_page(selected) >= 0 and not Save.owns(selected):
		action.disabled = true
		action.text = "LOCKED"
		info_note.text = UiKit.t("Fill the %s page of your sticker book to earn it.") % \
			String(Worlds.info(Shop.sticker_page(selected))["title"]).capitalize()
	elif Shop.earned_by(selected) != "" and not Save.owns(selected):
		# Not for sale: won from a boss.
		action.disabled = true
		action.text = "LOCKED"
		info_note.text = UiKit.t("Beat %s on Nightmare to earn it.") % String(Bosses.all()[Shop.earned_by(selected)].name)
	elif Shop.is_money(selected) and not Save.owns(selected):
		var money := Store.price(Store.product_for(selected))
		action.disabled = money == ""
		action.text = ("BUY  " + money) if money != "" else "PREMIUM"
		if money == "":
			info_note.text = note + (" Unlocks through Google Play." if Store.available() else " Available in the Google Play version.")
	elif Save.owns(selected):
		action.disabled = Save.equipped_id(cat) == selected
		action.text = "EQUIPPED" if action.disabled else "EQUIP"
	elif Save.ink_balance() >= price:
		action.disabled = false
		action.text = UiKit.t("BUY  %s") % ProfileCard._num(price)
	else:
		action.disabled = true
		action.text = UiKit.t("NEED %s") % ProfileCard._num(price - Save.ink_balance())
		info_note.text = "Collect more ink drops to unlock this."


func _preview_id(c: String) -> String:
	return selected if c == cat and selected != "" else Save.equipped_id(c)


func _act() -> void:
	if action.disabled or selected == "":
		return
	if Shop.is_money(selected) and not Save.owns(selected):
		Store.buy_look(selected)
		return
	if Save.owns(selected):
		Save.equip(selected)
		Music.sfx("equip")
	elif Save.buy(selected):
		Music.sfx("buy")
		Save.vibrate(40)
		wallet.bump()
	else:
		return
	preview.celebrate()
	_update_info()
	for t in grid.get_children():
		t.queue_redraw()


func _process(_delta: float) -> void:
	if visible:
		action.modulate.a = 0.5 if action.disabled else 1.0


func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiKit.font(900 if size >= 36 else 800))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


## One look in the grid: a preview icon, its name and its price (or OWNED / ON).
class ItemTile:
	extends Control

	var id := ""
	var panel: ShopPanel
	var t := 0.0
	var _press := Vector2.ZERO
	var _down := false

	func _ready() -> void:
		custom_minimum_size = Vector2(204, 214)
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_down = true
				_press = e.position
			elif _down:
				_down = false
				if e.position.distance_to(_press) < 24.0:
					panel.select(id)
		elif e is InputEventMouseMotion and _down and e.position.distance_to(_press) >= 24.0:
			_down = false

	func _draw() -> void:
		var it := Shop.item(id)
		var cat := Shop.category_of(id)
		var sel := panel.selected == id
		var on := Save.equipped_id(cat) == id
		var owned := Save.owns(id)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#fff4dc") if owned or panel.mode == "inventory" else Color("#f3ead6")
		sb.set_corner_radius_all(26)
		var money := Shop.is_money(id)
		sb.set_border_width_all(6 if sel else (4 if money else 3))
		sb.border_color = UiKit.ORANGE if sel else (VipStyle.GOLD_DEEP if money else Color(UiKit.INK_DARK, 0.35))
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var c := Vector2(size.x * 0.5, 82)
		match cat:
			"inky":
				AvatarIcon.paint_drop(self, c + Vector2(0, 16), 34.0, Shop.color(id, t * 0.22))
			"ribbon":
				_bow(c, Shop.color(id, t * 0.22 + 0.4))
			"track":
				var pts := PackedVector2Array()
				for i in 17:
					var f := i / 16.0
					pts.append(Vector2(lerpf(26.0, size.x - 26.0, f), c.y + sin(f * TAU + 0.6) * 18.0))
				Shop.draw_track(self, pts, id, t, 0.85)
			"brush":
				Shop.draw_brush(self, c + Vector2(-30, 44), -0.95, 1.35, id, t, false)
			"hat":
				draw_set_transform(c + Vector2(0, 30), 0.0, Vector2(1.35, 1.35))
				draw_colored_polygon(Shapes.drop(Vector2(0, 4), 25.0), Color("#3a7bf0", 0.25))
				Shop.draw_hat(self, id, t)
				draw_set_transform_matrix(Transform2D.IDENTITY)
		var f := UiKit.font(900)
		UiKit.draw_text(self, String(it.name), size.x * 0.5, 162, 24 if String(it.name).length() < 11 else 21, UiKit.INK_DARK)
		if on:
			UiKit.draw_text(self, "EQUIPPED", size.x * 0.5, 198, 22, Color("#2e9e5b"))
			draw_circle(Vector2(size.x - 26, 26), 17, Color("#2e9e5b"))
			draw_polyline(PackedVector2Array([Vector2(size.x - 34, 26), Vector2(size.x - 28, 32), Vector2(size.x - 17, 19)]),
				Color.WHITE, 4.0, true)
		elif owned:
			UiKit.draw_text(self, "EARNED" if Shop.earned_by(id) != "" or Shop.sticker_page(id) >= 0 \
				else ("OWNED" if int(it.price) > 0 else "FREE"),
				size.x * 0.5, 198, 22, UiKit.MUTED)
		elif Shop.sticker_page(id) >= 0:
			# Locked: earned by filling a sticker-book page.
			UiKit.draw_text(self, "STICKERS", size.x * 0.5, 198, 22, Color("#2f6fe4"))
			draw_circle(Vector2(size.x - 28, 28), 18, Color(0.15, 0.1, 0.2, 0.8))
			draw_rect(Rect2(size.x - 38, 26, 20, 14), Color("#ffc93c"))
			draw_arc(Vector2(size.x - 28, 26), 7, PI, TAU, 10, Color("#ffc93c"), 3.0, true)
		elif Shop.earned_by(id) != "":
			# Locked: won by beating a boss on Nightmare.
			UiKit.draw_text(self, "NIGHTMARE", size.x * 0.5, 198, 22, Color("#b0304a"))
			draw_circle(Vector2(size.x - 28, 28), 18, Color(0.15, 0.1, 0.2, 0.8))
			draw_rect(Rect2(size.x - 38, 26, 20, 14), Color("#ffc93c"))
			draw_arc(Vector2(size.x - 28, 26), 7, PI, TAU, 10, Color("#ffc93c"), 3.0, true)
		elif money:
			var p := Store.price(Store.product_for(id))
			var label := p if p != "" else "PREMIUM"
			var lw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 26.0
			VipStyle.plate(self, Rect2(Vector2(size.x * 0.5 - lw * 0.5, 176), Vector2(lw, 32)), t)
			UiKit.draw_text(self, label, size.x * 0.5, 199, 22, VipStyle.BROWN)
		else:
			var price := ProfileCard._num(int(it.price))
			var can := Save.ink_balance() >= int(it.price)
			var w := f.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			var x0 := size.x * 0.5 - (w + 26.0) * 0.5
			WalletPill.drop_icon(self, Vector2(x0 + 9, 190), 9.0)
			draw_string(f, Vector2(x0 + 24, 199), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 26,
				UiKit.INK_DARK if can else Color("#b04a4a"))

	## A ribbon bow in color col.
	func _bow(c: Vector2, col: Color) -> void:
		var d := Shop.dark(col)
		for side in [-1.0, 1.0]:
			var loop := PackedVector2Array([c, c + Vector2(side * 44, -26), c + Vector2(side * 50, 8), c + Vector2(side * 10, 6)])
			draw_colored_polygon(loop, col)
			var ring := loop.duplicate()
			ring.append(c)
			draw_polyline(ring, d, 4.0, true)
			var tail := PackedVector2Array([c + Vector2(side * 4, 6), c + Vector2(side * 26, 44), c + Vector2(side * 14, 46),
				c + Vector2(side * 0, 10)])
			draw_colored_polygon(tail, col)
			var tr := tail.duplicate()
			tr.append(tail[0])
			draw_polyline(tr, d, 4.0, true)
		draw_circle(c + Vector2(0, -2), 12, d)
		draw_circle(c + Vector2(0, -2), 8, col)


## Ink drops the player can spend: a drop icon and a number that counts on changes.
class WalletPill:
	extends Control

	var shown := 0.0
	var _pop := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func snap() -> void:
		shown = float(Save.ink_balance())

	func bump() -> void:
		_pop = 1.0

	func _process(delta: float) -> void:
		var target := float(Save.ink_balance())
		if absf(shown - target) > 0.5:
			shown = move_toward(shown, target, maxf(30.0, absf(target - shown) * 4.0) * delta)
		_pop = maxf(0.0, _pop - delta * 3.0)
		queue_redraw()

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#e8f6ff")
		sb.set_corner_radius_all(int(size.y * 0.5))
		sb.set_border_width_all(4)
		sb.border_color = UiKit.INK_DARK
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		drop_icon(self, Vector2(38, size.y * 0.5 + 4), 14.0 * (1.0 + _pop * 0.4))
		var f := UiKit.font(900)
		var txt := ProfileCard._num(int(round(shown)))
		var fs := 34 if txt.length() < 6 else 28
		draw_string(f, Vector2(64, size.y * 0.5 + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, size.x - 74, fs, UiKit.INK_DARK)

	## The ink-drop currency icon.
	static func drop_icon(ci: CanvasItem, c: Vector2, r: float) -> void:
		ci.draw_colored_polygon(Shapes.drop(c, r + 3.0), Color("#1a64b8"))
		ci.draw_colored_polygon(Shapes.drop(c, r), Color("#49c6ff"))
		ci.draw_circle(c + Vector2(-r * 0.35, -r * 0.2), r * 0.28, Color(1, 1, 1, 0.85))


## Inky running on a stretch of track, wearing the looks being viewed.
class ShopPreview:
	extends Control

	var inky: Inky
	var track_id := ""
	## A blade to show in Inky's hand (only on the blade tab).
	var brush_id := ""
	var panel_hat := ""
	var t := 0.0
	var _cheer := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		inky = Inky.new()
		inky.scale = Vector2(2.1, 2.1)
		add_child(inky)
		inky.mode = Inky.Mode.RUN

	func set_look(inky_id: String, ribbon_id: String, track: String) -> void:
		inky.inky_id = inky_id
		inky.ribbon_id = ribbon_id
		inky.hat_id = panel_hat
		track_id = track
		queue_redraw()

	func celebrate() -> void:
		_cheer = 1.0
		inky.cheer_t = 1.0

	func _process(delta: float) -> void:
		t += delta
		_cheer = maxf(0.0, _cheer - delta)
		inky.dir = Vector2(1.0, -0.15).normalized()
		inky.position = Vector2(size.x * 0.5, _road_y(size.x * 0.5) - 58.0 - absf(sin(_cheer * PI * 2.0)) * 40.0)
		inky.advance(delta)
		queue_redraw()

	func _road_y(x: float) -> float:
		return size.y * 0.8 + sin(x * 0.012 - t * 3.0) * 10.0

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#dff1ff")
		sb.set_corner_radius_all(28)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		for i in 5:
			var cx := fposmod(i * 190.0 - t * 40.0, size.x + 200.0) - 100.0
			var cy := 50.0 + (i % 2) * 40.0
			for k in 3:
				draw_circle(Vector2(cx + k * 30.0, cy + (k % 2) * 6.0), 24.0 - (k % 2) * 4.0, Color(1, 1, 1, 0.85))
		var pts := PackedVector2Array()
		for i in 25:
			var x := lerpf(-20.0, size.x + 20.0, i / 24.0)
			pts.append(Vector2(x, _road_y(x)))
		Shop.draw_track(self, pts, track_id, t, 1.5)
		if brush_id != "":
			var hand := inky.position + Vector2(52.0, -8.0)
			Shop.draw_brush(self, hand, -1.0 + sin(t * 3.0) * 0.08, 2.0, brush_id, t, _cheer > 0.0)


## The VIP offer at the top of the shop: what VIP gives and the join / manage button.
class VipBanner:
	extends Control

	var button: Button
	var t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		button = UiKit.primary_button("JOIN", 32)
		button.custom_minimum_size = Vector2(210, 80)
		add_child(button)
		button.pressed.connect(func() -> void:
			if Save.vip:
				Store.manage_vip()
			else:
				Store.buy_vip())
		resized.connect(_place)
		refresh()

	func _place() -> void:
		button.size = button.custom_minimum_size
		button.position = Vector2(size.x - button.size.x - 16.0, (size.y - button.size.y) * 0.5)

	func refresh() -> void:
		if button == null:
			return
		if Save.vip:
			button.text = "MANAGE"
			UiKit.restyle(button, false)
		else:
			var p := Store.price(Store.VIP_ID)
			button.text = (UiKit.t("JOIN  %s") % p) if p != "" else "JOIN VIP"
			UiKit.restyle(button, true)
		_place()
		queue_redraw()

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		VipStyle.plate(self, Rect2(Vector2.ZERO, size), t, 30)
		VipStyle.crown(self, Vector2(62, size.y * 0.68), 70, t)
		var x := 112.0
		var f := UiKit.font(900)
		var head := "YOU'RE VIP!" if Save.vip else "BECOME VIP"
		draw_string(f, Vector2(x, size.y * 0.42), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, VipStyle.BROWN)
		draw_string(UiKit.font(800), Vector2(x, size.y * 0.72), UiKit.t("2x ink  •  golden profile"), HORIZONTAL_ALIGNMENT_LEFT,
			-1, 23, VipStyle.BROWN)
		draw_string(UiKit.font(800), Vector2(x, size.y * 0.92), UiKit.t("monthly, cancel anytime" if not Save.vip else "thanks for the support!"),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(VipStyle.BROWN, 0.75))
