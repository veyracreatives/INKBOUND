extends SceneTree
## Screenshots of Pyra on NIGHTMARE: the Clockwork Slash (the clock appearing, ticking, the
## next lane glowing, MIDNIGHT's sweep), the Flame Walls with their gaps, IGNIS AWAKENS, the
## dragon's fire breath and fireball volley, and the two-handed clock in rage.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_fire_nightmare.gd -- out=<folder>

const DT := 1.0 / 60.0

var out_dir := "user://captures"
var frame := 0
var d: Node
var plan := [
	[45, "shot:n1_vs"],
	[200, "clock"],
	[240, "shot:n2_clock_appears"],
	[285, "shot:n3_tick"],
	[330, "shot:n4_ticking"],
	[470, "shot:n5_midnight"],
	[490, "shot:n6_sweep"],
	[540, "wall"],
	[580, "shot:n7_wall"],
	[640, "shot:n8_second_wall"],
	[700, "rage"],
	[740, "shot:n9_ignis_awakens"],
	[820, "shot:n10_dragon"],
	[830, "breath"],
	[880, "shot:n11_breath_warn"],
	[905, "shot:n12_breath"],
	[960, "spit"],
	[1000, "shot:n13_dragon_fireballs"],
	[1040, "clock2"],
	[1110, "shot:n14_two_hands"],
]


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 1:
		root.get_node("Session").duel_boss = "fire"
		root.get_node("Session").duel_mode = "nightmare"
		d = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
		root.add_child(d)
		d.persist = false
		d.set_process(false)
		return false
	if d.state == d.State.PLAY and frame > 200:
		d.attack_timer = 999.0
		d.invuln = 5.0
		d._heart_cd = 999.0
		if not d.dragon.is_empty():
			d.dragon.timer = 999.0
	d.tick(DT)
	for p in plan:
		if int(p[0]) == frame:
			_do(String(p[1]))
	return frame > 1120


func _do(action: String) -> void:
	if action.begins_with("shot:"):
		root.get_texture().get_image().save_png(out_dir.path_join(action.substr(5) + ".png"))
		print("saved ", action.substr(5))
		return
	match action:
		"clock":
			d.shots = []
			d._launch("clock", true)
		"wall":
			d.shots = []
			d._launch("wall", true)
		"rage":
			d.shots = []
			d.volley = []
			d.boss_hp = d.boss_max * 0.52
			d._damage(30)
		"breath":
			d.shots.append(d._zone("breath", [d.lane]))
		"spit":
			for i in 3:
				d.volley.append({"kind": "dragonball", "red": i == 1, "lane": (d.lane + i) % d.lanes, "at": i * 0.4})
		"clock2":
			d.shots = []
			d._launch("clock", true)
