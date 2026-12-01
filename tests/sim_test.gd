extends SceneTree
## Headless gameplay checks. A simple bot draws bridges like a player would,
## and we verify the rules: falling, connecting, redrawing, hazards, ink balance.
## Run: Godot --headless --path . -s res://tests/sim_test.gd

const DT := 1.0 / 60.0

var main: Node2D
var failures: Array[String] = []


var _started := false


func _initialize() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)


## Runs on the first frame, once the scene's _ready has happened.
func _process(_delta: float) -> bool:
	if _started:
		return true
	_started = true
	main.persist = false
	main.set_process(false)
	main.set_process_unhandled_input(false)
	_run_all()
	return true


func _run_all() -> void:
	_test_no_input()
	_test_connect_and_redraw()
	var survived := 0
	var seeds := [11, 22, 33, 44, 55, 66]
	for s in seeds:
		var r := _bot_run(s, true)
		if r["islands"] >= 20:
			survived += 1
	print("bot with droplets: %d/%d runs passed 20 islands" % [survived, seeds.size()])
	if survived < 4:
		failures.append("good bot should usually pass 20 islands")
	for s in [11, 22, 33]:
		_bot_run(s, false)
	_test_levels()
	_test_no_drawing_after_finish()
	_test_power_ups()
	_test_continue()
	if failures.is_empty():
		print("RESULT: PASS")
		quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("RESULT: FAIL")
		quit(1)


func _start(seed_value: int, lvl: int = 0) -> void:
	main.level = lvl
	main.new_run(seed_value)
	main.state = main.State.TITLE
	main.start_playing()


func _test_no_input() -> void:
	_start(1)
	var t := 0.0
	while main.is_playing() and t < 30.0:
		main.tick(DT)
		t += DT
	print("no input: run ended after %.2fs, reason=%s" % [t, main.death_reason])
	if main.death_reason != "fell" or t < 3.0 or t > 6.0:
		failures.append("doing nothing should fall off the first island after 3-6 s")


## Endless continues: falling offers a continue; after one Inky flies on, shielded, and
## survives a few seconds with no input; after the third, no more are offered.
func _test_continue() -> void:
	_start(1)
	var t := 0.0
	while main.state != main.State.OFFER and t < 30.0:
		main.tick(DT)
		t += DT
	var offered: bool = main.state == main.State.OFFER
	main.continue_run()
	var alive := 0.0
	while main.is_playing() and alive < 4.0:
		main.tick(DT)
		alive += DT
	print("continue: offered %s, then alive %.1fs (flying %s, shield %.1fs left)" % [
		"yes" if offered else "no", alive, "yes" if main.flying else "no", main.revive_t])
	if not offered or alive < 4.0:
		failures.append("a fall in endless should offer a continue, and the continue should keep Inky safe")
	main.continues_used = main.MAX_CONTINUES
	main.revive_t = 0.0
	main.invuln = 0.0
	t = 0.0
	while main.is_active() and main.state != main.State.OFFER and t < 40.0:
		main.tick(DT)
		t += DT
	if main.state == main.State.OFFER:
		failures.append("no continue should be offered after the last one")
	print("after 3 continues: %s" % ("offered again (wrong)" if main.state == main.State.OFFER else "no offer"))


func _test_connect_and_redraw() -> void:
	_start(2)
	var track: Track = main.track
	var end := track.end_point()
	# Touching far from the pen must not start drawing.
	main.begin_stroke(end + Vector2(300, 300))
	if main.drawing:
		failures.append("touch far from the pen should not start a stroke")
	# Draw 120 px sideways (staying off the next island), then release.
	main.begin_stroke(end + Vector2(10, 10))
	_drag_to(end + Vector2(-120, 0))
	main.end_stroke()
	var len_after_draw := track.length()
	var ink_after_draw: float = main.ink
	if ink_after_draw > main.ink_max() - 100.0:
		failures.append("drawing should spend ink")
	# Touch the middle of that ink: it is cut there and the rest refunded.
	main.begin_stroke(end + Vector2(-60, 0))
	main.end_stroke()
	if track.length() >= len_after_draw - 30.0:
		failures.append("redraw should cut the ink ahead")
	if main.ink <= ink_after_draw:
		failures.append("redraw should refund removed ink")
	# Now draw to the next island: it must connect.
	var isl: Island = main.gen.get_island(main.target_id)
	var before_target: int = main.target_id
	main.begin_stroke(track.end_point())
	_drag_to(isl.entry() + Vector2(0, -10))
	if main.target_id != before_target + 1 or not isl.connected:
		failures.append("drawing to the landing pad should connect the island")
	print("connect/redraw: ok=%s target=%d" % [main.target_id == before_target + 1, main.target_id])


func _test_levels() -> void:
	# 1/5/9: the first world. 51-99: the later worlds with their own hazards (candy, haunted,
	# clockwork, storm, galaxy), early and late in each.
	for lvl in [1, 5, 9, 51, 58, 61, 68, 71, 78, 81, 88, 91, 98]:
		var wins := 0
		for s in [101, 202, 303]:
			if _bot_run(s + lvl, true, lvl)["won"]:
				wins += 1
		if wins == 0:
			failures.append("bot should be able to finish level %d" % lvl)
	var boss_wins := 0
	for s in [7, 8, 9, 10]:
		if _bot_run(s, true, 10)["won"]:
			boss_wins += 1
	print("boss level 10: bot won %d/4" % boss_wins)
	if boss_wins == 0:
		failures.append("bot should be able to beat the level 10 boss at least once")


## Shield blocks one hit; the propeller cap flies Inky up and lands on an island; the
## endless speed levels off.
func _test_power_ups() -> void:
	_start(7)
	for i in 30:
		main.tick(DT)
	main.activate_power("shield", main.inky.position)
	var ahead: Vector2 = main.track.sample(main.inky_d + 60.0)
	var hz := Hazard.new()
	hz.type = Hazard.Type.BLOT
	hz.radius = 30.0
	hz.pos = ahead
	main.gen.hazards.append(hz)
	for i in 60:
		main.tick(DT)
	var survived: bool = main.is_playing()
	print("shield: survived=%s shield_left=%.1f" % [survived, main.shield_t])
	if not survived or main.shield_t > 0.0:
		failures.append("a shield should block one hit and then pop")
	main.gen.hazards.erase(hz)
	var y0: float = main.inky.position.y
	var target0: int = main.target_id
	main.activate_power("heli", main.inky.position)
	var t := 0.0
	while main.flying and t < 10.0:
		main.tick(DT)
		t += DT
	var risen: float = (y0 - main.inky.position.y) * Tuning.METERS_PER_PX
	print("propeller cap: flew %.0f m in %.1fs, islands %d -> %d, playing=%s" % [risen, t, target0, main.target_id,
		main.is_playing()])
	if main.flying or not main.is_playing() or risen < 40.0 or main.target_id <= target0 + 1:
		failures.append("the propeller cap should carry Inky 50-100 m up onto an island")
	var cruise: float = main._speed_for(2000.0 / Tuning.METERS_PER_PX)
	var later: float = main._speed_for(4000.0 / Tuning.METERS_PER_PX)
	print("endless speed: %.0f at 2 km, %.0f at 4 km" % [cruise, later])
	if absf(later - cruise) > 2.0 or cruise > Tuning.ENDLESS_CRUISE + 1.0:
		failures.append("endless speed should level off")


## Once the road reaches a level's finish island, drawing past it must not be possible
## (it used to let you draw off the end and fall instead of winning).
func _test_no_drawing_after_finish() -> void:
	var tried := 0
	var blocked := 0
	var won := 0
	for s in [101, 202, 303, 404]:
		_start(s + 1, 1)
		var t := 0.0
		var tried_here := false
		while main.is_active() and t < 300.0:
			if main.target_id > main.gen.goal_id and not tried_here:
				tried_here = true
				tried += 1
				var end: Vector2 = main.track.end_point()
				main.begin_stroke(end)
				if not main.drawing:
					blocked += 1
				else:
					_drag_to(end + Vector2(160, -260))
				main.end_stroke()
			elif not main.drawing and main.track.length() - main.inky_d < 560.0:
				var plan := _plan(true)
				if plan.size() > 1:
					main.begin_stroke(plan[0])
					for q in plan:
						main.set_finger(q)
						main._advance_pen(DT)
					main.end_stroke()
			main.tick(DT)
			t += DT
		if main.is_won():
			won += 1
	print("finish line: tried %d, drawing blocked %d, won %d" % [tried, blocked, won])
	if tried == 0 or blocked != tried:
		failures.append("drawing must stop once the finish island is connected")
	if won < tried:
		failures.append("reaching the finish island should always win")


func _drag_to(p: Vector2) -> void:
	var from: Vector2 = main.track.end_point()
	var steps := 40
	for i in range(1, steps + 1):
		main.set_finger(from.lerp(p, float(i) / steps))
		main._advance_pen(DT)
		if not main.drawing:
			return
	for i in 20:
		main._advance_pen(DT)
		if not main.drawing:
			return


## Plays a run like a careful player: waits until the road end is near, then
## draws around hazards (and through droplets if use_drops).
func _bot_run(seed_value: int, use_drops: bool, lvl: int = 0) -> Dictionary:
	_start(seed_value, lvl)
	var t := 0.0
	var plan := PackedVector2Array()
	var plan_i := 0
	var hold := 0.0
	var finger := Vector2.ZERO
	var min_ink := Tuning.INK_MAX
	var last_plan := PackedVector2Array()
	while main.is_active() and t < 300.0:
		var track: Track = main.track
		# Tile bridges: tap the lit tile of the next row when Inky gets near it.
		var br: Dictionary = main.current_bridge()
		if not br.is_empty():
			var bi := int(br.next)
			if bi < br.rows.size():
				var row: Dictionary = br.rows[bi]
				if main.inky.position.y - float(row.pos.y) < 360.0:
					main.begin_stroke(Vector2(WorldGen.TILE_X[int(row.lane)], float(row.pos.y)))
					main.end_stroke()
			plan = PackedVector2Array()
			main.tick(DT)
			t += DT
			continue
		if plan.is_empty() and not main.drawing:
			var remaining: float = track.length() - main.inky_d
			if remaining < 560.0:
				plan = _plan(use_drops)
				last_plan = plan
				plan_i = 1
				if plan.is_empty():
					main.tick(DT)
					t += DT
					continue
				hold = 0.0
				finger = plan[0]
				main.begin_stroke(finger)
				if not main.drawing:
					plan = PackedVector2Array()
		if not plan.is_empty():
			var step := 1400.0 * DT
			while step > 0.0 and plan_i < plan.size():
				var to := plan[plan_i]
				var dd := finger.distance_to(to)
				if dd <= step:
					finger = to
					step -= dd
					plan_i += 1
				else:
					finger = finger.move_toward(to, step)
					step = 0.0
			main.set_finger(finger)
			if plan_i >= plan.size():
				hold += DT
			if not main.drawing or hold > 0.4:
				main.end_stroke()
				plan = PackedVector2Array()
		main.tick(DT)
		min_ink = minf(min_ink, main.ink)
		t += DT
	if main.death_reason == "blot":
		var ip: Vector2 = main.inky.position
		var gen: WorldGen = main.gen
		for hz in gen.hazards:
			if hz.pos.distance_to(ip) < 120.0:
				print("  died at %s, blot at %s r=%.0f, last plan=%s" % [ip, hz.pos, hz.radius, last_plan])
	var islands: int = main.target_id - 1
	if lvl > 0:
		print("level %d seed=%d: %s after %.0fs, islands %d/%d, hearts=%d, won=%s" % [lvl, seed_value,
			main.death_reason if main.death_reason != "" else "finished", t, islands, main.gen.goal_id, main.hearts, main.is_won()])
		return {"islands": islands, "reason": main.death_reason, "won": main.is_won()}
	print("bot seed=%d drops=%s: %s after %.0fs, %d islands, %d m, droplets=%d, lowest ink=%d, speed=%d" % [
		seed_value, use_drops, main.death_reason if main.death_reason != "" else "alive",
		t, islands, main.score(), main.drops, min_ink, main.speed])
	return {"islands": islands, "reason": main.death_reason}


func _plan(use_drops: bool) -> PackedVector2Array:
	var a: Vector2 = main.track.end_point()
	var boss: Boss = main.boss
	if main.gen.boss_level and boss.is_vulnerable() and main.track.last_road_owner() == main.gen.goal_id:
		return PackedVector2Array([a, boss.hit_point()])
	var isl: Island = main.gen.get_island(main.target_id)
	if isl == null:
		return PackedVector2Array()
	var b := isl.road[2]
	var way: Array[Vector2] = []
	var gen: WorldGen = main.gen
	for hz in gen.hazards:
		if hz.center().y > a.y or hz.center().y < b.y:
			continue
		if hz.type == Hazard.Type.PLANE:
			continue
		if hz.type != Hazard.Type.ERASER:
			# Blots, spinners and the world hazards: keep clear of everywhere they can reach.
			var c := hz.center()
			var rad := hz.danger_radius()
			var q := Geometry2D.get_closest_point_to_segment(c, a, b)
			if q.distance_to(c) < rad * 1.35 + 45.0:
				var fwd := (b - a).normalized()
				var side := Vector2(-fwd.y, fwd.x)
				var flip := (c + side * 80.0).x < 60.0 or (c + side * 80.0).x > Tuning.WORLD_WIDTH - 60.0
				flip = flip or absf((c - side * 80.0).x - 360.0) < absf((c + side * 80.0).x - 360.0)
				if flip:
					side = -side
				var clear := rad + 62.0
				way.append(c - fwd * (rad + 30.0) + side * clear)
				way.append(c + fwd * (rad + 30.0) + side * clear)
		else:
			var left := hz.x_min - hz.size.x * 0.5 - 60.0
			var right := hz.x_max + hz.size.x * 0.5 + 60.0
			var x := left if left > 40.0 and (left > Tuning.WORLD_WIDTH - right or right > Tuning.WORLD_WIDTH - 40.0) else right
			way.append(Vector2(x, hz.pos.y + 70.0))
			way.append(Vector2(x, hz.pos.y - 70.0))
	if use_drops:
		for dp in gen.droplets:
			var risky := false
			for hz2 in gen.hazards:
				if hz2.pos.distance_to(dp.pos) < 140.0:
					risky = true
			if risky:
				continue
			if dp.pos.y < a.y - 30.0 and dp.pos.y > b.y + 30.0:
				var q2 := Geometry2D.get_closest_point_to_segment(dp.pos, a, b)
				if q2.distance_to(dp.pos) < 150.0:
					way.append(dp.pos)
	way.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.y > q.y)
	var pts := PackedVector2Array([a])
	for w in way:
		pts.append(w)
	pts.append(b)
	return pts
