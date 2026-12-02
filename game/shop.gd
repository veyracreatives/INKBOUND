class_name Shop
extends RefCounted
## The shop catalog: Inky's body colors, ribbon (scarf) colors and the color of the ink
## track the player draws. Bought with ink drops (Save.ink_balance()).
##
## An item's look is either one color, or a flowing palette ("rainbow", "lava", "galaxy")
## that moves over time and along the track.

const CATEGORIES := ["inky", "ribbon", "track", "hat", "brush"]
const TITLES := {"inky": "INKY", "ribbon": "RIBBON", "track": "TRACK", "hat": "HATS", "brush": "BLADE"}

const PALETTES := {
	"rainbow": [Color("#ff4d4d"), Color("#ffa53d"), Color("#ffe14d"), Color("#4dd96b"), Color("#4da6ff"), Color("#9b5cff")],
	"lava": [Color("#ff3b1f"), Color("#ff8a1f"), Color("#ffd23f"), Color("#ff6a1f")],
	"galaxy": [Color("#5b2bd6"), Color("#2f6fe4"), Color("#ff5fd2"), Color("#7a3df0")],
	"gold": [Color("#f2b51c"), Color("#ffe27a"), Color("#e09a12"), Color("#ffd34d")],
}

## id, name, look (a color hex or a palette name), price in ink drops. Shimmering looks
## (palettes) are paid with money instead; their price comes from Google Play.
const ITEMS := {
	"inky": [
		{"id": "inky_blue", "name": "Classic Blue", "look": "#3a7bf0", "price": 0},
		{"id": "inky_cherry", "name": "Cherry", "look": "#e8364f", "price": 150},
		{"id": "inky_tangerine", "name": "Tangerine", "look": "#ff7a2e", "price": 150},
		{"id": "inky_lemon", "name": "Lemon", "look": "#f5c518", "price": 200},
		{"id": "inky_mint", "name": "Mint", "look": "#2fc47a", "price": 200},
		{"id": "inky_grape", "name": "Grape", "look": "#8a4fe0", "price": 250},
		{"id": "inky_bubblegum", "name": "Bubblegum", "look": "#ff6fae", "price": 250},
		{"id": "inky_teal", "name": "Ocean", "look": "#18a7a0", "price": 300},
		{"id": "inky_midnight", "name": "Midnight", "look": "#2e3478", "price": 400},
		{"id": "inky_snow", "name": "Snow", "look": "#e9eef7", "price": 400},
		{"id": "inky_charcoal", "name": "Charcoal", "look": "#45434f", "price": 400},
		{"id": "inky_gold", "name": "Golden", "look": "gold", "price": 1200},
		{"id": "inky_galaxy", "name": "Galaxy", "look": "galaxy", "price": 2000},
		{"id": "inky_rainbow", "name": "Rainbow", "look": "rainbow", "price": 2500},
		{"id": "inky_sandstone", "name": "Sandstone", "look": "#e0a96a", "price": -1, "sticker": 1},
		{"id": "inky_ember", "name": "Ember", "look": "#d9442a", "price": -1, "sticker": 4},
		{"id": "inky_ghostly", "name": "Ghostly", "look": "#cfd8ff", "price": -1, "sticker": 6},
		{"id": "inky_stardust", "name": "Stardust", "look": "#b07cff", "price": -1, "sticker": 9},
	],
	"ribbon": [
		{"id": "ribbon_orange", "name": "Sunset", "look": "#ff6a3d", "price": 0},
		{"id": "ribbon_red", "name": "Ruby", "look": "#e8364f", "price": 0},
		{"id": "ribbon_yellow", "name": "Sunshine", "look": "#ffc93c", "price": 0},
		{"id": "ribbon_green", "name": "Leaf", "look": "#3ccf7a", "price": 0},
		{"id": "ribbon_purple", "name": "Violet", "look": "#a15cf0", "price": 0},
		{"id": "ribbon_pink", "name": "Rose", "look": "#ff7ab8", "price": 0},
		{"id": "ribbon_sky", "name": "Sky", "look": "#4aa8ff", "price": 120},
		{"id": "ribbon_snow", "name": "Snow", "look": "#f4f4f8", "price": 120},
		{"id": "ribbon_night", "name": "Night", "look": "#2a2a44", "price": 150},
		{"id": "ribbon_teal", "name": "Lagoon", "look": "#1fb5b0", "price": 150},
		{"id": "ribbon_gold", "name": "Gold", "look": "gold", "price": 800},
		{"id": "ribbon_lava", "name": "Lava", "look": "lava", "price": 1400},
		{"id": "ribbon_rainbow", "name": "Rainbow", "look": "rainbow", "price": 1800},
		{"id": "ribbon_icicle", "name": "Icicle", "look": "#9fe3ff", "price": -1, "sticker": 2},
		{"id": "ribbon_cottoncandy", "name": "Cotton Candy", "look": "#ffb3d9", "price": -1, "sticker": 5},
		{"id": "ribbon_thunder", "name": "Thunder", "look": "#5a6f9a", "price": -1, "sticker": 8},
	],
	"track": [
		{"id": "track_blue", "name": "Classic Ink", "look": "#2f6fe4", "price": 0},
		{"id": "track_crimson", "name": "Crimson", "look": "#e23b4e", "price": 200},
		{"id": "track_orange", "name": "Orange Pop", "look": "#ff8a2a", "price": 200},
		{"id": "track_lime", "name": "Lime", "look": "#52c93a", "price": 250},
		{"id": "track_purple", "name": "Royal", "look": "#8b4fe0", "price": 250},
		{"id": "track_pink", "name": "Pink Pop", "look": "#ff5fa8", "price": 250},
		{"id": "track_teal", "name": "Lagoon", "look": "#13a6a0", "price": 300},
		{"id": "track_black", "name": "Night Ink", "look": "#2b2940", "price": 350},
		{"id": "track_chalk", "name": "Chalk", "look": "#f2f2f7", "price": 350},
		{"id": "track_gold", "name": "Gold Leaf", "look": "gold", "price": 1000},
		{"id": "track_lava", "name": "Lava", "look": "lava", "price": 1500},
		{"id": "track_galaxy", "name": "Galaxy", "look": "galaxy", "price": 1800},
		{"id": "track_rainbow", "name": "Rainbow", "look": "rainbow", "price": 2000},
		{"id": "track_clover", "name": "Clover", "look": "#3fae5a", "price": -1, "sticker": 0},
		{"id": "track_coral", "name": "Coral", "look": "#ff7f6e", "price": -1, "sticker": 3},
		{"id": "track_brass", "name": "Brass", "look": "#c9a23a", "price": -1, "sticker": 7},
	],
	# Playable characters (picked on the character screen, not in the shop's tabs).
	# "boss": beating that boss (any difficulty) unlocks it instead of a price.
	"character": [
		{"id": "char_inky", "name": "Inky", "look": "#3a7bf0", "price": 0},
		{"id": "char_sprout", "name": "Sprout", "look": "#7ad94f", "price": 600},
		{"id": "char_splash", "name": "Splash", "look": "#3fc8ff", "price": 900},
		{"id": "char_volt", "name": "Volt", "look": "#ffd23f", "price": 1200},
		{"id": "char_frost", "name": "Frost", "look": "#eaf6ff", "price": -1, "boss": "ice"},
		{"id": "char_blaze", "name": "Blaze", "look": "#ff6a2a", "price": -1, "boss": "fire"},
		{"id": "char_nova", "name": "Nova", "look": "#8a4fe0", "price": 2000},
		{"id": "char_rocky", "name": "Rocky", "look": "#b8a48c", "price": 700},
		{"id": "char_shelly", "name": "Shelly", "look": "#3fbfa8", "price": 1000},
		{"id": "char_gummy", "name": "Gummy", "look": "#ff6fae", "price": 1100},
		{"id": "char_cog", "name": "Cog", "look": "#d9a441", "price": 1500},
		{"id": "char_nimbus", "name": "Nimbus", "look": "#e6ecf5", "price": 1600},
		{"id": "char_boo", "name": "Boo", "look": "#f4f0ff", "price": -1, "sticker": 6},
	],
	# Hats and glasses Inky wears (drawn by draw_hat, built in 3D by Inky3D).
	"hat": [
		{"id": "hat_none", "name": "No Hat", "look": "#d8d0c4", "price": 0},
		{"id": "hat_party", "name": "Party Hat", "look": "#ff5fa8", "price": 200},
		{"id": "hat_beanie", "name": "Cozy Beanie", "look": "#4da6ff", "price": 250},
		{"id": "hat_bow", "name": "Big Bow", "look": "#ff6fae", "price": 250},
		{"id": "glasses_cool", "name": "Cool Shades", "look": "#2a2148", "price": 300},
		{"id": "hat_santa", "name": "Santa Hat", "look": "#e8364f", "price": 350},
		{"id": "hat_top", "name": "Top Hat", "look": "#2b2940", "price": 400},
		{"id": "glasses_star", "name": "Star Glasses", "look": "#ffd23f", "price": 450},
		{"id": "hat_wizard", "name": "Wizard Hat", "look": "#6a3fd6", "price": 600},
		{"id": "hat_crown", "name": "Royal Crown", "look": "#f2b51c", "price": 1200},
	],
	# Inky's blade in boss fights. Not for sale: each is earned by beating a boss on
	# Nightmare ("earn" is the boss; price -1 means it can't be bought).
	"brush": [
		{"id": "brush_ink", "name": "Ink Blade", "look": "#2f6fe4", "price": 0},
		{"id": "brush_frost", "name": "Frost Blade", "look": "#7fd6ff", "price": -1, "earn": "ice"},
		{"id": "brush_ember", "name": "Ember Blade", "look": "#ff7a2e", "price": -1, "earn": "fire"},
	],
}

## Ribbon ids in the order of the old scarf picker (Save.scarf), for older saves.
const OLD_SCARVES := ["ribbon_orange", "ribbon_red", "ribbon_yellow", "ribbon_green", "ribbon_purple", "ribbon_pink"]


static func items(cat: String) -> Array:
	return ITEMS.get(cat, [])


static func item(id: String) -> Dictionary:
	for cat in ITEMS:
		for it in ITEMS[cat]:
			if it.id == id:
				return it
	return {}


static func category_of(id: String) -> String:
	for cat in ITEMS:
		for it in ITEMS[cat]:
			if it.id == id:
				return cat
	return ""


static func default_id(cat: String) -> String:
	return String(items(cat)[0].id)


## Items that every player has from the start.
static func free_ids() -> Array:
	var out := []
	for cat in ITEMS:
		for it in ITEMS[cat]:
			if int(it.price) == 0:
				out.append(it.id)
	return out


static func is_special(id: String) -> bool:
	return PALETTES.has(String(item(id).get("look", "")))


## The shimmering looks are bought with real money through Google Play (Store), not ink.
static func is_money(id: String) -> bool:
	return is_special(id)


## The item's color at a moment. phase (0..1, wraps) picks a spot in a flowing palette,
## e.g. time for Inky's body, or time plus distance along the track.
static func color(id: String, phase := 0.0) -> Color:
	var look := String(item(id).get("look", "#3a7bf0"))
	if not PALETTES.has(look):
		return Color(look)
	var pal: Array = PALETTES[look]
	var f := fposmod(phase, 1.0) * pal.size()
	var i := int(f)
	return (pal[i] as Color).lerp(pal[(i + 1) % pal.size()], smoothstep(0.0, 1.0, f - i))


## The boss whose defeat (any difficulty) unlocks this character ("" if bought).
static func boss_unlock(id: String) -> String:
	return String(item(id).get("boss", ""))


## The sticker-book page (world) whose completion earns this item, or -1.
static func sticker_page(id: String) -> int:
	return int(item(id).get("sticker", -1))


## The boss whose Nightmare win earns this item ("" if it's bought or free).
static func earned_by(id: String) -> String:
	return String(item(id).get("earn", ""))


## The blade earned by beating this boss on Nightmare ("" if none).
static func brush_for_boss(boss_id: String) -> String:
	for it in ITEMS.brush:
		if String(it.get("earn", "")) == boss_id:
			return String(it.id)
	return ""


## The color a blade's swing leaves behind (and its glow on a perfect parry).
static func brush_glow(id: String) -> Color:
	match id:
		"brush_frost":
			return Color(0.55, 0.9, 1.0)
		"brush_ember":
			return Color(1.0, 0.5, 0.15)
	return Color(1.0, 0.85, 0.35)


## Draws one of Inky's blades: a shaft held at pivot, pointing along ang, sc times life size.
## Ink: a leaf of dark ink on a wooden brush. Frost: a jagged ice crystal on a pale shaft,
## glinting. Ember: a blackened blade with a glowing molten edge and a flame at its tip.
static func draw_brush(ci: CanvasItem, pivot: Vector2, ang: float, sc: float, id: String, t: float, glow := false) -> void:
	var d := Vector2.from_angle(ang)
	var n := d.orthogonal()
	var grip := pivot - d * 8.0 * sc
	var band := pivot + d * 18.0 * sc
	var tip := pivot + d * 66.0 * sc
	var base := band + d * 3.0 * sc
	var shaft := Color("#9a5a2e")
	var shaft_o := Color(0.25, 0.12, 0.06)
	var ring := Color("#ffc93c")
	var fill := Color(0.08, 0.1, 0.3)
	var edge := Color(0.35, 0.55, 1.0, 0.8)
	var line := Color(0.04, 0.04, 0.12)
	var blade := PackedVector2Array([base - n * 7.0 * sc, base + d * 20.0 * sc - n * 8.0 * sc, tip,
		base + d * 20.0 * sc + n * 6.0 * sc, base + n * 6.0 * sc])
	match id:
		"brush_frost":
			shaft = Color("#d8ecfa")
			shaft_o = Color("#2b4a6b")
			ring = Color("#eef7ff")
			fill = Color("#bfeaff")
			edge = Color(1, 1, 1, 0.95)
			line = Color("#2b4a6b")
			# Jagged, like a shard of ice.
			blade = PackedVector2Array([base - n * 7.0 * sc, base + d * 10.0 * sc - n * 11.0 * sc, base + d * 18.0 * sc - n * 6.0 * sc,
				base + d * 30.0 * sc - n * 10.0 * sc, tip + d * 4.0 * sc, base + d * 34.0 * sc + n * 8.0 * sc,
				base + d * 22.0 * sc + n * 5.0 * sc, base + d * 12.0 * sc + n * 10.0 * sc, base + n * 6.0 * sc])
			UiKit.draw_glow(ci, base.lerp(tip, 0.5), 34.0 * sc, Color(0.6, 0.9, 1.0, 0.35))
		"brush_ember":
			shaft = Color("#3a2420")
			shaft_o = Color(0.08, 0.03, 0.03)
			fill = Color("#3a0d08")
			edge = Color(1.0, 0.55 + 0.25 * sin(t * 8.0), 0.15, 1.0)
			line = Color(0.1, 0.02, 0.02)
			blade = PackedVector2Array([base - n * 8.0 * sc, base + d * 24.0 * sc - n * 9.0 * sc, tip + d * 2.0 * sc,
				base + d * 26.0 * sc + n * 5.0 * sc, base + d * 12.0 * sc + n * 8.0 * sc, base + n * 6.0 * sc])
			UiKit.draw_glow(ci, base.lerp(tip, 0.6), 36.0 * sc, Color(1.0, 0.45, 0.1, 0.4 + 0.1 * sin(t * 6.0)))
	if glow:
		UiKit.draw_glow(ci, base.lerp(tip, 0.5), 50.0 * sc, Color(brush_glow(id), 0.8))
	# Shaft and band.
	ci.draw_line(grip, band, shaft_o, 9.0 * sc, true)
	ci.draw_line(grip, band, shaft, 5.0 * sc, true)
	ci.draw_line(band - n * 6.0 * sc, band + n * 6.0 * sc, shaft_o, 9.0 * sc, true)
	ci.draw_line(band - n * 5.0 * sc, band + n * 5.0 * sc, ring, 5.0 * sc, true)
	ci.draw_colored_polygon(blade, fill)
	match id:
		"brush_frost":
			# Facets and a glint running up the edge.
			ci.draw_colored_polygon(PackedVector2Array([base, base + d * 30.0 * sc - n * 6.0 * sc, tip]), Color("#8fd8ff"))
			var g := fposmod(t * 0.7, 1.0)
			ci.draw_circle(base.lerp(tip, g), 3.0 * sc, Color(1, 1, 1, 1.0 - g))
			var star := tip + d * 2.0 * sc
			var sl := (5.0 + 3.0 * sin(t * 5.0)) * sc
			ci.draw_line(star - d * sl, star + d * sl, Color.WHITE, 2.0, true)
			ci.draw_line(star - n * sl, star + n * sl, Color.WHITE, 2.0, true)
		"brush_ember":
			# A molten edge and a flame dancing off the tip.
			ci.draw_line(blade[1], blade[2], edge, 3.5 * sc, true)
			ci.draw_line(blade[2], blade[3], edge, 3.0 * sc, true)
			var fl := tip + d * 2.0 * sc
			var up := Vector2.UP.lerp(d, 0.3).normalized()
			var fh := (16.0 + 5.0 * sin(t * 13.0)) * sc
			ci.draw_colored_polygon(PackedVector2Array([fl - up.orthogonal() * 5.0 * sc, fl + up * fh, fl + up.orthogonal() * 5.0 * sc]),
				Color(1.0, 0.45, 0.1, 0.9))
			ci.draw_colored_polygon(PackedVector2Array([fl - up.orthogonal() * 2.5 * sc, fl + up * fh * 0.6, fl + up.orthogonal() * 2.5 * sc]),
				Color(1.0, 0.85, 0.35))
		_:
			ci.draw_line(base + d * 4.0 * sc, tip - d * 6.0 * sc, edge, 2.5 * sc, true)
	var o := blade.duplicate()
	o.append(blade[0])
	ci.draw_polyline(o, line, 2.0, true)


## Outline / shadow shade of a color (light colors get a stronger darkening).
## Draws a hat (or glasses) on a 2D Inky, in his own coordinates (body radius 25, the
## top of his head around y = -28, eyes at (+-9, -2)). "hat_none" draws nothing.
static func draw_hat(ci: CanvasItem, id: String, t: float, alpha := 1.0) -> void:
	var ink := Color("#2a2148", alpha)
	var col := Color(color(id), alpha)
	var white := Color(1, 1, 1, alpha)
	var gold := Color("#ffd23f", alpha)
	match id:
		"hat_party":
			var tri := PackedVector2Array([Vector2(-16, -24), Vector2(4, -66), Vector2(16, -24)])
			ci.draw_colored_polygon(_hat_grow(tri, 3.0), ink)
			ci.draw_colored_polygon(tri, col)
			for k in [0.35, 0.65]:
				ci.draw_line(Vector2(-16, -24).lerp(Vector2(4, -66), k), Vector2(16, -24).lerp(Vector2(4, -66), k), gold, 4.0, true)
			ci.draw_circle(Vector2(4, -68), 6.0, ink)
			ci.draw_circle(Vector2(4, -68), 4.5, gold)
		"hat_beanie":
			ci.draw_circle(Vector2(0, -27), 21.0, ink)
			ci.draw_circle(Vector2(0, -27), 18.5, col)
			ci.draw_rect(Rect2(-23, -27, 46, 30), Color(0, 0, 0, 0))
			ci.draw_rect(Rect2(-22, -28, 44, 9), ink)
			ci.draw_rect(Rect2(-20, -27, 40, 7), col.lightened(0.35))
			ci.draw_circle(Vector2(0, -50), 7.5, ink)
			ci.draw_circle(Vector2(0, -50), 6.0, white)
		"hat_top":
			ci.draw_rect(Rect2(-26, -32, 52, 8), ink)
			ci.draw_rect(Rect2(-16, -68, 32, 38), ink)
			ci.draw_rect(Rect2(-14, -66, 28, 34), col)
			ci.draw_rect(Rect2(-14, -42, 28, 7), Color("#e8364f", alpha))
			ci.draw_rect(Rect2(-24, -30, 48, 4), col)
		"hat_crown":
			var pts := PackedVector2Array([Vector2(-19, -24), Vector2(-19, -46), Vector2(-10, -36), Vector2(0, -52),
				Vector2(10, -36), Vector2(19, -46), Vector2(19, -24)])
			ci.draw_colored_polygon(_hat_grow(pts, 3.0), ink)
			ci.draw_colored_polygon(pts, col)
			ci.draw_circle(Vector2(0, -31), 4.0, Color("#e8364f", alpha))
			ci.draw_circle(Vector2(-11, -30), 3.0, Color("#4da6ff", alpha))
			ci.draw_circle(Vector2(11, -30), 3.0, Color("#4dd96b", alpha))
			ci.draw_circle(Vector2(-5, -44), 2.0, Color(1, 1, 1, 0.6 * alpha))
		"hat_wizard":
			var cone := PackedVector2Array([Vector2(-17, -30), Vector2(10, -86), Vector2(17, -30)])
			ci.draw_colored_polygon(_hat_grow(cone, 3.0), ink)
			ci.draw_colored_polygon(cone, col)
			ci.draw_colored_polygon(_ellipse(Vector2(0, -29), 30.0, 8.5), ink)
			ci.draw_colored_polygon(_ellipse(Vector2(0, -29), 27.0, 6.5), col)
			_hat_star(ci, Vector2(2, -54), 6.0 + sin(t * 4.0), gold)
			ci.draw_circle(Vector2(-5, -42), 2.0, gold)
		"hat_santa":
			var flop := sin(t * 3.0) * 3.0
			var cone2 := PackedVector2Array([Vector2(-18, -26), Vector2(-2, -58), Vector2(22 + flop, -48), Vector2(18, -26)])
			ci.draw_colored_polygon(_hat_grow(cone2, 3.0), ink)
			ci.draw_colored_polygon(cone2, col)
			ci.draw_rect(Rect2(-22, -31, 44, 10), ink)
			ci.draw_rect(Rect2(-20, -30, 40, 8), white)
			ci.draw_circle(Vector2(24 + flop, -48), 7.0, ink)
			ci.draw_circle(Vector2(24 + flop, -48), 5.5, white)
		"hat_bow":
			var c := Vector2(10, -28)
			for s in [-1.0, 1.0]:
				var wing := PackedVector2Array([c, c + Vector2(s * 17.0, -11.0), c + Vector2(s * 17.0, 9.0)])
				ci.draw_colored_polygon(_hat_grow(wing, 2.5), ink)
				ci.draw_colored_polygon(wing, col)
			ci.draw_circle(c, 5.5, ink)
			ci.draw_circle(c, 4.0, col.lightened(0.3))
		"glasses_cool":
			for x in [-9.0, 9.0]:
				ci.draw_rect(Rect2(x - 8.5, -8, 17, 11), ink)
				ci.draw_line(Vector2(x - 5, -6), Vector2(x - 1, -6), Color(1, 1, 1, 0.5 * alpha), 2.0)
			ci.draw_line(Vector2(-1, -5), Vector2(1, -5), ink, 2.5)
		"glasses_star":
			for x in [-10.0, 10.0]:
				_hat_star(ci, Vector2(x, -3), 11.0, ink)
				_hat_star(ci, Vector2(x, -3), 8.5, col)
				ci.draw_circle(Vector2(x, -3), 3.5, Color("#2a2148", 0.35 * alpha))
			ci.draw_line(Vector2(-2, -4), Vector2(2, -4), ink, 2.5)


static func _ellipse(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func _hat_grow(pts: PackedVector2Array, by: float) -> PackedVector2Array:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + (p - c).normalized() * by)
	return out


static func _hat_star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, col)


static func dark(c: Color) -> Color:
	return c.darkened(0.62 if c.get_luminance() > 0.7 else 0.5)


## Draws an ink stroke along pts in the look of track item id (the drawn road).
static func draw_track(ci: CanvasItem, pts: PackedVector2Array, id: String, time: float, width := 1.0) -> void:
	if pts.is_empty():
		return
	var w_out := 22.0 * width
	var w_in := 14.0 * width
	if not is_special(id):
		var c := color(id)
		var d := dark(c)
		var shine := c.lerp(Color.WHITE, 0.6)
		shine.a = 0.8
		if pts.size() == 1:
			ci.draw_circle(pts[0], w_out * 0.5, d)
			ci.draw_circle(pts[0], w_in * 0.5, c)
			return
		ci.draw_polyline(pts, d, w_out, true)
		ci.draw_circle(pts[0], w_out * 0.5, d)
		ci.draw_circle(pts[pts.size() - 1], w_out * 0.5, d)
		ci.draw_polyline(pts, c, w_in, true)
		ci.draw_circle(pts[0], w_in * 0.5, c)
		ci.draw_circle(pts[pts.size() - 1], w_in * 0.5, c)
		ci.draw_polyline(pts, shine, 4.0 * width, true)
		return
	# Flowing palette: a color per point, moving along the stroke.
	var cols := PackedColorArray()
	var darks := PackedColorArray()
	var shines := PackedColorArray()
	for j in pts.size():
		var c2 := color(id, (pts[j].x - pts[j].y) * 0.0016 - time * 0.45)
		cols.append(c2)
		darks.append(dark(c2))
		var sh := c2.lerp(Color.WHITE, 0.6)
		sh.a = 0.8
		shines.append(sh)
	if pts.size() == 1:
		ci.draw_circle(pts[0], w_out * 0.5, darks[0])
		ci.draw_circle(pts[0], w_in * 0.5, cols[0])
		return
	ci.draw_polyline_colors(pts, darks, w_out, true)
	ci.draw_circle(pts[0], w_out * 0.5, darks[0])
	ci.draw_circle(pts[pts.size() - 1], w_out * 0.5, darks[darks.size() - 1])
	ci.draw_polyline_colors(pts, cols, w_in, true)
	ci.draw_circle(pts[0], w_in * 0.5, cols[0])
	ci.draw_circle(pts[pts.size() - 1], w_in * 0.5, cols[cols.size() - 1])
	ci.draw_polyline_colors(pts, shines, 4.0 * width, true)
