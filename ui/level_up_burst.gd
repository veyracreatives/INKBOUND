class_name LevelUpBurst
extends Control
## Full-screen "LEVEL 5!" celebration: spinning rays, a popping title and confetti.

const LIFE := 2.4
const COLORS := [Color("#ffc93c"), Color("#ff6a3d"), Color("#3b7bff"), Color("#3ccf7a"), Color("#a15cf0"), Color("#ff7ab8")]

var level := 1
var t := -1.0
var bits: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func trigger(new_level: int) -> void:
	level = new_level
	t = 0.0
	visible = true
	bits.clear()
	var c := _center()
	for i in 90:
		var a := randf_range(-PI * 0.95, -PI * 0.05)
		var sp := randf_range(380.0, 1050.0)
		bits.append({
			"p": c + Vector2(randf_range(-40, 40), randf_range(-20, 20)),
			"v": Vector2(cos(a), sin(a)) * sp,
			"r": randf() * TAU,
			"spin": randf_range(-9.0, 9.0),
			"s": Vector2(randf_range(10, 18), randf_range(6, 11)),
			"c": COLORS[i % COLORS.size()],
		})
	Music.sfx("levelup")
	Save.vibrate(90)


func _center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.17)


func _process(delta: float) -> void:
	if t < 0.0:
		return
	t += delta
	for b in bits:
		b.v.y += 1500.0 * delta
		b.v *= 1.0 - 0.9 * delta
		b.p += b.v * delta
		b.r += b.spin * delta
	if t >= LIFE:
		t = -1.0
		visible = false
	queue_redraw()


func _draw() -> void:
	if t < 0.0:
		return
	var c := _center()
	var fade := clampf((LIFE - t) / 0.45, 0.0, 1.0)
	# Rays.
	var ray_a := clampf(t / 0.2, 0.0, 1.0) * fade * 0.5
	for i in 14:
		var a := t * 0.8 + i * TAU / 14.0
		var r1 := 420.0
		var pts := PackedVector2Array([c, c + Vector2(cos(a - 0.09), sin(a - 0.09)) * r1, c + Vector2(cos(a + 0.09), sin(a + 0.09)) * r1])
		draw_colored_polygon(pts, Color(1.0, 0.86, 0.35, ray_a))
	UiKit.draw_glow(self, c, 260.0, Color(1.0, 0.9, 0.5, 0.55 * fade))
	# Title.
	var pop := 1.0
	if t < 0.45:
		var k := t / 0.45
		pop = 1.0 + sin(k * PI) * 0.35 - (1.0 - k) * 0.6
	draw_set_transform(c, sin(t * 3.0) * 0.04, Vector2.ONE * maxf(0.05, pop))
	var f := UiKit.font(900)
	var title := "LEVEL %d!" % level
	var fs := 104
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var col := Color(1, 1, 1, fade)
	draw_string_outline(f, Vector2(-tw * 0.5, 34), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 22, Color(UiKit.INK_DARK, fade))
	draw_string(f, Vector2(-tw * 0.5, 34), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UiKit.GOLD, fade))
	var sub := "LEVEL UP!"
	var sw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_string_outline(f, Vector2(-sw * 0.5, -66), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 12, Color(UiKit.INK_DARK, fade))
	draw_string(f, Vector2(-sw * 0.5, -66), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	# Confetti.
	for b in bits:
		draw_set_transform(b.p, b.r, Vector2(1.0, absf(cos(b.r * 1.7)) * 0.8 + 0.2))
		draw_rect(Rect2(-b.s * 0.5, b.s), Color(b.c, fade))
	draw_set_transform_matrix(Transform2D.IDENTITY)
