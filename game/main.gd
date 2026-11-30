extends Node2D
## INKBOUND core loop.
## Inky runs along one Track. Each island brings a printed road; the player
## extends the track across the gaps by drawing ink with one finger.
## Two modes: endless (Session.mode == "endless") and levels with a finish line,
## where every 10th level is a boss fight.

enum State { TITLE, PLAYING, PAUSED, DYING, OVER, FINISHER, WON }

const DEATH_SCREEN_DELAY := 0.9
const BOSS_HEARTS := 3
const FINISHER_JUMP := 0.75
const FINISHER_TOTAL := 2.8

var state := State.TITLE
## Tests turn this off so they don't write the player's save file.
var persist := true
## Level being played (0 = endless).
var level := 0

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
## Length of ink drawn this run (px), for the road-building achievement.
var drawn_px := 0.0
## Today's daily run (same world for everyone).
var daily := false
var run_time := 0.0
var death_reason := ""
var death_timer := 0.0
var nib_hint := 0.0
var last_dir := Vector2.UP

# Boss fight state.
var hearts := 0
var invuln := 0.0
var boss_connected := false
var boss_damaged_upto := 0
var finisher_t := 0.0
var finisher_from := Vector2.ZERO
var finisher_hit := false
var shake := 0.0
var won_stars := 0

# Power-ups (endless).
var shield_t := 0.0
var magnet_t := 0.0
var golden_t := 0.0
var flying := false
var fly_end_d := 0.0
var fly_start_d := 0.0
## Run milestones: next 100 m to celebrate, and the best distance to beat this run.
var next_milestone := 100
var best_at_start := 0
var passed_best := false

var camera: Camera2D
var world: WorldView
var boss: Boss
var inky: Inky
var fx: Fx
var background: Background
var hud: Hud
var weather: Weather
var tint: CanvasModulate
var current_segment := -1
var banner_delay := 0.0


func _ready() -> void:
	randomize()
	level = Session.level if Session.is_level() else 0
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	background = Background.new()
	bg_layer.add_child(background)
	background.plan = gen.plan
	tint = CanvasModulate.new()
	add_child(tint)
	world = WorldView.new()
	world.main = self
	add_child(world)
	boss = Boss.new()
	add_child(boss)
	inky = Inky.new()
	add_child(inky)
	fx = Fx.new()
	add_child(fx)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	var weather_layer := CanvasLayer.new()
	weather_layer.layer = 1
	add_child(weather_layer)
	weather = Weather.new()
	weather_layer.add_child(weather)
	hud = Hud.new()
	add_child(hud)
	hud.play_pressed.connect(start_playing)
	hud.pause_pressed.connect(pause)
	hud.resume_pressed.connect(resume)
	hud.restart_pressed.connect(restart)
	hud.menu_pressed.connect(go_to_menu)
	hud.next_pressed.connect(next_level)
	daily = Session.is_daily() and level == 0
	new_run(_seed())
	_set_state(State.TITLE)
	start_playing()


func _process(delta: float) -> void:
	tick(delta)


# ---------------------------------------------------------------- run control

func _seed() -> int:
	return Goals.daily_seed() if daily else randi()


func new_run(seed_value: int) -> void:
	drawn_px = 0.0
	shield_t = 0.0
	magnet_t = 0.0
	golden_t = 0.0
	flying = false
	next_milestone = 100
	best_at_start = Save.best if level == 0 else 0
	passed_best = false
	gen.level = level
	Session.last_result = {}
	gen.reset(seed_value)
	gen.ensure_until(-2400.0)
	track.clear()
	var first := gen.islands[0]
	for p in first.road:
		track.add(p, Track.Kind.ROAD, first.id)
	first.connected = true
	target_id = 1
	inky_d = 0.0
	speed = _speed_for(0.0)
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
	camera.offset = Vector2.ZERO
	current_segment = -1
	banner_delay = 0.7
	if weather != null:
		weather.flakes.clear()
	hearts = BOSS_HEARTS if gen.boss_level else 0
	invuln = 0.0
	boss_connected = false
	boss_damaged_upto = 0
	shake = 0.0
	boss.visible = gen.boss_level
	if gen.boss_level:
		boss.setup(Levels.boss(level), self, Levels.world_of(level))
	hud.configure_run(level, gen.boss_level, boss.boss_name() if gen.boss_level else "", hearts)


func start_playing() -> void:
	if state != State.TITLE:
		return
	_set_state(State.PLAYING)
	inky.run()


func pause() -> void:
	if state == State.PLAYING:
		drawing = false
		_set_state(State.PAUSED)
		Music.duck(true)


func resume() -> void:
	if state == State.PAUSED:
		_set_state(State.PLAYING)
		Music.duck(false)


func restart() -> void:
	new_run(_seed())
	_set_state(State.PLAYING)
	inky.run()


## NEXT: back to the house to see the stars land and the next door open, then on into
## the next level. After a first boss win it shows the new world being unlocked instead.
func next_level() -> void:
	if Session.celebrate_world >= 0:
		Session.open_levels(Levels.world_of(level))
	elif not Session.last_result.is_empty() and not Levels.is_boss(level):
		Session.auto_next = true
		Session.open_house(Levels.world_of(level))
	else:
		Session.play_level(level + 1)


func go_to_menu() -> void:
	if level > 0 and Session.celebrate_world >= 0:
		Session.open_levels(Levels.world_of(level))
	elif level > 0:
		Session.open_house(Levels.world_of(level))
	else:
		Session.open_menu()


func is_playing() -> bool:
	return state == State.PLAYING


## Playing or in the boss finishing move (used by tests).
func is_active() -> bool:
	return state == State.PLAYING or state == State.FINISHER


func is_over() -> bool:
	return state == State.OVER


func is_won() -> bool:
	return state == State.WON


func score() -> int:
	return int(progress * Tuning.METERS_PER_PX)


func level_progress() -> float:
	if gen.goal_id <= 0:
		return 0.0
	return clampf(float(target_id - 1) / float(gen.goal_id), 0.0, 1.0)


func show_guide() -> bool:
	return state == State.PLAYING and Save.show_tutorial() and target_id <= 2 and not drawing


func _set_state(s: State) -> void:
	state = s
	var names := {
		State.TITLE: "title", State.PLAYING: "playing", State.PAUSED: "paused",
		State.DYING: "dying", State.OVER: "over", State.FINISHER: "finisher", State.WON: "won",
	}
	hud.set_mode(names[s], Save.best)


func _speed_for(prog: float) -> float:
	if level > 0:
		return minf(Tuning.SPEED_MAX, Tuning.SPEED_START + Levels.speed_bonus(level) + prog * Tuning.SPEED_GAIN * 0.5)
	# Endless: eases towards a steady cruising speed, then just flows.
	var m := prog * Tuning.METERS_PER_PX
	return Tuning.SPEED_START + (Tuning.ENDLESS_CRUISE - Tuning.SPEED_START) * (1.0 - exp(-m / Tuning.SPEED_EASE_M))


# ---------------------------------------------------------------- frame update

func tick(delta: float) -> void:
	delta = minf(delta, 0.05)
	Music.drawing(state == State.PLAYING and drawing, finger_raw.distance_to(finger_smooth) / 60.0 + 0.4)
	nib_hint = maxf(0.0, nib_hint - delta)
	match state:
		State.PLAYING:
			sim_step(delta)
		State.DYING:
			death_timer += delta
			inky.advance(delta)
			if gen.boss_level:
				boss.step(delta)
			if death_timer >= DEATH_SCREEN_DELAY:
				_finish_run()
		State.FINISHER:
			_finisher_step(delta)
		State.WON:
			inky.advance(delta)
			if gen.boss_level:
				boss.step(delta)
		State.TITLE, State.OVER:
			inky.advance(delta)
	if state != State.PAUSED:
		world.time += delta
		fx.advance(delta)
		_update_camera(delta)
	world.queue_redraw()
	background.set_view(camera.position.y, float(score()), 0.0 if state == State.PAUSED else delta)
	_update_world(0.0 if state == State.PAUSED else delta)
	hud.update_play(score(), ink / Tuning.INK_MAX, _tip())
	hud.set_powers(active_powers())
	if level > 0:
		hud.update_level(level_progress(), boss.shown_health if gen.boss_level else 0.0)


func sim_step(delta: float) -> void:
	run_time += delta
	invuln = maxf(0.0, invuln - delta)
	inky.flicker = invuln > 0.0
	ink = minf(Tuning.INK_MAX, ink + Tuning.INK_REGEN * delta)
	shield_t = maxf(0.0, shield_t - delta)
	magnet_t = maxf(0.0, magnet_t - delta)
	golden_t = maxf(0.0, golden_t - delta)
	if golden_t > 0.0:
		ink = Tuning.INK_MAX
	for hz in gen.hazards:
		hz.update(delta)
		if hz.type == Hazard.Type.ERASER or hz.flying():
			_erase_ink_under(hz)
	if gen.boss_level:
		boss.step(delta)
		if state != State.PLAYING:
			return
	if drawing:
		_advance_pen(delta)

	inky_d += (Tuning.FLY_SPEED if flying else speed) * delta
	if flying and inky_d >= fly_end_d:
		_land()
	var end_d := track.length()
	if inky_d >= end_d:
		inky_d = end_d
		inky.position = track.end_point()
		if boss_connected:
			_start_finisher()
		elif _reached_goal():
			_win()
		else:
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
	speed = _speed_for(progress)
	_milestones(pos)

	if not flying:
		for hz in gen.hazards:
			if hz.hits_circle(pos, Tuning.INKY_RADIUS * Tuning.HIT_FORGIVENESS):
				if invuln > 0.0:
					continue
				if shield_t > 0.0:
					_pop_shield(pos)
					continue
				_kill("eraser" if hz.type == Hazard.Type.ERASER else "blot")
				return
			if not hz.near_done and hz.type != Hazard.Type.PLANE and hz.gap_to(pos) < Tuning.INKY_RADIUS + Tuning.NEAR_MISS \
					and hz.gap_to(pos) > Tuning.INKY_RADIUS * Tuning.HIT_FORGIVENESS:
				hz.near_done = true
				fx.popup(pos + Vector2(0, -70), "CLOSE ONE!", Color("#ff7a3d"))
				Music.sfx("near_miss")
				Save.vibrate(15)
	_collect(pos)
	_collect_powerups(pos)
	if magnet_t > 0.0:
		for dp in gen.droplets:
			if dp.pos.distance_to(pos) < 280.0:
				dp.pos = dp.pos.move_toward(pos, 640.0 * delta)
	inky.cap = flying
	inky.shielded = shield_t > 0.0

	var view := get_viewport_rect().size
	gen.ensure_until(camera.position.y - view.y * 0.5 - 1400.0)
	gen.cull_below(camera.position.y + view.y * 0.5 + 600.0, target_id - 1)
	track.prune_before(inky_d - 2500.0)


func _reached_goal() -> bool:
	return gen.goal_id >= 0 and not gen.boss_level and track.owners[track.size() - 1] == gen.goal_id


## The road reaches the finish island of a (non-boss) level: nothing left to draw.
func _goal_connected() -> bool:
	return level > 0 and gen.goal_id > 0 and not gen.boss_level and target_id > gen.goal_id


func _camera_target_y() -> float:
	return inky.position.y - (Tuning.INKY_SCREEN_Y - 0.5) * get_viewport_rect().size.y


func _update_camera(delta: float) -> void:
	shake = maxf(0.0, shake - delta * 1.8)
	camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake * shake * 22.0
	if state == State.DYING:
		return
	var target := Vector2(Tuning.WORLD_WIDTH * 0.5, _camera_target_y())
	camera.position = camera.position.lerp(target, 1.0 - exp(-Tuning.CAMERA_FOLLOW * delta))


func _tip() -> String:
	if state != State.PLAYING:
		return ""
	if nib_hint > 0.0:
		return "Start drawing from the glowing pen!"
	if gen.boss_level and boss.is_vulnerable() and not boss_connected and track.last_road_owner() == gen.goal_id:
		return "It's dizzy! Draw a road to the boss!"
	if gen.boss_level and boss.phase == Boss.Phase.INTRO:
		return "Dodge the red circles!"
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
	if state != State.PLAYING or _goal_connected() or flying:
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
				Music.sfx("ink_empty")
				return
			var np := end.move_toward(goal, minf(Tuning.POINT_SPACING, ink))
			var cost := track.add(np, Track.Kind.INK)
			drawn_px += cost
			if golden_t <= 0.0:
				ink = maxf(0.0, ink - cost)
			end = np
			if _try_connect(np):
				finger_queue.clear()
				return
	finger_queue.clear()


## Snaps the stroke onto the next island's dotted road when it gets close
## (or lands anywhere on that island). On a boss level, once the boss is dizzy,
## a road that reaches the boss locks onto it for the finishing move.
func _try_connect(p: Vector2) -> bool:
	if gen.boss_level and boss.is_vulnerable() and not boss_connected and track.last_road_owner() == gen.goal_id:
		var hp := boss.hit_point()
		if p.distance_to(hp) < Tuning.CONNECT_RADIUS + 50.0:
			var n := int(p.distance_to(hp) / Tuning.POINT_SPACING)
			for s in range(1, n):
				track.add(p.lerp(hp, float(s) / n), Track.Kind.INK)
			track.add(hp, Track.Kind.INK)
			boss_connected = true
			boss.lock()
			drawing = false
			fx.burst(hp, Color("#ffc93c"), 24, 260.0)
			fx.popup(hp + Vector2(0, -120), "GET IT!", Color("#ffc93c"))
			Save.vibrate(30)
			return true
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
	var finish := _goal_connected()
	fx.burst(join, Color("#ffc93c"), 30 if finish else 18, 260.0 if finish else 220.0)
	Music.sfx("connect", 1.1 if finish else randf_range(0.96, 1.06))
	fx.popup(join + Vector2(0, -30), "FINISH!" if finish else "Nice!", Color("#ffc93c"))
	inky.cheer()
	Save.vibrate(25)
	if gen.boss_level and isl.id < gen.goal_id and isl.id > boss_damaged_upto:
		boss_damaged_upto = isl.id
		boss.damage(1.0 / float(gen.goal_id - 1))
		Music.sfx("boss_hit", randf_range(0.95, 1.08))
		fx.burst(boss.hit_point(), boss.body_color(), 16, 240.0)
	return true


func _cut_track(keep_i: int, refund: bool) -> void:
	var res := track.truncate(keep_i)
	if refund:
		ink = minf(Tuning.INK_MAX, ink + float(res["ink"]))
	target_id = track.last_road_owner() + 1
	boss_connected = false
	for isl in gen.islands:
		if isl.id >= target_id:
			isl.connected = false


func _erase_ink_under(hz: Hazard) -> void:
	_erase_ahead(func(q: Vector2) -> bool: return hz.touches_point(q, 6.0), Color("#ff92b6"))


## Removes the player's ink from the first point (ahead of Inky) that matches test.
func _erase_ahead(test: Callable, col: Color) -> void:
	var start := track.index_at(inky_d) + 1
	for j in range(start, track.size()):
		if track.kinds[j] != Track.Kind.INK:
			continue
		if test.call(track.points[j]):
			fx.burst(track.points[j], col, 10, 160.0)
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
			Music.sfx("pickup", 0.95 + minf(0.35, drops * 0.02))
			fx.burst(dp.pos, Color("#49c6ff"), 14, 180.0)
			fx.popup(dp.pos + Vector2(0, -36), "+ink", Color("#49c6ff"))


# ---------------------------------------------------------------- power-ups

func _collect_powerups(pos: Vector2) -> void:
	for i in range(gen.powerups.size() - 1, -1, -1):
		var pu := gen.powerups[i]
		if pu.pos.distance_to(pos) < PowerUp.PICKUP:
			gen.powerups.remove_at(i)
			activate_power(pu.kind, pu.pos)


## Turns a power-up on (also used by tests).
func activate_power(kind: String, at: Vector2) -> void:
	fx.burst(at, PowerUp.COLORS[kind], 22, 260.0)
	fx.popup(at + Vector2(0, -50), PowerUp.NAMES[kind], PowerUp.COLORS[kind])
	Music.sfx("powerup")
	Save.vibrate(30)
	match kind:
		"shield":
			shield_t = PowerUp.DURATION["shield"]
		"magnet":
			magnet_t = PowerUp.DURATION["magnet"]
		"golden":
			golden_t = PowerUp.DURATION["golden"]
		"heli":
			_start_flight()


func _pop_shield(pos: Vector2) -> void:
	shield_t = 0.0
	invuln = 1.0
	shake = 0.5
	fx.burst(pos, Color("#49b6ff"), 26, 300.0)
	fx.popup(pos + Vector2(0, -60), "BLOCKED!", Color("#49b6ff"))
	Music.sfx("shield_pop")
	Save.vibrate(60)


## Propeller cap: Inky flies up 50-100 m along a smooth arc and lands on an island road.
## The road ahead is replaced by the flight path (ink drawn ahead is refunded).
func _start_flight() -> void:
	var rise := randf_range(Tuning.FLY_MIN_M, Tuning.FLY_MAX_M) / Tuning.METERS_PER_PX
	var from := inky.position
	var goal_y := from.y - rise
	gen.ensure_until(goal_y - 1600.0)
	var land: Island = null
	for isl in gen.islands:
		if isl.id >= target_id and isl.entry().y <= goal_y:
			land = isl
			break
	if land == null:
		return
	_cut_track(track.index_at(inky_d), true)
	drawing = false
	finger_queue.clear()
	fly_start_d = inky_d
	var to := land.road[0]
	var mid := from.lerp(to, 0.5) + Vector2(clampf(360.0 - from.lerp(to, 0.5).x, -140.0, 140.0), 0.0)
	var c1 := from + Vector2(0.0, -260.0)
	var c2 := to + Vector2(0.0, 260.0)
	var steps := maxi(12, int(from.distance_to(to) / 18.0))
	for s in range(1, steps + 1):
		var k := float(s) / steps
		var p := from.bezier_interpolate(c1, c2, to, k)
		p.x = lerpf(p.x, mid.x, sin(k * PI) * 0.35)
		track.add(p, Track.Kind.FLY)
	fly_end_d = track.length()
	for idx in range(1, land.road.size()):
		track.add(land.road[idx], Track.Kind.ROAD, land.id)
	for isl in gen.islands:
		if isl.id >= target_id and isl.id <= land.id:
			isl.connected = true
	target_id = land.id + 1
	flying = true
	inky.cap = true
	Music.sfx("propeller")


func _land() -> void:
	flying = false
	inky.cap = false
	invuln = maxf(invuln, 0.6)
	fx.burst(inky.position, Color("#ffc93c"), 24, 240.0)
	fx.popup(inky.position + Vector2(0, -60), "TOUCHDOWN!", Color("#ffc93c"))
	Music.sfx("connect", 0.9)
	shake = 0.4
	Save.vibrate(40)


## Every 100 m, and passing this run's best distance (endless).
func _milestones(pos: Vector2) -> void:
	if level > 0:
		return
	var m := score()
	if m >= next_milestone:
		fx.popup(pos + Vector2(0, -90), "%d m!" % next_milestone, Color.WHITE)
		Music.sfx("milestone")
		next_milestone += 100
	if not passed_best and best_at_start > 20 and m > best_at_start:
		passed_best = true
		fx.popup(pos + Vector2(0, -120), "NEW BEST!", Color("#ffc93c"))
		fx.burst(pos, Color("#ffc93c"), 30, 320.0)
		Music.sfx("achievement", 1.1, -3.0)
		Save.vibrate(50)


## World y of the best distance line (endless), or INF when there's none.
func best_line_y() -> float:
	if level > 0 or best_at_start <= 20:
		return INF
	return start_y - best_at_start / Tuning.METERS_PER_PX


## Active power-ups for the HUD: kind -> fraction of time left.
func active_powers() -> Dictionary:
	var d := {}
	if shield_t > 0.0:
		d["shield"] = shield_t / PowerUp.DURATION["shield"]
	if magnet_t > 0.0:
		d["magnet"] = magnet_t / PowerUp.DURATION["magnet"]
	if golden_t > 0.0:
		d["golden"] = golden_t / PowerUp.DURATION["golden"]
	if flying:
		d["heli"] = clampf((fly_end_d - inky_d) / maxf(1.0, fly_end_d - fly_start_d), 0.0, 1.0)
	return d


# ---------------------------------------------------------------- boss API (called by Boss)

func _on_ground(p: Vector2) -> bool:
	for isl in gen.islands:
		if isl.contains(p):
			return true
	return false


## Where a thrown shot should land: on the road ahead or in the gap still to be
## drawn, never on solid ground (Inky can't dodge there) and never too close to react.
func boss_pick_target(i: int) -> Vector2:
	var cands: Array[Vector2] = []
	# Shots on your road land well before Inky gets there (warning + ~1.6 s),
	# so there is always time to redraw around the hole.
	var ahead := inky_d + speed * (2.9 + 0.3 * i)
	if ahead < track.length():
		cands.append(track.sample(ahead))
	var isl := gen.get_island(target_id)
	if isl != null:
		cands.append(track.end_point().lerp(isl.entry(), randf_range(0.25, 0.75)))
	if randf() < 0.5:
		cands.reverse()
	for c in cands:
		var p := c + Vector2(randf_range(-45.0, 45.0), randf_range(-25.0, 25.0))
		if p.distance_to(inky.position) < 150.0 or _on_ground(p):
			continue
		return p
	return Vector2.INF


## A horizontal line in the open gap ahead for the eraser sweep, or NAN.
func boss_pick_swipe_y() -> float:
	var isl := gen.get_island(target_id)
	if isl == null:
		return NAN
	var a := track.end_point()
	var b := isl.entry()
	var y := lerpf(a.y, b.y, randf_range(0.35, 0.65))
	if y > inky.position.y - 170.0:
		return NAN
	for other in gen.islands:
		if absf(other.center.y - y) < other.half.y + 30.0:
			return NAN
	return y


func boss_impact(p: Vector2, r: float, col: Color) -> void:
	fx.burst(p, col, 18, 260.0, 9.0)
	shake = maxf(shake, 0.35)
	Save.vibrate(20)
	_erase_ahead(func(q: Vector2) -> bool: return q.distance_to(p) < r, col)
	if state == State.PLAYING and inky.position.distance_to(p) < r * 0.8:
		_boss_hit()


func boss_swipe(y: float, x0: float, x1: float, half: float) -> void:
	_erase_ahead(func(q: Vector2) -> bool: return absf(q.y - y) < half and q.x > x0 and q.x < x1, Color("#ff92b6"))
	var ip := inky.position
	if state == State.PLAYING and absf(ip.y - y) < half + 14.0 and ip.x > x0 and ip.x < x1:
		_boss_hit()


## Where the dizzy boss floats: above the end of the arena island.
func boss_anchor() -> Vector2:
	var arena := gen.get_island(gen.goal_id)
	if arena != null:
		return arena.exit() + Vector2(0.0, -250.0)
	var vs := get_viewport_rect().size
	return Vector2(Tuning.WORLD_WIDTH * 0.5, camera.position.y - vs.y * 0.5 + 300.0)


func _boss_hit() -> void:
	if invuln > 0.0 or state != State.PLAYING:
		return
	hearts -= 1
	invuln = 1.6
	Music.sfx("hurt")
	shake = 0.7
	Save.vibrate(90)
	fx.burst(inky.position, Color("#ff4d6d"), 20, 240.0)
	fx.popup(inky.position + Vector2(0, -60), "OUCH!", Color("#ff4d6d"))
	inky.cheer_t = 0.0
	hud.set_hearts(hearts)
	if hearts <= 0:
		_kill("boss")


func _start_finisher() -> void:
	_set_state(State.FINISHER)
	drawing = false
	finisher_t = 0.0
	finisher_hit = false
	finisher_from = inky.position
	inky.leap()
	Save.vibrate(30)


## Inky leaps at the dizzy boss (in slow motion near the hit) and pops it.
func _finisher_step(delta: float) -> void:
	var slow := 0.3 if finisher_t > FINISHER_JUMP * 0.55 and finisher_t < FINISHER_JUMP * 1.25 else 1.0
	finisher_t += delta * slow
	boss.step(delta * slow)
	inky.advance(delta * slow)
	var target := boss.hit_point()
	if not finisher_hit:
		var k := clampf(finisher_t / FINISHER_JUMP, 0.0, 1.0)
		inky.position = finisher_from.lerp(target, k * k) + Vector2(0.0, -sin(k * PI) * 160.0)
		inky.dir = (target - finisher_from).normalized()
		if finisher_t >= FINISHER_JUMP:
			finisher_hit = true
			boss.die()
			inky.victory()
			Music.sfx("boss_hit", 0.8, 3.0)
			fx.burst(target, boss.body_color(), 44, 460.0, 14.0)
			fx.burst(target, Color("#ffc93c"), 30, 380.0, 9.0)
			fx.burst(target, Color.WHITE, 20, 300.0, 8.0)
			fx.popup(target + Vector2(0, -40), "POW!", Color("#ffc93c"))
			shake = 1.1
			Save.vibrate(160)
			hud.show_world_banner("BOSS DEFEATED!", boss.boss_name())
	else:
		var arena := gen.get_island(gen.goal_id)
		var land := arena.exit() if arena != null else finisher_from
		inky.position = inky.position.lerp(land, 1.0 - exp(-4.0 * delta))
	if finisher_t >= FINISHER_TOTAL:
		_win()


func _win() -> void:
	_set_state(State.WON)
	drawing = false
	var stars := 1
	if gen.boss_level:
		stars = clampi(hearts, 1, 3)
	else:
		var ratio := float(drops) / maxf(1.0, float(gen.droplets_total))
		stars = 1 + (1 if ratio >= 0.5 else 0) + (1 if ratio >= 0.85 else 0)
	won_stars = stars
	var xp_before := Profile.xp()
	var xp_parts := []
	if persist:
		var prev := Save.stars_for(level)
		xp_parts = [["Inks", drops * Profile.XP_PER_DROP], ["Stars", maxi(0, stars - prev) * Profile.XP_PER_STAR]]
		Save.record_level(level, stars, drops)
		Session.last_result = {"level": level, "stars": stars, "prev": prev, "first": prev == 0}
		if gen.boss_level and prev == 0 and level < Levels.COUNT:
			Session.celebrate_world = Levels.world_of(level) + 1
	inky.victory()
	Music.jingle("win")
	fx.burst(inky.position + Vector2(0, -40), Color("#ffc93c"), 30, 320.0)
	Save.vibrate(60)
	hud.show_level_complete(level, stars, drops, gen.droplets_total, gen.boss_level, level < Levels.COUNT)
	if persist:
		hud.show_xp(xp_before, Profile.xp(), xp_parts)
		Goals.run_finished({"ink": drops, "islands": target_id - 1, "road_px": drawn_px, "level_won": true,
			"stars": stars})
	else:
		hud.hide_xp()


# ---------------------------------------------------------------- world look

## Sky tint, weather and the "new world" banner follow the world Inky is in.
func _update_world(delta: float) -> void:
	var plan := gen.plan
	var m := float(score())
	var now := plan.at(m)
	var nxt := plan.entry(plan.segment_at(m) + 1)
	var f := plan.blend(m)
	tint.color = (Worlds.TIME_TINT[now.y] as Color).lerp(Worlds.TIME_TINT[nxt.y], f)
	var w := now if f < 0.5 else nxt
	if state == State.PLAYING or state == State.TITLE or state == State.FINISHER:
		Music.play("boss" if gen.boss_level else Worlds.id(w.x), 1.6)
	weather.set_state(String(Worlds.info(w.x)["weather"]), 1.0 if w.y == 2 else 0.0)
	weather.advance(delta, camera.position.y)
	if state != State.PLAYING:
		return
	var seg := plan.segment_at(m)
	if seg != current_segment:
		if level == 0 or current_segment < 0:
			banner_delay = maxf(banner_delay, 0.05)
		current_segment = seg
	if banner_delay > 0.0:
		banner_delay -= delta
		if banner_delay <= 0.0:
			_show_banner()


func _show_banner() -> void:
	if level > 0:
		if gen.boss_level:
			hud.show_world_banner(boss.boss_name(), "BOSS FIGHT!")
		else:
			hud.show_world_banner("LEVEL %d" % level, Levels.world_title(level))
		return
	var e := gen.plan.entry(current_segment)
	var lap := int(current_segment / Worlds.LIST.size()) + 1
	var sub := "WORLD %d" % (current_segment % Worlds.LIST.size() + 1)
	if lap > 1:
		sub = "LAP %d  -  %s" % [lap, Worlds.TIMES[e.y]]
	hud.show_world_banner(String(Worlds.info(e.x)["title"]), sub)


# ---------------------------------------------------------------- death

func _kill(reason: String) -> void:
	if state != State.PLAYING:
		return
	death_reason = reason
	death_timer = 0.0
	drawing = false
	_set_state(State.DYING)
	inky.die(reason)
	Music.sfx({"fell": "fall", "blot": "splat", "eraser": "erased", "boss": "hurt"}.get(reason, "splat"))
	if reason == "fell":
		fx.burst(inky.position, Color(1, 1, 1, 0.9), 12, 120.0, 10.0)
	else:
		fx.burst(inky.position, Color("#2f6fe4"), 26, 280.0)
	Save.vibrate(70)


func _finish_run() -> void:
	var meters := score()
	var new_best := false
	var xp_before := Profile.xp()
	var xp_parts := [["Inks", drops * Profile.XP_PER_DROP]]
	if level > 0:
		Save.session_fails += 1
		if persist:
			Save.record_fail(drops)
	elif persist:
		new_best = Save.submit_run(meters, drops)
		xp_parts.append(["Run", Profile.XP_PER_RUN])
	_set_state(State.OVER)
	Music.jingle("lose")
	var line := Narrator.game_over_line(death_reason, meters, new_best, Save.session_fails, run_time) if Save.narrator else ""
	if level > 0:
		hud.show_level_failed(level, level_progress(), drops, line, death_reason)
	else:
		hud.show_game_over(meters, Save.best, drops, new_best, line, death_reason)
	if persist:
		var daily_before := Goals.daily_best()
		Goals.run_finished({"ink": drops, "islands": target_id - 1, "road_px": drawn_px, "endless": level == 0,
			"meters": meters, "daily": daily})
		if daily:
			hud.show_daily_best(Goals.daily_best(), meters > daily_before)
		hud.show_xp(xp_before, Profile.xp(), xp_parts)
	else:
		hud.hide_xp()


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
				State.OVER, State.WON:
					go_to_menu()
				State.TITLE:
					get_tree().quit()
