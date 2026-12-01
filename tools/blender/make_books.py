"""Builds the storybook used on the "choose your book" screen and exports it as .glb.

Run (no Blender window needed):
  E:\\blender\\blender.exe --background --factory-startup --python tools/blender/make_books.py -- out=assets/models preview=<png>

Objects are named so the game can paint and animate them:
  Back, Spine, SpineBand0-2 (raised bands), Pages, PageEdge0-n (paper lines on the edges),
  PageFront (the first page, lit up when the book opens), Ribbon (the bookmark),
  Leaf0-2 (pivots on the spine, each with a LeafPage child: loose pages that flip over
  after the cover opens), BackCorner0-1,
  Cover (origin on the spine hinge, so it swings open around the vertical axis) with
  children CoverBoard, CoverArt (the painted picture, UV-mapped 0..1), FrameTop/Bottom/
  Left/Right, Corner0-3, Emblem, Gem, Clasp.
The book stands upright, spine on the left, front facing -Y (Godot +Z).
Colours here are only for the preview; the game applies its own materials.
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
T = 0.32     # thickness (y)
BOARD = 0.04
INSET = 0.075  # the frame's distance from the cover edge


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
    "edge": material("PageEdge", "#d9c7a4", 0.9),
    "gold": material("Gold", "#ffc93c", 0.3, 0.6),
    "gem": material("Gem", "#49c6ff", 0.1),
    "light": material("PageLight", "#fffbe8", 0.9),
    "art": material("CoverArt", "#88c0a0", 0.7),
    "ribbon": material("Ribbon", "#d8323f", 0.6),
}


def link(ob, parent=None, world=None):
    scene.collection.objects.link(ob)
    if parent is not None:
        ob.parent = parent
        if world is not None:
            ob.location = (world[0] - parent.location.x, world[1] - parent.location.y, world[2] - parent.location.z)
    elif world is not None:
        ob.location = world
    return ob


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
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    ob = link(bpy.data.objects.new(name, me), parent, center)
    if bevel > 0.0:
        mod = ob.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = segments
        mod.limit_method = "NONE"
    return ob


def quad(name, x0, x1, z0, z1, y, mat, parent=None, uv=True):
    """A flat rectangle in the XZ plane facing -Y, with 0..1 UVs (picture upright)."""
    bm = bmesh.new()
    vs = [bm.verts.new((x0, y, z0)), bm.verts.new((x1, y, z0)), bm.verts.new((x1, y, z1)), bm.verts.new((x0, y, z1))]
    f = bm.faces.new(vs)
    f.normal_update()
    if f.normal.y > 0:
        f.normal_flip()
    if uv:
        layer = bm.loops.layers.uv.new("UVMap")
        for loop in f.loops:
            co = loop.vert.co
            loop[layer].uv = ((co.x - x0) / (x1 - x0), (co.z - z0) / (z1 - z0))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    if parent is not None:
        ob.parent = parent
        ob.location = (-parent.location.x, -parent.location.y, -parent.location.z)
    return ob


def cylinder(name, radius, depth, center, mat, rot=(0, 0, 0), segments=32, parent=None, squash=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius, depth=depth)
    if squash is not None:
        squash(bm)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    ob = link(bpy.data.objects.new(name, me), parent, center)
    ob.rotation_euler = rot
    return ob


def apply_mods(ob):
    bpy.context.view_layer.objects.active = ob
    for o in scene.objects:
        o.select_set(False)
    ob.select_set(True)
    for mod in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


# --- Back board, rounded spine with raised bands, pages ---------------------------
back_y = T * 0.5 - BOARD * 0.5
box("Back", (W, BOARD, H), (W * 0.5, back_y, H * 0.5), MAT["cover"], 0.014)
for i, z in enumerate([H - 0.05, 0.05]):
    box("BackCorner%d" % i, (0.12, BOARD + 0.016, 0.1), (W - 0.055, back_y, z), MAT["gold"], 0.02)


def spine_shape(bm):
    # A half-round spine: the back half bulges out, the front edge stays flat.
    for v in bm.verts:
        if v.co.x > 0.0:
            v.co.x *= 0.12
        v.co.x *= 0.6


cylinder("Spine", T * 0.5, H, (0.0, 0.0, H * 0.5), MAT["cover"], squash=spine_shape)
for i, z in enumerate([H * 0.2, H * 0.5, H * 0.8]):
    cylinder("SpineBand%d" % i, T * 0.5 + 0.012, 0.045, (0.0, 0.0, z), MAT["gold"], squash=spine_shape)

PAGE_D = T - BOARD * 2.0 - 0.045
box("Pages", (W - 0.06, PAGE_D, H - 0.06), (W * 0.5 + 0.005, 0.0, H * 0.5), MAT["page"], 0.012)
# Paper lines on the fore-edge and the top/bottom, so the block reads as stacked pages.
n_lines = 11
for i in range(n_lines):
    y = -PAGE_D * 0.5 + 0.012 + i * (PAGE_D - 0.024) / (n_lines - 1)
    box("PageEdge%d" % i, (0.004, 0.0035, H - 0.1), (W - 0.026, y, H * 0.5), MAT["edge"])
    box("PageEdgeTop%d" % i, (W - 0.12, 0.0035, 0.004), (W * 0.5 + 0.01, y, H - 0.031), MAT["edge"])
page_y = -PAGE_D * 0.5 - 0.001
quad("PageFront", 0.05, W - 0.06, 0.05, H - 0.05, page_y, MAT["light"])
# The ribbon bookmark hanging out of the bottom, with a V-cut tail.
rb = bmesh.new()
rx, rw, rz = W * 0.68, 0.06, -0.16
verts = [rb.verts.new(p) for p in [(rx - rw * 0.5, 0.0, 0.08), (rx + rw * 0.5, 0.0, 0.08),
                                     (rx + rw * 0.5, 0.0, rz), (rx, 0.0, rz + 0.045), (rx - rw * 0.5, 0.0, rz)]]
rb.faces.new(verts)
me = bpy.data.meshes.new("Ribbon")
rb.to_mesh(me)
rb.free()
me.materials.append(MAT["ribbon"])
link(bpy.data.objects.new("Ribbon", me))

# --- Loose pages that flip over after the cover opens (pivots on the spine) --------
LEAF_HINGE_X = 0.035
for i in range(3):
    y = page_y - 0.003 - i * 0.003
    pivot = bpy.data.objects.new("Leaf%d" % i, None)
    link(pivot, None, (LEAF_HINGE_X, y, 0.0))
    leaf = quad("LeafPage%d" % i, LEAF_HINGE_X, W - 0.07, 0.06, H - 0.06, y, MAT["page"], pivot, uv=False)

# --- Front cover (hinged on the spine) ---------------------------------------------
hinge = (0.0, -(T * 0.5 - BOARD * 0.5), 0.0)
cover = bpy.data.objects.new("Cover", None)
link(cover, None, hinge)
box("CoverBoard", (W, BOARD, H), (W * 0.5, hinge[1], H * 0.5), MAT["cover"], 0.014, cover)
front_y = hinge[1] - BOARD * 0.5
# The painted picture, inside the frame.
quad("CoverArt", INSET + 0.02, W - INSET - 0.02, INSET + 0.02, H - INSET - 0.02, front_y - 0.002, MAT["art"], cover)
# A raised gold frame around the picture, with round studs at its corners.
for name, size, c in [
    ("FrameTop", (W - INSET * 2.0 + 0.04, 0.02, 0.04), (W * 0.5, front_y - 0.008, H - INSET)),
    ("FrameBottom", (W - INSET * 2.0 + 0.04, 0.02, 0.04), (W * 0.5, front_y - 0.008, INSET)),
    ("FrameLeft", (0.04, 0.02, H - INSET * 2.0 + 0.04), (INSET, front_y - 0.008, H * 0.5)),
    ("FrameRight", (0.04, 0.02, H - INSET * 2.0 + 0.04), (W - INSET, front_y - 0.008, H * 0.5)),
]:
    box(name, size, c, MAT["gold"], 0.009, cover)
for i, (x, z) in enumerate([(INSET, H - INSET), (W - INSET, H - INSET), (INSET, INSET), (W - INSET, INSET)]):
    cylinder("FrameStud%d" % i, 0.038, 0.03, (x, front_y - 0.02, z), MAT["gold"], (math.radians(90), 0, 0), 20, cover)
# Metal corner protectors on the outer edge, front and back.
for i, (x, z) in enumerate([(W - 0.055, H - 0.05), (W - 0.055, 0.05)]):
    box("Corner%d" % i, (0.12, BOARD + 0.016, 0.1), (x, hinge[1], z), MAT["gold"], 0.02, cover)
# A small medallion with a gem, set into the top of the frame.
cylinder("Emblem", 0.1, 0.03, (W * 0.5, front_y - 0.022, H - INSET), MAT["gold"], (math.radians(90), 0, 0), 40, cover)


def gem_shape(bm):
    for v in bm.verts:
        v.co.y *= 0.55


gem_bm = bmesh.new()
bmesh.ops.create_icosphere(gem_bm, subdivisions=1, radius=0.06)
gem_shape(gem_bm)
me = bpy.data.meshes.new("Gem")
gem_bm.to_mesh(me)
gem_bm.free()
me.materials.append(MAT["gem"])
link(bpy.data.objects.new("Gem", me), cover, (W * 0.5, front_y - 0.045, H - INSET))
# Clasp strap over the right edge.
box("Clasp", (0.15, BOARD + 0.05, 0.13), (W + 0.012, hinge[1] - 0.005, H * 0.45), MAT["gold"], 0.022, cover)

for ob in list(scene.objects):
    if ob.type == "MESH" and ob.modifiers:
        apply_mods(ob)

# --- Export -------------------------------------------------------------------------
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
