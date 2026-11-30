extends SceneTree
## Screenshots of Glacius on NIGHTMARE: the 5-lane VS screen, a giant snowball, the sword's
## warning and sweep, a perfect parry knocking it back (with Inky's shout), RAGE with a
## gust, a floating heart, Absolute Zero and the stun after it.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_nightmare.gd -- out=<folder>

const DT := 1.0 / 60.0

var out_dir := "user://captures"
var frame := 0
var d: Node
var plan := [
	[45, "shot:n1_vs"],
	[200, "snowball"],
	[250, "shot:n2_snowball"],
	[300, "sword"],
	[340, "shot:n3_sword_warn"],
	[370, "shot:n4_sword_sweep"],
	[420, "sword2"],
	[500, "parry"],
	[512, "shot:n5_knockback"],
	[560, "shot:n6_staggered"],
	[600, "rage"],
	[640, "shot:n7_rage"],
	[700, "gust"],
	[740, "shot:n8_gust"],
	[760, "heart"],
	[800, "shot:n9_heart"],
	[860, "ult"],
	[980, "shot:n10_absolute_zero"],
	[1130, "shot:n11_stunned"],
	[1140, "win"],
	[1172, "shot:n12_dash"],
	[1203, "shot:n13_cut"],
	[1260, "shot:n14_inky_line"],
	[1340, "shot:n15_last_words"],
	[1378, "shot:n16_shatter"],
	[1460, "shot:n17_victory"],
]


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 1:
		root.get_node("Session").duel_boss = "ice"
		root.get_node("Session").duel_mode = "nightmare"
		d = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
		root.add_child(d)
		d.persist = false
		d.set_process(false)
		return false
	if d.state == d.State.PLAY and frame > 200 and frame < 1140:
		d.attack_timer = 999.0
		d.invuln = 5.0
		d._heart_cd = 999.0
		if not d.gust.is_empty() and frame < 700:
			d.gust = {}
	d.tick(DT)
	for p in plan:
		if int(p[0]) == frame:
			_do(String(p[1]))
	return frame > 1470


func _do(action: String) -> void:
	if action.begins_with("shot:"):
		root.get_texture().get_image().save_png(out_dir.path_join(action.substr(5) + ".png"))
		print("saved ", action.substr(5))
		return
	match action:
		"snowball":
			d.shots.append(d._shot("snowball", false, d.lane))
			d.shots.append(d._shot("snowball", true, 0))
		"sword":
			d.shots = []
			d.shots.append(d._sword(1.0, 0.0))
		"sword2":
			d.shots = []
			d.shots.append(d._sword(-1.0, 0.0))
		"parry":
			var sw: Dictionary = d.shots[0]
			sw.t = d.sword_arrive(sw, d.lane) - 0.03
			d.parry()
		"rage":
			d.shots = []
			d.boss_hp = d.boss_max * 0.52
			d._damage(30)
		"gust":
			d._gust_cd = 0.0
		"heart":
			d.gust = {}
			d.hearts = 2
			d.pickups.append({"lane": d.lane, "t": 1.2, "travel": 2.8, "done": false})
		"win":
			d.stun_t = 0.0
			d.boss_hp = 1.0
			d._damage(5)
		"ult":
			d.pickups = []
			d.gust = {}
			d.boss_hp = d.boss_max * 0.16
			d._damage(15)
