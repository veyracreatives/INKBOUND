extends SceneTree
## Checks challenge codes (round trip, typos rejected), sticker book data and rewards,
## daily twists, and that endless runs make the new island types, critters and features.
## Run: Godot --headless --path . -s res://tests/features_test.gd

var failures: Array[String] = []
var frame := 0


func _process(_d: float) -> bool:
	frame += 1
	if frame < 2:
		return false
	_codes()
	_stickers()
	_world()
	for f in failures:
		print("FAIL: ", f)
	print("RESULT: ", "PASS" if failures.is_empty() else "FAIL")
	return true


func _codes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 200:
		var sd := rng.randi()
		var m := rng.randi_range(0, 9000)
		var tw := rng.randi_range(0, 6)
		var code := Challenge.encode(sd, m, tw)
		var back := Challenge.decode(code)
		if back.is_empty() or int(back.seed) != sd or int(back.meters) != m or int(back.twist) != tw:
			failures.append("code round trip failed for %d %d %d -> %s" % [sd, m, tw, code])
			return
		if not Challenge.decode(code.to_lower().replace("-", " ")).size() == 3:
			failures.append("lowercase/spaced code not accepted: " + code)
			return
		# A single wrong character must be caught.
		var bad := code.substr(0, 5) + ("A" if code[5] != "A" else "B") + code.substr(6)
		if not Challenge.decode(bad).is_empty():
			failures.append("typo not caught: %s vs %s" % [code, bad])
	var goals: Node = root.get_node("Goals")
	print("codes ok, e.g. ", Challenge.encode(goals.daily_seed(), 1450, goals.daily_twist()))
	if not Challenge.decode("hello").is_empty():
		failures.append("junk accepted as a code")


func _stickers() -> void:
	var Stickers: GDScript = load("res://game/stickers.gd")
	var ids := {}
	for w in Stickers.PAGES.size():
		if Stickers.PAGES[w].size() != 3:
			failures.append("page %d needs 3 critters" % w)
		for c in Stickers.PAGES[w]:
			if ids.has(c[0]):
				failures.append("duplicate critter id " + String(c[0]))
			ids[c[0]] = true
		var reward := Shop.item(Stickers.REWARDS[w])
		if reward.is_empty() or Shop.sticker_page(String(reward.id)) != w:
			failures.append("page %d reward missing or not linked" % w)
	if Stickers.PAGES.size() != Worlds.LIST.size():
		failures.append("one sticker page per world expected")
	print("stickers: %d critters, %d pages" % [Stickers.count_all(), Stickers.PAGES.size()])


func _world() -> void:
	var gen = load("res://game/world_gen.gd").new()
	var counts := {"fork": 0, "bridge": 0, "stone": 0, "crumble": 0, "slide": 0, "critter": 0}
	for sd in [3, 4, 5, 6]:
		gen.level = 0
		gen.twist = ""
		gen.reset(sd)
		gen.ensure_until(-60000.0)
		for isl in gen.islands:
			if isl.fork >= 0 and isl.lane == 0:
				counts.fork += 1
			if isl.stone:
				counts.stone += 1
			if isl.crumble:
				counts.crumble += 1
			if isl.slide_amp > 0.0:
				counts.slide += 1
				var lo: float = INF
				var hi: float = -INF
				for v in isl.polygon:
					lo = minf(lo, v.x)
					hi = maxf(hi, v.x)
				if lo - isl.slide_off - isl.slide_amp < 0.0 or hi - isl.slide_off + isl.slide_amp > Tuning.WORLD_WIDTH:
					failures.append("sliding island %d can leave the screen" % isl.id)
		counts.bridge += gen.bridges.size()
		counts.critter += gen.critters.size()
	print("endless features over 4 runs: ", counts)
	for k in counts:
		if counts[k] == 0:
			failures.append("no %s generated in endless" % k)
	# Twists change what turns up.
	gen.twist = "bridges"
	gen.reset(3)
	gen.ensure_until(-60000.0)
	var with_twist: int = gen.bridges.size()
	gen.twist = ""
	gen.reset(3)
	gen.ensure_until(-60000.0)
	print("bridges: %d with Tile Time, %d without" % [with_twist, gen.bridges.size()])
	if with_twist <= gen.bridges.size():
		failures.append("the bridges twist should add bridges")
