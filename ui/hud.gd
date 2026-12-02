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
signal next_pressed
signal challenge_pressed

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
var banner: PanelContainer
var banner_title: Label
var banner_sub: Label
var _banner_tween: Tween
var level_box: Control
var level_label: Label
var level_bar: MeterBar
var boss_box: Control
var boss_label: Label
var boss_bar: MeterBar
var hearts_ui: HeartsUI
var over_menu_btn: Button
var challenge_btn: Button
var challenge_label: Label
var complete_ui: Control
var complete_card: PanelContainer
var complete_title: Label
var complete_sub: Label
var complete_stars: StarsUI
var complete_detail: Label
var next_btn: Button
var complete_xp: XpGain
var over_xp: XpGain
var level_burst: LevelUpBurst
var power_bar: PowerBar
var level := 0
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
	_build_complete()
	level_burst = LevelUpBurst.new()
	root.add_child(level_burst)
	set_mode("title", 0)


func set_mode(m: String, best: int) -> void:
	mode = m
	play_ui.visible = m == "playing" or m == "paused" or m == "dying" or m == "finisher"
	pause_ui.visible = m == "paused"
	over_ui.visible = m == "over"
	complete_ui.visible = m == "won"
	pause_button.disabled = m != "playing"


func update_play(score: int, ink_frac: float, tip: String) -> void:
	score_label.text = "%d m" % score
	ink_bar.value = ink_frac
	if tip_label.text != tip:
		tip_label.text = tip


## Switches the top of the HUD between endless (meters), level (progress) and boss (health + hearts).
func configure_run(lvl: int, boss: bool, boss_name: String, hearts: int) -> void:
	level = lvl
	score_label.visible = lvl == 0
	level_box.visible = lvl > 0 and not boss
	boss_box.visible = boss
	hearts_ui.visible = boss
	hearts_ui.max_count = hearts
	hearts_ui.count = hearts
	level_label.text = UiKit.t("LEVEL %d") % lvl
	boss_label.text = boss_name
	over_menu_btn.text = "LEVELS" if lvl > 0 else "MAIN MENU"


func update_level(progress: float, boss_health: float) -> void:
	level_bar.value = progress
	boss_bar.value = boss_health


func set_hearts(n: int) -> void:
	hearts_ui.set_count(n)


func show_level_complete(lvl: int, stars: int, drops: int, total: int, boss: bool, has_next: bool) -> void:
	complete_title.text = "BOSS DEFEATED!" if boss else "LEVEL COMPLETE!"
	complete_sub.text = UiKit.t("LEVEL %d  -  %s") % [lvl, Levels.world_title(lvl)]
	if boss:
		complete_detail.text = UiKit.t("Hearts left: %d   -   New world unlocked!") % stars if lvl < Levels.COUNT else UiKit.t("You beat %s!") % String(Levels.boss(lvl).name).capitalize()
	else:
		complete_detail.text = UiKit.t("Ink drops: %d / %d") % [drops, total] + _vip_extra(drops)
	next_btn.visible = has_next
	complete_stars.play(stars)
	_pop(complete_card)


## Shows the XP earned on the result card that's open, and the level-up burst when the
## bar passes a level. parts: [["Inks", 12], ["Stars", 100], ...].
func show_xp(before: int, after: int, parts: Array) -> void:
	var w := complete_xp if complete_ui.visible else over_xp
	w.play(before, after, parts)


## The daily run's game over shows today's best instead of the all-time best.
func show_daily_best(best: int, new_best: bool) -> void:
	over_best.text = "NEW DAILY BEST!" if new_best else UiKit.t("Today's best: %d m") % best
	over_best.add_theme_color_override("font_color", UiKit.ORANGE if new_best else UiKit.INK_DARK)


## Active power-ups (kind -> fraction of time left), shown under the ink bar.
func set_powers(d: Dictionary) -> void:
	power_bar.powers = d
	power_bar.queue_redraw()


func hide_xp() -> void:
	complete_xp.visible = false
	over_xp.visible = false


## "  (+9 VIP)" when VIP doubled the ink picked up.
static func _vip_extra(drops: int) -> String:
	return UiKit.t("  (+%d VIP)") % drops if Save.vip and drops > 0 else ""


func show_level_failed(lvl: int, progress: float, drops: int, line: String, reason: String) -> void:
	show_game_over(0, 0, drops, false, line, reason)
	over_score.text = "%d%%" % int(progress * 100.0)
	over_best.text = UiKit.t("LEVEL %d") % lvl
	over_best.add_theme_color_override("font_color", UiKit.INK_DARK)


func _pop(card: Control) -> void:
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.85, 0.85)
	card.modulate.a = 0.0
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.2)


func ink_empty() -> void:
	ink_bar.shake()


## "Entering a new world" ribbon that drops in, waits, and slides away.
func show_world_banner(title: String, subtitle: String) -> void:
	banner_title.text = title
	banner_sub.text = subtitle
	banner.visible = true
	banner.reset_size()
	banner.offset_left = -banner.size.x * 0.5
	banner.offset_right = banner.size.x * 0.5
	banner.pivot_offset = banner.size * 0.5
	banner.modulate.a = 0.0
	banner.scale = Vector2(0.7, 0.7)
	if _banner_tween != null:
		_banner_tween.kill()
	_banner_tween = banner.create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner, "modulate:a", 1.0, 0.25)
	_banner_tween.tween_property(banner, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.chain().tween_interval(2.0)
	_banner_tween.chain().tween_property(banner, "modulate:a", 0.0, 0.4)
	_banner_tween.chain().tween_callback(func() -> void: banner.visible = false)


func show_game_over(meters: int, best: int, drops: int, new_best: bool, line: String, reason: String) -> void:
	match reason:
		"blot":
			over_title.text = "Splat!"
		"eraser":
			over_title.text = "Erased!"
		"boss":
			over_title.text = "Bonk!"
		_:
			over_title.text = "You fell!"
	over_line.text = "“%s”" % line
	over_line.visible = line != ""
	over_score.text = "%d m" % meters
	if new_best:
		over_best.text = "NEW BEST!"
		over_best.add_theme_color_override("font_color", UiKit.ORANGE)
	else:
		over_best.text = UiKit.t("Best: %d m") % best
		over_best.add_theme_color_override("font_color", UiKit.INK_DARK)
	over_drops.text = UiKit.t("Ink drops collected: %d") % drops + _vip_extra(drops)
	challenge_label.text = ""
	challenge_btn.visible = meters >= 20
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

	level_box = Control.new()
	level_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place_center(level_box, 0.0, Vector2(250, 90))
	level_box.offset_top += safe_top + 70.0
	level_box.offset_bottom += safe_top + 70.0
	play_ui.add_child(level_box)
	level_label = _label("LEVEL 1", 40, Color.WHITE, 12)
	level_label.position = Vector2(0, -8)
	level_label.size = Vector2(250, 50)
	level_box.add_child(level_label)
	level_bar = MeterBar.new()
	level_bar.show_flag = true
	level_bar.fill = UiKit.GOLD
	level_bar.position = Vector2(20, 48)
	level_bar.size = Vector2(196, 26)
	level_box.add_child(level_bar)

	boss_box = Control.new()
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place_center(boss_box, 0.0, Vector2(300, 90))
	boss_box.offset_top += safe_top + 70.0
	boss_box.offset_bottom += safe_top + 70.0
	play_ui.add_child(boss_box)
	boss_label = _label("BOSS", 32, Color.WHITE, 10)
	boss_label.position = Vector2(0, -6)
	boss_label.size = Vector2(300, 44)
	boss_box.add_child(boss_label)
	boss_bar = MeterBar.new()
	boss_bar.fill = Color("#ff4d6d")
	boss_bar.position = Vector2(0, 44)
	boss_bar.size = Vector2(300, 28)
	boss_box.add_child(boss_bar)
	ink_bar = InkBar.new()
	ink_bar.position = Vector2(22, safe_top + 34.0)
	ink_bar.size = Vector2(220, 52)
	play_ui.add_child(ink_bar)

	power_bar = PowerBar.new()
	power_bar.position = Vector2(24, safe_top + 96.0)
	power_bar.size = Vector2(300, 64)
	play_ui.add_child(power_bar)

	hearts_ui = HeartsUI.new()
	hearts_ui.position = Vector2(26, safe_top + 92.0)
	hearts_ui.size = Vector2(160, 44)
	play_ui.add_child(hearts_ui)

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

	banner = PanelContainer.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(UiKit.INK_DARK, 0.88)
	bs.set_corner_radius_all(36)
	bs.set_border_width_all(5)
	bs.border_color = UiKit.GOLD
	bs.content_margin_left = 40
	bs.content_margin_right = 40
	bs.content_margin_top = 14
	bs.content_margin_bottom = 18
	bs.anti_aliasing = true
	banner.add_theme_stylebox_override("panel", bs)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place_center(banner, 0.4, Vector2(520, 130))
	banner.visible = false
	play_ui.add_child(banner)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 0)
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(bv)
	banner_sub = _label("", 26, UiKit.GOLD, 0)
	bv.add_child(banner_sub)
	banner_title = _label("", 44, Color.WHITE, 10)
	bv.add_child(banner_title)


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
	over_xp = XpGain.new()
	over_xp.visible = false
	over_xp.level_up.connect(func(lv: int) -> void: level_burst.trigger(lv))
	v.add_child(over_xp)

	var retry := UiKit.primary_button("RETRY", 68)
	_place_center(retry, 0.8, Vector2(460, 140))
	retry.pressed.connect(func() -> void: restart_pressed.emit())
	over_ui.add_child(retry)
	var menu := UiKit.secondary_button("MAIN MENU", 40)
	over_menu_btn = menu
	_place_center(menu, 0.8, Vector2(340, 96))
	menu.offset_top += 130.0
	menu.offset_bottom += 130.0
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	over_ui.add_child(menu)
	challenge_btn = UiKit.secondary_button("CHALLENGE A FRIEND", 32)
	_place_center(challenge_btn, 0.8, Vector2(460, 84))
	challenge_btn.offset_top -= 128.0
	challenge_btn.offset_bottom -= 128.0
	challenge_btn.pressed.connect(func() -> void: challenge_pressed.emit())
	over_ui.add_child(challenge_btn)
	challenge_label = _label("", 26, Color.WHITE, 8)
	_place_center(challenge_label, 0.8, Vector2(640, 40))
	challenge_label.offset_top -= 184.0
	challenge_label.offset_bottom -= 184.0
	over_ui.add_child(challenge_label)


## After sharing: shows the code (so it can be read out too).
func challenge_note(text: String) -> void:
	challenge_label.text = text


## A friend's challenge ended: did you beat them?
func show_challenge_result(meters: int, target: int) -> void:
	var won := meters > target
	over_best.text = UiKit.t("You beat their %d m!" if won else "Their score: %d m") % target
	over_best.add_theme_color_override("font_color", UiKit.ORANGE if won else UiKit.INK_DARK)


func _build_complete() -> void:
	complete_ui = _dim(root, 0.45)
	complete_card = PanelContainer.new()
	complete_card.add_theme_stylebox_override("panel", UiKit.card_style())
	_place_center(complete_card, 0.4, Vector2(620, 520))
	complete_ui.add_child(complete_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	complete_card.add_child(v)
	complete_title = _label("LEVEL COMPLETE!", 56, UiKit.ORANGE, 10)
	v.add_child(complete_title)
	complete_sub = _label("", 30, UiKit.PURPLE, 0)
	complete_sub.add_theme_font_override("font", UiKit.font(800))
	v.add_child(complete_sub)
	complete_stars = StarsUI.new()
	complete_stars.custom_minimum_size = Vector2(440, 170)
	v.add_child(complete_stars)
	complete_detail = _label("", 30, UiKit.MUTED, 0)
	complete_detail.add_theme_font_override("font", UiKit.font(700))
	complete_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	complete_detail.custom_minimum_size = Vector2(540, 0)
	v.add_child(complete_detail)
	complete_xp = XpGain.new()
	complete_xp.visible = false
	complete_xp.level_up.connect(func(lv: int) -> void: level_burst.trigger(lv))
	v.add_child(complete_xp)

	next_btn = UiKit.primary_button("NEXT LEVEL", 60)
	_place_center(next_btn, 0.77, Vector2(480, 136))
	next_btn.pressed.connect(func() -> void: next_pressed.emit())
	complete_ui.add_child(next_btn)
	var retry := UiKit.secondary_button("RETRY", 40)
	_place_center(retry, 0.77, Vector2(230, 96))
	retry.offset_left -= 125.0
	retry.offset_right -= 125.0
	retry.offset_top += 128.0
	retry.offset_bottom += 128.0
	retry.pressed.connect(func() -> void: restart_pressed.emit())
	complete_ui.add_child(retry)
	var levels := UiKit.secondary_button("LEVELS", 40)
	_place_center(levels, 0.77, Vector2(230, 96))
	levels.offset_left += 125.0
	levels.offset_right += 125.0
	levels.offset_top += 128.0
	levels.offset_bottom += 128.0
	levels.pressed.connect(func() -> void: menu_pressed.emit())
	complete_ui.add_child(levels)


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


## Round icons for the power-ups in use, each with a ring that runs down.
class PowerBar:
	extends Control

	var powers := {}
	var t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		t += delta
		if not powers.is_empty():
			queue_redraw()

	func _draw() -> void:
		var x := 30.0
		for kind in powers:
			var k: float = powers[kind]
			var c := Vector2(x, 30)
			var blink := k < 0.2 and fmod(t, 0.3) < 0.15
			draw_circle(c, 28.0, Color(0.1, 0.07, 0.2, 0.55))
			draw_circle(c, 23.0, Color(1, 1, 1, 0.4 if blink else 0.92))
			PowerUp.draw_icon(self, c, 16.0, kind, t)
			draw_arc(c, 26.0, -PI * 0.5, -PI * 0.5 + TAU * k, 32, PowerUp.COLORS[kind], 5.0, true)
			x += 66.0

