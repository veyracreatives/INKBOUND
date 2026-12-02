extends Node2D
## INKBOUND core loop.
## Inky runs along one Track. Each island brings a printed road; the player
## extends the track across the gaps by drawing ink with one finger.
## Two modes: endless (Session.mode == "endless") and levels with a finish line,
## where every 10th level is a boss fight.

enum State { TITLE, PLAYING, PAUSED, DYING, OFFER, OVER, FINISHER, WON }

const DEATH_SCREEN_DELAY := 0.9
## Endless: continues per run (each one is a rewarded ad the player chooses to watch), and
## the golden shield after one - nothing can hurt Inky while it lasts.
const MAX_CONTINUES := 3
const CONTINUE_SHIELD := 6.0
const BOSS_HEARTS := 3
const FINISHER_JUMP := 0.75
const FINISHER_TOTAL := 2.8

var state := State.TITLE
## Tests turn this off so they don't write the player's save file.
var persist := true
## Admin mode (see Admin): can't die, endless ink, and nothing is saved or ranked.
var admin := false
var admin_note_t := 0.0
## Special inks: springs left (bouncy), and time left on rainbow and ice ink.
var bounce_charges := 0
var rainbow_t := 0.0
var ice_t := 0.0
## Level being played (0 = endless).
var level := 0

var gen := WorldGen.new()
var track := Track.new()
var inky_d := 0.0
var speed := Tuning.SPEED_START
var ink := Tuning.ENDLESS_INK_MAX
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
## A friend's challenge being played ({} if not), this run's seed and twist (Goals.TWISTS).
var challenge := {}
var run_seed := 0
var twist := 0
var run_time := 0.0
var death_reason := ""
var death_timer := 0.0
var nib_hint := 0.0
var last_dir := Vector2.UP

# Boss fight state.
var hearts := 0
var invuln := 0.0
var boss_connected := false
## Endless mini-boss: fighting one now, and the distance the next one comes at.
var mb_active := false
var mb_next_m := 0
var rivals_beaten := 0
var mb_every := 1000
var critters_found := 0
## Musical roads: the song being played as you draw, the next note, ink since the last one.
var song_id := ""
var song_pos := 0
var song_world := -1
var song_turn := 0
var note_px := 0.0
## Ghost race: this run's recording [t, x, y-from-start...], the ghost being raced, and
## whether you've passed it yet.
const GHOST_STEP := 0.2
var ghost_rec := PackedFloat32Array()
var ghost_rec_t := 0.0
var ghost := PackedFloat32Array()
var ghost_label := ""
var ghost_passed := false
var boss_damaged_upto := 0
var finisher_t := 0.0
var finisher_from := Vector2.ZERO
var finisher_hit := false
var shake := 0.0
var won_stars := 0

# Power-ups (endless).
var shield_t := 0.0
## Continues used this run, and the golden shield's time left after one.
var continues_used := 0
var revive_t := 0.0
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
	admin = Admin.on()
	if admin:
		persist = false
	daily = Session.is_daily() and level == 0
	challenge = Session.challenge if Session.is_challenge() and level == 0 else {}
	twist = Goals.daily_twist() if daily else int(challenge.get("twist", 0))
	hud.challenge_pressed.connect(_share_challenge)
	new_run(_seed())
	_set_state(State.TITLE)
	start_playing()


func _process(delta: float) -> void:
	tick(delta)


# ---------------------------------------------------------------- run control

func _seed() -> int:
	if not challenge.is_empty():
		return int(challenge.seed)
	return Goals.daily_seed() if daily else randi()


func new_run(seed_value: int) -> void:
	drawn_px = 0.0
	shield_t = 0.0
	bounce_charges = 0
	rainbow_t = 0.0
	ice_t = 0.0
	continues_used = 0
	revive_t = 0.0
	magnet_t = 0.0
	golden_t = 0.0
	flying = false
	next_milestone = 100
	best_at_start = Save.best if level == 0 else 0
	if not challenge.is_empty():
		best_at_start = int(challenge.meters)
	passed_best = false
	gen.level = level
	run_seed = seed_value
	gen.twist = String(Goals.TWISTS[twist].id) if level == 0 else ""
	mb_every = 500 if gen.twist == "rivals" else Tuning.MINIBOSS_EVERY_M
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
	ink = ink_max()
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
	mb_active = false
	mb_next_m = mb_every
	rivals_beaten = 0
	critters_found = 0
	song_id = ""
	song_pos = 0
	song_world = -1
	song_turn = randi() % 3
	note_px = 0.0
	ghost_rec = PackedFloat32Array()
	ghost_rec_t = 0.0
	ghost_passed = false
	_load_ghost()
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
	if persist:
		if level > 0:
			Engage.event("level_start", {"level": level, "world": Levels.world_of(level) + 1, "boss": int(gen.boss_level)})
		else:
			Engage.event("endless_start", {"daily": int(daily), "challenge": int(not challenge.is_empty()),
				"character": Characters.current()})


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
		State.DYING: "dying", State.OFFER: "dying", State.OVER: "over", State.FINISHER: "finisher", State.WON: "won",
	}
	hud.set_mode(names[s], Save.best)


## The ink tank: bigger in endless runs (they're long).
func ink_max() -> float:
	return Tuning.ENDLESS_INK_MAX if level == 0 else Tuning.INK_MAX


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
			if gen.boss_level or mb_active:
				boss.step(delta)
			if death_timer >= DEATH_SCREEN_DELAY:
				if _can_continue():
					_offer_continue()
				else:
					_finish_run()
		State.OFFER:
			inky.advance(delta)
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
	hud.update_play(score(), ink / ink_max(), _tip())
	hud.set_powers(active_powers())
	if level > 0:
		hud.update_level(level_progress(), boss.shown_health if gen.boss_level else 0.0)


func sim_step(delta: float) -> void:
	run_time += delta
	invuln = maxf(0.0, invuln - delta)
	inky.flicker = invuln > 0.0
	ink = minf(ink_max(), ink + (Tuning.ENDLESS_INK_REGEN if level == 0 else Tuning.INK_REGEN) * delta)
	shield_t = maxf(0.0, shield_t - delta)
	if revive_t > 0.0:
		revive_t = maxf(0.0, revive_t - delta)
		if revive_t <= 0.0:
			fx.popup(inky.position + Vector2(0, -70), "SHIELD GONE!", Color("#ffc93c"))
			invuln = maxf(invuln, 0.8)
	magnet_t = maxf(0.0, magnet_t - delta)
	golden_t = maxf(0.0, golden_t - delta)
	admin_note_t = maxf(0.0, admin_note_t - delta)
	rainbow_t = maxf(0.0, rainbow_t - delta)
	ice_t = maxf(0.0, ice_t - delta)
	if golden_t > 0.0 or admin:
		ink = ink_max()
	for hz in gen.hazards:
		hz.update(delta)
		if hz.cuts_ink():
			_erase_ink_under(hz)
		_hazard_sound(hz)
	if gen.boss_level:
		boss.step(delta)
		if state != State.PLAYING:
			return
	_update_miniboss(delta)
	if state != State.PLAYING:
		return
	_update_ghost(delta)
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
		elif revive_t > 0.0 and not flying:
			# Still shielded after a continue: fly on over the gap instead of falling.
			_start_flight()
			if not flying:
				_kill("fell")
		elif bounce_charges > 0 and _bounce():
			pass
		else:
			_kill("fell")
		return
	var pos := track.sample(inky_d)
	var ahead := track.sample(inky_d + 14.0) - pos
	if ahead.length() > 0.01:
		last_dir = ahead.normalized()
	inky.position = pos - Vector2(0.0, _bridge_hop(pos) * 30.0)
	inky.dir = last_dir
	inky.advance(delta)

	progress = maxf(progress, start_y - pos.y)
	speed = _speed_for(progress)
	if not current_bridge().is_empty() or (not flying and track.kinds[track.index_at(inky_d)] == Track.Kind.FLY):
		# Tile bridges go a little slower, so there's a beat to tap to.
		speed *= 0.8
	elif ice_t > 0.0:
		speed *= 1.35
	for br in gen.bridges:
		for row in br.rows:
			if int(row.crack) >= 0:
				row.crack_t = float(row.crack_t) + delta
				if float(row.crack_t) > 0.7:
					row.crack = -1
	gen.update(delta)
	for isl in gen.islands:
		if isl.dropped:
			isl.drop_t += delta
	_update_crumble(delta)
	_milestones(pos)

	if not flying:
		for hz in gen.hazards:
			if hz.hits_circle(pos, Tuning.INKY_RADIUS * Tuning.HIT_FORGIVENESS):
				if invuln > 0.0 or revive_t > 0.0:
					continue
				if shield_t > 0.0:
					_pop_shield(pos)
					continue
				_kill("eraser" if hz.type == Hazard.Type.ERASER or hz.type == Hazard.Type.GEAR else "blot")
				return
			if not hz.near_done and hz.type != Hazard.Type.PLANE and hz.gap_to(pos) < Tuning.INKY_RADIUS + Tuning.NEAR_MISS \
					and hz.gap_to(pos) > Tuning.INKY_RADIUS * Tuning.HIT_FORGIVENESS:
				hz.near_done = true
				fx.popup(pos + Vector2(0, -70), "CLOSE ONE!", Color("#ff7a3d"))
				Music.sfx("near_miss")
				Save.vibrate(15)
	_collect(pos)
	_collect_powerups(pos)
	_rescue_critters(pos)
	if magnet_t > 0.0:
		for dp in gen.droplets:
			if dp.pos.distance_to(pos) < 280.0:
				dp.pos = dp.pos.move_toward(pos, 640.0 * delta)
	inky.cap = flying
	inky.shielded = shield_t > 0.0
	inky.revive_shield = revive_t / CONTINUE_SHIELD
	inky.battered = gen.boss_level and hearts == 1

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
	if level == 0 and run_time < 3.0 and twist > 0:
		return "%s: %s" % [String(Goals.TWISTS[twist].name), String(Goals.TWISTS[twist].text)]
	if level == 0 and run_time < 3.0 and not challenge.is_empty():
		return UiKit.t("Friend's challenge: beat %d m!") % int(challenge.meters)
	if level == 0:
		var br := current_bridge()
		if not br.is_empty() and int(br.next) < 2:
			return "Tap the glowing tile in each row!"
		if gen.candidates(target_id).size() > 1 and not drawing and Save.runs < 30:
			return "Pick a path!  ★ = more ink, more danger"
		var nxt := gen.get_island(target_id)
		if nxt != null and nxt.crumble and not nxt.connected and Save.runs < 40:
			return "Hurry! That island is crumbling!"
	# The first levels of a world with its own hazard explain it.
	if level > 0 and not gen.boss_level and (level - 1) % Levels.BOSS_EVERY < 2 and target_id <= 2:
		var w := Worlds.info(Levels.world_of(level))
		if w.has("hint"):
			return String(w.hint)
	if Save.show_tutorial() and target_id <= 2 and not drawing:
		return "Draw a road to the next island!"
	if Save.runs < 8 and ink < ink_max() * 0.2:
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
	var br := current_bridge()
	if not br.is_empty():
		_tap_bridge(br, p)
		return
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
			note_px += cost
			if note_px >= Tuning.NOTE_SPACING:
				note_px -= Tuning.NOTE_SPACING
				_road_note()
			if golden_t <= 0.0:
				ink = maxf(0.0, ink - cost * (0.5 if ice_t > 0.0 else 1.0))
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
	var isl: Island = null
	var k := -1
	for cand in gen.candidates(target_id):
		k = cand.nearest_road_index(p, Tuning.CONNECT_RADIUS)
		if k < 0 and cand.contains(p):
			k = cand.nearest_road_index(p, 100000.0)
		if k >= 0:
			isl = cand
			break
	if isl == null:
		return false
	if isl.fork >= 0 and gen.candidates(target_id).size() > 1:
		gen.choose(isl)
		fx.popup(isl.center + Vector2(0, -isl.half.y - 30.0), "BONUS PATH!" if isl.bonus else "SAFE PATH", Color("#ffc93c"))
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
	if mb_active and boss.is_active():
		boss.damage(1.0 / float(Tuning.MINIBOSS_ISLANDS))
		Music.sfx("boss_hit", randf_range(0.95, 1.08))
		fx.burst(boss.hit_point(), boss.body_color(), 16, 240.0)
		if boss.is_vulnerable():
			_defeat_miniboss()
	if gen.boss_level and isl.id < gen.goal_id and isl.id > boss_damaged_upto:
		boss_damaged_upto = isl.id
		boss.damage(1.0 / float(gen.goal_id - 1))
		Music.sfx("boss_hit", randf_range(0.95, 1.08))
		fx.burst(boss.hit_point(), boss.body_color(), 16, 240.0)
	return true


func _cut_track(keep_i: int, refund: bool) -> void:
	var res := track.truncate(keep_i)
	if refund:
		ink = minf(ink_max(), ink + float(res["ink"]))
	target_id = track.last_road_owner() + 1
	boss_connected = false
	for isl in gen.islands:
		if isl.id >= target_id:
			isl.connected = false


# ---------------------------------------------------------------- special inks

## Bouncy ink: instead of falling, Inky springs up onto the next island (one spring used).
func _bounce() -> bool:
	if not _hop_to_island(gen.get_island(target_id), 190.0):
		return false
	bounce_charges -= 1
	invuln = maxf(invuln, 0.8)
	fx.popup(inky.position + Vector2(0, -80), "BOING!" if bounce_charges > 0 else "BOING!  (last one)", PowerUp.COLORS["bouncy"])
	fx.burst(inky.position, PowerUp.COLORS["bouncy"], 16, 240.0)
	Music.sfx("boing", randf_range(0.95, 1.08))
	Save.vibrate(35)
	return true


## Inky's road leaps in an arc from where he is onto an island's road (not ink: it can't be
## cut and costs nothing). False if there's no island to land on.
func _hop_to_island(isl: Island, height: float) -> bool:
	if isl == null or isl.dropped:
		return false
	_cut_track(track.index_at(inky_d), true)
	var from := track.end_point()
	var to := isl.road[0]
	var steps := maxi(10, int(from.distance_to(to) / 20.0))
	for s in range(1, steps + 1):
		var k := float(s) / steps
		track.add(from.lerp(to, k) + Vector2(0, -sin(k * PI) * height), Track.Kind.FLY)
	for idx in range(1, isl.road.size()):
		track.add(isl.road[idx], Track.Kind.ROAD, isl.id)
	gen.choose(isl)
	isl.connected = true
	for br in gen.bridges:
		if int(br.to) <= isl.id:
			br.done = true
	target_id = isl.id + 1
	drawing = false
	finger_queue.clear()
	return true


# ---------------------------------------------------------------- ghost race

## The ghost to race: today's best daily run (same islands, so it runs your old road), or
## your best endless run. None for levels, challenges or with the setting off.
func _load_ghost() -> void:
	ghost = PackedFloat32Array()
	ghost_label = ""
	if level != 0 or not challenge.is_empty() or not Save.ghost_race:
		return
	var d := Save.load_ghost("daily" if daily else "endless")
	if d.is_empty() or (daily and String(d.get("id", "")) != Goals.daily_id()):
		return
	ghost = PackedFloat32Array(d.get("samples", []))
	ghost_label = "TODAY'S BEST" if daily else "BEST RUN"


func _save_ghost(new_best: bool, meters: int) -> void:
	if level != 0 or not challenge.is_empty() or ghost_rec.size() < 6:
		return
	if daily:
		var old := Save.load_ghost("daily")
		if String(old.get("id", "")) == Goals.daily_id() and int(old.get("meters", 0)) >= meters:
			return
		Save.save_ghost("daily", {"id": Goals.daily_id(), "meters": meters, "samples": Array(ghost_rec)})
	elif new_best:
		Save.save_ghost("endless", {"meters": meters, "samples": Array(ghost_rec)})


func _update_ghost(delta: float) -> void:
	if level != 0:
		return
	ghost_rec_t -= delta
	if ghost_rec_t <= 0.0 and ghost_rec.size() < 6000:
		ghost_rec_t = GHOST_STEP
		ghost_rec.append_array([run_time, inky.position.x, inky.position.y - start_y])
	if ghost.is_empty() or ghost_passed or run_time < 4.0:
		return
	var g := ghost_pos()
	if inky.position.y < g.y - 40.0:
		ghost_passed = true
		fx.popup(inky.position + Vector2(0, -130), "YOU PASSED YOUR GHOST!", Color("#c9b8ff"))
		fx.burst(g, Color("#c9b8ff"), 18, 220.0)
		Music.sfx("magic_glow", 1.1, -4.0)
		Save.vibrate(30)


## Where the ghost is now (it stays where its run ended once it runs out).
func ghost_pos() -> Vector2:
	var n := ghost.size() / 3
	if n == 0:
		return Vector2.INF
	var i := 0
	while i < n - 1 and ghost[(i + 1) * 3] <= run_time:
		i += 1
	if i >= n - 1:
		return Vector2(ghost[i * 3 + 1], ghost[i * 3 + 2] + start_y)
	var t0 := ghost[i * 3]
	var t1 := ghost[(i + 1) * 3]
	var k := clampf((run_time - t0) / maxf(0.001, t1 - t0), 0.0, 1.0)
	var a := Vector2(ghost[i * 3 + 1], ghost[i * 3 + 2])
	var b := Vector2(ghost[(i + 1) * 3 + 1], ghost[(i + 1) * 3 + 2])
	return a.lerp(b, k) + Vector2(0, start_y)


## True once the ghost's run has ended (it fell there).
func ghost_done() -> bool:
	return not ghost.is_empty() and run_time > ghost[ghost.size() - 3]


# ---------------------------------------------------------------- musical roads

## The next note of the road's song (each world has its instrument and songs, or the one
## picked in Settings). A new world starts its own song; a finished song moves on to the next.
func _road_note() -> void:
	if not Save.road_music:
		return
	var isl := gen.get_island(target_id)
	var w := (isl.world if isl != null else 0) % RoadSongs.WORLDS.size()
	var info: Dictionary = RoadSongs.WORLDS[w]
	if Save.road_song != "auto":
		if song_id != Save.road_song:
			song_id = Save.road_song
			song_pos = 0
	elif w != song_world or song_id == "":
		song_world = w
		var list: Array = info.songs
		song_id = String(list[song_turn % list.size()])
		song_pos = 0
	var ns := RoadSongs.notes(song_id)
	if song_pos == 0 and run_time > 1.0:
		fx.popup(inky.position + Vector2(0, -150), "♪ " + RoadSongs.song_name(song_id), Color("#ffffff"))
	var n: Variant = ns[song_pos]
	song_pos += 1
	if song_pos >= ns.size():
		song_pos = 0
		if Save.road_song == "auto":
			song_turn += 1
			var list2: Array = info.songs
			song_id = String(list2[song_turn % list2.size()])
	if n != null:
		Music.note(String(info.instrument), int(n))


# ---------------------------------------------------------------- friend challenges

## Shares this run as a challenge: Android's share sheet, or the clipboard elsewhere.
func _share_challenge() -> void:
	var code := Challenge.encode(run_seed, score(), twist)
	var text := Challenge.message(score(), code)
	if Engine.has_singleton("InkAds") and Engine.get_singleton("InkAds").has_method("share"):
		Engine.get_singleton("InkAds").share(text)
		hud.challenge_note("Code: " + code)
	else:
		DisplayServer.clipboard_set(text)
		hud.challenge_note("Copied! Code: " + code)


## The label on the dashed distance line: your best, or the friend's distance to beat.
func best_line_label() -> String:
	return UiKit.t("TO BEAT %d m" if not challenge.is_empty() else "BEST %d m") % best_at_start


# ---------------------------------------------------------------- endless mini-bosses

## Every MINIBOSS_EVERY_M meters in endless, the current world's boss swoops in.
func _update_miniboss(delta: float) -> void:
	if level != 0:
		return
	if mb_active:
		boss.step(delta)
		if boss.phase == Boss.Phase.GONE:
			mb_active = false
			boss.visible = false
			var isl := gen.get_island(target_id)
			if isl != null:
				Music.play(Worlds.id(isl.world), 1.6)
		return
	if score() < mb_next_m or flying or not current_bridge().is_empty():
		return
	mb_next_m += mb_every
	var isl := gen.get_island(target_id)
	var w := isl.world if isl != null else 0
	mb_active = true
	boss.visible = true
	boss.setup(Levels.BOSSES[w % Levels.BOSSES.size()], self, 0)
	boss.say("This road is MINE!")
	hud.show_world_banner(boss.boss_name(), UiKit.t("RIVAL! Reach %d islands") % Tuning.MINIBOSS_ISLANDS)
	Music.play("boss", 1.0)
	Save.vibrate(40)


func _defeat_miniboss() -> void:
	boss.die()
	rivals_beaten += 1
	drops += Tuning.MINIBOSS_REWARD
	ink = ink_max()
	var p := boss.hit_point()
	fx.burst(p, boss.body_color(), 40, 420.0, 12.0)
	fx.burst(p, Color("#ffc93c"), 24, 300.0)
	fx.popup(p + Vector2(0, 110), UiKit.t("RIVAL BEATEN!  +%d") % Tuning.MINIBOSS_REWARD, Color("#ffc93c"))
	Music.sfx("unlock_fanfare", 1.0, -3.0)
	shake = maxf(shake, 0.6)
	Save.vibrate(80)


# ---------------------------------------------------------------- island types

## The next island, if it crumbles, counts down while it waits; when it falls, the one
## after it becomes the next island (a longer draw, but no dead end).
func _update_crumble(delta: float) -> void:
	for isl in gen.candidates(target_id):
		if not isl.crumble or isl.connected:
			continue
		isl.crumble_t += delta
		if isl.crumble_t < Tuning.CRUMBLE_TIME:
			continue
		isl.dropped = true
		isl.drop_t = 0.0
		fx.burst(isl.center, Color("#b89a72"), 26, 300.0, 10.0)
		fx.popup(isl.center + Vector2(0, -60), "CRUMBLED!", Color("#ff8a3d"))
		Music.sfx("ink_empty", 0.6)
		shake = maxf(shake, 0.4)
		if gen.candidates(target_id).is_empty():
			target_id += 1
		break


# ---------------------------------------------------------------- tile bridges

## Notes of a rising scale for each tile tapped on a bridge.
const TILE_NOTES := [1.0, 1.125, 1.25, 1.5, 1.667, 2.0, 2.25, 2.5]
const TILE_COLORS := [Color("#ff5a6a"), Color("#ffa53d"), Color("#ffd23f"), Color("#4dd96b"), Color("#4da6ff"),
	Color("#9b5cff"), Color("#ff6fd0")]


## The tile bridge Inky must cross next (endless only), or {}.
func current_bridge() -> Dictionary:
	if level != 0 or state != State.PLAYING or flying:
		return {}
	return gen.bridge_to(target_id)


## A tap on a bridge: the lit tile of the next row hops Inky onto it; a wrong one cracks.
func _tap_bridge(br: Dictionary, p: Vector2) -> void:
	var i := int(br.next)
	if i >= br.rows.size():
		return
	var ln := 0
	for k in WorldGen.TILE_X.size():
		if absf(p.x - WorldGen.TILE_X[k]) < absf(p.x - WorldGen.TILE_X[ln]):
			ln = k
	var row: Dictionary = br.rows[i]
	if ln != int(row.lane):
		row.crack = ln
		row.crack_t = 0.0
		Music.sfx("ink_empty", 0.8, -4.0)
		Save.buzz("parry")
		fx.popup(Vector2(WorldGen.TILE_X[ln], row.pos.y - 50.0), "WRONG TILE!", Color("#ff5a6a"))
		return
	_hop_to(row.pos)
	row.hit = true
	br.next = i + 1
	Music.sfx("tile_note", TILE_NOTES[i % TILE_NOTES.size()], -3.0)
	fx.burst(row.pos, TILE_COLORS[i % TILE_COLORS.size()], 14, 200.0)
	Save.buzz("tap")
	if int(br.next) >= br.rows.size():
		_finish_bridge(br)


## Inky's path hops on to `to` (not ink: it costs nothing and can't be cut).
func _hop_to(to: Vector2) -> void:
	var from := track.end_point()
	var steps := maxi(3, int(from.distance_to(to) / 24.0))
	for s in range(1, steps + 1):
		track.add(from.lerp(to, float(s) / steps), Track.Kind.FLY)


## Every row tapped: one last hop onto the island, which counts as connecting to it.
func _finish_bridge(br: Dictionary) -> void:
	br.done = true
	var isl := gen.get_island(int(br.to))
	if isl == null:
		return
	_hop_to(isl.road[0])
	for idx in range(1, isl.road.size()):
		track.add(isl.road[idx], Track.Kind.ROAD, isl.id)
	isl.connected = true
	target_id = isl.id + 1
	# Crossing pays one ink drop per row.
	drops += br.rows.size()
	ink = minf(ink_max(), ink + br.rows.size() * 60.0)
	fx.popup(isl.entry() + Vector2(0, -40), UiKit.t("BRIDGE CROSSED!  +%d") % br.rows.size(), Color("#ffc93c"))
	fx.burst(isl.entry(), Color("#ffc93c"), 24, 260.0)
	Music.sfx("connect", 1.2)
	inky.cheer()


## 0..1: how high Inky is mid-hop between tiles (0 on a tile or off the bridge).
func _bridge_hop(pos: Vector2) -> float:
	if flying or track.size() < 2 or track.kinds[track.index_at(inky_d)] != Track.Kind.FLY:
		return 0.0
	var near := INF
	for br in gen.bridges:
		for row in br.rows:
			if row.hit:
				near = minf(near, absf(pos.y - float(row.pos.y)))
	if near == INF:
		return 0.0
	return sin(clampf(near / (Tuning.BRIDGE_ROW * 0.5), 0.0, 1.0) * PI * 0.5)


## Lightning cracks (and shakes the screen a little) and ghosts moan as they turn solid,
## when they're on screen.
func _hazard_sound(hz: Hazard) -> void:
	if hz.type != Hazard.Type.BOLT and hz.type != Hazard.Type.GHOST:
		return
	var on := hz.bolt_striking() if hz.type == Hazard.Type.BOLT else hz.ghost_solid()
	if on and not hz.cue and absf(hz.center().y - camera.position.y) < 760.0:
		if hz.type == Hazard.Type.BOLT:
			Music.sfx("thunder_crack", randf_range(0.9, 1.1), -4.0)
			shake = maxf(shake, 0.35)
		else:
			Music.sfx("ghost_boo", randf_range(0.9, 1.15), -8.0)
	hz.cue = on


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
			ink = minf(ink_max(), ink + Tuning.DROPLET_INK)
			drops += 2 if rainbow_t > 0.0 else 1
			Music.sfx("pickup", 0.95 + minf(0.35, drops * 0.02))
			fx.burst(dp.pos, Color("#49c6ff"), 14, 180.0)
			fx.popup(dp.pos + Vector2(0, -36), "+ink", Color("#49c6ff"))


# ---------------------------------------------------------------- power-ups

## Inky rescues a lost critter by walking past it: it becomes a sticker.
func _rescue_critters(pos: Vector2) -> void:
	for c in gen.critters:
		if c.found or c.pos.distance_to(pos) > Tuning.CRITTER_PICKUP:
			continue
		c.found = true
		c.found_at = world.time
		var name := String(Stickers.info(c.id).get("name", "Friend"))
		critters_found += 1
		if not persist:
			continue
		match Stickers.add(c.id):
			"page":
				var w := int(Stickers.info(c.id).world)
				var reward := Shop.item(Stickers.REWARDS[w])
				fx.popup(c.pos + Vector2(0, -70), "PAGE COMPLETE!", Color("#ffc93c"))
				fx.popup(c.pos + Vector2(0, -120), UiKit.t("%s unlocked!") % String(reward.get("name", "")), Color("#ffc93c"))
				Music.sfx("unlock_fanfare", 1.0, -2.0)
			"new":
				fx.popup(c.pos + Vector2(0, -70), UiKit.t("NEW STICKER: %s!") % name, Color("#ff6fae"))
				Music.sfx("mission")
			_:
				drops += Stickers.DUPLICATE_DROPS
				fx.popup(c.pos + Vector2(0, -70), UiKit.t("%s says hi!  +%d") % [name, Stickers.DUPLICATE_DROPS], Color("#ffc93c"))
				Music.sfx("connect", 1.25)
		fx.burst(c.pos, Color("#ff8fc4"), 18, 220.0)
		Save.vibrate(30)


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
		"bouncy":
			bounce_charges = PowerUp.BOUNCES
		"rainbow":
			rainbow_t = PowerUp.DURATION["rainbow"]
		"ice":
			ice_t = PowerUp.DURATION["ice"]
			Music.sfx("ice_whoosh", 1.0, -3.0)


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
		if isl.id >= target_id and isl.entry().y <= goal_y and not isl.dropped:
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
	gen.choose(land)
	for isl in gen.islands:
		if isl.id >= target_id and isl.id <= land.id and not isl.dropped:
			isl.connected = true
	for br in gen.bridges:
		if int(br.to) <= land.id:
			br.done = true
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
		fx.popup(pos + Vector2(0, -120), "CHALLENGE BEATEN!" if not challenge.is_empty() else "NEW BEST!", Color("#ffc93c"))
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
	if rainbow_t > 0.0:
		d["rainbow"] = rainbow_t / PowerUp.DURATION["rainbow"]
	if ice_t > 0.0:
		d["ice"] = ice_t / PowerUp.DURATION["ice"]
	if bounce_charges > 0:
		d["bouncy"] = float(bounce_charges) / PowerUp.BOUNCES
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
	if not current_bridge().is_empty():
		return Vector2.INF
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
	if level == 0:
		# Endless has no hearts: a shield saves you, otherwise it's the end of the run.
		if revive_t > 0.0 or flying:
			return
		if shield_t > 0.0:
			_pop_shield(inky.position)
			return
		_kill("boss")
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
		Engage.event("level_end", {"level": level, "success": 1, "stars": stars, "seconds": int(run_time)})
		if stars == 3 or gen.boss_level:
			Engage.great_moment()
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
			hud.show_world_banner(UiKit.t("LEVEL %d") % level, Levels.world_title(level))
		return
	var e := gen.plan.entry(current_segment)
	var lap := int(current_segment / Worlds.LIST.size()) + 1
	var sub := UiKit.t("WORLD %d") % (current_segment % Worlds.LIST.size() + 1)
	if lap > 1:
		sub = "LAP %d  -  %s" % [lap, Worlds.TIMES[e.y]]
	hud.show_world_banner(String(Worlds.info(e.x)["title"]), sub)


# ---------------------------------------------------------------- death

func _kill(reason: String) -> void:
	if state != State.PLAYING:
		return
	if admin:
		_admin_save(reason)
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


## Admin mode: whatever would have ended the run, Inky shrugs it off. Off the end of the
## road he's carried on to the next island.
func _admin_save(reason: String) -> void:
	invuln = maxf(invuln, 1.2)
	if reason == "fell":
		_start_flight()
		if not flying:
			# No island far enough ahead to fly to: hop straight to the next one.
			_hop_to_island(gen.get_island(target_id), 120.0)
	if admin_note_t <= 0.0:
		admin_note_t = 1.5
		fx.popup(inky.position + Vector2(0, -90), "ADMIN SAVE!", Color("#b07cff"))


## Endless runs can be continued (a rewarded ad), up to MAX_CONTINUES times.
func _can_continue() -> bool:
	return level == 0 and continues_used < MAX_CONTINUES and state == State.DYING


func _offer_continue() -> void:
	_set_state(State.OFFER)
	var p := ContinuePanel.new()
	p.title = "KEEP RUNNING?"
	p.subtitle = "Watch a short ad and Inky flies back in with a golden shield."
	p.left_text = UiKit.t("%d of %d continues left this run") % [MAX_CONTINUES - continues_used, MAX_CONTINUES]
	p.chosen.connect(_on_continue_choice)
	hud.add_child(p)


func _on_continue_choice(watch: bool) -> void:
	if state != State.OFFER:
		return
	if not watch:
		_finish_run()
		return
	Ads.show_rewarded("endless_continue", func(rewarded: bool) -> void:
		if state != State.OFFER:
			return
		if rewarded:
			continue_run()
		else:
			_finish_run())


## Back in the run after an ad: the danger around Inky is swept away, he flies on to the
## next island, and a golden shield keeps him safe for a few seconds.
func continue_run() -> void:
	continues_used += 1
	var at := inky.position
	inky.reset(at)
	inky.run()
	_set_state(State.PLAYING)
	ink = ink_max()
	revive_t = CONTINUE_SHIELD
	for i in range(gen.hazards.size() - 1, -1, -1):
		var hz: Hazard = gen.hazards[i]
		if hz.pos.y > at.y - 1600.0 and hz.pos.y < at.y + 300.0:
			fx.burst(hz.pos, Color("#ffc93c"), 14, 260.0)
			gen.hazards.remove_at(i)
	fx.burst(at, Color("#ffc93c"), 30, 320.0)
	fx.popup(at + Vector2(0, -80), "BACK IN THE RUN!", Color("#ffc93c"))
	Music.sfx("powerup")
	Save.vibrate(60)
	shake = 0.4
	_start_flight()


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
		_save_ghost(new_best, meters)
		Engage.event("endless_end", {"meters": meters, "reason": death_reason, "islands": target_id - 1,
			"daily": int(daily), "seconds": int(run_time), "rivals": rivals_beaten})
		if Save.tutorial_runs == Save.TUTORIAL_RUNS:
			Engage.event("tutorial_complete")
		if new_best and meters >= 300:
			Engage.great_moment()
	if persist and level > 0:
		Engage.event("level_end", {"level": level, "success": 0, "reason": death_reason,
			"progress": int(level_progress() * 100.0), "seconds": int(run_time)})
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
		if not challenge.is_empty():
			hud.show_challenge_result(meters, int(challenge.meters))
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
