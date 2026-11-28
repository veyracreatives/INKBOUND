extends Node2D
## INKBOUND core loop.
## Inky runs along one Track. Each island brings a printed road; the player
## extends the track across the gaps by drawing ink with one finger.

enum State { TITLE, PLAYING, PAUSED, DYING, OVER }

const DEATH_SCREEN_DELAY := 0.9

var state := State.TITLE
## Tests turn this off so they don't write the player's save file.
var persist := true

var gen := WorldGen.new()
var track := Track.new()
var inky_d := 0.0
var speed := Tuning.SPEED_START
var ink := Tuning.INK_MAX
var target_id := 1
var drawing := false
## Finger samples waiting to be turned into ink, in the order the finger moved.
var finger_queue := PackedVector2Array()
var finger_raw := Vector2.ZERO
var finger_smooth := Vector2.ZERO
var start_y := 0.0
var progress := 0.0
var drops := 0
var run_time := 0.0
var death_reason := ""
var death_timer := 0.0
var nib_hint := 0.0
var last_dir := Vector2.UP

var camera: Camera2D
var world: WorldView
var inky: Inky
var fx: Fx
var background: Background
var hud: Hud


func _ready() -> void:
	randomize()
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	background = Background.new()
	bg_layer.add_child(background)
	world = WorldView.new()
	world.main = self
	add_child(world)
	inky = Inky.new()
	add_child(inky)
	fx = Fx.new()
	add_child(fx)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	hud = Hud.new()
	add_child(hud)
	hud.play_pressed.connect(start_playing)
	hud.pause_pressed.connect(pause)
	hud.resume_pressed.connect(resume)
	hud.restart_pressed.connect(restart)
	hud.menu_pressed.connect(go_to_menu)
	new_run(randi())
	_set_state(State.TITLE)
	start_playing()


func _process(delta: float) -> void:
	tick(delta)


# ---------------------------------------------------------------- run control

func new_run(seed_value: int) -> void:
	gen.reset(seed_value)
	gen.ensure_until(-2400.0)
	track.clear()
	var first := gen.islands[0]
	for p in first.road:
		track.add(p, Track.Kind.ROAD, first.id)
	first.connected = true
	target_id = 1
	inky_d = 0.0
	speed = Tuning.SPEED_START
	ink = Tuning.INK_MAX
	drawing = false
	start_y = track.sample(0.0).y
	progress = 0.0
	drops = 0
	run_time = 0.0
	death_reason = ""
	death_timer = 0.0
	last_dir = Vector2.UP
	inky.reset(track.sample(0.0))
	fx.clear()
	camera.position = Vector2(Tuning.WORLD_WIDTH * 0.5, _camera_target_y())


func start_playing() -> void:
	if state != State.TITLE:
		return
	_set_state(State.PLAYING)
	inky.run()


func pause() -> void:
	if state == State.PLAYING:
		drawing = false
		_set_state(State.PAUSED)


func resume() -> void:
	if state == State.PAUSED:
		_set_state(State.PLAYING)


func restart() -> void:
	new_run(randi())
	_set_state(State.PLAYING)
	inky.run()


func go_to_menu() -> void:
	Transition.go_to("res://scenes/menu.tscn")


func is_playing() -> bool:
	return state == State.PLAYING


func is_over() -> bool:
	return state == State.OVER


func score() -> int:
	return int(progress * Tuning.METERS_PER_PX)


func show_guide() -> bool:
	return state == State.PLAYING and Save.show_tutorial() and target_id <= 2 and not drawing


func _set_state(s: State) -> void:
	state = s
	var names := {
		State.TITLE: "title", State.PLAYING: "playing", State.PAUSED: "paused",
		State.DYING: "dying", State.OVER: "over",
	}
	hud.set_mode(names[s], Save.best)


# ---------------------------------------------------------------- frame update

func tick(delta: float) -> void:
	delta = minf(delta, 0.05)
	nib_hint = maxf(0.0, nib_hint - delta)
	match state:
		State.PLAYING:
			sim_step(delta)
		State.DYING:
			death_timer += delta
			inky.advance(delta)
			if death_timer >= DEATH_SCREEN_DELAY:
				_finish_run()
		State.TITLE, State.OVER:
			inky.advance(delta)
	if state != State.PAUSED:
		world.time += delta
		fx.advance(delta)
		_update_camera(delta)
	world.queue_redraw()
	background.set_view(camera.position.y, float(score()), 0.0 if state == State.PAUSED else delta)
	hud.update_play(score(), ink / Tuning.INK_MAX, _tip())


func sim_step(delta: float) -> void:
	run_time += delta
	ink = minf(Tuning.INK_MAX, ink + Tuning.INK_REGEN * delta)
	for hz in gen.hazards:
		hz.update(delta)
		if hz.type == Hazard.Type.ERASER:
			_erase_ink_under(hz)
	if drawing:
		_advance_pen(delta)

	inky_d += speed * delta
	var end_d := track.length()
	if inky_d >= end_d:
		inky_d = end_d
		inky.position = track.end_point()
		_kill("fell")
		return
	var pos := track.sample(inky_d)
	var ahead := track.sample(inky_d + 14.0) - pos
	if ahead.length() > 0.01:
		last_dir = ahead.normalized()
	inky.position = pos
	inky.dir = last_dir
	inky.advance(delta)

	progress = maxf(progress, start_y - pos.y)
	speed = minf(Tuning.SPEED_MAX, Tuning.SPEED_START + progress * Tuning.SPEED_GAIN)

	for hz in gen.hazards:
		if hz.hits_circle(pos, Tuning.INKY_RADIUS * Tuning.HIT_FORGIVENESS):
			_kill("blot" if hz.type == Hazard.Type.BLOT else "eraser")
			return
	_collect(pos)

	var view := get_viewport_rect().size
	gen.ensure_until(camera.position.y - view.y * 0.5 - 1400.0)
	gen.cull_below(camera.position.y + view.y * 0.5 + 600.0, target_id - 1)
	track.prune_before(inky_d - 2500.0)


func _camera_target_y() -> float:
	return inky.position.y - (Tuning.INKY_SCREEN_Y - 0.5) * get_viewport_rect().size.y


func _update_camera(delta: float) -> void:
	if state == State.DYING:
		return
	var target := Vector2(Tuning.WORLD_WIDTH * 0.5, _camera_target_y())
	camera.position = camera.position.lerp(target, 1.0 - exp(-Tuning.CAMERA_FOLLOW * delta))


func _tip() -> String:
	if state != State.PLAYING:
		return ""
	if nib_hint > 0.0:
		return "Start drawing from the glowing pen!"
	if Save.show_tutorial() and target_id <= 2 and not drawing:
		return "Draw a road to the next island!"
	if Save.runs < 8 and ink < Tuning.INK_MAX * 0.2:
		return "Low ink! Run through ink drops."
	return ""


# ---------------------------------------------------------------- drawing

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
			if state == State.PLAYING:
				pause()
			elif state == State.PAUSED:
				resume()
		return
	if state != State.PLAYING:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var local := make_input_local(event) as InputEventMouseButton
		if event.pressed:
			begin_stroke(local.position)
		else:
			end_stroke()
	elif event is InputEventMouseMotion and drawing:
		var local := make_input_local(event) as InputEventMouseMotion
		set_finger(local.position)


## Finger down at world position p. Starts drawing from the road end, or cuts
## your own ink ahead of Inky to redraw from there.
func begin_stroke(p: Vector2) -> void:
	if state != State.PLAYING:
		return
	var end_i := track.size() - 1
	var best_i := -1
	var best_d2 := Tuning.START_RADIUS * Tuning.START_RADIUS
	if track.dist[end_i] > inky_d + 1.0:
		var d2 := p.distance_squared_to(track.end_point())
		if d2 < best_d2:
			best_d2 = d2
			best_i = end_i
	var j := track.nearest_ink_index(p, inky_d + Tuning.REDRAW_MIN_AHEAD, Tuning.START_RADIUS)
	if j >= 0 and j < end_i and p.distance_squared_to(track.points[j]) < best_d2:
		best_i = j
	if best_i < 0:
		nib_hint = 1.2
		return
	if best_i < end_i:
		_cut_track(best_i, true)
	drawing = true
	finger_queue.clear()
	finger_smooth = track.end_point()
	set_finger(p)


## The ink follows the finger's real path (lightly smoothed), so lines go
## exactly where you drew them, even on fast swipes.
func set_finger(p: Vector2) -> void:
	finger_raw = Vector2(clampf(p.x, 8.0, Tuning.WORLD_WIDTH - 8.0), p.y)
	finger_smooth = finger_smooth.lerp(finger_raw, Tuning.FINGER_SMOOTHING)
	finger_queue.append(finger_smooth)


func end_stroke() -> void:
	drawing = false
	finger_queue.clear()


func _advance_pen(delta: float) -> void:
	# When the finger rests, let the smoothed point settle onto it.
	if finger_smooth.distance_to(finger_raw) > 2.0:
		finger_smooth = finger_smooth.lerp(finger_raw, 1.0 - exp(-Tuning.PEN_SETTLE * delta))
		finger_queue.append(finger_smooth)
	var end := track.end_point()
	for goal in finger_queue:
		while end.distance_to(goal) >= Tuning.POINT_SPACING:
			if ink <= 0.5:
				drawing = false
				finger_queue.clear()
				hud.ink_empty()
				return
			var np := end.move_toward(goal, minf(Tuning.POINT_SPACING, ink))
			ink = maxf(0.0, ink - track.add(np, Track.Kind.INK))
			end = np
			if _try_connect(np):
				finger_queue.clear()
				return
	finger_queue.clear()


## Snaps the stroke onto the next island's dotted road when it gets close
## (or lands anywhere on that island).
func _try_connect(p: Vector2) -> bool:
	var isl := gen.get_island(target_id)
	if isl == null:
		return false
	var k := isl.nearest_road_index(p, Tuning.CONNECT_RADIUS)
	if k < 0 and isl.contains(p):
		k = isl.nearest_road_index(p, 100000.0)
	if k < 0:
		return false
	k = mini(k, isl.road.size() - 4)
	var join := isl.road[k]
	var steps := int(p.distance_to(join) / Tuning.POINT_SPACING)
	for s in range(1, steps):
		track.add(p.lerp(join, float(s) / steps), Track.Kind.INK)
	for idx in range(k, isl.road.size()):
		track.add(isl.road[idx], Track.Kind.ROAD, isl.id)
	isl.connected = true
	target_id += 1
	drawing = false
	fx.burst(join, Color("#ffc93c"), 18, 220.0)
	fx.popup(join + Vector2(0, -30), "Nice!", Color("#ffc93c"))
	inky.cheer()
	Save.vibrate(25)
	return true


func _cut_track(keep_i: int, refund: bool) -> void:
	var res := track.truncate(keep_i)
	if refund:
		ink = minf(Tuning.INK_MAX, ink + float(res["ink"]))
	target_id = track.last_road_owner() + 1
	for isl in gen.islands:
		if isl.id >= target_id:
			isl.connected = false


func _erase_ink_under(hz: Hazard) -> void:
	var start := track.index_at(inky_d) + 1
	for j in range(start, track.size()):
		if track.kinds[j] != Track.Kind.INK:
			continue
		if hz.touches_point(track.points[j], 6.0):
			fx.burst(track.points[j], Color("#ff92b6"), 10, 160.0)
			_cut_track(maxi(j - 1, start - 1), false)
			drawing = false
			return


func _collect(pos: Vector2) -> void:
	for i in range(gen.droplets.size() - 1, -1, -1):
		var dp := gen.droplets[i]
		if dp.pos.distance_to(pos) < Tuning.DROPLET_PICKUP:
			gen.droplets.remove_at(i)
			ink = minf(Tuning.INK_MAX, ink + Tuning.DROPLET_INK)
			drops += 1
			fx.burst(dp.pos, Color("#49c6ff"), 14, 180.0)
			fx.popup(dp.pos + Vector2(0, -36), "+ink", Color("#49c6ff"))


# ---------------------------------------------------------------- death

func _kill(reason: String) -> void:
	if state != State.PLAYING:
		return
	death_reason = reason
	death_timer = 0.0
	drawing = false
	_set_state(State.DYING)
	inky.die(reason)
	if reason == "fell":
		fx.burst(inky.position, Color(1, 1, 1, 0.9), 12, 120.0, 10.0)
	else:
		fx.burst(inky.position, Color("#2f6fe4"), 26, 280.0)
	Save.vibrate(70)


func _finish_run() -> void:
	var meters := score()
	var new_best := false
	if persist:
		new_best = Save.submit_run(meters, drops)
	_set_state(State.OVER)
	var line := Narrator.game_over_line(death_reason, meters, new_best, Save.session_fails, run_time) if Save.narrator else ""
	hud.show_game_over(meters, Save.best, drops, new_best, line, death_reason)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if state == State.PLAYING:
				pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			match state:
				State.PLAYING:
					pause()
				State.PAUSED:
					resume()
				State.OVER:
					go_to_menu()
				State.TITLE:
					get_tree().quit()
