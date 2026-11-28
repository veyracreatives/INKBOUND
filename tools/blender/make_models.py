"""Builds INKBOUND's 3D models in Blender and exports them as .glb for Godot.

Run (no Blender window needed):
  E:\\blender\\blender.exe --background --factory-startup --python tools/blender/make_models.py -- out=assets/models preview=<png>

Objects are named so the game can animate parts by name:
  Inky: Body, EyeL/EyeR (+ PupilL/PupilR, ShineL/ShineR children), Mouth, CheekL/CheekR,
        Scarf, ScarfTail (origin at the knot, so it can sway), FootL/FootR
  Droplet: Droplet
Colours here are only for previews; the game applies its own cartoon materials.
"""
import bpy
import bmesh
import math
import os
import sys

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opts = dict(a.split("=", 1) for a in argv if "=" in a)
OUT = os.path.abspath(opts.get("out", "assets/models"))
PREVIEW = opts.get("preview")
os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def lin(hexstr):
    h = hexstr.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


def material(name, hexstr, rough=0.45):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    rgb = lin(hexstr)
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    m.diffuse_color = (*rgb, 1.0)
    return m


MAT = {
    "body": material("InkBody", "#3a7bf0", 0.25),
    "dark": material("InkDark", "#1b1b2f", 0.3),
    "white": material("EyeWhite", "#ffffff", 0.2),
    "scarf": material("Scarf", "#ff6a3d", 0.6),
    "cheek": material("Cheek", "#ff8fb1", 0.6),
    "feet": material("Feet", "#1d3f8f", 0.4),
    "drop": material("Drop", "#49c6ff", 0.1),
}


def new_object(name, bm, mat, parent=None, location=(0, 0, 0)):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    if parent is not None:
        ob.parent = parent
    ob.location = location
    return ob


def lathe_bm(profile, segs=48):
    """Revolves (radius, z) points around Z. Radius 0 at the ends closes the shape."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r < 1e-5:
            rings.append([bm.verts.new((0.0, 0.0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * math.pi * j / segs),
                                        r * math.sin(2 * math.pi * j / segs), z)) for j in range(segs)])
    for a, b in zip(rings, rings[1:]):
        if len(a) == 1:
            for j in range(segs):
                bm.faces.new((a[0], b[(j + 1) % segs], b[j]))
        elif len(b) == 1:
            for j in range(segs):
                bm.faces.new((a[j], a[(j + 1) % segs], b[0]))
        else:
            for j in range(segs):
                bm.faces.new((a[j], a[(j + 1) % segs], b[(j + 1) % segs], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def teardrop_profile(width, half_h, base_z, rings=44, power=0.9):
    pts = []
    for i in range(rings + 1):
        t = math.pi * i / rings
        r = math.sin(t) * (math.sin(t / 2.0) ** power) * width
        pts.append((r if 0 < i < rings else 0.0, math.cos(t) * half_h + half_h + base_z))
    return pts


def sphere_bm(rx, ry, rz, segs=32, rings=16):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    bmesh.ops.scale(bm, vec=(rx, ry, rz), verts=bm.verts)
    return bm


def body_radius_at(z, width=0.70, half_h=0.62, base_z=0.08, power=0.9):
    c = max(-1.0, min(1.0, (z - half_h - base_z) / half_h))
    t = math.acos(c)
    return math.sin(t) * (math.sin(t / 2.0) ** power) * width


# ---------------------------------------------------------------- Inky
# Front of the character is -Y (Blender's front view), which becomes +Z in glTF/Godot.
inky = bpy.data.objects.new("Inky", None)
scene.collection.objects.link(inky)

body = new_object("Body", lathe_bm(teardrop_profile(0.70, 0.62, 0.08)), MAT["body"], inky)

eye_z = 0.66
for side, sx in (("L", -1), ("R", 1)):
    x = 0.2 * sx
    r = body_radius_at(eye_z)
    y = -math.sqrt(max(0.0, r * r - x * x)) + 0.06
    eye = new_object("Eye" + side, sphere_bm(0.15, 0.1, 0.19), MAT["white"], inky, (x, y, eye_z))
    new_object("Pupil" + side, sphere_bm(0.085, 0.045, 0.1), MAT["dark"], eye, (0.0, -0.075, -0.01))
    new_object("Shine" + side, sphere_bm(0.03, 0.015, 0.03, 12, 8), MAT["white"], eye, (-0.03, -0.12, 0.04))
    cz = 0.47
    cr = body_radius_at(cz)
    cx = 0.34 * sx
    cy = -math.sqrt(max(0.0, cr * cr - cx * cx)) + 0.01
    cheek = new_object("Cheek" + side, sphere_bm(0.075, 0.02, 0.045, 16, 8), MAT["cheek"], inky, (cx, cy, cz))
    cheek.rotation_euler = (0.0, 0.0, -0.55 * sx)

# Smile: lower half of a small torus, facing forward.
bm = bmesh.new()
bmesh.ops.create_circle(bm, segments=1, radius=0)  # keeps bmesh API happy on all versions
bm.free()
bm = bmesh.new()
maj, mnr, segs, rs = 0.075, 0.02, 24, 10
grid = []
for i in range(segs // 2 + 1):
    a = math.pi + math.pi * i / (segs // 2)  # lower half
    ring = []
    for j in range(rs):
        b = 2 * math.pi * j / rs
        rr = maj + mnr * math.cos(b)
        ring.append(bm.verts.new((rr * math.cos(a), mnr * math.sin(b), rr * math.sin(a))))
    grid.append(ring)
for ra, rb in zip(grid, grid[1:]):
    for j in range(rs):
        bm.faces.new((ra[j], ra[(j + 1) % rs], rb[(j + 1) % rs], rb[j]))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
mz = 0.5
new_object("Mouth", bm, MAT["dark"], inky, (0.0, -body_radius_at(mz) + 0.005, mz))

# Scarf band around the "neck".
sz = 0.3
bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=False, segments=48, radius1=body_radius_at(sz - 0.07) + 0.05,
                      radius2=body_radius_at(sz + 0.07) + 0.05, depth=0.16)
bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.05)
scarf = new_object("Scarf", bm, MAT["scarf"], inky, (0.0, 0.0, sz))
scarf.rotation_euler = (0.08, 0.0, 0.0)

# Scarf tail: a wavy ribbon whose origin is the knot, hanging down and back.
bm = bmesh.new()
n = 9
left, right = [], []
for i in range(n):
    f = i / (n - 1)
    z = -0.44 * f
    wob = math.sin(f * 3.0) * 0.05
    w = 0.075 * (1.0 - 0.25 * f)
    left.append(bm.verts.new((-w, wob, z)))
    right.append(bm.verts.new((w, wob, z)))
for i in range(n - 1):
    bm.faces.new((left[i], right[i], right[i + 1], left[i + 1]))
bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.035)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
tail = new_object("ScarfTail", bm, MAT["scarf"], inky, (0.44, 0.08, sz + 0.05))
tail.rotation_euler = (0.25, -0.65, 0.2)

for side, sx in (("L", -1), ("R", 1)):
    new_object("Foot" + side, sphere_bm(0.15, 0.19, 0.085), MAT["feet"], inky, (0.19 * sx, -0.07, 0.07))

# ---------------------------------------------------------------- Droplet
drop = new_object("Droplet", lathe_bm(teardrop_profile(0.42, 0.42, -0.42, 36, 1.1), 36), MAT["drop"])
drop.location = (3.0, 0.0, 0.0)


def export(path, roots):
    bpy.ops.object.select_all(action="DESELECT")
    for r in roots:
        r.select_set(True)
        for c in r.children_recursive:
            c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True)
    print("exported", path)


drop.location = (0.0, 0.0, 0.0)
export(os.path.join(OUT, "droplet.glb"), [drop])
drop.location = (1.6, 0.0, 0.6)
export(os.path.join(OUT, "inky.glb"), [inky])

# ---------------------------------------------------------------- preview render
if PREVIEW:
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 60
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (1.2, -4.2, 1.4)
    direction = (0.6 - cam.location[0], 0.0 - cam.location[1], 0.65 - cam.location[2])
    from mathutils import Vector
    cam.rotation_euler = Vector(direction).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_cavity = True
    scene.display.shading.show_object_outline = True
    scene.render.resolution_x = 700
    scene.render.resolution_y = 700
    scene.render.filepath = PREVIEW
    bpy.ops.render.render(write_still=True)
    print("preview", PREVIEW)
