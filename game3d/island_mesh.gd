class_name IslandMesh
extends RefCounted
## Builds a thick floating sketchbook page (top, torn sides, bottom) from a 2D outline.
## Surfaces: 0 = top (paper shader), 1 = sides, 2 = bottom. UVs are in world units.


## Rounded-rectangle page outline with a wobbly, slightly torn edge.
static func blob(half: Vector2, seed_value: int, points: int = 56) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var wa := rng.randf_range(0.0, TAU)
	var wb := rng.randf_range(0.0, TAU)
	var pts := PackedVector2Array()
	for k in points:
		var t := TAU * k / points
		var cs := cos(t)
		var sn := sin(t)
		var x := signf(cs) * pow(absf(cs), 0.55)
		var y := signf(sn) * pow(absf(sn), 0.55)
		var r := 1.0 + 0.04 * sin(t * 3.0 + wa) + 0.03 * sin(t * 5.0 + wb) + (rng.randf() - 0.5) * 0.025
		pts.append(Vector2(x * half.x, y * half.y) * r)
	return pts


static func build(poly: PackedVector2Array, thickness: float) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var tris := Geometry2D.triangulate_polygon(poly)
	_add_cap(mesh, poly, tris, 0.0, Vector3.UP)
	_add_sides(mesh, poly, thickness)
	_add_cap(mesh, poly, tris, -thickness, Vector3.DOWN)
	return mesh


static func _add_cap(mesh: ArrayMesh, poly: PackedVector2Array, tris: PackedInt32Array, y: float, n: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tris.size(), 3):
		var a := poly[tris[i]]
		var b := poly[tris[i + 1]]
		var c := poly[tris[i + 2]]
		_tri(st, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y, c.y), a, b, c, n)
	st.commit(mesh)


static func _add_sides(mesh: ArrayMesh, poly: PackedVector2Array, thickness: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run := 0.0
	var n := poly.size()
	for k in n:
		var a := poly[k]
		var b := poly[(k + 1) % n]
		var edge := Vector2(b.y - a.y, -(b.x - a.x)).normalized()
		if edge.dot((a + b) * 0.5) < 0.0:
			edge = -edge
		var nor := Vector3(edge.x, 0.0, edge.y)
		var seg := a.distance_to(b)
		var ta := Vector3(a.x, 0.0, a.y)
		var tb := Vector3(b.x, 0.0, b.y)
		var ba := Vector3(a.x, -thickness, a.y)
		var bb := Vector3(b.x, -thickness, b.y)
		var u0 := Vector2(run, 0.0)
		var u1 := Vector2(run + seg, 0.0)
		var u2 := Vector2(run + seg, thickness)
		var u3 := Vector2(run, thickness)
		_tri(st, ta, tb, bb, u0, u1, u2, nor)
		_tri(st, ta, bb, ba, u0, u2, u3, nor)
		run += seg
	st.commit(mesh)


## Adds a triangle facing along n. Godot treats clockwise triangles as front faces.
static func _tri(st: SurfaceTool, va: Vector3, vb: Vector3, vc: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, n: Vector3) -> void:
	if (vb - va).cross(vc - va).dot(n) > 0.0:
		var tv := vb
		vb = vc
		vc = tv
		var tu := ub
		ub = uc
		uc = tu
	for pair in [[va, ua], [vb, ub], [vc, uc]]:
		st.set_normal(n)
		st.set_uv(pair[1])
		st.add_vertex(pair[0])
