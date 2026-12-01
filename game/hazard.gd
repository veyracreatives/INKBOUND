class_name Hazard
extends RefCounted
## BLOT: a spiky ink blob. Touching it ends the run. Some drift back and forth (move).
## ERASER: patrols a visible rail, erases any ink it touches and ends the run on contact.
## SPINNER: two blots on a rotating arm around a pivot. Touching a blot ends the run.
## PLANE: a paper plane that swoops across the gap now and then and cuts the ink it
##        crosses (it never hurts Inky, but the road has to be redrawn). In the galaxy it
##        is a comet instead (look = "comet").
## World hazards, one for each of the later worlds:
## GUMDROP (Candy Clouds): a jelly sweet that swells and shrinks; hits when it's big.
## GHOST (Haunted Sketchbook): drifts and fades in and out; only solid while you can see it.
## GEAR (Clockwork Town): a spinning cog that chews up any ink touching its teeth.
## BOLT (Thunder Skies): a storm cloud that crackles, then strikes a column of lightning
##        that burns away the ink under it and hurts while it flashes.
## PLANET (Starlight Galaxy): a little planet with moons orbiting it at different speeds.

enum Type { BLOT, ERASER, SPINNER, PLANE, GUMDROP, GHOST, GEAR, BOLT, PLANET }

## Ghost cycle (seconds): solid, fading out, gone, fading back in.
const GHOST_SOLID := 2.2
const GHOST_FADE := 0.55
const GHOST_GONE := 1.5
## Lightning cycle: resting, crackling (the warning), striking.
const BOLT_REST := 1.9
const BOLT_CHARGE := 1.15
const BOLT_STRIKE := 0.32

var type := Type.BLOT
var pos := Vector2.ZERO
var radius := 32.0
var size := Vector2(84, 46)
var x_min := 0.0
var x_max := 0.0
var speed := 0.0
var phase := 0.0
var dir := 1.0
## Drifting blot: home position and how far it swings (0 = still).
var home := Vector2.ZERO
var move := Vector2.ZERO
## Spinner: arm length (pivot to each blot).
var arm := 0.0
## Plane: seconds flying across, seconds resting off screen, and the clock.
var fly_time := 1.6
var rest := 2.0
var clock := 0.0
## Shown once per hazard ("CLOSE ONE!").
var near_done := false
## Bolt/ghost: was it striking / solid last frame (so its sound plays once each time).
var cue := false
## How a plane looks ("" paper plane, "comet").
var look := ""
## Planet: its moons, each {"arm", "r", "speed", "phase"}.
var moons: Array = []
## Bolt: how far the lightning reaches below the cloud.
var reach := 260.0


func update(delta: float) -> void:
	match type:
		Type.ERASER:
			var span := maxf(1.0, x_max - x_min)
			phase += dir * speed * delta / span
			if phase > 1.0:
				phase = 1.0
				dir = -1.0
			elif phase < 0.0:
				phase = 0.0
				dir = 1.0
			pos.x = lerpf(x_min, x_max, smoothstep(0.0, 1.0, phase))
		Type.BLOT:
			if move != Vector2.ZERO:
				phase += speed * delta
				pos = home + move * sin(phase)
		Type.SPINNER:
			phase += speed * delta
		Type.PLANE:
			clock = fposmod(clock + delta, fly_time + rest)
			var k := clock / fly_time
			pos.x = lerpf(x_min, x_max, k) if k <= 1.0 else x_min - 200.0
		Type.GUMDROP, Type.GEAR:
			phase += speed * delta
			if move != Vector2.ZERO:
				clock += delta
				pos = home + move * sin(clock * 1.3)
		Type.GHOST:
			clock = fposmod(clock + delta, GHOST_SOLID + GHOST_FADE * 2.0 + GHOST_GONE)
			phase += speed * delta
			pos = home + Vector2(move.x * sin(phase), move.y * sin(phase * 2.0) * 0.5)
		Type.BOLT:
			clock = fposmod(clock + delta, BOLT_REST + BOLT_CHARGE + BOLT_STRIKE)
		Type.PLANET:
			for m in moons:
				m.phase = float(m.phase) + float(m.speed) * delta


## Gumdrop: its size right now (it swells and shrinks).
func gum_radius() -> float:
	return radius * (0.72 + 0.46 * (0.5 + 0.5 * sin(phase)))


## Ghost: how visible it is (0 gone .. 1 solid). It only hurts while mostly visible.
func ghost_alpha() -> float:
	var c := clock
	if c < GHOST_SOLID:
		return 1.0
	c -= GHOST_SOLID
	if c < GHOST_FADE:
		return 1.0 - c / GHOST_FADE
	c -= GHOST_FADE
	if c < GHOST_GONE:
		return 0.0
	return (c - GHOST_GONE) / GHOST_FADE


func ghost_solid() -> bool:
	return ghost_alpha() > 0.6


## Bolt: 0..1 through the crackling warning (-1 when resting or striking).
func bolt_charge() -> float:
	if clock < BOLT_REST or clock >= BOLT_REST + BOLT_CHARGE:
		return -1.0
	return (clock - BOLT_REST) / BOLT_CHARGE


func bolt_striking() -> bool:
	return type == Type.BOLT and clock >= BOLT_REST + BOLT_CHARGE


## Planet: where each moon is now.
func moon_points() -> Array:
	var out: Array = []
	for m in moons:
		out.append(pos + Vector2.from_angle(float(m.phase)) * float(m.arm))
	return out


## Where to steer around (the middle of everywhere it can reach).
func center() -> Vector2:
	match type:
		Type.BOLT:
			return pos + Vector2(0, reach * 0.5)
		Type.BLOT, Type.GUMDROP, Type.GEAR, Type.GHOST:
			return home if move != Vector2.ZERO else pos
		Type.SPINNER:
			return home
	return pos


## Does it wipe out ink it touches right now?
func cuts_ink() -> bool:
	match type:
		Type.ERASER, Type.GEAR:
			return true
		Type.PLANE:
			return flying()
		Type.BOLT:
			return bolt_striking()
	return false


## True while the plane is crossing (it cuts ink only then).
func flying() -> bool:
	return type == Type.PLANE and clock <= fly_time


## Seconds until the plane next sets off (for the warning arrow), or -1 while flying.
func plane_warning() -> float:
	if type != Type.PLANE or flying():
		return -1.0
	return fly_time + rest - clock


## The two blots of a spinner.
func spinner_ends() -> Array:
	var d := Vector2(cos(phase), sin(phase)) * arm
	return [home + d, home - d]


## How far around pos this hazard can reach (for keeping clear of it).
func danger_radius() -> float:
	match type:
		Type.BLOT:
			return radius + move.length()
		Type.SPINNER:
			return arm + radius
		Type.GUMDROP:
			return radius * 1.18 + move.length()
		Type.GHOST:
			return radius + move.length()
		Type.GEAR:
			return radius + move.length()
		Type.BOLT:
			return reach * 0.5 + 30.0
		Type.PLANET:
			var far := radius
			for m in moons:
				far = maxf(far, float(m.arm) + float(m.r))
			return far
	return radius


## Lethal hazards only (planes never hurt Inky).
func hits_circle(c: Vector2, r: float) -> bool:
	match type:
		Type.GUMDROP:
			return c.distance_to(pos) < gum_radius() + r
		Type.GHOST:
			return ghost_solid() and c.distance_to(pos) < radius + r
		Type.GEAR:
			return c.distance_to(pos) < radius * 0.92 + r
		Type.BOLT:
			return bolt_striking() and absf(c.x - pos.x) < 24.0 + r and c.y > pos.y - r and c.y < pos.y + reach + r
		Type.PLANET:
			if c.distance_to(pos) < radius + r:
				return true
			for i in moons.size():
				if c.distance_to(moon_points()[i]) < float(moons[i].r) + r:
					return true
			return false
		Type.BLOT:
			return c.distance_to(pos) < radius + r
		Type.SPINNER:
			for e in spinner_ends():
				if c.distance_to(e) < radius + r:
					return true
			return false
		Type.PLANE:
			return false
	var h := size * 0.5
	var q := Vector2(clampf(c.x, pos.x - h.x, pos.x + h.x), clampf(c.y, pos.y - h.y, pos.y + h.y))
	return q.distance_to(c) < r


## Distance from c to the nearest dangerous edge (for near misses).
func gap_to(c: Vector2) -> float:
	match type:
		Type.GUMDROP:
			return c.distance_to(pos) - gum_radius()
		Type.GHOST:
			return c.distance_to(pos) - radius if ghost_solid() else INF
		Type.GEAR:
			return c.distance_to(pos) - radius
		Type.BOLT:
			return absf(c.x - pos.x) - 24.0 if bolt_striking() and c.y > pos.y and c.y < pos.y + reach else INF
		Type.PLANET:
			var g := c.distance_to(pos) - radius
			var mp := moon_points()
			for i in moons.size():
				g = minf(g, c.distance_to(mp[i]) - float(moons[i].r))
			return g
		Type.BLOT:
			return c.distance_to(pos) - radius
		Type.SPINNER:
			var ends := spinner_ends()
			return minf(c.distance_to(ends[0]), c.distance_to(ends[1])) - radius
		Type.PLANE:
			return INF
	var h := size * 0.5
	var q := Vector2(clampf(c.x, pos.x - h.x, pos.x + h.x), clampf(c.y, pos.y - h.y, pos.y + h.y))
	return q.distance_to(c)


func touches_point(p: Vector2, pad: float) -> bool:
	match type:
		Type.GEAR:
			return p.distance_to(pos) < radius + pad
		Type.BOLT:
			return bolt_striking() and absf(p.x - pos.x) < 26.0 + pad and p.y > pos.y and p.y < pos.y + reach
		Type.GUMDROP, Type.GHOST, Type.PLANET:
			return hits_circle(p, pad)
		Type.BLOT:
			return p.distance_to(pos) < radius + pad
		Type.SPINNER:
			for e in spinner_ends():
				if p.distance_to(e) < radius + pad:
					return true
			return false
		Type.PLANE:
			if not flying():
				return false
	var h := size * 0.5 + Vector2(pad, pad)
	return absf(p.x - pos.x) < h.x and absf(p.y - pos.y) < h.y
