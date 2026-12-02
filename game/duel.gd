extends Node2D
## Boss duel: Inky runs up a long island across three lanes while the boss keeps its
## distance at the far end and attacks.
##   swipe left/right - dodge (hop lanes)
##   tap              - parry the attack about to hit: early-ish = knock it aside,
##                      at the very last moment = PERFECT (slow motion, it flies back and
##                      hurts the boss)
## THE RULE: anything glowing RED can't be parried - only dodged. Everything else can be
## parried (or dodged).
## Attacks (see Bosses): thrown "balls" (stones, orbs, ice shards, knife flurries, charged
## ice spears - any may come red) and red "zones" that cover whole lanes (lasers, ice
## quakes racing along the ground, icicle hail) - get out of the marked lanes.
## The boss winds up before each attack (its staff glows red for a red one; staff raised
## to the sky = something is coming down from above or up from the ground).
## Every dodge and parry fills the "closer" bar (more with a combo). A full bar is a
## CRITICAL HIT. Getting hit costs a heart and pushes Inky back; red ice can freeze Inky.
## Bosses with "phase2" go into a second phase at half health (BLIZZARD!).
## The training duel (Elder Sumi) teaches each move first and can't be lost.

signal finished(won: bool)

enum State { INTRO, TALK, PLAY, CRIT, REVIVE, FINALE, WON, LOST }

const LANES := 3
const PERFECT := 0.11
const PERFECT_EASY := 0.17
const GOOD := 0.28
const PARRY_COOLDOWN := 0.38
const HEARTS := 3
const GAIN := {"dodge": 0.09, "parry": 0.12, "perfect": 0.2}
const HIT_PUSHBACK := 0.15
const WINDUP := 0.42
const LASER_ON := 0.35
## Attacks that cover whole lanes (always red).
const ZONES := ["laser", "quake", "hail", "meteor", "pillar", "burn", "wall", "breath"]
## Travel time of each thrown kind, relative to the boss's stone_time.
const TRAVEL := {"orb": 0.72, "knife": 0.62, "spear": 1.4, "fireball": 0.82, "slash": 0.6, "bat": 1.05, "potion": 1.2, "dragonball": 0.95}
const ICE_KINDS := ["shard", "knife", "spear", "quake", "hail"]
const FIRE_KINDS := ["fireball", "slash", "bat", "potion", "meteor", "pillar", "burn", "wall", "breath", "dragonball"]
const FIRE := Color("#ffb347")
## Pyra's sword dash: flames gather into her sword, she rushes down the path following
## Inky's lane, locks on (a ring closes) and swings. A PERFECT parry knocks her back.
const DASH_SUMMON := 0.75
const DASH_RECOVER := 0.6
const DASH_DAMAGE := 30
## The Clockwork Slash: ticks before MIDNIGHT, and where the clock sits above Inky.
const CLOCK_RISE := 360.0
## Ignis: how long he takes to fly in, and his rest between attacks.
const DRAGON_ENTER := 1.6
const DRAGON_REST := [2.8, 3.8]
const KNIFE_GAP := 0.34
## The last part of a quake's warning, when the spikes race up the lane.
const QUAKE_RUN := 0.55
## The last part of a hail's warning, when the icicles fall.
const HAIL_FALL := 0.5
const PHASE_TIME := 2.2
const ICE := Color("#bfefff")
## Nightmare: the giant ice sword sweeps across every lane - it can't be dodged, only
## parried (a PERFECT parry knocks it back into the boss).
const SWORD_WARN := 1.0
const SWORD_SWEEP := 0.75
const SWORD_DAMAGE := 40
## Absolute Zero (Nightmare, 15% health): the charge, then the stun if Inky survives it.
const ULT_TIME := 4.2
const STUN_TIME := 5.0
## Rage gusts: the arrow shows this long before the wind shoves Inky a lane.
const GUST_WARN := 1.0
## The final blow (a real boss beaten): the world goes dark, Inky and the boss turn to
## white silhouettes, Inky dashes through him, says something, and he shatters.
##   0      white flash          0.25 dark, Inky crouches     0.75 the dash
##   1.0    the cut (time stops) 1.3  Inky's line            2.9  the boss's last words
##   3.9    he shatters          4.4  colour returns          4.9  victory
const FINALE_TIME := 4.9
const FIN_DARK := 0.25
const FIN_DASH := 0.75
const FIN_CUT := 1.0
const FIN_SAY := 1.3
const FIN_BOSS := 2.9
const FIN_BREAK := 3.9
const FIN_LIGHT := 4.4
## What Inky says when he jumps back in after a revive.
const INKY_COMEBACKS := ["Not done yet!", "Round two!", "I'm not melting today!", "Miss me?"]
const INKY_QUIPS := ["Return to sender!", "You dropped this!", "Nope! Catch!", "Too slow, wizard!"]
## How much the arena painting is zoomed in past covering the screen.
const ARENA_ZOOM := 1.12

var boss_id := "monk"
var mode := ""
var boss: Dictionary = {}
var state := State.INTRO
var tutorial := false
## Tests turn this off so nothing is saved.
var persist := true
## Admin mode: Inky can't lose hearts and wins don't count.
var admin := false

var lane := 1
## How many lanes this duel has (3, or 5 on Nightmare).
var lanes := LANES
var inky_x := 360.0
var hearts := HEARTS
var max_hearts := HEARTS
var boss_hp := 100.0
var boss_max := 100.0
var closer := 0.0
var combo := 0
var best_combo := 0
var shots: Array = []
var invuln := 0.0
var parry_cd := 0.0
var attack_timer := 1.6
## The attack being wound up: {"kind", "red", "t", "dur"} (empty when none).
var windup := {}
## Queued attacks of a volley / flurry / combo: [{"kind", "red", "lane" (-1 = Inky's), "lanes", "at"}].
var volley: Array = []
var boss_pose := "idle"
var pose_t := 0.0
var slowmo := 0.0
var hitstop := 0.0
## An impact frame: speed lines, a ring and a flash where a big blow lands, for as long as
## the hit-stop freezes the fight. {"pos", "col", "t", "size"}
var impact := {}
var shake := 0.0
var clock := 0.0
var run_scroll := 0.0
var intro_t := 0.0
var crit_t := -1.0
var stats := {"dodge": 0, "parry": 0, "perfect": 0, "hits": 0, "red": 0, "sword": 0}
## Second phase: 2 once it started; phase_t counts the roar (-1 when not roaring).
var phase := 1
var phase_t := -1.0
## How hard it snows (ice arena): 0..1.
var storm := 0.0
## What the boss is saying (speech bubble) and for how much longer.
var taunt := ""
var taunt_t := 0.0
## Seconds Inky is still frozen in ice (can't dodge or parry).
var frozen := 0.0
var defeat_t := 0.0
## Effects: sparks/splashes, Inky's dodge afterimages, the parry slash and ground shockwaves.
var parts: Array = []
var ghosts: Array = []
var waves: Array = []
var slash_t := -1.0
var slash_perfect := false
var _dust := 0.0
var _low_said := false
## Nightmare: rage mode (below half health), Absolute Zero (charging: ult_t >= 0; the
## lane that stays safe), the stun after it, the wind gust about to hit ({"dir", "t"}),
## healing ink hearts floating down the lanes, and what Inky shouts (a speech bubble).
var rage := false
var ult_t := -1.0
var ult_done := false
var safe_lane := 0
var stun_t := 0.0
var gust := {}
var _gust_cd := 7.0
var pickups: Array = []
var _heart_cd := 0.0
var inky_line := ""
var inky_line_t := 0.0
## The final blow: seconds since it started; where Inky dashes from and to; his last line.
## Feel: Inky's dodge hop (-1 = not hopping) and which way, how hard he was just knocked
## back (1 -> 0), the camera drifting after his lane and kicked by hits, the boss's
## previous pose (cross-fading out), its lunge when it throws, and marks left on the
## ground by impacts: [{"pos", "kind": scorch/frost/crack/ink/dent, "r", "t", "life"}].
var hop_t := -1.0
var hop_dir := 0
var knock := 0.0
var cam_x := 0.0
var kick := Vector2.ZERO
var prev_pose := "idle"
var pose_fade := 0.0
var lunge := 0.0
var marks: Array = []
## The pause menu is open (the duel stands still).
var paused := false
## Revives used this fight (each one a rewarded ad; the boss's "revives" says how many).
var revives_used := 0
## Ignis, Pyra's flame familiar (her rage on Nightmare) - a living ball of fire with a face:
## {"t", "state": "enter"/"idle", "timer", "flinch"} - empty until she summons him.
var dragon := {}
## The sword dash in progress: {"phase": "summon"/"rush"/"lock"/"recover", "t", "lane", "x",
## "k" (0 = on her platform .. 1 = right at Inky), "resolved", "knocked"}; empty when none.
var dash := {}
var finale_t := -1.0
var fin_from := Vector2.ZERO
var fin_to := Vector2.ZERO
var fin_line := ""
## Camera punch-in (perfect parries, critical hits, the phase change): decays to 0.
var zoom_kick := 0.0
## The boss's picture pops a little bigger when it changes pose; it flashes white when hurt.
var pose_pop := 0.0
var hurt_flash := 0.0
var _last_pose := "idle"
## Things to do a moment from now: [{"t": seconds left, "fn": Callable}].
var _later: Array = []
var _taunt_cd := 0.0
var _frozen_pop := 0.0
## Tutorial: lesson index, and progress on the current lesson's task.
var step := -1
var task_count := 0
var said := ""

var inky: Inky
var view: DuelView
var front: DuelFront
var hud: DuelHud
var rng := RandomNumberGenerator.new()
var _press := Vector2.ZERO
var _pressed := false
var _swiped := false


func _ready() -> void:
	admin = Admin.on()
	if admin:
		persist = false
	setup(Session.duel_boss, Session.duel_mode)
	brush_id = Save.equipped_id("brush")
	view = DuelView.new()
	view.duel = self
	add_child(view)
	inky = Inky.new()
	inky.dir = Vector2.UP
	inky.scale = Vector2(1.35, 1.35)
	add_child(inky)
	inky.run()
	front = DuelFront.new()
	front.duel = self
	add_child(front)
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	hud = DuelHud.new()
	hud.duel = self
	layer.add_child(hud)
	var track := String(boss.get("music", "boss"))
	Music.play(track if ResourceLoader.exists("res://assets/music/%s.mp3" % track) else "boss")
	Music.sfx("vs_slam")


func setup(id: String, m := "") -> void:
	boss_id = id if Bosses.exists(id) else "monk"
	boss = Bosses.info(boss_id, m)
	mode = String(boss.get("mode", ""))
	tutorial = bool(boss.get("tutorial", false))
	boss_max = float(boss.hp)
	boss_hp = boss_max
	max_hearts = int(boss.get("hearts", HEARTS))
	hearts = max_hearts
	lanes = int(boss.get("lanes", LANES))
	lane = lanes / 2
	inky_x = lane_x(lane)
	_heart_cd = float(boss.get("heart_drop", 0.0))
	storm = 0.3 if is_ice() else 0.0
	rng.randomize()
	state = State.INTRO
	intro_t = 0.0


func is_ice() -> bool:
	return String(boss.get("arena", "")) == "ice"


func is_fire() -> bool:
	return String(boss.get("arena", "")) == "fire"


func size() -> Vector2:
	return get_viewport_rect().size


func lane_x(i: int) -> float:
	if lanes == 3:
		return size().x * (0.22 + 0.28 * i)
	return size().x * (0.1 + 0.8 * i / float(lanes - 1))


func inky_y() -> float:
	return size().y * 0.78


## Where the boss stands: further away when you're far, nearer as the closer bar fills.
func boss_pos() -> Vector2:
	var s := size()
	var knock := 30.0 if boss_pose == "hurt" else 0.0
	var far := s.y * 0.3
	var a: Dictionary = Bosses.ARENAS.get(String(boss.get("arena", "")), {})
	if a.has("stage") and arena_texture() != null:
		far = arena_point(a.stage).y
	var home := Vector2(s.x * 0.5 + sin(clock * 0.9) * 30.0, lerpf(far, s.y * 0.5, closer) - knock + sin(clock * 2.2) * 4.0)
	if dash.is_empty():
		return home
	# The sword dash: she rushes down the path right up to Inky's lane.
	return home.lerp(Vector2(float(dash.x), inky_y() - 150.0), float(dash.k))


## How big the boss picture is drawn (smaller far away on the painted arenas).
func boss_scale() -> float:
	var far := 0.36 if arena_texture() != null else 0.42
	var sc := lerpf(far, 0.6, closer)
	if not dash.is_empty():
		sc = lerpf(sc, 0.62, float(dash.k))
	return sc * float(boss.get("scale", 1.0))


## The arena's painting (null: the arena is drawn by hand).
func arena_texture() -> Texture2D:
	return Bosses.arena_texture(String(boss.get("arena", "")))


## The painting's size on screen: it covers the screen, zoomed in a little and pinned to
## the top (so the far platform sits a bit lower, under the health plaque).
func arena_scale() -> float:
	var tex := arena_texture()
	if tex == null:
		return 1.0
	var s := size()
	return maxf(s.x / tex.get_width(), s.y / tex.get_height()) * ARENA_ZOOM


## A pixel of the arena painting, on screen.
func arena_point(px: Vector2) -> Vector2:
	var tex := arena_texture()
	if tex == null:
		return px
	var sc := arena_scale()
	return Vector2((size().x - tex.get_width() * sc) * 0.5, 0.0) + px * sc


## The path in the painting, on screen: far left, far right, near right, near left.
func path_corners() -> Array:
	var a: Dictionary = Bosses.ARENAS.get(String(boss.get("arena", "")), {})
	if not a.has("path") or arena_texture() == null:
		return []
	return (a.path as Array).map(func(p: Vector2) -> Vector2: return arena_point(p))


## Where the path's edges meet in the distance.
func path_vanish() -> Vector2:
	var c := path_corners()
	if c.is_empty():
		return Vector2(size().x * 0.5, 0.0)
	var hit: Variant = Geometry2D.line_intersects_line(c[0], (c[3] as Vector2) - (c[0] as Vector2), c[1],
		(c[2] as Vector2) - (c[1] as Vector2))
	return hit if hit != null else Vector2(size().x * 0.5, 0.0)


## A pixel of the boss picture (640x800), on screen.
func sprite_point(px: Vector2) -> Vector2:
	return boss_pos() + (px - Vector2(320, 840)) * boss_scale()


## Where the boss's staff tip is right now (attacks come from here).
func staff_pos() -> Vector2:
	var anchors: Dictionary = boss.get("anchors", {"cast": Vector2(390, 460)})
	return sprite_point(anchors.get(boss_pose, anchors.get("cast", Vector2(390, 460))))


## The boss's face (speech bubbles point here).
func head_pos() -> Vector2:
	var face: Rect2 = boss.get("face", Rect2(220, 220, 200, 200))
	return sprite_point(face.get_center())


func _process(delta: float) -> void:
	tick(delta)


func tick(real_delta: float) -> void:
	if paused:
		return
	real_delta = minf(real_delta, 0.05)
	slowmo = maxf(0.0, slowmo - real_delta)
	shake = maxf(0.0, shake - real_delta * 2.0)
	taunt_t = maxf(0.0, taunt_t - real_delta)
	inky_line_t = maxf(0.0, inky_line_t - real_delta)
	_taunt_cd -= real_delta
	zoom_kick = maxf(0.0, zoom_kick - real_delta * 2.6)
	pose_pop = maxf(0.0, pose_pop - real_delta * 5.0)
	hurt_flash = maxf(0.0, hurt_flash - real_delta * 6.0)
	if boss_pose != _last_pose:
		prev_pose = _last_pose
		pose_fade = 1.0
		_last_pose = boss_pose
		pose_pop = 1.0
	pose_fade = maxf(0.0, pose_fade - real_delta * 8.0)
	lunge = maxf(0.0, lunge - real_delta * 4.0)
	knock = maxf(0.0, knock - real_delta * 2.8)
	kick = kick.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * real_delta))
	if not impact.is_empty():
		impact.t = float(impact.t) + real_delta
		if float(impact.t) > 0.3:
			impact = {}
	if hop_t >= 0.0:
		hop_t += real_delta
		if hop_t > 0.24:
			hop_t = -1.0
	cam_x = lerpf(cam_x, -(inky_x - size().x * 0.5) * 0.08, 1.0 - exp(-4.0 * real_delta))
	for l in _later:
		l.t = float(l.t) - real_delta
	var due := _later.filter(func(l: Dictionary) -> bool: return float(l.t) <= 0.0)
	_later = _later.filter(func(l: Dictionary) -> bool: return float(l.t) > 0.0)
	for l in due:
		(l.fn as Callable).call()
	_frozen_pop -= real_delta
	slash_t = slash_t + real_delta if slash_t >= 0.0 else -1.0
	if slash_t > 0.22:
		slash_t = -1.0
	if is_ice():
		storm = move_toward(storm, 1.0 if phase == 2 else 0.3, real_delta * 0.6)
	_update_effects(real_delta)
	if hitstop > 0.0:
		# A tiny freeze on impact: only effects move.
		hitstop -= real_delta
		_redraw()
		return
	var delta := real_delta * (0.25 if slowmo > 0.0 else 1.0)
	clock += delta
	pose_t = maxf(0.0, pose_t - delta)
	if pose_t <= 0.0 and windup.is_empty():
		boss_pose = "idle"
	var target_x := lane_x(lane)
	if absf(inky_x - target_x) > 2.0:
		ghosts.append({"x": inky_x, "life": 0.25})
	inky_x = move_toward(inky_x, target_x, 2400.0 * real_delta)
	if inky != null and state == State.FINALE:
		inky.position = finale_inky_pos()
		inky.modulate = Color(20, 20, 20, 1) if finale_dark() > 0.5 else Color.WHITE
		inky.scale = Vector2(1.35, 1.35).lerp(Vector2(2.1, 2.1), clampf(finale_dark(), 0.0, 1.0))
	elif inky != null:
		# A little hop when he dodges; shoved back (and flashing red) when he's hit.
		var hk := clampf(hop_t / 0.24, 0.0, 1.0) if hop_t >= 0.0 else 0.0
		var lift := sin(hk * PI) * 34.0
		inky.position = Vector2(inky_x, inky_y() - (_crit_lift() if state == State.CRIT else 0.0) - lift + knock * knock * 46.0)
		inky.rotation = hop_dir * 0.35 * sin(hk * PI) + sin(clock * 40.0) * 0.18 * knock
		inky.modulate = Color(1.0, 1.0 - 0.55 * knock, 1.0 - 0.55 * knock)
		inky.battered = not tutorial and hearts == 1 and (state == State.PLAY or state == State.CRIT)
		inky.advance(0.0 if frozen > 0.0 else delta)
	match state:
		State.INTRO:
			intro_t += real_delta
			if intro_t >= 3.0:
				_begin()
		State.PLAY:
			run_scroll += delta * 420.0
			_run_dust(delta)
			_play_step(delta)
		State.CRIT:
			run_scroll += delta * 900.0
			_crit_step(real_delta)
		State.TALK:
			run_scroll += delta * 160.0
		State.REVIVE:
			pass
		State.FINALE:
			_finale_step(real_delta)
		State.WON:
			defeat_t += real_delta
	_redraw()


func _redraw() -> void:
	# The camera punches in a little on big moments (the HUD stays put).
	var z := 1.0 + 0.07 * zoom_kick * zoom_kick
	var focus := Vector2(size().x * 0.5, size().y * 0.5)
	scale = Vector2(z, z)
	# ...drifts a touch after Inky's lane, and kicks when he's hit.
	position = focus * (1.0 - z) + Vector2(cam_x, 0.0) + kick
	if view != null:
		view.queue_redraw()
	if front != null:
		front.queue_redraw()


func _update_effects(dt: float) -> void:
	for p in parts:
		p.pos += p.vel * dt
		p.vel *= 1.0 - 2.5 * dt
		p.vel.y += float(p.get("grav", 0.0)) * dt
		p.life -= dt
	parts = parts.filter(func(p: Dictionary) -> bool: return p.life > 0.0)
	for g in ghosts:
		g.life -= dt
	ghosts = ghosts.filter(func(g: Dictionary) -> bool: return g.life > 0.0)
	for w in waves:
		w.t += dt
	waves = waves.filter(func(w: Dictionary) -> bool: return w.t < 0.6)
	for m in marks:
		m.t = float(m.t) + dt
	marks = marks.filter(func(m: Dictionary) -> bool: return float(m.t) < float(m.life))


func _burst(at: Vector2, col: Color, n: int, speed: float, size := 6.0, grav := 0.0, shard := false) -> void:
	for i in n:
		var a := rng.randf() * TAU
		parts.append({"pos": at, "vel": Vector2(cos(a), sin(a)) * rng.randf_range(speed * 0.3, speed),
			"life": rng.randf_range(0.3, 0.6), "max": 0.6, "col": col, "size": rng.randf_range(size * 0.5, size),
			"grav": grav, "shard": shard, "rot": rng.randf() * TAU})


func _run_dust(delta: float) -> void:
	_dust -= delta
	if _dust <= 0.0:
		_dust = 0.12
		parts.append({"pos": Vector2(inky_x + rng.randf_range(-14, 14), inky_y() + 30.0),
			"vel": Vector2(rng.randf_range(-30, 30), rng.randf_range(40, 90)), "life": 0.45, "max": 0.45,
			"col": Color(1, 1, 1, 0.5) if not is_ice() else Color(0.85, 0.95, 1.0, 0.8), "size": rng.randf_range(5, 9),
			"grav": 0.0})


func _begin() -> void:
	if tutorial:
		_next_lesson()
	else:
		state = State.PLAY
		Music.voice("ann_fight")
		later(0.8, func() -> void: speak("start", 2.8))


## The boss says something (speech bubble over its head).
func say(text: String, secs := 2.2) -> void:
	if text == "":
		return
	taunt = text
	taunt_t = secs


## The blade Inky carries (the shop's BLADE tab), and one won in this fight (or "").
var brush_id := "brush_ink"
var earned_brush := ""


## A heavy blow: freeze the fight for a moment and flash an impact frame where it landed.
func _impact(at: Vector2, col: Color, stop: float, sz := 1.0) -> void:
	hitstop = maxf(hitstop, stop)
	impact = {"pos": at, "col": col, "t": 0.0, "size": sz}


## Leaves a mark on the ground that fades: "scorch", "frost", "crack", "ink" or "dent".
func mark(at: Vector2, kind: String, r := 40.0) -> void:
	marks.append({"pos": at, "kind": kind, "r": r, "t": 0.0, "life": 3.5 if kind != "dent" else 2.0, "seed": rng.randf() * 10.0})
	if marks.size() > 28:
		marks.pop_front()


## Does something a moment from now (on the duel's own clock).
func later(secs: float, fn: Callable) -> void:
	_later.append({"t": secs, "fn": fn})


## The boss says one of its lines for a moment ("start", "hit", "phase"...), out loud:
## the bubble stays up at least as long as the voice.
func speak(key: String, secs := 2.2) -> void:
	if mode != "" and boss.get("lines", {}).has(key + "_" + mode):
		key = key + "_" + mode
	var v: Variant = boss.get("lines", {}).get(key, "")
	var opts: Array = v if v is Array else ([v] if String(v) != "" else [])
	if opts.is_empty():
		return
	var i := rng.randi_range(0, opts.size() - 1)
	var secs_voiced := Music.voice("%s_%s_%d" % [boss_id, key, i])
	say(String(opts[i]), maxf(secs, secs_voiced + 0.4))


## One of the boss's lines for a moment ("start", "hit", "phase"...), picked at random.
func line(key: String) -> String:
	var v: Variant = boss.get("lines", {}).get(key, "")
	if v is Array:
		return String((v as Array)[rng.randi_range(0, (v as Array).size() - 1)]) if not (v as Array).is_empty() else ""
	return String(v)


# ------------------------------------------------------------------ tutorial

func _next_lesson() -> void:
	step += 1
	task_count = 0
	shots = []
	volley = []
	windup = {}
	if step >= Bosses.LESSONS.size():
		return
	var l: Dictionary = Bosses.LESSONS[step]
	said = String(l.say)
	state = State.TALK
	Music.voice("%s_lesson_%d" % [boss_id, step])
	attack_timer = 1.0


func lesson() -> Dictionary:
	return Bosses.LESSONS[step] if tutorial and step >= 0 and step < Bosses.LESSONS.size() else {}


## Tap during a speech bubble: on to the task (or the next line).
func continue_talk() -> void:
	if state != State.TALK:
		return
	var l := lesson()
	if l.is_empty():
		return
	Music.stop_voice(0)
	if l.has("task"):
		state = State.PLAY
		attack_timer = 0.8
	else:
		_next_lesson()


func _task_done(kind: String) -> void:
	var l := lesson()
	if l.is_empty() or not l.has("task"):
		return
	var t := String(l.task)
	if t == kind or (t == "parry" and kind == "perfect"):
		task_count += 1
		if task_count >= int(l.get("count", 1)):
			_next_lesson()


# ------------------------------------------------------------------ attacks

func _play_step(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	parry_cd = maxf(0.0, parry_cd - delta)
	frozen = maxf(0.0, frozen - delta)
	if phase_t >= 0.0:
		# The boss roars into its second phase: no attacks meanwhile (a summoned dragon flies in).
		phase_t += delta
		if not dragon.is_empty() and dragon.state == "enter":
			_dragon_step(delta)
		if phase_t >= PHASE_TIME:
			phase_t = -1.0
			attack_timer = 0.5
		return
	stun_t = maxf(0.0, stun_t - delta)
	_update_pickups(delta)
	if ult_t >= 0.0:
		_ult_step(delta)
		return
	if stun_t > 0.0:
		# Stunned after Absolute Zero: no attacks, he just reels.
		attack_timer = maxf(attack_timer, 0.8)
		if pose_t <= 0.0:
			boss_pose = "hurt"
			pose_t = 0.3
	if rage and boss.get("gusts", true):
		_gust_step(delta)
	if not dragon.is_empty():
		_dragon_step(delta)
	if not dash.is_empty():
		_dash_step(delta)
	if not windup.is_empty():
		windup.t = float(windup.t) + delta
		if float(windup.t) >= float(windup.dur):
			_launch(String(windup.kind), bool(windup.red))
			windup = {}
	else:
		attack_timer -= delta
		if attack_timer <= 0.0 and volley.is_empty():
			_choose_attack()
	for v in volley:
		v.at = float(v.at) - delta
		if float(v.at) <= 0.0:
			_spawn(v)
	volley = volley.filter(func(v: Dictionary) -> bool: return float(v.at) > 0.0)
	for s in shots:
		s.t = float(s.t) + delta
		if s.get("zone", false):
			_update_zone(s)
		elif s.get("sword", false):
			_update_sword(s, delta)
		elif s.get("clock", false):
			_update_clock(s, delta)
		else:
			_update_ball(s, delta)
	shots = shots.filter(func(s: Dictionary) -> bool: return not s.done)


## Picks the next attack (lessons pick for themselves) and starts the wind-up.
func _choose_attack() -> void:
	var l := lesson()
	var fast: bool = not tutorial and (phase == 2 or (boss_hp < boss_max * 0.5 and not boss.get("phase2", false)))
	var gap: Array = boss.interval
	attack_timer = rng.randf_range(float(gap[0]), float(gap[1])) * (0.62 if rage else (0.75 if fast else 1.0))
	var kind := "stone"
	var red := false
	if not l.is_empty() and l.has("attack") and String(l.get("task", "")) != "spar":
		attack_timer = 2.0
		match String(l.attack):
			"red":
				kind = "laser" if rng.randf() < 0.5 else "stone"
				red = true
			_:
				kind = String(l.attack)
	else:
		var weights: Dictionary = boss.get("phase2_attacks", boss.attacks) if phase == 2 else boss.attacks
		var total := 0
		for k in weights:
			total += int(weights[k])
		var r := rng.randi_range(0, total - 1)
		for k in weights:
			r -= int(weights[k])
			if r < 0:
				kind = String(k)
				break
		red = kind in ZONES or (kind in ["stone", "orb", "shard", "spear", "snowball", "fireball", "slash", "potion"] \
			and rng.randf() < float(boss.get("red_chance", 0.2)))
	# Ground and sky attacks never stack on Nightmare/in rage: one at a time, with room to
	# breathe after it; the rest can come in quick rage combos.
	var zone_kinds := ["quake", "hail", "avalanche", "laser", "airstrike", "pillar", "firestorm", "clock", "wall"]
	if (rage or lanes > 3) and kind in zone_kinds and _zone_busy():
		kind = "fireball" if is_fire() else "shard"
		red = rng.randf() < float(boss.get("red_chance", 0.2))
	if rage and not (kind in zone_kinds) and rng.randf() < 0.25:
		attack_timer *= 0.45
	if kind == "dash":
		_start_dash()
		return
	var dur := WINDUP
	var pose := "cast"
	match kind:
		"spear":
			dur = WINDUP * 2.2
			Music.sfx("spear_charge", 1.0, -2.0)
		"quake", "hail", "avalanche":
			dur = WINDUP * 1.5
			pose = "raise"
		"sword", "double_sword":
			dur = WINDUP * 2.2
			pose = "raise"
			Music.sfx("sword_summon")
			if _taunt_cd <= 0.0:
				speak("sword", 1.6)
				_taunt_cd = 3.0
		"snowball", "barrage":
			dur = WINDUP * 1.3
			Music.sfx("snowball_roll", 1.0, -3.0)
		"airstrike", "firestorm":
			dur = WINDUP * 1.5
			pose = "raise"
		"pillar":
			dur = WINDUP * 1.4
			pose = "raise"
		"clock":
			dur = WINDUP * 1.8
			pose = "raise"
			Music.sfx("clock_tick", 0.7)
		"wall":
			dur = WINDUP * 1.3
			pose = "slam"
	windup = {"kind": kind, "red": red, "t": 0.0, "dur": dur}
	boss_pose = pose
	pose_t = dur + 0.2


func _launch(kind: String, red: bool) -> void:
	lunge = 1.0
	match kind:
		"laser":
			var target := lane if rng.randf() < 0.8 else rng.randi_range(0, lanes - 1)
			shots.append(_zone("laser", [target]))
			Music.sfx("laser_charge")
		"volley":
			# Three quick throws across the lanes, starting with Inky's; one may be red.
			var order := [lane, (lane + 1) % lanes, (lane + 2) % lanes]
			for i in 3:
				volley.append({"kind": "stone" if i != 1 else "orb", "red": i == 2 and rng.randf() < 0.5,
					"lane": order[i], "at": i * 0.38})
			attack_timer += 0.8
		"knives":
			# A flurry down Inky's lane: parry them in rhythm. One may be red - hop out!
			var n := int(boss.get("knives", 3))
			var red_i := -1
			if n >= 2 and rng.randf() < float(boss.get("red_chance", 0.2)) * 1.6:
				red_i = rng.randi_range(1, n - 1)
			for i in n:
				volley.append({"kind": "knife", "red": i == red_i, "lane": -1, "at": i * KNIFE_GAP})
			attack_timer += KNIFE_GAP * n
		"quake", "hail":
			_spawn({"kind": kind, "lanes": _lanes_with_me(int(boss.get(kind + "_lanes", 1)))})
			attack_timer += 0.4 + (0.5 if rage else 0.0)
		"avalanche":
			# Icicles on two lanes, then a quake along two others: two dodges in a row.
			# The second safe lane is always right next to the first: one hop, with time to make it.
			var safe_a := rng.randi_range(0, lanes - 1)
			var safe_b := safe_a + (1 if safe_a == 0 or (safe_a < lanes - 1 and rng.randf() < 0.5) else -1)
			volley.append({"kind": "hail", "lanes": _all_but(safe_a), "at": 0.0})
			volley.append({"kind": "quake", "lanes": _all_but(safe_b), "at": 1.15})
			hud.banner("AVALANCHE!", Color("#9ff3ff"))
			speak("avalanche", 1.4)
			_taunt_cd = 3.0
			attack_timer += 2.4
		"sword":
			shots.append(_sword(1.0 if rng.randf() < 0.5 else -1.0, 0.0))
			attack_timer += SWORD_SWEEP + 0.4
		"double_sword":
			# Two sweeps, one each way: parry, then parry again.
			var d := 1.0 if rng.randf() < 0.5 else -1.0
			shots.append(_sword(d, 0.0))
			shots.append(_sword(-d, 1.05))
			hud.banner("DOUBLE SLASH!", Color("#ff6b6b"))
			attack_timer += SWORD_SWEEP + 1.6
		"bats":
			# Fire bats that follow Inky's lane, one after another.
			for i in int(boss.get("bats", 2)):
				volley.append({"kind": "bat", "red": false, "lane": -1, "at": i * 0.42})
			Music.sfx("bat_swarm")
			attack_timer += 0.42 * int(boss.get("bats", 2))
		"airstrike":
			_spawn({"kind": "meteor", "lanes": _lanes_with_me(int(boss.get("meteor_lanes", 1)))})
			if _taunt_cd <= 0.0 and rng.randf() < 0.5:
				speak("airstrike", 1.6)
				_taunt_cd = 4.0
			attack_timer += 0.6
		"pillar":
			_spawn({"kind": "pillar", "lanes": _lanes_with_me(int(boss.get("pillar_lanes", 1)))})
			attack_timer += 0.4
		"clock":
			shots.append(_clock())
			if _taunt_cd <= 0.0:
				speak("clock", 1.6)
				_taunt_cd = 4.0
			attack_timer += float(boss.get("clock_tick", 0.55)) * (lanes + 3) + 1.4
		"wall":
			# Two walls of fire rolling down the path, each with one gap (the second near the first).
			var gap_a := rng.randi_range(0, lanes - 1)
			var gap_b := clampi(gap_a + rng.randi_range(-2, 2), 0, lanes - 1)
			if gap_b == gap_a:
				gap_b = clampi(gap_a + (1 if gap_a < lanes - 1 else -1), 0, lanes - 1)
			volley.append({"kind": "wall", "lanes": _all_but(gap_a), "at": 0.0})
			volley.append({"kind": "wall", "lanes": _all_but(gap_b), "at": 1.05})
			Music.sfx("flame_wall")
			if _taunt_cd <= 0.0 and rng.randf() < 0.5:
				speak("wall", 1.8)
				_taunt_cd = 4.0
			attack_timer += 2.4
		"firestorm":
			# Meteors on all lanes but one, then fire pillars on all but the lane next to it.
			var safe_a := rng.randi_range(0, lanes - 1)
			var safe_b := safe_a + (1 if safe_a == 0 or (safe_a < lanes - 1 and rng.randf() < 0.5) else -1)
			volley.append({"kind": "meteor", "lanes": _all_but(safe_a), "at": 0.0})
			volley.append({"kind": "pillar", "lanes": _all_but(safe_b), "at": 1.15})
			hud.banner("FIRESTORM!", FIRE)
			speak("firestorm", 1.4)
			_taunt_cd = 3.0
			attack_timer += 2.6
		"barrage":
			# Three giant snowballs down three lanes (one of them yours); one may be red.
			var picks := _lanes_with_me(3)
			for i in picks.size():
				volley.append({"kind": "snowball", "red": i == 2 and rng.randf() < 0.5, "lane": picks[i], "at": i * 0.42})
			attack_timer += 1.2
		_:
			_spawn({"kind": kind, "red": red, "lane": lane})


## Puts one attack into play (straight away or from a volley).
func _spawn(v: Dictionary) -> void:
	var kind := String(v.kind)
	if kind in ZONES:
		shots.append(_zone(kind, v.lanes))
		if kind == "meteor":
			Music.sfx("meteor_fall")
			boss_pose = "raise"
			pose_t = 0.5
		elif kind == "pillar":
			_slam()
		if kind == "quake":
			_slam()
		elif kind == "hail":
			Music.sfx("icicle_fall")
			boss_pose = "raise"
			pose_t = 0.5
		return
	var target := int(v.get("lane", -1))
	shots.append(_shot(kind, bool(v.get("red", false)), lane if target < 0 else target))
	match kind:
		"knife":
			Music.sfx("ice_knife", rng.randf_range(0.95, 1.15))
		"shard", "spear":
			Music.sfx("ice_shard", 0.75 if kind == "spear" else rng.randf_range(0.95, 1.1))
		"snowball":
			Music.sfx("snowball_roll", rng.randf_range(0.9, 1.1), -2.0)
		"fireball":
			Music.sfx("fireball", rng.randf_range(0.9, 1.1))
		"slash":
			Music.sfx("fire_slash", rng.randf_range(0.95, 1.1))
		"potion":
			Music.sfx("stone_throw", 1.3, -4.0)
		"dragonball":
			Music.sfx("fireball", rng.randf_range(0.7, 0.8))
		"bat":
			pass
		_:
			Music.sfx("stone_throw", rng.randf_range(0.9, 1.1) * (0.8 if v.get("red", false) else 1.0))


## The staff driven into the ice: a shockwave at the boss's feet.
func _slam() -> void:
	boss_pose = "slam"
	pose_t = 0.6
	shake = maxf(shake, 0.5)
	waves.append({"pos": boss_pos() + Vector2(0, 6), "t": 0.0})
	if is_fire():
		_burst(boss_pos(), FIRE, 22, 420.0, 9.0, -200.0)
		Music.sfx("fire_pillar", 0.85, -4.0)
	else:
		_burst(boss_pos(), ICE, 22, 420.0, 9.0, 500.0, true)
		Music.sfx("ice_quake")


## Inky's lane plus random others, n lanes in all (never every lane).
func _lanes_with_me(n: int) -> Array:
	var picked := [lane]
	var others := _all_but(lane)
	others.shuffle()
	for o in others:
		if picked.size() >= mini(n, lanes - 1):
			break
		picked.append(o)
	return picked


func _all_but(x: int) -> Array:
	var a := []
	for i in lanes:
		if i != x:
			a.append(i)
	return a


## A red attack covering whole lanes: strikes "warn" seconds from now, stays deadly "active".
func _zone(kind: String, lanes: Array) -> Dictionary:
	var warn := float(boss.get("laser_warn", 1.1))
	var active := LASER_ON
	if kind == "quake" or kind == "hail":
		warn = float(boss.get("zone_time", 1.2))
		active = 0.3 if kind == "quake" else 0.25
	elif kind == "meteor":
		# The meteors land, then the ground keeps burning a moment.
		warn = float(boss.get("zone_time", 1.2))
		active = 1.0
	elif kind == "pillar":
		warn = float(boss.get("zone_time", 1.2))
		active = 0.4
	elif kind == "burn":
		# A potion's burning patch: deadly straight away, for a little while.
		warn = 0.02
		active = 1.3
	elif kind == "wall":
		# The wall rolls down from her to Inky.
		warn = float(boss.get("zone_time", 1.2)) * 1.15
		active = 0.3
	elif kind == "breath":
		# Ignis takes a breath, then flames pour down the lane and keep burning.
		warn = 1.0
		active = 0.9
	return {"kind": kind, "zone": true, "red": true, "lanes": lanes.duplicate(), "lane": int(lanes[0]), "t": 0.0,
		"warn": warn, "active": active, "fired": false, "was_in": lane in lanes, "done": false}


func _shot(kind: String, red: bool, target: int) -> Dictionary:
	if kind in ZONES:
		return _zone(kind, [target])
	var time := float(boss.stone_time) * float(TRAVEL.get(kind, 1.0)) * (1.12 if red else 1.0)
	if tutorial and String(lesson().get("task", "spar")) != "spar":
		time *= 1.25
	var from := staff_pos() if kind != "snowball" else boss_pos() + Vector2(0, -24)
	if kind == "dragonball":
		from = dragon_mouth()
	return {"kind": kind, "red": red, "lane": target, "t": 0.0, "travel": time, "from": from, "state": "fly",
		"aimed_at_me": target == lane, "moved": false, "done": false, "back_t": 0.0, "spin": rng.randf() * TAU,
		"dir": 1.0, "x": lane_x(target), "seek": kind == "bat" or (kind == "shard" and rng.randf() < float(boss.get("seeker", 0.0))),
		"locked": false}


## Where a thrown attack is drawn.
func ball_pos(s: Dictionary) -> Vector2:
	var to := Vector2(float(s.x), inky_y() - 30.0)
	match String(s.state):
		"fly":
			var k := clampf(float(s.t) / float(s.travel), 0.0, 1.05)
			var arc := 40.0 if s.kind in ["orb", "knife", "spear"] else (absf(sin(k * PI * 3.0)) * 18.0 if s.kind == "snowball" else 110.0)
			match String(s.kind):
				"fireball":
					arc = 80.0
				"slash":
					arc = 16.0
				"bat":
					arc = 70.0 + sin(clock * 9.0 + float(s.spin)) * 25.0
				"potion":
					arc = 230.0
				"dragonball":
					arc = 60.0
			var sway := Vector2(sin(clock * 3.0 + float(s.spin)) * 26.0 * storm * (1.0 - k), 0.0) if is_ice() else Vector2.ZERO
			return (s.from as Vector2).lerp(to, k) + Vector2(0, -sin(k * PI) * arc) + sway
		"deflect":
			return to + Vector2(float(s.dir) * float(s.back_t) * 1000.0, -float(s.back_t) * 380.0 + float(s.back_t) * float(s.back_t) * 600.0)
		"reflect":
			var k2 := clampf(float(s.back_t) / 0.45, 0.0, 1.0)
			var back := dragon_pos() if s.kind == "dragonball" and not dragon.is_empty() else boss_pos() + Vector2(0, -120)
			return to.lerp(back, k2) + Vector2(0, -sin(k2 * PI) * 70.0)
	return to


func _update_ball(s: Dictionary, delta: float) -> void:
	var trail: Array = s.get("trail", [])
	trail.append(ball_pos(s))
	if trail.size() > 10:
		trail.pop_front()
	s.trail = trail
	match String(s.state):
		"fly":
			if s.seek and not s.locked:
				# A seeker follows Inky's lane until halfway, then locks on.
				if float(s.t) < float(s.travel) * 0.55:
					s.lane = lane
				else:
					s.locked = true
					Music.sfx("tap", 1.7, -4.0)
			s.x = move_toward(float(s.x), lane_x(int(s.lane)), 1100.0 * delta)
			if int(s.lane) != lane:
				s.moved = true
			if float(s.t) >= float(s.travel):
				var land := Vector2(lane_x(int(s.lane)), inky_y())
				var ice := String(s.kind) in ICE_KINDS
				var hot := String(s.kind) in FIRE_KINDS
				if int(s.lane) != lane:
					mark(land + Vector2(0, 24), "scorch" if hot else ("frost" if ice else "dent"), 38.0 if s.kind != "snowball" else 60.0)
				if s.kind == "potion":
					# The bottle smashes into a patch of fire.
					Music.sfx("potion_smash", rng.randf_range(0.95, 1.1))
					_burst(land, Color("#b06bff"), 12, 260.0, 7.0, 500.0)
					volley.append({"kind": "burn", "lanes": [int(s.lane)], "at": 0.0})
				elif hot:
					Music.sfx("fire_impact", rng.randf_range(0.9, 1.15), -6.0)
					_burst(land, FIRE, 12, 280.0, 8.0, -150.0)
				if int(s.lane) == lane:
					_hit(bool(s.red), ice)
				else:
					if s.aimed_at_me and s.moved:
						_success("dodge", Vector2(inky_x, inky_y() - 80.0))
						if s.red:
							_red_dodged()
					var col := Color("#ff4d4d") if s.red else (ICE if ice else (FIRE if hot else Color("#8a7f9a")))
					_burst(land, col, 10, 260.0, 7.0, 600.0, ice)
					if ice:
						Music.sfx("ice_shatter", rng.randf_range(1.1, 1.3), -8.0)
					shake = maxf(shake, 0.2 if s.red else 0.1)
				s.done = true
		"deflect":
			s.back_t = float(s.back_t) + delta
			if float(s.back_t) > 0.7:
				s.done = true
		"reflect":
			s.back_t = float(s.back_t) + delta
			if float(s.back_t) >= 0.45:
				var at := boss_pos() + Vector2(0, -120)
				if s.kind == "dragonball" and not dragon.is_empty():
					# Right back in the dragon's face: he flinches and stops for a moment.
					at = dragon_pos()
					dragon.flinch = 3.0
					Music.sfx("pet_hiss")
					hud.pop("FLINCH!", Color("#ffc93c"), at + Vector2(0, 80))
				var spear: bool = s.kind == "spear" or s.kind == "snowball" or s.kind == "dragonball"
				_burst(at, Color("#ffc93c"), 34 if spear else 22, 520.0 if spear else 380.0, 10.0 if spear else 8.0)
				if spear:
					hud.pop("STAGGERED!", Color("#ffc93c"), at + Vector2(0, 60))
					hitstop = 0.1
				if _taunt_cd <= 0.0 and rng.randf() < 0.4:
					speak("parried", 1.4)
					_taunt_cd = 3.5
				_damage(Bosses.PARRY_DAMAGE * (3 if spear else 1))
				Save.buzz("thud")
				s.done = true


func _update_zone(s: Dictionary) -> void:
	var warn := float(s.warn)
	if not s.fired and float(s.t) >= warn:
		s.fired = true
		match String(s.kind):
			"laser":
				Music.sfx("laser_fire")
				shake = maxf(shake, 0.35)
			"quake", "hail":
				Music.sfx("ice_shatter", 0.8 if s.kind == "quake" else 1.0)
				shake = maxf(shake, 0.45 if s.kind == "quake" else 0.3)
				for ln in s.lanes:
					_burst(Vector2(lane_x(int(ln)), inky_y() + 10.0), ICE, 14, 360.0, 9.0, 700.0, true)
			"wall":
				Music.sfx("fire_impact", 0.7)
				shake = maxf(shake, 0.4)
			"breath":
				Music.sfx("dragon_breath")
				shake = maxf(shake, 0.35)
			"meteor", "pillar":
				Music.sfx("fire_impact" if s.kind == "meteor" else "fire_pillar", 0.85)
				shake = maxf(shake, 0.45)
				for ln in s.lanes:
					_burst(Vector2(lane_x(int(ln)), inky_y() + 10.0), FIRE, 16, 380.0, 9.0, -250.0)
	if s.fired and not s.get("marked", false):
		s.marked = true
		var mk := "scorch" if String(s.kind) in FIRE_KINDS else ("crack" if s.kind == "quake" else ("frost" if s.kind == "hail" else "dent"))
		for ln in s.lanes:
			mark(Vector2(lane_x(int(ln)), inky_y() + 24.0), mk, 56.0)
	if s.fired:
		if lane in s.lanes and float(s.t) < warn + float(s.active) and not s.get("struck", false):
			# It hits once; burning ground and pillars stay on screen until they die down.
			s.struck = true
			_hit(true, String(s.kind) in ICE_KINDS)
			if not (String(s.kind) in ["meteor", "pillar", "burn", "breath"]):
				s.done = true
				return
		if float(s.t) >= warn + float(s.active):
			if s.was_in and not s.get("struck", false):
				_success("dodge", Vector2(inky_x, inky_y() - 80.0))
				_red_dodged()
			s.done = true


## How far a zone's strike has come: 0 = just started, 1 = striking now.
func zone_k(s: Dictionary) -> float:
	return clampf(float(s.t) / float(s.warn), 0.0, 1.0)


func _red_dodged() -> void:
	stats.red = int(stats.red) + 1
	_task_done("red")


func _frozen_says() -> void:
	if _frozen_pop <= 0.0:
		_frozen_pop = 0.5
		hud.pop("FROZEN!", Color("#9ff3ff"), Vector2(inky_x, inky_y() - 110.0))
		Music.sfx("ice_shatter", 1.6, -10.0)


## Hop one lane left (-1) or right (+1).
func dodge(dir: int) -> void:
	if state != State.PLAY:
		return
	if frozen > 0.0:
		_frozen_says()
		return
	var to := clampi(lane + dir, 0, lanes - 1)
	if to == lane:
		return
	lane = to
	invuln = maxf(invuln, 0.12)
	hop_t = 0.0
	hop_dir = dir
	Music.sfx("near_miss", 1.2, -6.0)
	Save.buzz("tap")


## Tap: parry the attack about to hit Inky's lane. Red ones can't be parried.
func parry() -> void:
	if state == State.TALK:
		continue_talk()
		return
	if state != State.PLAY or parry_cd > 0.0:
		return
	if frozen > 0.0:
		_frozen_says()
		return
	slash_t = 0.0
	slash_perfect = false
	# Pyra's sword dash: parry the swing as the ring closes.
	if not dash.is_empty() and dash.phase == "lock" and not dash.resolved and lane == int(dash.lane):
		var dl := float(boss.get("dash_lock", 0.55)) - float(dash.t)
		if dl <= GOOD and dl >= -0.06:
			_parry_dash(dl <= PERFECT + 0.03)
			return
	# The giant sword: it reaches every lane, so it's always the thing to parry.
	for sw in shots:
		if sw.get("sword", false) and sw.state == "swing" and not sw.resolved and float(sw.t) >= 0.0:
			var left := sword_arrive(sw, lane) - float(sw.t)
			if left <= GOOD and left >= -0.06:
				_parry_sword(sw, left <= PERFECT + 0.03)
				return
	var best: Dictionary = {}
	var best_left := INF
	for s in shots:
		if not s.get("zone", false) and s.state == "fly" and int(s.lane) == lane:
			var left := float(s.travel) - float(s.t)
			if left < best_left:
				best_left = left
				best = s
	var zone_here := false
	for s2 in shots:
		if s2.get("zone", false) and lane in s2.lanes:
			zone_here = true
	if (not best.is_empty() and best.red and best_left <= GOOD) or (best.is_empty() and zone_here):
		parry_cd = PARRY_COOLDOWN
		combo = 0
		hud.pop("CAN'T PARRY RED!", Color("#ff4d4d"), Vector2(inky_x, inky_y() - 110.0))
		Music.sfx("ink_empty", 0.8)
		return
	if best.is_empty() or best_left > GOOD:
		parry_cd = PARRY_COOLDOWN
		hud.pop("TOO EARLY" if not best.is_empty() else "MISS", Color("#b9a3d6"))
		combo = 0
		return
	var window := PERFECT_EASY if tutorial else PERFECT
	var at := Vector2(lane_x(lane), inky_y() - 60.0)
	var ice := String(best.kind) in ICE_KINDS
	if best_left <= window:
		best.state = "reflect"
		best.back_t = 0.0
		slowmo = 0.75 if best.kind == "spear" else 0.55
		_impact(at, Color("#ffc93c"), 0.1, 1.0)
		shake = 0.5
		slash_perfect = true
		_burst(at, Color("#ffc93c"), 26, 420.0, 8.0)
		Music.sfx("perfect_parry")
		Save.buzz("perfect")
		zoom_kick = maxf(zoom_kick, 0.6)
		_success("perfect", at)
	else:
		best.state = "deflect"
		best.back_t = 0.0
		best.dir = -1.0 if lane > lanes / 2 or (lane == lanes / 2 and rng.randf() < 0.5) else 1.0
		hitstop = 0.05
		_burst(at, ICE if ice else Color.WHITE, 14, 320.0, 6.0, 0.0, ice)
		Music.sfx("parry", rng.randf_range(0.95, 1.08))
		if ice:
			Music.sfx("ice_shatter", 1.4, -8.0)
		Save.buzz("parry")
		_success("parry", at)
	hud.parry_flash(best_left <= window)


func _success(kind: String, at: Vector2) -> void:
	combo += 1
	best_combo = maxi(best_combo, combo)
	stats[kind] = int(stats[kind]) + 1
	var gain: float = GAIN[kind] * (1.0 + minf(combo, 10) * 0.06)
	closer = minf(1.0, closer + gain)
	var words := {"dodge": "DODGE!", "parry": "PARRY!", "perfect": "PERFECT!"}
	var cols := {"dodge": Color("#7fd6ff"), "parry": Color("#ffffff"), "perfect": Color("#ffc93c")}
	hud.pop(words[kind], cols[kind], at)
	_task_done(kind)
	if closer >= 1.0 and state == State.PLAY and phase_t < 0.0 and (not tutorial or lesson().get("task", "") == "spar"):
		_start_crit()


func _hit(red := false, ice := false) -> void:
	if invuln > 0.0:
		return
	stats.hits = int(stats.hits) + 1
	combo = 0
	closer = maxf(0.0, closer - HIT_PUSHBACK)
	invuln = 1.0
	knock = 1.0
	kick = Vector2(0, 20)
	mark(Vector2(inky_x, inky_y() + 22.0), "ink", 46.0)
	shake = 0.8
	_impact(Vector2(inky_x, inky_y() - 20.0), Color("#ff3b4a"), 0.09, 0.8)
	_burst(Vector2(inky_x, inky_y() - 20.0), Color("#ff4d6d") if red else Color("#2f6fe4"), 18, 300.0, 7.0, 400.0)
	Music.sfx("hurt")
	Save.buzz("hit")
	hud.pop("OUCH!", Color("#ff4d6d"), Vector2(inky_x, inky_y() - 80.0))
	if tutorial:
		return
	if red and ice and float(boss.get("freeze", 0.0)) > 0.0:
		# Red ice freezes Inky solid for a moment.
		frozen = float(boss.freeze)
		Music.sfx("freeze")
		if _taunt_cd <= 0.0:
			speak("frozen", 1.6)
			_taunt_cd = 4.0
		_burst(Vector2(inky_x, inky_y() - 20.0), ICE, 16, 260.0, 8.0, 0.0, true)
	if _taunt_cd <= 0.0 and rng.randf() < 0.45:
		speak("hit", 1.5)
		_taunt_cd = 4.0
	if not admin:
		hearts -= 1
	if hearts <= 0:
		if revives_used < int(boss.get("revives", 0)) and not tutorial:
			_offer_revive()
		else:
			_end(false)


func _damage(amount: float) -> void:
	if stun_t > 0.0:
		amount *= 2.0
	boss_hp = maxf(0.0, boss_hp - amount)
	boss_pose = "hurt"
	pose_t = 0.45
	shake = maxf(shake, 0.4)
	hurt_flash = 1.0
	hud.pop("-%d" % int(round(amount)), Color("#ffe08a"), boss_pos() + Vector2(rng.randf_range(-90, 90), -50.0))
	Music.sfx("boss_hit", rng.randf_range(0.95, 1.05))
	if boss_hp <= 0.0:
		_end(true)
		return
	if boss.get("phase2", false) and phase == 1 and boss_hp <= boss_max * 0.5:
		_start_phase2()
	elif boss.get("ultimate", false) and not ult_done and boss_hp <= boss_max * 0.15:
		_start_ult()
	elif not _low_said and boss_hp <= boss_max * 0.2 and not tutorial:
		_low_said = true
		speak("low", 2.0)


## Half health: the boss roars, the storm rolls in and the attacks get meaner.
func _start_phase2() -> void:
	phase = 2
	dash = {}
	phase_t = 0.0
	shots = []
	volley = []
	windup = {}
	boss_pose = "raise"
	pose_t = PHASE_TIME
	shake = 1.0
	waves.append({"pos": boss_pos() + Vector2(0, 6), "t": 0.0})
	if not is_fire():
		_burst(boss_pos() + Vector2(0, -160), Color("#dff6ff"), 44, 760.0, 10.0, 0.0, true)
	Save.buzz("phase")
	zoom_kick = 1.0
	if boss.get("rage", false):
		# RAGE: the world turns red, the music races, and he stops holding back.
		rage = true
		shake = 1.3
		_gust_cd = 5.0
		_burst(boss_pos() + Vector2(0, -160), Color("#ff3b3b"), 40, 700.0, 10.0)
		if boss.get("dragon", false):
			# She summons Ignis, and the music turns into the dragon's theme.
			Music.play(String(boss.get("rage_music", boss.get("music", "boss"))), 0.6)
			hud.banner("IGNIS AWAKENS!", Color("#ff6a2a"))
			speak("dragon", 3.6)
			_summon_dragon()
		else:
			Music.sfx("rage_roar")
			Music.tempo(1.12)
			hud.banner("RAGE!", Color("#ff4d4d"))
			speak("rage", 3.0)
	elif is_fire():
		# INFERNO: the lair blazes, ash falls, she gets faster.
		_burst(boss_pos() + Vector2(0, -160), FIRE, 44, 760.0, 10.0, -200.0)
		Music.sfx("inferno")
		hud.banner("INFERNO!", FIRE)
		speak("phase", 2.6)
	else:
		Music.sfx("blizzard")
		hud.banner("BLIZZARD!", Color("#9ff3ff"))
		speak("phase", 2.4)


# ------------------------------------------------------------------ nightmare

## Out of hearts, but a revive is left: offer one (a rewarded ad) before the fight is lost.
func _offer_revive() -> void:
	state = State.REVIVE
	dash = {}
	shots = []
	volley = []
	windup = {}
	gust = {}
	pickups = []
	frozen = 0.0
	ult_t = -1.0
	slowmo = 0.0
	inky.die("boss")
	Music.duck(true)
	hud.offer_revive(int(boss.get("revives", 0)) - revives_used, int(boss.get("revives", 0)))


## The player's answer: watch the ad (and come back if it's watched), or give up.
func revive_choice(watch: bool) -> void:
	if state != State.REVIVE:
		return
	if not watch:
		Music.duck(false)
		_end(false)
		return
	Ads.show_rewarded("boss_revive", func(rewarded: bool) -> void:
		if state != State.REVIVE:
			return
		if rewarded:
			revive()
		else:
			Music.duck(false)
			_end(false))


## Back into the fight with full hearts - and the boss has something to say about it.
func revive() -> void:
	revives_used += 1
	hearts = max_hearts
	state = State.PLAY
	inky.run()
	invuln = 2.5
	frozen = 0.0
	attack_timer = 3.2
	combo = 0
	Music.duck(false)
	var at := Vector2(inky_x, inky_y() - 30.0)
	_burst(at, Color("#ffc93c"), 36, 420.0, 10.0)
	_burst(at, Color("#2f6fe4"), 20, 300.0, 8.0)
	Music.sfx("powerup")
	Save.buzz("phase")
	zoom_kick = 0.8
	hud.banner("BACK IN THE FIGHT!", Color("#ffc93c"))
	speak("revive", 2.8)
	_taunt_cd = 5.0
	later(3.0, func() -> void:
		if state == State.PLAY:
			inky_say(INKY_COMEBACKS[rng.randi_range(0, INKY_COMEBACKS.size() - 1)]))


## The sword dash begins: flames gather and her blade forms.
func _start_dash() -> void:
	dash = {"phase": "summon", "t": 0.0, "lane": lane, "x": boss_pos().x, "k": 0.0, "resolved": false, "knocked": false}
	boss_pose = "summon"
	pose_t = 99.0
	attack_timer = 99.0
	Music.sfx("sword_ignite")
	if _taunt_cd <= 0.0:
		speak("sword", 1.6)
		_taunt_cd = 3.5


func _dash_step(delta: float) -> void:
	var rush := float(boss.get("dash_rush", 0.8))
	var lock := float(boss.get("dash_lock", 0.55))
	dash.t = float(dash.t) + delta
	match String(dash.phase):
		"summon":
			if float(dash.t) >= DASH_SUMMON:
				dash.phase = "rush"
				dash.t = 0.0
				Music.sfx("witch_dash")
		"rush":
			# She follows Inky's lane as she comes.
			dash.lane = lane
			dash.x = move_toward(float(dash.x), lane_x(lane), 1500.0 * delta)
			var k := clampf(float(dash.t) / rush, 0.0, 1.0)
			dash.k = k * k * (3.0 - 2.0 * k)
			if float(dash.t) >= rush:
				dash.phase = "lock"
				dash.t = 0.0
				Music.sfx("tap", 0.6, -2.0)
		"lock":
			dash.x = move_toward(float(dash.x), lane_x(int(dash.lane)), 1500.0 * delta)
			if not dash.resolved and float(dash.t) >= lock + 0.06:
				# The swing.
				dash.resolved = true
				boss_pose = "strike"
				pose_t = 0.45
				Music.sfx("fire_slash", 0.75)
				_burst(Vector2(lane_x(int(dash.lane)), inky_y() - 40.0), FIRE, 20, 420.0, 9.0)
				if lane == int(dash.lane):
					_hit(false, false)
				else:
					_success("dodge", Vector2(inky_x, inky_y() - 80.0))
				dash.phase = "recover"
				dash.t = 0.0
		"recover":
			var r := clampf(float(dash.t) / DASH_RECOVER, 0.0, 1.0)
			dash.k = minf(float(dash.k), 1.0 - r * r * (3.0 - 2.0 * r))
			if float(dash.t) >= DASH_RECOVER:
				dash = {}
				boss_pose = "idle"
				pose_t = 0.0
				attack_timer = 1.1


## Parrying the swing: a block, or (PERFECT) knocking her right back down the path.
func _parry_dash(perfect: bool) -> void:
	dash.resolved = true
	dash.phase = "recover"
	dash.t = 0.0
	slash_t = 0.0
	slash_perfect = perfect
	var at := Vector2(lane_x(lane), inky_y() - 70.0)
	if perfect:
		dash.knocked = true
		stats.sword = int(stats.sword) + 1
		slowmo = 0.8
		_impact(at, Color("#ffc93c"), 0.14, 1.4)
		shake = 0.9
		zoom_kick = 1.0
		_burst(at, Color("#ffc93c"), 40, 520.0, 10.0)
		_burst(at, FIRE, 24, 420.0, 9.0)
		Music.sfx("sword_clang")
		Music.sfx("perfect_parry")
		Save.buzz("heavy")
		inky_say(INKY_QUIPS[rng.randi_range(0, INKY_QUIPS.size() - 1)])
		_success("perfect", at)
		hud.pop("STAGGERED!", Color("#ffc93c"), boss_pos() + Vector2(0, -60))
		speak("sword_back", 2.2)
		_taunt_cd = 4.0
		_damage(DASH_DAMAGE)
	else:
		hitstop = 0.06
		shake = 0.45
		_burst(at, FIRE, 22, 380.0, 8.0)
		Music.sfx("sword_clang", 1.25, -2.0)
		Save.buzz("parry")
		hud.pop("BLOCKED!", FIRE, at + Vector2(0, -50))
		_success("parry", at)
	hud.parry_flash(perfect)


## The Clockwork Slash: a giant clock appears and its sword-hand ticks lane to lane (one
## tick every clock_tick seconds; the lane it lands on is struck - stay out of it), then
## it strikes MIDNIGHT: a sweep across the whole screen that has to be parried. In rage two
## hands tick towards each other from opposite sides.
func _clock() -> Dictionary:
	var seq := range(lanes)
	var right := rng.randf() < 0.5
	if right:
		seq.reverse()
	var hands := [{"seq": seq, "i": -1, "ang": -PI * 0.5, "from": -PI * 0.5, "tt": 1.0}]
	if rage:
		var other := seq.duplicate()
		other.reverse()
		hands.append({"seq": other, "i": -1, "ang": -PI * 0.5, "from": -PI * 0.5, "tt": 1.0})
	return {"kind": "clock", "clock": true, "zone": false, "red": true, "state": "tick", "t": 0.0, "lane": lane,
		"hands": hands, "tick": float(boss.get("clock_tick", 0.55)), "next": 0.9, "dir": -1.0 if right else 1.0,
		"done": false, "appear": 0.0}


## The clock's centre, high over Inky.
func clock_center() -> Vector2:
	return Vector2(size().x * 0.5, inky_y() - CLOCK_RISE)


## The angle (from the clock's centre) pointing at a lane on Inky's row.
func clock_angle(ln: int) -> float:
	return (Vector2(lane_x(ln), inky_y() - 20.0) - clock_center()).angle()


## The lanes the clock's hands land on next, and how long until they do.
func clock_next(c: Dictionary) -> Array:
	var out := []
	for h in c.hands:
		var i := int(h.i) + 1
		if i < (h.seq as Array).size():
			out.append(int(h.seq[i]))
	return out


func _update_clock(c: Dictionary, delta: float) -> void:
	c.appear = minf(1.0, float(c.appear) + delta * 2.5)
	for h in c.hands:
		h.tt = float(h.tt) + delta
		var k := clampf(float(h.tt) / 0.09, 0.0, 1.0)
		var target: float = clock_angle(int(h.seq[int(h.i)])) if int(h.i) >= 0 else -PI * 0.5
		h.ang = lerp_angle(float(h.from), target, 1.0 - pow(1.0 - k, 3.0))
	if c.state != "tick":
		return
	c.next = float(c.next) - delta
	if float(c.next) > 0.0:
		return
	c.next = float(c.tick)
	var landed := []
	var finished := true
	for h in c.hands:
		var i := int(h.i) + 1
		if i >= (h.seq as Array).size():
			continue
		finished = false
		h.from = float(h.ang)
		h.i = i
		h.tt = 0.0
		landed.append(int(h.seq[i]))
	if finished:
		# MIDNIGHT: the hand sweeps the whole screen - parry it.
		c.state = "done"
		c.done = true
		Music.sfx("midnight_bell")
		hud.banner("MIDNIGHT!", Color("#ffc93c"))
		speak("midnight", 1.6)
		_taunt_cd = 3.0
		shake = maxf(shake, 0.6)
		var sw := _sword(float(c.dir), 0.0)
		sw.warn = 0.75
		shots.append(sw)
		return
	Music.sfx("clock_tick", rng.randf_range(0.95, 1.05))
	shake = maxf(shake, 0.25)
	for ln in landed:
		_burst(Vector2(lane_x(int(ln)), inky_y() - 30.0), FIRE, 16, 380.0, 9.0, -150.0)
	if lane in landed:
		_hit(true, false)


## Ignis flies in.
func _summon_dragon() -> void:
	dragon = {"t": 0.0, "state": "enter", "timer": 2.5, "flinch": 0.0}
	Music.sfx("fireball", 0.6)
	later(1.0, func() -> void: Music.sfx("pet_growl"))
	later(1.4, func() -> void:
		shake = maxf(shake, 0.8)
		zoom_kick = 0.8)


## Where the dragon hovers (to the side, above the path), flying in from off screen.
func dragon_pos() -> Vector2:
	var s := size()
	var home := Vector2(s.x * 0.74, s.y * 0.3) + Vector2(sin(clock * 0.8) * 30.0, sin(clock * 1.9) * 16.0)
	if dragon.is_empty():
		return home
	var k := clampf(float(dragon.t) / DRAGON_ENTER, 0.0, 1.0)
	var from := Vector2(s.x * 0.5, s.y * 0.2)
	return from.lerp(home, 1.0 - pow(1.0 - k, 3.0))


func dragon_mouth() -> Vector2:
	return dragon_pos() + Vector2(0.0, 0.2) * dragon_size()


## How wide the dragon is drawn.
func dragon_size() -> float:
	return size().x * 0.24


func _dragon_step(delta: float) -> void:
	dragon.t = float(dragon.t) + delta
	dragon.flinch = maxf(0.0, float(dragon.flinch) - delta)
	if dragon.state == "enter":
		if float(dragon.t) >= DRAGON_ENTER:
			dragon.state = "idle"
		return
	if float(dragon.flinch) > 0.0 or stun_t > 0.0 or ult_t >= 0.0:
		return
	dragon.timer = float(dragon.timer) - delta
	if float(dragon.timer) > 0.0:
		return
	dragon.timer = rng.randf_range(DRAGON_REST[0], DRAGON_REST[1])
	if rng.randf() < 0.55:
		# Fire breath down a lane (usually Inky's).
		var target := lane if rng.randf() < 0.75 else rng.randi_range(0, lanes - 1)
		shots.append(_zone("breath", [target]))
		Music.sfx("pet_growl", 1.15, -2.0)
	else:
		# A volley of big fireballs across the lanes.
		var picks := _lanes_with_me(3)
		for i in picks.size():
			volley.append({"kind": "dragonball", "red": i == 1 and rng.randf() < 0.35, "lane": picks[i], "at": i * 0.4})
	if _taunt_cd <= 0.0 and rng.randf() < 0.25:
		speak("pet", 1.6)
		_taunt_cd = 5.0


## Is a ground or sky attack already coming?
func _zone_busy() -> bool:
	for sh in shots:
		if sh.get("zone", false) and not sh.done:
			return true
	for v in volley:
		if String(v.kind) in ZONES:
			return true
	return false


## A giant ice sword sweeping across all the lanes (dir 1 = left to right), starting
## `delay` seconds from now.
func _sword(dir: float, delay: float) -> Dictionary:
	return {"kind": "sword", "sword": true, "zone": false, "red": false, "dir": dir, "t": -delay, "lane": lane, "fire": is_fire(),
		"warn": float(boss.get("sword_warn", SWORD_WARN)), "sweep": SWORD_SWEEP, "state": "swing", "back_t": 0.0,
		"resolved": false, "done": false, "from": Vector2.ZERO, "spin": rng.randf() * TAU}


## The sword's start and end x (it sweeps from off one side of the screen to the other).
func sword_ends(sw: Dictionary) -> Vector2:
	var a := -90.0
	var b := size().x + 90.0
	return Vector2(a, b) if float(sw.dir) > 0.0 else Vector2(b, a)


## The blade's x right now.
func sword_x(sw: Dictionary) -> float:
	var e := sword_ends(sw)
	return lerpf(e.x, e.y, clampf((float(sw.t) - float(sw.warn)) / float(sw.sweep), 0.0, 1.0))


## When (on the sword's own clock) the blade reaches a lane.
func sword_arrive(sw: Dictionary, ln: int) -> float:
	var e := sword_ends(sw)
	return float(sw.warn) + float(sw.sweep) * (lane_x(ln) - e.x) / (e.y - e.x)


func _update_sword(sw: Dictionary, delta: float) -> void:
	match String(sw.state):
		"swing":
			if float(sw.t) < 0.0:
				return
			if float(sw.t) - delta < float(sw.warn) and float(sw.t) >= float(sw.warn):
				Music.sfx("sword_slash")
				shake = maxf(shake, 0.3)
			if not sw.resolved and float(sw.t) >= sword_arrive(sw, lane) + 0.06:
				sw.resolved = true
				_hit(false, true)
			if float(sw.t) >= float(sw.warn) + float(sw.sweep) + 0.25:
				sw.done = true
		"reflect":
			sw.back_t = float(sw.back_t) + delta
			if float(sw.back_t) >= 0.6:
				var at := boss_pos() + Vector2(0, -140)
				_burst(at, Color("#ffc93c"), 46, 620.0, 11.0)
				_burst(at, ICE, 30, 520.0, 10.0, 300.0, true)
				Music.sfx("ice_shatter", 0.6)
				hud.pop("STAGGERED!", Color("#ffc93c"), at + Vector2(0, 60))
				hitstop = 0.12
				shake = 1.0
				zoom_kick = 1.0
				speak("sword_back", 2.2)
				_taunt_cd = 4.0
				attack_timer = maxf(attack_timer, 1.6)
				_damage(SWORD_DAMAGE)
				sw.done = true
		"blocked":
			sw.back_t = float(sw.back_t) + delta
			if float(sw.back_t) > 0.4:
				sw.done = true


## Parrying the sword: a block, or (PERFECT) knocking it all the way back into him.
func _parry_sword(sw: Dictionary, perfect: bool) -> void:
	sw.resolved = true
	slash_t = 0.0
	slash_perfect = perfect
	var at := Vector2(lane_x(lane), inky_y() - 60.0)
	if perfect:
		sw.state = "reflect"
		sw.back_t = 0.0
		sw.from = at
		stats.sword = int(stats.sword) + 1
		slowmo = 0.9
		_impact(at, Color("#ffc93c"), 0.14, 1.4)
		shake = 0.8
		zoom_kick = 1.0
		_burst(at, Color("#ffc93c"), 40, 520.0, 10.0)
		Music.sfx("sword_clang")
		Music.sfx("perfect_parry")
		Save.buzz("heavy")
		inky_say(INKY_QUIPS[rng.randi_range(0, INKY_QUIPS.size() - 1)])
		_success("perfect", at)
	else:
		sw.state = "blocked"
		sw.back_t = 0.0
		hitstop = 0.06
		shake = 0.45
		_burst(at, ICE, 24, 420.0, 9.0, 300.0, true)
		Music.sfx("sword_clang", 1.25, -2.0)
		Save.buzz("parry")
		hud.pop("BLOCKED!", Color("#bfefff"), at + Vector2(0, -50))
		_success("parry", at)
	hud.parry_flash(perfect)


## Inky shouts something (a speech bubble over him).
func inky_say(text: String, secs := 1.8) -> void:
	inky_line = text
	inky_line_t = secs


## Rage: every few seconds a gust (shown by an arrow first) shoves Inky one lane.
func _gust_step(delta: float) -> void:
	if gust.is_empty():
		_gust_cd -= delta
		if _gust_cd <= 0.0:
			var dir := -1 if lane >= lanes - 1 else (1 if lane <= 0 else (1 if rng.randf() < 0.5 else -1))
			gust = {"dir": dir, "t": GUST_WARN}
			Music.sfx("gust", 1.0, -3.0)
		return
	gust.t = float(gust.t) - delta
	if float(gust.t) <= 0.0:
		if frozen <= 0.0:
			var to := clampi(lane + int(gust.dir), 0, lanes - 1)
			if to != lane:
				lane = to
				hud.pop("WHOOSH!", Color("#dff6ff"), Vector2(inky_x, inky_y() - 110.0))
		gust = {}
		_gust_cd = rng.randf_range(6.0, 9.0)


## 15% health: ABSOLUTE ZERO. Everything freezes but one warm lane - get there.
func _start_ult() -> void:
	ult_done = true
	ult_t = 0.0
	shots = []
	volley = []
	windup = {}
	gust = {}
	var choices := _all_but(lane)
	safe_lane = int(choices[rng.randi_range(0, choices.size() - 1)])
	boss_pose = "raise"
	pose_t = ULT_TIME
	shake = 0.8
	zoom_kick = 1.0
	Music.sfx("absolute_zero")
	hud.banner("ABSOLUTE ZERO", Color("#bfefff"))
	speak("absolute", 3.0)
	_taunt_cd = 6.0


func _ult_step(delta: float) -> void:
	ult_t += delta
	boss_pose = "raise"
	pose_t = 0.2
	shake = maxf(shake, 0.15 * ult_t / ULT_TIME)
	if ult_t < ULT_TIME:
		return
	ult_t = -1.0
	shake = 1.4
	zoom_kick = 1.0
	Music.sfx("ice_shatter", 0.55)
	Save.buzz("finale_break")
	for ln in lanes:
		if ln != safe_lane:
			_burst(Vector2(lane_x(ln), inky_y() - 20.0), ICE, 16, 480.0, 11.0, 600.0, true)
	if lane != safe_lane:
		invuln = 0.0
		_hit(true, true)
	else:
		hud.pop("SURVIVED!", Color("#ffd86b"), Vector2(inky_x, inky_y() - 120.0))
		_success("dodge", Vector2(inky_x, inky_y() - 80.0))
	if state == State.PLAY:
		# Spent: he's stunned for a while and takes double damage.
		stun_t = STUN_TIME
		attack_timer = STUN_TIME + 0.4
		hud.banner("STUNNED!", Color("#ffd86b"))
		later(0.6, func() -> void: speak("stunned", 2.4))


## Ink hearts float down a lane now and then (Nightmare): catch one to heal.
func _update_pickups(delta: float) -> void:
	var every := float(boss.get("heart_drop", 0.0))
	if every > 0.0:
		_heart_cd -= delta
		if _heart_cd <= 0.0:
			_heart_cd = every
			if hearts < max_hearts:
				pickups.append({"lane": rng.randi_range(0, lanes - 1), "t": 0.0, "travel": 2.8, "done": false})
	for pk in pickups:
		pk.t = float(pk.t) + delta
		if float(pk.t) >= float(pk.travel):
			pk.done = true
			if int(pk.lane) == lane and hearts < max_hearts:
				hearts += 1
				hud.pop("+1 HEART", Color("#ff7aa2"), Vector2(inky_x, inky_y() - 120.0))
				_burst(Vector2(inky_x, inky_y() - 30.0), Color("#ff7aa2"), 20, 300.0, 8.0)
				Music.sfx("heart_pickup")
	pickups = pickups.filter(func(pk: Dictionary) -> bool: return not pk.done)


## Where a floating heart is: drifting from the far end of its lane down to Inky's row.
func pickup_pos(pk: Dictionary) -> Vector2:
	var k := clampf(float(pk.t) / float(pk.travel), 0.0, 1.0)
	var bp := boss_pos()
	var x := lane_x(int(pk.lane))
	var a := Vector2(bp.x + (x - size().x * 0.5) * 0.35, bp.y + 20.0)
	var b := Vector2(x, inky_y() - 40.0)
	return a.lerp(b, pow(k, 1.5)) + Vector2(0, sin(float(pk.t) * 6.0) * 8.0)


func _start_crit() -> void:
	state = State.CRIT
	dash = {}
	crit_t = 0.0
	shots = []
	volley = []
	windup = {}
	frozen = 0.0
	Music.sfx("powerup", 1.2)


func _crit_lift() -> float:
	var k := clampf(crit_t / 0.55, 0.0, 1.0)
	return (inky_y() - boss_pos().y - 60.0) * sin(k * PI * 0.5) if crit_t < 0.9 else 0.0


func _crit_step(real_delta: float) -> void:
	var before := crit_t
	crit_t += real_delta
	if before < 0.55 and crit_t >= 0.55:
		slowmo = 0.5
		_impact(boss_pos() + Vector2(0, -100), Color("#ff7a3d"), 0.14, 1.6)
		shake = 1.2
		_burst(boss_pos() + Vector2(0, -100), Color("#ff7a3d"), 40, 600.0, 10.0)
		_burst(boss_pos() + Vector2(0, -100), Color.WHITE, 20, 420.0, 7.0)
		Music.sfx("critical")
		Save.buzz("heavy")
		zoom_kick = 1.0
		Music.voice("ann_critical")
		hud.pop("CRITICAL!", Color("#ff7a3d"), boss_pos() + Vector2(0, 40))
		_damage(Bosses.CRIT_DAMAGE)
	if crit_t >= 1.2 and state == State.CRIT:
		closer = 0.25
		combo = 0
		state = State.PLAY
		attack_timer = 1.4


func _end(won: bool) -> void:
	if state == State.WON or state == State.LOST or state == State.FINALE:
		return
	if persist:
		Engage.event("boss_end", {"boss": boss_id, "mode": mode, "won": int(won)})
		if won:
			Engage.great_moment()
	if won and not tutorial:
		_start_finale()
		return
	_finish(won)


## The finishing blow begins (see FINALE_TIME).
func _start_finale() -> void:
	shots = []
	dragon = {}
	dash = {}
	volley = []
	windup = {}
	pickups = []
	gust = {}
	frozen = 0.0
	phase_t = -1.0
	ult_t = -1.0
	slowmo = 0.0
	taunt_t = 0.0
	inky_line_t = 0.0
	state = State.FINALE
	finale_t = 0.0
	boss_pose = "hurt"
	pose_t = 99.0
	fin_from = Vector2(inky_x, inky_y())
	fin_to = Vector2(size().x * 0.84, size().y * 0.36)
	var lines: Dictionary = boss.get("finisher", {})
	fin_line = String(lines.get(mode, lines.get("", "It's over.")))
	Music.stop(0.3)
	Music.sfx("critical")
	Save.buzz("finale_build")
	hitstop = 0.0


## Where the boss stands for the final blow (big, in the middle - like a painting), and how big.
func finale_boss_pos() -> Vector2:
	return Vector2(size().x * 0.4, size().y * 0.64)


func finale_boss_scale() -> float:
	return 0.6 * float(boss.get("scale", 1.0))


## How dark the final blow's world is (0 = normal colour, 1 = black with silhouettes).
func finale_dark() -> float:
	if state != State.FINALE:
		return 0.0
	if finale_t < FIN_DARK:
		return 0.0
	if finale_t < FIN_LIGHT:
		return 1.0
	return 1.0 - clampf((finale_t - FIN_LIGHT) / (FINALE_TIME - FIN_LIGHT), 0.0, 1.0)


## Where Inky is during the final blow: crouched, dashing through, then landed past him.
func finale_inky_pos() -> Vector2:
	if finale_t < FIN_DASH:
		var crouch := clampf((finale_t - FIN_DARK) / 0.4, 0.0, 1.0)
		return fin_from + Vector2(0, 10.0 * crouch)
	if finale_t < FIN_CUT:
		var k := (finale_t - FIN_DASH) / (FIN_CUT - FIN_DASH)
		return fin_from.lerp(fin_to, 1.0 - pow(1.0 - k, 3.0))
	return fin_to + Vector2(0, sin(finale_t * 2.0) * 4.0)


func _finale_step(dt: float) -> void:
	var before := finale_t
	# Time stands still for a beat on the cut.
	finale_t += dt * (0.25 if finale_t >= FIN_CUT and finale_t < FIN_CUT + 0.12 else 1.0)
	var at := finale_boss_pos() + Vector2(0, -260)
	if before < FIN_DASH and finale_t >= FIN_DASH:
		Music.sfx("sword_slash", 1.1)
	if before < FIN_CUT and finale_t >= FIN_CUT:
		Music.sfx("sword_clang", 0.8)
		Music.sfx("perfect_parry", 0.9)
		shake = 1.2
		zoom_kick = 1.0
		Save.buzz("finale_cut")
	if before < FIN_SAY and finale_t >= FIN_SAY:
		inky_say(fin_line, FIN_BOSS - FIN_SAY)
	if before < FIN_BOSS and finale_t >= FIN_BOSS:
		speak("lost", FIN_BREAK - FIN_BOSS + 0.4)
	if before < FIN_BREAK and finale_t >= FIN_BREAK:
		_burst(at, Color.WHITE, 60, 900.0, 12.0, 500.0, true)
		_burst(at, Color.WHITE, 30, 500.0, 9.0)
		Music.sfx("ice_shatter" if is_ice() else "boss_hit", 0.6)
		shake = 1.4
		zoom_kick = 1.0
		Save.buzz("finale_break")
	if finale_t >= FINALE_TIME:
		inky.modulate = Color.WHITE
		inky.scale = Vector2(1.35, 1.35)
		_finish(true)


func _finish(won: bool) -> void:
	shots = []
	volley = []
	windup = {}
	frozen = 0.0
	phase_t = -1.0
	if tutorial and won:
		said = Bosses.LESSON_WIN
		Music.voice("monk_win")
	state = State.WON if won else State.LOST
	if won:
		inky.victory()
		if not tutorial:
			# He's gone (the final blow shattered him); the announcer calls it.
			defeat_t = 99.0
			taunt_t = 0.0
			later(0.3, func() -> void: Music.voice("ann_victory"))
	else:
		inky.die("boss")
		Music.voice("ann_defeat")
		later(1.1, func() -> void: speak("won", 2.5))
	Music.jingle("win" if won else "lose")
	var first := false
	if won and persist:
		var key := Bosses.done_key(boss_id, mode)
		var done: Dictionary = Save.goals.get("duels", {})
		first = not done.get(key, false)
		done[key] = true
		Save.goals["duels"] = done
		if first:
			Save.add_bonus(int(boss.get("reward", 0)))
			# Nightmare beaten for the first time: its blade is yours (and in your hand).
			if mode == "nightmare" and Shop.brush_for_boss(boss_id) != "":
				earned_brush = Shop.brush_for_boss(boss_id)
				Save.equip(earned_brush)
		Save.write()
	hud.show_result(won, first)
	finished.emit(won)


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A:
				dodge(-1)
			KEY_RIGHT, KEY_D:
				dodge(1)
			KEY_SPACE, KEY_W, KEY_UP:
				parry()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = true
			_swiped = false
			_press = event.position
		elif _pressed:
			_pressed = false
			if not _swiped:
				parry()
	elif event is InputEventMouseMotion and _pressed and not _swiped:
		var dx: float = event.position.x - _press.x
		if absf(dx) > 55.0:
			_swiped = true
			dodge(1 if dx > 0.0 else -1)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			# A call, a notification, the home button: the fight waits for you. (Not in
			# tests and screenshots, which turn persist off and drive the duel themselves.)
			if persist and state != State.REVIVE and not Ads.busy():
				set_paused(true)
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if state == State.WON or state == State.LOST:
				Session.open_boss()
			else:
				set_paused(not paused)
		NOTIFICATION_EXIT_TREE:
			Music.tempo(1.0)
			Music.duck(false)


## Opens or closes the pause menu (nothing to pause once the fight is over).
func set_paused(on: bool) -> void:
	if on == paused or (on and (state == State.WON or state == State.LOST)):
		return
	paused = on
	_pressed = false
	Music.duck(on)
	if on:
		Music.stop_voice(-1)
	if hud != null:
		hud.show_pause(on)


## The arena: sky, the long island scrolling past, lanes, the boss and every attack.
class DuelView:
	extends Node2D

	var duel

	func _pal() -> Dictionary:
		var col: Color = duel.boss.get("color", Color("#6b4fd8"))
		if duel.is_ice():
			var st: float = duel.storm
			return {"sky": Color("#1b3566").lerp(Color("#0d1630"), clampf((st - 0.3) / 0.7, 0.0, 1.0)),
				"glow": Color(0.55, 0.85, 1.0, 0.45 - 0.25 * st), "ground": Color("#e6f6ff").lerp(Color("#c4e6fb"), st),
				"cliff": Color("#6fa8d8"), "edge": Color("#1b2b5e"), "tuft": Color("#ffffff"), "shade": Color("#a9d4f2"),
				"accent": Color("#8fe6ff"), "stripe": Color(0.35, 0.6, 0.9)}
		return {"sky": Color("#2a2350").lerp(col, 0.25), "glow": Color(col.lightened(0.3), 0.5), "ground": Color("#5fbf5a"),
			"cliff": Color("#8a6a4a"), "edge": Color("#3b2f63"), "tuft": Color("#3f9a45"), "shade": Color("#3f9a45"),
			"accent": Color("#ff9db0"), "stripe": Color(1, 1, 1)}

	func _draw() -> void:
		var s: Vector2 = duel.size()
		var t: float = duel.clock
		var off: Vector2 = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * duel.shake * duel.shake * 18.0
		draw_set_transform(off, 0.0, Vector2.ONE)
		var pal := _pal()
		var ice: bool = duel.is_ice()
		var bg: Texture2D = duel.arena_texture()
		if bg != null:
			_draw_painted(bg, s, t, ice)
		else:
			draw_rect(Rect2(Vector2(-40, -40), s + Vector2(80, 80)), pal.sky)
			UiKit.draw_glow(self, Vector2(s.x * 0.5, s.y * 0.15), s.x * 1.2, pal.glow)
			var horizon := s.y * 0.12
			if ice:
				_draw_aurora(s, t)
				_draw_peaks(s, horizon)
			else:
				# Sun rays fanning down from above, and slow clouds.
				for i in 7:
					var a := -0.9 + i * 0.3 + sin(t * 0.25 + i) * 0.04
					var o := Vector2(s.x * 0.5, -60.0)
					var d := Vector2(sin(a), cos(a))
					draw_colored_polygon(PackedVector2Array([o, o + d.rotated(-0.05) * s.y * 0.5, o + d.rotated(0.05) * s.y * 0.5]),
						Color(1.0, 0.92, 0.7, 0.05 + 0.03 * sin(t * 0.8 + i)))
				for i in 6:
					var cx := fposmod(i * 170.0 + t * 12.0, s.x + 200.0) - 100.0
					var cy := 80.0 + (i % 3) * 60.0
					for k in 3:
						draw_circle(Vector2(cx + k * 34.0, cy + (k % 2) * 8.0), 30.0 - (k % 2) * 6.0, Color(1, 1, 1, 0.12))
			# The island: a long strip narrowing into the distance, with a cliff edge.
			var top_w := s.x * 0.5
			var bot_w := s.x * 0.96
			var island := PackedVector2Array([Vector2(s.x * 0.5 - top_w * 0.5, horizon), Vector2(s.x * 0.5 + top_w * 0.5, horizon),
				Vector2(s.x * 0.5 + bot_w * 0.5, s.y + 40.0), Vector2(s.x * 0.5 - bot_w * 0.5, s.y + 40.0)])
			for side in [-1.0, 1.0]:
				var cliff := PackedVector2Array([island[0 if side < 0 else 1], island[3 if side < 0 else 2],
					island[3 if side < 0 else 2] + Vector2(side * 26.0, 0.0), island[0 if side < 0 else 1] + Vector2(side * 10.0, 26.0)])
				draw_colored_polygon(cliff, pal.cliff)
			draw_colored_polygon(island, pal.ground)
			draw_polyline(PackedVector2Array([island[0], island[3]]), pal.edge, 6.0, true)
			draw_polyline(PackedVector2Array([island[1], island[2]]), pal.edge, 6.0, true)
			var scroll: float = duel.run_scroll
			var stripe: Color = pal.stripe
			for k in 18:
				var u := fposmod(k / 18.0 + scroll / 4000.0, 1.0)
				var y := lerpf(horizon, s.y + 40.0, u * u)
				var w := lerpf(top_w, bot_w, u * u)
				draw_line(Vector2(s.x * 0.5 - w * 0.5 + 6, y), Vector2(s.x * 0.5 + w * 0.5 - 6, y), Color(stripe, 0.08 + 0.08 * u), 2.0 + 4.0 * u)
			# Tufts (grass, or snow mounds and ice crystals) rushing past along the edges.
			for k in 10:
				var u3 := fposmod(k / 10.0 + scroll / 2600.0 + 0.37 * k, 1.0)
				var y3 := lerpf(horizon, s.y + 40.0, u3 * u3)
				var w3 := lerpf(top_w, bot_w, u3 * u3)
				var sx: float = -1.0 if k % 2 == 0 else 1.0
				var p3 := Vector2(s.x * 0.5 + sx * (w3 * 0.5 - 30.0 * (0.4 + u3)), y3)
				var r3 := 4.0 + 10.0 * u3
				if ice:
					draw_circle(p3 + Vector2(0, r3 * 0.25), r3 * 1.1, pal.shade)
					draw_circle(p3, r3, pal.tuft)
					if k % 3 == 0:
						_crystal(p3 + Vector2(sx * r3 * 0.4, -r3 * 0.9), Vector2.UP, r3 * 2.2, r3 * 0.8, Color("#bff3ff"), Color("#5fb8e8"))
				else:
					draw_circle(p3, r3, pal.tuft)
					if k % 3 == 0:
						draw_circle(p3 + Vector2(0, -r3 * 0.8), r3 * 0.45, pal.accent)
			for li in [0.5, 1.5]:
				var lx: float = lerpf(duel.lane_x(0), duel.lane_x(1), li) if li < 1.0 else lerpf(duel.lane_x(1), duel.lane_x(2), li - 1.0)
				for k in 14:
					var u2 := fposmod(k / 14.0 + scroll / 1800.0, 1.0)
					var y2 := lerpf(horizon, s.y, u2 * u2)
					var x2 := lerpf(s.x * 0.5 + (lx - s.x * 0.5) * 0.5, lx, u2 * u2)
					draw_line(Vector2(x2, y2), Vector2(x2, y2 + 10.0 + 26.0 * u2), Color(stripe, 0.35), 3.0 + 3.0 * u2)
			# Haze where the island meets the sky (far things fade into the air).
			for i in 8:
				var hy := horizon - 10.0 + i * 16.0
				draw_rect(Rect2(Vector2(-40, hy), Vector2(s.x + 80, 16.0)), Color(pal.sky.lightened(0.25), 0.32 * (1.0 - i / 8.0)))
		if ice:
			_draw_snow(s, t, 30 + int(70.0 * duel.storm), 1.0)
		elif duel.is_fire():
			_draw_embers(s, t)
		else:
			_draw_petals(s, t)
			draw_set_transform(off, 0.0, Vector2.ONE)
		if duel.state == duel.State.CRIT:
			_draw_speed_lines(s, t)
		if duel.rage:
			# RAGE: the whole world runs red.
			var beat := 0.5 + 0.5 * sin(t * 5.0)
			draw_rect(Rect2(Vector2(-40, -40), s + Vector2(80, 80)), Color(0.75, 0.02, 0.06, 0.24 + 0.08 * beat))
			UiKit.draw_glow(self, Vector2(s.x * 0.5, s.y * 0.12), s.x * 0.9, Color(1.0, 0.15, 0.1, 0.25 + 0.15 * beat))
		if duel.ult_t >= 0.0:
			_draw_ult(s, t, off)
		for pk in duel.pickups:
			_draw_heart_pickup(duel.pickup_pos(pk), t)
		_draw_marks(t)
		# Shockwaves on the ground.
		for w2 in duel.waves:
			var wk: float = w2.t / 0.6
			draw_set_transform(off + (w2.pos as Vector2), 0.0, Vector2(1.0, 0.32))
			draw_arc(Vector2.ZERO, 40.0 + 520.0 * wk, 0.0, TAU, 48, Color(0.85, 0.97, 1.0, 0.9 * (1.0 - wk)), 14.0 * (1.0 - wk) + 2.0, true)
			draw_set_transform(off, 0.0, Vector2.ONE)
		# Red lane attacks on the ground (lasers, quake cracks, hail shadows) - behind the boss.
		for sh in duel.shots:
			match String(sh.kind):
				"laser":
					_draw_laser(sh, s)
				"quake":
					_draw_quake(sh, s, off)
				"hail":
					_draw_hail_ground(sh, s, off)
				"meteor":
					_draw_meteor_ground(sh, s, off)
				"pillar":
					_draw_pillar(sh, s, off)
				"burn":
					_draw_burn(sh, t)
				"wall":
					_draw_wall(sh, s)
				"breath":
					_draw_breath(sh, s, t)
		# Shadows growing on the ground where thrown attacks will land.
		for sh in duel.shots:
			if not sh.get("zone", false) and sh.state == "fly":
				var k := clampf(float(sh.t) / float(sh.travel), 0.0, 1.0)
				var c := Vector2(float(sh.x), duel.inky_y() + 26.0)
				draw_set_transform(off + c, 0.0, Vector2(1.0, 0.35))
				draw_circle(Vector2.ZERO, 14.0 + 26.0 * k, Color(0, 0, 0, 0.12 + 0.25 * k))
				draw_set_transform(off, 0.0, Vector2.ONE)
				# Light thrown on the ground by a glowing attack.
				var lk := String(sh.kind)
				if lk in duel.FIRE_KINDS or lk in ["shard", "knife", "spear", "orb"]:
					var lc := Color(1.0, 0.5, 0.15) if lk in duel.FIRE_KINDS else Color(0.5, 0.85, 1.0)
					draw_set_transform(off + c, 0.0, Vector2(1.0, 0.35))
					UiKit.draw_glow(self, Vector2.ZERO, 50.0 + 70.0 * k, Color(lc, 0.25 + 0.35 * k))
					draw_set_transform(off, 0.0, Vector2.ONE)
				var ring := Color("#ff4d4d") if sh.red else (Color("#b48cff") if sh.get("seek", false) and not sh.locked else Color(1, 1, 1))
				draw_arc(c, 40.0, 0.0, TAU, 32, Color(ring, 0.2 + 0.6 * k), 4.0, true)
		for sh in duel.shots:
			if sh.get("clock", false):
				_draw_clock(sh, s, t)
		_draw_boss(off, t)
		if not duel.dragon.is_empty():
			_draw_dragon(t)
		if not duel.windup.is_empty():
			var wk2 := clampf(float(duel.windup.t) / float(duel.windup.dur), 0.0, 1.0)
			var wc := Color(1.0, 0.25, 0.25) if duel.windup.red else Color(0.5, 0.85, 1.0)
			var sp: Vector2 = duel.staff_pos()
			UiKit.draw_glow(self, sp, 40.0 + 70.0 * wk2, Color(wc, 0.6 + 0.3 * wk2))
			draw_arc(sp, 60.0 - 40.0 * wk2, 0.0, TAU, 24, Color(wc, wk2), 4.0, true)
			if duel.windup.kind in ["sword", "double_sword"]:
				# The giant ice sword forming above him.
				var tip := sp + Vector2(0, -40.0 - 200.0 * wk2)
				UiKit.draw_glow(self, sp + Vector2(0, -120.0 * wk2), 160.0 * wk2, Color(0.6, 0.95, 1.0, 0.6))
				_blade(sp + (tip - sp) * 0.5, -PI * 0.5, 40.0 + 260.0 * wk2, 18.0 + 30.0 * wk2, 0.5 + 0.5 * wk2, false)
			elif duel.windup.kind == "spear":
				# Frost gathering into the spear.
				for i in 8:
					var a := t * 5.0 + i * TAU / 8.0
					var rr := 90.0 * (1.0 - wk2) + 12.0
					draw_circle(sp + Vector2(cos(a), sin(a)) * rr, 4.0 + 3.0 * wk2, Color(ICE_COL, 0.9))
			elif duel.boss_pose == "raise":
				# A frost vortex swirling over the raised staff.
				for i in 3:
					draw_arc(sp, 30.0 + i * 22.0 + 20.0 * wk2, t * (4.0 + i) + i, t * (4.0 + i) + i + PI * 1.2, 20,
						Color(wc, 0.7 - i * 0.18), 5.0 - i, true)
		# Falling icicles (in front of the boss).
		for sh in duel.shots:
			if sh.kind == "hail":
				_draw_hail_fall(sh)
			elif sh.kind == "meteor":
				_draw_meteor_fall(sh, t)
		# Thrown attacks.
		for sh in duel.shots:
			if sh.get("sword", false):
				_draw_sword(sh, s, t)
			elif not sh.get("zone", false) and not sh.get("clock", false):
				_draw_ball(sh)
		if not duel.dash.is_empty():
			_draw_dash(s, t)
		# Colour-blind help: a hazard mark on everything red.
		if Save.colorblind:
			for sh in duel.shots:
				if sh.get("zone", false):
					var zk: float = duel.zone_k(sh)
					for ln in sh.lanes:
						var lx: float = duel.lane_x(int(ln))
						for j in 3:
							var u := 0.35 + 0.3 * j
							var py: float = lerpf(duel.boss_pos().y + 40.0, duel.inky_y(), u)
							_hazard(Vector2(lx, py), 14.0 + 12.0 * u, 0.5 + 0.5 * zk)
				elif sh.red and sh.state == "fly" and not sh.get("sword", false):
					var bk := clampf(float(sh.t) / float(sh.travel), 0.0, 1.0)
					_hazard(duel.ball_pos(sh) + Vector2(0, -lerpf(14.0, 34.0, bk) - 22.0), 12.0 + 8.0 * bk, 1.0)
		# Inky's dodge afterimages and parry slash.
		for g in duel.ghosts:
			var a: float = g.life / 0.25
			draw_colored_polygon(Shapes.drop(Vector2(g.x, duel.inky_y() + 4.0), 24.0 * 1.35), Color(0.4, 0.6, 1.0, 0.25 * a))
		if duel.slash_t >= 0.0:
			var sk: float = duel.slash_t / 0.22
			var sc2 := Color("#ffc93c") if duel.slash_perfect else Color.WHITE
			var c2 := Vector2(duel.inky_x, duel.inky_y() - 40.0)
			draw_arc(c2, 70.0 + 30.0 * sk, PI * 1.1, PI * 1.9, 24, Color(sc2, 1.0 - sk), 12.0 * (1.0 - sk) + 2.0, true)
			draw_arc(c2, 58.0 + 30.0 * sk, PI * 1.2, PI * 1.8, 20, Color(sc2, 0.5 * (1.0 - sk)), 5.0, true)
		if duel.state == duel.State.FINALE:
			_draw_finale(s, t)
		# Sparks, splashes, ice chips and dust.
		for p in duel.parts:
			var a2: float = clampf(p.life / p.max, 0.0, 1.0)
			if p.get("shard", false):
				var d := Vector2.from_angle(float(p.rot) + p.life * 9.0)
				_crystal(p.pos, d, p.size * 2.0 * a2 + 2.0, p.size * 0.9 * a2 + 1.0, Color(p.col, a2), Color(0.37, 0.72, 0.91, a2))
			else:
				draw_circle(p.pos, p.size * a2, Color(p.col, (p.col as Color).a * a2))
		draw_set_transform_matrix(Transform2D.IDENTITY)

	const ICE_COL := Color("#bfefff")

	func _draw_boss(off: Vector2, t: float) -> void:
		var bp: Vector2 = duel.boss_pos()
		var tex: Texture2D = Bosses.texture(duel.boss_id, duel.boss_pose)
		if tex == null:
			return
		var alpha := 1.0
		var jitter := Vector2.ZERO
		if duel.state == duel.State.WON and not duel.tutorial:
			alpha = 1.0 - clampf(duel.defeat_t / 0.7, 0.0, 1.0)
		if duel.state == duel.State.FINALE and duel.finale_t >= duel.FIN_BREAK:
			alpha = 0.0
			jitter = Vector2(randf_range(-6, 6), randf_range(-4, 4)) * alpha
		if alpha <= 0.0:
			return
		var pop: float = duel.pose_pop
		var sc: float = duel.boss_scale() * (1.0 + 0.02 * sin(t * 2.0))
		var size2 := tex.get_size() * sc
		# Breathing: a slow squash and stretch; a quick pop on each new pose.
		var breathe := Vector2(1.0 - 0.012 * sin(t * 2.4) + 0.05 * pop, 1.0 + 0.018 * sin(t * 2.4) + 0.07 * pop * (1.0 - pop))
		# Winding up: a crouch, gathering itself. Throwing: a lunge towards Inky.
		if not duel.windup.is_empty():
			var wk: float = clampf(float(duel.windup.t) / float(duel.windup.dur), 0.0, 1.0)
			breathe *= Vector2(1.0 + 0.06 * wk, 1.0 - 0.06 * wk)
		breathe *= 1.0 + 0.09 * duel.lunge * duel.lunge
		bp += Vector2(0, 14.0 * duel.lunge * duel.lunge)
		# A flat shadow under his feet.
		draw_set_transform(off + bp + Vector2(0, -size2.y * 0.06), 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, size2.x * 0.34, Color(0.05, 0.08, 0.2, 0.22 * alpha))
		draw_set_transform(off, 0.0, Vector2.ONE)
		# His aura: a soft glow in his colour (icy and wild in the second phase).
		var col: Color = duel.boss.get("color", Color("#6b4fd8"))
		var mid := off + bp + Vector2(0, -size2.y * 0.5)
		var aura := 0.32 + 0.1 * sin(t * 3.0)
		if duel.rage:
			col = Color("#ff3b3b")
			aura = 0.6 + 0.2 * sin(t * 8.0)
		elif duel.phase == 2 and duel.is_fire():
			col = Color("#ff7a1a")
			aura = 0.55 + 0.2 * sin(t * 7.0)
		elif duel.phase == 2:
			col = Color("#9ff3ff")
			aura = 0.45 + 0.15 * sin(t * 6.0)
		UiKit.draw_glow(self, mid, size2.x * 0.75, Color(col.lightened(0.2), aura * alpha))
		if duel.windup.has("red") and duel.windup.red:
			UiKit.draw_glow(self, mid, size2.x * 0.6, Color(1.0, 0.2, 0.2, 0.25 * alpha))
		# Phase two: ice crystals circling him (the back half behind him).
		if duel.phase == 2 and duel.is_ice():
			_orbit(mid, size2, t, alpha, true)
		if duel.is_fire():
			# Flames licking up around her.
			for i in 5:
				var fx := mid + Vector2((i - 2) * size2.x * 0.16, size2.y * 0.42)
				var fh := size2.y * (0.1 + 0.05 * sin(t * 6.0 + i * 1.7)) * (1.5 if duel.phase == 2 else 1.0)
				_flame(fx, size2.x * 0.06, fh, alpha * 0.85)
		if not duel.dash.is_empty() and float(duel.dash.k) > 0.05 and duel.dash.phase != "lock":
			# Fiery afterimages streaming behind her as she rushes.
			for g in 3:
				var back := Vector2(0, -70.0 * (g + 1)) * float(duel.dash.k)
				draw_set_transform(off + bp + back + Vector2(0, -size2.y * 0.55), 0.0, Vector2.ONE * (1.0 - 0.08 * (g + 1)))
				draw_texture_rect(tex, Rect2(-size2 * 0.5, size2), false, Color(1.0, 0.55, 0.2, (0.3 - g * 0.08) * alpha))
		var spin := 0.0
		if not duel.dash.is_empty() and duel.dash.get("knocked", false):
			spin = -0.5 * float(duel.dash.k)
		draw_set_transform(off + jitter + bp + Vector2(0, -size2.y * 0.55 * breathe.y), sin(t * 1.2) * 0.03 + spin - duel.hurt_flash * 0.1, breathe)
		var tint := Color(1, 0.7, 0.7) if duel.boss_pose == "hurt" else (Color(1.0, 0.82, 0.82) if duel.rage else Color.WHITE)
		# The pose he's leaving fades out under the new one.
		if duel.pose_fade > 0.0 and duel.prev_pose != duel.boss_pose:
			var ptex: Texture2D = Bosses.texture(duel.boss_id, duel.prev_pose)
			if ptex != null and ptex != tex:
				draw_texture_rect(ptex, Rect2(-size2 * 0.5, size2), false, Color(tint, alpha * duel.pose_fade))
		draw_texture_rect(tex, Rect2(-size2 * 0.5, size2), false, Color(tint, alpha * (1.0 - 0.6 * duel.pose_fade)))
		# A white flash the moment he's hit.
		var hf: float = duel.hurt_flash
		if hf > 0.0:
			draw_texture_rect(tex, Rect2(-size2 * 0.5, size2), false, Color(1.0 + 2.5 * hf, 1.0 + 2.5 * hf, 1.0 + 2.5 * hf, alpha * hf * 0.8))
		draw_set_transform(off, 0.0, Vector2.ONE)
		if duel.phase == 2 and duel.is_ice():
			_orbit(mid, size2, t, alpha, false)
		if duel.stun_t > 0.0:
			var hp: Vector2 = off + duel.head_pos() + Vector2(0, -size2.y * 0.12)
			for i in 4:
				var a := t * 4.0 + i * TAU / 4.0
				UiKit.draw_star(self, hp + Vector2(cos(a) * size2.x * 0.3, sin(a) * 16.0), 12.0, Color("#ffd86b"))

	## Ice crystals circling the boss: the half behind him first, then the front half.
	func _orbit(mid: Vector2, size2: Vector2, t: float, alpha: float, back: bool) -> void:
		for i in 6:
			var a := t * 1.6 + i * TAU / 6.0
			var depth := sin(a)
			if (depth < 0.0) != back:
				continue
			var p := mid + Vector2(cos(a) * size2.x * 0.55, depth * size2.y * 0.08 + sin(t * 2.0 + i) * 14.0)
			var big := 1.0 + 0.3 * depth
			UiKit.draw_glow(self, p, 30.0 * big, Color(0.6, 0.95, 1.0, 0.5 * alpha))
			_crystal(p, Vector2.from_angle(t * 3.0 + i), 26.0 * big, 10.0 * big, Color(0.85, 0.98, 1.0, alpha), Color(0.37, 0.72, 0.91, alpha))

	## The painted arena (see Bosses.ARENAS): the picture, the light and weather on it, and
	## lane markings, grass and frost rushing down the path so it feels like running.
	func _draw_painted(bg: Texture2D, s: Vector2, t: float, ice: bool) -> void:
		draw_texture_rect(bg, Rect2(duel.arena_point(Vector2.ZERO), bg.get_size() * duel.arena_scale()), false)
		if ice:
			# The storm rolls in: the sky darkens and the aurora flickers.
			var st: float = clampf((duel.storm - 0.3) / 0.7, 0.0, 1.0)
			for i in 3:
				var gx := s.x * (0.2 + 0.3 * i) + sin(t * 0.4 + i * 2.0) * 60.0
				UiKit.draw_glow(self, Vector2(gx, s.y * 0.06), s.x * 0.45,
					Color(0.4, 1.0, 0.8, (0.10 + 0.08 * sin(t * 1.3 + i)) * (1.0 - st)))
			draw_rect(Rect2(Vector2(-40, -40), s + Vector2(80, 80)), Color(0.03, 0.07, 0.2, 0.42 * st))
		elif duel.is_fire():
			_draw_heat(s, t)
		else:
			for i in 7:
				var a := -0.9 + i * 0.3 + sin(t * 0.25 + i) * 0.04
				var o := Vector2(s.x * 0.5, -60.0)
				var d := Vector2(sin(a), cos(a))
				draw_colored_polygon(PackedVector2Array([o, o + d.rotated(-0.05) * s.y * 0.55, o + d.rotated(0.05) * s.y * 0.55]),
					Color(1.0, 0.95, 0.75, 0.06 + 0.03 * sin(t * 0.8 + i)))
		var path: Array = duel.path_corners()
		if path.is_empty():
			return
		var vp: Vector2 = duel.path_vanish()
		var y_top: float = (path[0] as Vector2).y
		var scroll: float = duel.run_scroll
		# Soft brush strokes across the path, rushing towards us.
		for k in 12:
			var u := fposmod(k / 12.0 + scroll / 4200.0, 1.0)
			var y := lerpf(y_top, s.y + 20.0, u * u)
			var e := _path_span(path, y)
			var inset := (e.y - e.x) * 0.08
			var col := Color(1, 1, 1) if ice else (Color(1.0, 0.55, 0.25) if duel.is_fire() else Color(1.0, 0.93, 0.75))
			draw_line(Vector2(e.x + inset, y), Vector2(lerpf(e.x, e.y, 0.42), y + 2.0), Color(col, 0.10 + 0.12 * u), 2.0 + 5.0 * u, true)
			draw_line(Vector2(lerpf(e.x, e.y, 0.55), y + 1.0), Vector2(e.y - inset, y), Color(col, 0.08 + 0.1 * u), 2.0 + 4.0 * u, true)
		# Lane markings (dashes running down between the three lanes).
		var iy: float = duel.inky_y()
		for li in duel.lanes - 1:
			var xd: float = (duel.lane_x(li) + duel.lane_x(li + 1)) * 0.5
			var dirn := Vector2(xd, iy) - vp
			for k in 16:
				var u2 := fposmod(k / 16.0 + scroll / 1800.0, 1.0)
				var y2 := lerpf(y_top + 10.0, s.y + 30.0, u2 * u2)
				var x2: float = vp.x + dirn.x * (y2 - vp.y) / dirn.y
				var len2 := 10.0 + 30.0 * u2
				var x3: float = vp.x + dirn.x * (y2 + len2 - vp.y) / dirn.y
				var mc := Color(1, 1, 1, 0.55) if ice else (Color(1.0, 0.55, 0.2, 0.55) if duel.is_fire() else Color(0.3, 0.42, 0.15, 0.45))
				draw_line(Vector2(x2, y2), Vector2(x3, y2 + len2), Color(mc, mc.a * minf(1.0, u2 * 4.0)), 2.0 + 4.0 * u2, true)
		# Grass tufts and petals (or frost sparkles) along both edges.
		for k in 14:
			var u3 := fposmod(k / 14.0 + scroll / 2600.0 + 0.37 * k, 1.0)
			var y3 := lerpf(y_top + 6.0, s.y + 40.0, u3 * u3)
			var e3 := _path_span(path, y3)
			var sx: float = -1.0 if k % 2 == 0 else 1.0
			var x3b: float = (e3.x if sx < 0.0 else e3.y) - sx * (6.0 + 26.0 * u3)
			var r3 := 3.0 + 11.0 * u3
			var p3 := Vector2(x3b, y3)
			if ice:
				UiKit.draw_glow(self, p3, r3 * 2.6, Color(0.8, 0.95, 1.0, 0.55))
				_crystal(p3, Vector2.UP.rotated(sx * 0.3), r3 * 1.8, r3 * 0.6, Color(0.9, 0.98, 1.0, 0.9), Color(0.45, 0.75, 0.95, 0.9))
			elif duel.is_fire():
				UiKit.draw_glow(self, p3, r3 * 2.2, Color(1.0, 0.45, 0.12, 0.5))
				draw_circle(p3, r3 * 0.32, Color(1.0, 0.85, 0.4, 0.95))
			else:
				for g in 3:
					var gx2 := (g - 1) * r3 * 0.5
					draw_line(p3 + Vector2(gx2, 0), p3 + Vector2(gx2 * 1.6 + sx * r3 * 0.2, -r3 * (1.2 + 0.3 * g)), Color("#5e8f3a"),
						1.5 + r3 * 0.18, true)
				if k % 3 == 0:
					draw_circle(p3 + Vector2(0, -r3 * 1.3), r3 * 0.4, Color("#ffd0dc"))

	## Where the path's left and right edges are at a height: (left x, right x).
	func _path_span(path: Array, y: float) -> Vector2:
		var p0: Vector2 = path[0]
		var p1: Vector2 = path[1]
		var p2: Vector2 = path[2]
		var p3: Vector2 = path[3]
		var kl := (y - p0.y) / (p3.y - p0.y)
		var kr := (y - p1.y) / (p2.y - p1.y)
		return Vector2(lerpf(p0.x, p3.x, kl), lerpf(p1.x, p2.x, kr))

	## The final blow: a white flash, then darkness with a misty glow, the boss as a white
	## silhouette, Inky's streak and the slash through him, and the cracks before he breaks.
	func _draw_finale(s: Vector2, t: float) -> void:
		var ft: float = duel.finale_t
		var dark: float = duel.finale_dark()
		if ft < duel.FIN_DARK:
			draw_rect(Rect2(Vector2(-60, -60), s + Vector2(120, 120)), Color(1, 1, 1, 1.0 - ft / duel.FIN_DARK * 0.3))
			return
		if dark <= 0.0:
			return
		draw_rect(Rect2(Vector2(-60, -60), s + Vector2(120, 120)), Color(0.0, 0.01, 0.01, dark))
		var mid := Vector2(s.x * 0.5, s.y * 0.45)
		# A dim, misty band of light across the middle.
		for i in 6:
			var hy := mid.y - 150.0 + i * 60.0
			draw_rect(Rect2(Vector2(-60, hy), Vector2(s.x + 120, 60)), Color(0.24, 0.32, 0.27, (0.10 - absf(i - 2.5) * 0.03) * dark))
		UiKit.draw_glow(self, mid, s.x * 0.8, Color(0.3, 0.42, 0.36, 0.35 * dark))
		# The boss, a white silhouette (reeling after the cut, cracking before he breaks).
		if ft < duel.FIN_BREAK:
			var tex: Texture2D = Bosses.texture(duel.boss_id, "hurt")
			if tex != null:
				var bp: Vector2 = duel.finale_boss_pos()
				var sc: float = duel.finale_boss_scale()
				var size2 := tex.get_size() * sc
				var tilt := 0.0
				if ft >= duel.FIN_CUT:
					tilt = -0.12 * clampf((ft - duel.FIN_CUT) / 0.3, 0.0, 1.0)
				var shake2 := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (6.0 if ft > duel.FIN_BREAK - 0.5 else 0.0)
				var c := bp + Vector2(0, -size2.y * 0.55) + shake2
				UiKit.draw_glow(self, c, size2.x * 0.7, Color(0.85, 1.0, 0.95, 0.25 * dark))
				draw_set_transform(c, tilt, Vector2.ONE)
				draw_texture_rect(tex, Rect2(-size2 * 0.5, size2), false, Color(20, 20, 20, dark))
				draw_set_transform_matrix(Transform2D.IDENTITY)
				# Cracks of light spreading through him.
				var ck := clampf((ft - (duel.FIN_BREAK - 0.9)) / 0.9, 0.0, 1.0)
				if ck > 0.0:
					for i in 7:
						var a := i * 0.9 + 0.3
						var pts := PackedVector2Array([c])
						var q := c
						for j in 4:
							q += Vector2.from_angle(a + sin(i * 3.0 + j) * 0.6) * size2.x * 0.11 * ck
							pts.append(q)
						draw_polyline(pts, Color(0.05, 0.1, 0.08, dark), 4.0, true)
		# Inky's dash streak.
		if ft >= duel.FIN_DASH and ft < duel.FIN_CUT + 0.4:
			var fade := 1.0 - clampf((ft - duel.FIN_CUT) / 0.4, 0.0, 1.0)
			var a2: Vector2 = duel.fin_from
			var b2: Vector2 = duel.finale_inky_pos()
			draw_line(a2, b2, Color(1, 1, 1, 0.25 * fade), 34.0, true)
			draw_line(a2, b2, Color(1, 1, 1, 0.8 * fade), 8.0, true)
		# The cut: one huge white slash through him.
		if ft >= duel.FIN_CUT and ft < duel.FIN_BREAK:
			var k3 := clampf((ft - duel.FIN_CUT) / 0.12, 0.0, 1.0)
			var fade3 := 1.0 - clampf((ft - duel.FIN_CUT - 0.5) / 1.2, 0.0, 1.0)
			var c3: Vector2 = duel.finale_boss_pos() + Vector2(0, -260)
			var d3 := Vector2.from_angle(-0.5)
			var l3 := s.x * 1.4 * k3
			UiKit.draw_glow(self, c3, 260.0 * fade3, Color(1, 1, 1, 0.5 * fade3))
			draw_line(c3 - d3 * l3 * 0.5, c3 + d3 * l3 * 0.5, Color(1, 1, 1, 0.35 * fade3), 40.0, true)
			draw_line(c3 - d3 * l3 * 0.5, c3 + d3 * l3 * 0.5, Color(1, 1, 1, fade3), 10.0, true)
		# The flash when he breaks.
		if ft >= duel.FIN_BREAK and ft < duel.FIN_BREAK + 0.3:
			draw_rect(Rect2(Vector2(-60, -60), s + Vector2(120, 120)), Color(1, 1, 1, 0.8 * (1.0 - (ft - duel.FIN_BREAK) / 0.3)))

	## The colour-blind mark: a bold white ✕ in a dark ring.
	func _hazard(c: Vector2, r: float, a: float) -> void:
		draw_circle(c, r + 4.0, Color(0.1, 0.05, 0.1, 0.85 * a))
		draw_circle(c, r, Color(0.95, 0.15, 0.2, 0.95 * a))
		var d := r * 0.55
		draw_line(c + Vector2(-d, -d), c + Vector2(d, d), Color(1, 1, 1, a), maxf(3.0, r * 0.32), true)
		draw_line(c + Vector2(d, -d), c + Vector2(-d, d), Color(1, 1, 1, a), maxf(3.0, r * 0.32), true)

	## Marks left on the ground: scorches (with dying embers), frost, cracks, ink splats and dents.
	func _draw_marks(t: float) -> void:
		for m in duel.marks:
			var life: float = m.life
			var k: float = float(m.t) / life
			var a := 1.0 - k * k
			var c: Vector2 = m.pos
			var r: float = m.r
			var seed: float = m.seed
			match String(m.kind):
				"scorch":
					draw_set_transform(c, 0.0, Vector2(1.0, 0.34))
					draw_circle(Vector2.ZERO, r, Color(0.12, 0.04, 0.02, 0.55 * a))
					draw_circle(Vector2.ZERO, r * 0.6, Color(0.05, 0.02, 0.02, 0.5 * a))
					draw_set_transform_matrix(Transform2D.IDENTITY)
					if k < 0.5:
						for i in 6:
							var ang := seed + i * 1.05
							var ep := c + Vector2(cos(ang) * r * 0.8, sin(ang) * r * 0.27)
							draw_circle(ep, 3.0, Color(1.0, 0.55 + 0.3 * sin(t * 9.0 + i), 0.15, (1.0 - k * 2.0)))
				"frost":
					draw_set_transform(c, 0.0, Vector2(1.0, 0.34))
					draw_circle(Vector2.ZERO, r, Color(0.8, 0.95, 1.0, 0.45 * a))
					draw_set_transform_matrix(Transform2D.IDENTITY)
					for i in 4:
						var ang2 := seed + i * 1.6
						_crystal(c + Vector2(cos(ang2) * r * 0.6, sin(ang2) * r * 0.2), Vector2.UP.rotated(sin(ang2) * 0.5), 18.0 * a, 7.0 * a,
							Color(0.9, 0.98, 1.0, a), Color(0.45, 0.75, 0.95, a))
				"crack":
					for i in 4:
						var ang3 := seed + i * 1.57
						var pts := PackedVector2Array([c])
						var q := c
						for j in 4:
							q += Vector2.from_angle(ang3 + sin(seed * 3.0 + i + j) * 0.7) * Vector2(r * 0.3, r * 0.1)
							pts.append(q)
						draw_polyline(pts, Color(0.1, 0.1, 0.2, 0.7 * a), 3.0, true)
				"ink":
					for i in 7:
						var ang4 := seed + i * 0.9
						var ip := c + Vector2(cos(ang4), sin(ang4) * 0.34) * r * (0.4 + 0.5 * fmod(seed * (i + 1), 1.0))
						draw_set_transform(ip, 0.0, Vector2(1.0, 0.4))
						draw_circle(Vector2.ZERO, r * (0.12 + 0.1 * fmod(seed * 3.0 + i, 1.0)), Color(0.18, 0.35, 0.85, 0.7 * a))
						draw_set_transform_matrix(Transform2D.IDENTITY)
					draw_set_transform(c, 0.0, Vector2(1.0, 0.34))
					draw_circle(Vector2.ZERO, r * 0.5, Color(0.18, 0.35, 0.85, 0.7 * a))
					draw_set_transform_matrix(Transform2D.IDENTITY)
				_:
					draw_set_transform(c, 0.0, Vector2(1.0, 0.34))
					draw_circle(Vector2.ZERO, r * 0.7, Color(0.1, 0.08, 0.12, 0.3 * a))
					draw_set_transform_matrix(Transform2D.IDENTITY)

	## The Clockwork Slash: a huge clock of fire in the sky with sword hands; the lanes they
	## land on next glow red, with a ghost of the hand already pointing there.
	func _draw_clock(c: Dictionary, s: Vector2, t: float) -> void:
		var ap: float = float(c.appear)
		var cc: Vector2 = duel.clock_center()
		var rad := s.x * 0.47 * (0.6 + 0.4 * ap)
		UiKit.draw_glow(self, cc, rad * 1.25, Color(1.0, 0.45, 0.1, 0.35 * ap))
		draw_circle(cc, rad, Color(0.12, 0.03, 0.06, 0.45 * ap))
		draw_arc(cc, rad, 0.0, TAU, 72, Color(0.1, 0.02, 0.05, 0.9 * ap), 14.0, true)
		draw_arc(cc, rad, 0.0, TAU, 72, Color(1.0, 0.65, 0.2, 0.95 * ap), 7.0, true)
		draw_arc(cc, rad * 0.86, 0.0, TAU, 72, Color(1.0, 0.5, 0.15, 0.4 * ap), 3.0, true)
		for i in 12:
			var a := -PI * 0.5 + i * TAU / 12.0
			var d := Vector2.from_angle(a)
			var big := i % 3 == 0
			draw_line(cc + d * rad * (0.78 if big else 0.84), cc + d * rad * 0.95, Color(1.0, 0.85, 0.4, ap), 7.0 if big else 4.0, true)
		# The lanes struck next.
		var nxt: Array = duel.clock_next(c)
		var k := 1.0 - clampf(float(c.next) / float(c.tick), 0.0, 1.0)
		var blink := 0.5 + 0.5 * sin(t * 18.0)
		for ln in nxt:
			var x: float = duel.lane_x(int(ln))
			draw_rect(Rect2(Vector2(x - 60.0, cc.y), Vector2(120.0, duel.inky_y() + 40.0 - cc.y)), Color(1.0, 0.2, 0.1, (0.12 + 0.25 * k) * ap))
			var ghost: float = duel.clock_angle(int(ln))
			var gl: float = (Vector2(x, duel.inky_y() - 20.0) - cc).length()
			_blade(cc + Vector2.from_angle(ghost) * gl * 0.55, ghost, gl * 1.1, 46.0, (0.15 + 0.25 * k * blink) * ap, true)
		# The hands.
		for h in c.hands:
			var ang: float = h.ang
			var ln2 := 0
			if int(h.i) >= 0:
				ln2 = int(h.seq[int(h.i)])
			var length := (Vector2(duel.lane_x(ln2), duel.inky_y() - 20.0) - cc).length() * 1.1 if int(h.i) >= 0 else rad * 0.9
			_blade(cc + Vector2.from_angle(ang) * length * 0.5, ang, length, 54.0, ap, true)
			if float(h.tt) < 0.25 and int(h.i) >= 0:
				var fk: float = float(h.tt) / 0.25
				UiKit.draw_glow(self, Vector2(duel.lane_x(ln2), duel.inky_y() - 30.0), 120.0 * (1.0 - fk) + 30.0, Color(1.0, 0.6, 0.2, 0.8 * (1.0 - fk)))
		draw_circle(cc, 26.0, Color(0.1, 0.02, 0.05, ap))
		draw_circle(cc, 18.0, Color("#ffc94a"))

	## A wall of fire rolling down the path, with one gap.
	func _draw_wall(sh: Dictionary, s: Vector2) -> void:
		var k: float = duel.zone_k(sh)
		if sh.fired:
			var life := 1.0 - clampf((float(sh.t) - float(sh.warn)) / float(sh.active), 0.0, 1.0)
			for ln in sh.lanes:
				_draw_lane_fire(duel.lane_x(int(ln)), duel.clock, life)
			return
		for ln in sh.lanes:
			var p := _lane_point(int(ln), k, s)
			var w := lerpf(18.0, 56.0, k)
			for j in 3:
				_flame(p + Vector2((j - 1) * w * 0.7, 0), w * 0.55, w * (2.2 + 0.5 * sin(duel.clock * 16.0 + j + int(ln))), 1.0)
		# Mark the gap so it's easy to find.
		for gi in duel.lanes:
			if not (gi in sh.lanes):
				var gp := _lane_point(gi, k, s)
				draw_arc(gp + Vector2(0, -10), 20.0 + 20.0 * k, 0.0, TAU, 24, Color(0.6, 1.0, 0.7, 0.8), 4.0, true)

	## Ignis's fire breath: his mouth glows and a line marks the lane, then flames pour down it.
	func _draw_breath(sh: Dictionary, s: Vector2, t: float) -> void:
		var ln: int = int(sh.lanes[0])
		var mouth: Vector2 = duel.dragon_mouth()
		var end := Vector2(duel.lane_x(ln), duel.inky_y() - 10.0)
		var k: float = duel.zone_k(sh)
		if not sh.fired:
			UiKit.draw_glow(self, mouth, 30.0 + 70.0 * k, Color(1.0, 0.5, 0.15, 0.8))
			var blink := 0.5 + 0.5 * sin(t * (12.0 + 20.0 * k))
			draw_rect(Rect2(Vector2(end.x - 60.0, s.y * 0.3), Vector2(120.0, end.y + 50.0 - s.y * 0.3)), Color(1.0, 0.2, 0.1, 0.1 + 0.22 * k * blink))
			for i in 14:
				var u := i / 13.0
				if fmod(u * 7.0 + t * 3.0, 1.0) < 0.5:
					draw_circle(mouth.lerp(end, u), 4.0, Color(1.0, 0.7, 0.3, 0.4 + 0.5 * k))
			return
		var life := 1.0 - clampf((float(sh.t) - float(sh.warn)) / float(sh.active), 0.0, 1.0)
		var dirn := (end - mouth).normalized()
		var side := dirn.orthogonal()
		var stream := PackedVector2Array([mouth + side * 10.0, end + side * 64.0, end - side * 64.0, mouth - side * 10.0])
		UiKit.draw_glow(self, mouth.lerp(end, 0.6), 220.0 * life, Color(1.0, 0.45, 0.1, 0.5 * life))
		draw_colored_polygon(stream, Color(1.0, 0.42, 0.1, 0.8 * life))
		var core := PackedVector2Array([mouth + side * 4.0, end + side * 28.0, end - side * 28.0, mouth - side * 4.0])
		draw_colored_polygon(core, Color(1.0, 0.88, 0.45, 0.85 * life))
		for i in 8:
			var u2 := fposmod(i / 8.0 + t * 2.4, 1.0)
			_flame(mouth.lerp(end, u2) + side * sin(t * 20.0 + i) * 22.0 * u2, 10.0 + 20.0 * u2, 30.0 + 40.0 * u2, life)
		_draw_lane_fire(end.x, t, life)

	## Ignis: a living ball of fire with a face - flickering flame tongues, a glowing core,
	## eyes that follow Inky, angry brows, and a fanged mouth that opens to breathe fire.
	func _draw_dragon(t: float) -> void:
		var d: Dictionary = duel.dragon
		var pos: Vector2 = duel.dragon_pos()
		var r: float = duel.dragon_size() * 0.5
		var flinch: float = d.get("flinch", 0.0)
		if flinch > 2.3:
			pos += Vector2(randf_range(-6, 6), randf_range(-4, 4))
		# Is he about to breathe (or breathing)?
		var mouth_open := 0.12 + 0.05 * sin(t * 5.0)
		for sh in duel.shots:
			if sh.kind == "breath":
				mouth_open = 0.5 if sh.fired else 0.15 + 0.35 * duel.zone_k(sh)
		var appear: float = clampf(float(d.t) / duel.DRAGON_ENTER, 0.0, 1.0)
		r *= 0.3 + 0.7 * (1.0 - pow(1.0 - appear, 3.0))
		var squash := Vector2(1.0 + 0.06 * sin(t * 7.0), 1.0 - 0.06 * sin(t * 7.0))
		var hurt := flinch > 2.3
		UiKit.draw_glow(self, pos + Vector2(0, -r * 0.5), r * 3.2, Color(1.0, 0.45, 0.1, 0.45))
		# The body is a flame: round at the bottom, licking up into flickering tongues -
		# nested layers, dark rim to white-hot heart, each flickering on its own beat.
		draw_set_transform(pos, 0.0, squash)
		draw_colored_polygon(_flame_head(r + 5.0, t, 0.0), Color(0.35, 0.06, 0.04))
		draw_colored_polygon(_flame_head(r, t, 0.0), Color("#ff4a14") if not hurt else Color("#ff8080"))
		var mid := _flame_head(r * 0.8, t, 1.3)
		for i in mid.size():
			mid[i] += Vector2(0, r * 0.12)
		draw_colored_polygon(mid, Color("#ff8a2a"))
		var core := _flame_head(r * 0.52, t, 2.6)
		for i in core.size():
			core[i] += Vector2(0, r * 0.3)
		draw_colored_polygon(core, Color("#ffc94a"))
		# Eyes that follow Inky, under angry brows.
		var look := (Vector2(duel.inky_x, duel.inky_y()) - pos).normalized() * r * 0.06
		for sx in [-1.0, 1.0]:
			var e := Vector2(sx * r * 0.34, -r * 0.08)
			if hurt:
				draw_line(e + Vector2(-r * 0.12, -r * 0.1), e + Vector2(r * 0.12, r * 0.1), Color(0.2, 0.05, 0.05), 5.0, true)
				draw_line(e + Vector2(-r * 0.12, r * 0.1), e + Vector2(r * 0.12, -r * 0.1), Color(0.2, 0.05, 0.05), 5.0, true)
				continue
			draw_set_transform(pos + e * squash, 0.0, Vector2(1.0, 1.25))
			draw_circle(Vector2.ZERO, r * 0.17, Color(0.2, 0.05, 0.05))
			draw_circle(Vector2.ZERO, r * 0.14, Color("#fff6d8"))
			draw_circle(look, r * 0.08, Color(0.15, 0.03, 0.03))
			draw_circle(look + Vector2(-r * 0.03, -r * 0.03), r * 0.025, Color.WHITE)
			draw_set_transform(pos, 0.0, squash)
			# A heavy lid slanting down to the middle, and an angry brow above it.
			var inner := e + Vector2(-sx * r * 0.2, -r * 0.02)
			var outer := e + Vector2(sx * r * 0.22, -r * 0.2)
			draw_colored_polygon(PackedVector2Array([inner, outer, outer + Vector2(0, -r * 0.2), inner + Vector2(0, -r * 0.25)]), Color("#ff8a2a"))
			draw_line(inner + Vector2(0, -r * 0.03), outer + Vector2(sx * r * 0.04, -r * 0.05), Color(0.25, 0.05, 0.03), 7.0, true)
		# The mouth, with two little fangs.
		var mw := r * 0.42
		var mh := r * mouth_open
		var m := Vector2(0, r * 0.32)
		var mouth := PackedVector2Array()
		for j in 13:
			var u := j / 12.0
			mouth.append(m + Vector2(lerpf(-mw, mw, u), sin(u * PI) * mh))
		mouth.append(m + Vector2(mw * 0.5, -mh * 0.15))
		mouth.append(m + Vector2(-mw * 0.5, -mh * 0.15))
		draw_colored_polygon(mouth, Color(0.3, 0.04, 0.03))
		if mouth_open > 0.3:
			draw_circle(m + Vector2(0, mh * 0.5), mw * 0.4, Color(1.0, 0.85, 0.4, 0.9))
		for sx2 in [-1.0, 1.0]:
			var f := m + Vector2(sx2 * mw * 0.45, 0)
			draw_colored_polygon(PackedVector2Array([f + Vector2(-5, 0), f + Vector2(5, 0), f + Vector2(0, 10 + mh * 0.25)]), Color("#fff6d8"))
		draw_set_transform_matrix(Transform2D.IDENTITY)
		# Sparks drifting up off him.
		for i in 6:
			var sd := float(i) * 3.7
			var u2 := fposmod(t * (0.8 + fmod(sd, 0.5)) + sd, 1.0)
			var sp := pos + Vector2(sin(sd * 5.0 + t) * r * 0.8, -r * 0.6 - u2 * r * 2.0)
			draw_circle(sp, 3.0 * (1.0 - u2) + 1.0, Color(1.0, 0.8, 0.35, 1.0 - u2))

	## The outline of a flame head (centred on its round bottom): a half-circle below and
	## five tongues of fire above, swaying and stretching. `ph` offsets the flicker.
	func _flame_head(r: float, t: float, ph: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for j in 11:
			var a := float(j) / 10.0 * PI
			pts.append(Vector2(cos(a), sin(a) * 0.95) * r)
		# Tips and dips, right to left: [x, height] in radii.
		var top := [[-0.92, -0.8], [-0.62, -0.5], [-0.48, -1.45], [-0.18, -0.85], [0.0, -2.15], [0.2, -0.9],
			[0.5, -1.35], [0.66, -0.55], [0.94, -0.85]]
		top.reverse()
		for i in top.size():
			var x: float = top[i][0]
			var y: float = top[i][1]
			if i % 2 == 0:
				x += sin(t * 6.0 + i * 1.9 + ph) * 0.1
				y *= 1.0 + 0.12 * sin(t * 9.0 + i * 2.7 + ph)
			pts.append(Vector2(-x, y) * r)
		return pts

	## A cartoon flame: a glowing teardrop pointing up (base at p).
	func _flame(p: Vector2, w: float, h: float, a: float) -> void:
		if a <= 0.02 or w < 1.0:
			return
		h = maxf(h, w * 1.2)
		UiKit.draw_glow(self, p + Vector2(0, -h * 0.4), w * 3.0, Color(1.0, 0.45, 0.1, 0.35 * a))
		var outer := PackedVector2Array([p + Vector2(-w, 0), p + Vector2(-w * 0.6, -h * 0.5), p + Vector2(0, -h),
			p + Vector2(w * 0.6, -h * 0.5), p + Vector2(w, 0), p + Vector2(0, w * 0.6)])
		draw_colored_polygon(outer, Color(1.0, 0.42, 0.1, a))
		var inner := PackedVector2Array([p + Vector2(-w * 0.5, 0), p + Vector2(0, -h * 0.6), p + Vector2(w * 0.5, 0),
			p + Vector2(0, w * 0.35)])
		draw_colored_polygon(inner, Color(1.0, 0.85, 0.35, a))

	## Fire attacks in flight: fireballs, flame crescents, fire bats and potion bottles.
	func _draw_fire(sh: Dictionary, p: Vector2, r: float, red: bool, t: float) -> void:
		var kind := String(sh.kind)
		var hot := Color("#ff2f4a") if red else Color("#ff8a1f")
		var core := Color("#ffd0d6") if red else Color("#ffe07a")
		var dirn := Vector2(float(sh.x), duel.inky_y()) - (sh.from as Vector2)
		dirn = dirn.normalized() if dirn.length() > 1.0 else Vector2.DOWN
		if sh.state == "reflect":
			dirn = -dirn
		match kind:
			"fireball", "dragonball":
				if kind == "dragonball":
					r *= 1.45
				UiKit.draw_glow(self, p, r * 3.2, Color(hot, 0.55))
				var back := -dirn
				var side := back.orthogonal()
				var tail := PackedVector2Array([p + side * r * 0.9, p + back * r * 3.2 + side * sin(t * 20.0) * r * 0.4, p - side * r * 0.9])
				draw_colored_polygon(tail, Color(hot, 0.85))
				draw_circle(p, r + 3.0, Color(0.35, 0.08, 0.05))
				draw_circle(p, r, hot)
				draw_circle(p + Vector2(-r * 0.2, -r * 0.2), r * 0.55, core)
			"slash":
				# A crescent of flame, curving forward as it flies.
				var ang := dirn.angle()
				UiKit.draw_glow(self, p, r * 3.0, Color(hot, 0.5))
				draw_arc(p, r * 1.7, ang - 1.15, ang + 1.15, 24, Color(0.35, 0.08, 0.05), r * 0.75 + 6.0, true)
				draw_arc(p, r * 1.7, ang - 1.1, ang + 1.1, 24, hot, r * 0.75, true)
				draw_arc(p, r * 1.75, ang - 0.8, ang + 0.8, 18, core, r * 0.3, true)
			"bat":
				var flap := sin(t * 22.0 + float(sh.spin)) * 0.6
				UiKit.draw_glow(self, p, r * 2.6, Color(hot, 0.45))
				for sx in [-1.0, 1.0]:
					var root := p + Vector2(sx * r * 0.3, 0)
					var tip := p + Vector2(sx * r * 1.7, -r * (0.6 + flap))
					var low := p + Vector2(sx * r * 1.2, r * 0.25)
					draw_colored_polygon(PackedVector2Array([root, tip, low]), Color("#3a1530"))
					draw_polyline(PackedVector2Array([root, tip, low, root]), hot, 3.0, true)
				draw_circle(p, r * 0.6, Color("#3a1530"))
				draw_circle(p + Vector2(-r * 0.2, -r * 0.1), r * 0.12, core)
				draw_circle(p + Vector2(r * 0.2, -r * 0.1), r * 0.12, core)
				if sh.get("seek", false) and not sh.locked:
					draw_arc(p, r * 1.9, 0.0, TAU, 24, Color("#b48cff"), 3.0, true)
			"potion":
				var rot := float(sh.spin) + t * 7.0
				draw_set_transform(p, rot, Vector2.ONE)
				UiKit.draw_glow(self, Vector2.ZERO, r * 2.4, Color(hot, 0.45) if red else Color(0.7, 0.4, 1.0, 0.45))
				draw_rect(Rect2(Vector2(-r * 0.22, -r * 1.25), Vector2(r * 0.44, r * 0.55)), Color("#cfe9ff"))
				draw_rect(Rect2(Vector2(-r * 0.26, -r * 1.45), Vector2(r * 0.52, r * 0.25)), Color("#8a5a3a"))
				draw_circle(Vector2.ZERO, r * 0.85 + 3.0, Color(0.15, 0.05, 0.2))
				draw_circle(Vector2.ZERO, r * 0.85, Color("#e7dcff"))
				draw_circle(Vector2(0, r * 0.15), r * 0.68, Color("#ff3b4e") if red else Color("#9a4dff"))
				draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.18, Color(1, 1, 1, 0.7))
				draw_set_transform_matrix(Transform2D.IDENTITY)

	## Pyra's dash: flames gathering into the sword, the lane she's coming down, and the ring
	## that closes on Inky for the parry.
	func _draw_dash(s: Vector2, t: float) -> void:
		var d: Dictionary = duel.dash
		var iy: float = duel.inky_y()
		if d.phase == "summon":
			var sp: Vector2 = duel.staff_pos()
			var k: float = clampf(float(d.t) / duel.DASH_SUMMON, 0.0, 1.0)
			UiKit.draw_glow(self, sp, 50.0 + 90.0 * k, Color(1.0, 0.6, 0.2, 0.7))
			for i in 10:
				var a := t * 6.0 + i * TAU / 10.0
				var rr := 110.0 * (1.0 - k) + 10.0
				draw_circle(sp + Vector2(cos(a), sin(a)) * rr, 4.0 + 3.0 * k, FIRE)
			return
		if d.phase == "rush" or d.phase == "lock":
			# Where she'll strike: a burning mark on Inky's row.
			var lx: float = duel.lane_x(int(d.lane))
			draw_set_transform(Vector2(lx, iy + 26.0), 0.0, Vector2(1.0, 0.35))
			draw_arc(Vector2.ZERO, 70.0, 0.0, TAU, 32, Color(1.0, 0.4, 0.1, 0.8), 8.0, true)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			if not d.resolved:
				var lock: float = float(duel.boss.get("dash_lock", 0.55))
				var left: float = lock - float(d.t) if d.phase == "lock" else lock + 0.6
				var rr2 := 40.0 + clampf(left, 0.0, 1.2) * 120.0
				var good: bool = d.phase == "lock" and left <= duel.GOOD
				var c := Vector2(duel.inky_x, iy - 30.0)
				draw_arc(c, rr2, 0.0, TAU, 40, Color(0.1, 0.05, 0.1, 0.6), 9.0, true)
				draw_arc(c, rr2, 0.0, TAU, 40, Color(1.0, 0.8, 0.25, 0.95) if good else Color(1.0, 0.6, 0.35, 0.85), 5.0, true)
		if d.phase == "recover" and float(d.t) < 0.25 and not d.get("knocked", false):
			# The swing's fiery arc.
			var fk := float(d.t) / 0.25
			var c2 := Vector2(duel.lane_x(int(d.lane)), iy - 50.0)
			draw_arc(c2, 110.0, PI * 1.05, PI * 1.95, 24, Color(1.0, 0.55, 0.15, 1.0 - fk), 22.0 * (1.0 - fk) + 4.0, true)

	## Fire arena: embers drifting up from the lava.
	func _draw_embers(s: Vector2, t: float) -> void:
		var n := 30 if duel.phase == 2 else 18
		for i in n:
			var seed := float(i) * 9.71
			var x := fposmod(seed * 57.0 + sin(t * 1.2 + seed) * 30.0, s.x)
			var y := s.y - fposmod(seed * 83.0 + t * (50.0 + fmod(seed, 60.0)), s.y + 40.0)
			var a := 0.5 + 0.4 * sin(t * 4.0 + seed)
			UiKit.draw_glow(self, Vector2(x, y), 10.0, Color(1.0, 0.5, 0.15, 0.5 * a))
			draw_circle(Vector2(x, y), 2.0 + fmod(seed, 2.0), Color(1.0, 0.8, 0.35, a))

	## Fire arena light: a warm glow from the lava; in the Inferno phase the lair blazes.
	func _draw_heat(s: Vector2, t: float) -> void:
		UiKit.draw_glow(self, Vector2(s.x * 0.5, s.y * 1.05), s.x * 1.1, Color(1.0, 0.4, 0.1, 0.18 + 0.05 * sin(t * 1.3)))
		if duel.phase == 2:
			var beat := 0.5 + 0.5 * sin(t * 3.0)
			draw_rect(Rect2(Vector2(-40, -40), s + Vector2(80, 80)), Color(1.0, 0.3, 0.05, 0.14 + 0.06 * beat))
			UiKit.draw_glow(self, Vector2(s.x * 0.5, s.y * 0.2), s.x * 0.9, Color(1.0, 0.5, 0.15, 0.2 + 0.1 * beat))

	## Air strike: a red-orange target grows where the meteors will land; after they hit the
	## lane keeps burning for a moment.
	func _draw_meteor_ground(sh: Dictionary, s: Vector2, off: Vector2) -> void:
		var k: float = duel.zone_k(sh)
		var blink := 0.5 + 0.5 * sin(duel.clock * (10.0 + k * 20.0))
		for ln in sh.lanes:
			var x: float = duel.lane_x(int(ln))
			if sh.fired:
				_draw_lane_fire(x, duel.clock, 1.0 - clampf((float(sh.t) - float(sh.warn)) / float(sh.active), 0.0, 1.0))
				continue
			draw_rect(Rect2(Vector2(x - 64.0, 0.0), Vector2(128.0, duel.inky_y() + 40.0)), Color(1.0, 0.2, 0.1, 0.12 + 0.2 * k * blink))
			var c := Vector2(x, duel.inky_y() + 26.0)
			draw_set_transform(off + c, 0.0, Vector2(1.0, 0.35))
			draw_circle(Vector2.ZERO, 20.0 + 60.0 * k, Color(0.15, 0.02, 0.02, 0.3 + 0.35 * k))
			draw_arc(Vector2.ZERO, 80.0, 0.0, TAU, 32, Color(0.1, 0.02, 0.05, 0.8), 12.0, true)
			draw_arc(Vector2.ZERO, 80.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.3, 0.5 + 0.5 * k * blink), 6.0, true)
			draw_set_transform(off, 0.0, Vector2.ONE)

	## The meteors themselves, streaking down in the last moment.
	func _draw_meteor_fall(sh: Dictionary, t: float) -> void:
		var f := clampf((float(sh.t) - (float(sh.warn) - duel.HAIL_FALL)) / duel.HAIL_FALL, 0.0, 1.0)
		if f <= 0.0 or sh.fired:
			return
		for ln in sh.lanes:
			for i in 2:
				var x: float = duel.lane_x(int(ln)) + (-22.0 if i == 0 else 24.0)
				var ff := clampf((f - 0.12 * i) / (1.0 - 0.12 * i), 0.0, 1.0)
				var p := Vector2(x + (1.0 - ff) * 90.0, lerpf(-120.0, duel.inky_y() - 10.0, ff * ff))
				var r := 22.0 - i * 5.0
				UiKit.draw_glow(self, p, r * 3.4, Color(1.0, 0.4, 0.1, 0.6))
				var tail := PackedVector2Array([p + Vector2(-r, 0), p + Vector2(r * 3.0, -r * 5.0), p + Vector2(r, 0)])
				draw_colored_polygon(tail, Color(1.0, 0.5, 0.15, 0.85))
				draw_circle(p, r + 3.0, Color(0.3, 0.06, 0.04))
				draw_circle(p, r, Color("#ff6a1a"))
				draw_circle(p + Vector2(-r * 0.25, -r * 0.25), r * 0.5, Color("#ffe07a"))

	## Fire pillars: a red band warns down the lane, then columns of flame burst up along it.
	func _draw_pillar(sh: Dictionary, s: Vector2, off: Vector2) -> void:
		var k: float = duel.zone_k(sh)
		var blink := 0.5 + 0.5 * sin(duel.clock * (12.0 + k * 18.0))
		for ln in sh.lanes:
			var a0 := _lane_point(int(ln), 0.0, s)
			var b0 := _lane_point(int(ln), 1.0, s)
			if not sh.fired:
				draw_colored_polygon(PackedVector2Array([a0 + Vector2(-14, 0), a0 + Vector2(14, 0), b0 + Vector2(62, 20), b0 + Vector2(-62, 20)]),
					Color(1.0, 0.2, 0.1, 0.16 + 0.24 * k * blink))
				draw_polyline(PackedVector2Array([a0 + Vector2(-14, 0), b0 + Vector2(-62, 20)]), Color(1.0, 0.85, 0.3, 0.4 + 0.5 * k * blink), 4.0, true)
				draw_polyline(PackedVector2Array([a0 + Vector2(14, 0), b0 + Vector2(62, 20)]), Color(1.0, 0.85, 0.3, 0.4 + 0.5 * k * blink), 4.0, true)
				for j in 7:
					var u := j / 6.0
					UiKit.draw_glow(self, _lane_point(int(ln), u, s), lerpf(12.0, 34.0, u) * (0.6 + k), Color(1.0, 0.45, 0.1, 0.35 * k))
				continue
			var life := 1.0 - clampf((float(sh.t) - float(sh.warn)) / float(sh.active), 0.0, 1.0)
			for j in 7:
				var u2 := j / 6.0
				var p2 := _lane_point(int(ln), u2, s)
				var w := lerpf(16.0, 46.0, u2)
				_flame(p2, w, w * (5.0 + sin(duel.clock * 20.0 + j)) * life, life)

	## A potion's burning patch on the lane.
	func _draw_burn(sh: Dictionary, t: float) -> void:
		var life := 1.0 - clampf((float(sh.t) - float(sh.warn)) / float(sh.active), 0.0, 1.0)
		for ln in sh.lanes:
			_draw_lane_fire(duel.lane_x(int(ln)), t, life)

	## Flames burning on a lane at Inky's row (fading with life).
	func _draw_lane_fire(x: float, t: float, life: float) -> void:
		var y: float = duel.inky_y() + 20.0
		UiKit.draw_glow(self, Vector2(x, y - 30.0), 130.0, Color(1.0, 0.35, 0.08, 0.6 * life))
		for i in 5:
			var fx := x + (i - 2) * 26.0
			var h := (80.0 + 30.0 * sin(t * 14.0 + i * 1.9)) * (0.4 + 0.6 * life)
			_flame(Vector2(fx, y + absf(i - 2) * 8.0), 20.0, h, life)

	## A giant ice blade: centre, angle (pointing along it), length, width.
	func _blade(c: Vector2, ang: float, length: float, width: float, alpha: float, gold: bool) -> void:
		var d := Vector2.from_angle(ang)
		var n := d.orthogonal()
		var tip := c + d * length * 0.5
		var base := c - d * length * 0.32
		var fill := Color("#ffe9a8") if gold else Color("#d9f6ff")
		var facet := Color("#f0b43c") if gold else Color("#8fd8f5")
		UiKit.draw_glow(self, c, length * 0.55, Color(1.0, 0.85, 0.4, 0.35 * alpha) if gold else Color(0.6, 0.95, 1.0, 0.35 * alpha))
		var blade := PackedVector2Array([base + n * width * 0.5, tip, base - n * width * 0.5])
		draw_colored_polygon(blade, Color(fill, alpha))
		draw_colored_polygon(PackedVector2Array([base, tip, base - n * width * 0.5]), Color(facet, alpha))
		var o := blade.duplicate()
		o.append(blade[0])
		draw_polyline(o, Color(0.1, 0.17, 0.37, alpha), 4.0, true)
		draw_line(base + d * length * 0.05, tip - d * length * 0.08, Color(1, 1, 1, 0.7 * alpha), 3.0, true)
		# Guard and hilt.
		draw_line(base + n * width * 0.95, base - n * width * 0.95, Color(0.1, 0.17, 0.37, alpha), 12.0, true)
		draw_line(base + n * width * 0.9, base - n * width * 0.9, Color("#5fb8e8") if not gold else Color("#c9962e"), 7.0, true)
		var hilt := base - d * length * 0.18
		draw_line(base, hilt, Color(0.1, 0.17, 0.37, alpha), 12.0, true)
		draw_line(base, hilt, Color("#2b4f8f"), 6.0, true)
		draw_circle(hilt, width * 0.22, Color("#bfefff") if not gold else Color("#ffd86b"))

	## The sweeping sword: its warning arc and timing ring, the blade crossing the lanes,
	## or (parried perfectly) spinning back into the boss.
	func _draw_sword(sw: Dictionary, s: Vector2, t: float) -> void:
		if float(sw.t) < 0.0:
			return
		var iy: float = duel.inky_y()
		var row := iy - 40.0
		match String(sw.state):
			"swing":
				var warn: float = sw.warn
				var k: float = clampf(float(sw.t) / warn, 0.0, 1.0)
				var dir: float = sw.dir
				if float(sw.t) < warn:
					# Where it will cut: a glowing arc across all the lanes, arrows showing the way.
					var pts := PackedVector2Array()
					for j in 21:
						var u := j / 20.0
						pts.append(Vector2(lerpf(-20.0, s.x + 20.0, u), row - sin(u * PI) * 40.0))
					var blink := 0.5 + 0.5 * sin(t * (10.0 + 20.0 * k))
					draw_polyline(pts, Color(0.1, 0.12, 0.3, 0.35 + 0.35 * k), 16.0 + 10.0 * k, true)
					draw_polyline(pts, Color(1.0, 0.8, 0.25, 0.45 + 0.5 * k * blink), 9.0 + 8.0 * k, true)
					draw_polyline(pts, Color(1, 1, 1, 0.4 + 0.5 * k), 3.0, true)
					for j in 5:
						var ax := s.x * (0.1 + 0.2 * j)
						var ay := row - sin((ax + 20.0) / (s.x + 40.0) * PI) * 40.0 - 40.0
						var off2 := fposmod(t * 3.0 + j * 0.2, 1.0) * 30.0 * dir
						var a := Vector2(ax + off2, ay)
						draw_polyline(PackedVector2Array([a + Vector2(-14 * dir, -14), a, a + Vector2(-14 * dir, 14)]),
							Color(0.1, 0.12, 0.3, 0.8 * k), 11.0, true)
						draw_polyline(PackedVector2Array([a + Vector2(-14 * dir, -14), a, a + Vector2(-14 * dir, 14)]),
							Color(1.0, 0.85, 0.35, 0.9 * k), 6.0, true)
					# The blade waits at the edge, ready.
					var e: Vector2 = duel.sword_ends(sw)
					var wx := e.x + dir * (60.0 + 110.0 * k)
					_blade(Vector2(wx, row - 90.0), PI * 0.5 + dir * 0.35, 330.0, 56.0, 0.4 + 0.6 * k, sw.get("fire", false))
				else:
					var x: float = duel.sword_x(sw)
					var sk := 1.0 - clampf((float(sw.t) - warn - float(sw.sweep)) / 0.25, 0.0, 1.0)
					var hot: bool = sw.get("fire", false)
					for g in 4:
						_blade(Vector2(x - dir * g * 46.0, row - 70.0), PI * 0.5 + dir * 0.5, 360.0, 60.0, (0.18 - g * 0.04) * sk, hot)
					_blade(Vector2(x, row - 70.0), PI * 0.5 + dir * 0.5, 360.0, 60.0, sk, hot)
					if hot:
						for g2 in 6:
							_flame(Vector2(x - dir * g2 * 40.0, row + 10.0), 18.0, 70.0 - g2 * 8.0, sk * (1.0 - g2 * 0.14))
					draw_line(Vector2(x - dir * 260.0, row), Vector2(x, row), Color(1, 1, 1, 0.5 * sk), 8.0, true)
				# The timing ring on Inky: parry as it closes.
				if not sw.resolved:
					var left: float = duel.sword_arrive(sw, duel.lane) - float(sw.t)
					var rr := 40.0 + clampf(left, 0.0, 1.5) * 110.0
					var good: bool = left <= duel.GOOD
					draw_arc(Vector2(duel.inky_x, iy - 30.0), rr, 0.0, TAU, 40, Color(0.1, 0.12, 0.3, 0.6), 9.0, true)
					draw_arc(Vector2(duel.inky_x, iy - 30.0), rr, 0.0, TAU, 40,
						Color(1.0, 0.8, 0.25, 0.95) if good else Color(0.85, 0.97, 1.0, 0.9), 5.0, true)
			"reflect":
				var k2 := clampf(float(sw.back_t) / 0.6, 0.0, 1.0)
				var to: Vector2 = duel.boss_pos() + Vector2(0, -140)
				var p: Vector2 = (sw.from as Vector2).lerp(to, k2 * k2) + Vector2(0, -sin(k2 * PI) * 160.0)
				var spin: float = float(sw.spin) + k2 * TAU * 3.0
				for g in 5:
					var pg: Vector2 = (sw.from as Vector2).lerp(to, maxf(0.0, k2 - g * 0.05) ** 2) + Vector2(0, -sin(maxf(0.0, k2 - g * 0.05) * PI) * 160.0)
					_blade(pg, spin - g * 0.5, 300.0 * (1.0 - 0.4 * k2), 50.0, 0.2 - g * 0.035, true)
				_blade(p, spin, 300.0 * (1.0 - 0.4 * k2), 50.0, 1.0, true)

	## Absolute Zero charging: frost creeps up every lane but one, which glows warm and safe.
	func _draw_ult(s: Vector2, t: float, off: Vector2) -> void:
		var k: float = clampf(duel.ult_t / duel.ULT_TIME, 0.0, 1.0)
		draw_rect(Rect2(Vector2(-40, -40), s + Vector2(80, 80)), Color(0.78, 0.92, 1.0, 0.55 * k))
		for ln in duel.lanes:
			var x: float = duel.lane_x(ln)
			if ln == duel.safe_lane:
				var beat := 0.5 + 0.5 * sin(t * 6.0)
				var top_y: float = duel.boss_pos().y
				draw_rect(Rect2(Vector2(x - 62.0, top_y), Vector2(124.0, s.y - top_y)), Color(1.0, 0.7, 0.2, 0.35 + 0.2 * beat))
				draw_rect(Rect2(Vector2(x - 26.0, top_y), Vector2(52.0, s.y - top_y)), Color(1.0, 0.95, 0.7, 0.45 + 0.2 * beat))
				draw_line(Vector2(x - 62.0, top_y), Vector2(x - 62.0, s.y), Color(1.0, 0.85, 0.4, 0.9), 4.0)
				draw_line(Vector2(x + 62.0, top_y), Vector2(x + 62.0, s.y), Color(1.0, 0.85, 0.4, 0.9), 4.0)
				UiKit.draw_glow(self, Vector2(x, duel.inky_y()), 170.0, Color(1.0, 0.8, 0.35, 0.7 + 0.3 * beat))
				for j in 4:
					var fy := fposmod(t * 160.0 + j * 140.0, s.y - top_y) + top_y
					draw_circle(Vector2(x + sin(t * 3.0 + j) * 30.0, s.y - (fy - top_y)), 5.0, Color(1.0, 0.9, 0.5, 0.9))
				continue
			# Ice growing up the lane towards Inky's row.
			var grow := k * 1.1
			for j in 9:
				var u := j / 8.0
				if u > grow:
					break
				var y := lerpf(duel.inky_y() + 60.0, duel.boss_pos().y, u)
				var sz := lerpf(46.0, 16.0, u)
				_crystal(Vector2(x + sin(j * 2.1 + ln) * 18.0, y), Vector2.UP.rotated(sin(j + ln) * 0.4), sz * 1.8, sz * 0.7,
					Color(0.9, 0.98, 1.0, 0.95), Color(0.45, 0.75, 0.95, 0.95))
			draw_rect(Rect2(Vector2(x - 60.0, 0.0), Vector2(120.0, s.y)), Color(0.6, 0.85, 1.0, 0.12 * k))

	## A floating ink heart (catch it to heal).
	func _draw_heart_pickup(p: Vector2, t: float) -> void:
		UiKit.draw_glow(self, p, 60.0, Color(1.0, 0.45, 0.6, 0.55 + 0.2 * sin(t * 6.0)))
		var pts := PackedVector2Array()
		for i in 28:
			var a := i * TAU / 28.0
			pts.append(p + Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))) * 1.6)
		draw_colored_polygon(pts, Color("#ff4d7a"))
		var o := pts.duplicate()
		o.append(pts[0])
		draw_polyline(o, Color.WHITE, 4.0, true)
		draw_circle(p + Vector2(-9, -9), 5.0, Color(1, 1, 1, 0.6))
		for i in 3:
			var a2 := t * 3.0 + i * TAU / 3.0
			UiKit.draw_star(self, p + Vector2(cos(a2), sin(a2)) * 40.0, 6.0, Color("#ffd86b"))

	## A giant snowball, rolling and growing as it comes.
	func _draw_snowball(p: Vector2, r: float, red: bool, t: float, spin: float) -> void:
		draw_set_transform(Vector2(p.x, duel.inky_y() + 26.0), 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, r * 1.05, Color(0, 0, 0, 0.18))
		draw_set_transform_matrix(Transform2D.IDENTITY)
		if red:
			UiKit.draw_glow(self, p, r * 2.4, Color(1.0, 0.15, 0.15, 0.6 + 0.3 * sin(t * 14.0)))
		draw_circle(p, r + 4.0, Color("#1b2b5e"))
		draw_circle(p, r, Color("#f4fbff"))
		draw_circle(p + Vector2(r * 0.18, r * 0.2), r * 0.82, Color("#d6ecfa"))
		draw_circle(p + Vector2(-r * 0.12, -r * 0.14), r * 0.7, Color("#ffffff"))
		# Lumps of snow turning as it rolls.
		var roll := spin + t * 7.0
		for i in 6:
			var a := roll + i * TAU / 6.0
			var q := p + Vector2(cos(a) * r * 0.62, sin(a) * r * 0.62 * 0.8)
			if sin(a) > -0.3:
				draw_circle(q, r * 0.16, Color("#c3e1f5") if not red else Color("#ffb3b3"))
		if red:
			for i in 3:
				var a3 := roll + i * 2.1
				draw_line(p + Vector2(cos(a3), sin(a3)) * r * 0.8, p, Color("#ff3b3b"), 4.0, true)

	## Flower petals drifting across the meadow arena.
	func _draw_petals(s: Vector2, t: float) -> void:
		for i in 16:
			var seed := float(i) * 9.13
			var x := fposmod(seed * 53.0 + t * (40.0 + fmod(seed, 30.0)), s.x + 60.0) - 30.0
			var y := fposmod(seed * 77.0 + t * (60.0 + fmod(seed * 3.0, 40.0)), s.y + 60.0) - 30.0
			x += sin(t * 1.5 + seed) * 20.0
			var a := t * (2.0 + fmod(seed, 2.0)) + seed
			var col := Color("#ffb3c8") if i % 3 else Color("#fff0a0")
			draw_set_transform(Vector2(x, y), a, Vector2(1.0, 0.45 + 0.4 * absf(sin(a))))
			draw_circle(Vector2.ZERO, 5.0 + fmod(seed, 3.0), Color(col, 0.75))
			draw_set_transform_matrix(Transform2D.IDENTITY)

	## Rushing lines pointing at the boss during a critical hit.
	func _draw_speed_lines(s: Vector2, t: float) -> void:
		var target: Vector2 = duel.boss_pos() + Vector2(0, -120)
		for i in 22:
			var a := float(i) * 2.399 + floorf(t * 20.0) * 0.7
			var d := Vector2.from_angle(a)
			var r0 := s.y * (0.35 + fmod(float(i) * 0.37, 0.3))
			draw_line(target + d * r0, target + d * (r0 + 160.0), Color(1, 1, 1, 0.35), 3.0)

	## Shimmering aurora ribbons over the ice arena.
	func _draw_aurora(s: Vector2, t: float) -> void:
		var fade: float = 1.0 - 0.7 * clampf((duel.storm - 0.3) / 0.7, 0.0, 1.0)
		var cols := [Color(0.4, 1.0, 0.75), Color(0.45, 0.8, 1.0), Color(0.75, 0.55, 1.0)]
		for i in 3:
			var pts := PackedVector2Array()
			for k in 25:
				var x := -20.0 + k * (s.x + 40.0) / 24.0
				pts.append(Vector2(x, 50.0 + i * 34.0 + sin(x * 0.011 + t * 0.6 + i * 1.7) * 26.0 + sin(x * 0.03 + t) * 8.0))
			draw_polyline(pts, Color(cols[i], 0.16 * fade), 26.0, true)
			draw_polyline(pts, Color(cols[i], 0.28 * fade), 6.0, true)

	## Icy mountains on the horizon.
	func _draw_peaks(s: Vector2, horizon: float) -> void:
		var peaks := [[0.0, 80.0], [0.16, 120.0], [0.34, 70.0], [0.62, 110.0], [0.82, 140.0], [1.0, 90.0]]
		for pk in peaks:
			var x: float = s.x * float(pk[0])
			var h: float = pk[1]
			var base := horizon + 6.0
			draw_colored_polygon(PackedVector2Array([Vector2(x - h * 0.9, base), Vector2(x, base - h), Vector2(x + h * 0.9, base)]),
				Color("#3d6fa8"))
			draw_colored_polygon(PackedVector2Array([Vector2(x - h * 0.3, base - h * 0.66), Vector2(x, base - h),
				Vector2(x + h * 0.3, base - h * 0.66), Vector2(x + h * 0.1, base - h * 0.58), Vector2(x - h * 0.08, base - h * 0.64)]),
				Color("#e6f6ff"))

	## Falling snow (layer 1 = behind the action).
	func _draw_snow(s: Vector2, t: float, n: int, layer: float) -> void:
		var wind: float = 40.0 + 260.0 * duel.storm
		for i in n:
			var seed := float(i) * 7.31 + layer * 3.3
			var speed := 50.0 + fmod(seed * 13.0, 60.0)
			var x := fposmod(seed * 97.0 + t * wind * (0.6 + fmod(seed, 0.5)) + sin(t + seed) * 20.0, s.x + 40.0) - 20.0
			var y := fposmod(seed * 53.0 + t * speed * (1.0 + duel.storm), s.y + 40.0) - 20.0
			draw_circle(Vector2(x, y), 1.6 + fmod(seed * 3.0, 2.4), Color(1, 1, 1, 0.75))

	## A small faceted ice crystal pointing along d.
	func _crystal(p: Vector2, d: Vector2, length: float, width: float, fill: Color, facet: Color) -> void:
		var n := d.orthogonal()
		var tip := p + d * length * 0.6
		var tail := p - d * length * 0.4
		var a := p + n * width * 0.5
		var b := p - n * width * 0.5
		draw_colored_polygon(PackedVector2Array([tip, a, tail, b]), fill)
		draw_colored_polygon(PackedVector2Array([tip, a, tail]), facet)

	func _draw_ball(sh: Dictionary) -> void:
		var p: Vector2 = duel.ball_pos(sh)
		var k := clampf(float(sh.t) / float(sh.travel), 0.0, 1.0) if sh.state == "fly" else 1.0
		var red: bool = sh.red
		var kind := String(sh.kind)
		var big := 1.35 if red and kind == "stone" else (1.3 if kind == "spear" else 1.0)
		var r := lerpf(14.0, 34.0, k) * big
		var t: float = duel.clock
		var ice := kind in ["shard", "knife", "spear"]
		# A ribbon trail through where it has been.
		var trail: Array = sh.get("trail", [])
		if trail.size() >= 2:
			var tc := Color("#ff5050") if red else (Color("#ffb347") if kind in duel.FIRE_KINDS else \
				(Color("#7fd6ff") if kind == "orb" or ice else Color("#cfc7da")))
			if sh.state == "reflect":
				tc = Color("#ffc93c")
			for i in range(trail.size() - 1):
				var u := float(i + 1) / trail.size()
				draw_line(trail[i], trail[i + 1], Color(tc, 0.45 * u), r * (0.25 + 1.1 * u) * (0.6 if kind == "knife" else 1.0), true)
		if red:
			var pulse := 0.5 + 0.5 * sin(t * 14.0)
			UiKit.draw_glow(self, p, r * 3.2, Color(1.0, 0.15, 0.15, 0.55 + 0.35 * pulse))
		if sh.state == "reflect":
			UiKit.draw_glow(self, p, r * 3.0, Color(1, 0.85, 0.3, 0.7))
		if kind == "snowball":
			_draw_snowball(p, lerpf(22.0, 70.0, k), red and sh.state == "fly", t, float(sh.spin))
			return
		if kind in ["fireball", "slash", "bat", "potion", "dragonball"]:
			_draw_fire(sh, p, r, red and sh.state == "fly", t)
			return
		if ice:
			_draw_ice(sh, p, r, red, t)
			return
		if kind == "orb":
			var oc := Color("#ff3b3b") if red else Color("#2f6fe4")
			draw_circle(p, r, oc.darkened(0.4))
			draw_circle(p, r * 0.82, oc)
			draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.3, Color(1, 1, 1, 0.6))
			for i in 4:
				var a := t * 6.0 + i * TAU / 4.0
				draw_circle(p + Vector2(cos(a), sin(a)) * r * 1.15, r * 0.14, Color(oc.lightened(0.4), 0.8))
			return
		var col := Color("#8a7f9a")
		if red:
			col = Color("#b8322f")
		if sh.state == "reflect":
			col = Color("#ffc93c")
		var pts := PackedVector2Array()
		for i in 9:
			var a2 := float(sh.spin) + t * 4.0 + i * TAU / 9.0
			pts.append(p + Vector2(cos(a2), sin(a2)) * r * (0.82 + 0.18 * sin(i * 2.3)))
		draw_colored_polygon(pts, col)
		var o := pts.duplicate()
		o.append(pts[0])
		draw_polyline(o, Color("#2a2350"), 4.0, true)
		if red:
			# Glowing cracks: this one can't be parried.
			var a3 := float(sh.spin) + t * 4.0
			draw_line(p + Vector2(cos(a3), sin(a3)) * r * 0.7, p, Color("#ffd23f"), 3.0, true)
			draw_line(p, p + Vector2(cos(a3 + 2.2), sin(a3 + 2.2)) * r * 0.6, Color("#ffd23f"), 3.0, true)
			draw_line(p, p + Vector2(cos(a3 + 4.0), sin(a3 + 4.0)) * r * 0.5, Color("#ffd23f"), 3.0, true)
		else:
			draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.2, Color(1, 1, 1, 0.35))

	## Ice shards, knives and spears: faceted crystals flying point-first.
	func _draw_ice(sh: Dictionary, p: Vector2, r: float, red: bool, t: float) -> void:
		var kind := String(sh.kind)
		var d := Vector2.DOWN
		if sh.state == "fly":
			d = (Vector2(float(sh.x), duel.inky_y() - 30.0) - p).normalized() if p.distance_to(Vector2(float(sh.x), duel.inky_y() - 30.0)) > 4.0 else Vector2.DOWN
			if kind == "shard":
				d = d.rotated(sin(t * 9.0 + float(sh.spin)) * 0.25)
		else:
			d = Vector2.from_angle(float(sh.spin) + float(sh.back_t) * 18.0)
		var length := r * (2.1 if kind == "shard" else (2.8 if kind == "knife" else 4.4))
		var width := r * (0.9 if kind == "shard" else (0.45 if kind == "knife" else 0.75))
		var fill := Color("#d9f6ff")
		var facet := Color("#7fd0f5")
		var line := Color("#1b2b5e")
		if red:
			fill = Color("#ff9a9a")
			facet = Color("#ff3b3b")
			line = Color("#5a0f1a")
		if sh.state == "reflect":
			fill = Color("#ffe9a6")
			facet = Color("#ffc93c")
		var n := d.orthogonal()
		var tip := p + d * length * 0.62
		var tail := p - d * length * 0.38
		if kind == "knife":
			# Blade, crossguard and a little handle.
			var guard := p - d * length * 0.12
			var blade := PackedVector2Array([tip, guard + n * width * 0.5, guard - n * width * 0.5])
			draw_colored_polygon(blade, fill)
			draw_colored_polygon(PackedVector2Array([tip, guard + n * width * 0.5, guard]), facet)
			var ob := blade.duplicate()
			ob.append(blade[0])
			draw_polyline(ob, line, 3.0, true)
			draw_line(guard + n * width * 0.95, guard - n * width * 0.95, line, 5.0, true)
			draw_line(guard, tail, Color("#2b4f8f") if not red else Color("#7a1f2a"), 6.0, true)
			return
		var pts := PackedVector2Array([tip, p + n * width * 0.5, tail, p - n * width * 0.5])
		draw_colored_polygon(pts, fill)
		draw_colored_polygon(PackedVector2Array([tip, p + n * width * 0.5, tail]), facet)
		var o := pts.duplicate()
		o.append(pts[0])
		draw_polyline(o, line, 3.5, true)
		draw_line(tip, tail, Color(1, 1, 1, 0.55), 2.0, true)
		if kind == "spear":
			# Frost rings spinning round the spear.
			for i in 2:
				var c := p - d * length * (0.05 + i * 0.18)
				draw_set_transform(c, d.angle(), Vector2(0.35, 1.0))
				draw_arc(Vector2.ZERO, width * 1.2, t * 8.0, t * 8.0 + PI * 1.5, 16, Color(facet, 0.8), 3.0, true)
				draw_set_transform_matrix(Transform2D.IDENTITY)
		if sh.get("seek", false) and sh.state == "fly":
			if not sh.locked:
				var pulse := 0.5 + 0.5 * sin(t * 16.0)
				draw_arc(p, r * 1.4, 0.0, TAU, 24, Color(0.7, 0.55, 1.0, 0.5 + 0.4 * pulse), 4.0, true)
			else:
				draw_arc(p, r * 1.2, 0.0, TAU, 24, Color(1, 1, 1, 0.6), 3.0, true)

	func _draw_laser(sh: Dictionary, s: Vector2) -> void:
		var x: float = duel.lane_x(int(sh.lane))
		var bp: Vector2 = duel.staff_pos()
		if not sh.fired:
			var k := float(sh.t) / float(sh.warn)
			var blink := 0.5 + 0.5 * sin(duel.clock * (10.0 + k * 20.0))
			draw_rect(Rect2(Vector2(x - 60.0, bp.y), Vector2(120.0, s.y - bp.y)), Color(1.0, 0.15, 0.2, 0.12 + 0.2 * k * blink))
			draw_line(Vector2(x, bp.y), Vector2(x, s.y), Color(1, 0.3, 0.3, 0.6 * blink), 3.0)
			UiKit.draw_glow(self, bp, 60.0 + 60.0 * k, Color(1, 0.2, 0.2, 0.7 * k))
		else:
			var fade := 1.0 - clampf((float(sh.t) - float(sh.warn)) / duel.LASER_ON, 0.0, 1.0)
			draw_rect(Rect2(Vector2(x - 50.0, bp.y), Vector2(100.0, s.y)), Color(1.0, 0.2, 0.25, 0.75 * fade))
			draw_rect(Rect2(Vector2(x - 20.0, bp.y), Vector2(40.0, s.y)), Color(1, 0.95, 0.9, 0.9 * fade))
			UiKit.draw_glow(self, Vector2(x, duel.inky_y() + 20.0), 120.0, Color(1, 0.3, 0.3, 0.6 * fade))

	## Where a lane runs on the ground, from the boss's feet (u = 0) to Inky's row (u = 1).
	func _lane_point(ln: int, u: float, s: Vector2) -> Vector2:
		var bp: Vector2 = duel.boss_pos()
		var a := Vector2(bp.x + (duel.lane_x(ln) - s.x * 0.5) * 0.35, bp.y + 4.0)
		var b := Vector2(duel.lane_x(ln), duel.inky_y() + 30.0)
		return a.lerp(b, u)

	## A quake: red cracks split the lanes, then ice spikes burst up racing towards Inky.
	func _draw_quake(sh: Dictionary, s: Vector2, off: Vector2) -> void:
		var t: float = sh.t
		var warn: float = sh.warn
		var k: float = duel.zone_k(sh)
		var run := clampf((t - (warn - duel.QUAKE_RUN)) / duel.QUAKE_RUN, 0.0, 1.0)
		var blink := 0.5 + 0.5 * sin(duel.clock * (12.0 + k * 18.0))
		for ln in sh.lanes:
			# Red danger band along the lane.
			var a0 := _lane_point(int(ln), 0.0, s)
			var b0 := _lane_point(int(ln), 1.0, s)
			draw_colored_polygon(PackedVector2Array([a0 + Vector2(-14, 0), a0 + Vector2(14, 0), b0 + Vector2(62, 20), b0 + Vector2(-62, 20)]),
				Color(1.0, 0.15, 0.2, 0.1 + 0.18 * k * blink))
			# The crack.
			var pts := PackedVector2Array()
			for j in 15:
				var u := j / 14.0
				var p := _lane_point(int(ln), u, s)
				pts.append(p + Vector2((6.0 + 16.0 * u) * (1.0 if j % 2 == 0 else -1.0), 0.0))
			draw_polyline(pts, Color(1.0, 0.25, 0.25, 0.4 + 0.5 * k), 2.0 + 6.0 * k, true)
			draw_polyline(pts, Color(1.0, 0.85, 0.85, 0.5 * k * blink), 1.5 + 2.0 * k, true)
			# Spikes bursting up behind the racing front.
			if run > 0.0:
				for j in 11:
					var u2 := j / 10.0
					if u2 > run:
						break
					var p2 := _lane_point(int(ln), u2, s)
					var sz := lerpf(14.0, 52.0, u2)
					var grow := clampf((run - u2) * 6.0, 0.0, 1.0)
					var h := sz * 1.7 * grow
					var spike := PackedVector2Array([p2 + Vector2(-sz * 0.45, 0), p2 + Vector2(sz * 0.1 * (1.0 if j % 2 else -1.0), -h),
						p2 + Vector2(sz * 0.45, 0)])
					UiKit.draw_glow(self, p2 + Vector2(0, -h * 0.5), sz * 1.2, Color(1.0, 0.2, 0.2, 0.35 * grow))
					draw_colored_polygon(spike, Color("#d9f6ff"))
					draw_colored_polygon(PackedVector2Array([spike[0], spike[1], p2]), Color("#8fd8f5"))
					var o := spike.duplicate()
					o.append(spike[0])
					draw_polyline(o, Color("#ff3b3b"), 3.0, true)

	## Hail: a red shadow grows where the icicles will land.
	func _draw_hail_ground(sh: Dictionary, s: Vector2, off: Vector2) -> void:
		var k: float = duel.zone_k(sh)
		var blink := 0.5 + 0.5 * sin(duel.clock * (10.0 + k * 20.0))
		for ln in sh.lanes:
			var x: float = duel.lane_x(int(ln))
			draw_rect(Rect2(Vector2(x - 64.0, 0.0), Vector2(128.0, duel.inky_y() + 40.0)), Color(1.0, 0.15, 0.2, 0.05 + 0.12 * k * blink))
			var c := Vector2(x, duel.inky_y() + 26.0)
			draw_set_transform(off + c, 0.0, Vector2(1.0, 0.35))
			draw_circle(Vector2.ZERO, 20.0 + 60.0 * k, Color(0.05, 0.1, 0.25, 0.15 + 0.3 * k))
			draw_arc(Vector2.ZERO, 80.0, 0.0, TAU, 32, Color(1.0, 0.25, 0.25, 0.3 + 0.6 * k * blink), 6.0, true)
			draw_set_transform(off, 0.0, Vector2.ONE)

	## Hail: the icicles themselves, dropping in the last moment.
	func _draw_hail_fall(sh: Dictionary) -> void:
		var t: float = sh.t
		var warn: float = sh.warn
		var f := clampf((t - (warn - duel.HAIL_FALL)) / duel.HAIL_FALL, 0.0, 1.0)
		if f <= 0.0 or sh.fired:
			return
		for ln in sh.lanes:
			for i in 2:
				var x: float = duel.lane_x(int(ln)) + (-26.0 if i == 0 else 22.0)
				var lag := 0.12 * i
				var ff := clampf((f - lag) / (1.0 - lag), 0.0, 1.0)
				var y := lerpf(-120.0, duel.inky_y() - 10.0, ff * ff)
				var h := 96.0 - i * 20.0
				var w := 30.0 - i * 6.0
				var pts := PackedVector2Array([Vector2(x - w * 0.5, y - h), Vector2(x + w * 0.5, y - h), Vector2(x, y)])
				UiKit.draw_glow(self, Vector2(x, y - h * 0.5), h * 0.8, Color(1, 0.2, 0.2, 0.45))
				draw_colored_polygon(pts, Color("#d9f6ff"))
				draw_colored_polygon(PackedVector2Array([pts[0], Vector2(x, y - h), pts[2]]), Color("#8fd8f5"))
				var o := pts.duplicate()
				o.append(pts[0])
				draw_polyline(o, Color("#ff3b3b"), 3.0, true)


## Drawn in front of Inky: his brush blade, the ice block when frozen and the blizzard's near snow.
class DuelFront:
	extends Node2D

	var duel

	## The impact frame: a flash over the screen, speed lines bursting out and a ring.
	func _draw_impact(s: Vector2) -> void:
		var im: Dictionary = duel.impact
		if im.is_empty():
			return
		var k := clampf(float(im.t) / 0.3, 0.0, 1.0)
		var c: Vector2 = im.pos
		var col: Color = im.col
		var sz: float = im.size
		var a := 1.0 - k
		if k < 0.35:
			draw_rect(Rect2(Vector2(-200, -200), s + Vector2(400, 400)), Color(col.lerp(Color.WHITE, 0.6), 0.22 * (1.0 - k / 0.35)))
		for i in 16:
			var ang := i * TAU / 16.0 + float(i % 3) * 0.13
			var r0 := (80.0 + 240.0 * k) * sz
			var r1 := r0 + (90.0 + 50.0 * float(i % 2)) * sz * (1.0 - k)
			draw_line(c + Vector2.from_angle(ang) * r0, c + Vector2.from_angle(ang) * r1, Color(col.lerp(Color.WHITE, 0.5), a), 5.0 * a + 1.0, true)
		draw_arc(c, (70.0 + 160.0 * k) * sz, 0.0, TAU, 40, Color(Color.WHITE, a * 0.9), 6.0 * a + 1.0, true)
		draw_arc(c, (60.0 + 110.0 * k) * sz, 0.0, TAU, 40, Color(col, a * 0.8), 4.0 * a + 1.0, true)

	## Inky's weapon: an ink-brush blade held at his side - a wooden shaft, a gold band and a
	## blade of ink. It swings through an arc every time he parries (gold on a perfect one).
	func _draw_brush(t: float) -> void:
		var inky: Node2D = duel.inky
		if inky == null:
			return
		var sc: float = inky.scale.x
		var pivot := inky.position + Vector2(24.0, -8.0) * sc
		var ang := -1.05 + sin(t * 3.0) * 0.06 + inky.rotation
		var swing: float = duel.slash_t
		var perfect: bool = duel.slash_perfect
		if swing >= 0.0:
			var k := clampf(swing / 0.2, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - k, 3.0)
			ang = lerpf(-2.7, -0.15, e)
			# The swing's smear.
			var gc := Shop.brush_glow(duel.brush_id) if perfect or duel.brush_id != "brush_ink" else Color(0.6, 0.75, 1.0)
			for g in 4:
				var ga := lerpf(-2.7, -0.15, maxf(0.0, e - g * 0.1))
				var gd := Vector2.from_angle(ga)
				draw_line(pivot + gd * 30.0 * sc, pivot + gd * 64.0 * sc, Color(gc, 0.3 - g * 0.06), 14.0 * sc, true)
		Shop.draw_brush(self, pivot, ang, sc, duel.brush_id, t, perfect and swing >= 0.0)

	func _draw() -> void:
		var s: Vector2 = duel.size()
		var t: float = duel.clock
		if duel.state != duel.State.FINALE and duel.state != duel.State.REVIVE and duel.state != duel.State.LOST \
				and duel.state != duel.State.INTRO:
			_draw_brush(t)
		_draw_impact(s)
		if duel.frozen > 0.0:
			var c := Vector2(duel.inky_x, duel.inky_y() - 18.0)
			var k: float = clampf(duel.frozen / 0.15, 0.0, 1.0)
			var pts := PackedVector2Array()
			for i in 6:
				var a := i * TAU / 6.0 + PI / 6.0
				pts.append(c + Vector2(cos(a) * 58.0, sin(a) * 72.0) * k)
			draw_colored_polygon(pts, Color(0.75, 0.93, 1.0, 0.55))
			var o := pts.duplicate()
			o.append(pts[0])
			draw_polyline(o, Color("#1b2b5e"), 4.0, true)
			draw_line(c + Vector2(-30, -44) * k, c + Vector2(-8, -56) * k, Color(1, 1, 1, 0.85), 5.0, true)
			draw_line(c + Vector2(24, 20) * k, c + Vector2(36, 4) * k, Color(1, 1, 1, 0.6), 4.0, true)
		if not duel.gust.is_empty():
			# The gust coming: streaks of wind rushing across the screen.
			var gd: float = duel.gust.dir
			var gk: float = 1.0 - clampf(float(duel.gust.t) / duel.GUST_WARN, 0.0, 1.0)
			for i in 14:
				var seed3 := float(i) * 17.3
				var gx := fposmod(seed3 * 53.0 + t * 1400.0 * gd, s.x + 400.0) - 200.0
				var gy := fposmod(seed3 * 41.0, s.y)
				draw_line(Vector2(gx, gy), Vector2(gx - gd * (120.0 + 100.0 * gk), gy + 6.0), Color(1, 1, 1, 0.25 + 0.4 * gk), 3.0, true)
		if duel.is_fire() and duel.phase == 2:
			# Inferno: ash drifting down in front of everything.
			for i in 22:
				var seed4 := float(i) * 13.1
				var ax := fposmod(seed4 * 61.0 + sin(t * 0.8 + seed4) * 40.0, s.x)
				var ay := fposmod(seed4 * 47.0 + t * (60.0 + fmod(seed4, 40.0)), s.y + 40.0) - 20.0
				draw_circle(Vector2(ax, ay), 2.0 + fmod(seed4, 2.5), Color(0.35, 0.3, 0.3, 0.6))
		if duel.is_ice() and duel.storm > 0.5:
			var st: float = (duel.storm - 0.5) * 2.0
			var wind := 420.0
			for i in int(26.0 * st):
				var seed := float(i) * 11.7
				var x := fposmod(seed * 89.0 + t * wind * (0.8 + fmod(seed, 0.4)), s.x + 80.0) - 40.0
				var y := fposmod(seed * 61.0 + t * 160.0, s.y + 40.0) - 20.0
				draw_circle(Vector2(x, y), 3.0 + fmod(seed, 3.0), Color(1, 1, 1, 0.8 * st))
			for i in int(8.0 * st):
				var seed2 := float(i) * 23.1
				var x2 := fposmod(seed2 * 71.0 + t * 900.0, s.x + 300.0) - 150.0
				var y2 := fposmod(seed2 * 37.0, s.y)
				draw_line(Vector2(x2, y2), Vector2(x2 + 120.0, y2 + 18.0), Color(1, 1, 1, 0.22 * st), 2.0, true)
