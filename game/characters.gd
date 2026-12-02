class_name Characters
extends RefCounted
## The playable characters. Inky and his friends share a body plan (face, feet, scarf), so
## ribbons and hats fit them all; each has its own 3D model (Blender, see
## tools/blender/make_characters.py), colors, extra parts, idle effects and a 2D look for
## runs. Unlocked in the character screen (shop items "char_<id>").

const LIST := [
	{"id": "inky", "name": "INKY", "tag": "The original ink drop. Brave, blue and always drawing.",
		"model": "res://assets/models/char_inky.glb", "shape": "drop", "body": "#3a7bf0", "feet": "#1d3f8f",
		"cheek": "#ff8fb1", "iris": "#1d3f8f", "brow": "#1b1b2f", "fx": "", "parts": {}},
	{"id": "sprout", "name": "SPROUT", "tag": "A little seedling who grew up doodling in the meadow.",
		"model": "res://assets/models/char_sprout.glb", "shape": "bean", "body": "#7ad94f", "feet": "#3f8a3a",
		"cheek": "#ffb3c9", "iris": "#5a3a1a", "brow": "#2f5a1a", "fx": "leaves",
		"parts": {"SproutStem": ["#3f8a3a", 0.0], "LeafL": ["#56c23a", 0.0], "LeafR": ["#56c23a", 0.0],
			"Bud": ["#ffd23f", 0.3]}},
	{"id": "rocky", "name": "ROCKY", "tag": "A pebble from the Crayon Desert. Tough outside, soft inside.",
		"model": "res://assets/models/char_rocky.glb", "shape": "wide", "body": "#b8a48c", "feet": "#7a6a58",
		"cheek": "#ff9f8a", "iris": "#5a3a1a", "brow": "#4a3a2a", "fx": "dust",
		"parts": {"Spot": ["#8a7a66", 0.0], "CactusBody": ["#4fb36b", 0.0], "CactusArm": ["#4fb36b", 0.0],
			"Petal": ["#ff6fae", 0.2], "FlowerHeart": ["#ffd23f", 0.3]}},
	{"id": "frost", "name": "FROST", "tag": "Born in a blizzard. Cool head, warm smile.",
		"model": "res://assets/models/char_frost.glb", "shape": "round", "body": "#eaf6ff", "feet": "#8ab4ff",
		"cheek": "#9fd8ff", "iris": "#3f8fe0", "brow": "#6a9ad0", "fx": "snow",
		"parts": {"Crystal1": ["#9fe3ff", 0.5], "Crystal2": ["#cdefff", 0.35], "Crystal3": ["#cdefff", 0.35],
			"Crystal4": ["#cdefff", 0.35], "Crystal5": ["#cdefff", 0.35]}},
	{"id": "splash", "name": "SPLASH", "tag": "Half water, half jelly, all bounce.",
		"model": "res://assets/models/char_splash.glb", "shape": "round", "body": "#3fc8ff", "feet": "#1f7fc8",
		"cheek": "#ff9fc8", "iris": "#1f5fa8", "brow": "#1a4f8a", "fx": "bubbles",
		"parts": {"Curl": ["#8fe0ff", 0.15], "GlowDrop": ["#ffffff", 0.6]}},
	{"id": "shelly", "name": "SHELLY", "tag": "Carries her house on her back and a pearl on her head.",
		"model": "res://assets/models/char_shelly.glb", "shape": "round", "body": "#3fbfa8", "feet": "#1f7f70",
		"cheek": "#ff9fb8", "iris": "#1f5f8a", "brow": "#1a5a50", "fx": "bubbles",
		"parts": {"ShellBack": ["#e0a96a", 0.0], "ShellPlate": ["#b8783a", 0.0], "GlowPearl": ["#fff6f0", 0.5],
			"PearlShell": ["#ff8fb1", 0.1]}},
	{"id": "blaze", "name": "BLAZE", "tag": "A fire spirit with a hot temper and a warm heart.",
		"model": "res://assets/models/char_blaze.glb", "shape": "drop", "body": "#ff6a2a", "feet": "#b8361a",
		"cheek": "#ffd23f", "iris": "#c2410c", "brow": "#7a1f0a", "fx": "embers",
		"parts": {"FlameA": ["#ffb03a", 0.9], "FlameB": ["#ff7a1f", 0.8], "FlameC": ["#ff7a1f", 0.8],
			"FlameCore": ["#ffe36b", 1.4]}},
	{"id": "gummy", "name": "GUMMY", "tag": "The sweetest jelly in Candy Clouds. Slightly sticky.",
		"model": "res://assets/models/char_gummy.glb", "shape": "round", "body": "#ff6fae", "feet": "#c8407e",
		"cheek": "#ffd0e6", "iris": "#8a2a5a", "brow": "#8a2a5a", "fx": "sugar",
		"parts": {"Sprinkle0": ["#ffd23f", 0.2], "Sprinkle1": ["#5fd0ff", 0.2], "Sprinkle2": ["#7ad94f", 0.2], "Sprinkle3": ["#ffffff", 0.2], "Sprinkle4": ["#b07cff", 0.2], "Sprinkle5": ["#ff8a3d", 0.2], "Sprinkle6": ["#ffd23f", 0.2], "Sprinkle7": ["#5fd0ff", 0.2], "Sprinkle8": ["#7ad94f", 0.2], "Sprinkle9": ["#ffffff", 0.2], "Cherry": ["#e8364f", 0.2], "CherryStem": ["#4a7a2a", 0.0]}},
	{"id": "boo", "name": "BOO", "tag": "Haunted Hollow's friendliest ghost. Says boo, means hello.",
		"model": "res://assets/models/char_boo.glb", "shape": "ghost", "body": "#f4f0ff", "feet": "#c9b8ff",
		"cheek": "#ffb3d1", "iris": "#6a4ab8", "brow": "#8a7ab8", "fx": "wisps", "float": true, "body_glow": 0.12,
		"parts": {}},
	{"id": "cog", "name": "COG", "tag": "Built in Clockwork Town. Runs on oil and optimism.",
		"model": "res://assets/models/char_cog.glb", "shape": "drop", "body": "#d9a441", "feet": "#8a6a2e",
		"cheek": "#ff9f6a", "iris": "#2f8a8a", "brow": "#5a4a2a", "fx": "steam",
		"parts": {"Rivet": ["#8a6a2e", 0.0], "GearPost": ["#8a6a2e", 0.0], "GearDisc": ["#dfe3ea", 0.0],
			"GearTooth": ["#dfe3ea", 0.0], "GearHub": ["#8a6a2e", 0.0], "Antenna": ["#8a6a2e", 0.0],
			"GlowBulb": ["#7fe0ff", 1.0]}},
	{"id": "volt", "name": "VOLT", "tag": "Fast, fizzy and slightly shocking.",
		"model": "res://assets/models/char_volt.glb", "shape": "drop", "body": "#ffd23f", "feet": "#c98a12",
		"cheek": "#7fd6ff", "iris": "#2f7fd0", "brow": "#8a5a0a", "fx": "sparks",
		"parts": {"BoltZap": ["#fff3a0", 1.3], "GlowCheek": ["#7fd6ff", 0.9]}},
	{"id": "nimbus", "name": "NIMBUS", "tag": "A little storm cloud with a big sunny mood.",
		"model": "res://assets/models/char_nimbus.glb", "shape": "cloud", "body": "#e6ecf5", "feet": "#8a96b8",
		"cheek": "#b8c8ff", "iris": "#4a5a9a", "brow": "#5a6a8a", "fx": "rain",
		"parts": {"GlowBolt": ["#ffe14d", 1.2]}},
	{"id": "nova", "name": "NOVA", "tag": "Fell from the Starlight Galaxy and decided to stay.",
		"model": "res://assets/models/char_nova.glb", "shape": "round", "body": "#8a4fe0", "feet": "#4b2a8a",
		"cheek": "#ff8fe0", "iris": "#d0a030", "brow": "#3a1a6a", "fx": "stars",
		"parts": {"GlowStar": ["#ffd86b", 1.1], "OrbitPlanet": ["#5fd0ff", 0.35], "OrbitRing": ["#ffd86b", 0.3],
			"OrbitMoon": ["#ff8fe0", 0.35]}},
]


static func info(id: String) -> Dictionary:
	for c in LIST:
		if c.id == id:
			return c
	return LIST[0]


## The equipped character's id ("inky", "blaze"...).
static func current() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var save := tree.root.get_node_or_null("Save") if tree != null else null
	if save == null:
		return "inky"
	return String(save.equipped_id("character")).trim_prefix("char_")


## A part's [color, glow] (by exact name, or by name prefix like "Curl").
static func part_look(id: String, part: String) -> Array:
	var parts: Dictionary = info(id).parts
	if parts.has(part):
		return parts[part]
	for k in parts:
		if part.begins_with(String(k)):
			return parts[k]
	return []


# ------------------------------------------------------------------ 2D (in runs)

## The body outline for 2D Inky-sized characters (radius r, centred at c).
static func body_2d(id: String, c: Vector2, r: float) -> PackedVector2Array:
	match String(info(id).shape):
		"round":
			return _oval(c + Vector2(0, -r * 0.12), r * 1.06, r * 1.04)
		"bean":
			return _oval(c + Vector2(0, -r * 0.18), r * 0.98, r * 1.14)
		"wide":
			return _oval(c + Vector2(0, r * 0.05), r * 1.22, r * 0.86)
		"cloud":
			var pts := PackedVector2Array()
			for i in 48:
				var a := TAU * i / 48.0
				var bump := 1.0 + 0.13 * absf(sin(a * 3.5))
				pts.append(c + Vector2(cos(a) * r * 1.12, sin(a) * r * 0.98) * bump + Vector2(0, -r * 0.08))
			return pts
		"ghost":
			var g := PackedVector2Array()
			for i in 25:
				var a2 := PI + PI * i / 24.0
				g.append(c + Vector2(cos(a2) * r * 1.02, sin(a2) * r * 1.1 - r * 0.15))
			for i in 25:
				var f := i / 24.0
				g.append(c + Vector2(r * 1.06 - f * r * 2.12, r * 0.95 + sin(f * TAU * 2.5) * r * 0.14))
			return g
	return Shapes.drop(c, r)


## Ghosts float: no feet, hovering a little.
static func floats(id: String) -> bool:
	return bool(info(id).get("float", false))


## Little arms on the sides, swinging with each step (drawn behind the body).
static func draw_arms_2d(ci: CanvasItem, id: String, phase: float, r: float, col: Color, alpha: float) -> void:
	var w := 1.18 if String(info(id).shape) in ["wide", "cloud"] else 1.0
	for s in [-1.0, 1.0]:
		var swing := sin(phase + (0.0 if s < 0.0 else PI)) * 0.45
		var sh := Vector2(s * r * 0.9 * w, 0.0)
		var arm := _oval(Vector2.ZERO, 5.5, 8.5)
		for i in arm.size():
			arm[i] = sh + (arm[i] + Vector2(0, 7)).rotated(-s * 0.9 + swing)
		var outline := _oval(Vector2.ZERO, 7.0, 10.0)
		for i in outline.size():
			outline[i] = sh + (outline[i] + Vector2(0, 7)).rotated(-s * 0.9 + swing)
		ci.draw_colored_polygon(outline, Color(col.darkened(0.35), alpha))
		ci.draw_colored_polygon(arm, Color(col, alpha))


static func _oval(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 36:
		var a := TAU * i / 36.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## Extra parts and effects drawn behind (front = false) and in front of the body.
static func draw_2d(ci: CanvasItem, id: String, t: float, alpha: float, front: bool) -> void:
	var ink := Color("#2a2148", alpha)
	match id:
		"blaze":
			if not front:
				# Embers floating up behind him.
				for i in 7:
					var k := fposmod(t * 0.8 + i / 7.0, 1.0)
					var p := Vector2(sin(i * 7.3 + t * 2.0) * 16.0, -30.0 - k * 56.0)
					ci.draw_circle(p, 3.2 * (1.0 - k), Color(1.0, 0.6 + 0.3 * k, 0.2, alpha * (1.0 - k)))
				return
			for f in [[-15.0, -22.0, 9.0, 22.0, -0.5, "#ff7a1f"], [15.0, -22.0, 8.5, 20.0, 0.5, "#ff7a1f"],
					[0.0, -24.0, 12.0, 36.0, 0.0, "#ffb03a"], [0.0, -24.0, 7.0, 22.0, 0.0, "#ffe36b"]]:
				var fl := 1.0 + 0.14 * sin(t * 13.0 + float(f[0]))
				_flame(ci, Vector2(f[0], f[1]), float(f[2]), float(f[3]) * fl, float(f[4]), Color(String(f[5]), alpha))
		"frost":
			if not front:
				for i in 8:
					var a := t * 0.9 + i * TAU / 8.0
					var p := Vector2(cos(a) * 40.0, -6.0 + sin(a * 1.7) * 12.0 + sin(a) * 18.0)
					_flake(ci, p, 3.0 + (i % 3), Color(1, 1, 1, alpha * 0.85))
				return
			for c in [[0.0, -21.0, 6.0, 26.0, 0.0], [-10.0, -19.0, 4.5, 18.0, -0.5], [10.0, -19.0, 4.5, 18.0, 0.5],
					[-18.0, -13.0, 3.5, 12.0, -0.9], [18.0, -13.0, 3.5, 12.0, 0.9]]:
				_crystal(ci, Vector2(c[0], c[1]), float(c[2]), float(c[3]), float(c[4]), alpha)
		"sprout":
			if not front:
				var k2 := fposmod(t * 0.35, 1.0)
				var lp := Vector2(24.0 + sin(t * 2.0) * 10.0, -40.0 + k2 * 70.0)
				ci.draw_colored_polygon(_oval(lp, 5.0, 2.5), Color("#56c23a", alpha * (1.0 - k2)))
				return
			var sway := sin(t * 2.4) * 0.25
			var base := Vector2(0, -28)
			var tip := base + Vector2(0, -12).rotated(sway)
			ci.draw_line(base, tip, Color("#3f8a3a", alpha), 3.5, true)
			for s in [-1.0, 1.0]:
				var leaf := _oval(Vector2.ZERO, 11.0, 5.0)
				for i in leaf.size():
					leaf[i] = tip + (leaf[i] + Vector2(s * 9.0, 0)).rotated(sway + s * 0.35)
				ci.draw_colored_polygon(leaf, Color("#56c23a", alpha))
			ci.draw_circle(tip, 3.0, Color("#ffd23f", alpha))
		"splash":
			if not front:
				for i in 5:
					var k3 := fposmod(t * 0.55 + i / 5.0, 1.0)
					var bp := Vector2(-26.0 + i * 13.0 + sin(t * 3.0 + i) * 4.0, 10.0 - k3 * 70.0)
					ci.draw_arc(bp, 3.0 + i % 2 * 1.5, 0.0, TAU, 12, Color(0.8, 0.95, 1.0, alpha * (1.0 - k3)), 1.6, true)
				return
			for i in 7:
				var f2 := i / 6.0
				var a2 := f2 * 3.2
				var r2 := 9.0 * (1.0 - 0.7 * f2)
				var cp := Vector2(sin(a2) * 13.0 - 3.0, -24.0 - (1.0 - cos(a2)) * 11.0) + Vector2(sin(t * 2.0) * 1.5, 0)
				ci.draw_circle(cp, r2, Color("#5fd0ff" if i % 2 == 0 else "#8fe0ff", alpha))
		"volt":
			if not front:
				for i in 4:
					if fposmod(t * 3.0 + i * 0.37, 1.0) < 0.25:
						var sp := Vector2(sin(i * 5.1 + floorf(t * 3.0)) * 34.0, -20.0 + cos(i * 3.3 + floorf(t * 3.0)) * 26.0)
						ci.draw_line(sp, sp + Vector2(6, -6), Color("#fff3a0", alpha), 2.5, true)
						ci.draw_line(sp + Vector2(6, -6), sp + Vector2(2, -11), Color("#fff3a0", alpha), 2.5, true)
				return
			var jit := Vector2(sin(t * 40.0), 0) * (1.5 if fposmod(t, 0.9) < 0.12 else 0.0)
			var bolt := PackedVector2Array([Vector2(-2, -36), Vector2(4, -36), Vector2(0, -46), Vector2(8, -46),
				Vector2(-4, -68), Vector2(0, -52), Vector2(-7, -52)])
			for i in bolt.size():
				bolt[i] += jit
			ci.draw_colored_polygon(bolt, Color("#fff3a0", alpha))
			var o := bolt.duplicate()
			o.append(bolt[0])
			ci.draw_polyline(o, Color("#c98a12", alpha), 2.0, true)
		"rocky":
			if not front:
				for i in 3:
					var k4 := fposmod(t * 0.7 + i / 3.0, 1.0)
					ci.draw_circle(Vector2(-30.0 - k4 * 30.0, 20.0 - k4 * 8.0 + i * 3.0), 3.5 * (1.0 - k4),
						Color("#d8c098", alpha * (1.0 - k4)))
				return
			for sp in [Vector2(-16, -8), Vector2(18, -12), Vector2(8, -20), Vector2(-24, 6)]:
				ci.draw_circle(sp, 3.0, Color("#8a7a66", alpha))
			var cb := Vector2(2, -18)
			ci.draw_colored_polygon(_oval(cb + Vector2(0, -9), 5.0, 10.0), Color("#4fb36b", alpha))
			ci.draw_colored_polygon(_oval(cb + Vector2(6, -11), 3.0, 5.0), Color("#4fb36b", alpha))
			var bloom := 1.0 + 0.15 * sin(t * 3.0)
			for k in 5:
				var pa := TAU * k / 5.0 + t * 0.5
				ci.draw_circle(cb + Vector2(0, -20) + Vector2.from_angle(pa) * 4.0 * bloom, 3.2, Color("#ff6fae", alpha))
			ci.draw_circle(cb + Vector2(0, -20), 2.4, Color("#ffd23f", alpha))
		"shelly":
			if not front:
				ci.draw_colored_polygon(_oval(Vector2(0, -2), 30.0, 26.0), Color("#b8783a", alpha))
				ci.draw_colored_polygon(_oval(Vector2(0, -3), 27.0, 23.0), Color("#e0a96a", alpha))
				for p in [Vector2(-20, -14), Vector2(20, -14), Vector2(-24, 6), Vector2(24, 6)]:
					ci.draw_circle(p, 5.5, Color("#b8783a", alpha))
				for i in 4:
					var k5 := fposmod(t * 0.5 + i / 4.0, 1.0)
					ci.draw_arc(Vector2(-18.0 + i * 12.0, -10.0 - k5 * 50.0), 2.5 + i % 2, 0.0, TAU, 10,
						Color(0.85, 0.97, 1.0, alpha * (1.0 - k5)), 1.4, true)
				return
			ci.draw_circle(Vector2(8, -27), 4.0, Color("#fff6f0", alpha))
			ci.draw_arc(Vector2(8, -27), 4.0, 0.0, TAU, 12, Color("#d8c8c0", alpha), 1.0, true)
		"gummy":
			if not front:
				for i in 4:
					var tw2 := 0.5 + 0.5 * sin(t * 5.0 + i * 1.9)
					_twinkle(ci, Vector2(sin(i * 2.7) * 32.0, -30.0 + cos(i * 1.3) * 22.0), 3.5 * tw2, Color(1, 0.8, 0.9, alpha * tw2))
				return
			var cols := [Color("#ffd23f"), Color("#5fd0ff"), Color("#7ad94f"), Color("#ffffff"), Color("#b07cff")]
			for i in 7:
				var a6 := -PI * 0.85 + i * 0.28
				var sp2 := Vector2(cos(a6), sin(a6)) * 20.0 + Vector2(0, -2)
				ci.draw_line(sp2, sp2 + Vector2.from_angle(a6 * 3.0) * 4.0, Color(cols[i % cols.size()], alpha), 2.5, true)
			ci.draw_line(Vector2(0, -30), Vector2(4, -40), Color("#4a7a2a", alpha), 2.0, true)
			ci.draw_circle(Vector2(0, -29), 5.5, Color("#e8364f", alpha))
			ci.draw_circle(Vector2(-1.5, -31), 1.5, Color(1, 1, 1, alpha * 0.7))
		"cog":
			if not front:
				for i in 3:
					var k6 := fposmod(t * 0.6 + i / 3.0, 1.0)
					ci.draw_circle(Vector2(4.0 + k6 * 10.0, -52.0 - k6 * 36.0), 4.0 + k6 * 5.0, Color(1, 1, 1, alpha * 0.7 * (1.0 - k6)))
				return
			var gc := Vector2(0, -44)
			for k in 8:
				var ga := TAU * k / 8.0 + t * 1.5
				ci.draw_line(gc, gc + Vector2.from_angle(ga) * 10.0, Color("#c0c4cc", alpha), 5.0, true)
			ci.draw_circle(gc, 7.0, Color("#dfe3ea", alpha))
			ci.draw_circle(gc, 2.5, Color("#8a6a2e", alpha))
			ci.draw_line(Vector2(12, -26), Vector2(18, -40), Color("#8a6a2e", alpha), 2.0, true)
			ci.draw_circle(Vector2(18, -41), 3.5, Color("#7fe0ff", alpha))
			for sx in [-1.0, 1.0]:
				ci.draw_circle(Vector2(sx * 19.0, -14.0), 2.0, Color("#8a6a2e", alpha))
		"nimbus":
			if not front:
				for i in 5:
					var k7 := fposmod(t * 1.4 + i / 5.0, 1.0)
					var rp := Vector2(-18.0 + i * 9.0, 22.0 + k7 * 30.0)
					ci.draw_line(rp, rp + Vector2(0, 6), Color(0.5, 0.75, 1.0, alpha * (1.0 - k7)), 2.0, true)
				return
		"boo":
			if not front:
				for i in 3:
					var k8 := fposmod(t * 0.4 + i / 3.0, 1.0)
					ci.draw_circle(Vector2(sin(t * 2.0 + i * 2.0) * 22.0, 20.0 - k8 * 70.0), 4.0 * (1.0 - k8),
						Color(0.85, 0.8, 1.0, alpha * 0.6 * (1.0 - k8)))
				return
		"nova":
			var oa := t * 1.6
			var op := Vector2(cos(oa) * 38.0, -6.0 + sin(oa) * 9.0)
			var behind := sin(oa) < 0.0
			if not front:
				for i in 4:
					var tw := 0.5 + 0.5 * sin(t * 4.0 + i * 1.7)
					var sp2 := Vector2(sin(i * 2.3) * 36.0, -40.0 + cos(i * 1.9) * 26.0)
					_twinkle(ci, sp2, 4.0 * tw, Color(1.0, 0.9, 0.5, alpha * tw))
				if behind:
					_planet(ci, op, alpha)
				return
			var star := PackedVector2Array()
			for i in 10:
				star.append(Vector2(0, -32) + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0 + sin(t) * 0.1) * (13.0 if i % 2 == 0 else 6.0))
			ci.draw_colored_polygon(star, Color("#ffd86b", alpha))
			if not behind:
				_planet(ci, op, alpha)


static func _flame(ci: CanvasItem, base: Vector2, w: float, h: float, tilt: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var a := PI * i / 16.0
		var r := sin(a) * pow(sin(a / 2.0), 1.4) * w
		pts.append(base + Vector2(r, -(cos(a) * -0.5 + 0.5) * h).rotated(tilt))
	for i in range(15, 0, -1):
		var a2 := PI * i / 16.0
		var r2 := sin(a2) * pow(sin(a2 / 2.0), 1.4) * w
		pts.append(base + Vector2(-r2, -(cos(a2) * -0.5 + 0.5) * h).rotated(tilt))
	ci.draw_colored_polygon(pts, col)


static func _crystal(ci: CanvasItem, base: Vector2, w: float, h: float, tilt: float, alpha: float) -> void:
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(w, -h * 0.3), Vector2(0, -h), Vector2(-w, -h * 0.3)])
	for i in pts.size():
		pts[i] = base + pts[i].rotated(tilt)
	ci.draw_colored_polygon(pts, Color("#cdefff", alpha))
	var o := pts.duplicate()
	o.append(pts[0])
	ci.draw_polyline(o, Color("#6aa8e0", alpha), 1.5, true)


static func _flake(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	for i in 3:
		var d := Vector2.from_angle(PI * i / 3.0) * r
		ci.draw_line(p - d, p + d, col, 1.4, true)


static func _twinkle(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_line(p + Vector2(-r, 0), p + Vector2(r, 0), col, 1.6, true)
	ci.draw_line(p + Vector2(0, -r), p + Vector2(0, r), col, 1.6, true)


static func _planet(ci: CanvasItem, p: Vector2, alpha: float) -> void:
	ci.draw_circle(p, 6.0, Color("#5fd0ff", alpha))
	ci.draw_arc(p, 9.5, -0.3, PI - 0.3, 14, Color("#ffd86b", alpha), 2.0, true)
