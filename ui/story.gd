extends Control
## The Boss Fights story, shown the first time the book is opened (and from its STORY
## button): Inky is bullied by the big Blots and splashed off the page; Elder Sumi chases
## them off and takes Inky to his temple to learn to fight.
## Every page is read out loud (narrator, Elder Sumi and the Blots - see
## tools/audio/make_voice.py), the words type along with the voice, and the page turns on
## its own a moment after the voice ends. Each page has its own sounds (rain, thunder,
## wind...) and the picture drifts slowly like a film.
## Tap: finish the line, then turn the page. SKIP jumps to the end.

## "voice": the lines read on the page, in order: [voice id, who]. "cues": sounds (and
## the lightning flash) at a time on the page, or after a voice line starts ("after").
const PAGES := [
	{"scene": "home", "text": "Once upon a page, there lived a little ink drop named Inky.",
		"voice": [["story_0", "narrator"]]},
	{"scene": "bullies", "text": "But the big Blots laughed at Inky. \"Too small! Too runny! You'll never be part of a real story!\"",
		"voice": [["story_1a", "narrator"], ["story_1b", "blots"]],
		"cues": [{"at": 0.4, "after": 1, "sfx": "bully_laugh", "db": -10.0}]},
	{"scene": "margins", "text": "One day, they splashed Inky right off the page... into the cold, empty margins.",
		"voice": [["story_2", "narrator"]],
		"cues": [{"at": 0.0, "sfx": "rain", "db": -8.0}, {"at": 1.6, "sfx": "thunder", "db": -4.0, "flash": true}]},
	{"scene": "light", "text": "Then, through the rain, a warm light began to glow.",
		"voice": [["story_3", "narrator"]],
		"cues": [{"at": 0.0, "sfx": "rain", "db": -14.0}, {"at": 1.0, "sfx": "magic_glow", "db": -4.0}]},
	{"scene": "rescue", "text": "\"Hmm. A small drop with a big heart,\" said Elder Sumi. One tap of his staff, and the bullies fled!",
		"voice": [["story_4a", "sumi"], ["story_4b", "narrator"]],
		"cues": [{"at": 1.5, "after": 1, "sfx": "staff_tap", "flash": true}]},
	{"scene": "temple", "text": "He took Inky far away, to his temple above the clouds.",
		"voice": [["story_5", "narrator"]], "cues": [{"at": 0.0, "sfx": "wind_temple", "db": -8.0}]},
	{"scene": "lesson", "text": "\"Bosses block the way, and you can't draw roads to them. You must learn to dodge... to parry... and to strike!\"",
		"voice": [["story_6", "sumi"]]},
	{"scene": "ready", "text": "And so, Inky's training began.",
		"voice": [["story_7", "narrator"]], "cues": [{"at": 1.2, "sfx": "powerup", "db": -4.0}]},
]
const SPEAKERS := {"narrator": ["", Color("#7d7396")], "sumi": ["ELDER SUMI", Color("#6b4fd8")],
	"blots": ["THE BLOTS", Color("#c0263f")]}
const TYPE_SPEED := 38.0
## Seconds the finished page waits before turning by itself.
const AUTO_TURN := 1.5

var page := 0
var t := 0.0
var page_t := 0.0
var typed := 0.0
var type_speed := TYPE_SPEED
var skip_btn: Button
var go_btn: Button
var _monk: Texture2D
var _monk_cast: Texture2D
var _ink := Color("#3a7bf0")
## Voice lines still to read on this page, the one being read, when it started.
var _queue: Array = []
var _clip := -1
var _clip_start := 0.0
var _speaker := "narrator"
var _cues_done := {}
var _wait := 0.0
var _flash := 0.0
## The page picture's slow drift (Ken Burns) - the helpers draw relative to this.
var _base := Transform2D.IDENTITY


func _ready() -> void:
	Music.play("houses")
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiKit.make_theme()
	_monk = Bosses.texture("monk", "idle")
	_monk_cast = Bosses.texture("monk", "cast")
	_ink = Shop.color(Save.equipped_id("inky"))
	skip_btn = UiKit.secondary_button("SKIP ›", 30)
	skip_btn.custom_minimum_size = Vector2(170, 76)
	skip_btn.pressed.connect(_finish)
	add_child(skip_btn)
	go_btn = UiKit.primary_button("BEGIN TRAINING", 40)
	go_btn.custom_minimum_size = Vector2(440, 110)
	go_btn.visible = false
	go_btn.pressed.connect(_finish)
	add_child(go_btn)
	_enter_page()


func _finish() -> void:
	Music.stop_voice(-1)
	Save.goals["story_seen"] = true
	Save.write()
	Session.open_boss()


## Starts the current page: its voice lines, and the typing paced to match them.
func _enter_page() -> void:
	page_t = 0.0
	typed = 0.0
	_wait = 0.0
	_cues_done = {}
	_clip = -1
	_queue = (PAGES[page].get("voice", []) as Array).duplicate()
	var total := 0.0
	for v in _queue:
		total += Music.voice_length(String(v[0]))
	var chars := String(PAGES[page].text).length()
	type_speed = clampf(chars / (total * 0.9), 16.0, 60.0) if total > 0.5 else TYPE_SPEED
	_next_clip()


func _next_clip() -> void:
	if _queue.is_empty():
		return
	var v: Array = _queue.pop_front()
	_clip += 1
	_clip_start = page_t
	_speaker = String(v[1])
	Music.voice(String(v[0]))


func _turn() -> void:
	if page >= PAGES.size() - 1:
		return
	Music.stop_voice(0)
	page += 1
	Music.sfx("page_turn", randf_range(0.95, 1.05), -2.0)
	_enter_page()


func talking() -> bool:
	return Music.voice_playing(0)


func _process(delta: float) -> void:
	t += delta
	page_t += delta
	_flash = maxf(0.0, _flash - delta * 2.5)
	var full := String(PAGES[page].text).length()
	typed = minf(typed + delta * type_speed, full)
	# The next voice line once this one is done (a small breath between speakers).
	if not talking() and not _queue.is_empty() and page_t - _clip_start > 0.3:
		_next_clip()
	for i in (PAGES[page].get("cues", []) as Array).size():
		var c: Dictionary = PAGES[page].cues[i]
		var start := 0.0
		if c.has("after"):
			if _clip < int(c.after):
				continue
			start = _clip_start if _clip == int(c.after) else -INF
		if not _cues_done.has(i) and page_t >= start + float(c.at):
			_cues_done[i] = true
			Music.sfx(String(c.sfx), 1.0, float(c.get("db", 0.0)))
			if c.get("flash", false):
				_flash = 1.0
	# Done reading: turn the page by itself after a moment.
	if typed >= full and _queue.is_empty() and not talking() and page < PAGES.size() - 1:
		_wait += delta
		if _wait >= AUTO_TURN:
			_turn()
	var top := UiKit.safe_top(get_viewport())
	skip_btn.position = Vector2(size.x - 190.0, top + 18.0)
	skip_btn.size = skip_btn.custom_minimum_size
	go_btn.visible = page == PAGES.size() - 1 and typed >= full
	go_btn.position = Vector2((size.x - 440.0) * 0.5, size.y - 170.0)
	go_btn.size = go_btn.custom_minimum_size
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var full := String(PAGES[page].text).length()
		if typed < full:
			typed = full
		else:
			_turn()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_finish()


func _draw() -> void:
	var s := size
	var top := UiKit.safe_top(get_viewport())
	draw_rect(Rect2(Vector2.ZERO, s), Color("#1a0f29"))
	UiKit.draw_glow(self, Vector2(s.x * 0.5, s.y * 0.4), s.x, Color(0.4, 0.2, 0.6, 0.45))
	# The comic panel turns in like a page.
	var k := 1.0 - pow(1.0 - clampf(page_t / 0.45, 0.0, 1.0), 3.0)
	var panel := Rect2(Vector2(30.0, top + 120.0), Vector2(s.x - 60.0, minf(s.x * 1.12, s.y - top - 470.0)))
	var local := panel
	local.position.x += (1.0 - k) * s.x * 0.8
	# Its shadow, the paper behind it, and the picture slowly drifting in.
	draw_rect(Rect2(local.position + Vector2(10, 16), local.size).grow(10.0), Color(0, 0, 0, 0.3))
	var zoom := 1.0 + 0.045 * clampf(page_t / 9.0, 0.0, 1.0)
	var pan := Vector2(sin(page * 1.7) * 10.0, cos(page * 2.3) * 6.0) * clampf(page_t / 9.0, 0.0, 1.0)
	var c := local.get_center()
	_base = Transform2D(0.0, Vector2(zoom, zoom), 0.0, c + pan - c * zoom)
	draw_set_transform_matrix(_base)
	_scene(String(PAGES[page].scene), local)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_base = Transform2D.IDENTITY
	UiKit.draw_vignette(self, local, Color(0.05, 0.0, 0.12, 0.55))
	if _flash > 0.0:
		draw_rect(local, Color(1, 1, 0.95, 0.75 * _flash * _flash))
	# The paper border (it also hides the picture's drift past the edge).
	var paper := Color("#fff8e8")
	var b := 26.0
	draw_rect(Rect2(local.position - Vector2(b, b), Vector2(local.size.x + b * 2.0, b)), paper)
	draw_rect(Rect2(Vector2(local.position.x - b, local.end.y), Vector2(local.size.x + b * 2.0, b)), paper)
	draw_rect(Rect2(local.position - Vector2(b, 0), Vector2(b, local.size.y)), paper)
	draw_rect(Rect2(Vector2(local.end.x, local.position.y), Vector2(b, local.size.y)), paper)
	draw_rect(local.grow(b), Color("#e8dcc0"), false, 3.0)
	draw_rect(local, Color("#2a2350"), false, 6.0)
	# Page dots.
	for i in PAGES.size():
		draw_circle(Vector2(s.x * 0.5 + (i - PAGES.size() * 0.5 + 0.5) * 26.0, top + 82.0), 7.0 if i == page else 5.0,
			Color("#ffd86b") if i == page else Color(1, 1, 1, 0.3))
	# Caption box with the typed text, and who's talking.
	var cap := Rect2(Vector2(30.0, panel.end.y + 44.0), Vector2(s.x - 60.0, 200.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#fffaf0")
	sb.set_corner_radius_all(26)
	sb.set_border_width_all(5)
	sb.border_color = Color("#2a2350")
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	draw_style_box(sb, cap)
	_draw_speaker(cap)
	var text := String(PAGES[page].text).left(int(typed))
	draw_multiline_string(UiKit.font(800), cap.position + Vector2(28, 56), text, HORIZONTAL_ALIGNMENT_LEFT, cap.size.x - 56, 30, 5,
		Color("#2a2350"))
	if typed >= String(PAGES[page].text).length() and page < PAGES.size() - 1:
		UiKit.draw_text(self, "TAP ›", cap.end.x - 60, cap.end.y - 18, 22, Color(UiKit.MUTED, 0.5 + 0.5 * sin(t * 4.0)))
	_draw_motes(s)


## A name tag over the caption for whoever is talking, with a little sound wave.
func _draw_speaker(cap: Rect2) -> void:
	var sp: Array = SPEAKERS.get(_speaker, SPEAKERS.narrator)
	var who_name := String(sp[0])
	var col: Color = sp[1]
	var f := UiKit.font(900)
	var w := (f.get_string_size(who_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 30.0) if who_name != "" else 0.0
	var tag := Rect2(cap.position + Vector2(24, -24), Vector2(w + 64.0, 44))
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(22)
	sb.set_border_width_all(4)
	sb.border_color = Color("#2a2350")
	draw_style_box(sb, tag)
	if who_name != "":
		draw_string(f, tag.position + Vector2(18, 30), who_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	# Sound bars: bouncing while the voice plays.
	var on := talking()
	for i in 4:
		var h := (6.0 + 12.0 * absf(sin(t * (9.0 + i * 2.3) + i))) if on else 5.0
		var x := tag.end.x - 44.0 + i * 8.0
		draw_line(Vector2(x, tag.get_center().y - h * 0.5), Vector2(x, tag.get_center().y + h * 0.5), Color.WHITE, 4.0)


## Warm specks of light floating up over everything.
func _draw_motes(s: Vector2) -> void:
	for i in 18:
		var seed := float(i) * 13.37
		var x := fposmod(seed * 47.0 + sin(t * 0.5 + seed) * 30.0, s.x)
		var y := s.y - fposmod(seed * 91.0 + t * (18.0 + fmod(seed, 14.0)), s.y + 40.0)
		var a := 0.25 + 0.2 * sin(t * 2.0 + seed)
		draw_circle(Vector2(x, y), 2.0 + fmod(seed, 2.5), Color(1.0, 0.9, 0.6, a))


## A transform for a helper's shape, inside the page's drift.
func _xf(pos: Vector2, rot := 0.0, sc := Vector2.ONE) -> void:
	draw_set_transform_matrix(_base * Transform2D(rot, sc, 0.0, pos))


func _xf_reset() -> void:
	draw_set_transform_matrix(_base)


# ------------------------------------------------------------------ the pictures

func _scene(name: String, r: Rect2) -> void:
	var c := r.get_center()
	var w := r.size.x
	match name:
		"home":
			_sky(r, Color("#bfe6ff"), Color("#fff4dc"))
			_sun(c + Vector2(w * 0.3, -r.size.y * 0.3), 46.0)
			for i in 2:
				_cloud(Vector2(r.position.x + 40.0 + fposmod(i * 300.0 + t * 14.0, w - 140.0), r.position.y + 90.0 + i * 70.0))
			_ground(r, Color("#7fd07a"))
			for i in 6:
				_flower(Vector2(r.position.x + 40 + i * (w - 80) / 5.0, r.end.y - 70 - (i % 2) * 18), Color("#ff9db0") if i % 2 else Color("#ffd23f"))
			for i in 2:
				_butterfly(c + Vector2(sin(t * 0.7 + i * 3.0) * w * 0.32, -60.0 + cos(t * 1.1 + i) * 50.0), i)
			_inky(c + Vector2(0, 60 - absf(sin(t * 3.0)) * 30.0), 58.0, "happy")
			UiKit.draw_star(self, c + Vector2(-140, -120), 14 + 4 * sin(t * 3.0), Color("#ffd23f"))
			UiKit.draw_star(self, c + Vector2(150, -90), 10 + 3 * sin(t * 2.0), Color("#ffd23f"))
		"bullies":
			_sky(r, Color("#b9a6f0"), Color("#ffe6d0"))
			_ground(r, Color("#9ccf8f"))
			# The bullies' shadow falls over Inky.
			UiKit.draw_glow(self, c + Vector2(0, 110), 150.0, Color(0.1, 0.0, 0.2, 0.35))
			_inky(c + Vector2(0, 110 + sin(t * 9.0) * 2.0), 40.0, "sad")
			for i in 3:
				var bx := c.x + (i - 1) * w * 0.32
				var by := c.y - 30 + (0 if i == 1 else 50) + sin(t * 5.0 + i) * 8.0
				_blot(Vector2(bx, by), 62.0 if i == 1 else 52.0, true)
				_say_bubble(Vector2(bx + 30, by - 90 - absf(sin(t * 6.0 + i)) * 6.0), "HA HA!" if i != 1 else "TOO SMALL!")
		"margins":
			_sky(r, Color("#2e3a58"), Color("#1a1f2e"))
			for i in 40:
				var rx := r.position.x + fmod(i * 73.0 + t * 260.0 * (0.6 + fmod(i * 0.37, 0.5)), w)
				var ry := r.position.y + fmod(i * 131.0 + t * 520.0, r.size.y)
				draw_line(Vector2(rx, ry), Vector2(rx - 6, ry + 22), Color(0.7, 0.8, 1.0, 0.35), 2.0)
			_puddle(c + Vector2(0, 150), 130.0)
			# Raindrops rippling in the puddle.
			for i in 4:
				var rk := fposmod(t * 0.9 + i * 0.27, 1.0)
				var rp := c + Vector2(-70.0 + i * 46.0, 150.0 + (i % 2) * 6.0)
				_xf(rp, 0.0, Vector2(1.0, 0.3))
				draw_arc(Vector2.ZERO, 6.0 + 26.0 * rk, 0.0, TAU, 20, Color(0.75, 0.85, 1.0, 0.5 * (1.0 - rk)), 2.0)
				_xf_reset()
			_inky(c + Vector2(0, 110), 36.0, "cry")
		"light":
			_sky(r, Color("#2e3a58"), Color("#1a1f2e"))
			var glow := 0.6 + 0.2 * sin(t * 2.0)
			var grow := clampf(page_t / 2.5, 0.0, 1.0)
			# Shafts of warm light cutting through the rain.
			for i in 5:
				var a := -0.5 + i * 0.25 + sin(t * 0.6 + i) * 0.03
				var o := c + Vector2(130, -40)
				var d := Vector2(sin(a), cos(a))
				draw_colored_polygon(PackedVector2Array([o, o + d.rotated(-0.06) * 420.0, o + d.rotated(0.06) * 420.0]),
					Color(1.0, 0.85, 0.5, 0.12 * grow))
			UiKit.draw_glow(self, c + Vector2(130, -40), 260.0 * (0.4 + 0.6 * grow), Color(1.0, 0.85, 0.5, glow))
			for i in 30:
				var rx2 := r.position.x + fmod(i * 73.0 + t * 200.0, w)
				var ry2 := r.position.y + fmod(i * 131.0 + t * 480.0, r.size.y)
				draw_line(Vector2(rx2, ry2), Vector2(rx2 - 5, ry2 + 18), Color(0.8, 0.85, 1.0, 0.25), 2.0)
			if _monk != null:
				draw_texture_rect(_monk, Rect2(c + Vector2(30, -230), Vector2(250, 312)), false,
					Color(0.25, 0.2, 0.4, 0.9).lerp(Color(0.7, 0.6, 0.6, 1.0), grow * 0.5))
			_inky(c + Vector2(-140, 120), 36.0, "scared")
		"rescue":
			_sky(r, Color("#ffd9a8"), Color("#fff4dc"))
			_ground(r, Color("#9ccf8f"))
			if _monk_cast != null:
				draw_texture_rect(_monk_cast, Rect2(c + Vector2(-20, -270), Vector2(280, 350)), false)
			UiKit.draw_glow(self, c + Vector2(80, -210), 120.0 + 80.0 * _flash, Color(0.5, 0.9, 1.0, 0.6 + 0.3 * sin(t * 6.0)))
			if _flash > 0.0:
				# The staff's shockwave.
				_xf(c + Vector2(60, 60), 0.0, Vector2(1.0, 0.35))
				draw_arc(Vector2.ZERO, 40.0 + (1.0 - _flash) * 320.0, 0.0, TAU, 40, Color(0.6, 0.95, 1.0, _flash), 10.0 * _flash + 2.0)
				_xf_reset()
			# The bullies scurry off towards the edge (and stay inside the picture).
			var flee := minf(page_t * 40.0, w * 0.1)
			_blot(c + Vector2(-w * 0.26 - flee, -60), 34.0, false, true)
			_blot(c + Vector2(-w * 0.2 - flee * 1.2, 40), 28.0, false, true)
			_inky(c + Vector2(-90, 110), 38.0, "scared")
		"temple":
			_sky(r, Color("#ff9e7a"), Color("#ffd9a8"))
			UiKit.draw_glow(self, c + Vector2(0, 40), w * 0.6, Color(1.0, 0.85, 0.5, 0.6))
			_mountains(r)
			_temple(c + Vector2(0, -30))
			# Lanterns floating up past the temple.
			for i in 5:
				var lk := fposmod(t * 0.06 + i * 0.21, 1.0)
				var lp := Vector2(r.position.x + 60.0 + fposmod(i * 137.0, w - 120.0) + sin(t + i) * 10.0, r.end.y - lk * r.size.y)
				UiKit.draw_glow(self, lp, 26.0, Color(1.0, 0.7, 0.3, 0.6 * sin(lk * PI)))
				draw_rect(Rect2(lp - Vector2(6, 8), Vector2(12, 16)), Color(1.0, 0.55, 0.3, sin(lk * PI)))
			for i in 3:
				_cloud(Vector2(r.position.x + 50.0 + fmod(i * 190.0 + t * 20.0, w - 170.0), c.y + 60 + (i % 2) * 40))
			for i in 3:
				_bird(Vector2(r.position.x + fposmod(i * 120.0 + t * 40.0, w), r.position.y + 80.0 + i * 24.0))
			if _monk != null:
				draw_texture_rect(_monk, Rect2(c + Vector2(100, 120), Vector2(70, 88)), false)
			_inky(c + Vector2(70, 196), 11.0, "happy")
		"lesson":
			_sky(r, Color("#c9b8ff"), Color("#fff4dc"))
			_ground(r, Color("#8fcf86"))
			if _monk_cast != null:
				draw_texture_rect(_monk_cast, Rect2(c + Vector2(-10, -280), Vector2(260, 325)), false)
			UiKit.draw_glow(self, c + Vector2(40, -200), 90.0, Color(0.6, 0.5, 1.0, 0.5 + 0.2 * sin(t * 3.0)))
			_inky(c + Vector2(-130, 110), 48.0, "brave")
			for i in 3:
				var a := t * 2.0 + i * TAU / 3.0
				UiKit.draw_star(self, c + Vector2(-130, 40) + Vector2(cos(a), sin(a)) * 80.0, 10.0, Color("#ffd23f"))
		"ready":
			_sky(r, Color("#6b4fd8"), Color("#2a2350"))
			UiKit.draw_glow(self, c, w * 0.6, Color(1.0, 0.8, 0.4, 0.5))
			var ray := minf(r.size.x, r.size.y) * 0.48
			for i in 12:
				var a2 := t * 0.4 + i * TAU / 12.0
				draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a2 - 0.09), sin(a2 - 0.09)) * ray,
					c + Vector2(cos(a2 + 0.09), sin(a2 + 0.09)) * ray]), Color(1, 0.9, 0.6, 0.18))
			if _monk != null:
				draw_texture_rect(_monk, Rect2(c + Vector2(30, -230), Vector2(230, 288)), false)
			_inky(c + Vector2(-110, 90 - absf(sin(t * 4.0)) * 16.0), 56.0, "brave")


func _sun(p: Vector2, r: float) -> void:
	UiKit.draw_glow(self, p, r * 3.0, Color(1.0, 0.95, 0.6, 0.6))
	for i in 10:
		var a := t * 0.3 + i * TAU / 10.0
		draw_line(p + Vector2(cos(a), sin(a)) * r * 1.2, p + Vector2(cos(a), sin(a)) * r * 1.6, Color("#ffcf3f"), 5.0, true)
	draw_circle(p, r, Color("#ffd84f"))
	draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.35, Color(1, 1, 1, 0.35))


func _butterfly(p: Vector2, i: int) -> void:
	var flap := absf(sin(t * 12.0 + i))
	var col := Color("#ff8fc8") if i == 0 else Color("#8fd0ff")
	for sx in [-1.0, 1.0]:
		_xf(p, 0.0, Vector2(sx * (0.3 + 0.7 * flap), 1.0))
		draw_circle(Vector2(8, -4), 8.0, col)
		draw_circle(Vector2(6, 6), 5.5, col.darkened(0.15))
		_xf_reset()
	draw_line(p + Vector2(0, -6), p + Vector2(0, 7), Color("#2a2350"), 2.5)


func _bird(p: Vector2) -> void:
	var f := sin(t * 8.0 + p.x) * 5.0
	draw_polyline(PackedVector2Array([p + Vector2(-10, -f), p, p + Vector2(10, -f)]), Color("#5a3a5a"), 2.5, true)


func _sky(r: Rect2, top_col: Color, bot_col: Color) -> void:
	var n := 12
	for i in n:
		var a := float(i) / n
		draw_rect(Rect2(Vector2(r.position.x, r.position.y + r.size.y * a), Vector2(r.size.x, r.size.y / n + 1.0)), top_col.lerp(bot_col, a))


func _ground(r: Rect2, col: Color) -> void:
	var pts := PackedVector2Array([Vector2(r.position.x, r.end.y - 110)])
	for i in 9:
		pts.append(Vector2(r.position.x + r.size.x * i / 8.0, r.end.y - 110 - sin(i * 1.3) * 14.0))
	pts.append(Vector2(r.end.x, r.end.y))
	pts.append(Vector2(r.position.x, r.end.y))
	draw_colored_polygon(pts, col)


func _flower(p: Vector2, col: Color) -> void:
	draw_line(p, p + Vector2(0, 30), Color("#3f9a45"), 4.0)
	for i in 5:
		var a := i * TAU / 5.0 + t
		draw_circle(p + Vector2(cos(a), sin(a)) * 9.0, 7.0, col)
	draw_circle(p, 6.0, Color("#ffd23f"))


func _cloud(p: Vector2) -> void:
	for k in 3:
		draw_circle(p + Vector2(k * 34.0, (k % 2) * 8.0), 30.0 - (k % 2) * 6.0, Color(1, 1, 1, 0.75))


func _mountains(r: Rect2) -> void:
	var base := r.end.y
	draw_colored_polygon(PackedVector2Array([Vector2(r.position.x, base), Vector2(r.position.x + r.size.x * 0.25, r.position.y + r.size.y * 0.4),
		Vector2(r.position.x + r.size.x * 0.5, base)]), Color("#8a5a8a"))
	draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + r.size.x * 0.2, base), Vector2(r.position.x + r.size.x * 0.55, r.position.y + r.size.y * 0.25),
		Vector2(r.end.x, base)]), Color("#6b4a7a"))


func _temple(p: Vector2) -> void:
	var ink := Color("#2a2350")
	for i in 3:
		var w := 150.0 - i * 36.0
		var y := p.y - i * 46.0
		draw_colored_polygon(PackedVector2Array([Vector2(p.x - w * 0.5 - 26, y), Vector2(p.x + w * 0.5 + 26, y),
			Vector2(p.x + w * 0.5, y - 22), Vector2(p.x - w * 0.5, y - 22)]), Color("#b8322f"))
		draw_rect(Rect2(Vector2(p.x - w * 0.36, y), Vector2(w * 0.72, 28)), Color("#fff1d6"))
		draw_rect(Rect2(Vector2(p.x - w * 0.36, y), Vector2(w * 0.72, 28)), ink, false, 2.0)
	draw_line(Vector2(p.x, p.y - 160), Vector2(p.x, p.y - 190), ink, 4.0)
	UiKit.draw_glow(self, Vector2(p.x, p.y - 196), 30.0, Color(1, 0.9, 0.5, 0.8))


func _puddle(p: Vector2, w: float) -> void:
	_xf(p, 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, w * 0.5, Color(0.3, 0.4, 0.7, 0.5))
	_xf_reset()


func _say_bubble(p: Vector2, text: String) -> void:
	var f := UiKit.font(900)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 24.0
	var r := Rect2(p - Vector2(w * 0.5, 20), Vector2(w, 40))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.WHITE
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(3)
	sb.border_color = Color("#2a2350")
	draw_style_box(sb, r)
	UiKit.draw_text(self, text, p.x, p.y + 8, 22, Color("#2a2350"))


## A Blot bully: spiky dark ink with angry eyes (laughing, or running away scared).
func _blot(c: Vector2, r: float, laughing: bool, fleeing := false) -> void:
	var pts := PackedVector2Array()
	for k in 22:
		var a := TAU * k / 22.0
		var spike := (1.3 if k % 2 == 0 else 0.95) + 0.05 * sin(t * 6.0 + k)
		pts.append(c + Vector2(cos(a), sin(a)) * r * spike)
	draw_colored_polygon(pts, Color("#3d1d63"))
	var ink := Color("#1b1b2f")
	for sx in [-1.0, 1.0]:
		var e: Vector2 = c + Vector2(sx * r * 0.32, -r * 0.15)
		draw_circle(e, r * 0.2, Color.WHITE)
		draw_circle(e + Vector2(sx * r * 0.04, r * 0.04), r * 0.1, ink)
		if not fleeing:
			draw_line(e + Vector2(-r * 0.22 * sx, -r * 0.28), e + Vector2(r * 0.16 * sx, -r * 0.16), ink, 4.0, true)
	if laughing:
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.3, r * 0.2), c + Vector2(r * 0.3, r * 0.2), c + Vector2(0, r * 0.55)]), ink)
	elif fleeing:
		draw_circle(c + Vector2(0, r * 0.35), r * 0.14, ink)
		draw_circle(c + Vector2(r * 0.7, -r * 0.6), r * 0.12, Color(0.6, 0.85, 1.0))


## Inky with a mood: "happy", "sad", "cry", "scared" or "brave".
func _inky(c: Vector2, r: float, mood: String) -> void:
	_xf(c + Vector2(0, r * 0.2), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2(0, r * 1.25 * 4.0), r, Color(0, 0, 0, 0.15))
	_xf_reset()
	draw_colored_polygon(Shapes.drop(c, r + 4.0), _ink.darkened(0.5))
	draw_colored_polygon(Shapes.drop(c, r), _ink)
	draw_circle(c + Vector2(-r * 0.4, -r * 0.3), r * 0.22, Color(1, 1, 1, 0.45))
	var ink := Color("#1b1b2f")
	var big := 1.3 if mood == "scared" else 1.0
	for sx in [-1.0, 1.0]:
		var e: Vector2 = c + Vector2(sx * r * 0.36, -r * 0.05)
		if mood == "happy":
			draw_arc(e + Vector2(0, r * 0.1), r * 0.2, PI * 1.1, PI * 1.9, 10, ink, r * 0.1, true)
			continue
		_xf(e, 0.0, Vector2(1.0, 1.25))
		draw_circle(Vector2.ZERO, r * 0.24 * big, Color.WHITE)
		draw_circle(Vector2(0, r * 0.05), r * 0.14 * big, ink)
		draw_circle(Vector2(-r * 0.05, -r * 0.03), r * 0.05, Color.WHITE)
		_xf_reset()
		if mood == "sad" or mood == "cry":
			draw_line(e + Vector2(-r * 0.22 * sx, -r * 0.32), e + Vector2(r * 0.2 * sx, -r * 0.42), ink, r * 0.08, true)
		elif mood == "brave":
			draw_line(e + Vector2(-r * 0.22 * sx, -r * 0.44), e + Vector2(r * 0.2 * sx, -r * 0.3), ink, r * 0.09, true)
	match mood:
		"happy", "brave":
			draw_arc(c + Vector2(0, r * 0.25), r * 0.24, 0.3, PI - 0.3, 12, ink, r * 0.08, true)
		"sad", "cry":
			draw_arc(c + Vector2(0, r * 0.5), r * 0.2, PI + 0.4, TAU - 0.4, 12, ink, r * 0.08, true)
		"scared":
			draw_circle(c + Vector2(0, r * 0.4), r * 0.12, ink)
	if mood == "cry":
		var drip := fmod(t * 1.2, 1.0)
		draw_colored_polygon(Shapes.drop(c + Vector2(-r * 0.4, r * 0.25 + drip * r * 0.8), r * 0.12), Color(0.6, 0.85, 1.0, 1.0 - drip))
