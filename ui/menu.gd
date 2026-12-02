extends Node3D
## Main menu: a pop-up storybook on sketchbook paper. 3D Inky stands on the book's cliff
## (the book is a Blender render matched to this camera, see tools/blender/make_menu_book.py),
## an ink road swoops to the ink-pot house, and the buttons are painted watercolour ink.
## Touch Inky to make them hop; drag sideways to spin them; their eyes follow your finger.

const DROPLET: PackedScene = preload("res://assets/models/droplet.glb")
const BOOK_JSON := "res://assets/menu/menu_book.json"
## The privacy policy (web/privacy.html, published with Firebase Hosting).
const PRIVACY_URL := "https://inkbound-94055.web.app/privacy.html"
const POKE_LINES := [
	"Hehe! That tickles!", "Boop!", "Draw me a road!", "Again! Again!",
	"I'm ready!", "Careful, I'm wet ink!", "Let's go!",
]
## Space the title needs above the book, and the buttons below it (game pixels).
const TITLE_SPACE := 300.0
const BUTTON_SPACE := 470.0
## Room for the profile badge and leaderboard button above the title.
const HEADER := 112.0
const CREAM := Color("#fff8e8")

var camera: Camera3D
var inky: Inky3D
var inky_home := Vector3.ZERO
var droplets: Array[Node3D] = []
var book := {}
var book_tex: Texture2D
var book_layer: BookPicture
var book_fx: BookFx
var paper: ColorRect
var weather: Weather
var goo: GooLayer
var title_box: Control
var menu_box: Control
var logo: BrushTitle
var subtitle: BrushTitle
var best_label: Label
var play_btn: Button
var endless_btn: Button
var shop_btn: SketchButton
var inventory_btn: SketchButton
var settings_btn: RoundIconButton
var daily_btn: RoundIconButton
var sticker_btn: RoundIconButton
var daily_run_btn: Button
var heroes_btn: SketchButton
var _preview_id := 0
## When back was last pressed on the home screen (ms), for "press back again to exit".
var _back_at := -100000
var admin_bar: PanelContainer
var sticker_panel: StickerPanel
var daily_panel: DailyPanel
var achievements_panel: AchievementsPanel
var shop_panel: ShopPanel
var bubble: Label
var settings_sheet: PanelContainer
var credits_sheet: PanelContainer
var vib_toggle: Button
var narr_toggle: Button
var tutorial_button: Button
var account_panel: AccountPanel
var profile_badge: ProfileBadge
var trophy_btn: TrophyButton
var profile_card: ProfileCard
var board_panel: LeaderboardPanel
var account_label: Label
var account_button: Button
var delete_button: Button
var toast: Label
var toast_t := 0.0
var safe_top := 0.0
var t := 0.0
var pressing := false
var press_pos := Vector2.ZERO
var moved := false
var idle_look := 0.0
var bubble_t := 0.0
## Where the book's full render frame sits on screen, and the book picture inside it.
var frame_rect := Rect2()
var book_rect := Rect2()


func _ready() -> void:
	safe_top = UiKit.safe_top(get_viewport())
	Music.play("menu")
	book = JSON.parse_string(FileAccess.get_file_as_string(BOOK_JSON))
	book_tex = load("res://assets/menu/" + String(book["file"]))
	_build_world()
	_build_ui()
	get_viewport().size_changed.connect(_layout)
	_layout()


## Blender (Z up) -> Godot (Y up).
static func _g(v: Array) -> Vector3:
	return Vector3(float(v[0]), float(v[2]), -float(v[1]))


## A point given in the book render's frame (0..1) -> screen.
func frame_point(p: Vector2) -> Vector2:
	return frame_rect.position + p * frame_rect.size


# ------------------------------------------------------------------ world

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -1
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c9b8ff")
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	paper = ColorRect.new()
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://ui/paper_bg.gdshader")
	paper.material = pm
	bg_layer.add_child(paper)
	weather = Weather.new()
	weather.set_state("petals", 0.0)
	bg_layer.add_child(weather)
	book_layer = BookPicture.new()
	book_layer.menu = self
	book_layer.material = UiKit.watercolor()
	bg_layer.add_child(book_layer)
	book_fx = BookFx.new()
	book_fx.menu = self
	bg_layer.add_child(book_fx)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -34.0, 0.0)
	sun.light_color = Color("#fff3e0")
	sun.light_energy = 0.95
	add_child(sun)

	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = float(book["fov"])
	add_child(camera)
	camera.make_current()
	camera.position = _g(book["camera"])
	camera.look_at(_g(book["target"]))

	inky = Inky3D.new()
	inky_home = _g(book["inky"])
	inky.position = inky_home
	add_child(inky)

	for i in 3:
		var d := DROPLET.instantiate() as Node3D
		add_child(d)
		d.scale = Vector3.ONE * 0.2
		var mi := d.find_child("Droplet", true, false) as MeshInstance3D
		if mi != null:
			mi.material_override = Inky3D.toon(Color("#49c6ff"), 0.9, 0.06)
		droplets.append(d)


## Puts the book (and with it the 3D view) so the title fits above it and the buttons
## below, on any screen shape.
func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var fr: Array = book["frame"]
	var crop: Array = book["crop"]
	var fh := vs.x * float(fr[1]) / float(fr[0])
	var top0 := vs.y * 0.5 - fh * 0.5 + float(crop[1]) * fh
	var bottom0 := vs.y * 0.5 - fh * 0.5 + float(crop[3]) * fh
	var shift := clampf(safe_top + HEADER + TITLE_SPACE - top0, 0.0, maxf(0.0, vs.y - BUTTON_SPACE - bottom0))
	frame_rect = Rect2(0.0, vs.y * 0.5 - fh * 0.5 + shift, vs.x, fh)
	book_rect = Rect2(frame_point(Vector2(float(crop[0]), float(crop[1]))),
		Vector2(float(crop[2]) - float(crop[0]), float(crop[3]) - float(crop[1])) * frame_rect.size)
	# Moving the camera up by v_offset moves the scene down on screen by about this much.
	var focal := vs.x * 0.5 / tan(deg_to_rad(camera.fov * 0.5))
	var depth := camera.position.distance_to(inky_home)
	camera.v_offset = shift * depth / focal
	(paper.material as ShaderMaterial).set_shader_parameter("size", vs)
	_place_ui(vs)
	book_layer.queue_redraw()


# ------------------------------------------------------------------ UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.make_theme()
	layer.add_child(root)

	goo = GooLayer.new()
	root.add_child(goo)

	title_box = _full(root)
	logo = BrushTitle.new()
	logo.text = "INKBOUND"
	logo.font_size = 170
	logo.seed_value = 5
	title_box.add_child(logo)
	subtitle = BrushTitle.new()
	subtitle.text = "DRAW OR DIE"
	subtitle.font_size = 96
	subtitle.ink = Color("#ee5a24")
	subtitle.splatter = false
	subtitle.dashes = true
	subtitle.seed_value = 9
	title_box.add_child(subtitle)
	best_label = _label("", 34, UiKit.INK_DARK, 0)
	if Save.best > 0 or Save.total_stars() > 0:
		best_label.text = UiKit.t("STAGE %d   •   BEST %d m") % [Save.unlocked_level(), Save.best]
	else:
		best_label.text = "NEW HERE?  TAP PLAY!"
	title_box.add_child(best_label)

	menu_box = _full(root)
	play_btn = _ink_button("PLAY", 86, Color("#f0602e"), "play")
	play_btn.pressed.connect(_on_play)
	endless_btn = _ink_button("ENDLESS", 50, Color("#1f9fa8"), "infinity")
	endless_btn.pressed.connect(_on_endless)
	var tw: Dictionary = Goals.TWISTS[Goals.daily_twist()]
	var best := Goals.daily_best()
	daily_run_btn = UiKit.secondary_button(UiKit.t("★ DAILY: %s%s") % [UiKit.t(String(tw.name)), ("  •  %d m" % best) if best > 0 else ""], 28)
	daily_run_btn.pressed.connect(func() -> void:
		inky.poke()
		Save.vibrate(20)
		Session.play_daily())
	menu_box.add_child(daily_run_btn)
	shop_btn = SketchButton.new()
	shop_btn.text = "SHOP"
	shop_btn.icon_kind = "bag"
	shop_btn.add_theme_font_size_override("font_size", 32)
	shop_btn.pressed.connect(open_shop)
	menu_box.add_child(shop_btn)
	heroes_btn = SketchButton.new()
	heroes_btn.text = "HEROES"
	heroes_btn.icon_kind = "hero"
	heroes_btn.add_theme_font_size_override("font_size", 30)
	heroes_btn.pressed.connect(func() -> void:
		Save.vibrate(20)
		Session.open_characters())
	menu_box.add_child(heroes_btn)
	inventory_btn = SketchButton.new()
	inventory_btn.text = "INVENTORY"
	inventory_btn.icon_kind = "box"
	inventory_btn.add_theme_font_size_override("font_size", 20)
	inventory_btn.pressed.connect(open_inventory)
	menu_box.add_child(inventory_btn)

	bubble = _label("", 32, UiKit.INK_DARK, 0)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color("#fffaf0")
	bs.set_corner_radius_all(30)
	bs.set_border_width_all(5)
	bs.border_color = UiKit.INK_DARK
	bs.content_margin_left = 26
	bs.content_margin_right = 26
	bs.content_margin_top = 12
	bs.content_margin_bottom = 14
	bubble.add_theme_stylebox_override("normal", bs)
	bubble.visible = false
	root.add_child(bubble)

	profile_badge = ProfileBadge.new()
	profile_badge.pressed.connect(open_profile)
	root.add_child(profile_badge)
	trophy_btn = TrophyButton.new()
	trophy_btn.pressed.connect(open_leaderboard)
	root.add_child(trophy_btn)
	settings_btn = RoundIconButton.new()
	settings_btn.icon_kind = "gear"
	settings_btn.pressed.connect(open_settings)
	root.add_child(settings_btn)
	daily_btn = RoundIconButton.new()
	daily_btn.icon_kind = "gift"
	daily_btn.pressed.connect(open_daily)
	root.add_child(daily_btn)
	sticker_btn = RoundIconButton.new()
	sticker_btn.icon_kind = "book"
	sticker_btn.pressed.connect(open_stickers)
	root.add_child(sticker_btn)

	_build_settings_sheet(root)
	_build_credits_sheet(root)

	toast = _label("", 30, UiKit.INK_DARK, 0)
	var ts := bs.duplicate() as StyleBoxFlat
	toast.add_theme_stylebox_override("normal", ts)
	toast.visible = false
	root.add_child(toast)
	shop_panel = ShopPanel.new()
	shop_panel.visible = false
	root.add_child(shop_panel)
	shop_panel.closed.connect(func() -> void:
		inky.set_look(Save.equipped_id("inky"), Save.equipped_id("ribbon"))
		if inky.hat_id != Save.equipped_id("hat"):
			inky.set_hat(Save.equipped_id("hat"))
		inky.poke())
	_build_admin_bar(root)
	sticker_panel = StickerPanel.new()
	sticker_panel.visible = false
	root.add_child(sticker_panel)
	daily_panel = DailyPanel.new()
	daily_panel.visible = false
	root.add_child(daily_panel)
	daily_panel.play_daily.connect(func() -> void: Session.play_daily())
	daily_panel.admin_changed.connect(_refresh_admin)
	daily_panel.open_board.connect(func() -> void:
		daily_panel.close()
		board_panel.tab = "daily"
		board_panel.open())
	achievements_panel = AchievementsPanel.new()
	achievements_panel.visible = false
	root.add_child(achievements_panel)
	profile_card = ProfileCard.new()
	profile_card.visible = false
	root.add_child(profile_card)
	profile_card.sign_in_requested.connect(func() -> void: account_panel.open("choose"))
	profile_card.achievements_requested.connect(func() -> void:
		profile_card.close()
		achievements_panel.open(safe_top))
	board_panel = LeaderboardPanel.new()
	board_panel.visible = false
	root.add_child(board_panel)
	board_panel.sign_in_requested.connect(func() -> void: account_panel.open("choose"))
	account_panel = AccountPanel.new()
	account_panel.visible = false
	root.add_child(account_panel)
	account_panel.closed.connect(_refresh_account)
	Account.changed.connect(_refresh_account)
	Account.message.connect(_show_toast)
	Store.message.connect(_show_toast)
	if Account.needs_age_check():
		account_panel.open.call_deferred("age")
	else:
		Engage.ask_once.call_deferred()
	if Goals.reward_ready() and not Session.daily_shown and not Account.needs_age_check():
		# Once a session, the daily page greets the player while today's reward waits.
		Session.daily_shown = true
		open_daily.call_deferred()


## Lays the title out above the book and the buttons below it.
func _place_ui(vs: Vector2) -> void:
	profile_badge.position = Vector2(14.0, safe_top + 12.0)
	profile_badge.size = Vector2(minf(400.0, vs.x - 462.0), 100.0)
	profile_badge.pivot_offset = Vector2(50.0, 50.0)
	_set_rect(trophy_btn, Vector2(vs.x - 62.0, safe_top + 62.0), Vector2(96, 96))
	_set_rect(settings_btn, Vector2(vs.x - 168.0, safe_top + 62.0), Vector2(96, 96))
	_set_rect(daily_btn, Vector2(vs.x - 274.0, safe_top + 62.0), Vector2(96, 96))
	_set_rect(sticker_btn, Vector2(vs.x - 380.0, safe_top + 62.0), Vector2(96, 96))
	admin_bar.position = Vector2(vs.x * 0.5 - 300.0, safe_top + 122.0)
	admin_bar.size = Vector2(600.0, 96.0)
	var top := safe_top + HEADER
	var room := maxf(220.0, book_rect.position.y - top)
	var k := clampf(room / TITLE_SPACE, 0.78, 1.15)
	var logo_h := 190.0 * k
	var sub_h := 92.0 * k
	var used := logo_h + sub_h + 44.0
	var y := top + maxf(0.0, (room - used) * 0.45)
	logo.position = Vector2(20.0, y)
	logo.size = Vector2(vs.x - 40.0, logo_h)
	subtitle.position = Vector2(60.0, y + logo_h - 26.0 * k)
	subtitle.size = Vector2(vs.x - 120.0, sub_h)
	best_label.position = Vector2(0.0, y + logo_h + sub_h - 34.0 * k)
	best_label.size = Vector2(vs.x, 44.0)

	var area_top := book_rect.end.y - 24.0
	var area := maxf(400.0, vs.y - 24.0 - area_top)
	var gap := clampf((area - 150.0 - 104.0 - 70.0 - 96.0) / 5.0, 12.0, 40.0)
	var by := area_top + maxf(0.0, (area - (150.0 + 104.0 + 70.0 + 96.0 + gap * 3.0)) * 0.5)
	_set_rect(play_btn, Vector2(vs.x * 0.5, by + 75.0), Vector2(560, 150))
	_set_rect(endless_btn, Vector2(vs.x * 0.5, by + 150.0 + gap + 52.0), Vector2(400, 104))
	_set_rect(daily_run_btn, Vector2(vs.x * 0.5, by + 150.0 + gap + 104.0 + gap + 35.0), Vector2(minf(600.0, vs.x - 40.0), 70))
	var py := by + 150.0 + gap + 104.0 + gap + 70.0 + gap + 48.0
	var bw := minf(222.0, (vs.x - 40.0) / 3.0 - 6.0)
	_set_rect(shop_btn, Vector2(vs.x * 0.5 - bw - 8.0, py), Vector2(bw, 96))
	_set_rect(heroes_btn, Vector2(vs.x * 0.5, py), Vector2(bw, 96))
	_set_rect(inventory_btn, Vector2(vs.x * 0.5 + bw + 8.0, py), Vector2(bw, 96))


func _set_rect(c: Control, center: Vector2, sz: Vector2) -> void:
	c.position = center - sz * 0.5
	c.size = sz
	c.pivot_offset = sz * 0.5


## A painted ink button (drawn by the goo layer) with a little icon left of its label.
func _ink_button(text: String, font_size: int, col: Color, icon: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	for key in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_left = font_size * 0.95
		b.add_theme_stylebox_override(key, e)
	b.add_theme_font_override("font", UiKit.font(900))
	b.add_theme_font_size_override("font_size", font_size)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, CREAM)
	b.add_theme_color_override("font_shadow_color", Color(col.darkened(0.45), 0.55))
	b.add_theme_constant_override("shadow_offset_y", 4)
	b.add_theme_constant_override("shadow_offset_x", 0)
	b.draw.connect(func() -> void: _draw_icon(b, icon, font_size, col))
	b.button_down.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2(1.08, 0.86), 0.08)
		goo.splash(b)
		Music.sfx("splat", randf_range(1.2, 1.35), -8.0)
		Save.vibrate(12))
	b.button_up.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))
	menu_box.add_child(b)
	goo.add_target(b, col)
	return b


func _draw_icon(b: Button, icon: String, font_size: int, col: Color) -> void:
	var f := UiKit.font(900)
	var tw := f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var left := b.size.x * 0.5 - (tw + font_size * 0.95) * 0.5
	var c := Vector2(left + font_size * 0.32, b.size.y * 0.5 + 2.0)
	var s := font_size * 0.3
	var shadow := Color(col.darkened(0.45), 0.55)
	for pass_i in 2:
		var o := Vector2(0, 4) if pass_i == 0 else Vector2.ZERO
		var colr := shadow if pass_i == 0 else CREAM
		if icon == "play":
			b.draw_colored_polygon(PackedVector2Array([c + o + Vector2(-s * 0.8, -s), c + o + Vector2(s * 0.95, 0),
				c + o + Vector2(-s * 0.8, s)]), colr)
		else:
			for side in [-1.0, 1.0]:
				b.draw_set_transform(c + o + Vector2(side * s * 0.55, 0), 0.0, Vector2(1.0, 0.72))
				b.draw_arc(Vector2.ZERO, s * 0.55, 0.0, TAU, 24, colr, s * 0.32, true)
			b.draw_set_transform_matrix(Transform2D.IDENTITY)


## A tall sheet: title on top, rows that scroll, and a bottom row that stays put.
## Returns [sheet, rows, bottom].
func _tall_sheet(root: Control, title: String) -> Array:
	var made := _sheet(root, title)
	var sheet: PanelContainer = made[0]
	sheet.offset_top = -1130.0
	var outer: VBoxContainer = made[1]
	outer.alignment = BoxContainer.ALIGNMENT_BEGIN
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 820)
	outer.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 22)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	var bottom := VBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	outer.add_child(bottom)
	return [sheet, rows, bottom]


func _sheet(root: Control, title: String) -> Array:
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UiKit.card_style())
	sheet.anchor_left = 0.5
	sheet.anchor_right = 0.5
	sheet.anchor_top = 1.0
	sheet.anchor_bottom = 1.0
	sheet.offset_left = -320.0
	sheet.offset_right = 320.0
	sheet.offset_top = -760.0
	sheet.offset_bottom = -50.0
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sheet.visible = false
	root.add_child(sheet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	sheet.add_child(v)
	v.add_child(_label(title, 52, UiKit.INK_DARK, 0))
	return [sheet, v]


func _build_settings_sheet(root: Control) -> void:
	var made := _tall_sheet(root, "SETTINGS")
	settings_sheet = made[0]
	var v: VBoxContainer = made[1]
	var bottom: VBoxContainer = made[2]
	_slider_row(v, "Music", Save.music_volume, func(x: float) -> void: Save.set_volume("music", x))
	_slider_row(v, "Sound effects", Save.sfx_volume, func(x: float) -> void: Save.set_volume("sfx", x),
		func() -> void: Music.sfx("tap"))
	_slider_row(v, "Voices", Save.voice_volume, func(x: float) -> void: Save.set_volume("voice", x),
		func() -> void: Music.voice("monk_hit_1"))
	vib_toggle = _setting_row(v, "Vibration", Save.vibration, func(on: bool) -> void:
		Save.set_vibration(on)
		Save.vibrate(30))
	narr_toggle = _setting_row(v, "Narrator jokes", Save.narrator, func(on: bool) -> void: Save.set_narrator(on))
	_setting_row(v, "Musical roads", Save.road_music, func(on: bool) -> void: Save.set_road_music(on))
	_song_row(v)
	_setting_row(v, "Race your ghost", Save.ghost_race, func(on: bool) -> void: Save.set_ghost_race(on))
	_setting_row(v, "Daily reminder", Save.reminder, func(on: bool) -> void: Engage.set_reminder(on))
	if not Account.is_child():
		_setting_row(v, "Share usage stats", Save.share_stats, func(on: bool) -> void: Engage.set_stats(on))
		v.add_child(_small_note("Anonymous: which levels are hard, so we can make the game better."))
	_language_row(v)
	_setting_row(v, "Colour-blind marks", Save.colorblind, func(on: bool) -> void: Save.set_colorblind(on))
	v.add_child(_small_note("Puts a ✕ on red attacks (the ones you must dodge)."))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	account_label = _label("", 28, UiKit.INK_DARK, 0)
	account_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	account_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	account_label.clip_text = true
	row.add_child(account_label)
	account_button = UiKit.secondary_button("SIGN IN", 30)
	account_button.custom_minimum_size = Vector2(190, 84)
	account_button.pressed.connect(_account_pressed)
	row.add_child(account_button)
	delete_button = _link_button("Delete my account", Color("#c0392b"))
	delete_button.pressed.connect(func() -> void: account_panel.open("delete"))
	v.add_child(delete_button)
	_refresh_account()
	tutorial_button = UiKit.secondary_button("SHOW TUTORIAL AGAIN", 32)
	tutorial_button.custom_minimum_size = Vector2(540, 92)
	tutorial_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tutorial_button.pressed.connect(func() -> void:
		Save.reset_tutorial()
		tutorial_button.text = "TUTORIAL IS BACK ON!")
	v.add_child(tutorial_button)
	var credits := UiKit.secondary_button("CREDITS", 32)
	credits.custom_minimum_size = Vector2(540, 92)
	credits.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	credits.pressed.connect(open_credits)
	v.add_child(credits)
	var privacy := _link_button("Privacy policy", Color("#3a7bf0"))
	privacy.pressed.connect(func() -> void: OS.shell_open(PRIVACY_URL))
	v.add_child(privacy)
	v.add_child(_label(_version_text(), 24, UiKit.MUTED, 0))
	var done := UiKit.primary_button("DONE", 52)
	done.custom_minimum_size = Vector2(380, 112)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(close_sheets)
	bottom.add_child(done)


## "Version 0.1.0 · build 30 Nov 21:40 (edb45fd)": the build stamp is written by
## tools/build_apk.py into res://build_info.gd (not in git); "dev build" without it.
func _version_text() -> String:
	var ver := "Version %s" % ProjectSettings.get_setting("application/config/version", "0.1.0")
	var stamp := "dev build"
	if ResourceLoader.exists("res://build_info.gd"):
		var info: GDScript = load("res://build_info.gd")
		if info != null and info.get_script_constant_map().has("STAMP"):
			stamp = "build " + String(info.get_script_constant_map()["STAMP"])
	return "%s  ·  %s" % [ver, stamp]


func _link_button(text: String, col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UiKit.font(800))
	b.add_theme_font_size_override("font_size", 26)
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(key, col)
	return b


func _small_note(text: String) -> Label:
	var l := _label(text, 22, UiKit.MUTED, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 540
	return l


## A label and a volume slider (0 = off). on_release plays a sample of the sound.
func _slider_row(parent: VBoxContainer, text: String, value: float, on_change: Callable, on_release := Callable()) -> HSlider:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	parent.add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	var l := _label(text, 34, UiKit.INK_DARK, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(l)
	var pct := _label("", 28, UiKit.MUTED, 0)
	top.add_child(pct)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = value
	sl.focus_mode = Control.FOCUS_NONE
	sl.custom_minimum_size = Vector2(540, 56)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#e6dcc4")
	track.set_corner_radius_all(12)
	track.content_margin_top = 12
	track.content_margin_bottom = 12
	track.set_border_width_all(3)
	track.border_color = UiKit.INK_DARK
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = UiKit.ORANGE
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	sl.add_theme_icon_override("grabber", _knob(false))
	sl.add_theme_icon_override("grabber_highlight", _knob(true))
	var show := func(x: float) -> void: pct.text = "Off" if x <= 0.0 else "%d%%" % int(round(x * 100.0))
	show.call(value)
	sl.value_changed.connect(func(x: float) -> void:
		show.call(x)
		on_change.call(x))
	if on_release.is_valid():
		sl.drag_ended.connect(func(_changed: bool) -> void: on_release.call())
	box.add_child(sl)
	return sl


## The slider's round knob.
func _knob(hot: bool) -> Texture2D:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var d := Vector2(x - 23.5, y - 23.5).length()
			var c := Color(0, 0, 0, 0)
			if d < 22.0:
				c = UiKit.INK_DARK
			if d < 18.0:
				c = Color("#fff3c4") if hot else Color.WHITE
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## Who made the game, and the licences.
func _build_credits_sheet(root: Control) -> void:
	var made := _tall_sheet(root, "CREDITS")
	credits_sheet = made[0]
	var v: VBoxContainer = made[1]
	var bottom: VBoxContainer = made[2]
	var sections := [
		["INKBOUND: DRAW OR DIE", "Made with love by Veyra Creatives"],
		["Game design, code and art", "The Veyra Creatives team"],
		["Voices, music and sound effects", "Made with ElevenLabs"],
		["Arena and title paintings", "Made with ElevenLabs image tools"],
		["Characters and 3D models", "Modelled and rendered in Blender"],
		["Font", "Nunito by Vernon Adams, Cyreal and Jacques Le Bailly\nSIL Open Font License 1.1"],
		["Engine", "Made with Godot Engine (godotengine.org)"],
		["Thank you", "To everyone who tested the game - and to you, for playing!"],
	]
	for sec in sections:
		v.add_child(_label(String(sec[0]), 30, UiKit.INK_DARK, 0))
		var body := _small_note(String(sec[1]))
		body.add_theme_font_size_override("font_size", 24)
		v.add_child(body)
	v.add_child(_label("Godot Engine licence", 26, UiKit.INK_DARK, 0))
	var lic := _small_note(Engine.get_license_text())
	lic.add_theme_font_size_override("font_size", 18)
	v.add_child(lic)
	var back := UiKit.primary_button("BACK", 52)
	back.custom_minimum_size = Vector2(380, 112)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void:
		credits_sheet.visible = false
		_open(settings_sheet))
	bottom.add_child(back)


func open_credits() -> void:
	settings_sheet.visible = false
	_open(credits_sheet)


## The language picker: Auto (the phone's language) or one we have; the game updates at once.
func _language_row(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var l := _label("Language", 34, UiKit.INK_DARK, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(l)
	var b := UiKit.secondary_button("", 26)
	b.custom_minimum_size = Vector2(0, 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.text = String(Save.LANGUAGES[Save.language])
	b.pressed.connect(func() -> void:
		var codes := Save.LANGUAGES.keys()
		var next := String(codes[(codes.find(Save.language) + 1) % codes.size()])
		Save.set_language(next)
		b.text = String(Save.LANGUAGES[next])
		Engage.refresh_reminder())
	row.add_child(b)


## The road song picker: "each world's own" or one song; tapping plays its first notes.
func _song_row(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var l := _label("Road song", 34, UiKit.INK_DARK, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(l)
	var b := UiKit.secondary_button("", 26)
	b.custom_minimum_size = Vector2(0, 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.text = "♪ " + UiKit.t(RoadSongs.song_name(Save.road_song))
	b.pressed.connect(func() -> void:
		var list := RoadSongs.choices()
		var next := String(list[(list.find(Save.road_song) + 1) % list.size()])
		Save.set_road_song(next)
		b.text = "♪ " + UiKit.t(RoadSongs.song_name(next))
		_preview_song(next))
	row.add_child(b)


## Plays the first few notes of a song, one after another.
func _preview_song(id: String) -> void:
	var song := "inky" if id == "auto" else id
	var inst := "music_box"
	for w in RoadSongs.WORLDS:
		if song in w.songs:
			inst = String(w.instrument)
			break
	_preview_id += 1
	var me := _preview_id
	var ns := RoadSongs.notes(song)
	for i in mini(8, ns.size()):
		if me != _preview_id:
			return
		if ns[i] != null:
			Music.note(inst, int(ns[i]))
		await get_tree().create_timer(0.22).timeout


func _setting_row(parent: VBoxContainer, text: String, value: bool, on_change: Callable) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	parent.add_child(row)
	var l := _label(text, 38, UiKit.INK_DARK, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := UiKit.secondary_button("", 36)
	b.custom_minimum_size = Vector2(170, 84)
	b.toggle_mode = true
	b.button_pressed = value
	_show_toggle(b)
	b.toggled.connect(func(on: bool) -> void:
		_show_toggle(b)
		on_change.call(on))
	row.add_child(b)
	return b


func _refresh_account() -> void:
	if account_label == null:
		return
	account_label.text = Account.label()
	account_button.visible = not Account.is_child()
	account_button.text = "SIGN OUT" if Account.provider in ["google", "email"] else "SIGN IN"
	delete_button.visible = Account.is_cloud()


func _account_pressed() -> void:
	if Account.provider in ["google", "email"]:
		Account.sign_out()
	else:
		account_panel.open("choose")


func _show_toast(text: String) -> void:
	if account_panel.visible:
		return
	toast.text = text
	toast.visible = true
	toast.reset_size()
	toast_t = 2.6


func _show_toggle(b: Button) -> void:
	b.text = "ON" if b.button_pressed else "OFF"
	UiKit.restyle(b, b.button_pressed)


# ------------------------------------------------------------------ actions

func _on_play() -> void:
	inky.poke()
	Save.vibrate(20)
	Session.open_play()


func _on_endless() -> void:
	inky.poke()
	Save.vibrate(20)
	Session.play_endless()


func open_profile() -> void:
	close_sheets()
	profile_card.open()


func open_leaderboard() -> void:
	close_sheets()
	board_panel.open()


## The bar shown on the home screen while admin (tester) mode is on, with its off switch.
func _build_admin_bar(root: Control) -> void:
	admin_bar = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#3a1f6b")
	sb.set_corner_radius_all(26)
	sb.set_border_width_all(4)
	sb.border_color = Color("#b07cff")
	sb.content_margin_left = 20
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	admin_bar.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	admin_bar.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(_label("ADMIN MODE ON", 28, Color("#ffd86b"), 0))
	col.add_child(_label("Can't die • endless ink • all unlocked
Nothing is saved or ranked", 18, Color("#e6dcff"), 0))
	var off := UiKit.secondary_button("DISABLE", 28)
	off.custom_minimum_size = Vector2(170, 72)
	off.pressed.connect(func() -> void:
		Admin.turn_off()
		Music.sfx("tap")
		_refresh_admin()
		_show_toast("Admin mode is off. Back to your real progress!"))
	row.add_child(off)
	root.add_child(admin_bar)
	_refresh_admin()


func _refresh_admin() -> void:
	admin_bar.visible = Admin.on()
	if best_label != null:
		best_label.visible = not Admin.on()
	if inky != null:
		inky.set_look(Save.equipped_id("inky"), Save.equipped_id("ribbon"))
		if inky.is_node_ready():
			inky.set_hat(Save.equipped_id("hat"))


func open_stickers() -> void:
	close_sheets()
	sticker_panel.open(safe_top)


func open_daily() -> void:
	close_sheets()
	daily_panel.open(safe_top)


func open_shop() -> void:
	close_sheets()
	shop_panel.open("shop", safe_top)


func open_inventory() -> void:
	close_sheets()
	shop_panel.open("inventory", safe_top)


func open_settings() -> void:
	_open(settings_sheet)


func close_sheets() -> void:
	settings_sheet.visible = false
	credits_sheet.visible = false
	menu_box.visible = true
	title_box.visible = true


func _open(sheet: PanelContainer) -> void:
	menu_box.visible = false
	title_box.visible = false
	sheet.visible = true
	sheet.pivot_offset = Vector2(sheet.size.x * 0.5, sheet.size.y)
	sheet.scale = Vector2(0.9, 0.9)
	sheet.modulate.a = 0.0
	var tw := sheet.create_tween().set_parallel(true)
	tw.tween_property(sheet, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(sheet, "modulate:a", 1.0, 0.18)


func poke_inky() -> void:
	inky.poke()
	Save.vibrate(15)
	_say(POKE_LINES[randi() % POKE_LINES.size()])


func _say(text: String) -> void:
	bubble.text = text
	bubble.visible = true
	bubble.reset_size()
	bubble.pivot_offset = bubble.size * Vector2(0.5, 1.0)
	bubble.scale = Vector2(0.5, 0.5)
	bubble.create_tween().tween_property(bubble, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bubble_t = 1.8


# ------------------------------------------------------------------ input + frame

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pressing = true
			moved = false
			press_pos = event.position
			inky.look_at_screen(event.position, camera)
			idle_look = 2.5
		else:
			pressing = false
			inky.release()
			if not moved and not settings_sheet.visible and not credits_sheet.visible:
				var head := camera.unproject_position(inky.global_position + Vector3(0, 0.6, 0))
				if event.position.distance_to(head) < 120.0:
					poke_inky()
	elif event is InputEventMouseMotion:
		inky.look_at_screen(event.position, camera)
		idle_look = 2.5
		if pressing:
			if event.position.distance_to(press_pos) > 14.0:
				moved = true
			if moved:
				inky.drag_yaw(event.relative.x)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if account_panel.visible and not Account.needs_age_check():
			account_panel.close()
		elif shop_panel.visible:
			shop_panel.close()
		elif sticker_panel.visible:
			sticker_panel.close()
		elif daily_panel.visible:
			daily_panel.close()
		elif achievements_panel.visible:
			achievements_panel.close()
		elif credits_sheet.visible:
			credits_sheet.visible = false
			_open(settings_sheet)
		elif board_panel.visible:
			board_panel.close()
		elif profile_card.visible:
			profile_card.close()
		elif settings_sheet.visible:
			close_sheets()
		elif Time.get_ticks_msec() - _back_at < 2200:
			get_tree().quit()
		else:
			# A second press within a couple of seconds exits, so one stray tap doesn't.
			_back_at = Time.get_ticks_msec()
			_show_toast("Press back again to exit")


func _process(delta: float) -> void:
	t += delta
	daily_btn.dot = Goals.anything_to_claim()
	for i in droplets.size():
		var a := t * 0.6 + TAU * i / droplets.size()
		droplets[i].position = inky_home + Vector3(cos(a) * 0.75, 1.05 + sin(t * 1.4 + i) * 0.15 + i * 0.08, sin(a) * 0.5)
		droplets[i].rotation.y = t * 1.5 + i

	idle_look -= delta
	if idle_look <= 0.0:
		inky.look_target = Vector2(randf_range(-0.8, 0.8), randf_range(-0.4, 0.6))
		idle_look = randf_range(1.2, 2.6)

	title_box.position.y = sin(t * 1.4) * 4.0
	weather.advance(delta, 0.0)
	(paper.material as ShaderMaterial).set_shader_parameter("drift", t)
	book_fx.queue_redraw()

	if toast.visible:
		toast_t -= delta
		var vs := get_viewport().get_visible_rect().size
		toast.position = Vector2((vs.x - toast.size.x) * 0.5, vs.y - toast.size.y - 40.0)
		toast.modulate.a = clampf(toast_t / 0.3, 0.0, 1.0)
		if toast_t <= 0.0:
			toast.visible = false

	if bubble.visible:
		bubble_t -= delta
		var head := camera.unproject_position(inky.global_position + Vector3(0, 1.4, 0))
		bubble.position = head - Vector2(bubble.size.x * 0.5, bubble.size.y)
		if bubble_t <= 0.0:
			bubble.visible = false


# ------------------------------------------------------------------ helpers

func _full(parent: Control) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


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


## The Blender-rendered pop-up book, drawn through the watercolour material.
class BookPicture:
	extends Control

	var menu

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		draw_texture_rect(menu.book_tex, menu.book_rect, false)


## Life on the book: Inky's soft shadow, sparkles, butterflies, glowing windows and
## glints running along the ink road.
class BookFx:
	extends Control

	var menu
	var t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(delta: float) -> void:
		t += delta

	func _draw() -> void:
		var fr: Rect2 = menu.frame_rect
		var fw := float(menu.book["frame"][0])
		var s := fr.size.x / fw
		# Inky's shadow on the cliff (shrinks while they hop).
		var feet: Vector2 = menu.camera.unproject_position(menu.inky_home)
		var lift: float = clampf((menu.inky.global_position.y - menu.inky_home.y) * 2.0, 0.0, 0.6)
		draw_set_transform(feet + Vector2(0, 4), 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, 56.0 * s * (1.0 - lift), Color(0.18, 0.1, 0.35, 0.28))
		draw_set_transform_matrix(Transform2D.IDENTITY)
		# Effects exported from Blender, in frame pixels.
		var fx: Array = []
		for e in menu.book["fx"]:
			var d: Dictionary = (e as Dictionary).duplicate()
			var p := HouseArt.v2(d["p"])
			d["p"] = [p.x * fw, p.y * fw * fr.size.y / fr.size.x]
			d["r"] = float(d.get("r", 0.0)) * fw
			fx.append(d)
		HouseFx.draw(self, fx, fr.position, s, t, 1.0)
		# Glints flowing along the wet ink road.
		var road: Array = menu.book["road"]
		if road.size() > 2:
			for g in 3:
				var u := fposmod(t * 0.22 + g / 3.0, 1.0)
				var fi := u * (road.size() - 1)
				var i := int(fi)
				var a: Vector2 = menu.frame_point(HouseArt.v2(road[i]))
				var b: Vector2 = menu.frame_point(HouseArt.v2(road[mini(i + 1, road.size() - 1)]))
				var p2 := a.lerp(b, fi - i) + Vector2(0, -3)
				var k := sin(u * PI)
				UiKit.draw_glow(self, p2, 26.0 * s * 1.6, Color(0.8, 1.0, 1.0, 0.5 * k))
				UiKit.draw_star(self, p2, 9.0 * k, Color(1, 1, 1, 0.9 * k))
