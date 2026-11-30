"""Builds the storybook used on the "choose your book" screen and exports it as .glb.

Run (no Blender window needed):
  E:\\blender\\blender.exe --background --factory-startup --python tools/blender/make_books.py -- out=assets/models preview=<png>

Objects are named so the game can paint and animate them:
  Back, Spine, Pages, PageFront (the first page, lit up when the book opens),
  Cover (origin on the spine hinge, so it swings open around the vertical axis) with
  children CoverFrame, Corners, Emblem, Gem, Clasp.
The book stands upright, spine on the left, front facing -Y (Godot +Z).
Colours here are only for the preview; the game applies its own cartoon materials.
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

W = 1.0      # width (x)
H = 1.36     # height (z)
T = 0.30     # thickness (y)
BOARD = 0.035


def lin(hexstr):
    h = hexstr.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


def material(name, hexstr, rough=0.5, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    rgb = lin(hexstr)
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    m.diffuse_color = (*rgb, 1.0)
    return m


MAT = {
    "cover": material("Cover", "#2f8f5b", 0.55),
    "page": material("Page", "#fff4dc", 0.8),
    "gold": material("Gold", "#ffc93c", 0.3, 0.6),
    "gem": material("Gem", "#49c6ff", 0.1),
    "light": material("PageLight", "#fffbe8", 0.9),
}


def box(name, size, center, mat, bevel=0.0, parent=None, segments=3):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    ob.location = center
    me.materials.append(mat)
    if bevel > 0.0:
        mod = ob.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = segments
        mod.limit_method = "NONE"
    for p in me.polygons:
        p.use_smooth = True
    if parent is not None:
        ob.parent = parent
        ob.location = (center[0] - parent.location.x, center[1] - parent.location.y, center[2] - parent.location.z)
    return ob


def apply_mods(ob):
    bpy.context.view_layer.objects.active = ob
    for o in scene.objects:
        o.select_set(False)
    ob.select_set(True)
    for mod in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


# --- Back board, spine and pages ----------------------------------------------
back = box("Back", (W, BOARD, H), (W * 0.5, T * 0.5 - BOARD * 0.5, H * 0.5), MAT["cover"], 0.012)
spine_bm = bmesh.new()
bmesh.ops.create_cone(spine_bm, cap_ends=True, segments=24, radius1=T * 0.5, radius2=T * 0.5, depth=H)
for v in spine_bm.verts:
    if v.co.x > 0.0:
        v.co.x *= 0.15
    v.co.x *= 0.55
me = bpy.data.meshes.new("Spine")
spine_bm.to_mesh(me)
spine_bm.free()
spine = bpy.data.objects.new("Spine", me)
scene.collection.objects.link(spine)
spine.location = (0.0, 0.0, H * 0.5)
me.materials.append(MAT["cover"])
for p in me.polygons:
    p.use_smooth = True

pages = box("Pages", (W - 0.07, T - BOARD * 2.0 - 0.01, H - 0.07), (W * 0.5 + 0.01, 0.0, H * 0.5), MAT["page"], 0.01)
# Page edges: a few grooves so the block reads as stacked paper.
for i in range(6):
    z = 0.12 + i * (H - 0.24) / 5.0
    box("PageLine%d" % i, (0.004, T - BOARD * 2.0 - 0.02, 0.006), (W - 0.025 + 0.002, 0.0, z), MAT["gold"], 0.0, pages)
page_front = box("PageFront", (W - 0.12, 0.004, H - 0.12), (W * 0.5 + 0.02, -(T * 0.5 - BOARD) + 0.002, H * 0.5),
                 MAT["light"])

# --- Front cover (hinged on the spine) ------------------------------------------
hinge = (0.0, -(T * 0.5 - BOARD * 0.5), 0.0)
cover = bpy.data.objects.new("Cover", None)
scene.collection.objects.link(cover)
cover.location = hinge
board = box("CoverBoard", (W, BOARD, H), (W * 0.5, hinge[1], H * 0.5), MAT["cover"], 0.012, cover)
front_y = hinge[1] - BOARD * 0.5
# Raised frame around the cover.
frame_parts = []
inset = 0.09
for name, size, c in [
    ("FrameTop", (W - inset * 2.0, 0.018, 0.035), (W * 0.5, front_y - 0.006, H - inset)),
    ("FrameBottom", (W - inset * 2.0, 0.018, 0.035), (W * 0.5, front_y - 0.006, inset)),
    ("FrameLeft", (0.035, 0.018, H - inset * 2.0), (inset, front_y - 0.006, H * 0.5)),
    ("FrameRight", (0.035, 0.018, H - inset * 2.0), (W - inset, front_y - 0.006, H * 0.5)),
]:
    frame_parts.append(box(name, size, c, MAT["gold"], 0.008, cover))
# Gold corner caps on the outer edge.
for i, (x, z) in enumerate([(W - 0.06, H - 0.06), (W - 0.06, 0.06)]):
    box("Corner%d" % i, (0.13, BOARD + 0.02, 0.13), (x, hinge[1], z), MAT["gold"], 0.02, cover)
# Emblem: a round medallion with a gem in the middle.
em_bm = bmesh.new()
bmesh.ops.create_cone(em_bm, cap_ends=True, segments=40, radius1=0.24, radius2=0.22, depth=0.03)
me = bpy.data.meshes.new("Emblem")
em_bm.to_mesh(me)
em_bm.free()
emblem = bpy.data.objects.new("Emblem", me)
scene.collection.objects.link(emblem)
emblem.parent = cover
emblem.location = (W * 0.5 - hinge[0], front_y - 0.015 - hinge[1], H * 0.58)
emblem.rotation_euler = (math.radians(90), 0, 0)
me.materials.append(MAT["gold"])
for p in me.polygons:
    p.use_smooth = True
gem_bm = bmesh.new()
bmesh.ops.create_icosphere(gem_bm, subdivisions=1, radius=0.12)
for v in gem_bm.verts:
    v.co.y *= 0.55
me = bpy.data.meshes.new("Gem")
gem_bm.to_mesh(me)
gem_bm.free()
gem = bpy.data.objects.new("Gem", me)
scene.collection.objects.link(gem)
gem.parent = cover
gem.location = (W * 0.5 - hinge[0], front_y - 0.05 - hinge[1], H * 0.58)
me.materials.append(MAT["gem"])
# Clasp strap on the right edge.
box("Clasp", (0.16, BOARD + 0.05, 0.14), (W + 0.01, hinge[1] - 0.005, H * 0.45), MAT["gold"], 0.02, cover)

for ob in list(scene.objects):
    if ob.type == "MESH" and ob.modifiers:
        apply_mods(ob)

# --- Export ------------------------------------------------------------------------
path = os.path.join(OUT, "book.glb")
bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_yup=True)
print("exported", path)

if PREVIEW:
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    cam.location = (2.4, -3.2, 1.7)
    target = (0.45, 0.0, 0.65)
    d = (target[0] - cam.location.x, target[1] - cam.location.y, target[2] - cam.location.z)
    cam.rotation_euler = (math.atan2(math.hypot(d[0], d[1]), -d[2]), 0, math.atan2(d[1], d[0]) - math.pi / 2)
    scene.camera = cam
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(30))
    scene.collection.objects.link(sun)
    cover.rotation_euler = (0, 0, math.radians(-35))
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "CYCLES"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.filepath = PREVIEW
    world = bpy.data.worlds.new("W")
    world.color = (0.9, 0.88, 0.95)
    scene.world = world
    bpy.ops.render.render(write_still=True)
    print("preview", PREVIEW)
