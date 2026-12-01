class_name ContinuePanel
extends Control
## "Keep going?" after Inky goes down: watch a short ad to come back, or say no thanks.
## A ring counts down; when it runs out it's a no. Emits chosen(watch) once, then goes away.

signal chosen(watch: bool)

const SECONDS := 7.0

var title := "CONTINUE?"
var subtitle := ""
## "2 of 3 left this run".
var left_text := ""
var _t := SECONDS
var _done := false
var _ring: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiKit.make_theme()
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.12, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.card_style())
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)
	v.add_child(_label(title, 60, UiKit.INK_DARK))
	if subtitle != "":
		var sub := _label(subtitle, 28, UiKit.MUTED)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.custom_minimum_size.x = 520
		v.add_child(sub)
	_ring = Ring.new()
	_ring.panel = self
	_ring.custom_minimum_size = Vector2(0, 190)
	v.add_child(_ring)
	var watch := UiKit.primary_button("▶  WATCH AD", 46)
	watch.custom_minimum_size = Vector2(460, 112)
	watch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	watch.pressed.connect(func() -> void: _pick(true))
	v.add_child(watch)
	if left_text != "":
		v.add_child(_label(left_text, 24, UiKit.MUTED))
	var no := Button.new()
	no.text = "No thanks"
	no.flat = true
	no.focus_mode = Control.FOCUS_NONE
	no.add_theme_font_override("font", UiKit.font(800))
	no.add_theme_font_size_override("font_size", 30)
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		no.add_theme_color_override(key, UiKit.MUTED)
	no.pressed.connect(func() -> void: _pick(false))
	v.add_child(no)
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.8, 0.8)
	card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Music.sfx("tap", 0.8)


func _process(delta: float) -> void:
	if _done or Ads.busy():
		return
	_t -= delta
	_ring.queue_redraw()
	if _t <= 0.0:
		_pick(false)


## The countdown left, 0..1.
func left() -> float:
	return clampf(_t / SECONDS, 0.0, 1.0)


func _pick(watch: bool) -> void:
	if _done:
		return
	_done = true
	UiKit.tap()
	chosen.emit(watch)
	queue_free()


func _label(text: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiKit.font(900))
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	return l


## The countdown: a ring emptying around Inky's little face, and the seconds left.
class Ring:
	extends Control

	var panel: ContinuePanel

	func _draw() -> void:
		var c := size * 0.5
		var k := panel.left()
		draw_circle(c, 82.0, Color("#f1e8d6"))
		draw_arc(c, 82.0, 0.0, TAU, 60, Color(0.2, 0.15, 0.3, 0.25), 12.0, true)
		draw_arc(c, 82.0, -PI * 0.5, -PI * 0.5 + TAU * k, 60, UiKit.ORANGE, 12.0, true)
		AvatarIcon.paint_drop(self, c + Vector2(0, -8), 42.0, Shop.color(Save.equipped_id("inky")))
		var n := str(int(ceilf(k * ContinuePanel.SECONDS)))
		UiKit.draw_text(self, n, c.x, c.y + 70.0, 34, UiKit.INK_DARK, 0, 900)
