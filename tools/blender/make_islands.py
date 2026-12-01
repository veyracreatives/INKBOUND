"""Builds INKBOUND's floating islands for every world and renders them as sprites.

Each island is a floating sketchbook page: a coloured top (grass, sand, snow...), a stack
of paper pages for its edge, a rocky underside, and decorations on the left/right sides.
The middle strip of every island is kept clear because the game paints the dotted road there.

Run (no Blender window needed):
  E:\\blender\\blender.exe --background --factory-startup --python tools/blender/make_islands.py -- out=assets/islands

Outputs <world>_<n>.png plus islands.json, which holds each sprite's size and the outline of
its walkable top surface in sprite pixels (the game uses it for gameplay and road placement).
"""
import bpy
import bmesh
import json
import math
import os
import random
import sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opts = dict(a.split("=", 1) for a in argv if "=" in a)
OUT = os.path.abspath(opts.get("out", "assets/islands"))
ONLY = opts.get("only", "")
VARIANTS = int(opts.get("variants", "5"))
PPU = 125.0           # sprite pixels per Blender unit (= game pixels at scale 1)
DEPRESSION = 45.0     # camera looks down this many degrees from horizontal
os.makedirs(OUT, exist_ok=True)

WORLDS = {
    "meadow": {"inner": "#93d66b", "rim": "#6cbf52", "page_a": "#fff6e2", "page_b": "#efdcb6", "under": "#9b7a5a"},
    "desert": {"inner": "#f7cd72", "rim": "#eba552", "page_a": "#fff0d2", "page_b": "#ecd09c", "under": "#c27c4e"},
    "frost":  {"inner": "#f6fbff", "rim": "#cfe6f8", "page_a": "#eef5ff", "page_b": "#c9dbf3", "under": "#8aa6c9"},
    "lagoon": {"inner": "#79d68f", "rim": "#ffe2a0", "page_a": "#fff8e6", "page_b": "#f2dfb8", "under": "#7a8f6a"},
    "ember":  {"inner": "#5f4c63", "rim": "#ff8a3d", "page_a": "#7b6676", "page_b": "#594656", "under": "#3b2c3c", "rim_glow": 0.35},
    "candy":  {"inner": "#ffd1ea", "rim": "#ff8fc4", "page_a": "#fff4fb", "page_b": "#f7d6ea", "under": "#8a5a3e"},
    "haunted": {"inner": "#56705e", "rim": "#9a86d0", "page_a": "#d9d2c0", "page_b": "#b8ae98", "under": "#3b3448", "rim_glow": 0.25},
    "clock":  {"inner": "#e8c98f", "rim": "#b8862e", "page_a": "#fff1d6", "page_b": "#e9d2a8", "under": "#6b5038"},
    "storm":  {"inner": "#7faa98", "rim": "#5a6f9a", "page_a": "#e6ecf5", "page_b": "#c3cde0", "under": "#4a5068"},
    "galaxy": {"inner": "#4a3a8a", "rim": "#b07cff", "page_a": "#6a5aa8", "page_b": "#4f4285", "under": "#2a2050", "rim_glow": 0.4},
}


def lin(hexstr):
    h = hexstr.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


# ------------------------------------------------------------------ scene setup

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
try:
    scene.render.engine = "BLENDER_EEVEE"
except TypeError:
    scene.render.engine = "BLENDER_EEVEE_NEXT"
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = "Standard"
try:
    scene.eevee.taa_render_samples = 16
except AttributeError:
    pass

world = bpy.data.worlds.new("Sky")
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
bg.inputs["Color"].default_value = (*lin("#c9c0ff"), 1.0)
bg.inputs["Strength"].default_value = 0.55
scene.world = world

sun_data = bpy.data.lights.new("Sun", "SUN")
sun_data.energy = 3.2
sun_data.angle = math.radians(8)
sun = bpy.data.objects.new("Sun", sun_data)
scene.collection.objects.link(sun)
sun.rotation_euler = (math.radians(40), math.radians(-25), math.radians(-30))

cam_data = bpy.data.cameras.new("Cam")
cam_data.type = "ORTHO"
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
cam.rotation_euler = (math.radians(90.0 - DEPRESSION), 0.0, 0.0)
CAM_DIR = Vector((0.0, math.cos(math.radians(DEPRESSION)), -math.sin(math.radians(DEPRESSION))))
CAM_UP = Vector((0.0, math.sin(math.radians(DEPRESSION)), math.cos(math.radians(DEPRESSION))))
CAM_RIGHT = Vector((1.0, 0.0, 0.0))

_mats = {}


def toon(hexstr, glow=0.0, page=False):
    """Cartoon material: light measured by a white diffuse, stepped into 3 tones.
    page=True adds faint notebook lines and a crayon-like grain."""
    key = (hexstr, glow, page)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new("Toon_" + hexstr)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    diff = nt.nodes.new("ShaderNodeBsdfDiffuse")
    diff.inputs["Color"].default_value = (1, 1, 1, 1)
    s2r = nt.nodes.new("ShaderNodeShaderToRGB")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    els = ramp.color_ramp.elements
    els[0].position = 0.0
    els[0].color = (0.58, 0.55, 0.7, 1)
    els[1].position = 0.32
    els[1].color = (0.84, 0.82, 0.9, 1)
    e3 = els.new(0.62)
    e3.color = (1, 1, 1, 1)
    mul = nt.nodes.new("ShaderNodeMixRGB")
    mul.blend_type = "MULTIPLY"
    mul.inputs["Fac"].default_value = 1.0
    mul.inputs["Color2"].default_value = (*lin(hexstr), 1)
    if page:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(tc.outputs["Object"], sep.inputs[0])
        m1 = nt.nodes.new("ShaderNodeMath"); m1.operation = "MULTIPLY"; m1.inputs[1].default_value = 1.0 / 0.28
        m2 = nt.nodes.new("ShaderNodeMath"); m2.operation = "FRACT"
        m3 = nt.nodes.new("ShaderNodeMath"); m3.operation = "SUBTRACT"; m3.inputs[1].default_value = 0.5
        m4 = nt.nodes.new("ShaderNodeMath"); m4.operation = "ABSOLUTE"
        m5 = nt.nodes.new("ShaderNodeMath"); m5.operation = "LESS_THAN"; m5.inputs[1].default_value = 0.035
        m6 = nt.nodes.new("ShaderNodeMath"); m6.operation = "MULTIPLY"; m6.inputs[1].default_value = 0.22
        nt.links.new(sep.outputs["Y"], m1.inputs[0])
        for a, b in ((m1, m2), (m2, m3), (m3, m4), (m4, m5), (m5, m6)):
            nt.links.new(a.outputs[0], b.inputs[0])
        noise = nt.nodes.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value = 9.0
        nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
        grain = nt.nodes.new("ShaderNodeMixRGB"); grain.blend_type = "MULTIPLY"
        grain.inputs["Fac"].default_value = 0.12
        grain.inputs["Color1"].default_value = (*lin(hexstr), 1)
        nt.links.new(noise.outputs["Color"], grain.inputs["Color2"])
        lines = nt.nodes.new("ShaderNodeMixRGB")
        lines.inputs["Color2"].default_value = (*lin("#5b8fd6"), 1)
        nt.links.new(m6.outputs[0], lines.inputs["Fac"])
        nt.links.new(grain.outputs["Color"], lines.inputs["Color1"])
        nt.links.new(lines.outputs["Color"], mul.inputs["Color2"])
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(diff.outputs["BSDF"], s2r.inputs["Shader"])
    nt.links.new(s2r.outputs["Color"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], mul.inputs["Color1"])
    if glow > 0.0:
        add = nt.nodes.new("ShaderNodeMixRGB")
        add.blend_type = "ADD"
        add.inputs["Fac"].default_value = glow
        add.inputs["Color2"].default_value = (*lin(hexstr), 1)
        nt.links.new(mul.outputs["Color"], add.inputs["Color1"])
        nt.links.new(add.outputs["Color"], emit.inputs["Color"])
    else:
        nt.links.new(mul.outputs["Color"], emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    m.diffuse_color = (*lin(hexstr), 1)
    _mats[key] = m
    return m


OUTLINE = bpy.data.materials.new("Outline")
OUTLINE.use_nodes = True
OUTLINE.node_tree.nodes.clear()
_o = OUTLINE.node_tree.nodes.new("ShaderNodeOutputMaterial")
_e = OUTLINE.node_tree.nodes.new("ShaderNodeEmission")
_e.inputs["Color"].default_value = (*lin("#2a2148"), 1)
OUTLINE.node_tree.links.new(_e.outputs["Emission"], _o.inputs["Surface"])
OUTLINE.use_backface_culling = True


def mesh_object(name, bm, mats, smooth=True, outline=0.025, parent=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = smooth
    for m in mats:
        me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    if parent is not None:
        ob.parent = parent
    if outline > 0.0:
        hull = bpy.data.objects.new(name + "_ink", me.copy())
        scene.collection.objects.link(hull)
        hull.parent = ob
        hm = hull.data
        hm.materials.clear()
        hm.materials.append(OUTLINE)
        for p in hm.polygons:
            p.material_index = 0
        bmh = bmesh.new()
        bmh.from_mesh(hm)
        for v in bmh.verts:
            v.co += v.normal * outline
        bmesh.ops.reverse_faces(bmh, faces=bmh.faces)
        bmh.to_mesh(hm)
        bmh.free()
    return ob


# ------------------------------------------------------------------ primitives

def bm_sphere(r, sx=1.0, sy=1.0, sz=1.0, segs=12, rings=8):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=r)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    return bm


def bm_cone(r1, r2, h, segs=10):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r1, radius2=r2, depth=h)
    bmesh.ops.translate(bm, vec=(0, 0, h * 0.5), verts=bm.verts)
    return bm


def bm_rock(r, rng, squash=0.7):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
    for v in bm.verts:
        v.co *= rng.uniform(0.8, 1.15)
        v.co.z *= squash
    return bm


def part(name, bm, color, parent, loc, rot=(0, 0, 0), scale=1.0, glow=0.0, smooth=True, outline=0.02):
    ob = mesh_object(name, bm, [toon(color, glow)], smooth=smooth, outline=outline, parent=parent)
    ob.location = loc
    ob.rotation_euler = rot
    ob.scale = (scale, scale, scale)
    return ob


# ------------------------------------------------------------------ decorations

def deco_meadow(root, loc, rng, big=False):
    kind = rng.random()
    s = rng.uniform(0.8, 1.2)
    if big:
        # Giant pencil stuck in the ground.
        pen = bpy.data.objects.new("Pencil", None)
        scene.collection.objects.link(pen)
        pen.parent = root
        pen.location = loc
        pen.rotation_euler = (rng.uniform(-0.3, 0.3), rng.uniform(0.25, 0.4), rng.uniform(0, 6.28))
        part("PencilBody", bm_cone(0.16, 0.16, 1.5, 6), "#ffcf3f", pen, (0, 0, 0.35), smooth=False)
        part("PencilWood", bm_cone(0.16, 0.05, 0.35, 6), "#f2c89a", pen, (0, 0, 0.0), rot=(math.pi, 0, 0), smooth=False)
        part("PencilEraser", bm_cone(0.165, 0.165, 0.22, 12), "#ff8fb1", pen, (0, 0, 1.85))
        return
    if kind < 0.4:
        t = bpy.data.objects.new("Tree", None)
        scene.collection.objects.link(t)
        t.parent = root
        t.location = loc
        part("Trunk", bm_cone(0.07 * s, 0.05 * s, 0.4 * s, 8), "#8a5a3b", t, (0, 0, 0))
        green = rng.choice(["#5cbf4a", "#6fd15a", "#4fae48"])
        part("Canopy", bm_sphere(0.32 * s, 1, 1, 0.95), green, t, (0, 0, 0.55 * s))
        part("Canopy2", bm_sphere(0.2 * s), green, t, (0.18 * s, -0.05, 0.42 * s))
    elif kind < 0.65:
        for i in range(3):
            part("Bush", bm_sphere(rng.uniform(0.1, 0.17)), "#58b84a", root,
                 (loc[0] + rng.uniform(-0.15, 0.15), loc[1] + rng.uniform(-0.15, 0.15), 0.06))
    elif kind < 0.85:
        for i in range(rng.randint(3, 6)):
            col = rng.choice(["#ff8fb1", "#ffd84a", "#ffffff", "#b79cff"])
            part("Flower", bm_sphere(0.05), col, root,
                 (loc[0] + rng.uniform(-0.25, 0.25), loc[1] + rng.uniform(-0.25, 0.25), 0.05), outline=0.012)
    else:
        m = bpy.data.objects.new("Mushroom", None)
        scene.collection.objects.link(m)
        m.parent = root
        m.location = loc
        part("Stem", bm_cone(0.05, 0.05, 0.18, 8), "#fff3dd", m, (0, 0, 0))
        part("Cap", bm_sphere(0.15, 1, 1, 0.6), "#ff5a4f", m, (0, 0, 0.2))


def deco_desert(root, loc, rng, big=False):
    kind = rng.random()
    s = rng.uniform(0.8, 1.25)
    if big:
        c = bpy.data.objects.new("Crayon", None)
        scene.collection.objects.link(c)
        c.parent = root
        c.location = loc
        c.rotation_euler = (rng.uniform(-0.35, 0.35), rng.uniform(0.2, 0.45), rng.uniform(0, 6.28))
        col = rng.choice(["#ff5a4f", "#3fa7ff", "#9b6cf0"])
        part("CrayonBody", bm_cone(0.2, 0.2, 1.2, 14), col, c, (0, 0, 0.3))
        part("CrayonLabel", bm_cone(0.205, 0.205, 0.5, 14), "#fff3dd", c, (0, 0, 0.6))
        part("CrayonTip", bm_cone(0.2, 0.03, 0.3, 14), col, c, (0, 0, 0.0), rot=(math.pi, 0, 0))
        return
    if kind < 0.45:
        cac = bpy.data.objects.new("Cactus", None)
        scene.collection.objects.link(cac)
        cac.parent = root
        cac.location = loc
        g = "#4fb36b"
        part("CacBody", bm_cone(0.09 * s, 0.09 * s, 0.5 * s, 10), g, cac, (0, 0, 0))
        part("CacTop", bm_sphere(0.09 * s), g, cac, (0, 0, 0.5 * s))
        side = rng.choice([-1, 1])
        part("CacArm", bm_cone(0.06 * s, 0.06 * s, 0.2 * s, 8), g, cac, (side * 0.13 * s, 0, 0.22 * s))
        part("CacArmTop", bm_sphere(0.06 * s), g, cac, (side * 0.13 * s, 0, 0.42 * s))
        part("CacArmJoin", bm_cone(0.05 * s, 0.05 * s, 0.14 * s, 8), g, cac, (side * 0.07 * s, 0, 0.26 * s), rot=(0, side * math.pi / 2, 0))
    elif kind < 0.8:
        part("Rock", bm_rock(rng.uniform(0.12, 0.24), rng), rng.choice(["#d98a55", "#c97a4a", "#e6a06a"]),
             root, (loc[0], loc[1], 0.05), smooth=False)
    else:
        for i in range(3):
            part("DryBush", bm_sphere(rng.uniform(0.06, 0.1)), "#b48a4f", root,
                 (loc[0] + rng.uniform(-0.12, 0.12), loc[1] + rng.uniform(-0.12, 0.12), 0.05), outline=0.012)


def deco_frost(root, loc, rng, big=False):
    kind = rng.random()
    s = rng.uniform(0.8, 1.25)
    if big:
        sm = bpy.data.objects.new("Snowman", None)
        scene.collection.objects.link(sm)
        sm.parent = root
        sm.location = loc
        sm.rotation_euler = (0, 0, rng.uniform(-0.6, 0.6))
        part("SnowBase", bm_sphere(0.3, segs=16, rings=10), "#ffffff", sm, (0, 0, 0.25))
        part("SnowMid", bm_sphere(0.22, segs=16, rings=10), "#ffffff", sm, (0, 0, 0.66))
        part("SnowHead", bm_sphere(0.16, segs=16, rings=10), "#ffffff", sm, (0, 0, 0.98))
        part("Carrot", bm_cone(0.035, 0.0, 0.18, 8), "#ff8a2a", sm, (0, -0.15, 0.98), rot=(math.pi / 2, 0, 0))
        part("Scarf", bm_cone(0.2, 0.2, 0.07, 16), "#ff5a4f", sm, (0, 0, 0.83))
        return
    if kind < 0.5:
        p = bpy.data.objects.new("Pine", None)
        scene.collection.objects.link(p)
        p.parent = root
        p.location = loc
        part("PineTrunk", bm_cone(0.05 * s, 0.05 * s, 0.15 * s, 6), "#7a5038", p, (0, 0, 0))
        for i, (r, z) in enumerate([(0.3, 0.12), (0.23, 0.36), (0.15, 0.58)]):
            part("PineLayer", bm_cone(r * s, 0.0, 0.32 * s, 10), "#2f8a5e", p, (0, 0, z * s))
            part("PineSnow", bm_cone(r * 0.55 * s, 0.0, 0.17 * s, 10), "#ffffff", p, (0, 0, (z + 0.16) * s), outline=0.0)
    elif kind < 0.75:
        part("SnowMound", bm_sphere(rng.uniform(0.15, 0.28), 1, 1, 0.45), "#ffffff", root, (loc[0], loc[1], 0.0))
    else:
        c = bpy.data.objects.new("Crystal", None)
        scene.collection.objects.link(c)
        c.parent = root
        c.location = loc
        for i in range(rng.randint(2, 3)):
            h = rng.uniform(0.25, 0.45) * s
            part("Ice", bm_cone(0.07 * s, 0.0, h, 5), "#8fe3ff", c,
                 (rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), 0.0),
                 rot=(rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.35), 0), glow=0.25, smooth=False)


def deco_lagoon(root, loc, rng, big=False):
    kind = rng.random()
    s = rng.uniform(0.85, 1.2)
    if big:
        u = bpy.data.objects.new("Umbrella", None)
        scene.collection.objects.link(u)
        u.parent = root
        u.location = loc
        u.rotation_euler = (rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), 0)
        part("Pole", bm_cone(0.025, 0.025, 0.85, 6), "#fff3dd", u, (0, 0, 0))
        part("Canopy", bm_cone(0.55, 0.0, 0.25, 12), rng.choice(["#ff5a4f", "#3fa7ff", "#ffcf3f"]), u, (0, 0, 0.75), smooth=False)
        part("Towel", bm_cone(0.25, 0.25, 0.02, 4), "#ff8fb1", u, (0.35, -0.1, 0.0), rot=(0, 0, 0.785), smooth=False, outline=0.01)
        return
    if kind < 0.45:
        palm = bpy.data.objects.new("Palm", None)
        scene.collection.objects.link(palm)
        palm.parent = root
        palm.location = loc
        lean = rng.uniform(-0.12, 0.12)
        top = Vector((0, 0, 0))
        for i in range(5):
            seg = part("PalmTrunk", bm_cone(0.06 * s, 0.055 * s, 0.17 * s, 8), "#b07a4a", palm, tuple(top))
            top += Vector((lean * i * 0.4 * s, 0, 0.16 * s))
        for k in range(6):
            a = k * math.pi / 3 + rng.uniform(-0.2, 0.2)
            leaf = part("Leaf", bm_sphere(0.28 * s, 1.0, 0.32, 0.08), "#3fbf5f", palm, tuple(top + Vector((0, 0, 0.03))),
                        rot=(0, 0.35, a), smooth=False)
            leaf.location = top + Vector((math.cos(a) * 0.2 * s, math.sin(a) * 0.2 * s, 0.0))
        part("Coconut", bm_sphere(0.05 * s), "#7a5038", palm, tuple(top + Vector((0.05, -0.04, -0.05))), outline=0.01)
    elif kind < 0.7:
        part("Puddle", bm_cone(rng.uniform(0.18, 0.3), rng.uniform(0.18, 0.3), 0.02, 16), "#5fd3e6", root,
             (loc[0], loc[1], 0.0), outline=0.012, glow=0.15)
    elif kind < 0.85:
        part("Shell", bm_sphere(0.08, 1, 1, 0.5), rng.choice(["#ffb3c7", "#fff3dd"]), root, (loc[0], loc[1], 0.02), outline=0.012)
    else:
        for i in range(4):
            part("Hibiscus", bm_sphere(0.055), rng.choice(["#ff5a8a", "#ffd84a"]), root,
                 (loc[0] + rng.uniform(-0.2, 0.2), loc[1] + rng.uniform(-0.2, 0.2), 0.05), outline=0.012)


def deco_ember(root, loc, rng, big=False):
    kind = rng.random()
    s = rng.uniform(0.8, 1.25)
    if big:
        v = bpy.data.objects.new("Volcano", None)
        scene.collection.objects.link(v)
        v.parent = root
        v.location = loc
        part("Cone", bm_cone(0.55, 0.18, 0.55, 12), "#4a3a4c", v, (0, 0, 0), smooth=False)
        part("Lava", bm_cone(0.17, 0.17, 0.03, 12), "#ffb03a", v, (0, 0, 0.55), glow=0.9, outline=0.0)
        part("Drip", bm_cone(0.05, 0.03, 0.35, 6), "#ff7a2a", v, (0.12, -0.1, 0.25), rot=(0.5, 0.3, 0), glow=0.8, outline=0.0)
        return
    if kind < 0.4:
        for i in range(rng.randint(2, 3)):
            h = rng.uniform(0.25, 0.55) * s
            part("Spike", bm_cone(0.1 * s, 0.0, h, 6), "#3e3040", root,
                 (loc[0] + rng.uniform(-0.12, 0.12), loc[1] + rng.uniform(-0.12, 0.12), 0.0),
                 rot=(rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), 0), smooth=False)
    elif kind < 0.65:
        part("LavaPool", bm_cone(rng.uniform(0.15, 0.25), rng.uniform(0.15, 0.25), 0.02, 14), "#ff8a2a", root,
             (loc[0], loc[1], 0.0), glow=0.9, outline=0.012)
    elif kind < 0.85:
        c = bpy.data.objects.new("EmberCrystal", None)
        scene.collection.objects.link(c)
        c.parent = root
        c.location = loc
        for i in range(rng.randint(2, 3)):
            part("Ruby", bm_cone(0.06 * s, 0.0, rng.uniform(0.2, 0.35) * s, 5), "#ff4d6d", c,
                 (rng.uniform(-0.06, 0.06), rng.uniform(-0.06, 0.06), 0.0),
                 rot=(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0), glow=0.5, smooth=False)
    else:
        part("Stump", bm_cone(0.1 * s, 0.08 * s, 0.18 * s, 7), "#2e2430", root, (loc[0], loc[1], 0.0), smooth=False)


def grp(name, root, loc, rot=(0, 0, 0)):
    o = bpy.data.objects.new(name, None)
    scene.collection.objects.link(o)
    o.parent = root
    o.location = loc
    o.rotation_euler = rot
    return o


def bm_box(sx, sy, sz):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz + sz * 0.5))
    return bm


def deco_candy(root, loc, rng, big=False):
    kind = rng.random()
    s = rng.uniform(0.85, 1.2)
    if big:
        # A giant swirly lollipop.
        lp = grp("Lollipop", root, loc, (rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), rng.uniform(0, 6.28)))
        part("Stick", bm_cone(0.035, 0.035, 0.95, 8), "#fff6ee", lp, (0, 0, 0))
        disc = grp("Swirl", lp, (0, 0, 1.15), (math.pi / 2, 0, 0))
        cols = ["#ff5fa8", "#ffffff", "#5fd0ff", "#ffffff", "#ffd23f"]
        for i, r in enumerate([0.42, 0.34, 0.26, 0.18, 0.1]):
            part("Ring", bm_cone(r, r, 0.08 + i * 0.01, 24), cols[i], disc, (0, 0, -0.04 - i * 0.005), outline=0.012 if i == 0 else 0.0)
        return
    if kind < 0.3:
        # Candy cane: red and white stripes.
        cane = grp("Cane", root, loc, (rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), rng.uniform(0, 6.28)))
        for i in range(6):
            part("Stripe", bm_cone(0.05 * s, 0.05 * s, 0.09 * s, 10), "#ff4a5a" if i % 2 == 0 else "#ffffff", cane,
                 (0, 0, i * 0.09 * s), outline=0.012 if i == 0 else 0.0)
        part("Hook", bm_sphere(0.09 * s, 1.4, 0.6, 0.6), "#ff4a5a", cane, (0.06 * s, 0, 0.58 * s))
    elif kind < 0.55:
        for i in range(rng.randint(2, 4)):
            col = rng.choice(["#ff5fa8", "#ffb03a", "#7ad94f", "#5fb8ff", "#b07cff"])
            g = grp("Gumdrop", root, (loc[0] + rng.uniform(-0.18, 0.18), loc[1] + rng.uniform(-0.18, 0.18), 0.0))
            part("Drop", bm_sphere(0.1 * s, 1, 1, 1.1), col, g, (0, 0, 0.06 * s))
    elif kind < 0.8:
        cup = grp("Cupcake", root, loc)
        part("Wrapper", bm_cone(0.13 * s, 0.17 * s, 0.17 * s, 14), "#5fd0ff", cup, (0, 0, 0), smooth=False)
        part("Frosting", bm_sphere(0.19 * s, 1, 1, 0.75), rng.choice(["#ffd1ea", "#fff6ee", "#c9b0ff"]), cup, (0, 0, 0.2 * s))
        part("Frosting2", bm_cone(0.13 * s, 0.0, 0.15 * s, 12), "#ffd1ea", cup, (0, 0, 0.27 * s))
        part("Cherry", bm_sphere(0.05 * s), "#ff3a4a", cup, (0, 0, 0.44 * s), outline=0.01)
    else:
        for i in range(8):
            part("Sprinkle", bm_cone(0.018, 0.018, 0.07, 6), rng.choice(["#ff5fa8", "#ffd23f", "#5fd0ff", "#7ad94f"]), root,
                 (loc[0] + rng.uniform(-0.25, 0.25), loc[1] + rng.uniform(-0.25, 0.25), 0.02),
                 rot=(math.pi / 2, 0, rng.uniform(0, 6.28)), outline=0.0)


def deco_haunted(root, loc, rng, big=False):
    kind = rng.random()
    s = rng.uniform(0.85, 1.2)
    if big:
        # A crooked dead tree.
        t = grp("DeadTree", root, loc, (rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), rng.uniform(0, 6.28)))
        part("Trunk", bm_cone(0.13, 0.05, 1.0, 7), "#4a3a48", t, (0, 0, 0), smooth=False)
        for i in range(4):
            a = i * 1.7 + rng.uniform(-0.3, 0.3)
            part("Branch", bm_cone(0.04, 0.0, rng.uniform(0.35, 0.55), 5), "#4a3a48", t, (0, 0, 0.45 + i * 0.13),
                 rot=(math.cos(a) * 1.0, math.sin(a) * 1.0, 0), smooth=False)
        part("Owl", bm_sphere(0.07), "#2a2236", t, (0.0, -0.05, 0.95), outline=0.01)
        for sx in (-1, 1):
            part("OwlEye", bm_sphere(0.022), "#ffe14d", t, (sx * 0.028, -0.11, 0.97), glow=1.0, outline=0.0)
        return
    if kind < 0.3:
        g = grp("Tomb", root, loc, (rng.uniform(-0.15, 0.15), 0, rng.uniform(-0.5, 0.5)))
        part("Stone", bm_box(0.24 * s, 0.07 * s, 0.24 * s), "#9a96a8", g, (0, 0, 0), smooth=False)
        part("Top", bm_cone(0.12 * s, 0.12 * s, 0.07 * s, 16), "#9a96a8", g, (0, 0.035 * s, 0.24 * s), rot=(math.pi / 2, 0, 0))
        part("Cross", bm_box(0.03, 0.02, 0.1), "#6b6780", g, (0, -0.045 * s, 0.1 * s), outline=0.0)
    elif kind < 0.55:
        p = grp("Pumpkin", root, loc)
        part("Body", bm_sphere(0.15 * s, 1.2, 1.2, 0.85), "#ff8a2a", p, (0, 0, 0.12 * s))
        part("Stem", bm_cone(0.025, 0.02, 0.08, 6), "#4a7a2a", p, (0, 0, 0.24 * s))
        for sx in (-1, 1):
            part("EyeGlow", bm_sphere(0.03 * s), "#ffe14d", p, (sx * 0.05 * s, -0.16 * s, 0.15 * s), glow=1.2, outline=0.0)
        part("Mouth", bm_sphere(0.05 * s, 1.5, 0.5, 0.4), "#ffe14d", p, (0, -0.16 * s, 0.08 * s), glow=1.2, outline=0.0)
    elif kind < 0.8:
        for i in range(rng.randint(2, 4)):
            m = grp("GlowShroom", root, (loc[0] + rng.uniform(-0.15, 0.15), loc[1] + rng.uniform(-0.15, 0.15), 0.0))
            h = rng.uniform(0.08, 0.16)
            part("Stem", bm_cone(0.025, 0.02, h, 6), "#d9d2c0", m, (0, 0, 0), outline=0.008)
            part("Cap", bm_sphere(0.07, 1, 1, 0.55), "#5ff0d0", m, (0, 0, h), glow=0.8)
    else:
        f = grp("Fence", root, loc, (0, 0, rng.uniform(-0.4, 0.4)))
        for i in range(3):
            part("Picket", bm_cone(0.03, 0.0, 0.32, 4), "#5a4a58", f, (-0.16 + i * 0.16, 0, 0), smooth=False)
        part("Rail", bm_box(0.42, 0.03, 0.03), "#5a4a58", f, (0, 0, 0.14), smooth=False)


def deco_clock(root, loc, rng, big=False):
    kind = rng.random()
    s = rng.uniform(0.85, 1.2)
    if big:
        # A little clock tower.
        t = grp("ClockTower", root, loc, (0, 0, rng.uniform(-0.4, 0.4)))
        part("Tower", bm_box(0.32, 0.32, 0.8), "#c98a5a", t, (0, 0, 0), smooth=False)
        part("Roof", bm_cone(0.28, 0.0, 0.35, 4), "#5a7a8a", t, (0, 0, 0.8), rot=(0, 0, math.pi / 4), smooth=False)
        face = grp("Face", t, (0, -0.17, 0.58), (math.pi / 2, 0, 0))
        part("Dial", bm_cone(0.13, 0.13, 0.03, 20), "#fff6e0", face, (0, 0, 0))
        part("Rim", bm_cone(0.145, 0.145, 0.02, 20), "#b8862e", face, (0, 0, -0.012), outline=0.0)
        part("HandA", bm_box(0.012, 0.012, 0.09), "#2a2230", t, (0, -0.2, 0.58), outline=0.0)
        part("HandB", bm_box(0.012, 0.012, 0.07), "#2a2230", t, (0.02, -0.2, 0.58), rot=(0, 1.3, 0), outline=0.0)
        return
    if kind < 0.35:
        g = grp("Cog", root, (loc[0], loc[1], 0.01), (rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), rng.uniform(0, 6.28)))
        r = rng.uniform(0.14, 0.22) * s
        part("Disc", bm_cone(r, r, 0.05, 16), rng.choice(["#d9a441", "#b8862e", "#c0c4cc"]), g, (0, 0, 0))
        for i in range(8):
            a = i * math.pi / 4
            part("Tooth", bm_box(0.05, 0.05, 0.05), "#b8862e", g, (math.cos(a) * r, math.sin(a) * r, 0), rot=(0, 0, a), outline=0.008)
        part("Hub", bm_cone(r * 0.3, r * 0.3, 0.07, 10), "#5a4a3a", g, (0, 0, 0))
    elif kind < 0.6:
        p = grp("Pipe", root, loc)
        h = rng.uniform(0.3, 0.55) * s
        part("Pipe", bm_cone(0.06, 0.06, h, 10), "#b8862e", p, (0, 0, 0))
        part("Cap", bm_cone(0.085, 0.085, 0.05, 10), "#8a6a2e", p, (0, 0, h))
        for i in range(3):
            part("Steam", bm_sphere(0.06 + i * 0.025), "#ffffff", p, (i * 0.03, 0, h + 0.1 + i * 0.1), outline=0.0)
    elif kind < 0.85:
        for i in range(rng.randint(2, 3)):
            b = grp("Bolt", root, (loc[0] + rng.uniform(-0.15, 0.15), loc[1] + rng.uniform(-0.15, 0.15), 0.0))
            part("Head", bm_cone(0.06, 0.06, 0.04, 6), "#c0c4cc", b, (0, 0, 0.12), smooth=False)
            part("Shaft", bm_cone(0.025, 0.025, 0.12, 8), "#9aa0aa", b, (0, 0, 0))
    else:
        part("Crate", bm_box(0.24 * s, 0.24 * s, 0.2 * s), "#a8703f", root, (loc[0], loc[1], 0.0), rot=(0, 0, rng.uniform(0, 1.5)),
             smooth=False)


def deco_storm(root, loc, rng, big=False):
    kind = rng.random()
    s = rng.uniform(0.85, 1.2)
    if big:
        # A lightning rod with a crackling glowing ball.
        r = grp("Rod", root, loc, (rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), 0))
        part("Base", bm_cone(0.14, 0.1, 0.1, 10), "#5a5f78", r, (0, 0, 0))
        part("Pole", bm_cone(0.035, 0.025, 1.1, 8), "#9aa0b8", r, (0, 0, 0.1))
        part("Ball", bm_sphere(0.11), "#ffe14d", r, (0, 0, 1.25), glow=1.2)
        for i in range(3):
            a = i * 2.1
            part("Spark", bm_cone(0.02, 0.0, 0.18, 4), "#fff6a0", r, (math.cos(a) * 0.12, math.sin(a) * 0.12, 1.25),
                 rot=(math.cos(a) * 1.2, math.sin(a) * 1.2, 0), glow=1.2, outline=0.0)
        return
    if kind < 0.35:
        t = grp("WindTree", root, loc, (0, 0, rng.uniform(0, 6.28)))
        part("Trunk", bm_cone(0.06 * s, 0.04 * s, 0.35 * s, 7), "#5a4438", t, (0, 0, 0), rot=(0, 0.25, 0))
        part("Leaves", bm_sphere(0.22 * s, 1.5, 1, 0.8), "#3f8a6a", t, (0.12 * s, 0, 0.4 * s))
    elif kind < 0.6:
        part("Rock", bm_rock(rng.uniform(0.13, 0.22), rng), "#6a7088", root, (loc[0], loc[1], 0.04), smooth=False)
        part("Puddle", bm_cone(0.2, 0.2, 0.015, 14), "#9fc8ff", root, (loc[0] + 0.15, loc[1] - 0.1, 0.0), glow=0.2, outline=0.01)
    elif kind < 0.85:
        c = grp("Volt", root, loc)
        for i in range(rng.randint(2, 3)):
            part("VoltCrystal", bm_cone(0.06 * s, 0.0, rng.uniform(0.25, 0.4) * s, 5), rng.choice(["#ffe14d", "#7fb8ff"]), c,
                 (rng.uniform(-0.07, 0.07), rng.uniform(-0.07, 0.07), 0), rot=(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0),
                 glow=0.6, smooth=False)
    else:
        w = grp("Vane", root, loc)
        part("VPole", bm_cone(0.02, 0.02, 0.5, 6), "#5a5f78", w, (0, 0, 0))
        part("Arrow", bm_cone(0.05, 0.0, 0.25, 3), "#c94a3a", w, (0, 0, 0.5), rot=(0, math.pi / 2, rng.uniform(0, 6.28)), smooth=False)


def deco_galaxy(root, loc, rng, big=False):
    kind = rng.random()
    s = rng.uniform(0.85, 1.2)
    if big:
        # A little rocket ready for launch.
        r = grp("Rocket", root, loc, (rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), rng.uniform(0, 6.28)))
        part("Body", bm_cone(0.16, 0.16, 0.6, 14), "#f2f2fa", r, (0, 0, 0.12))
        part("Nose", bm_cone(0.16, 0.0, 0.32, 14), "#ff5a6a", r, (0, 0, 0.72))
        part("Window", bm_sphere(0.07), "#7fe0ff", r, (0, -0.15, 0.5), glow=0.5, outline=0.012)
        for i in range(3):
            a = i * 2.094
            part("Fin", bm_box(0.04, 0.16, 0.22), "#ff5a6a", r, (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.08),
                 rot=(0, 0, a + math.pi / 2), smooth=False)
        part("Flame", bm_cone(0.1, 0.0, 0.2, 10), "#ffb03a", r, (0, 0, 0.12), rot=(math.pi, 0, 0), glow=1.0, outline=0.0)
        return
    if kind < 0.3:
        c = grp("Crater", root, loc)
        rr = rng.uniform(0.14, 0.24) * s
        part("Rim", bm_cone(rr, rr * 0.8, 0.05, 16), "#6a5aa8", c, (0, 0, 0))
        part("Hole", bm_cone(rr * 0.75, rr * 0.75, 0.01, 16), "#2a2050", c, (0, 0, 0.045), outline=0.0)
    elif kind < 0.6:
        c = grp("StarCrystal", root, loc)
        for i in range(rng.randint(2, 3)):
            part("Crystal", bm_cone(0.06 * s, 0.0, rng.uniform(0.25, 0.45) * s, 6), rng.choice(["#7fe0ff", "#ff8fe0", "#c9a8ff"]), c,
                 (rng.uniform(-0.07, 0.07), rng.uniform(-0.07, 0.07), 0), rot=(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0),
                 glow=0.7, smooth=False)
    elif kind < 0.85:
        p = grp("MiniPlanet", root, loc)
        part("Stand", bm_cone(0.02, 0.02, 0.22, 6), "#9a90c8", p, (0, 0, 0))
        part("Globe", bm_sphere(0.1 * s), rng.choice(["#ffb03a", "#5fd0ff", "#ff7ab8"]), p, (0, 0, 0.3), glow=0.3)
        part("Ring", bm_cone(0.17 * s, 0.17 * s, 0.01, 18), "#ffd86b", p, (0, 0, 0.3), rot=(0.4, 0, 0), outline=0.0)
    else:
        for i in range(4):
            part("Twinkle", bm_sphere(0.035), "#fff6c0", root,
                 (loc[0] + rng.uniform(-0.2, 0.2), loc[1] + rng.uniform(-0.2, 0.2), 0.05 + rng.uniform(0, 0.25)), glow=1.2, outline=0.0)


DECO = {"meadow": deco_meadow, "desert": deco_desert, "frost": deco_frost, "lagoon": deco_lagoon, "ember": deco_ember,
        "candy": deco_candy, "haunted": deco_haunted, "clock": deco_clock, "storm": deco_storm, "galaxy": deco_galaxy}


# ------------------------------------------------------------------ island

def outline_pts(hx, hy, rng, n=56):
    wa, wb = rng.uniform(0, 6.28), rng.uniform(0, 6.28)
    pts = []
    for k in range(n):
        t = 2 * math.pi * k / n
        cs, sn = math.cos(t), math.sin(t)
        x = math.copysign(abs(cs) ** 0.6, cs)
        y = math.copysign(abs(sn) ** 0.6, sn)
        r = 1 + 0.045 * math.sin(3 * t + wa) + 0.03 * math.sin(5 * t + wb) + rng.uniform(-0.012, 0.012)
        pts.append((x * hx * r, y * hy * r))
    return pts


def inside(pt, poly):
    x, y = pt
    c = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi + 1e-9) + xi:
            c = not c
        j = i
    return c


def build_island(world_name, hx, hy, thick, rng, deco_count):
    cols = WORLDS[world_name]
    root = bpy.data.objects.new("Island", None)
    scene.collection.objects.link(root)
    outline = outline_pts(hx, hy, rng)
    n = len(outline)
    bm = bmesh.new()
    center = bm.verts.new((0, 0, 0.015))
    inner = [bm.verts.new((x * 0.82, y * 0.82, 0.015)) for x, y in outline]
    rim = [bm.verts.new((x, y, 0.0)) for x, y in outline]
    for k in range(n):
        k2 = (k + 1) % n
        f = bm.faces.new((center, inner[k], inner[k2]))
        f.material_index = 0
        f = bm.faces.new((inner[k], rim[k], rim[k2], inner[k2]))
        f.material_index = 1
    prev = rim
    # Paper page stack.
    for i in range(5):
        z = -0.1 * (i + 1)
        sc = 1.0 - 0.012 * (i + 1)
        cur = [bm.verts.new((x * sc * rng.uniform(0.985, 1.015), y * sc * rng.uniform(0.985, 1.015), z)) for x, y in outline]
        for k in range(n):
            k2 = (k + 1) % n
            f = bm.faces.new((prev[k], prev[k2], cur[k2], cur[k]))
            f.material_index = 2 + (i % 2)
        prev = cur
    # Rocky underside tapering to a point.
    for frac, sc, jit in [(0.12, 0.97, 0.03), (0.35, 0.86, 0.06), (0.6, 0.64, 0.08), (0.82, 0.4, 0.1), (0.95, 0.18, 0.08)]:
        z = -0.5 - (thick - 0.5) * frac
        cur = [bm.verts.new((x * sc + rng.uniform(-jit, jit), y * sc + rng.uniform(-jit, jit), z + rng.uniform(-0.05, 0.05))) for x, y in outline]
        for k in range(n):
            k2 = (k + 1) % n
            f = bm.faces.new((prev[k], prev[k2], cur[k2], cur[k]))
            f.material_index = 4
        prev = cur
    tip = bm.verts.new((rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), -thick * 1.1))
    for k in range(n):
        f = bm.faces.new((prev[k], prev[(k + 1) % n], tip))
        f.material_index = 4
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mats = [toon(cols["inner"], page=True), toon(cols["rim"], cols.get("rim_glow", 0.0)),
            toon(cols["page_a"]), toon(cols["page_b"]), toon(cols["under"])]
    mesh_object("Ground", bm, mats, smooth=False, outline=0.03, parent=root)

    # Decorations: only on the left and right sides, keeping the road strip clear.
    inner_poly = [(x * 0.78, y * 0.78) for x, y in outline]
    placed = []
    big_done = False
    tries = 0
    while len(placed) < deco_count and tries < 200:
        tries += 1
        side = rng.choice([-1, 1])
        p = (side * rng.uniform(0.5, 0.8) * hx, rng.uniform(-0.8, 0.8) * hy)
        if not inside(p, inner_poly):
            continue
        if any((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 < 0.16 for q in placed):
            continue
        big = not big_done and rng.random() < 0.45
        DECO[world_name](root, (p[0], p[1], 0.0), rng, big)
        big_done = big_done or big
        placed.append(p)
    return root, outline


def frame_and_render(root, outline, path):
    deps = bpy.context.evaluated_depsgraph_get()
    pts = []
    for ob in [root] + list(root.children_recursive):
        if ob.type != "MESH":
            continue
        mw = ob.matrix_world
        for v in ob.data.vertices:
            pts.append(mw @ v.co)
    us = [p.dot(CAM_RIGHT) for p in pts]
    ws = [p.dot(CAM_UP) for p in pts]
    margin = 0.12
    u0, u1 = min(us) - margin, max(us) + margin
    w0, w1 = min(ws) - margin, max(ws) + margin
    bw, bh = u1 - u0, w1 - w0
    cu, cw = (u0 + u1) * 0.5, (w0 + w1) * 0.5
    cam.location = CAM_RIGHT * cu + CAM_UP * cw - CAM_DIR * 30.0
    cam.data.ortho_scale = max(bw, bh)
    resx, resy = int(round(bw * PPU)), int(round(bh * PPU))
    scene.render.resolution_x = resx
    scene.render.resolution_y = resy
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    poly = []
    for x, y in outline:
        p = Vector((x, y, 0.0))
        px = (p.dot(CAM_RIGHT) - cu) * PPU + resx * 0.5
        py = resy * 0.5 - (p.dot(CAM_UP) - cw) * PPU
        poly.append([round(px, 1), round(py, 1)])
    return [resx, resy], poly


def clear_island(root):
    obs = [root] + list(root.children_recursive)
    for ob in obs:
        data = ob.data
        bpy.data.objects.remove(ob, do_unlink=True)
        if data is not None and data.users == 0:
            bpy.data.meshes.remove(data)


manifest_path = os.path.join(OUT, "islands.json")
manifest = {"ppu": PPU, "worlds": {}}
if os.path.exists(manifest_path) and ONLY:
    with open(manifest_path) as f:
        manifest = json.load(f)

for wi, name in enumerate(WORLDS):
    if ONLY and name not in ONLY.split(","):
        continue
    entries = []
    jobs = [(i, False) for i in range(VARIANTS)]
    jobs.append((99, True))
    for i, start in jobs:
        rng = random.Random(1000 * wi + i)
        if start:
            hx, hy, thick, decos = 1.9, 4.9, 1.5, 9
        else:
            hx, hy = rng.uniform(1.0, 1.45), rng.uniform(1.9, 3.2)
            thick = rng.uniform(1.0, 1.4)
            decos = rng.randint(4, 7)
        root, outline = build_island(name, hx, hy, thick, rng, decos)
        fname = f"{name}_{'start' if start else i}.png"
        size, poly = frame_and_render(root, outline, os.path.join(OUT, fname))
        entries.append({"file": fname, "size": size, "poly": poly, "start": start})
        clear_island(root)
        print("rendered", fname, size)
    manifest["worlds"][name] = entries

with open(manifest_path, "w") as f:
    json.dump(manifest, f, indent=1)
print("manifest", manifest_path)
