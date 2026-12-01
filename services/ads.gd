extends Node
## Rewarded ads: the player chooses to watch one to get something (a continue in endless,
## a revive in a boss fight). Nothing is ever shown without the player asking.
##
## With the InkAds Android plugin (Google AdMob, android_plugins/ink_ads) in the build, real
## rewarded ads play; players under 13 only ever get child-directed, non-personalised ads
## (rated G). It still uses GOOGLE'S TEST app ID and ad unit (test ads) until the game's own
## AdMob IDs go into android_plugins/ink_ads (AndroidManifest.xml and InkAds.java).
## When no ad can be shown (offline, none to fill) the player gets the reward anyway.
## Without it (the editor, tests, builds made before AdMob is set up) a stand-in "test ad"
## counts down for a few seconds and then rewards, so the whole flow can be played.
##
##   Ads.show_rewarded("continue", func(rewarded: bool) -> void: ...)

## The stand-in test ad's length.
const TEST_AD_SECONDS := 5.0

## Tests: reward straight away, no overlay.
var instant := false
var _plugin: Object
var _busy := false
var _done: Callable
var _layer: CanvasLayer
var _left := 0.0
var _close: Button
var _count: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Engine.has_singleton("InkAds"):
		_plugin = Engine.get_singleton("InkAds")
		_plugin.connect("rewarded", func() -> void: _finish(true))
		_plugin.connect("closed", func() -> void: _finish(false))
		# No ad to show (offline, nothing to fill): be kind and give the reward anyway.
		_plugin.connect("unavailable", func(_reason: String) -> void: _finish(true))
		_plugin.call("init", Account.is_child())


## True while an ad is on screen.
func busy() -> bool:
	return _busy


## Shows a rewarded ad; done(rewarded) is called once it's over (rewarded = watched to the end).
func show_rewarded(placement: String, done: Callable) -> void:
	if _busy:
		return
	if instant:
		done.call(true)
		return
	_busy = true
	_done = done
	Music.duck(true)
	Crash.note("ad: " + placement)
	if _plugin != null:
		_plugin.call("show_rewarded", placement)
	else:
		_show_stand_in()


func _finish(rewarded: bool) -> void:
	if not _busy:
		return
	_busy = false
	Music.duck(false)
	if _layer != null:
		_layer.queue_free()
		_layer = null
	var cb := _done
	_done = Callable()
	if cb.is_valid():
		cb.call(rewarded)


## The stand-in: a dark screen saying where the real ad will be, a countdown, then CLOSE.
func _show_stand_in() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = UiKit.make_theme()
	_layer.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.05, 0.1, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 26)
	root.add_child(v)
	v.add_child(_text("TEST AD", 72, Color("#ffc93c")))
	v.add_child(_text("A short video ad will play here\nonce ads are switched on.", 30, Color(1, 1, 1, 0.85)))
	_count = _text("", 120, Color.WHITE)
	v.add_child(_count)
	_close = UiKit.primary_button("CLOSE  ✕", 44)
	_close.custom_minimum_size = Vector2(380, 108)
	_close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_close.visible = false
	_close.pressed.connect(func() -> void: _finish(true))
	v.add_child(_close)
	_left = TEST_AD_SECONDS


func _process(delta: float) -> void:
	if _layer == null:
		return
	_left -= delta
	_count.text = str(maxi(0, int(ceilf(_left)))) if _left > 0.0 else "✓"
	_close.visible = _left <= 0.0


func _text(t: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiKit.font(900))
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	return l
