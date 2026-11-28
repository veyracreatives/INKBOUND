class_name GooLayer
extends ColorRect
## Draws gooey ink blobs behind registered controls (buttons, pills).
## The controls stay normal, tappable UI; this layer just follows their rects
## (including squish animations), adds drips, orbiting drops and press splashes.

const SHADER: Shader = preload("res://ui/goo.gdshader")
const MAX_BOXES := 10
const MAX_DROPS := 8
const AMBIENT_DROPS := 3

var targets: Array[Control] = []
var target_colors: Array[Color] = []
var splashes: Array[Dictionary] = []
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color.WHITE
	var m := ShaderMaterial.new()
	m.shader = SHADER
	material = m


func add_target(c: Control, col: Color) -> void:
	targets.append(c)
	target_colors.append(col)


## A few drops burst out of the bottom of a control and fall away.
func splash(c: Control) -> void:
	var idx := targets.find(c)
	var xf := c.get_global_transform()
	var bottom := get_global_transform().affine_inverse() * (xf * Vector2(c.size.x * 0.5, c.size.y))
	for i in 3:
		splashes.append({
			"pos": bottom + Vector2(randf_range(-c.size.x * 0.3, c.size.x * 0.3), -10.0),
			"vel": Vector2(randf_range(-160.0, 160.0), randf_range(-260.0, -120.0)),
			"r": randf_range(10.0, 16.0),
			"life": 0.9,
			"target": idx,
		})


func _process(delta: float) -> void:
	_t += delta
	var boxes := PackedColorArray()
	boxes.resize(MAX_BOXES)
	var cols := PackedColorArray()
	cols.resize(MAX_BOXES)
	var slot := {}
	var inv := get_global_transform().affine_inverse()
	var n := 0
	for i in targets.size():
		var c := targets[i]
		if n >= MAX_BOXES or not is_instance_valid(c) or not c.is_visible_in_tree():
			continue
		var xf := c.get_global_transform()
		var center := inv * (xf * (c.size * 0.5))
		var half := c.size * 0.5 * xf.get_scale()
		boxes[n] = Color(center.x, center.y, half.x, half.y)
		var col := target_colors[i]
		cols[n] = Color(col.r, col.g, col.b, 1.0)
		slot[i] = n
		n += 1

	var drops := PackedColorArray()
	drops.resize(MAX_DROPS)
	var dn := 0
	if n > 0:
		var b := boxes[0]
		b = Color(b.r, b.g, b.b, b.a)
		for k in AMBIENT_DROPS:
			var ph := float(k) * 2.1
			var p := Vector2(b.r + cos(_t * 0.8 + ph) * (b.b + 30.0), b.g + sin(_t * 1.25 + ph * 1.7) * (b.a + 34.0))
			drops[dn] = Color(p.x, p.y, 12.0 + 4.0 * sin(_t * 2.0 + ph), 0.0)
			dn += 1
	for i in range(splashes.size() - 1, -1, -1):
		var s := splashes[i]
		s["life"] = float(s["life"]) - delta
		if float(s["life"]) <= 0.0:
			splashes.remove_at(i)
			continue
		s["vel"] = (s["vel"] as Vector2) + Vector2(0.0, 900.0) * delta
		s["pos"] = (s["pos"] as Vector2) + (s["vel"] as Vector2) * delta
	for s in splashes:
		if dn >= MAX_DROPS:
			break
		var p2: Vector2 = s["pos"]
		var ci: int = slot.get(int(s["target"]), 0)
		drops[dn] = Color(p2.x, p2.y, float(s["r"]) * clampf(float(s["life"]) / 0.5, 0.0, 1.0), float(ci))
		dn += 1

	var m := material as ShaderMaterial
	m.set_shader_parameter("box_count", n)
	m.set_shader_parameter("boxes", boxes)
	m.set_shader_parameter("box_colors", cols)
	m.set_shader_parameter("drop_count", dn)
	m.set_shader_parameter("drops", drops)
