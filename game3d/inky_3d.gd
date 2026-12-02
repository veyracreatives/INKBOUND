class_name Inky3D
extends Node3D
## 3D INKY (model from tools/blender/make_models.py) with cartoon materials and
## code-driven animation: breathing, blinking, eyes that follow your finger,
## a fluttering scarf, a happy hop-and-spin when poked, and drag-to-spin.

const MODEL: PackedScene = preload("res://assets/models/inky.glb")
const TOON: Shader = preload("res://game3d/toon.gdshader")
const OUTLINE: Shader = preload("res://game3d/outline.gdshader")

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


func _ready() -> void:
	model = MODEL.instantiate()
	add_child(model)
	_collect(model)
	_apply_materials()
	set_hat(Save.equipped_id("hat"))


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
	body_mat = toon(Shop.color(inky_id), 0.6, 0.02)
	feet_mat = toon(Shop.dark(Shop.color(inky_id)), 0.3, 0.016)
	_set_mat("Body", body_mat)
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = Color.WHITE
	for s in ["L", "R"]:
		_set_mat("Eye" + s, toon(Color.WHITE, 0.15, 0.012))
		_set_mat("Pupil" + s, toon(Color("#1b1b2f"), 0.9))
		_set_mat("Shine" + s, shine)
		_set_mat("Cheek" + s, toon(Color("#ff8fb1"), 0.0))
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
	var b := Shop.color(inky_id, t * 0.22)
	body_mat.set_shader_parameter("albedo", b)
	feet_mat.set_shader_parameter("albedo", Shop.dark(b))
	scarf_mat.set_shader_parameter("albedo", Shop.color(ribbon_id, t * 0.22 + 0.4))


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
	model.position.y = y
	model.scale = sq
	model.rotation.y = yaw + spin + sin(t * 0.7) * 0.12
	model.rotation.z = sin(t * 1.3) * 0.035

	look = look.lerp(look_target, 1.0 - exp(-8.0 * delta))
	var offset := Vector3(look.x * 0.045, look.y * 0.04, 0.0)
	for s in ["L", "R"]:
		for p in ["Pupil", "Shine"]:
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

	var tail := parts.get("ScarfTail") as Node3D
	if tail != null:
		var flap := sin(t * 3.4) * 0.22 + (0.7 * sin(hop_t / 0.8 * PI) if hop_t >= 0.0 else 0.0)
		tail.basis = (base["ScarfTail"] as Transform3D).basis * Basis(Vector3.RIGHT, flap) * Basis(Vector3.FORWARD, sin(t * 2.1) * 0.15)
