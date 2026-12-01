extends SceneTree
## Headless checks for boss duels. A bot plays Elder Sumi's training like a player would:
## dodges, normal parries, perfect parries, dodges everything RED, then spars until he's
## beaten. Also checks red attacks can't be parried, and that standing still in a real
## fight loses all hearts.
## Run: Godot --headless --path . -s res://tests/duel_test.gd

const DT := 1.0 / 60.0

var failures: Array[String] = []
var _started := false


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _make(id := "monk", m := "") -> Node:
	root.get_node("Session").duel_boss = id
	root.get_node("Session").duel_mode = m
	var d: Node = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	root.add_child(d)
	d.persist = false
	d.set_process(false)
	return d


func _run() -> void:
	await process_frame
	root.get_node("Ads").instant = true
	var d := _make()
	var t := 0.0
	var lessons_seen := {}
	var crits := 0
	var last_hp: float = d.boss_hp
	while t < 400.0 and d.state != d.State.WON and d.state != d.State.LOST:
		_bot(d)
		d.tick(DT)
		t += DT
		lessons_seen[d.step] = true
		if d.boss_hp <= last_hp - 30.0:
			crits += 1
		last_hp = d.boss_hp
	var st: Dictionary = d.stats
	print("training: %s after %.0fs, lessons %d, dodges %d (red %d), parries %d, perfect %d, hits %d, crits %d, boss hp %.0f" % [
		"won" if d.state == d.State.WON else "not won", t, lessons_seen.size() - 1, int(st.dodge), int(st.red),
		int(st.parry), int(st.perfect), int(st.hits), crits, d.boss_hp])
	if d.state != d.State.WON:
		failures.append("the bot should beat Elder Sumi's training")
	if int(st.perfect) < 2 or int(st.dodge) < 3 or int(st.parry) < 3 or int(st.red) < 3:
		failures.append("training should need dodges, parries, perfect parries and red dodges")
	if crits < 1:
		failures.append("a full closer bar should land a critical hit")
	d.queue_free()
	await process_frame

	# Red can't be parried: a perfectly timed tap on a red stone still gets Inky hit.
	var d3 := _make()
	d3.tutorial = false
	d3.state = d3.State.PLAY
	d3.attack_timer = 999.0
	var red: Dictionary = d3._shot("stone", true, d3.lane)
	d3.shots.append(red)
	var parried := false
	var t3 := 0.0
	while t3 < 5.0 and not red.done:
		if not parried and float(red.travel) - float(red.t) <= 0.05:
			d3.parry()
			parried = true
		d3.tick(DT)
		t3 += DT
	print("red stone parried at the perfect moment: hits %d, perfect %d" % [int(d3.stats.hits), int(d3.stats.perfect)])
	if int(d3.stats.hits) != 1 or int(d3.stats.perfect) != 0:
		failures.append("a red attack should never be parried")
	d3.queue_free()
	await process_frame

	# A real fight (no training safety): doing nothing loses all hearts.
	var d2 := _make()
	d2.tutorial = false
	d2.state = d2.State.PLAY
	var t2 := 0.0
	while t2 < 60.0 and d2.state == d2.State.PLAY:
		d2.tick(DT)
		t2 += DT
	print("standing still: %s after %.0fs, hearts %d" % ["lost" if d2.state == d2.State.LOST else "alive", t2, d2.hearts])
	if d2.state != d2.State.LOST:
		failures.append("getting hit three times should lose the fight")
	d2.queue_free()
	await process_frame

	# Glacius the Ice Wizard: the bot beats Easy and Medium, he roars into his blizzard phase,
	# and his red quakes and icicles can't be parried.
	for m in ["easy", "medium"]:
		var kinds := {}
		for run in 3:
			var di := _make("ice", m)
			var ti := 0.0
			while ti < 400.0 and di.state != di.State.WON and di.state != di.State.LOST:
				_bot(di)
				di.tick(DT)
				ti += DT
				for s in di.shots:
					kinds[String(s.kind)] = true
				if not di.windup.is_empty():
					kinds[String(di.windup.kind)] = true
			var sti: Dictionary = di.stats
			print("ice %s #%d: %s after %.0fs, phase %d, hearts %d/%d, dodges %d (red %d), parries %d, perfect %d, hits %d" % [
				m, run + 1, "won" if di.state == di.State.WON else "lost", ti, di.phase, di.hearts, di.max_hearts,
				int(sti.dodge), int(sti.red), int(sti.parry), int(sti.perfect), int(sti.hits)])
			if di.state != di.State.WON:
				failures.append("the bot should beat Glacius on %s" % m)
			if di.phase != 2:
				failures.append("Glacius should reach his blizzard phase on %s" % m)
			di.queue_free()
			await process_frame
		print("  attacks seen: ", ",".join(kinds.keys()))
		for k in ["shard", "knife", "quake", "hail", "spear"]:
			if not kinds.has(k):
				failures.append("Glacius (%s) never used %s" % [m, k])
		if m == "medium" and not kinds.has("avalanche"):
			failures.append("Glacius (medium) never used his avalanche")

	for zk in ["quake", "hail"]:
		var dz := _make("ice", "medium")
		dz.state = dz.State.PLAY
		dz.attack_timer = 999.0
		dz._launch(zk, true)
		var tz := 0.0
		var tried := false
		while tz < 3.0 and not dz.shots.is_empty():
			var z: Dictionary = dz.shots[0]
			if not tried and float(z.warn) - float(z.t) <= 0.05:
				dz.parry()
				tried = true
			dz.tick(DT)
			tz += DT
		print("red %s parried at the last moment: hits %d, frozen %s" % [zk, int(dz.stats.hits), "yes" if dz.frozen > 0.0 else "no"])
		if int(dz.stats.hits) != 1:
			failures.append("a red %s should never be parried" % zk)
		if dz.frozen <= 0.0:
			failures.append("red ice should freeze Inky on medium")
		dz.queue_free()
		await process_frame

	# Pyra, the Ember Witch: the bot beats Easy and Medium, she goes INFERNO, uses every fire
	# attack, and her sword dash can be parried perfectly (knocking her back).
	for m in ["easy", "medium"]:
		var fk := {}
		var knocked := 0
		for run in 3:
			var df := _make("fire", m)
			var tf := 0.0
			while tf < 400.0 and df.state != df.State.WON and df.state != df.State.LOST:
				_bot(df)
				df.tick(DT)
				tf += DT
				for s2 in df.shots:
					fk[String(s2.kind)] = true
				if not df.windup.is_empty():
					fk[String(df.windup.kind)] = true
				if not df.dash.is_empty():
					fk["dash"] = true
					if df.dash.get("knocked", false):
						fk["knocked"] = true
			knocked += int(df.stats.sword)
			print("fire %s #%d: %s after %.0fs, phase %d, hearts %d/%d, perfect %d, hits %d, dash knock-backs %d" % [
				m, run + 1, "won" if df.state == df.State.WON else "lost", tf, df.phase, df.hearts, df.max_hearts,
				int(df.stats.perfect), int(df.stats.hits), int(df.stats.sword)])
			if df.state != df.State.WON:
				failures.append("the bot should beat Pyra on %s" % m)
			if df.phase != 2:
				failures.append("Pyra should go INFERNO on %s" % m)
			df.queue_free()
			await process_frame
		print("  attacks seen: ", ",".join(fk.keys()))
		for k in ["fireball", "slash", "bat", "potion", "meteor", "pillar", "dash"]:
			if not fk.has(k):
				failures.append("Pyra (%s) never used %s" % [m, k])
		if m == "medium" and not fk.has("firestorm"):
			failures.append("Pyra (medium) never used her firestorm")
		if knocked < 1:
			failures.append("a perfect parry should knock Pyra's sword dash back (%s)" % m)

	# Pyra on Nightmare: 5 lanes, the Clockwork Slash and Flame Walls, and in rage Ignis the
	# dragon joins her. The bot should still win - but not quickly.
	var pk := {}
	var dp2 := _make("fire", "nightmare")
	var tp := 0.0
	var dragon_seen := false
	var midnight := 0
	var dragon_hits := 0
	while tp < 1500.0 and dp2.state != dp2.State.WON and dp2.state != dp2.State.LOST:
		_bot(dp2)
		dp2.tick(DT)
		tp += DT
		for s3 in dp2.shots:
			pk[String(s3.kind)] = true
			if s3.get("sword", false) and s3.get("fire", false) and float(s3.t) < DT * 1.5:
				midnight += 1
		if not dp2.windup.is_empty():
			pk[String(dp2.windup.kind)] = true
		dragon_seen = dragon_seen or not dp2.dragon.is_empty()
		if not dp2.dragon.is_empty() and float(dp2.dragon.get("flinch", 0.0)) > 2.98:
			dragon_hits += 1
	print("fire nightmare: %s after %.0fs, lanes %d, hearts %d/%d, dragon %s (flinched %d), midnights %d, perfect %d, hits %d" % [
		"won" if dp2.state == dp2.State.WON else "lost", tp, dp2.lanes, dp2.hearts, dp2.max_hearts, "yes" if dragon_seen else "no",
		dragon_hits, midnight, int(dp2.stats.perfect), int(dp2.stats.hits)])
	print("  attacks seen: ", ",".join(pk.keys()))
	if dp2.state != dp2.State.WON:
		failures.append("the bot should be able to beat Pyra on Nightmare")
	if tp < 200.0:
		failures.append("Pyra's Nightmare should be a long fight (the bot won in %.0fs)" % tp)
	if not dragon_seen:
		failures.append("Pyra should summon her dragon in rage on Nightmare")
	for k in ["clock", "wall", "breath", "dragonball", "sword"]:
		if not pk.has(k):
			failures.append("Pyra (nightmare) never used %s" % k)
	dp2.queue_free()
	await process_frame

	# Nightmare: 5 lanes, a long fight, the sword (parried perfectly it flies back), RAGE at
	# half health and Absolute Zero at 15%. The bot should still win - but not quickly.
	var nk := {}
	var dn := _make("ice", "nightmare")
	var tn := 0.0
	var rage_at := -1.0
	var ult_seen := false
	var stunned := false
	var gusts := 0
	var healed := 0
	var last_hearts: int = dn.hearts
	while tn < 1500.0 and dn.state != dn.State.WON and dn.state != dn.State.LOST:
		_bot(dn)
		dn.tick(DT)
		tn += DT
		for s in dn.shots:
			nk[String(s.kind)] = true
		if not dn.windup.is_empty():
			nk[String(dn.windup.kind)] = true
		if dn.rage and rage_at < 0.0:
			rage_at = tn
		ult_seen = ult_seen or dn.ult_t >= 0.0
		stunned = stunned or dn.stun_t > 0.0
		if not dn.gust.is_empty() and float(dn.gust.t) > dn.GUST_WARN - DT * 1.5:
			gusts += 1
		if dn.hearts > last_hearts:
			healed += 1
		last_hearts = dn.hearts
	var sn: Dictionary = dn.stats
	print("ice nightmare: %s after %.0fs (rage at %.0fs), lanes %d, hearts %d/%d (healed %d), swords knocked back %d, gusts %d, Absolute Zero %s, stunned %s, perfect %d, hits %d" % [
		"won" if dn.state == dn.State.WON else "lost", tn, rage_at, dn.lanes, dn.hearts, dn.max_hearts, healed, int(sn.sword),
		gusts, "yes" if ult_seen else "no", "yes" if stunned else "no", int(sn.perfect), int(sn.hits)])
	print("  attacks seen: ", ",".join(nk.keys()))
	if dn.lanes != 5:
		failures.append("Nightmare should have 5 lanes")
	if dn.state != dn.State.WON:
		failures.append("the bot should be able to beat Glacius on Nightmare")
	if tn < 240.0:
		failures.append("Nightmare should be a long fight (the bot won in %.0fs)" % tn)
	# (If Absolute Zero takes the last heart, the revive is used and there's no stun.)
	if rage_at < 0.0 or not ult_seen or (not stunned and dn.revives_used == 0):
		failures.append("Nightmare should go into RAGE and use Absolute Zero (and be stunned after)")
	if int(sn.sword) < 1 or gusts < 1:
		failures.append("the sword should be knocked back and rage gusts should blow")
	for k in ["sword", "snowball", "barrage", "double_sword", "quake", "hail", "knife"]:
		if not nk.has(k):
			failures.append("Glacius (nightmare) never used %s" % k)
	dn.queue_free()
	await process_frame

	# The sword can't be dodged: standing still (no parry) takes the hit wherever you are.
	var dw := _make("ice", "nightmare")
	dw.state = dw.State.PLAY
	dw.attack_timer = 999.0
	dw.lane = 0
	dw._launch("sword", false)
	var tw := 0.0
	while tw < 3.0 and not dw.shots.is_empty():
		dw.tick(DT)
		tw += DT
	print("sword not parried: hits %d" % int(dw.stats.hits))
	if int(dw.stats.hits) != 1:
		failures.append("an unparried sword should hit")
	dw.queue_free()
	await process_frame

	# Pausing: the fight stands still until it's resumed; the back button toggles it.
	var dp := _make("ice", "medium")
	dp.state = dp.State.PLAY
	dp.set_paused(true)
	var clock_before: float = dp.clock
	for i in 120:
		dp.tick(DT)
	var still: bool = is_equal_approx(dp.clock, clock_before) and dp.hud.pause_ui != null
	dp._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	dp.tick(DT)
	print("paused: stood still %s, back resumes %s" % ["yes" if still else "no", "yes" if not dp.paused and dp.clock > clock_before else "no"])
	if not still or dp.paused:
		failures.append("pausing should freeze the duel and the back button should resume it")
	dp.queue_free()
	await process_frame

	var ds := _make("ice", "medium")
	ds.state = ds.State.PLAY
	var ts := 0.0
	while ts < 60.0 and ds.state == ds.State.PLAY:
		ds.tick(DT)
		ts += DT
	# Out of hearts: a revive is offered (one on medium). Watch it: full hearts, back in the
	# fight. Out again: no second revive - it's lost.
	var offered: bool = ds.state == ds.State.REVIVE
	ds.revive_choice(true)
	var back: bool = ds.state == ds.State.PLAY and ds.hearts == ds.max_hearts
	while ts < 120.0 and ds.state == ds.State.PLAY:
		ds.tick(DT)
		ts += DT
	print("revive: offered %s, back with full hearts %s, then %s" % ["yes" if offered else "no", "yes" if back else "no",
		"lost" if ds.state == ds.State.LOST else String(ds.State.keys()[ds.state])])
	if not offered or not back:
		failures.append("running out of hearts should offer a revive that brings Inky back")
	print("ice medium, standing still: %s after %.0fs" % ["lost" if ds.state == ds.State.LOST else "alive", ts])
	if ds.state != ds.State.LOST:
		failures.append("standing still should lose against Glacius")
	ds.queue_free()

	if failures.is_empty():
		print("RESULT: PASS")
		quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("RESULT: FAIL")
		quit(1)


## Lanes with something dangerous about to land in them.
static func _danger(d: Node, ln: int) -> bool:
	for s in d.shots:
		if s.get("zone", false):
			if ln in s.lanes:
				var left: float = float(s.warn) - float(s.t)
				if (not s.fired and left < 0.8) or (s.fired and left > -float(s.active)):
					return true
			continue
		if int(s.lane) != ln:
			continue
		if s.state == "fly" and float(s.travel) - float(s.t) < 0.7:
			return true
	return false


## Steps towards the nearest lane that's safe.
static func _escape(d: Node) -> void:
	var best := -1
	for ln in d.lanes:
		if ln != d.lane and not _danger(d, ln) and (best < 0 or absi(ln - d.lane) < absi(best - d.lane)):
			best = ln
	if best < 0:
		best = 0 if d.lane > 0 else 1
	d.dodge(signi(best - d.lane))


## Plays one frame like a player: skips speech, gets out of red lanes, dodges anything red,
## and dodges or parries the rest the way the current lesson asks.
static func _bot(d: Node) -> void:
	if d.state == d.State.TALK:
		d.continue_talk()
		return
	if d.state == d.State.REVIVE:
		d.revive_choice(true)
		return
	if d.state != d.State.PLAY or d.frozen > 0.0:
		return
	# Absolute Zero: get to the warm lane.
	if d.ult_t >= 0.0:
		if d.lane != d.safe_lane:
			d.dodge(signi(d.safe_lane - d.lane))
		return
	# The Clockwork Slash: get out of the lane its hand lands on next.
	for c in d.shots:
		if c.get("clock", false) and c.state == "tick" and float(c.next) < 0.42 and d.lane in d.clock_next(c):
			var nxt: Array = d.clock_next(c)
			var best := -1
			for ln in d.lanes:
				if not (ln in nxt) and (best < 0 or absi(ln - d.lane) < absi(best - d.lane)):
					best = ln
			if best >= 0:
				d.dodge(signi(best - d.lane))
			return
	# Pyra's dash: parry the swing as the ring closes.
	if not d.dash.is_empty() and d.dash.phase == "lock" and not d.dash.resolved and d.lane == int(d.dash.lane):
		var dl: float = float(d.boss.get("dash_lock", 0.55)) - float(d.dash.t)
		if dl <= 0.06 and dl >= -0.02:
			d.parry()
		return
	# The sword: parry it right as it reaches Inky.
	for sw in d.shots:
		if sw.get("sword", false) and sw.state == "swing" and not sw.resolved and float(sw.t) >= 0.0:
			var sl: float = d.sword_arrive(sw, d.lane) - float(sw.t)
			if sl <= 0.06 and sl >= -0.02:
				d.parry()
				return
	var task := String(d.lesson().get("task", "spar"))
	for s in d.shots:
		if s.get("zone", false) and not s.fired and d.lane in s.lanes and float(s.warn) - float(s.t) < 0.5:
			_escape(d)
			return
	var mine: Dictionary = {}
	var best := INF
	for s in d.shots:
		if not s.get("zone", false) and s.state == "fly" and int(s.lane) == d.lane:
			var left: float = float(s.travel) - float(s.t)
			if left < best:
				best = left
				mine = s
	if mine.is_empty():
		return
	if mine.red or task == "dodge":
		if best < 0.45:
			_escape(d)
	elif task == "parry":
		if best < 0.24 and best > 0.18:
			d.parry()
	elif best <= 0.06:
		d.parry()
