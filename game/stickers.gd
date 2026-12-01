class_name Stickers
extends RefCounted
## The sticker book: three little critters lost in each world. They sit on rare islands
## (in endless and in levels); Inky rescues one by walking past it, and it becomes a
## sticker. A full page (all three of a world) earns that page's look in the shop.
## Critters are drawn here from a body shape plus a few features, in the world's colors.

class Critter:
	var pos := Vector2.ZERO
	var id := ""
	var phase := 0.0
	var found := false
	## world time it was rescued (for its happy hop away).
	var found_at := 0.0

## Per world: [id, name, shape, body, accent, features].
const PAGES := [
	[["bumble", "Bumble", "round", "#ffd23f", "#2a2148", ["stripes", "wings"]],
	 ["sprout", "Sprout", "bean", "#7ad94f", "#3fae3a", ["leaf"]],
	 ["hoppy", "Hoppy", "round", "#ffb3c9", "#ffffff", ["ears_long"]]],
	[["prickles", "Prickles", "bean", "#4fb36b", "#ffe36b", ["spikes", "bow"]],
	 ["sandy", "Sandy", "wide", "#f2c27a", "#c98a4a", ["ears_pointy"]],
	 ["scuttle", "Scuttle", "wide", "#ff7a5a", "#ffd0b0", ["antenna"]]],
	[["pip", "Pip", "drop", "#f4f8ff", "#ff8a3d", ["hat_cone"]],
	 ["flurry", "Flurry", "round", "#9fe3ff", "#ffffff", ["spikes"]],
	 ["mitts", "Mitts", "round", "#ffffff", "#8ab4ff", ["ears_round"]]],
	[["bubbles", "Bubbles", "round", "#5fd0ff", "#ffffff", ["fins"]],
	 ["shelly", "Shelly", "wide", "#ff8fb1", "#ffd9e6", ["spots"]],
	 ["coral", "Coral", "bean", "#ff7f6e", "#ffd0c0", ["antenna", "fins"]]],
	[["cinder", "Cinder", "drop", "#ff6a2a", "#ffd23f", ["flame"]],
	 ["pebble", "Pebble", "round", "#7a6a7e", "#ff8a3d", ["horns"]],
	 ["sizzle", "Sizzle", "bean", "#ffb03a", "#ff3b1f", ["flame", "ears_pointy"]]],
	[["gummy", "Gummy", "drop", "#ff5fa8", "#ffd1ea", ["spots"]],
	 ["sprinkle", "Sprinkle", "round", "#fff0f6", "#ff8fc4", ["hat_cone", "spots"]],
	 ["taffy", "Taffy", "bean", "#b07cff", "#ffd23f", ["bow"]]],
	[["boo", "Boo", "ghost", "#f4f0ff", "#9fffe0", []],
	 ["pumpy", "Pumpy", "wide", "#ff8a2a", "#4a7a2a", ["leaf"]],
	 ["batty", "Batty", "round", "#6a5a8a", "#ff8fb1", ["wings", "ears_pointy"]]],
	[["tock", "Tock", "round", "#e8b84a", "#8a5a30", ["gear"]],
	 ["sprocket", "Sprocket", "bean", "#c0c4cc", "#ff8a3d", ["antenna"]],
	 ["tinker", "Tinker", "wide", "#d99a6a", "#4f7a8a", ["hat_cone"]]],
	[["nimbus", "Nimbus", "wide", "#c9d2e4", "#7a84a8", ["bolt"]],
	 ["zap", "Zap", "drop", "#ffe14d", "#3f6db3", ["bolt"]],
	 ["gusty", "Gusty", "round", "#9fc8ff", "#ffffff", ["wings"]]],
	[["comet", "Comet", "drop", "#7fe0ff", "#ffffff", ["star"]],
	 ["orbit", "Orbit", "round", "#b07cff", "#ffd86b", ["halo"]],
	 ["zib", "Zib", "bean", "#7ad94f", "#ff7ab8", ["antenna", "spots"]]],
]
## The look a full page earns (shop item ids, see Shop.ITEMS "sticker").
const REWARDS := ["track_clover", "inky_sandstone", "ribbon_icicle", "track_coral", "inky_ember",
	"ribbon_cottoncandy", "inky_ghostly", "track_brass", "ribbon_thunder", "inky_stardust"]
const DUPLICATE_DROPS := 5
const INK := Color("#2a2148")


static func count_all() -> int:
	return PAGES.size() * 3


static func info(id: String) -> Dictionary:
	for w in PAGES.size():
		for c in PAGES[w]:
			if c[0] == id:
				return {"id": c[0], "name": c[1], "shape": c[2], "body": Color(c[3]), "accent": Color(c[4]),
					"feats": c[5], "world": w}
	return {}


## The Save autoload, looked up at run time (so this class also loads in test runners).
static func _save() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Save")


static func found_list() -> Array:
	return _save().goals.get("stickers", [])


static func has(id: String) -> bool:
	return id in found_list()


static func found_count() -> int:
	return found_list().size()


static func page_count(w: int) -> int:
	var n := 0
	for c in PAGES[w]:
		if has(c[0]):
			n += 1
	return n


static func page_done(w: int) -> bool:
	return w >= 0 and w < PAGES.size() and page_count(w) == 3


## Adds a sticker. Returns "new", "page" (new and it filled its page) or "dupe".
static func add(id: String) -> String:
	if has(id):
		return "dupe"
	var list: Array = found_list().duplicate()
	list.append(id)
	_save().goals["stickers"] = list
	_save().write()
	var w := int(info(id).get("world", -1))
	return "page" if page_done(w) else "new"


## A critter for an island of world w: one you haven't found yet when there is one.
## Always uses the rng the same way, so seeded runs (daily, challenges) stay the same.
static func pick(w: int, rng: RandomNumberGenerator) -> String:
	var page: Array = PAGES[w % PAGES.size()]
	var roll := rng.randi()
	var missing := []
	for c in page:
		if not has(c[0]):
			missing.append(c[0])
	if not missing.is_empty():
		return String(missing[roll % missing.size()])
	return String(page[roll % page.size()][0])


# ------------------------------------------------------------------ drawing

## Draws a critter centred at `at`, about 70 px tall at sc 1. silhouette: a dark
## mystery shape (for stickers not found yet).
static func draw(ci: CanvasItem, at: Vector2, sc: float, id: String, t: float, silhouette := false) -> void:
	var c := info(id)
	if c.is_empty():
		return
	var body: Color = c.body
	var acc: Color = c.accent
	if silhouette:
		body = Color(INK, 0.28)
		acc = Color(INK, 0.28)
	var bob := sin(t * 3.0 + at.x * 0.01) * 2.5 * sc
	var o := at + Vector2(0, bob)
	var feats: Array = c.feats
	# Behind the body.
	for f in feats:
		_feature_back(ci, String(f), o, sc, body, acc, t, silhouette)
	var shape := _shape(String(c.shape), o, sc, t)
	if not silhouette:
		ci.draw_colored_polygon(_grow(shape, o, 4.0 * sc), INK)
	ci.draw_colored_polygon(shape, body)
	if not silhouette:
		# A lighter belly and a shine.
		ci.draw_circle(o + Vector2(0, 12) * sc, 15.0 * sc, Color(body.lightened(0.35), 0.8))
		ci.draw_circle(o + Vector2(-13, -14) * sc, 5.0 * sc, Color(1, 1, 1, 0.55))
	for f in feats:
		_feature_front(ci, String(f), o, sc, body, acc, t, silhouette)
	if silhouette:
		UiKit.draw_text(ci, "?", o.x, o.y + 14.0 * sc, int(40 * sc), Color(1, 1, 1, 0.8))
		return
	_face(ci, o, sc, t)


static func _shape(kind: String, o: Vector2, sc: float, t: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 36
	for i in n:
		var a := TAU * i / n
		var v := Vector2(cos(a), sin(a))
		match kind:
			"bean":
				v *= Vector2(25, 33)
			"wide":
				v *= Vector2(36, 25)
			"drop":
				v *= Vector2(28, 28)
				if v.y < 0.0:
					v.y *= 1.0 + 0.55 * pow(maxf(0.0, -sin(a)), 3.0)
					v.x *= 1.0 - 0.45 * pow(maxf(0.0, -sin(a)), 2.0)
			"ghost":
				v *= Vector2(28, 30)
				if v.y > 0.0:
					v.y = 30.0 + sin(a * 5.0 + t * 6.0) * 4.0
			_:
				v *= Vector2(30, 30)
		pts.append(o + v * sc)
	return pts


static func _grow(pts: PackedVector2Array, o: Vector2, by: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + (p - o).normalized() * by)
	return out


static func _face(ci: CanvasItem, o: Vector2, sc: float, t: float) -> void:
	var blink := fmod(t + o.x * 0.003, 3.4) < 0.12
	for sx in [-1.0, 1.0]:
		var e := o + Vector2(sx * 10.0, -4.0) * sc
		if blink:
			ci.draw_line(e + Vector2(-5, 0) * sc, e + Vector2(5, 0) * sc, INK, 3.0 * sc, true)
		else:
			ci.draw_circle(e, 6.5 * sc, Color.WHITE)
			ci.draw_circle(e + Vector2(0.8, 1.0) * sc, 4.2 * sc, INK)
			ci.draw_circle(e + Vector2(-1.2, -1.6) * sc, 1.6 * sc, Color.WHITE)
		ci.draw_circle(o + Vector2(sx * 17.0, 6.0) * sc, 4.5 * sc, Color(1.0, 0.45, 0.55, 0.45))
	ci.draw_arc(o + Vector2(0, 5) * sc, 5.0 * sc, 0.3, PI - 0.3, 10, INK, 2.5 * sc, true)


static func _feature_back(ci: CanvasItem, f: String, o: Vector2, sc: float, body: Color, acc: Color, t: float,
		sil: bool) -> void:
	var line := Color(INK, 0.0 if sil else 1.0)
	match f:
		"wings":
			var flap := sin(t * 14.0) * 0.25
			for sx in [-1.0, 1.0]:
				var w := o + Vector2(sx * 28.0, -8.0) * sc
				var pts := PackedVector2Array()
				for i in 12:
					var a := TAU * i / 12.0
					pts.append(w + Vector2(cos(a) * 15.0, sin(a) * 9.0).rotated(sx * (0.5 + flap)) * sc)
				ci.draw_colored_polygon(pts, Color(1, 1, 1, 0.75) if not sil else body)
				pts.append(pts[0])
				ci.draw_polyline(pts, line, 2.0 * sc, true)
		"fins":
			for sx in [-1.0, 1.0]:
				var b := o + Vector2(sx * 27.0, 6.0) * sc
				ci.draw_colored_polygon(PackedVector2Array([b, b + Vector2(sx * 14.0, -10.0) * sc, b + Vector2(sx * 12.0, 10.0) * sc]),
					acc if not sil else body)
		"halo":
			ci.draw_arc(o + Vector2(0, -6) * sc, 40.0 * sc, 0.0, TAU, 32, Color(acc, 0.9), 4.0 * sc, true)
		"ears_long":
			for sx in [-1.0, 1.0]:
				var b := o + Vector2(sx * 11.0, -24.0) * sc
				var pts := PackedVector2Array()
				for i in 14:
					var a := TAU * i / 14.0
					pts.append(b + Vector2(cos(a) * 7.0, sin(a) * 20.0 - 16.0).rotated(sx * 0.2) * sc)
				ci.draw_colored_polygon(_grow(pts, b + Vector2(0, -16) * sc, 3.0 * sc), line)
				ci.draw_colored_polygon(pts, body)
				ci.draw_circle(b + Vector2(sx * 2.0, -18.0) * sc, 3.5 * sc, Color(1.0, 0.6, 0.7, 0.0 if sil else 0.8))


static func _feature_front(ci: CanvasItem, f: String, o: Vector2, sc: float, body: Color, acc: Color, t: float,
		sil: bool) -> void:
	var line := Color(INK, 0.0 if sil else 1.0)
	var top := o + Vector2(0, -28) * sc
	match f:
		"stripes":
			for y in [6.0, 17.0]:
				ci.draw_line(o + Vector2(-24, y) * sc, o + Vector2(24, y) * sc, acc, 5.0 * sc, true)
		"spots":
			for p in [Vector2(-15, 14), Vector2(13, 16), Vector2(18, -10)]:
				ci.draw_circle(o + p * sc, 4.0 * sc, acc)
		"leaf":
			var s := top + Vector2(0, -4) * sc
			ci.draw_line(s + Vector2(0, 6) * sc, s, line, 3.0 * sc, true)
			ci.draw_colored_polygon(PackedVector2Array([s, s + Vector2(16, -10) * sc, s + Vector2(6, -2) * sc]), acc)
			ci.draw_colored_polygon(PackedVector2Array([s, s + Vector2(-12, -12) * sc, s + Vector2(-4, -2) * sc]), acc)
		"spikes":
			for i in 5:
				var x := -18.0 + i * 9.0
				var b := o + Vector2(x, -26.0 + absf(x) * 0.25) * sc
				ci.draw_colored_polygon(PackedVector2Array([b + Vector2(-5, 3) * sc, b + Vector2(0, -12) * sc, b + Vector2(5, 3) * sc]), acc)
		"ears_pointy":
			for sx in [-1.0, 1.0]:
				var b := o + Vector2(sx * 16.0, -20.0) * sc
				var tri := PackedVector2Array([b + Vector2(-8, 4) * sc, b + Vector2(sx * 6.0, -18.0) * sc, b + Vector2(9, 4) * sc])
				ci.draw_colored_polygon(_grow(tri, b, 2.5 * sc), line)
				ci.draw_colored_polygon(tri, body)
		"ears_round":
			for sx in [-1.0, 1.0]:
				var b := o + Vector2(sx * 20.0, -22.0) * sc
				ci.draw_circle(b, 10.0 * sc, line)
				ci.draw_circle(b, 7.5 * sc, body)
				ci.draw_circle(b, 4.0 * sc, acc)
		"antenna":
			for sx in [-1.0, 1.0]:
				var b := o + Vector2(sx * 8.0, -26.0) * sc
				var tip := b + Vector2(sx * 8.0, -16.0 + sin(t * 5.0 + sx) * 2.0) * sc
				ci.draw_line(b, tip, line, 2.5 * sc, true)
				ci.draw_circle(tip, 4.5 * sc, acc)
		"horns":
			for sx in [-1.0, 1.0]:
				var b := o + Vector2(sx * 14.0, -22.0) * sc
				ci.draw_colored_polygon(PackedVector2Array([b + Vector2(-5, 2) * sc, b + Vector2(sx * 7.0, -14.0) * sc, b + Vector2(5, 2) * sc]), acc)
		"flame":
			var fl := sin(t * 12.0) * 2.0
			var pts := PackedVector2Array([top + Vector2(-10, 4) * sc, top + Vector2(-4, -12 + fl) * sc, top + Vector2(0, -6) * sc,
				top + Vector2(5, -20 - fl) * sc, top + Vector2(11, 4) * sc])
			ci.draw_colored_polygon(pts, acc)
			ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-4, 4) * sc, top + Vector2(3, -9) * sc, top + Vector2(6, 4) * sc]),
				Color(1, 0.95, 0.6, 0.0 if sil else 1.0))
		"hat_cone":
			var b := top + Vector2(0, 4) * sc
			var tri := PackedVector2Array([b + Vector2(-12, 2) * sc, b + Vector2(3, -26) * sc, b + Vector2(13, 2) * sc])
			ci.draw_colored_polygon(_grow(tri, b + Vector2(0, -8) * sc, 2.5 * sc), line)
			ci.draw_colored_polygon(tri, acc)
			ci.draw_circle(b + Vector2(3, -27) * sc, 4.5 * sc, Color.WHITE if not sil else acc)
		"bow":
			var b := top + Vector2(10, 4) * sc
			ci.draw_colored_polygon(PackedVector2Array([b, b + Vector2(-11, -8) * sc, b + Vector2(-11, 8) * sc]), acc)
			ci.draw_colored_polygon(PackedVector2Array([b, b + Vector2(11, -8) * sc, b + Vector2(11, 8) * sc]), acc)
			ci.draw_circle(b, 3.5 * sc, line)
		"gear":
			var g := top + Vector2(0, -2) * sc
			for i in 8:
				var a := TAU * i / 8.0 + t * 1.5
				ci.draw_line(g, g + Vector2.from_angle(a) * 12.0 * sc, acc, 5.0 * sc, true)
			ci.draw_circle(g, 8.0 * sc, acc)
			ci.draw_circle(g, 3.0 * sc, body)
		"bolt":
			var b := o + Vector2(0, 14) * sc
			ci.draw_colored_polygon(PackedVector2Array([b + Vector2(-2, -12) * sc, b + Vector2(5, -12) * sc, b + Vector2(1, -2) * sc,
				b + Vector2(7, -2) * sc, b + Vector2(-4, 12) * sc, b + Vector2(-1, 1) * sc, b + Vector2(-6, 1) * sc]), acc)
		"star":
			var s := top + Vector2(0, -8) * sc
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI * 0.5 + TAU * i / 10.0
				pts.append(s + Vector2.from_angle(a) * (11.0 if i % 2 == 0 else 5.0) * sc)
			ci.draw_colored_polygon(pts, Color("#ffd86b") if not sil else acc)
