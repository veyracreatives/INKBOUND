extends SceneTree
## Drags over the middle of the sticker book and the daily page (on cards and stickers, not
## in gaps) and checks the drag reaches their scroll list. Cards that swallow touches stop
## the list scrolling on phones. (Desktop test windows don't get the finger-down, so this
## checks the drag gets through rather than measuring the scroll itself.)
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/scroll_test.gd

const STEPS := 20

var frame := 0
var menu: Node
var failures: Array[String] = []
var scroll: ScrollContainer
var got := 0
var expected := 0
var step := 0
var names := ["sticker book", "daily page"]


func _initialize() -> void:
	menu = (load("res://scenes/menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 40:
		menu.account_panel.visible = false
		_open(0)
	if frame > 50 and frame <= 50 + STEPS:
		_drag(frame - 50)
	if frame == 80:
		_check()
		_open(1)
	if frame > 90 and frame <= 90 + STEPS:
		_drag(frame - 90)
	if frame == 120:
		_check()
		for f in failures:
			print("FAIL: ", f)
		print("RESULT: ", "PASS" if failures.is_empty() else "FAIL")
		return true
	return false


func _drag(k: int) -> void:
	var vs := root.get_visible_rect().size
	var from := Vector2(vs.x * 0.5, vs.y * 0.75)
	var to := Vector2(vs.x * 0.5, vs.y * 0.35)
	var m := InputEventMouseMotion.new()
	m.position = from.lerp(to, float(k) / STEPS)
	m.global_position = m.position
	m.relative = (to - from) / STEPS
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	var before := got
	root.push_input(m)
	# Steps on buttons and text boxes rightly keep the touch; the window may also miss the
	# first moves (nothing hovered yet). Every other step must reach the list.
	var h := root.gui_get_hovered_control()
	if h != null and not (h is BaseButton or h is LineEdit):
		expected += 1
		if got == before:
			print("  blocked by %s %s" % [h.get_class(), h.name])


func _open(i: int) -> void:
	step = i
	got = 0
	expected = 0
	if i == 0:
		menu.open_stickers()
		scroll = menu.sticker_panel.find_children("*", "ScrollContainer", true, false)[0]
	else:
		menu.sticker_panel.close()
		menu.open_daily()
		scroll = menu.daily_panel.find_children("*", "ScrollContainer", true, false)[0]
	scroll.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			got += 1)


func _check() -> void:
	print("%s: %d of %d drag steps over cards reached the list" % [names[step], got, expected])
	if expected < 8 or got < expected:
		failures.append("%s: swipes on its cards don't reach the scroll list" % names[step])
