class_name Inky3D
extends Node3D
## 3D INKY (model from tools/blender/make_models.py) with cartoon materials and
## code-driven animation: breathing, blinking, eyes that follow your finger,
## a fluttering scarf, a happy hop-and-spin when poked, and drag-to-spin.

const MODEL: PackedScene = preload("res://assets/models/inky.glb")
const TOON: Shader = preload("res://game3d/toon.gdshader")
const OUTLINE: Shader = preload("res://game3d/outline.gdshader")
const SOFT: Shader = preload("res://game3d/soft_toon.gdshader")

var model: Node3D
var parts := {}
var base := {}
var scarf_mat: ShaderMaterial
var body_mat: ShaderMaterial
var feet_mat: ShaderMaterial
## The looks in use (shop item ids).
var inky_id := ""
var ribbon_id := ""
var t := 0.0
var hop_t := -1.0
var yaw := 0.0
var yaw_vel := 0.0
var dragging := false
var look := Vector2.ZERO
var look_target := Vector2.ZERO
var blink_timer := 2.0
var blink_t := -1.0
var happy_t := 0.0


static func toon(col: Color, gloss: float = 0.45, outline: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("gloss", gloss)
	if outline > 0.0:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("width", outline)
		m.next_pass = o
	return m


var hat_node: Node3D
var hat_id := ""
## Which character (Characters.LIST id); "" = the equipped one.
var char_id := ""
var fx: CPUParticles3D


## Soft cartoon material for the characters (see soft_toon.gdshader).
static func soft(col: Color, gloss: float = 0.5, outline: float = 0.0, bottom: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SOFT
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("shade", col.darkened(0.35).lerp(Color("#5a4a9a"), 0.45))
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("bottom_dark", bottom)
	if outline > 0.0:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("width", outline)
		m.next_pass = o
	return m


## The idle special move: counts down, then runs for SPECIAL_TIME (special = 0..1..0).
const SPECIAL_TIME := 1.4
var special_in := 4.0
var special_t := -1.0
var special := 0.0


func _ready() -> void:
	if char_id == "":
		char_id = Characters.current()
	_build()
	set_hat(Save.equipped_id("hat"))


## Swaps to another character (the character screen's preview).
func set_character(id: String) -> void:
	if id == char_id and model != null:
		return
	char_id = id
	if model != null:
		model.queue_free()
		model = null
	parts.clear()
	base.clear()
	hat_node = null
	_build()
	set_hat(hat_id if hat_id != "" else Save.equipped_id("hat"))


func _build() -> void:
	var path := String(Characters.info(char_id).model)
	var scene: PackedScene = load(path) if ResourceLoader.exists(path) else MODEL
	model = scene.instantiate()
	add_child(model)
	_collect(model)
	_apply_materials()
	_make_fx(String(Characters.info(char_id).fx))


## The character's idle effect: embers, snow, leaves, bubbles, sparks or twinkles.
func _make_fx(kind: String) -> void:
	if kind == "":
		return
	fx = CPUParticles3D.new()
	# Little balls (they look the same from any side, so no camera-facing quads needed -
	# those don't scale properly in the Compatibility renderer).
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	# Solid, and they shrink away instead of fading: see-through particles stop the paper
	# background drawing in the Compatibility renderer.
	ball.material = m
	fx.mesh = ball
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fx.local_coords = false
	var ramp := Gradient.new()
	var size := Curve.new()
	size.add_point(Vector2(0.0, 0.3))
	size.add_point(Vector2(0.2, 1.0))
	size.add_point(Vector2(1.0, 0.2))
	fx.scale_amount_curve = size
	match kind:
		"embers":
			fx.amount = 28
			fx.lifetime = 1.4
			fx.position = Vector3(0, 1.4, 0)
			fx.emission_sphere_radius = 0.3
			fx.direction = Vector3.UP
			fx.spread = 25.0
			fx.gravity = Vector3(0, 1.0, 0)
			fx.initial_velocity_min = 0.2
			fx.initial_velocity_max = 0.6
			fx.scale_amount_min = 0.04
			fx.scale_amount_max = 0.08
			ramp.set_color(0, Color(1.0, 0.95, 0.5, 1.0))
			ramp.set_color(1, Color(1.0, 0.25, 0.05, 0.0))
		"snow":
			fx.amount = 34
			fx.lifetime = 3.0
			fx.position = Vector3(0, 1.2, 0)
			fx.emission_sphere_radius = 1.1
			fx.direction = Vector3(1, 0, 0)
			fx.spread = 180.0
			fx.gravity = Vector3(0, -0.25, 0)
			fx.initial_velocity_min = 0.05
			fx.initial_velocity_max = 0.2
			fx.tangential_accel_min = 0.3
			fx.tangential_accel_max = 0.6
			fx.scale_amount_min = 0.03
			fx.scale_amount_max = 0.06
			ramp.set_color(0, Color(1, 1, 1, 0.95))
			ramp.set_color(1, Color(0.8, 0.92, 1.0, 0.0))
		"leaves":
			fx.amount = 10
			fx.lifetime = 3.5
			fx.position = Vector3(0, 1.7, 0)
			fx.emission_sphere_radius = 0.7
			fx.gravity = Vector3(0, -0.35, 0)
			fx.angular_velocity_min = -120.0
			fx.angular_velocity_max = 120.0
			fx.scale_amount_min = 0.06
			fx.scale_amount_max = 0.1
			ramp.set_color(0, Color("#7ad94f"))
			ramp.set_color(1, Color(0.34, 0.76, 0.23, 0.0))
		"bubbles":
			fx.amount = 16
			fx.lifetime = 2.4
			fx.position = Vector3(0, 0.5, 0)
			fx.emission_sphere_radius = 0.8
			fx.direction = Vector3.UP
			fx.gravity = Vector3(0, 0.45, 0)
			fx.initial_velocity_min = 0.05
			fx.initial_velocity_max = 0.2
			fx.scale_amount_min = 0.04
			fx.scale_amount_max = 0.09
			ramp.set_color(0, Color(0.85, 0.97, 1.0, 0.8))
			ramp.set_color(1, Color(0.6, 0.9, 1.0, 0.0))
		"sparks":
			fx.amount = 20
			fx.lifetime = 0.45
			fx.explosiveness = 0.5
			fx.position = Vector3(0, 1.3, 0)
			fx.emission_sphere_radius = 0.35
			fx.direction = Vector3.UP
			fx.spread = 180.0
			fx.gravity = Vector3.ZERO
			fx.initial_velocity_min = 0.8
			fx.initial_velocity_max = 1.8
			fx.scale_amount_min = 0.025
			fx.scale_amount_max = 0.05
			ramp.set_color(0, Color(1.0, 1.0, 0.8, 1.0))
			ramp.set_color(1, Color(0.5, 0.85, 1.0, 0.0))
		"stars":
			fx.amount = 16
			fx.lifetime = 1.8
			fx.position = Vector3(0, 0.9, 0)
			fx.emission_sphere_radius = 1.1
			fx.gravity = Vector3.ZERO
			fx.scale_amount_min = 0.04
			fx.scale_amount_max = 0.08
			ramp.set_color(0, Color(1.0, 0.9, 0.5, 1.0))
			ramp.set_color(1, Color(1.0, 0.55, 0.9, 0.0))
		"dust":
			fx.amount = 12
			fx.lifetime = 2.2
			fx.position = Vector3(0, 0.12, 0)
			fx.emission_sphere_radius = 0.7
			fx.direction = Vector3(1, 0.3, 0)
			fx.spread = 40.0
			fx.gravity = Vector3(0, 0.05, 0)
			fx.initial_velocity_min = 0.15
			fx.initial_velocity_max = 0.35
			fx.scale_amount_min = 0.04
			fx.scale_amount_max = 0.08
			ramp.set_color(0, Color("#e0c9a0"))
			ramp.set_color(1, Color("#c8a878"))
		"sugar":
			fx.amount = 18
			fx.lifetime = 1.6
			fx.position = Vector3(0, 1.0, 0)
			fx.emission_sphere_radius = 0.9
			fx.gravity = Vector3(0, -0.15, 0)
			fx.scale_amount_min = 0.03
			fx.scale_amount_max = 0.06
			ramp.set_color(0, Color("#ffffff"))
			ramp.set_color(1, Color("#ff9fd0"))
		"steam":
			fx.amount = 10
			fx.lifetime = 2.0
			fx.position = Vector3(0.0, 1.45, 0)
			fx.emission_sphere_radius = 0.12
			fx.direction = Vector3.UP
			fx.spread = 20.0
			fx.gravity = Vector3(0.1, 0.35, 0)
			fx.initial_velocity_min = 0.1
			fx.initial_velocity_max = 0.25
			fx.scale_amount_min = 0.08
			fx.scale_amount_max = 0.16
			ramp.set_color(0, Color("#ffffff"))
			ramp.set_color(1, Color("#d8dce8"))
		"rain":
			fx.amount = 22
			fx.lifetime = 0.9
			fx.position = Vector3(0, 0.25, 0)
			fx.emission_sphere_radius = 0.55
			fx.direction = Vector3.DOWN
			fx.spread = 5.0
			fx.gravity = Vector3(0, -4.0, 0)
			fx.initial_velocity_min = 0.4
			fx.initial_velocity_max = 0.8
			fx.scale_amount_min = 0.025
			fx.scale_amount_max = 0.04
			ramp.set_color(0, Color("#7fc8ff"))
			ramp.set_color(1, Color("#4da6ff"))
		"wisps":
			fx.amount = 12
			fx.lifetime = 2.6
			fx.position = Vector3(0, 0.3, 0)
			fx.emission_sphere_radius = 0.6
			fx.direction = Vector3.UP
			fx.gravity = Vector3(0, 0.25, 0)
			fx.initial_velocity_min = 0.05
			fx.initial_velocity_max = 0.15
			fx.scale_amount_min = 0.04
			fx.scale_amount_max = 0.08
			ramp.set_color(0, Color("#e6dcff"))
			ramp.set_color(1, Color("#b8a0ff"))
	fx.color_ramp = ramp
	model.add_child(fx)


## Builds the hat (or glasses) out of simple shapes on Inky's head.
func set_hat(id: String) -> void:
	hat_id = id
	if hat_node != null:
		hat_node.queue_free()
	hat_node = Node3D.new()
	var head: Node3D = parts.get("Inky", model)
	head.add_child(hat_node)
	var col := Shop.color(id)
	var ink := Color("#2a2148")
	var gold := Color("#ffd23f")
	var white := Color("#fffaf0")
	match id:
		"hat_party":
			_hat_part(_cone(0.26, 0.0, 0.5), col, Vector3(0.03, 1.25, 0), Vector3(0, 0, -0.15))
			_hat_part(_ball(0.07), gold, Vector3(0.07, 1.52, 0))
		"hat_beanie":
			var dome := SphereMesh.new()
			dome.radius = 0.36
			dome.height = 0.48
			dome.is_hemisphere = true
			_hat_part(dome, col, Vector3(0, 1.02, 0))
			_hat_part(_cone(0.37, 0.37, 0.1), col.lightened(0.35), Vector3(0, 1.04, 0))
			_hat_part(_ball(0.09), white, Vector3(0, 1.31, 0))
		"hat_top":
			_hat_part(_cone(0.42, 0.42, 0.035), ink, Vector3(0, 1.08, 0))
			_hat_part(_cone(0.25, 0.25, 0.42), col, Vector3(0, 1.3, 0))
			_hat_part(_cone(0.255, 0.255, 0.08), Color("#e8364f"), Vector3(0, 1.14, 0))
		"hat_crown":
			_hat_part(_cone(0.3, 0.3, 0.16), col, Vector3(0, 1.12, 0))
			for i in 5:
				var a := TAU * i / 5.0
				_hat_part(_cone(0.07, 0.0, 0.16), col, Vector3(cos(a) * 0.26, 1.27, sin(a) * 0.26))
			_hat_part(_ball(0.05), Color("#e8364f"), Vector3(0, 1.13, 0.3))
		"hat_wizard":
			_hat_part(_cone(0.5, 0.5, 0.03), col, Vector3(0, 1.08, 0))
			_hat_part(_cone(0.3, 0.0, 0.75), col, Vector3(0.05, 1.45, 0), Vector3(0, 0, -0.18))
			_hat_part(_ball(0.06), gold, Vector3(0.0, 1.35, 0.27))
		"hat_santa":
			_hat_part(_cone(0.32, 0.0, 0.55), col, Vector3(0.08, 1.3, 0), Vector3(0, 0, -0.55))
			var rim := TorusMesh.new()
			rim.inner_radius = 0.26
			rim.outer_radius = 0.38
			_hat_part(rim, white, Vector3(0, 1.06, 0))
			_hat_part(_ball(0.09), white, Vector3(0.33, 1.42, 0))
		"hat_bow":
			for s in [-1.0, 1.0]:
				var w := _hat_part(_ball(0.13), col, Vector3(0.18 + s * 0.14, 1.12, 0.1))
				w.scale = Vector3(1.0, 0.7, 0.45)
			_hat_part(_ball(0.07), col.lightened(0.3), Vector3(0.18, 1.12, 0.12))
		"glasses_cool":
			for s in [-1.0, 1.0]:
				var lens := BoxMesh.new()
				lens.size = Vector3(0.26, 0.16, 0.04)
				_hat_part(lens, ink, Vector3(s * 0.2, 0.68, 0.56))
			var bridge := BoxMesh.new()
			bridge.size = Vector3(0.16, 0.03, 0.03)
			_hat_part(bridge, ink, Vector3(0, 0.72, 0.58))
		"glasses_star":
			for s in [-1.0, 1.0]:
				var star := CylinderMesh.new()
				star.top_radius = 0.16
				star.bottom_radius = 0.16
				star.height = 0.04
				star.radial_segments = 5
				_hat_part(star, col, Vector3(s * 0.21, 0.67, 0.57), Vector3(PI * 0.5, 0, 0))


func _hat_part(mesh: Mesh, col: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = toon(col, 0.4, 0.014)
	mi.position = pos
	mi.rotation = rot
	hat_node.add_child(mi)
	return mi


func _cone(bottom: float, top: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = bottom
	c.top_radius = top
	c.height = h
	c.radial_segments = 24
	return c


func _ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is Node3D:
			parts[String(c.name)] = c
			base[String(c.name)] = (c as Node3D).transform
		_collect(c)


func _apply_materials() -> void:
	inky_id = Save.equipped_id("inky")
	ribbon_id = Save.equipped_id("ribbon")
	var info := Characters.info(char_id)
	var inky := char_id == "inky"
	body_mat = soft(Shop.color(inky_id) if inky else Color(String(info.body)), 0.7, 0.02, 0.22)
	body_mat.set_shader_parameter("glow", float(info.get("body_glow", 0.0)))
	feet_mat = soft(Shop.dark(Shop.color(inky_id)) if inky else Color(String(info.feet)), 0.4, 0.016, 0.0)
	# The character's own extra parts (flames, crystals, leaves...), some glowing.
	for pname in parts:
		var look := Characters.part_look(char_id, String(pname))
		if not look.is_empty():
			var pm := soft(Color(String(look[0])), 0.6, 0.014)
			pm.set_shader_parameter("glow", float(look[1]))
			_set_mat(String(pname), pm)
	_set_mat("Body", body_mat)
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = Color.WHITE
	var eye_mat := soft(Color("#fbfbff"), 0.9, 0.012)
	var iris_mat := soft(Color(String(info.get("iris", "#2a2148"))), 1.0)
	var brow_mat := soft(Color(String(info.get("brow", "#2a2148"))), 0.2)
	for s in ["L", "R"]:
		_set_mat("Eye" + s, eye_mat)
		_set_mat("Iris" + s, iris_mat)
		_set_mat("Pupil" + s, soft(Color("#140f24"), 1.0))
		_set_mat("Shine" + s, shine)
		_set_mat("ShineSmall" + s, shine)
		_set_mat("Brow" + s, brow_mat)
		_set_mat("ArmMesh" + s, body_mat)
		_set_mat("Cheek" + s, toon(Color(String(info.cheek)), 0.0))
		_set_mat("Foot" + s, feet_mat)
	_set_mat("Mouth", toon(Color("#1b1b2f"), 0.0))
	scarf_mat = toon(Shop.color(ribbon_id), 0.25, 0.016)
	_set_mat("Scarf", scarf_mat)
	_set_mat("ScarfTail", scarf_mat)


func _set_mat(part: String, mat: Material) -> void:
	var mi := parts.get(part) as MeshInstance3D
	if mi != null:
		mi.material_override = mat


func set_scarf_color(c: Color) -> void:
	scarf_mat.set_shader_parameter("albedo", c)


## Switches to new shop looks (after the shop or inventory closes).
func set_look(inky: String, ribbon: String) -> void:
	inky_id = inky
	ribbon_id = ribbon
	_update_look()


func _update_look() -> void:
	if char_id == "inky":
		var b := Shop.color(inky_id, t * 0.22)
		body_mat.set_shader_parameter("albedo", b)
		feet_mat.set_shader_parameter("albedo", Shop.dark(b))
	scarf_mat.set_shader_parameter("albedo", Shop.color(ribbon_id, t * 0.22 + 0.4))


## The characters' living parts: flickering flames, a crackling bolt, a swaying sprout or
## wave, shimmering crystals and an orbiting planet.
func _animate_extras() -> void:
	var i := 0
	for pname in parts:
		var n := String(pname)
		var node := parts[pname] as Node3D
		var b: Transform3D = base[pname]
		i += 1
		if n == "ArmL" or n == "ArmR":
			# Arms swing a little; in the special move the right one waves hello.
			var side := -1.0 if n == "ArmL" else 1.0
			var swing := sin(t * 2.4 + side) * 0.12 + sin(hop_t / 0.8 * PI) * 0.8 * side if hop_t >= 0.0 else sin(t * 2.4 + side) * 0.12
			var wave := 0.0
			if n == "ArmR" and char_id in ["inky", "sprout", "rocky", "shelly", "cog", "boo"]:
				wave = special * (1.7 + sin(t * 16.0) * 0.35)
			node.transform = Transform3D(b.basis * Basis(Vector3.FORWARD, side * (swing + wave)), b.origin)
		elif n.begins_with("Flame"):
			var f := (1.0 + 0.13 * sin(t * 13.0 + i * 1.7) + 0.06 * sin(t * 29.0 + i)) * (1.0 + special * 0.55)
			node.transform = Transform3D(b.basis * Basis.from_scale(Vector3(1.0 / sqrt(f), f, 1.0 / sqrt(f))), b.origin)
		elif n.begins_with("Crystal"):
			var c := 1.0 + 0.04 * sin(t * 3.0 + i)
			node.transform = Transform3D(b.basis * Basis.from_scale(Vector3.ONE * c), b.origin)
		elif n.begins_with("Wave"):
			node.transform = Transform3D(b.basis * Basis(Vector3.UP, special * TAU if n == "WaveSprout" else 0.0)
				* Basis(Vector3.FORWARD, sin(t * 2.3) * 0.22) * Basis(Vector3.RIGHT, sin(t * 1.7) * 0.1), b.origin)
		elif n == "GearTop":
			node.transform = Transform3D(b.basis * Basis(Vector3.UP, t * (1.2 + special * 8.0)), b.origin)
		elif n == "FlowerTop":
			node.transform = Transform3D(b.basis * Basis.from_scale(Vector3.ONE * (1.0 + special * 0.6)), b.origin)
		elif n == "GlowBulb" or n == "GlowPearl":
			node.transform = Transform3D(b.basis * Basis.from_scale(Vector3.ONE * (1.0 + 0.1 * sin(t * 5.0) + special * 0.4)), b.origin)
		elif n.begins_with("Bolt"):
			var zap := 1.0 + (0.18 if fposmod(t, 1.1) < 0.1 else 0.0) + 0.04 * sin(t * 37.0) + special * 0.45
			node.transform = Transform3D(b.basis * Basis(Vector3.FORWARD, sin(t * 31.0) * 0.05 * zap)
				* Basis.from_scale(Vector3.ONE * zap), b.origin)
		elif n == "OrbitPivot":
			node.transform = Transform3D(b.basis * Basis(Vector3.UP, t * (1.4 + special * 4.0)) * Basis(Vector3.RIGHT, 0.25), b.origin)
		elif n == "GlowStar":
			node.transform = Transform3D(b.basis * Basis(Vector3.UP, sin(t * 1.2) * 0.5 + special * TAU), b.origin + Vector3(0, sin(t * 2.0) * 0.03, 0))


## Happy hop with a spin.
func poke() -> void:
	if hop_t < 0.0 or hop_t > 0.6:
		hop_t = 0.0
	happy_t = 1.1


func drag_yaw(dx: float) -> void:
	dragging = true
	yaw += dx * 0.012
	yaw_vel = dx * 0.7


func release() -> void:
	if dragging:
		dragging = false
		yaw = wrapf(yaw, -PI, PI)


## Points the eyes toward a screen position.
func look_at_screen(screen_pos: Vector2, cam: Camera3D) -> void:
	var head := cam.unproject_position(global_position + Vector3(0, 0.7, 0))
	var d := (screen_pos - head) / 260.0
	look_target = Vector2(clampf(d.x, -1.0, 1.0), clampf(-d.y, -1.0, 1.0))


func _process(delta: float) -> void:
	t += delta
	if Shop.is_special(inky_id) or Shop.is_special(ribbon_id):
		_update_look()
	if not dragging:
		yaw_vel += (-yaw * 16.0 - yaw_vel * 4.5) * delta
		yaw += yaw_vel * delta

	var y := 0.0
	var spin := 0.0
	var sq := Vector3.ONE
	if hop_t >= 0.0:
		hop_t += delta
		var k := hop_t / 0.8
		if k < 0.15:
			var a := k / 0.15
			sq = Vector3(1.0 + 0.16 * a, 1.0 - 0.2 * a, 1.0 + 0.16 * a)
		elif k < 1.0:
			var f := (k - 0.15) / 0.85
			y = sin(f * PI) * 0.75
			spin = smoothstep(0.0, 1.0, f) * TAU
			var st := 0.16 * (1.0 - f)
			sq = Vector3(1.0 - st * 0.5, 1.0 + st, 1.0 - st * 0.5)
		elif k < 1.3:
			var s := sin((k - 1.0) / 0.3 * PI) * 0.2
			sq = Vector3(1.0 + s, 1.0 - s, 1.0 + s)
		else:
			hop_t = -1.0
	else:
		var b := sin(t * 2.2) * 0.025
		sq = Vector3(1.0 + b, 1.0 - b, 1.0 + b)
	# The idle special move every few seconds.
	if special_t < 0.0:
		special_in -= delta
		if special_in <= 0.0 and hop_t < 0.0:
			special_t = 0.0
	else:
		special_t += delta
		if special_t >= SPECIAL_TIME:
			special_t = -1.0
			special_in = randf_range(5.0, 9.0)
	special = sin(clampf(special_t / SPECIAL_TIME, 0.0, 1.0) * PI) if special_t >= 0.0 else 0.0
	if Characters.info(char_id).get("float", false):
		# Boo floats instead of standing.
		y += 0.16 + sin(t * 2.0) * 0.06 + special * 0.25
	match char_id:
		"splash", "gummy":
			var j := sin(t * 18.0) * 0.07 * special
			sq *= Vector3(1.0 + j, 1.0 - j, 1.0 + j)
		"frost":
			model.position.x = sin(t * 70.0) * 0.025 * special
		"nimbus":
			var p2 := 0.08 * special
			sq *= Vector3(1.0 + p2, 1.0 - p2 * 0.5, 1.0 + p2)
	model.position.y = y
	model.scale = sq
	model.rotation.y = yaw + spin + sin(t * 0.7) * 0.12
	model.rotation.z = sin(t * 1.3) * 0.035

	look = look.lerp(look_target, 1.0 - exp(-8.0 * delta))
	var offset := Vector3(look.x * 0.045, look.y * 0.04, 0.0)
	for s in ["L", "R"]:
		for p in ["Iris", "Pupil", "Shine", "ShineSmall"]:
			var node := parts.get(p + s) as Node3D
			if node != null:
				node.position = (base[p + s] as Transform3D).origin + offset

	blink_timer -= delta
	if blink_timer <= 0.0:
		blink_t = 0.0
		blink_timer = randf_range(2.2, 4.5)
	var eye_sy := 1.0
	if blink_t >= 0.0:
		blink_t += delta
		eye_sy = 0.12
		if blink_t > 0.12:
			blink_t = -1.0
	if happy_t > 0.0:
		happy_t -= delta
		eye_sy = minf(eye_sy, 0.45)
	for s in ["L", "R"]:
		var eye := parts.get("Eye" + s) as Node3D
		if eye != null:
			eye.scale = Vector3(1.0, eye_sy, 1.0)

	_animate_extras()
	var tail := parts.get("ScarfTail") as Node3D
	if tail != null:
		var flap := sin(t * 3.4) * 0.22 + (0.7 * sin(hop_t / 0.8 * PI) if hop_t >= 0.0 else 0.0)
		tail.basis = (base["ScarfTail"] as Transform3D).basis * Basis(Vector3.RIGHT, flap) * Basis(Vector3.FORWARD, sin(t * 2.1) * 0.15)
