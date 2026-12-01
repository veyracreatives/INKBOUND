extends SceneTree
## Screenshots of Pyra, the Ember Witch: the VS screen, her taunt, fireballs and a flame
## slash, fire bats, a potion and its burning patch, an air strike, fire pillars, the sword
## dash (summon, rush, the ring, the swing), INFERNO, and the boss list scrolled to her card.
## Run: Godot --path . --resolution 450x975 --fixed-fps 60 -s res://tests/capture_fire.gd -- out=<folder>

const DT := 1.0 / 60.0

var out_dir := "user://captures"
var frame := 0
var d: Node
var sel: Node
var plan := [
	[45, "shot:f1_vs"],
	[200, "shot:f2_taunt"],
	[210, "balls"],
	[250, "shot:f3_fireball_slash"],
	[300, "bats"],
	[345, "shot:f4_bats"],
	[400, "potion"],
	[478, "shot:f5_burning_patch"],
	[520, "airstrike"],
	[575, "shot:f6_meteors_warn"],
	[600, "shot:f7_meteors_fall"],
	[640, "shot:f8_burning_lane"],
	[700, "pillar"],
	[780, "shot:f9_pillars"],
	[820, "dash"],
	[850, "shot:f10_summon"],
	[905, "shot:f11_rush"],
	[940, "shot:f12_ring"],
	[975, "shot:f13_swing"],
	[1040, "inferno"],
	[1075, "shot:f14_inferno"],
	[1200, "shot:f15_inferno_storm"],
	[1210, "select"],
	[1240, "scroll"],
	[1280, "shot:f16_boss_list"],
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
		root.get_node("Session").duel_mode = "medium"
		d = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
		root.add_child(d)
		d.persist = false
		d.set_process(false)
		return false
	if d != null and is_instance_valid(d):
		if d.state == d.State.PLAY and frame > 200:
			d.attack_timer = 999.0
			d.invuln = 5.0
		d.tick(DT)
	for p in plan:
		if int(p[0]) == frame:
			_do(String(p[1]))
	return frame > 1290


func _do(action: String) -> void:
	if action.begins_with("shot:"):
		root.get_texture().get_image().save_png(out_dir.path_join(action.substr(5) + ".png"))
		print("saved ", action.substr(5))
		return
	match action:
		"balls":
			d.shots.append(d._shot("fireball", false, d.lane))
			d.shots.append(d._shot("slash", true, (d.lane + 1) % 3))
		"bats":
			d.shots = []
			d._launch("bats", false)
		"potion":
			d.shots = []
			d.shots.append(d._shot("potion", false, (d.lane + 2) % 3))
		"airstrike":
			d.shots = []
			d._launch("airstrike", true)
		"pillar":
			d.shots = []
			d._launch("pillar", true)
		"dash":
			d.shots = []
			d.volley = []
			d._start_dash()
		"inferno":
			d.dash = {}
			d.shots = []
			d.boss_hp = d.boss_max * 0.55
			d._damage(10)
		"select":
			d.queue_free()
			d = null
			var save: Node = root.get_node("Save")
			save.goals["duels"] = {"monk": true, "ice_easy": true, "ice_medium": true}
			sel = (load("res://scenes/boss_select.tscn") as PackedScene).instantiate()
			root.add_child(sel)
		"scroll":
			sel.scroll = sel._max_scroll()
