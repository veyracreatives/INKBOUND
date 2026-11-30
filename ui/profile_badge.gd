class_name ProfileBadge
extends Button
## The player's card in the menu's top-left corner: portrait, level, name and XP bar.
## Tapping it opens the profile.

var _shown_xp := -1.0
var _t := 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	button_down.connect(func() -> void: Music.sfx("tap", randf_range(0.95, 1.08), -4.0))
	for key in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(key, StyleBoxEmpty.new())
	button_down.connect(func() -> void: create_tween().tween_property(self, "scale", Vector2(0.95, 0.95), 0.07))
	button_up.connect(func() -> void:
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	Save.changed.connect(queue_redraw)


func _process(delta: float) -> void:
	_t += delta
	if Save.vip:
		queue_redraw()
	# The XP bar fills smoothly when XP changes.
	var target := float(Profile.xp())
	if _shown_xp < 0.0:
		_shown_xp = target
		queue_redraw()
	if absf(_shown_xp - target) > 0.5:
		_shown_xp = move_toward(_shown_xp, target, maxf(4.0, absf(target - _shown_xp) * 3.0) * delta)
		queue_redraw()


func _draw() -> void:
	var h := size.y
	var r := h * 0.5
	var plate := Rect2(Vector2(r * 0.6, h * 0.14), Vector2(size.x - r * 0.6, h * 0.72))
	if Save.vip:
		VipStyle.plate(self, plate, _t)
	else:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#fffaf0")
		sb.set_corner_radius_all(int(plate.size.y * 0.5))
		sb.set_border_width_all(5)
		sb.border_color = UiKit.INK_DARK
		sb.shadow_color = Color(0.16, 0.12, 0.3, 0.18)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 4)
		draw_style_box(sb, plate)
	var info := Profile.level_info(int(_shown_xp) if _shown_xp >= 0.0 else Profile.xp())
	if Save.vip:
		VipStyle.ring(self, Vector2(r, r), r, _t)
	AvatarIcon.paint(self, Vector2(r, r), r, Save.avatar)
	if Save.vip:
		VipStyle.crown(self, Vector2(r * 0.55, r * 0.42), r * 0.62, _t)
	AvatarIcon.paint_level(self, Vector2(r * 1.62, h - r * 0.4), r * 0.4, int(info["level"]))
	var x := r * 2.0 + 10.0
	var w := size.x - x - 22.0
	var f := UiKit.font(900)
	var name_size := 28
	var label := Save.player_name()
	while name_size > 18 and f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x > w:
		name_size -= 2
	draw_string(f, Vector2(x, h * 0.47), label, HORIZONTAL_ALIGNMENT_LEFT, w, name_size,
		VipStyle.BROWN if Save.vip else UiKit.INK_DARK)
	var bar := Rect2(Vector2(x, h * 0.57), Vector2(w, h * 0.17))
	draw_xp_bar(self, bar, float(info["into"]) / float(info["need"]))


## A rounded XP bar filled to k (0..1).
static func draw_xp_bar(ci: CanvasItem, bar: Rect2, k: float) -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = UiKit.CREAM_DARK
	back.set_corner_radius_all(int(bar.size.y * 0.5))
	back.set_border_width_all(3)
	back.border_color = UiKit.INK_DARK
	ci.draw_style_box(back, bar)
	var fill_w := (bar.size.x - 6.0) * clampf(k, 0.0, 1.0)
	if fill_w > bar.size.y * 0.5:
		var fill := StyleBoxFlat.new()
		fill.bg_color = UiKit.GOLD
		fill.set_corner_radius_all(int(bar.size.y * 0.5))
		var fr := Rect2(bar.position + Vector2(3, 3), Vector2(fill_w, bar.size.y - 6.0))
		ci.draw_style_box(fill, fr)
		ci.draw_rect(Rect2(fr.position + Vector2(fr.size.y * 0.4, 2.0), Vector2(maxf(0.0, fr.size.x - fr.size.y * 0.8), fr.size.y * 0.22)),
			Color(1, 1, 1, 0.45))
