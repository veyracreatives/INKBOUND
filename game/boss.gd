class_name Boss
extends Node2D
## World-themed boss fight. The boss hovers at the top of the screen and throws
## things (stones, crayons, snowballs, coconuts, fireballs) at the gaps you must
## draw through, and later sweeps a giant eraser across the screen. Every attack
## is telegraphed. Each island you reach wears it down; at zero it gets dizzy and
## floats over the arena, and you draw a road to it so Inky can finish it off.
## Drawn in world coordinates (this node sits at the origin).

enum Phase { INTRO, ATTACK, VULNERABLE, DYING, GONE }

class Shot:
	var target := Vector2.ZERO
	var from := Vector2.ZERO
	var t := 0.0
	var warn := 1.25
	var fly := 0.55
	var launched := false
	var landed := false
	var spin := 0.0

class Swipe:
	var y := 0.0
	var t := 0.0
	var warn := 1.4
	var sweep := 0.6
	var dir := 1.0
	var x := -80.0

const R := 86.0
const IMPACT_RADIUS := 52.0
const SWIPE_HALF := 22.0

var main: Node
var info := {}
var phase := Phase.INTRO
var health := 1.0
var shown_health := 1.0
var pos := Vector2.ZERO
var t := 0.0
var phase_t := 0.0
var cooldown := 1.6
var attacks := 0
var shots: Array[Shot] = []
var swipes: Array[Swipe] = []
var throw_anim := 0.0
var hurt := 0.0
var taunt := ""
var taunt_t := 0.0
var locked := false
## 0 for the first boss, up to 4 for the last: attacks come faster with shorter warnings.
var tier := 0


func setup(boss_info: Dictionary, m: Node, boss_tier: int = 0) -> void:
	info = boss_info
	main = m
	tier = boss_tier
	phase = Phase.INTRO
	health = 1.0
	shown_health = 1.0
	t = 0.0
	phase_t = 0.0
	cooldown = 1.6
	attacks = 0
	shots.clear()
	swipes.clear()
	locked = false
	pos = _home() + Vector2(0, -500)
	say("Your roads are MINE!")


func boss_name() -> String:
	return String(info.get("name", "BOSS"))


func body_color() -> Color:
	return info.get("body", Color("#6a2fa0"))


func is_vulnerable() -> bool:
	return phase == Phase.VULNERABLE


func is_active() -> bool:
	return phase == Phase.INTRO or phase == Phase.ATTACK


func hit_point() -> Vector2:
	return pos


func say(text: String) -> void:
	taunt = text
	taunt_t = 2.4


## Called when the player reaches another island during the fight.
func damage(amount: float) -> void:
	if phase != Phase.ATTACK and phase != Phase.INTRO:
		return
	health = maxf(0.0, health - amount)
	hurt = 0.4
	if health <= 0.0:
		phase = Phase.VULNERABLE
		phase_t = 0.0
		shots.clear()
		swipes.clear()
		say("I... need... a nap...")
	elif health < 0.34 and health + amount >= 0.34:
		say("Hold STILL!")
	elif health < 0.67 and health + amount >= 0.67:
		say("ERASE! ERASE!")


## The road reached the boss: stop drifting so the road end stays on it.
func lock() -> void:
	locked = true


func die() -> void:
	phase = Phase.DYING
	phase_t = 0.0
	say("NOOOO! My beautiful eraser!")


func _home() -> Vector2:
	var cam: Vector2 = main.camera.position
	var vs := get_viewport_rect().size
	return Vector2(360.0 + sin(t * 0.6) * 165.0, cam.y - vs.y * 0.5 + 260.0)


func step(delta: float) -> void:
	t += delta
	phase_t += delta
	hurt = maxf(0.0, hurt - delta)
	throw_anim = maxf(0.0, throw_anim - delta * 1.6)
	taunt_t -= delta
	shown_health = lerpf(shown_health, health, 1.0 - exp(-6.0 * delta))
	match phase:
		Phase.INTRO:
			pos = pos.lerp(_home(), 1.0 - exp(-2.5 * delta))
			if phase_t > 2.2:
				phase = Phase.ATTACK
				phase_t = 0.0
		Phase.ATTACK:
			pos = pos.lerp(_home(), 1.0 - exp(-3.0 * delta))
			cooldown -= delta
			if cooldown <= 0.0:
				_attack()
		Phase.VULNERABLE:
			if not locked:
				var anchor: Vector2 = main.boss_anchor()
				pos = pos.lerp(anchor + Vector2(sin(t * 1.3) * 10.0, 0.0), 1.0 - exp(-2.2 * delta))
		Phase.DYING:
			if phase_t > 1.6:
				phase = Phase.GONE
	_update_shots(delta)
	_update_swipes(delta)
	queue_redraw()


func _attack() -> void:
	attacks += 1
	throw_anim = 1.0
	var pace := 1.0 - 0.09 * tier
	if health > 0.66:
		_throw(1)
		cooldown = 2.3 * pace
	elif health > 0.33:
		if attacks % 2 == 0 and _swipe():
			cooldown = 2.4 * pace
		else:
			_throw(1)
			cooldown = 2.0 * pace
	else:
		_throw(3 if attacks % 2 == 0 else 1)
		cooldown = 2.6 * pace


func _throw(n: int) -> void:
	for i in n:
		var target: Vector2 = main.boss_pick_target(i)
		if not target.is_finite():
			continue
		var s := Shot.new()
		s.target = target
		s.t = -0.35 * i
		s.warn = 1.25 - 0.05 * tier
		s.spin = randf() * TAU
		shots.append(s)


func _swipe() -> bool:
	var y: float = main.boss_pick_swipe_y()
	if is_nan(y):
		return false
	var s := Swipe.new()
	s.y = y
	s.dir = 1.0 if randf() < 0.5 else -1.0
	s.x = -80.0 if s.dir > 0.0 else Tuning.WORLD_WIDTH + 80.0
	swipes.append(s)
	say("Swiiipe!")
	return true


func _update_shots(delta: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var s := shots[i]
		s.t += delta
		s.spin += delta * 8.0
		if not s.launched and s.t >= s.warn - s.fly:
			s.launched = true
			s.from = pos + Vector2(-R * 0.9, -R * 0.4)
		if not s.landed and s.t >= s.warn:
			s.landed = true
			main.boss_impact(s.target, IMPACT_RADIUS, info.get("shot_color", Color.GRAY))
		if s.landed and s.t > s.warn + 0.35:
			shots.remove_at(i)


func _update_swipes(delta: float) -> void:
	for i in range(swipes.size() - 1, -1, -1):
		var s := swipes[i]
		s.t += delta
		if s.t < s.warn:
			continue
		var k := (s.t - s.warn) / s.sweep
		var prev_x := s.x
		var a := -80.0 if s.dir > 0.0 else Tuning.WORLD_WIDTH + 80.0
		s.x = lerpf(a, Tuning.WORLD_WIDTH + 80.0 - a, clampf(k, 0.0, 1.0))
		main.boss_swipe(s.y, minf(prev_x, s.x) - 40.0, maxf(prev_x, s.x) + 40.0, SWIPE_HALF)
		if k >= 1.0:
			swipes.remove_at(i)


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	for s in swipes:
		_draw_swipe(s)
	for s in shots:
		_draw_shot(s)
	if phase != Phase.GONE:
		_draw_body()
	if taunt_t > 0.0 and phase != Phase.GONE:
		_draw_taunt()


func _draw_shot(s: Shot) -> void:
	var col: Color = info.get("shot_color", Color.GRAY)
	if not s.landed:
		var p := clampf(s.t / s.warn, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(t * 14.0)
		var r := lerpf(72.0, IMPACT_RADIUS * 0.75, p)
		draw_circle(s.target, IMPACT_RADIUS, Color(1, 0.2, 0.3, 0.12 + 0.1 * p))
		draw_arc(s.target, r, 0.0, TAU, 40, Color(1, 0.25, 0.3, 0.6 + 0.4 * pulse), 5.0, true)
		draw_line(s.target + Vector2(-14, 0), s.target + Vector2(14, 0), Color(1, 0.25, 0.3, 0.9), 4.0, true)
		draw_line(s.target + Vector2(0, -14), s.target + Vector2(0, 14), Color(1, 0.25, 0.3, 0.9), 4.0, true)
		if s.launched:
			var k := clampf((s.t - (s.warn - s.fly)) / s.fly, 0.0, 1.0)
			var at := s.from.lerp(s.target, k) + Vector2(0, -sin(k * PI) * 170.0)
			draw_set_transform(s.target, 0.0, Vector2(1.0, 0.45))
			draw_circle(Vector2.ZERO, 26.0 * k, Color(0.1, 0.05, 0.2, 0.25))
			draw_set_transform(Vector2.ZERO)
			_draw_projectile(at, s.spin, col, 1.0)
	else:
		var k2 := clampf((s.t - s.warn) / 0.35, 0.0, 1.0)
		draw_arc(s.target, IMPACT_RADIUS * (0.6 + k2), 0.0, TAU, 36, Color(col, 1.0 - k2), 8.0 * (1.0 - k2) + 1.0, true)


func _draw_projectile(at: Vector2, spin: float, col: Color, s: float) -> void:
	match String(info.get("shot", "stone")):
		"crayon":
			draw_set_transform(at, spin, Vector2(s, s))
			draw_rect(Rect2(-12, -26, 24, 40), Color("#2a2350"))
			draw_rect(Rect2(-9, -23, 18, 34), col)
			draw_rect(Rect2(-9, -8, 18, 10), Color("#fff3dd"))
			draw_colored_polygon(PackedVector2Array([Vector2(-9, 11), Vector2(9, 11), Vector2(0, 26)]), col)
			draw_set_transform(Vector2.ZERO)
		"snowball":
			draw_circle(at, 21.0 * s, Color("#2a2350"))
			draw_circle(at, 17.0 * s, Color.WHITE)
			draw_circle(at + Vector2(-5, -5), 5.0 * s, Color(0.85, 0.93, 1.0))
		"coconut":
			draw_circle(at, 21.0 * s, Color("#2a2350"))
			draw_circle(at, 17.0 * s, col)
			for k in 3:
				var a := spin + k * TAU / 3.0
				draw_circle(at + Vector2(cos(a), sin(a)) * 6.0, 2.5, Color("#3b2416"))
		"fireball":
			draw_circle(at, 30.0 * s, Color(1.0, 0.45, 0.1, 0.25))
			draw_circle(at, 20.0 * s, Color(1.0, 0.55, 0.15))
			draw_circle(at, 11.0 * s, Color(1.0, 0.92, 0.5))
		"gumball":
			draw_circle(at, 22.0 * s, Color("#2a2350"))
			draw_circle(at, 18.0 * s, col)
			draw_arc(at, 11.0 * s, spin, spin + PI, 12, Color.WHITE, 5.0 * s, true)
			draw_circle(at + Vector2(-6, -6) * s, 4.5 * s, Color(1, 1, 1, 0.8))
		"pumpkin":
			draw_circle(at, 22.0 * s, Color("#2a2350"))
			draw_set_transform(at, spin * 0.3, Vector2(1.15 * s, 0.95 * s))
			draw_circle(Vector2.ZERO, 18.0, col)
			draw_arc(Vector2(-6, 0), 13.0, -1.2, 1.2, 8, Color("#c9561a"), 2.5, true)
			draw_arc(Vector2(6, 0), 13.0, PI - 1.2, PI + 1.2, 8, Color("#c9561a"), 2.5, true)
			draw_colored_polygon(PackedVector2Array([Vector2(-9, -4), Vector2(-3, -4), Vector2(-6, -10)]), Color("#2a2350"))
			draw_colored_polygon(PackedVector2Array([Vector2(3, -4), Vector2(9, -4), Vector2(6, -10)]), Color("#2a2350"))
			draw_line(Vector2(-8, 6), Vector2(8, 6), Color("#2a2350"), 3.0)
			draw_rect(Rect2(-2, -24, 4, 7), Color("#4a7a2a"))
			draw_set_transform(Vector2.ZERO)
		"cog":
			var cpts := PackedVector2Array()
			for k in 32:
				var ca := spin * 2.0 + TAU * k / 32.0
				cpts.append(at + Vector2.from_angle(ca) * (22.0 if (k % 4) < 2 else 16.0) * s)
			draw_colored_polygon(cpts, Color("#2a2350"))
			draw_circle(at, 15.0 * s, col)
			draw_circle(at, 6.0 * s, Color("#2a2350"))
		"bolt":
			draw_set_transform(at, spin * 0.2, Vector2(s, s))
			var bz := PackedVector2Array([Vector2(4, -28), Vector2(-12, 2), Vector2(0, 2), Vector2(-6, 28), Vector2(14, -6),
				Vector2(2, -6), Vector2(10, -28)])
			draw_colored_polygon(bz, Color("#2a2350"))
			var bz2 := PackedVector2Array()
			for q in bz:
				bz2.append(q * 0.78)
			draw_colored_polygon(bz2, col)
			draw_set_transform(Vector2.ZERO)
		"star":
			var sp := PackedVector2Array()
			for k in 10:
				var sa := spin + TAU * k / 10.0 - PI * 0.5
				sp.append(at + Vector2.from_angle(sa) * (24.0 if k % 2 == 0 else 11.0) * s)
			draw_circle(at, 30.0 * s, Color(1.0, 0.9, 0.4, 0.25))
			draw_colored_polygon(sp, Color("#2a2350"))
			var sp2 := PackedVector2Array()
			for q in sp:
				sp2.append(at + (q - at) * 0.8)
			draw_colored_polygon(sp2, col)
		_:
			var pts := PackedVector2Array()
			for k in 7:
				var a2 := spin + k * TAU / 7.0
				pts.append(at + Vector2(cos(a2), sin(a2)) * (18.0 + 4.0 * sin(k * 2.3)) * s)
			draw_colored_polygon(pts, Color("#2a2350"))
			var inner := PackedVector2Array()
			for v in pts:
				inner.append(at + (v - at) * 0.8)
			draw_colored_polygon(inner, col)


func _draw_swipe(s: Swipe) -> void:
	var w := Tuning.WORLD_WIDTH
	if s.t < s.warn:
		var pulse := 0.5 + 0.5 * sin(t * 12.0)
		draw_rect(Rect2(0, s.y - SWIPE_HALF, w, SWIPE_HALF * 2.0), Color(1, 0.2, 0.3, 0.1 + 0.08 * pulse))
		var x := 0.0
		while x < w:
			draw_line(Vector2(x, s.y), Vector2(x + 18.0, s.y), Color(1, 0.25, 0.3, 0.7 + 0.3 * pulse), 5.0, true)
			x += 34.0
		var ax := 40.0 if s.dir > 0.0 else w - 40.0
		var tip := Vector2(ax + 28.0 * s.dir, s.y)
		draw_colored_polygon(PackedVector2Array([tip, Vector2(ax, s.y - 18), Vector2(ax, s.y + 18)]), Color(1, 0.25, 0.3, 0.9))
		return
	var rect := Rect2(Vector2(s.x - 70.0, s.y - 34.0), Vector2(140.0, 68.0))
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#ff92b6")
	box.set_corner_radius_all(20)
	box.set_border_width_all(5)
	box.border_color = Color("#2a2350")
	draw_style_box(box, rect)
	var sleeve := StyleBoxFlat.new()
	sleeve.bg_color = Color("#4f86e8")
	sleeve.set_border_width_all(5)
	sleeve.border_color = Color("#2a2350")
	draw_style_box(sleeve, Rect2(rect.position + Vector2(rect.size.x * 0.62, 0), Vector2(rect.size.x * 0.38, rect.size.y)))
	for k in 5:
		draw_circle(Vector2(s.x - s.dir * (80.0 + k * 22.0), s.y + sin(t * 20.0 + k) * 10.0), 9.0 - k, Color(1, 0.75, 0.85, 0.6))


func _draw_body() -> void:
	var c := pos
	var scl := 1.0
	var rot := 0.0
	var alpha := 1.0
	if phase == Phase.DYING:
		var k := clampf(phase_t / 1.4, 0.0, 1.0)
		scl = 1.0 + 0.4 * sin(k * PI) - k * 0.9
		rot = k * 3.0
		alpha = 1.0 - k
		c += Vector2(sin(phase_t * 60.0), cos(phase_t * 55.0)) * 6.0 * (1.0 - k)
	var squash := 1.0 + 0.06 * sin(t * 3.0)
	if throw_anim > 0.0:
		squash += 0.1 * sin(throw_anim * PI)
	var droop := 10.0 if phase == Phase.VULNERABLE else 0.0
	draw_set_transform(c + Vector2(0, droop), rot, Vector2(scl / squash, scl * squash))
	var body := body_color()
	var dark := body.darkened(0.45)
	# Body: wobbly ink blob.
	var pts := PackedVector2Array()
	for k in 40:
		var a := TAU * k / 40.0
		var r := R * (1.0 + 0.06 * sin(a * 5.0 + t * 3.0) + 0.04 * sin(a * 3.0 - t * 2.0))
		pts.append(Vector2(cos(a), sin(a)) * r)
	var outline := PackedVector2Array()
	for v in pts:
		outline.append(v * 1.07)
	draw_colored_polygon(outline, Color(Color("#1b1430"), alpha))
	draw_colored_polygon(pts, Color(body, alpha))
	draw_circle(Vector2(-R * 0.35, -R * 0.4), R * 0.22, Color(1, 1, 1, 0.18 * alpha))
	if hurt > 0.0:
		draw_colored_polygon(pts, Color(1, 1, 1, minf(0.8, hurt * 2.0) * alpha))
	# Crown.
	var crown := PackedVector2Array([Vector2(-34, -R + 8), Vector2(-40, -R - 34), Vector2(-16, -R - 14),
		Vector2(0, -R - 42), Vector2(16, -R - 14), Vector2(40, -R - 34), Vector2(34, -R + 8)])
	draw_colored_polygon(crown, Color(Color("#ffc93c"), alpha))
	var crown_line := crown.duplicate()
	crown_line.append(crown[0])
	draw_polyline(crown_line, Color(Color("#1b1430"), alpha), 4.0, true)
	# Eyes.
	var look := Vector2.ZERO
	if main != null:
		look = ((main.inky.position as Vector2) - c).normalized() * 7.0
	for sx in [-1.0, 1.0]:
		var e := Vector2(sx * 30.0, -14.0)
		draw_circle(e, 21.0, Color(Color.WHITE, alpha))
		if phase == Phase.VULNERABLE:
			for k in 3:
				draw_arc(e, 5.0 + k * 5.0, t * 6.0 + k, t * 6.0 + k + 4.0, 12, Color(Color("#1b1430"), alpha), 3.0, true)
		else:
			draw_circle(e + look, 9.0, Color(Color("#1b1430"), alpha))
			draw_circle(e + look + Vector2(-3, -3), 3.0, Color(1, 1, 1, alpha))
			draw_line(e + Vector2(-24 * sx, -30), e + Vector2(16 * sx, -18), Color(Color("#1b1430"), alpha), 7.0, true)
	# Mouth: grumpy zigzag (or a wobbly "o" when dizzy).
	if phase == Phase.VULNERABLE:
		draw_circle(Vector2(0, 34), 12.0, Color(Color("#1b1430"), alpha))
	else:
		var m := PackedVector2Array()
		for k in 7:
			m.append(Vector2(-36 + k * 12, 32 + (8 if k % 2 == 0 else -2)))
		draw_polyline(m, Color(Color.WHITE, alpha), 9.0, true)
		draw_polyline(m, Color(Color("#1b1430"), alpha), 3.0, true)
	# Arms: right arm holds the giant eraser overhead, left hand holds the next throw.
	var lift := sin(throw_anim * PI) * 40.0
	var hand_r := Vector2(R * 0.95, -R * 0.55 - lift)
	draw_line(Vector2(R * 0.7, 10), hand_r, Color(Color("#1b1430"), alpha), 22.0, true)
	draw_line(Vector2(R * 0.7, 10), hand_r, Color(body, alpha), 14.0, true)
	var er := Rect2(hand_r + Vector2(-20, -70), Vector2(54, 92))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Color("#ff92b6"), alpha)
	box.set_corner_radius_all(16)
	box.set_border_width_all(5)
	box.border_color = Color(Color("#1b1430"), alpha)
	draw_style_box(box, er)
	draw_rect(Rect2(er.position + Vector2(5, er.size.y * 0.62), Vector2(er.size.x - 10, er.size.y * 0.3)), Color(Color("#4f86e8"), alpha))
	var hand_l := Vector2(-R * 0.95, -R * 0.4 - lift * 0.5)
	draw_line(Vector2(-R * 0.7, 10), hand_l, Color(Color("#1b1430"), alpha), 22.0, true)
	draw_line(Vector2(-R * 0.7, 10), hand_l, Color(body, alpha), 14.0, true)
	if phase == Phase.ATTACK and cooldown < 1.0:
		_draw_projectile(hand_l + Vector2(0, -16), t * 2.0, info.get("shot_color", Color.GRAY), 0.9)
	draw_set_transform(Vector2.ZERO)
	if phase == Phase.VULNERABLE:
		for k in 4:
			var a3 := t * 3.0 + k * TAU / 4.0
			var sp := c + Vector2(cos(a3) * 70.0, -R - 20.0 + sin(a3) * 14.0)
			var st := PackedVector2Array()
			for j in 10:
				var aa := -PI * 0.5 + j * PI / 5.0
				st.append(sp + Vector2(cos(aa), sin(aa)) * (10.0 if j % 2 == 0 else 4.5))
			draw_colored_polygon(st, Color("#ffd84a"))
		var pulse := 0.5 + 0.5 * sin(t * 8.0)
		draw_arc(c, R * 1.35 + 10.0 * pulse, 0.0, TAU, 48, Color(1.0, 0.8, 0.2, 0.9 - 0.5 * pulse), 7.0, true)


func _draw_taunt() -> void:
	var font := UiKit.font(900)
	var size := 30
	var w := font.get_string_size(taunt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 44.0
	var at := pos + Vector2(-w * 0.5, -R - 120.0)
	at.x = clampf(at.x, 10.0, Tuning.WORLD_WIDTH - w - 10.0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color.WHITE
	box.set_corner_radius_all(24)
	box.set_border_width_all(4)
	box.border_color = Color("#2a2350")
	draw_style_box(box, Rect2(at, Vector2(w, 56)))
	draw_string(font, at + Vector2(22, 38), taunt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("#2a2350"))
