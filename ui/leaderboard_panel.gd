class_name LeaderboardPanel
extends Control
## Top-10 boards: most ink drops collected overall, and the best endless run.
## Everyone can look; players with an online account (13+) appear on them.

signal closed
signal sign_in_requested

const TABS := {"inks": "INKS", "endless": "ENDLESS", "daily": "TODAY"}

var card: PanelContainer
var tab_buttons := {}
var list: VBoxContainer
var status: Label
var you_row: BoardRow
var join_button: Button
var tab := "inks"
var _cache := {}
var _loading := 0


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
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	var title := _text("LEADERBOARD", 52, UiKit.INK_DARK)
	v.add_child(title)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 16)
	v.add_child(tabs)
	for key in TABS:
		var b := UiKit.secondary_button(String(TABS[key]), 34)
		b.custom_minimum_size = Vector2(190, 80)
		b.pressed.connect(_pick_tab.bind(key))
		tabs.add_child(b)
		tab_buttons[key] = b
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.custom_minimum_size = Vector2(600, 10 * 64 + 9 * 6)
	v.add_child(list)
	status = _text("", 30, UiKit.MUTED)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(status)
	you_row = BoardRow.new()
	you_row.custom_minimum_size = Vector2(600, 64)
	you_row.visible = false
	v.add_child(you_row)
	join_button = UiKit.secondary_button("SIGN IN TO JOIN", 32)
	join_button.custom_minimum_size = Vector2(400, 80)
	join_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	join_button.pressed.connect(func() -> void:
		close()
		sign_in_requested.emit())
	v.add_child(join_button)
	var done := UiKit.primary_button("DONE", 50)
	done.custom_minimum_size = Vector2(360, 104)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(close)
	v.add_child(done)


func open() -> void:
	visible = true
	_cache.clear()
	join_button.visible = Account.can_sign_in() and not Account.is_ranked()
	await get_tree().process_frame
	card.reset_size()
	card.position = (size - card.size) * 0.5
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.9, 0.9)
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	_pick_tab(tab)


func close() -> void:
	visible = false
	closed.emit()


func _pick_tab(key: String) -> void:
	tab = key
	for k in tab_buttons:
		UiKit.restyle(tab_buttons[k], k == key)
	_load(key)


func _load(key: String) -> void:
	if _cache.has(key):
		_show(key)
		return
	_loading += 1
	var ticket := _loading
	_clear_rows()
	status.text = "Loading..."
	status.visible = true
	you_row.visible = false
	if not Account.configured():
		status.text = "Leaderboards are coming soon."
		return
	if Account.is_ranked():
		await Account.push_now()
	var mine := _my_value(key)
	var res: Dictionary
	if key == "daily":
		res = await Account.top_daily()
	else:
		res = await Account.top_scores(key)
	var rank := 0
	if res.ok and Account.is_ranked() and mine > 0 and key != "daily":
		rank = await Account.my_rank(key, mine)
	if ticket != _loading or not visible:
		return
	res["rank"] = rank
	_cache[key] = res
	if tab == key:
		_show(key)


func _show(key: String) -> void:
	_clear_rows()
	var res: Dictionary = _cache[key]
	var rows: Array = res.rows
	status.visible = not res.ok or rows.is_empty()
	if not res.ok:
		status.text = "Couldn't load the leaderboard. Check your internet and try again."
	elif rows.is_empty():
		status.text = "Nobody has played today's run yet. Be the first!" if key == "daily" else "Nobody's here yet. Be the first!"
	var in_top := false
	for i in rows.size():
		var row := BoardRow.new()
		row.custom_minimum_size = Vector2(600, 64)
		var d: Dictionary = rows[i]
		row.setup(i + 1, d, key, Account.is_ranked() and String(d.uid) == Account.uid)
		in_top = in_top or row.me
		list.add_child(row)
		row.modulate.a = 0.0
		row.create_tween().tween_property(row, "modulate:a", 1.0, 0.2).set_delay(i * 0.035)
	you_row.visible = res.ok and Account.is_ranked() and not in_top and _my_value(key) > 0
	if you_row.visible:
		you_row.setup(int(res.get("rank", 0)), {"name": Save.player_name(), "avatar": Save.avatar,
			"level": Profile.level(), "value": _my_value(key), "vip": Save.vip}, key, true)


func _clear_rows() -> void:
	for c in list.get_children():
		if c != status:
			list.remove_child(c)
			c.queue_free()


static func _my_value(key: String) -> int:
	match key:
		"inks":
			return Save.total_drops
		"daily":
			return Goals.daily_best()
	return Save.best


func _text(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiKit.font(900 if size >= 36 else 800))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.custom_minimum_size.x = 600
	return l


## One line on a board: place, portrait, name, level and score.
class BoardRow:
	extends Control

	var rank := 0
	var data := {}
	var kind := "inks"
	var me := false

	func setup(place: int, d: Dictionary, key: String, is_me: bool) -> void:
		rank = place
		data = d
		kind = key
		me = is_me
		queue_redraw()

	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		if bool(data.get("vip", false)):
			queue_redraw()

	func _draw() -> void:
		var h := size.y
		var vip := bool(data.get("vip", false))
		if vip:
			VipStyle.plate(self, Rect2(Vector2.ZERO, size), t + rank * 0.37)
			if me:
				draw_style_box(_ring(), Rect2(Vector2.ZERO, size))
		else:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("#ffe2c4") if me else Color("#fff4dc")
			sb.set_corner_radius_all(int(h * 0.5))
			sb.set_border_width_all(4 if me else 3)
			sb.border_color = UiKit.ORANGE if me else Color(UiKit.INK_DARK, 0.35)
			draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var c := Vector2(h * 0.62, h * 0.5)
		var medals := [Color("#ffc93c"), Color("#c9d3e0"), Color("#e09a5c")]
		if rank >= 1 and rank <= 3:
			draw_circle(c, h * 0.34, UiKit.INK_DARK)
			draw_circle(c, h * 0.34 - 3.0, medals[rank - 1])
			UiKit.draw_text(self, str(rank), c.x, c.y + 10.0, 28, UiKit.INK_DARK)
		else:
			UiKit.draw_text(self, str(rank) if rank > 0 else "-", c.x, c.y + 10.0, 28 if rank < 100 else 22, UiKit.INK_DARK)
		if vip:
			VipStyle.ring(self, Vector2(h * 1.6, h * 0.5), h * 0.4, t)
		AvatarIcon.paint(self, Vector2(h * 1.6, h * 0.5), h * 0.4, int(data.get("avatar", 0)))
		if vip:
			VipStyle.crown(self, Vector2(h * 1.38, h * 0.2), h * 0.36, t)
		var f := UiKit.font(900)
		var x := h * 2.15
		var value := ProfileCard._num(int(data.get("value", 0))) + (" m" if kind != "inks" else "")
		var vw := f.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var name_w := size.x - x - vw - 40.0
		var label := String(data.get("name", "")) + ("  (you)" if me else "")
		draw_string(f, Vector2(x, h * 0.48), label, HORIZONTAL_ALIGNMENT_LEFT, name_w, 26,
			VipStyle.BROWN if vip else UiKit.INK_DARK, TextServer.JUSTIFICATION_NONE)
		draw_string(UiKit.font(800), Vector2(x, h * 0.82), UiKit.t("VIP  •  LEVEL %d" if vip else "LEVEL %d") % int(data.get("level", 1)),
			HORIZONTAL_ALIGNMENT_LEFT, name_w, 19, VipStyle.GOLD_DEEP if vip else UiKit.MUTED)
		draw_string(f, Vector2(size.x - vw - 24.0, h * 0.63), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 30,
			UiKit.ORANGE_DARK if me else UiKit.INK_DARK)

	static func _ring() -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.set_corner_radius_all(32)
		sb.set_border_width_all(4)
		sb.border_color = UiKit.ORANGE
		return sb
