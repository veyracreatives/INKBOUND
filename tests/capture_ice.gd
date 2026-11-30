extends SceneTree
## Screenshots of Glacius the Ice Wizard: VS intro, his opening taunt, a knife flurry, a
## seeker shard, a charged spear, a quake racing up the lanes, falling icicles, the
## BLIZZARD! phase change, the storm, Inky frozen, the boss shattering - and the boss list
## with its difficulty picker.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_ice.gd -- out=<folder>

const DT := 1.0 / 60.0

var out_dir := "user://captures"
var frame := 0
var d: Node
var sel: Node
## [frame, action]: actions run on the duel at that frame.
var plan := [
	[45, "shot:i1_vs"],
	[200, "shot:i2_taunt"],
	[210, "knives"],
	[262, "shot:i3_knives"],
	[330, "shard"],
	[368, "shot:i4_seeker"],
	[430, "spear"],
	[540, "shot:i5_spear"],
	[560, "quake"],
	[612, "shot:i6_quake_warn"],
	[652, "shot:i7_quake_spikes"],
	[720, "hail"],
	[772, "shot:i8_hail"],
	[840, "phase"],
	[872, "shot:i9_blizzard"],
	[1000, "shot:i10_storm"],
	[1010, "freeze"],
	[1020, "shot:i11_frozen"],
	[1060, "win"],
	[1080, "shot:i12_shatter"],
	[1170, "select"],
	[1200, "shot:i13_list"],
	[1210, "picker"],
	[1240, "shot:i14_picker"],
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
		root.get_node("Session").duel_mode = "medium"
		d = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
		root.add_child(d)
		d.persist = false
		d.set_process(false)
		return false
	if d != null and is_instance_valid(d):
		if d.state == d.State.PLAY and frame > 200:
			d.attack_timer = 999.0
			d.invuln = 0.0 if frame > 1000 else 5.0
		d.tick(DT)
	for p in plan:
		if int(p[0]) == frame:
			_do(String(p[1]))
	return frame > 1260


func _do(action: String) -> void:
	if action.begins_with("shot:"):
		root.get_texture().get_image().save_png(out_dir.path_join(action.substr(5) + ".png"))
		print("saved ", action.substr(5))
		return
	match action:
		"knives":
			d._launch("knives", false)
		"shard":
			var s: Dictionary = d._shot("shard", false, d.lane)
			s.seek = true
			d.shots.append(s)
			var r: Dictionary = d._shot("shard", true, (d.lane + 1) % 3)
			d.shots.append(r)
		"spear":
			d.windup = {"kind": "spear", "red": false, "t": 0.0, "dur": 0.9}
			d.boss_pose = "cast"
			d.pose_t = 1.2
		"quake":
			d.lane = 1
			d.windup = {"kind": "quake", "red": true, "t": 0.0, "dur": 0.6}
			d.boss_pose = "raise"
			d.pose_t = 0.8
		"hail":
			d.lane = 0
			d._launch("hail", true)
		"phase":
			d.shots = []
			d.boss_hp = d.boss_max * 0.55
			d._damage(10)
		"freeze":
			d.frozen = 2.0
		"win":
			d.boss_hp = 1.0
			d._damage(5)
		"select":
			d.queue_free()
			d = null
			var save: Node = root.get_node("Save")
			save.goals["duels"] = {"monk": true, "ice_easy": true}
			sel = (load("res://scenes/boss_select.tscn") as PackedScene).instantiate()
			root.add_child(sel)
		"picker":
			sel.selected["ice"] = "medium"
