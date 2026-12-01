class_name RoundIconButton
extends Button
## Round cream button with a drawn icon, matching the leaderboard trophy button.
## icon_kind: "gear" (settings) or "gift" (daily). dot shows a red "something new" dot.

var icon_kind := "gear"
var dot := false
var t := 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	button_down.connect(func() -> void: Music.sfx("tap", randf_range(0.95, 1.08), -4.0))
	for key in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(key, StyleBoxEmpty.new())
	button_down.connect(func() -> void: create_tween().tween_property(self, "scale", Vector2(0.9, 0.9), 0.07))
	button_up.connect(func() -> void:
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	draw_circle(c + Vector2(0, 4), r - 2.0, Color(0.16, 0.12, 0.3, 0.18))
	draw_circle(c, r - 2.0, UiKit.INK_DARK)
	draw_circle(c, r - 7.0, Color("#fffaf0"))
	if icon_kind == "gear":
		var s := r * 0.42
		var spin := sin(t * 0.8) * 0.15
		for k in 8:
			var a := TAU * k / 8.0 + spin
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * s * 0.6, c + d * s * 1.08, UiKit.INK_DARK, s * 0.44, false)
		draw_circle(c, s * 0.8, UiKit.INK_DARK)
		draw_circle(c, s * 0.34, Color("#fffaf0"))
	elif icon_kind == "gift":
		var s2 := r * 0.4
		var wob := sin(t * 3.0) * 0.08 if dot else 0.0
		draw_set_transform(c + Vector2(0, s2 * 0.15), wob, Vector2.ONE)
		var box := Rect2(Vector2(-s2, -s2 * 0.35), Vector2(s2 * 2, s2 * 1.3))
		draw_rect(box, UiKit.ORANGE)
		draw_rect(Rect2(Vector2(-s2 * 1.1, -s2 * 0.8), Vector2(s2 * 2.2, s2 * 0.5)), UiKit.ORANGE_DARK)
		draw_rect(Rect2(Vector2(-s2 * 0.18, -s2 * 0.8), Vector2(s2 * 0.36, s2 * 1.75)), UiKit.GOLD)
		for side in [-1.0, 1.0]:
			draw_arc(Vector2(side * s2 * 0.35, -s2 * 0.95), s2 * 0.32, 0.0, TAU, 12, UiKit.GOLD, s2 * 0.16, true)
		draw_rect(box, UiKit.INK_DARK, false, 3.0)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	elif icon_kind == "book":
		var s3 := r * 0.42
		var lean := sin(t * 1.6) * 0.04
		draw_set_transform(c + Vector2(0, s3 * 0.1), lean, Vector2.ONE)
		for side in [-1.0, 1.0]:
			var page := PackedVector2Array([Vector2(0, -s3 * 0.7), Vector2(side * s3 * 1.15, -s3 * 0.9),
				Vector2(side * s3 * 1.15, s3 * 0.75), Vector2(0, s3 * 0.95)])
			draw_colored_polygon(page, UiKit.ORANGE if side < 0.0 else Color("#ff8fc4"))
			page.append(page[0])
			draw_polyline(page, UiKit.INK_DARK, 3.0, true)
		draw_circle(Vector2(-s3 * 0.55, 0.0), s3 * 0.28, Color("#fffaf0"))
		draw_circle(Vector2(s3 * 0.55, 0.05 * s3), s3 * 0.22, UiKit.GOLD)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if dot:
		draw_circle(c + Vector2(r * 0.62, -r * 0.62), r * 0.22, UiKit.INK_DARK)
		draw_circle(c + Vector2(r * 0.62, -r * 0.62), r * 0.16, Color("#ff3b5c"))
