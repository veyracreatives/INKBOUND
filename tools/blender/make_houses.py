"""Builds the five world houses for INKBOUND's level select and renders them as sprites.

For every world it renders:
  <world>_house.png   the house on its floating island (the world card in the carousel)
  <world>_inside.png  a cut-away of the house: three floors of level doors and a boss door
                      in the attic
  <world>_open.png    an open, glowing level door (drawn over the current level's door)
  <world>_boss_open.png the same for the boss door
plus houses.json, which records where each door sits in the cut-away image (in pixels)
so the game can put numbers, stars, locks and Inky on top.

Run (no Blender window needed):
  E:\\blender\\blender.exe --background --factory-startup --python tools/blender/make_houses.py -- out=assets/houses
Optional: only=meadow,frost   part=house|inside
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
OUT = os.path.abspath(opts.get("out", "assets/houses"))
ONLY = [w for w in opts.get("only", "").split(",") if w]
PART = opts.get("part", "")
os.makedirs(OUT, exist_ok=True)

HOUSE_W = 900          # target width of the house card sprite
INSIDE_PPU = 128.0     # pixels per Blender unit for the cut-away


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
sun.rotation_euler = (math.radians(50), math.radians(-28), math.radians(-25))

cam_data = bpy.data.cameras.new("Cam")
cam_data.type = "ORTHO"
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam


class View:
    """Orthographic camera looking along +Y, tilted down by `depression` degrees."""

    def __init__(self, depression):
        d = math.radians(depression)
        self.dir = Vector((0.0, math.cos(d), -math.sin(d)))
        self.up = Vector((0.0, math.sin(d), math.cos(d)))
        self.right = Vector((1.0, 0.0, 0.0))
        self.rot = (math.pi / 2 - d, 0.0, 0.0)
        self.cu = 0.0
        self.cw = 0.0
        self.ppu = 100.0
        self.res = (100, 100)

    def frame(self, u0, u1, w0, w1, ppu):
        self.cu, self.cw = (u0 + u1) * 0.5, (w0 + w1) * 0.5
        self.ppu = ppu
        bw, bh = u1 - u0, w1 - w0
        self.res = (int(round(bw * ppu)), int(round(bh * ppu)))
        cam.rotation_euler = self.rot
        cam.location = self.right * self.cu + self.up * self.cw - self.dir * 40.0
        cam.data.ortho_scale = max(bw, bh)
        scene.render.resolution_x, scene.render.resolution_y = self.res

    def px(self, p):
        p = Vector(p)
        return [round((p.dot(self.right) - self.cu) * self.ppu + self.res[0] * 0.5, 1),
                round(self.res[1] * 0.5 - (p.dot(self.up) - self.cw) * self.ppu, 1)]

    def bounds(self, root, margin):
        bpy.context.view_layer.update()
        us, ws = [], []
        for ob in [root] + list(root.children_recursive):
            if ob.type != "MESH":
                continue
            mw = ob.matrix_world
            for v in ob.data.vertices:
                p = mw @ v.co
                us.append(p.dot(self.right))
                ws.append(p.dot(self.up))
        return min(us) - margin, max(us) + margin, min(ws) - margin, max(ws) + margin


def render(path):
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", os.path.basename(path), scene.render.resolution_x, scene.render.resolution_y)


_mats = {}


def toon(hexstr, glow=0.0, lines=None):
    """Cartoon material: light measured by a white diffuse, stepped into 3 tones.
    glow adds the base colour on top (lit windows, lava). lines=(axis, spacing, hex)
    paints thin stripes (planks, bricks, shingles)."""
    key = (hexstr, glow, lines)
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
    els[0].color = (0.6, 0.57, 0.72, 1)
    els[1].position = 0.3
    els[1].color = (0.85, 0.83, 0.92, 1)
    e3 = els.new(0.6)
    e3.color = (1, 1, 1, 1)
    mul = nt.nodes.new("ShaderNodeMixRGB")
    mul.blend_type = "MULTIPLY"
    mul.inputs["Fac"].default_value = 1.0
    base_out = None
    tc = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 6.0
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    grain = nt.nodes.new("ShaderNodeMixRGB")
    grain.blend_type = "MULTIPLY"
    grain.inputs["Fac"].default_value = 0.0 if glow > 0.0 else 0.14
    grain.inputs["Color1"].default_value = (*lin(hexstr), 1)
    nt.links.new(noise.outputs["Color"], grain.inputs["Color2"])
    base_out = grain.outputs["Color"]
    if lines is not None:
        axis, spacing, line_hex = lines
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(tc.outputs["Object"], sep.inputs[0])
        m1 = nt.nodes.new("ShaderNodeMath"); m1.operation = "MULTIPLY"; m1.inputs[1].default_value = 1.0 / spacing
        m2 = nt.nodes.new("ShaderNodeMath"); m2.operation = "FRACT"
        m3 = nt.nodes.new("ShaderNodeMath"); m3.operation = "LESS_THAN"; m3.inputs[1].default_value = 0.07
        nt.links.new(sep.outputs[axis], m1.inputs[0])
        nt.links.new(m1.outputs[0], m2.inputs[0])
        nt.links.new(m2.outputs[0], m3.inputs[0])
        mix = nt.nodes.new("ShaderNodeMixRGB")
        mix.inputs["Color2"].default_value = (*lin(line_hex), 1)
        nt.links.new(m3.outputs[0], mix.inputs["Fac"])
        nt.links.new(base_out, mix.inputs["Color1"])
        base_out = mix.outputs["Color"]
    nt.links.new(base_out, mul.inputs["Color2"])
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


def empty(name, parent, loc=(0, 0, 0), rot=(0, 0, 0)):
    e = bpy.data.objects.new(name, None)
    scene.collection.objects.link(e)
    e.parent = parent
    e.location = loc
    e.rotation_euler = rot
    return e


def clear(root):
    for ob in [root] + list(root.children_recursive):
        data = ob.data
        bpy.data.objects.remove(ob, do_unlink=True)
        if data is not None and getattr(data, "users", 1) == 0:
            if isinstance(data, bpy.types.Mesh):
                bpy.data.meshes.remove(data)
            elif isinstance(data, bpy.types.Curve):
                bpy.data.curves.remove(data)


# ------------------------------------------------------------------ primitives

def bm_sphere(r, sx=1.0, sy=1.0, sz=1.0, segs=16, rings=10):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=r)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    return bm


def bm_cone(r1, r2, h, segs=16):
    """Cylinder/cone standing on z=0."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r1, radius2=r2, depth=h)
    bmesh.ops.translate(bm, vec=(0, 0, h * 0.5), verts=bm.verts)
    return bm


def bm_box(sx, sy, sz, bevel=0.0, segs=2):
    """Box standing on z=0, centred in x and y."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(0, 0, sz * 0.5), verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges) + list(bm.verts), offset=bevel, segments=segs,
                        affect="EDGES", profile=0.5, clamp_overlap=True)
    return bm


def bm_rock(r, rng, squash=0.7):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
    for v in bm.verts:
        v.co *= rng.uniform(0.8, 1.15)
        v.co.z *= squash
    return bm


def bm_torus(R, r, arc=2 * math.pi, segs=28, rsegs=8):
    """Ring in the XZ plane (facing -Y). arc < 2*pi makes an arch starting at +X."""
    bm = bmesh.new()
    closed = arc >= 2 * math.pi - 1e-4
    n = segs if closed else segs + 1
    rings = []
    for i in range(n):
        a = arc * i / segs
        ring = []
        for j in range(rsegs):
            b = 2 * math.pi * j / rsegs
            rr = R + r * math.cos(b)
            ring.append(bm.verts.new((rr * math.cos(a), r * math.sin(b), rr * math.sin(a))))
        rings.append(ring)
    for i in range(n if closed else n - 1):
        r0, r1 = rings[i], rings[(i + 1) % n]
        for j in range(rsegs):
            j2 = (j + 1) % rsegs
            bm.faces.new((r0[j], r1[j], r1[j2], r0[j2]))
    if not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def bm_prism(pts, depth):
    """Extrudes a 2D outline given in (x, z) along Y, centred on y=0."""
    bm = bmesh.new()
    front = [bm.verts.new((x, -depth * 0.5, z)) for x, z in pts]
    back = [bm.verts.new((x, depth * 0.5, z)) for x, z in pts]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(pts)
    for i in range(n):
        i2 = (i + 1) % n
        bm.faces.new((front[i], back[i], back[i2], front[i2]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def arch_pts(w, h, segs=12):
    """Door/window outline: a rectangle with a round top, standing on z=0."""
    r = w * 0.5
    pts = [(-r, 0.0), (r, 0.0)]
    for i in range(segs + 1):
        a = math.pi * i / segs
        pts.append((r * math.cos(a), h - r + r * math.sin(a)))
    return pts


def part(name, bm, color, parent, loc, rot=(0, 0, 0), scale=1.0, glow=0.0, smooth=True, outline=0.02, lines=None):
    ob = mesh_object(name, bm, [toon(color, glow, lines)], smooth=smooth, outline=outline, parent=parent)
    ob.location = loc
    ob.rotation_euler = rot
    ob.scale = scale if isinstance(scale, tuple) else (scale, scale, scale)
    return ob


def text(body, size, color, parent, loc, extrude=0.02):
    cu = bpy.data.curves.new("Txt", "FONT")
    cu.body = body
    cu.size = size
    cu.extrude = extrude
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.materials.append(toon(color))
    ob = bpy.data.objects.new("Txt", cu)
    scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = loc
    ob.rotation_euler = (math.pi / 2, 0, 0)
    return ob


# ------------------------------------------------------------------ shared pieces

def arch_door(parent, loc, w, h, color, frame="#d9c9a8", knob="#ffd36b", rot=0.0, studs=False, leaf_only=False):
    """A wooden arched door in a stone frame, facing -Y."""
    d = empty("Door", parent, loc, (0, 0, rot))
    leaf = part("Leaf", bm_prism(arch_pts(w, h), 0.08), color, d, (0, 0, 0), smooth=False,
                lines=("X", 0.2, _darker(color)))
    part("Knob", bm_sphere(0.045), knob, d, (w * 0.3, -0.07, h * 0.42), outline=0.012)
    if studs:
        for zz in (0.25, 0.6, 0.95):
            for xx in (-w * 0.3, w * 0.3):
                part("Stud", bm_sphere(0.035), "#3a3346", d, (xx, -0.05, h * zz), outline=0.0)
    if leaf_only:
        return d, leaf
    r = w * 0.5 + 0.07
    part("FrameTop", bm_torus(r, 0.075, math.pi, 18, 6), frame, d, (0, 0.0, h - w * 0.5), smooth=False)
    for sx in (-1, 1):
        part("FrameSide", bm_box(0.15, 0.17, h - w * 0.5), frame, d, (sx * r, 0, 0), smooth=False)
    part("Step", bm_box(w + 0.4, 0.3, 0.06, 0.02), frame, d, (0, -0.1, -0.06), smooth=False)
    return d, leaf


def _darker(hexstr, f=0.72):
    h = hexstr.lstrip("#")
    c = [int(int(h[i:i + 2], 16) * f) for i in (0, 2, 4)]
    return "#%02x%02x%02x" % tuple(c)


def glow_window(parent, loc, w, h, frame="#8a5a3b", light="#ffd36b", round_win=False, bars=True):
    win = empty("Window", parent, loc)
    if round_win:
        part("Glass", bm_cone(w * 0.5, w * 0.5, 0.05, 20), light, win, (0, 0.0, 0), rot=(math.pi / 2, 0, 0),
             glow=1.1, outline=0.0)
        part("Rim", bm_torus(w * 0.5, 0.06, 2 * math.pi, 24, 6), frame, win, (0, -0.03, 0))
        if bars:
            part("BarH", bm_box(w, 0.04, 0.05), frame, win, (0, -0.04, -0.025), outline=0.0)
            part("BarV", bm_box(0.05, 0.04, w), frame, win, (0, -0.04, -w * 0.5), outline=0.0)
        return win
    part("Glass", bm_prism(arch_pts(w, h), 0.05), light, win, (0, 0, 0), glow=1.1, outline=0.0, smooth=False)
    r = w * 0.5 + 0.04
    part("RimTop", bm_torus(r, 0.05, math.pi, 16, 6), frame, win, (0, -0.02, h - w * 0.5), smooth=False)
    for sx in (-1, 1):
        part("RimSide", bm_box(0.09, 0.09, h - w * 0.5), frame, win, (sx * r, -0.02, 0), smooth=False)
    part("Sill", bm_box(w + 0.22, 0.16, 0.06), frame, win, (0, -0.06, -0.05), smooth=False)
    if bars:
        part("BarV", bm_box(0.04, 0.04, h), frame, win, (0, -0.04, 0), outline=0.0)
        part("BarH", bm_box(w, 0.04, 0.04), frame, win, (0, -0.04, h * 0.45), outline=0.0)
    return win


def lantern(parent, loc, light="#ffd36b", pole=True, metal="#3a3346"):
    l = empty("Lantern", parent, loc)
    if pole:
        part("Pole", bm_cone(0.035, 0.035, 0.9, 8), metal, l, (0, 0, 0))
        part("Arm", bm_box(0.22, 0.04, 0.04), metal, l, (0.09, 0, 0.9))
        l2 = empty("Lamp", l, (0.18, 0, 0.62))
    else:
        l2 = l
    part("Glass", bm_box(0.14, 0.14, 0.2), light, l2, (0, 0, 0.0), glow=1.2, smooth=False, outline=0.0)
    part("Cap", bm_cone(0.13, 0.02, 0.1, 4), metal, l2, (0, 0, 0.2), rot=(0, 0, math.pi / 4), smooth=False)
    part("Base", bm_box(0.17, 0.17, 0.03), metal, l2, (0, 0, -0.02), smooth=False)
    return l


def flower_patch(parent, loc, rng, colors, n=6, spread=0.35, stem=False):
    for i in range(n):
        p = (loc[0] + rng.uniform(-spread, spread), loc[1] + rng.uniform(-spread, spread), loc[2])
        col = rng.choice(colors)
        f = empty("Flower", parent, p)
        if stem:
            part("Stem", bm_cone(0.012, 0.012, 0.16, 5), "#4f9e3f", f, (0, 0, 0), outline=0.0)
        z = 0.16 if stem else 0.04
        for k in range(5):
            a = k * 2 * math.pi / 5
            part("Petal", bm_sphere(0.04, 1, 1, 0.5, 8, 6), col, f, (math.cos(a) * 0.045, math.sin(a) * 0.045, z),
                 outline=0.008)
        part("Heart", bm_sphere(0.028, 1, 1, 0.6, 8, 6), "#ffcf3f", f, (0, 0, z + 0.01), outline=0.0)


def tree(parent, loc, rng, s=1.0, greens=("#5cbf4a", "#6fd15a", "#4fae48")):
    t = empty("Tree", parent, loc)
    part("Trunk", bm_cone(0.1 * s, 0.07 * s, 0.6 * s, 8), "#8a5a3b", t, (0, 0, 0))
    g = rng.choice(greens)
    part("Canopy", bm_sphere(0.45 * s, 1, 1, 0.9), g, t, (0, 0, 0.85 * s))
    part("Canopy2", bm_sphere(0.3 * s), g, t, (0.28 * s, -0.08 * s, 0.65 * s))
    part("Canopy3", bm_sphere(0.28 * s), g, t, (-0.26 * s, -0.04 * s, 0.7 * s))


def pine(parent, loc, s=1.0, snow=True):
    p = empty("Pine", parent, loc)
    part("PineTrunk", bm_cone(0.07 * s, 0.07 * s, 0.25 * s, 6), "#7a5038", p, (0, 0, 0))
    for r, z in [(0.5, 0.2), (0.4, 0.6), (0.3, 0.98), (0.2, 1.3)]:
        part("PineLayer", bm_cone(r * s, 0.0, 0.5 * s, 12), "#2f7a5e", p, (0, 0, z * s), smooth=False)
        if snow:
            part("PineSnow", bm_cone(r * 0.6 * s, 0.0, 0.26 * s, 12), "#ffffff", p, (0, 0, (z + 0.25) * s), outline=0.0)


def puffs(parent, start, color, n=4, grow=0.08, drift=(0.15, 0.0, 0.32)):
    for i in range(n):
        r = 0.14 + grow * i
        part("Puff", bm_sphere(r), color, parent,
             (start[0] + drift[0] * i + (0.06 if i % 2 else -0.04), start[1] + drift[1] * i, start[2] + drift[2] * i * 1.1))


def fx(parent, kind, loc, color="#ffffff"):
    """Marks a spot the game animates (smoke, butterflies, sparkles...). Not rendered."""
    e = empty("FX_" + kind, parent, loc)
    e["color"] = color
    return e


def _hex(c):
    out = []
    for x in c[:3]:
        x = x * 12.92 if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055
        out.append(int(round(max(0.0, min(1.0, x)) * 255)))
    return "#%02x%02x%02x" % tuple(out)


def collect_fx(root, v):
    """Effect points in sprite pixels: lit windows, lava, water ripples and FX_ markers."""
    out = []
    for ob in root.children_recursive:
        name = ob.name
        if "_ink" in name:
            continue
        if name.startswith("FX_"):
            p = ob.matrix_world.translation
            out.append({"kind": name[3:].split(".")[0], "p": v.px(p), "r": 0, "color": ob.get("color", "#ffffff")})
            continue
        if ob.type != "MESH":
            continue
        kind = None
        if name.startswith("Glass"):
            kind = "light"
        elif name.startswith(("LavaPool", "ForgeFire", "Fire")):
            kind = "lava"
        elif name.startswith("Bristle"):
            p = ob.matrix_world.translation
            out.append({"kind": "ripple", "p": v.px((p.x, p.y, 0.0)), "r": 26, "color": "#ffffff"})
            continue
        if kind is None:
            continue
        pts = [v.px(ob.matrix_world @ Vector(c)) for c in ob.bound_box]
        xs = [q[0] for q in pts]
        ys = [q[1] for q in pts]
        col = _hex(ob.data.materials[0].diffuse_color) if ob.data.materials else "#ffd36b"
        out.append({"kind": kind, "p": [round((min(xs) + max(xs)) / 2, 1), round((min(ys) + max(ys)) / 2, 1)],
                    "r": round(max(max(xs) - min(xs), max(ys) - min(ys)) / 2, 1), "color": col})
    return out


# ------------------------------------------------------------------ floating island base

def blob(r, rng, n=48):
    wa, wb = rng.uniform(0, 6.28), rng.uniform(0, 6.28)
    pts = []
    for k in range(n):
        t = 2 * math.pi * k / n
        rr = r * (1 + 0.05 * math.sin(3 * t + wa) + 0.03 * math.sin(5 * t + wb))
        pts.append((math.cos(t) * rr * 1.05, math.sin(t) * rr * 0.8))
    return pts


def island(parent, r, thick, rng, top, rim, page_a, page_b, under, glow_rim=0.0, top_glow=0.0, top_lines=None):
    outline = blob(r, rng)
    n = len(outline)
    bm = bmesh.new()
    center = bm.verts.new((0, 0, 0.02))
    inner = [bm.verts.new((x * 0.86, y * 0.86, 0.02)) for x, y in outline]
    rimv = [bm.verts.new((x, y, 0.0)) for x, y in outline]
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((center, inner[k], inner[k2])).material_index = 0
        bm.faces.new((inner[k], rimv[k], rimv[k2], inner[k2])).material_index = 1
    prev = rimv
    for i in range(4):
        z = -0.11 * (i + 1)
        sc = 1.0 - 0.01 * (i + 1)
        cur = [bm.verts.new((x * sc * rng.uniform(0.99, 1.01), y * sc * rng.uniform(0.99, 1.01), z)) for x, y in outline]
        for k in range(n):
            k2 = (k + 1) % n
            bm.faces.new((prev[k], prev[k2], cur[k2], cur[k])).material_index = 2 + (i % 2)
        prev = cur
    for frac, sc, jit in [(0.1, 0.97, 0.04), (0.33, 0.85, 0.08), (0.58, 0.64, 0.1), (0.8, 0.4, 0.1), (0.95, 0.17, 0.08)]:
        z = -0.45 - (thick - 0.45) * frac
        cur = [bm.verts.new((x * sc + rng.uniform(-jit, jit), y * sc + rng.uniform(-jit, jit), z + rng.uniform(-0.06, 0.06)))
               for x, y in outline]
        for k in range(n):
            k2 = (k + 1) % n
            bm.faces.new((prev[k], prev[k2], cur[k2], cur[k])).material_index = 4
        prev = cur
    tip = bm.verts.new((0.1, 0.0, -thick * 1.1))
    for k in range(n):
        bm.faces.new((prev[k], prev[(k + 1) % n], tip)).material_index = 4
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mats = [toon(top, top_glow, top_lines), toon(rim, glow_rim), toon(page_a), toon(page_b), toon(under)]
    mesh_object("Ground", bm, mats, smooth=False, outline=0.035, parent=parent)
    return outline


# ------------------------------------------------------------------ houses (world cards)

def house_meadow(root, rng, base=True):
    if base:
        island(root, 3.3, 2.4, rng, "#93d66b", "#6cbf52", "#fff6e2", "#efdcb6", "#9b7a5a")
    h = empty("InkPot", root, (0, 0.4, 0))
    # The ink bottle body.
    part("Body", bm_sphere(1.6, 1.0, 0.9, 0.78, 28, 16), "#2d3a7c", h, (0, 0, 1.15))
    part("Base", bm_cone(1.35, 1.45, 0.35, 28), "#26306a", h, (0, 0, 0.0))
    part("Neck", bm_cone(0.62, 0.55, 0.55, 20), "#26306a", h, (0, 0, 2.1))
    part("Ring", bm_torus(0.62, 0.08, 2 * math.pi, 24, 6), "#e8b84a", h, (0, 0, 2.18), rot=(math.pi / 2, 0, 0))
    part("Lip", bm_cone(0.7, 0.7, 0.16, 20), "#e8b84a", h, (0, 0, 2.62))
    # Grassy roof with daisies.
    part("Moss", bm_sphere(1.55, 1.0, 0.9, 0.36, 28, 12), "#7cc95a", h, (0, 0, 1.9))
    for k in range(16):
        a = k * 2 * math.pi / 16 + rng.uniform(-0.1, 0.1)
        part("MossLump", bm_sphere(rng.uniform(0.22, 0.32)), rng.choice(["#6fbf4f", "#86d163"]), h,
             (math.cos(a) * 1.4, math.sin(a) * 1.25, 1.75 + rng.uniform(-0.05, 0.08)))
    flower_patch(h, (0.0, -0.5, 2.2), rng, ["#ffffff", "#ffffff", "#ffe36b"], n=7, spread=1.0)
    # Giant golden pen nib as the chimney.
    nib = empty("Nib", h, (0.1, 0.0, 2.75), (0, -0.12, 0))
    part("NibBody", bm_cone(0.3, 0.02, 1.7, 4), "#f2c14e", nib, (0, 0, 0.2), scale=(1.0, 0.3, 1.0), smooth=False)
    part("NibCollar", bm_cone(0.22, 0.24, 0.22, 20), "#c99a2e", nib, (0, 0, 0))
    part("NibHole", bm_sphere(0.07), "#2a2148", nib, (0, -0.13, 0.75), outline=0.0)
    part("NibSlit", bm_box(0.025, 0.05, 0.75), "#2a2148", nib, (0, -0.1, 0.8), outline=0.0)
    part("InkDrop", bm_sphere(0.12, 1, 1, 1.25), "#2d3a7c", h, (0.65, -0.9, 2.62))
    fx(nib, "sparkle", (0, 0, 1.9), "#fff3b0")
    # Front: door, round window, label.
    arch_door(h, (0.35, -1.38, 0.05), 0.72, 1.18, "#9a6436", rot=-0.18)
    glow_window(h, (-0.75, -1.3, 1.05), 0.5, 0.5, frame="#e8b84a", round_win=True)
    plaque = empty("Plaque", h, (0.15, -1.52, 1.5), (0.2, 0, 0))
    part("Board", bm_cone(0.42, 0.42, 0.06, 20), "#fff1d6", plaque, (0, 0, 0), rot=(math.pi / 2, 0, 0), scale=(1.4, 1.0, 1.0))
    text("INK", 0.32, "#2a2148", plaque, (0, -0.05, 0))
    # Garden.
    lantern(root, (1.25, -1.75, 0.02))
    for i in range(6):
        part("Stone", bm_cone(0.16, 0.16, 0.04, 10), "#d8d0c4", root,
             (0.5 + i * 0.05 + rng.uniform(-0.06, 0.06), -1.55 - i * 0.28, 0.0), scale=(1.3, 1.0, 1.0))
    tree(root, (-2.4, 0.8, 0.0), rng, 1.3)
    tree(root, (2.5, 1.0, 0.0), rng, 1.0)
    for x in (-2.7, -2.3, -1.9):
        part("Post", bm_box(0.09, 0.09, 0.5, 0.01), "#a77b52", root, (x, -1.3, 0.0))
    part("Rail", bm_box(0.95, 0.06, 0.06), "#a77b52", root, (-2.3, -1.3, 0.35))
    part("Rail2", bm_box(0.95, 0.06, 0.06), "#a77b52", root, (-2.3, -1.3, 0.15))
    flower_patch(root, (-1.4, -1.6, 0.02), rng, ["#ffffff", "#ff8fb1", "#b79cff", "#ffe36b"], n=9, spread=0.5, stem=True)
    flower_patch(root, (2.0, -1.0, 0.02), rng, ["#ffffff", "#ff8fb1", "#ffe36b"], n=7, spread=0.45, stem=True)
    fx(root, "butterfly", (-1.4, -1.6, 0.5), "#ff8fb1")
    fx(root, "butterfly", (2.0, -1.0, 0.6), "#ffd84a")
    for p in [(-2.0, -0.3), (2.2, -0.2), (-1.0, 1.5)]:
        part("Bush", bm_sphere(0.3, 1, 1, 0.8), "#58b84a", root, (p[0], p[1], 0.1))
    part("Rock", bm_rock(0.25, rng), "#c9c2b6", root, (1.7, -1.9, 0.05), smooth=False)


def crayon(parent, loc, color, h, r=0.32):
    c = empty("Crayon", parent, loc)
    part("CrayonBody", bm_cone(r, r, h, 18), color, c, (0, 0, 0))
    part("CrayonWrap", bm_cone(r * 1.04, r * 1.04, h * 0.45, 18), _darker(color, 0.85), c, (0, 0, h * 0.25))
    for zz in (h * 0.3, h * 0.62):
        part("CrayonStripe", bm_cone(r * 1.06, r * 1.06, 0.05, 18), "#2a2148", c, (0, 0, zz), outline=0.0)
    part("CrayonTip", bm_cone(r, r * 0.22, r * 1.5, 18), color, c, (0, 0, h))
    return c


def house_desert(root, rng):
    island(root, 3.4, 2.4, rng, "#f7cd72", "#eba552", "#fff0d2", "#ecd09c", "#c27c4e")
    h = empty("Adobe", root, (0, 0.5, 0))
    sand = "#f2c99a"
    part("Block1", bm_box(3.3, 2.2, 1.4, 0.18, 3), sand, h, (0, 0, 0))
    part("Block2", bm_box(2.1, 1.7, 1.0, 0.16, 3), sand, h, (-0.25, 0.15, 1.35))
    part("Block3", bm_box(1.1, 1.1, 0.75, 0.14, 3), sand, h, (-0.4, 0.3, 2.3))
    for x, z in [(-1.5, 1.4), (-0.2, 1.4), (1.2, 1.4), (-1.1, 2.33), (0.6, 2.33)]:
        part("Crenel", bm_box(0.3, 0.3, 0.22, 0.05), sand, h, (x, -0.85 if z < 2 else -0.6, z - 0.05))
    crayon(h, (-1.5, 0.3, 1.2), "#e8473f", 2.4)
    fx(h, "sparkle", (-1.5, 0.3, 4.05), "#fff3b0")
    fx(h, "sparkle", (1.25, 0.45, 3.3), "#fff3b0")
    fx(root, "butterfly", (-1.2, -1.2, 0.5), "#ffcf3f")
    crayon(h, (-0.4, 0.4, 2.9), "#f5c63a", 1.0, 0.28)
    crayon(h, (1.25, 0.45, 1.2), "#3a7bf0", 1.7, 0.28)
    crayon(h, (-2.0, -0.1, 0.0), "#9b6cf0", 1.6, 0.26)
    crayon(h, (2.0, -0.2, 0.0), "#ff8a2a", 1.15, 0.24)
    arch_door(h, (0.35, -1.1, 0.02), 0.75, 1.15, "#d9534f", frame="#e0a86e")
    glow_window(h, (-0.9, -1.1, 0.45), 0.42, 0.6, frame="#b0703e")
    glow_window(h, (-0.6, -0.72, 1.7), 0.38, 0.5, frame="#b0703e")
    glow_window(h, (0.45, -0.72, 1.7), 0.38, 0.5, frame="#b0703e")
    # Rainbow painted on the wall.
    for i, col in enumerate(["#e8473f", "#f5c63a", "#4fb36b", "#3a7bf0"]):
        part("Rainbow", bm_torus(0.42 - i * 0.08, 0.04, math.pi, 18, 5), col, h, (1.1, -1.12, 0.55), outline=0.0)
    # Awning.
    aw = empty("Awning", h, (-0.9, -1.25, 1.2), (0.45, 0, 0))
    for i in range(5):
        part("Stripe", bm_box(0.15, 0.6, 0.04), "#e8473f" if i % 2 == 0 else "#fff1dc", aw, (-0.3 + i * 0.15, 0, 0),
             outline=0.0)
    part("AwningEdge", bm_box(0.8, 0.62, 0.035), "#e8473f", aw, (0, 0, -0.02))
    # Steps up the side.
    for i in range(4):
        part("Step", bm_box(0.5, 0.35, 0.2 + i * 0.25, 0.04), "#e8bd8a", h, (1.95, -0.6 + i * 0.35, 0.0))
    lantern(h, (0.95, -1.18, 0.75), pole=False, metal="#6b3f2a")
    for p, s in [((-2.4, -0.9), 1.1), ((2.6, 0.4), 0.9), ((-2.6, 0.9), 0.8)]:
        cac = empty("Cactus", root, (p[0], p[1], 0))
        g = "#4fb36b"
        part("CacBody", bm_cone(0.17 * s, 0.17 * s, 0.9 * s, 12), g, cac, (0, 0, 0), lines=("Z", 0.2, "#3f9a58"))
        part("CacTop", bm_sphere(0.17 * s), g, cac, (0, 0, 0.9 * s))
        part("CacArm", bm_cone(0.1 * s, 0.1 * s, 0.35 * s, 10), g, cac, (0.25 * s, 0, 0.4 * s))
        part("CacArmTop", bm_sphere(0.1 * s), g, cac, (0.25 * s, 0, 0.75 * s))
        part("CacJoin", bm_cone(0.09 * s, 0.09 * s, 0.25 * s, 10), g, cac, (0.12 * s, 0, 0.45 * s), rot=(0, math.pi / 2, 0))
        part("CacFlower", bm_sphere(0.08 * s), "#ff8fb1", cac, (0, 0, 1.05 * s), outline=0.01)
    for p in [(1.6, -1.6), (-1.5, -1.8), (2.4, -0.9)]:
        part("Rock", bm_rock(rng.uniform(0.18, 0.3), rng), rng.choice(["#d98a55", "#e6a06a"]), root, (p[0], p[1], 0.05),
             smooth=False)
    pot = empty("Pot", root, (-0.6, -1.5, 0))
    part("PotBody", bm_cone(0.16, 0.22, 0.3, 14), "#c9653a", pot, (0, 0, 0))
    part("PotPlant", bm_sphere(0.18, 1, 1, 1.2), "#4fb36b", pot, (0, 0, 0.42))


def house_frost(root, rng):
    island(root, 3.3, 2.4, rng, "#f6fbff", "#cfe6f8", "#eef5ff", "#c9dbf3", "#8aa6c9")
    h = empty("Cabin", root, (0, 0.45, 0))
    wood = "#8a5a3b"
    tri = [(-1.6, 0.0), (1.6, 0.0), (1.6, 0.6), (0.0, 3.0), (-1.6, 0.6)]
    part("Walls", bm_prism(tri, 2.4), wood, h, (0, 0, 0), smooth=False, lines=("Z", 0.25, "#6e4529"))
    ln = math.hypot(2.0, 2.6) + 0.3
    for sx in (-1, 1):
        roof = empty("RoofSide", h, (0, 0, 3.12), (0, -sx * math.atan2(2.0, 2.6), 0))
        part("Roof", bm_box(0.22, 2.9, ln, 0.04), "#4a5d8a", roof, (sx * 0.11, 0, -ln), smooth=False, lines=("Z", 0.3, "#3a4a72"))
        part("Snow", bm_box(0.3, 3.0, ln + 0.1, 0.12, 3), "#ffffff", roof, (sx * 0.32, 0, -ln - 0.05))
        for i in range(7):
            part("Icicle", bm_cone(0.05, 0.0, rng.uniform(0.18, 0.35), 6), "#bfefff", h,
                 (sx * 2.2, -1.35 + i * 0.45, 0.32), rot=(math.pi, 0, 0), glow=0.2, outline=0.01)
    # Timber frame and windows on the gable.
    for x in (-1.0, 1.0):
        part("Beam", bm_box(0.12, 0.08, 1.3), "#5a3a26", h, (x, -1.24, 0.0), outline=0.01)
    part("BeamH", bm_box(2.6, 0.08, 0.12), "#5a3a26", h, (0, -1.24, 1.3), outline=0.01)
    glow_window(h, (0.0, -1.22, 1.55), 0.55, 0.8, frame="#5a3a26")
    glow_window(h, (-1.3, -1.22, 0.35), 0.38, 0.55, frame="#5a3a26")
    glow_window(h, (1.3, -1.22, 0.35), 0.38, 0.55, frame="#5a3a26")
    arch_door(h, (0.0, -1.25, 0.02), 0.7, 1.1, "#3f6db3", frame="#cfd8e8")
    part("Flake", bm_torus(0.12, 0.025, 2 * math.pi, 12, 5), "#ffffff", h, (0, -1.32, 0.68), outline=0.0)
    # Chimney and smoke.
    part("Chimney", bm_box(0.42, 0.42, 1.2, 0.04), "#9aa3b5", h, (0.75, 0.6, 2.1), lines=("Z", 0.2, "#7c8598"))
    part("ChimneySnow", bm_box(0.5, 0.5, 0.12, 0.05), "#ffffff", h, (0.75, 0.6, 3.28))
    fx(h, "smoke", (0.78, 0.6, 3.45), "#ffffff")
    pine(root, (-2.5, 0.6, 0), 1.5)
    pine(root, (2.5, 0.9, 0), 1.25)
    pine(root, (-2.0, -1.3, 0), 0.8)
    pine(root, (2.4, -0.8, 0), 0.9)
    for p in [(-1.0, -1.8), (1.4, -1.7), (0.4, 1.9)]:
        part("SnowMound", bm_sphere(rng.uniform(0.3, 0.45), 1, 1, 0.45), "#ffffff", root, (p[0], p[1], 0.0))
    lantern(root, (-0.9, -1.75, 0.02))
    sm = empty("Snowman", root, (1.55, -1.45, 0), (0, 0, -0.3))
    part("SnowBase", bm_sphere(0.28), "#ffffff", sm, (0, 0, 0.24))
    part("SnowHead", bm_sphere(0.19), "#ffffff", sm, (0, 0, 0.62))
    part("Carrot", bm_cone(0.04, 0.0, 0.2, 8), "#ff8a2a", sm, (0, -0.15, 0.62), rot=(math.pi / 2, 0, 0))
    part("Scarf", bm_torus(0.17, 0.05, 2 * math.pi, 16, 6), "#ff5a4f", sm, (0, 0, 0.47), rot=(math.pi / 2, 0, 0))
    for p in [(-2.6, -0.4), (0.0, -1.9)]:
        c = empty("Crystal", root, (p[0], p[1], 0))
        for i in range(3):
            part("Ice", bm_cone(0.09, 0.0, rng.uniform(0.3, 0.5), 5), "#8fe3ff", c,
                 (rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), 0), rot=(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0),
                 glow=0.25, smooth=False)


def brush(parent, loc, handle, tip, length):
    b = empty("Brush", parent, loc)
    part("Bristle", bm_cone(0.04, 0.15, 0.32, 12), tip, b, (0, 0, -0.05))
    part("Ferrule", bm_cone(0.13, 0.13, 0.22, 14), "#c9ced8", b, (0, 0, 0.27))
    part("Handle", bm_cone(0.11, 0.09, length, 14), handle, b, (0, 0, 0.49))
    return b


def house_lagoon(root, rng):
    island(root, 3.4, 2.3, rng, "#62d0e6", "#ffe2a0", "#fff8e6", "#f2dfb8", "#7a8f6a", top_glow=0.12,
           top_lines=("Y", 0.45, "#8ee6f5"))
    h = empty("ShellHouse", root, (0, 0.35, 0))
    colors = [("#ff8fb1", "#ffd84a"), ("#5fd3c6", "#3a7bf0"), ("#b79cff", "#ff5a8a"), ("#ffd84a", "#3fbf5f")]
    k = 0
    for x in (-1.25, 0.0, 1.25):
        for y in (-0.8, 0.8):
            hc, tc = colors[k % 4]
            brush(h, (x, y, 0.0), hc, tc, 0.72)
            k += 1
    part("Deck", bm_box(3.2, 2.3, 0.16, 0.03), "#d9a86a", h, (0, 0, 1.2), lines=("X", 0.32, "#b8854b"))
    for x in (-1.5, -0.75, 0.75, 1.5):
        part("RailPost", bm_cone(0.035, 0.035, 0.4, 8), "#b8854b", h, (x, -1.1, 1.36))
    part("RailTop", bm_box(3.1, 0.06, 0.06), "#b8854b", h, (0, -1.1, 1.74))
    # Round cottage with a spiral shell roof.
    part("Walls", bm_cone(1.0, 1.0, 1.25, 24), "#fff1dc", h, (0, 0.15, 1.36), lines=("Z", 0.32, "#f0dcc0"))
    shell = empty("Shell", h, (0, 0.15, 2.55))
    rad = [1.35, 1.15, 0.95, 0.76, 0.58, 0.42, 0.28]
    for i, r in enumerate(rad):
        col = "#ffc2d6" if i % 2 == 0 else "#ffd9e6"
        part("Whorl", bm_torus(r, 0.24 - i * 0.022, 2 * math.pi, 28, 10), col, shell,
             (0.08 * i, 0.04 * i, 0.27 * i), rot=(math.pi / 2, 0, 0), glow=0.05)
    part("ShellTip", bm_cone(0.22, 0.0, 0.5, 14), "#ffc2d6", shell, (0.6, 0.3, 1.8))
    fx(shell, "sparkle", (0.6, 0.3, 2.35), "#ffffff")
    part("ShellFill", bm_cone(1.3, 0.2, 1.8, 24), "#ffb3c9", shell, (0.2, 0.1, 0.0), outline=0.0)
    arch_door(h, (0.15, -0.86, 1.32), 0.62, 0.95, "#2bb3a3", frame="#f0dcc0", rot=0.05)
    w1 = glow_window(h, (-0.62, -0.68, 1.75), 0.34, 0.5, frame="#2bb3a3")
    w1.rotation_euler = (0, 0, 0.6)
    w2 = glow_window(h, (0.8, -0.55, 1.75), 0.3, 0.45, frame="#2bb3a3")
    w2.rotation_euler = (0, 0, -0.75)
    # Flower box and flag.
    part("FlowerBox", bm_box(0.6, 0.18, 0.15, 0.02), "#b8854b", h, (-0.95, -1.15, 1.36))
    flower_patch(h, (-0.95, -1.15, 1.5), rng, ["#ff5a8a", "#ff8fb1", "#ffffff"], n=6, spread=0.22)
    flag = empty("Flag", h, (1.4, 0.6, 1.36))
    part("FlagPole", bm_cone(0.03, 0.03, 1.7, 8), "#b8854b", flag, (0, 0, 0))
    part("FlagCloth", bm_box(0.6, 0.03, 0.38), "#ff8fb1", flag, (0.32, 0, 1.28), rot=(0, 0.08, 0))
    part("FlagSpot", bm_sphere(0.09, 1, 0.3, 1), "#5fd3c6", flag, (0.35, -0.03, 1.47), outline=0.0)
    lantern(h, (-0.45, -0.9, 2.15), pole=False, metal="#b8854b")
    for i in range(6):
        a = rng.uniform(0, 2 * math.pi)
        rr = rng.uniform(2.0, 2.8)
        p = (math.cos(a) * rr, math.sin(a) * rr * 0.7 - 0.2, 0.025)
        part("LilyPad", bm_cone(0.25, 0.25, 0.02, 14), "#3fbf5f", root, p, outline=0.012)
        if i % 2 == 0:
            for j in range(5):
                b = j * 2 * math.pi / 5
                part("Lotus", bm_sphere(0.07, 1, 0.6, 1.2, 8, 6), "#ffb3d1", root,
                     (p[0] + math.cos(b) * 0.06, p[1] + math.sin(b) * 0.06, 0.1), rot=(math.sin(b) * 0.5, math.cos(b) * 0.5, 0),
                     outline=0.008)
    for p in [(-2.5, 1.0), (2.6, 0.6)]:
        palm = empty("Palm", root, (p[0], p[1], 0))
        part("Sand", bm_sphere(0.6, 1, 0.8, 0.25), "#ffe2a0", palm, (0, 0, 0))
        top = Vector((0, 0, 0.1))
        for i in range(6):
            part("PalmTrunk", bm_cone(0.1, 0.09, 0.26, 10), "#b07a4a", palm, tuple(top))
            top += Vector((0.05 * (1 if p[0] < 0 else -1), 0, 0.25))
        for kk in range(7):
            a = kk * 2 * math.pi / 7
            leaf = part("Leaf", bm_sphere(0.5, 1.0, 0.3, 0.07), "#3fbf5f", palm, (0, 0, 0), rot=(0, 0.35, a), smooth=False)
            leaf.location = top + Vector((math.cos(a) * 0.38, math.sin(a) * 0.38, -0.05))


def house_ember(root, rng):
    island(root, 3.4, 2.5, rng, "#5f4c63", "#ff8a3d", "#7b6676", "#594656", "#3b2c3c", glow_rim=0.4)
    stone = "#5b5060"
    h = empty("Forge", root, (0, 0.45, 0))
    part("Hall", bm_box(3.2, 2.2, 1.6, 0.1), stone, h, (0, 0, 0), lines=("Z", 0.32, "#463c4c"))
    part("Upper", bm_box(2.0, 1.6, 0.9, 0.08), stone, h, (-0.3, 0.2, 1.6), lines=("Z", 0.3, "#463c4c"))
    for x in (-1.4, -0.85, -0.3, 0.25, 0.8, 1.35):
        part("Crenel", bm_box(0.32, 0.3, 0.3, 0.04), stone, h, (x, -0.95, 1.6))
    roof_pts = [(-1.2, 0.0), (0.6, 0.0), (-0.3, 0.9)]
    part("Roof", bm_prism(roof_pts, 1.8), "#3a3040", h, (0, 0.2, 2.5), smooth=False, lines=("Z", 0.18, "#2a2230"))
    part("Chimney", bm_box(0.6, 0.6, 2.0, 0.05), "#4b4250", h, (1.0, 0.5, 1.6), lines=("Z", 0.25, "#3a3346"))
    part("ChimneyTop", bm_box(0.75, 0.75, 0.16, 0.04), "#3a3346", h, (1.0, 0.5, 3.6))
    part("Fire", bm_cone(0.25, 0.08, 0.35, 10), "#ffb03a", h, (1.0, 0.5, 3.72), glow=1.0, outline=0.0)
    part("Fire2", bm_cone(0.14, 0.0, 0.5, 8), "#ff6a2a", h, (1.05, 0.48, 3.75), glow=1.0, outline=0.0)
    fx(h, "smoke", (1.0, 0.5, 4.1), "#5a4a5e")
    fx(h, "embers", (1.0, 0.5, 3.9), "#ffb03a")
    # Glowing forge mouth, windows and door.
    part("ForgeFire", bm_prism(arch_pts(1.0, 0.8), 0.06), "#ff8a2a", h, (-0.75, -1.12, 0.05), glow=1.2, outline=0.0,
         smooth=False)
    part("ForgeArch", bm_torus(0.58, 0.1, math.pi, 18, 6), "#3a3346", h, (-0.75, -1.14, 0.35), smooth=False)
    for sx in (-1, 1):
        part("ForgeSide", bm_box(0.2, 0.22, 0.35), "#3a3346", h, (-0.75 + sx * 0.58, -1.14, 0.0), smooth=False)
    arch_door(h, (0.75, -1.15, 0.02), 0.68, 1.1, "#8a4a2e", frame="#3a3346", knob="#ff9a3a", studs=True)
    glow_window(h, (-0.85, -0.65, 1.75), 0.36, 0.5, frame="#3a3346", light="#ffa84a")
    glow_window(h, (0.2, -0.65, 1.75), 0.36, 0.5, frame="#3a3346", light="#ffa84a")
    glow_window(h, (1.45, -1.13, 0.6), 0.28, 0.42, frame="#3a3346", light="#ffa84a")
    ban = empty("Banner", h, (-1.5, -1.16, 0.6))
    part("Cloth", bm_box(0.42, 0.04, 0.8), "#c23a2e", ban, (0, 0, 0))
    part("ClothTip", bm_cone(0.21, 0.0, 0.2, 3), "#c23a2e", ban, (0, 0, 0.0), rot=(math.pi, 0, math.pi / 2), scale=(1, 0.2, 1))
    part("Emblem", bm_cone(0.13, 0.13, 0.03, 16), "#ffc93c", ban, (0, -0.03, 0.45), rot=(math.pi / 2, 0, 0), outline=0.0)
    # Anvil, lava, crystals.
    anv = empty("Anvil", root, (1.9, -1.4, 0))
    part("AnvilBase", bm_box(0.3, 0.25, 0.3), "#2e2834", anv, (0, 0, 0))
    part("AnvilTop", bm_box(0.6, 0.28, 0.16, 0.02), "#3a3346", anv, (0, 0, 0.3))
    part("AnvilHorn", bm_cone(0.1, 0.0, 0.3, 8), "#3a3346", anv, (0.3, 0, 0.38), rot=(0, math.pi / 2, 0))
    for p in [(-1.3, -1.7), (0.4, -1.9), (2.3, 0.0)]:
        part("LavaPool", bm_cone(rng.uniform(0.22, 0.35), 0.3, 0.025, 16), "#ff8a2a", root, (p[0], p[1], 0.0), glow=1.0,
             outline=0.012, scale=(1.4, 1.0, 1.0))
    for p in [(-2.5, -0.6), (2.6, -1.0), (-2.2, 1.0)]:
        c = empty("EmberCrystal", root, (p[0], p[1], 0))
        for i in range(3):
            part("Ruby", bm_cone(0.1, 0.0, rng.uniform(0.35, 0.6), 5), "#ff7a3d", c,
                 (rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), 0), rot=(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0),
                 glow=0.6, smooth=False)
    for p in [(-1.9, -1.3), (1.2, -1.8)]:
        flower_patch(root, (p[0], p[1], 0.02), rng, ["#ff5a2a", "#ff8a2a", "#ffcf3f"], n=6, spread=0.3, stem=True)
    for p in [(2.2, 1.2), (-2.8, 0.2)]:
        part("Spike", bm_cone(0.2, 0.0, 0.9, 6), "#3e3040", root, (p[0], p[1], 0), smooth=False)


def house_candy(root, rng):
    """A gingerbread cottage with frosting snow, gumdrops and a candy-cane chimney."""
    island(root, 3.3, 2.3, rng, "#ffd1ea", "#ff8fc4", "#fff4fb", "#f7d6ea", "#8a5a3e", top_lines=("Y", 0.4, "#ffe3f2"))
    h = empty("Gingerbread", root, (0, 0.35, 0))
    part("Walls", bm_box(2.6, 2.0, 1.6, 0.12), "#c98a4a", h, (0, 0, 0), lines=("Z", 0.4, "#b07438"))
    roof_pts = [(-1.65, 0.0), (1.65, 0.0), (0.0, 1.35)]
    part("Roof", bm_prism(roof_pts, 2.3), "#ff8fc4", h, (0, 0, 1.6), smooth=False, lines=("X", 0.3, "#ff6fae"))
    # Dripping frosting along the eaves.
    for i in range(13):
        x = -1.6 + i * 0.27
        part("Icing", bm_sphere(0.13, 1, 1, 1.3), "#fff6ee", h, (x, -1.18, 1.6 - 0.08 * (i % 2)))
    for i in range(7):
        t = i / 6.0
        for sx in (-1, 1):
            part("Gumdrop", bm_sphere(0.13, 1, 1, 1.1), ["#ff5a6a", "#ffd23f", "#5fd0ff", "#7ad94f"][i % 4], h,
                 (sx * 1.6 * (1 - t), -1.05, 1.62 + 1.35 * t))
    # Candy-cane chimney.
    ch = empty("Cane", h, (0.9, 0.3, 2.2))
    for i in range(7):
        part("CaneStripe", bm_cone(0.2, 0.2, 0.18, 14), "#ff4a5a" if i % 2 == 0 else "#ffffff", ch, (0, 0, i * 0.18),
             outline=0.02 if i == 0 else 0.0)
    puffs(ch, (0, 0, 1.4), "#ffd1ea", n=3)
    # Door, windows, a lollipop by the door.
    arch_door(h, (0.0, -1.02, 0.02), 0.7, 1.1, "#ff6fae", frame="#fff6ee", knob="#ffd23f")
    glow_window(h, (-0.85, -1.0, 0.75), 0.45, 0.45, frame="#fff6ee", round_win=True)
    glow_window(h, (0.85, -1.0, 0.75), 0.45, 0.45, frame="#fff6ee", round_win=True)
    for p, col in [((-2.3, -0.9), "#ff5fa8"), ((2.4, -0.6), "#5fd0ff")]:
        lp = empty("Lollipop", root, (p[0], p[1], 0))
        part("Stick", bm_cone(0.05, 0.05, 1.3, 8), "#fff6ee", lp, (0, 0, 0))
        disc = empty("Swirl", lp, (0, 0, 1.55), (math.pi / 2, 0, 0))
        for i, r in enumerate([0.5, 0.38, 0.26, 0.14]):
            part("Ring", bm_cone(r, r, 0.1, 24), [col, "#ffffff", col, "#ffffff"][i], disc, (0, 0, -0.05 - i * 0.006),
                 outline=0.015 if i == 0 else 0.0)
    for p in [(-1.6, -1.6), (1.5, -1.7), (-2.4, 0.8), (2.5, 1.0)]:
        cup = empty("Cupcake", root, (p[0], p[1], 0))
        part("Wrapper", bm_cone(0.22, 0.28, 0.28, 16), rng.choice(["#5fd0ff", "#ffd23f", "#b07cff"]), cup, (0, 0, 0), smooth=False)
        part("Frosting", bm_sphere(0.3, 1, 1, 0.75), "#fff6ee", cup, (0, 0, 0.33))
        part("Cherry", bm_sphere(0.08), "#ff3a4a", cup, (0, 0, 0.62))
    fx(h, "sparkle", (0, -1.2, 3.1), "#ffffff")


def house_haunted(root, rng):
    """A crooked haunted manor with a tower, glowing windows, a graveyard and a big moon."""
    island(root, 3.4, 2.5, rng, "#56705e", "#9a86d0", "#d9d2c0", "#b8ae98", "#3b3448", glow_rim=0.25)
    h = empty("Manor", root, (0, 0.4, 0))
    part("Hall", bm_box(2.6, 2.0, 1.7, 0.06), "#6a5a7a", h, (0, 0, 0), rot=(0, 0.04, 0), lines=("Z", 0.3, "#5a4a6a"))
    part("Roof", bm_prism([(-1.55, 0.0), (1.55, 0.0), (0.1, 1.2)], 2.2), "#3a3048", h, (0, 0, 1.7), rot=(0, -0.05, 0),
         smooth=False, lines=("X", 0.25, "#2a2236"))
    tw = empty("Tower", h, (-1.2, 0.2, 0))
    part("TowerBody", bm_cone(0.55, 0.5, 2.8, 12), "#5e4e70", tw, (0, 0, 0), lines=("Z", 0.3, "#4e3e60"))
    part("TowerRoof", bm_cone(0.75, 0.0, 1.3, 12), "#3a3048", tw, (0, 0, 2.8), rot=(0.08, -0.1, 0), smooth=False)
    glow_window(tw, (0, -0.52, 2.0), 0.3, 0.42, frame="#3a3048", light="#9fffe0")
    arch_door(h, (0.35, -1.02, 0.02), 0.72, 1.15, "#3a2a40", frame="#9a96a8", knob="#9fffe0", studs=True)
    glow_window(h, (-0.45, -1.0, 1.1), 0.36, 0.5, frame="#3a3048", light="#9fffe0")
    glow_window(h, (1.05, -1.0, 1.1), 0.36, 0.5, frame="#3a3048", light="#ffe14d")
    glow_window(h, (0.3, -0.9, 2.2), 0.4, 0.4, frame="#3a3048", light="#ffe14d", round_win=True)
    part("Chimney", bm_box(0.4, 0.4, 1.0, 0.03), "#4a3e58", h, (1.0, 0.4, 2.0), rot=(0, 0.12, 0))
    puffs(h, (1.05, 0.4, 3.15), "#b8c8d0", n=3)
    # Graveyard, pumpkins, dead tree, fence.
    for p in [(-2.3, -1.0), (-1.7, -1.6), (2.1, -1.5), (2.6, -0.6)]:
        g = empty("Tomb", root, (p[0], p[1], 0), (0, rng.uniform(-0.15, 0.15), rng.uniform(-0.3, 0.3)))
        part("Stone", bm_box(0.4, 0.12, 0.45, 0.03), "#9a96a8", g, (0, 0, 0))
        part("StoneTop", bm_cone(0.2, 0.2, 0.12, 16), "#9a96a8", g, (0, 0.06, 0.45), rot=(math.pi / 2, 0, 0))
    for p in [(1.4, -1.8), (-0.8, -1.8), (2.5, 0.6)]:
        pk = empty("Pumpkin", root, (p[0], p[1], 0))
        part("PumpkinBody", bm_sphere(0.28, 1.2, 1.2, 0.85), "#ff8a2a", pk, (0, 0, 0.22))
        part("PumpkinStem", bm_cone(0.04, 0.03, 0.14, 6), "#4a7a2a", pk, (0, 0, 0.45))
        for sx in (-1, 1):
            part("Fire", bm_sphere(0.055), "#ffe14d", pk, (sx * 0.1, -0.3, 0.27), glow=1.2, outline=0.0)
    t = empty("DeadTree", root, (2.5, 1.2, 0))
    part("Trunk", bm_cone(0.22, 0.08, 1.8, 8), "#3a2e40", t, (0, 0, 0), smooth=False)
    for i in range(5):
        a = i * 1.3
        part("Branch", bm_cone(0.07, 0.0, 0.8, 5), "#3a2e40", t, (0, 0, 0.8 + i * 0.2), rot=(math.cos(a), math.sin(a), 0), smooth=False)
    for x in (-2.9, -2.6, -2.3, -2.0):
        part("Picket", bm_cone(0.05, 0.0, 0.55, 4), "#4a3a58", root, (x, 0.6, 0.0), smooth=False)
    part("Moon", bm_sphere(0.5), "#fff6c0", root, (-2.6, 1.6, 3.3), glow=0.8)
    for p in [(-0.5, -1.4, 0.9), (1.8, -1.0, 1.4)]:
        fx(root, "sparkle", p, "#9fffe0")


def house_clock(root, rng):
    """A brass clock tower with a big working clock face, gears and steam pipes."""
    island(root, 3.3, 2.4, rng, "#e8c98f", "#b8862e", "#fff1d6", "#e9d2a8", "#6b5038", top_lines=("X", 0.45, "#dcbb80"))
    h = empty("ClockTower", root, (0, 0.4, 0))
    part("Base", bm_box(2.6, 2.0, 1.3, 0.08), "#c98a5a", h, (0, 0, 0), lines=("Z", 0.32, "#b07848"))
    part("Tower", bm_box(1.5, 1.5, 2.2, 0.06), "#d99a6a", h, (0, 0.1, 1.3), lines=("Z", 0.35, "#c08458"))
    part("Roof", bm_cone(1.25, 0.0, 1.2, 4), "#4f7a8a", h, (0, 0.1, 3.5), rot=(0, 0, math.pi / 4), smooth=False)
    part("Spire", bm_cone(0.06, 0.0, 0.6, 8), "#e8b84a", h, (0, 0.1, 4.65))
    face = empty("Face", h, (0, -0.68, 2.55), (math.pi / 2, 0, 0))
    part("Dial", bm_cone(0.62, 0.62, 0.08, 32), "#fff6e0", face, (0, 0, 0))
    part("DialRim", bm_torus(0.64, 0.07, 2 * math.pi, 32, 8), "#e8b84a", face, (0, 0, -0.02), rot=(math.pi / 2, 0, 0))
    for i in range(12):
        a = i * math.pi / 6
        part("Tick", bm_box(0.04, 0.03, 0.1), "#3a2e2a", h, (math.cos(a) * 0.5, -0.74, 2.55 + math.sin(a) * 0.5),
             rot=(0, -a + math.pi / 2, 0), outline=0.0)
    part("HourHand", bm_box(0.06, 0.03, 0.32), "#2a2230", h, (0.0, -0.76, 2.55), rot=(0, 0.6, 0), outline=0.0)
    part("MinHand", bm_box(0.04, 0.03, 0.46), "#2a2230", h, (0.0, -0.77, 2.55), rot=(0, -1.9, 0), outline=0.0)
    part("Pin", bm_sphere(0.06), "#e8b84a", h, (0, -0.79, 2.55), outline=0.0)
    arch_door(h, (0.0, -1.02, 0.02), 0.72, 1.05, "#6b4a2e", frame="#e8b84a", knob="#e8b84a", studs=True)
    glow_window(h, (-0.9, -1.0, 0.7), 0.4, 0.5, frame="#6b4a2e")
    glow_window(h, (0.9, -1.0, 0.7), 0.4, 0.5, frame="#6b4a2e")
    # Big gears on the side wall.
    for p, r, col in [((1.35, -0.3, 1.0), 0.55, "#d9a441"), ((1.35, 0.45, 1.55), 0.38, "#c0c4cc")]:
        g = empty("Gear", h, p, (0, math.pi / 2, 0))
        part("GearDisc", bm_cone(r, r, 0.1, 24), col, g, (0, 0, 0))
        for i in range(10):
            a = i * math.pi / 5
            part("Tooth", bm_box(0.12, 0.12, 0.1), col, g, (math.cos(a) * r, math.sin(a) * r, 0), rot=(0, 0, a))
        part("GearHub", bm_cone(r * 0.3, r * 0.3, 0.16, 12), "#5a4a3a", g, (0, 0, 0))
    for p in [(-2.2, -0.8), (2.4, -1.2), (-1.4, -1.7)]:
        pp = empty("Pipe", root, (p[0], p[1], 0))
        part("PipeBody", bm_cone(0.14, 0.14, 0.9, 12), "#b8862e", pp, (0, 0, 0))
        part("PipeCap", bm_cone(0.19, 0.19, 0.1, 12), "#8a6a2e", pp, (0, 0, 0.9))
        fx(pp, "smoke", (0, 0, 1.1), "#ffffff")
    for p in [(-2.5, 0.9), (2.6, 0.9)]:
        part("Crate", bm_box(0.5, 0.5, 0.45, 0.03), "#a8703f", root, (p[0], p[1], 0), rot=(0, 0, rng.uniform(0, 1)),
             lines=("X", 0.16, "#8a5a30"))
    lantern(root, (1.3, -1.8, 0.02), metal="#6b4a2e")


def house_storm(root, rng):
    """A lighthouse on a stormy rock, its lamp blazing, a lightning rod and a raincloud above."""
    island(root, 3.3, 2.5, rng, "#7faa98", "#5a6f9a", "#e6ecf5", "#c3cde0", "#4a5068")
    h = empty("Lighthouse", root, (0, 0.4, 0))
    part("Cottage", bm_box(2.2, 1.7, 1.2, 0.08), "#e6ecf5", h, (-0.7, 0.1, 0), lines=("Z", 0.3, "#c9d2e2"))
    part("CottageRoof", bm_prism([(-1.25, 0.0), (1.25, 0.0), (0.0, 0.8)], 1.9), "#c94a3a", h, (-0.7, 0.1, 1.2), smooth=False,
         lines=("X", 0.25, "#a83a2e"))
    lh = empty("Tower", h, (1.0, 0.2, 0))
    for i in range(5):
        r0 = 0.75 - i * 0.07
        part("Band", bm_cone(r0, r0 - 0.07, 0.6, 20), "#ffffff" if i % 2 == 0 else "#c94a3a", lh, (0, 0, i * 0.6),
             outline=0.03 if i == 0 else 0.02)
    part("Gallery", bm_cone(0.6, 0.6, 0.1, 20), "#3a3f58", lh, (0, 0, 3.0))
    part("Lamp", bm_cone(0.36, 0.36, 0.55, 16), "#ffe14d", lh, (0, 0, 3.1), glow=1.3)
    part("Cap", bm_cone(0.5, 0.0, 0.5, 16), "#3a3f58", lh, (0, 0, 3.65))
    part("Rod", bm_cone(0.03, 0.0, 0.8, 6), "#9aa0b8", lh, (0, 0, 4.1))
    fx(lh, "sparkle", (0, -0.4, 3.35), "#fff6a0")
    arch_door(h, (-0.7, -0.77, 0.02), 0.62, 0.95, "#3f6db3", frame="#e6ecf5")
    glow_window(h, (-1.45, -0.77, 0.6), 0.35, 0.4, frame="#3f6db3")
    glow_window(lh, (0, -0.72, 1.6), 0.25, 0.35, frame="#3a3f58", round_win=True)
    # A grumpy raincloud hanging over the island.
    cl = empty("Cloud", root, (-1.6, 1.0, 4.0))
    for i, (x, z, r) in enumerate([(-0.5, 0, 0.45), (0.0, 0.2, 0.6), (0.55, 0.0, 0.45), (0.25, -0.15, 0.4), (-0.25, -0.15, 0.4)]):
        part("Puff", bm_sphere(r), "#7a84a8", cl, (x, 0, z))
    bolt = empty("Bolt", cl, (0.1, -0.1, -0.5))
    part("BoltA", bm_box(0.08, 0.05, 0.5), "#ffe14d", bolt, (0, 0, -0.45), rot=(0, 0.4, 0), glow=1.2, outline=0.01)
    part("BoltB", bm_box(0.08, 0.05, 0.5), "#ffe14d", bolt, (0.15, 0, -0.85), rot=(0, -0.4, 0), glow=1.2, outline=0.01)
    for p in [(-2.4, -1.1), (2.3, -1.4), (2.6, 0.9)]:
        part("Rock", bm_rock(0.35, rng), "#6a7088", root, (p[0], p[1], 0.05), smooth=False)
    for p in [(-1.2, -1.8), (1.3, -1.9)]:
        part("Puddle", bm_cone(0.4, 0.4, 0.02, 18), "#9fc8ff", root, (p[0], p[1], 0.0), glow=0.2, outline=0.012, scale=(1.4, 1, 1))
    for p in [(-2.6, 0.5), (0.0, 1.6)]:
        t = empty("WindTree", root, (p[0], p[1], 0))
        part("Trunk", bm_cone(0.1, 0.06, 0.7, 8), "#5a4438", t, (0, 0, 0), rot=(0, 0.3, 0))
        part("Leaves", bm_sphere(0.45, 1.5, 1, 0.8), "#3f8a6a", t, (0.3, 0, 0.75))


def house_galaxy(root, rng):
    """A domed observatory with a big telescope, a rocket on its pad and floating planets."""
    island(root, 3.4, 2.4, rng, "#4a3a8a", "#b07cff", "#6a5aa8", "#4f4285", "#2a2050", glow_rim=0.4,
           top_lines=("Y", 0.45, "#5a4a9a"))
    h = empty("Observatory", root, (0, 0.4, 0))
    part("Walls", bm_cone(1.3, 1.3, 1.4, 28), "#e6e2f2", h, (0, 0, 0), lines=("Z", 0.35, "#cfc9e2"))
    part("Dome", bm_sphere(1.35, 1, 1, 0.9, 28, 14), "#b9b2cf", h, (0, 0, 1.4), lines=("X", 0.3, "#9a92b8"))
    part("Slit", bm_box(0.4, 1.5, 1.3), "#2a2050", h, (0, -0.3, 1.6), rot=(0.5, 0, 0), outline=0.0)
    scope = empty("Telescope", h, (0, -0.4, 2.3), (0.9, 0, 0))
    part("Tube", bm_cone(0.22, 0.3, 1.6, 16), "#ffd86b", scope, (0, 0, 0))
    part("TubeRing", bm_cone(0.33, 0.33, 0.12, 16), "#e0a83a", scope, (0, 0, 1.5))
    part("Lens", bm_cone(0.27, 0.27, 0.03, 16), "#7fe0ff", scope, (0, 0, 1.62), glow=1.0, outline=0.0)
    arch_door(h, (0.0, -1.28, 0.02), 0.68, 1.05, "#5a3aa8", frame="#ffd86b", knob="#7fe0ff")
    glow_window(h, (-0.85, -0.95, 0.75), 0.36, 0.36, frame="#5a3aa8", light="#7fe0ff", round_win=True)
    glow_window(h, (0.85, -0.95, 0.75), 0.36, 0.36, frame="#5a3aa8", light="#7fe0ff", round_win=True)
    # Rocket on its launch pad.
    rk = empty("Rocket", root, (2.3, -0.3, 0))
    part("Pad", bm_cone(0.6, 0.6, 0.1, 16), "#6a5aa8", rk, (0, 0, 0))
    part("Body", bm_cone(0.32, 0.32, 1.3, 16), "#f2f2fa", rk, (0, 0, 0.35))
    part("Nose", bm_cone(0.32, 0.0, 0.6, 16), "#ff5a6a", rk, (0, 0, 1.65))
    part("Porthole", bm_sphere(0.13), "#7fe0ff", rk, (0, -0.3, 1.2), glow=0.5)
    for i in range(3):
        a = i * 2.094 + 0.5
        part("Fin", bm_box(0.08, 0.36, 0.5, 0.02), "#ff5a6a", rk, (math.cos(a) * 0.35, math.sin(a) * 0.35, 0.2), rot=(0, 0, a + math.pi / 2))
    fx(rk, "sparkle", (0, -0.2, 2.4), "#fff6c0")
    # Floating planets and craters.
    for p, r, col in [((-2.4, 0.9, 2.6), 0.45, "#ffb03a"), ((-1.6, 1.4, 3.6), 0.28, "#5fd0ff"), ((1.7, 1.3, 3.2), 0.32, "#ff7ab8")]:
        pl = empty("Planet", root, p)
        part("Globe", bm_sphere(r), col, pl, (0, 0, 0), glow=0.25)
        part("Ring", bm_torus(r * 1.6, 0.04, 2 * math.pi, 28, 6), "#ffd86b", pl, (0, 0, 0), rot=(0.4, 0.2, 0), glow=0.3)
    for p in [(-2.2, -1.2), (-1.0, -1.8), (1.2, -1.9)]:
        part("Crater", bm_cone(0.35, 0.28, 0.06, 18), "#6a5aa8", root, (p[0], p[1], 0.0))
        part("CraterHole", bm_cone(0.25, 0.25, 0.01, 18), "#2a2050", root, (p[0], p[1], 0.06), outline=0.0)
    for p in [(-2.6, -0.3), (2.6, 1.0)]:
        c = empty("StarCrystal", root, (p[0], p[1], 0))
        for i in range(3):
            part("Crystal", bm_cone(0.12, 0.0, rng.uniform(0.5, 0.8), 6), rng.choice(["#7fe0ff", "#ff8fe0", "#c9a8ff"]), c,
                 (rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), 0), rot=(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0),
                 glow=0.7, smooth=False)
    for p in [(-0.4, -1.4, 3.8), (1.0, -0.6, 4.4), (-2.0, -0.4, 3.0)]:
        fx(root, "sparkle", p, "#fff6c0")


HOUSES = {"meadow": house_meadow, "desert": house_desert, "frost": house_frost,
          "lagoon": house_lagoon, "ember": house_ember, "candy": house_candy, "haunted": house_haunted,
          "clock": house_clock, "storm": house_storm, "galaxy": house_galaxy}


# ------------------------------------------------------------------ cut-away interiors

INSIDE = {
    "meadow": {"wall": "#f3d9a4", "wall2": "#ecc98b", "wood": "#a8703f", "floor": "#c98b4f", "stone": "#d9c9a8",
               "door": "#7a3f3a", "roof": "#6cbf52", "roof2": "#86d163", "lamp": "#ffd36b", "ground": "#93d66b",
               "boss": "#6b4fa8"},
    "desert": {"wall": "#f8d9a8", "wall2": "#f0c48a", "wood": "#c2804a", "floor": "#d99a5a", "stone": "#f2dcb8",
               "door": "#d9534f", "roof": "#e07a4a", "roof2": "#f09a5a", "lamp": "#ffd36b", "ground": "#f7cd72",
               "boss": "#c23a2e"},
    "frost": {"wall": "#e3ecf8", "wall2": "#cbdaf0", "wood": "#7a5a46", "floor": "#9a6a4a", "stone": "#c9d6ea",
              "door": "#3f6db3", "roof": "#4a5d8a", "roof2": "#ffffff", "lamp": "#ffe08a", "ground": "#f6fbff",
              "boss": "#2c4a8a"},
    "lagoon": {"wall": "#dcf5ee", "wall2": "#c4ece2", "wood": "#d9b48a", "floor": "#e8c79a", "stone": "#fff1dc",
               "door": "#2bb3a3", "roof": "#ffb3c9", "roof2": "#ffd9e6", "lamp": "#ffe08a", "ground": "#62d0e6",
               "boss": "#1f7f9a"},
    "ember": {"wall": "#5a4a5e", "wall2": "#4b3d50", "wood": "#3e3040", "floor": "#4b3a4c", "stone": "#7b6676",
              "door": "#b8462e", "roof": "#3a3040", "roof2": "#ff8a3d", "lamp": "#ffa84a", "ground": "#5f4c63",
              "boss": "#8a1f2c"},
    "candy": {"wall": "#ffe3f2", "wall2": "#ffd1ea", "wood": "#c98a4a", "floor": "#e0a86a", "stone": "#fff6ee",
              "door": "#ff6fae", "roof": "#ff8fc4", "roof2": "#fff6ee", "lamp": "#ffe08a", "ground": "#ffd1ea",
              "boss": "#d9468a"},
    "haunted": {"wall": "#5e5070", "wall2": "#4e4260", "wood": "#3a2e40", "floor": "#4a3e50", "stone": "#9a96a8",
                "door": "#5a3a6a", "roof": "#3a3048", "roof2": "#9a86d0", "lamp": "#9fffe0", "ground": "#56705e",
                "boss": "#2a1a3a"},
    "clock": {"wall": "#f2dcb0", "wall2": "#e6c890", "wood": "#8a5a30", "floor": "#b07848", "stone": "#e8b84a",
              "door": "#6b4a2e", "roof": "#4f7a8a", "roof2": "#e8b84a", "lamp": "#ffd36b", "ground": "#e8c98f",
              "boss": "#8a5a2a"},
    "storm": {"wall": "#dfe6f2", "wall2": "#c9d2e4", "wood": "#5a5f78", "floor": "#7a809a", "stone": "#e6ecf5",
              "door": "#3f6db3", "roof": "#c94a3a", "roof2": "#e6ecf5", "lamp": "#ffe14d", "ground": "#7faa98",
              "boss": "#34408a"},
    "galaxy": {"wall": "#3e3270", "wall2": "#352a62", "wood": "#6a5aa8", "floor": "#4a3e86", "stone": "#ffd86b",
               "door": "#5a3aa8", "roof": "#2a2050", "roof2": "#b07cff", "lamp": "#7fe0ff", "ground": "#4a3a8a",
               "boss": "#1a1040"},
}

FLOOR_H = 2.0
FLOORS = 3
HALF_W = 3.6
DOOR_X = (-2.1, 0.0, 2.1)
DOOR_W = 0.8
DOOR_H = 1.25
BOSS_W = 1.05
BOSS_H = 1.55
WALL_Y = 0.9
WALK_Y = -0.45
ATTIC_Z = FLOOR_H * FLOORS
INSIDE_DEPRESSION = 8.0


def door_slots():
    """Level number -> (x, z) of the door's bottom centre. Floors zig-zag like a path:
    1-2-3 left to right, 4-5-6 right to left, 7-8-9 left to right, 10 in the attic."""
    slots = []
    for f in range(FLOORS):
        xs = DOOR_X if f % 2 == 0 else tuple(reversed(DOOR_X))
        for x in xs:
            slots.append((x, f * FLOOR_H))
    slots.append((0.0, ATTIC_Z))
    return slots


def books(parent, loc, rng, width=0.8):
    x = -width * 0.5
    while x < width * 0.5 - 0.08:
        w = rng.uniform(0.07, 0.12)
        hgt = rng.uniform(0.22, 0.32)
        part("Book", bm_box(w, 0.2, hgt), rng.choice(["#6b4fa8", "#3a7bf0", "#e8473f", "#4fb36b", "#f5c63a", "#ff8fb1"]),
             parent, (loc[0] + x + w * 0.5, loc[1], loc[2]), rot=(0, rng.uniform(-0.08, 0.08), 0), outline=0.01,
             smooth=False)
        x += w + 0.015


def shelf(parent, loc, wood, rng, width=0.85):
    part("Shelf", bm_box(width, 0.28, 0.05), wood, parent, loc, smooth=False, outline=0.012)
    books(parent, (loc[0], loc[1] - 0.02, loc[2] + 0.05), rng, width * 0.85)


def picture(parent, loc, frame, rng, colors):
    p = empty("Picture", parent, loc)
    part("PicFrame", bm_box(0.5, 0.05, 0.4), frame, p, (0, 0, 0), smooth=False, outline=0.012)
    part("PicPaper", bm_box(0.4, 0.05, 0.3), "#fff8e8", p, (0, -0.01, 0.05), smooth=False, outline=0.0)
    part("PicDoodle", bm_sphere(0.08, 1, 0.2, 1), rng.choice(colors), p, (-0.05, -0.04, 0.2), outline=0.0)
    part("PicHill", bm_sphere(0.15, 1.2, 0.2, 0.5), rng.choice(colors), p, (0.08, -0.04, 0.08), outline=0.0)


def wall_lamp(parent, loc, light, metal):
    l = empty("WallLamp", parent, loc)
    part("Bracket", bm_box(0.05, 0.25, 0.05), metal, l, (0, -0.1, 0.0), outline=0.01)
    part("Bulb", bm_sphere(0.11, 1, 1, 1.15), light, l, (0, -0.25, -0.12), glow=1.2, outline=0.0)
    part("Shade", bm_cone(0.16, 0.06, 0.12, 12), metal, l, (0, -0.25, -0.03))


def ladder(parent, x0, z0, wood):
    """A short wooden ladder leaning in the corner, from one floor to the next."""
    l = empty("Ladder", parent, (x0, 0.45, z0), (0, 0.18 if x0 < 0 else -0.18, 0))
    for sx in (-0.2, 0.2):
        part("Rail", bm_box(0.07, 0.07, FLOOR_H + 0.1), wood, l, (sx, 0, 0), outline=0.012)
    for i in range(6):
        part("Rung", bm_box(0.42, 0.06, 0.05), wood, l, (0, 0, 0.25 + i * 0.3), outline=0.01)


def world_props(name, parent, f, rng, pal):
    """Little themed props on a floor (in the gaps between the doors)."""
    z = f * FLOOR_H
    gaps = (-1.05, 1.05)
    for gi, gx in enumerate(gaps):
        k = (f + gi + list(INSIDE).index(name)) % 4
        base = (gx, 0.45, z)
        if name == "meadow":
            if k % 2 == 0:
                pot = empty("Vase", parent, base)
                part("VaseBody", bm_sphere(0.16, 1, 1, 1.2), "#fff1dc", pot, (0, 0, 0.17))
                flower_patch(pot, (0, 0, 0.4), rng, ["#ffffff", "#ffe36b", "#ff8fb1"], n=5, spread=0.12, stem=True)
            else:
                ink = empty("InkBottle", parent, base)
                part("InkBody", bm_box(0.26, 0.26, 0.26, 0.06), "#2d3a7c", ink, (0, 0, 0))
                part("InkCap", bm_cone(0.08, 0.08, 0.1, 10), "#e8b84a", ink, (0, 0, 0.26))
                part("Quill", bm_sphere(0.24, 0.2, 0.08, 1.0), "#ffffff", ink, (0.05, 0, 0.5), rot=(0, 0.3, 0))
        elif name == "desert":
            if k % 2 == 0:
                box = empty("CrayonBox", parent, base)
                part("BoxBody", bm_box(0.36, 0.2, 0.22), "#f5c63a", box, (0, 0, 0), smooth=False)
                for i, col in enumerate(["#e8473f", "#3a7bf0", "#4fb36b", "#9b6cf0"]):
                    part("Cray", bm_cone(0.035, 0.035, 0.18, 8), col, box, (-0.12 + i * 0.08, 0, 0.2), outline=0.008)
                    part("CrayTip", bm_cone(0.035, 0.0, 0.06, 8), col, box, (-0.12 + i * 0.08, 0, 0.38), outline=0.0)
            else:
                pot = empty("Cactus", parent, base)
                part("Pot", bm_cone(0.12, 0.15, 0.2, 12), "#c9653a", pot, (0, 0, 0))
                part("Cac", bm_sphere(0.13, 1, 1, 1.4), "#4fb36b", pot, (0, 0, 0.36))
                part("CacFlower", bm_sphere(0.05), "#ff8fb1", pot, (0, 0, 0.55), outline=0.008)
        elif name == "frost":
            if k % 2 == 0:
                g = empty("Globe", parent, base)
                part("GlobeBase", bm_cone(0.14, 0.12, 0.1, 14), "#7a5a46", g, (0, 0, 0))
                part("GlobeGlass", bm_sphere(0.16), "#cfefff", g, (0, 0, 0.24), glow=0.15)
                part("GlobeTree", bm_cone(0.07, 0.0, 0.16, 8), "#2f7a5e", g, (0, -0.02, 0.15), outline=0.0)
            else:
                m = empty("Mug", parent, base)
                part("MugBody", bm_cone(0.1, 0.1, 0.18, 12), "#ff5a4f", m, (0, 0, 0))
                puffs(m, (0, 0, 0.3), "#ffffff", n=2, grow=0.03, drift=(0.05, 0, 0.12))
        elif name == "lagoon":
            if k % 2 == 0:
                b = empty("FishBowl", parent, base)
                part("Bowl", bm_sphere(0.2, 1, 1, 0.9), "#a6f4ff", b, (0, 0, 0.18), glow=0.15)
                part("Fish", bm_sphere(0.06, 1.4, 0.6, 0.8), "#ff8a2a", b, (0.03, -0.12, 0.2), outline=0.008)
            else:
                part("Conch", bm_cone(0.14, 0.0, 0.32, 10), "#ffc2d6", parent, (base[0], base[1], z + 0.02),
                     rot=(0, 1.2, 0), outline=0.012)
                part("Starfish", bm_sphere(0.1, 1, 1, 0.3), "#ff8a5a", parent, (base[0] + 0.2, base[1] - 0.1, z + 0.02))
        elif name == "candy":
            if k % 2 == 0:
                j = empty("GumballJar", parent, base)
                part("JarBase", bm_cone(0.12, 0.1, 0.08, 12), "#ff4a5a", j, (0, 0, 0))
                part("JarGlass", bm_sphere(0.17), "#e6faff", j, (0, 0, 0.24), glow=0.1)
                for i in range(6):
                    part("Gumball", bm_sphere(0.045), ["#ff5fa8", "#ffd23f", "#5fd0ff", "#7ad94f"][i % 4], j,
                         (math.cos(i) * 0.08, -0.05, 0.18 + (i % 3) * 0.06), outline=0.0)
            else:
                c = empty("Cupcake", parent, base)
                part("Wrapper", bm_cone(0.1, 0.13, 0.13, 12), "#5fd0ff", c, (0, 0, 0), smooth=False)
                part("Frosting", bm_sphere(0.14, 1, 1, 0.7), "#ffd1ea", c, (0, 0, 0.15))
                part("Cherry", bm_sphere(0.04), "#ff3a4a", c, (0, 0, 0.28), outline=0.008)
        elif name == "haunted":
            if k % 2 == 0:
                b = empty("CrystalBall", parent, base)
                part("BallStand", bm_cone(0.12, 0.08, 0.1, 10), "#3a2e40", b, (0, 0, 0))
                part("Ball", bm_sphere(0.15), "#9fffe0", b, (0, 0, 0.24), glow=0.8)
            else:
                c = empty("Candles", parent, base)
                for i, hh in enumerate([0.3, 0.2, 0.25]):
                    part("Candle", bm_cone(0.04, 0.04, hh, 8), "#f2ead8", c, (-0.1 + i * 0.1, 0, 0), outline=0.008)
                    part("Flame", bm_sphere(0.03, 1, 1, 1.6), "#9fffe0", c, (-0.1 + i * 0.1, 0, hh + 0.04), glow=1.2, outline=0.0)
        elif name == "clock":
            if k % 2 == 0:
                g = empty("Hourglass", parent, base)
                part("HgTop", bm_cone(0.12, 0.0, 0.18, 10), "#ffe8b0", g, (0, 0, 0.18), rot=(math.pi, 0, 0), glow=0.1)
                part("HgBot", bm_cone(0.12, 0.0, 0.18, 10), "#ffe8b0", g, (0, 0, 0.18), glow=0.1)
                part("HgCapB", bm_cone(0.14, 0.14, 0.03, 10), "#8a5a30", g, (0, 0, 0))
                part("HgCapT", bm_cone(0.14, 0.14, 0.03, 10), "#8a5a30", g, (0, 0, 0.36))
            else:
                g = empty("DeskGear", parent, base, (math.pi / 2, 0, 0))
                part("Cog", bm_cone(0.16, 0.16, 0.05, 16), "#d9a441", g, (0, 0.16, 0))
                part("CogHub", bm_cone(0.05, 0.05, 0.07, 8), "#5a4a3a", g, (0, 0.16, 0))
        elif name == "storm":
            if k % 2 == 0:
                u = empty("Umbrella", parent, base)
                part("UPole", bm_cone(0.015, 0.015, 0.45, 6), "#3a3f58", u, (0, 0, 0))
                part("UCanopy", bm_cone(0.22, 0.0, 0.12, 8), "#ffd23f", u, (0, 0, 0.42), smooth=False)
            else:
                lt = empty("StormLamp", parent, base)
                part("LampBase", bm_cone(0.09, 0.09, 0.05, 10), "#3a3f58", lt, (0, 0, 0))
                part("LampGlass", bm_cone(0.08, 0.08, 0.18, 10), "#ffe14d", lt, (0, 0, 0.05), glow=1.0)
                part("LampTop", bm_cone(0.1, 0.0, 0.08, 10), "#3a3f58", lt, (0, 0, 0.23))
        elif name == "galaxy":
            if k % 2 == 0:
                g = empty("StarGlobe", parent, base)
                part("GStand", bm_cone(0.1, 0.06, 0.1, 10), "#ffd86b", g, (0, 0, 0))
                part("GBall", bm_sphere(0.14), "#5fd0ff", g, (0, 0, 0.24), glow=0.3)
                part("GRing", bm_torus(0.21, 0.02, 2 * math.pi, 20, 6), "#ffd86b", g, (0, 0, 0.24), rot=(0.4, 0, 0))
            else:
                t = empty("MiniScope", parent, base)
                for i in range(3):
                    a = i * 2.094
                    part("Leg", bm_cone(0.012, 0.012, 0.3, 6), "#9a90c8", t, (math.cos(a) * 0.06, math.sin(a) * 0.06, 0),
                         rot=(math.sin(a) * 0.3, -math.cos(a) * 0.3, 0))
                part("Scope", bm_cone(0.04, 0.055, 0.3, 10), "#ffd86b", t, (0, 0, 0.3), rot=(0.9, 0, 0))
        else:
            if k % 2 == 0:
                c = empty("Crystal", parent, base)
                for i in range(3):
                    part("Ruby", bm_cone(0.07, 0.0, rng.uniform(0.25, 0.4), 5), "#ff7a3d", c,
                         (rng.uniform(-0.08, 0.08), rng.uniform(-0.05, 0.05), 0), rot=(rng.uniform(-0.3, 0.3), 0, 0),
                         glow=0.6, smooth=False)
            else:
                a = empty("Anvil", parent, base)
                part("AnvilBase", bm_box(0.16, 0.14, 0.16), "#2e2834", a, (0, 0, 0))
                part("AnvilTop", bm_box(0.36, 0.16, 0.1, 0.02), "#7b6676", a, (0, 0, 0.16))


def build_inside(name, rng):
    pal = INSIDE[name]
    root = empty("Inside", None)
    wall_lines = ("Z", 0.4, pal["wall2"]) if name not in ("ember", "haunted", "galaxy") else ("Z", 0.33, _darker(pal["wall"], 0.8))
    # Ground the house stands on.
    part("Ground", bm_box(HALF_W * 2 + 2.2, 3.2, 0.5, 0.15, 3), pal["ground"], root, (0, 0, -0.5), smooth=False,
         outline=0.03)
    for f in range(FLOORS):
        z = f * FLOOR_H
        part("Wall", bm_box(HALF_W * 2, 0.2, FLOOR_H), pal["wall"] if f % 2 == 0 else pal["wall2"], root,
             (0, WALL_Y + 0.1, z), smooth=False, outline=0.0, lines=wall_lines)
        # Floor slab (also the ceiling of the floor below).
        part("Floor", bm_box(HALF_W * 2 + 0.3, 2.3, 0.22), pal["floor"], root, (0, 0.0, z - 0.22), smooth=False,
             lines=("X", 0.45, _darker(pal["floor"], 0.8)), outline=0.03)
        part("Trim", bm_box(HALF_W * 2 + 0.34, 0.08, 0.08), pal["wood"], root, (0, -1.17, z - 0.15), smooth=False,
             outline=0.012)
        part("Rug", bm_cone(0.7, 0.7, 0.02, 24), "#ff8fb1" if f % 2 else "#b79cff", root, (0.0, -0.25, z),
             scale=(1.0, 0.45, 1.0), outline=0.012)
        wall_lamp(root, (-1.05, WALL_Y, z + 1.45), pal["lamp"], pal["wood"])
        wall_lamp(root, (1.05, WALL_Y, z + 1.45), pal["lamp"], pal["wood"])
        world_props(name, root, f, rng, pal)
        if f < FLOORS:
            sx = -1 if f % 2 == 0 else 1
            ladder(root, sx * 3.05, z, pal["wood"])
        # Pictures and a shelf high on the wall near the corners.
        picture(root, (-3.05, WALL_Y - 0.02, z + 1.35), pal["wood"], rng, ["#3a7bf0", "#4fb36b", "#ff8fb1", "#ff8a2a"]) \
            if f % 2 == 1 else shelf(root, (3.05, WALL_Y - 0.15, z + 1.3), pal["wood"], rng, 0.75)
    # Top floor (attic floor).
    part("Floor", bm_box(HALF_W * 2 + 0.3, 2.3, 0.22), pal["floor"], root, (0, 0.0, ATTIC_Z - 0.22), smooth=False,
         lines=("X", 0.45, _darker(pal["floor"], 0.8)), outline=0.03)
    part("Trim", bm_box(HALF_W * 2 + 0.34, 0.08, 0.08), pal["wood"], root, (0, -1.17, ATTIC_Z - 0.15), smooth=False,
         outline=0.012)
    # Side walls / timber posts.
    for sx in (-1, 1):
        part("SideWall", bm_box(0.32, 2.4, ATTIC_Z + 0.3), pal["wood"], root, (sx * (HALF_W + 0.16), 0.0, -0.3),
             smooth=False, outline=0.03, lines=("X", 0.12, _darker(pal["wood"], 0.8)))
    # Attic: triangle back wall and the roof.
    rise = 3.3
    span = HALF_W + 0.8
    part("AtticWall", bm_prism([(-HALF_W, 0.0), (HALF_W, 0.0), (0.0, rise * HALF_W / span)], 0.2), pal["wall2"], root,
         (0, WALL_Y + 0.1, ATTIC_Z), smooth=False, outline=0.0, lines=wall_lines)
    ang = math.atan2(rise, span)
    ln = math.hypot(rise, span) + 0.35
    for sx in (-1, 1):
        r = empty("RoofSide", root, (sx * span, 0, ATTIC_Z - 0.25), (0, sx * ang, 0))
        part("Roof", bm_box(ln, 2.9, 0.42, 0.06), pal["roof"], r, (-sx * ln * 0.5, 0, 0), smooth=False, outline=0.035,
             lines=("X", 0.32, _darker(pal["roof"], 0.82)))
        part("RoofCap", bm_box(ln + 0.05, 3.0, 0.16, 0.06, 3), pal["roof2"], r, (-sx * ln * 0.5, 0, 0.4), outline=0.02)
    part("Ridge", bm_sphere(0.32, 1, 4.6, 1), pal["roof2"], root, (0, 0, ATTIC_Z - 0.25 + rise + 0.25))
    # Attic decoration: round windows and the boss banner board.
    for sx in (-1, 1):
        glow_window(root, (sx * 2.0, WALL_Y - 0.03, ATTIC_Z + 0.95), 0.5, 0.5, frame=pal["wood"], light=pal["lamp"],
                    round_win=True)
    wall_lamp(root, (-1.15, WALL_Y, ATTIC_Z + 1.7), pal["lamp"], pal["wood"])
    wall_lamp(root, (1.15, WALL_Y, ATTIC_Z + 1.7), pal["lamp"], pal["wood"])
    # Roof decorations per world.
    if name == "meadow":
        for i in range(10):
            t = rng.uniform(0.05, 0.95)
            sx = rng.choice([-1, 1])
            x = sx * span * (1 - t)
            zz = ATTIC_Z + rise * t + 0.15
            flower_patch(root, (x, -1.25, zz), rng, ["#ffffff", "#ffe36b"], n=2, spread=0.08)
        nib = empty("Nib", root, (2.6, 0.2, ATTIC_Z + 1.4), (0, 0.25, 0))
        part("InkJar", bm_box(0.75, 0.75, 0.8, 0.18), "#2d3a7c", nib, (0, 0, 0))
        part("InkLabel", bm_box(0.5, 0.05, 0.3), "#fff1d6", nib, (0, -0.38, 0.25), outline=0.01)
        part("JarCap", bm_cone(0.22, 0.22, 0.2, 14), "#e8b84a", nib, (0, 0, 0.8))
        part("NibBody", bm_cone(0.3, 0.02, 1.1, 4), "#f2c14e", nib, (0, 0, 1.0), scale=(1, 0.35, 1), smooth=False)
    elif name == "desert":
        for i, (x, col, hh) in enumerate([(-2.8, "#e8473f", 1.6), (2.8, "#3a7bf0", 1.3)]):
            crayon(root, (x, 0.3, ATTIC_Z + 0.4), col, hh, 0.25)
    elif name == "frost":
        for i in range(0, 16, 2):
            for sx in (-1, 1):
                t = i / 16.0
                part("Icicle", bm_cone(0.05, 0.0, rng.uniform(0.15, 0.3), 6), "#bfefff", root,
                     (sx * (span - 0.05) * (1 - t) + sx * 0.05, -1.3, ATTIC_Z - 0.35 + rise * t), rot=(math.pi, 0, 0),
                     glow=0.2, outline=0.008)
        part("Chimney", bm_box(0.5, 0.5, 1.4, 0.05), "#9aa3b5", root, (2.0, 0.6, ATTIC_Z + 1.6), lines=("Z", 0.2, "#7c8598"))
        puffs(root, (2.05, 0.6, ATTIC_Z + 3.3), "#ffffff", n=3)
    elif name == "lagoon":
        for i in range(5):
            part("Pearl", bm_sphere(0.1), "#fff8f0", root, (-1.2 + i * 0.6, -1.3, ATTIC_Z + rise - 0.6 - abs(i - 2) * 0.55),
                 glow=0.1, outline=0.01)
        flag = empty("Flag", root, (0.0, 0.0, ATTIC_Z + rise + 0.2))
        part("FlagPole", bm_cone(0.03, 0.03, 0.9, 8), "#b8854b", flag, (0, 0, 0))
        part("FlagCloth", bm_box(0.5, 0.03, 0.3), "#ff8fb1", flag, (0.27, 0, 0.58))
    elif name == "candy":
        for i in range(9):
            t = (i + 0.5) / 9.0
            for sx in (-1, 1):
                part("Gumdrop", bm_sphere(0.14, 1, 1, 1.1), ["#ff5a6a", "#ffd23f", "#5fd0ff", "#7ad94f"][i % 4], root,
                     (sx * span * (1 - t), -1.3, ATTIC_Z + rise * t + 0.25))
        ch = empty("Cane", root, (2.0, 0.6, ATTIC_Z + 1.5))
        for i in range(8):
            part("CaneStripe", bm_cone(0.22, 0.22, 0.2, 14), "#ff4a5a" if i % 2 == 0 else "#ffffff", ch, (0, 0, i * 0.2),
                 outline=0.02 if i == 0 else 0.0)
    elif name == "haunted":
        part("Chimney", bm_box(0.5, 0.5, 1.6, 0.04), "#4a3e58", root, (-2.0, 0.6, ATTIC_Z + 1.5), rot=(0, 0.12, 0))
        puffs(root, (-1.9, 0.6, ATTIC_Z + 3.3), "#9fffe0", n=3)
        for i in range(6):
            t = rng.uniform(0.1, 0.9)
            sx = rng.choice([-1, 1])
            part("RoofSpike", bm_cone(0.06, 0.0, 0.3, 4), "#2a2236", root, (sx * span * (1 - t), -1.3, ATTIC_Z + rise * t + 0.3),
                 smooth=False)
    elif name == "clock":
        face = empty("RoofClock", root, (0, -1.25, ATTIC_Z + 2.1), (math.pi / 2, 0, 0))
        part("RoofDial", bm_cone(0.55, 0.55, 0.06, 28), "#fff6e0", face, (0, 0, 0))
        part("RoofDialRim", bm_torus(0.56, 0.06, 2 * math.pi, 28, 6), "#e8b84a", face, (0, 0, -0.01), rot=(math.pi / 2, 0, 0))
        part("RoofHand", bm_box(0.05, 0.03, 0.4), "#2a2230", root, (0, -1.33, ATTIC_Z + 2.1), rot=(0, 0.9, 0), outline=0.0)
        part("Chimney", bm_cone(0.2, 0.2, 1.4, 12), "#b8862e", root, (2.0, 0.6, ATTIC_Z + 1.6))
        puffs(root, (2.0, 0.6, ATTIC_Z + 3.2), "#ffffff", n=3)
    elif name == "storm":
        part("Rod", bm_cone(0.05, 0.0, 1.4, 6), "#9aa0b8", root, (0, 0, ATTIC_Z + rise + 0.4))
        part("RodBall", bm_sphere(0.14), "#ffe14d", root, (0, 0, ATTIC_Z + rise + 1.0), glow=1.2)
        part("Chimney", bm_box(0.45, 0.45, 1.3, 0.04), "#7a809a", root, (-2.0, 0.6, ATTIC_Z + 1.5))
    elif name == "galaxy":
        part("Dish", bm_sphere(0.5, 1, 1, 0.35), "#e6e2f2", root, (1.9, 0.4, ATTIC_Z + 2.0), rot=(0.7, 0, 0.3))
        part("DishPole", bm_cone(0.05, 0.05, 0.8, 8), "#9a90c8", root, (1.9, 0.6, ATTIC_Z + 1.3))
        for i in range(5):
            part("Twinkle", bm_sphere(0.08), "#fff6c0", root, (rng.uniform(-2.5, 2.5), -1.3, ATTIC_Z + rng.uniform(0.3, 2.5)),
                 glow=1.2, outline=0.0)
    else:
        part("Chimney", bm_box(0.55, 0.55, 1.5, 0.05), "#4b4250", root, (-2.0, 0.6, ATTIC_Z + 1.5), lines=("Z", 0.25, "#3a3346"))
        part("Fire", bm_cone(0.22, 0.05, 0.4, 10), "#ffb03a", root, (-2.0, 0.6, ATTIC_Z + 3.0), glow=1.0, outline=0.0)
        for i in range(8):
            t = rng.uniform(0.05, 0.9)
            sx = rng.choice([-1, 1])
            part("LavaCrack", bm_box(0.3, 0.05, 0.05), "#ff8a3d", root,
                 (sx * span * (1 - t), -1.36, ATTIC_Z - 0.2 + rise * t + 0.1), rot=(0, sx * ang, 0), glow=1.0, outline=0.0)
    # Doors.
    for i, (x, z) in enumerate(door_slots()):
        if i == 9:
            arch_door(root, (x, WALL_Y - 0.05, z), BOSS_W, BOSS_H, pal["boss"], frame=pal["stone"], studs=True)
        else:
            arch_door(root, (x, WALL_Y - 0.05, z), DOOR_W, DOOR_H, pal["door"], frame=pal["stone"])
    # Plants outside at the bottom corners.
    for sx in (-1, 1):
        for k in range(3):
            col = {"frost": "#ffffff", "ember": "#3e3040", "desert": "#4fb36b", "candy": "#ff8fc4", "haunted": "#3a4a40",
                   "clock": "#8a9a5a", "storm": "#3f8a6a", "galaxy": "#6a5aa8"}.get(name, "#58b84a")
            part("Bush", bm_sphere(rng.uniform(0.28, 0.38), 1, 1, 0.85), col, root,
                 (sx * (HALF_W + 0.55 + k * 0.28), -1.0 + k * 0.4, 0.05 + 0.08 * k))
        flower_patch(root, (sx * (HALF_W + 0.7), -1.3, 0.0), rng,
                     ["#ff5a2a", "#ffcf3f"] if name == "ember" else ["#ffffff", "#ff8fb1", "#ffe36b"], n=5, spread=0.3, stem=True)
    return root


def open_door(name, boss):
    pal = INSIDE[name]
    root = empty("OpenDoor", None)
    w, h = (BOSS_W, BOSS_H) if boss else (DOOR_W, DOOR_H)
    d = empty("Door", root, (0, WALL_Y - 0.05, 0))
    part("Portal", bm_prism(arch_pts(w, h), 0.04), "#7ff0e0", d, (0, 0.02, 0), glow=1.3, outline=0.0, smooth=False)
    part("PortalCore", bm_prism(arch_pts(w * 0.6, h * 0.75), 0.04), "#e6fffb", d, (0, -0.01, 0.0), glow=1.0, outline=0.0,
         smooth=False)
    hinge = empty("Hinge", d, (-w * 0.5, -0.04, 0), (0, 0, -1.75))
    part("Leaf", bm_prism(arch_pts(w, h), 0.08), pal["boss"] if boss else pal["door"], hinge, (w * 0.5, 0, 0),
         smooth=False, lines=("X", 0.2, _darker(pal["boss"] if boss else pal["door"])))
    r = w * 0.5 + 0.07
    part("FrameTop", bm_torus(r, 0.075, math.pi, 18, 6), pal["stone"], d, (0, 0.0, h - w * 0.5), smooth=False)
    for sx in (-1, 1):
        part("FrameSide", bm_box(0.15, 0.17, h - w * 0.5), pal["stone"], d, (sx * r, 0, 0), smooth=False)
    part("Step", bm_box(w + 0.4, 0.3, 0.06, 0.02), pal["stone"], d, (0, -0.1, -0.06), smooth=False)
    return root


# ------------------------------------------------------------------ main

def main():

    manifest_path = os.path.join(OUT, "houses.json")
    manifest = {"worlds": {}}
    if os.path.exists(manifest_path):
        with open(manifest_path) as f:
            manifest = json.load(f)
    manifest.setdefault("worlds", {})

    for wi, name in enumerate(HOUSES):
        if ONLY and name not in ONLY:
            continue
        entry = manifest["worlds"].get(name, {})
        if PART in ("", "house"):
            rng = random.Random(500 + wi)
            v = View(22.0)
            root = empty("House", None)
            HOUSES[name](root, rng)
            u0, u1, w0, w1 = v.bounds(root, 0.15)
            ppu = HOUSE_W / (u1 - u0)
            if (w1 - w0) * ppu > 1180:
                ppu = 1180 / (w1 - w0)
            v.frame(u0, u1, w0, w1, ppu)
            fname = f"{name}_house.png"
            render(os.path.join(OUT, fname))
            entry["house"] = {"file": fname, "size": list(v.res), "fx": collect_fx(root, v)}
            clear(root)
        if PART in ("", "inside"):
            rng = random.Random(900 + wi)
            v = View(INSIDE_DEPRESSION)
            root = build_inside(name, rng)
            u0, u1, w0, w1 = v.bounds(root, 0.1)
            v.frame(u0, u1, w0, w1, INSIDE_PPU)
            fname = f"{name}_inside.png"
            render(os.path.join(OUT, fname))
            doors = []
            for i, (x, z) in enumerate(door_slots()):
                w, hh = (BOSS_W, BOSS_H) if i == 9 else (DOOR_W, DOOR_H)
                bottom = v.px((x, WALL_Y - 0.1, z))
                top = v.px((x, WALL_Y - 0.1, z + hh))
                walk = v.px((x, WALK_Y, z))
                doors.append({"bottom": bottom, "top": top, "w": round(w * INSIDE_PPU, 1), "walk": walk})
            entry["inside"] = {"file": fname, "size": list(v.res), "doors": doors, "ppu": INSIDE_PPU}
            clear(root)
            # Open doors, rendered at the same scale; "anchor" is the door's bottom centre in the sprite.
            for boss in (False, True):
                root = open_door(name, boss)
                u0, u1, w0, w1 = v.bounds(root, 0.06)
                v.frame(u0, u1, w0, w1, INSIDE_PPU)
                fname = f"{name}_{'boss_' if boss else ''}open.png"
                render(os.path.join(OUT, fname))
                entry["boss_open" if boss else "open"] = {"file": fname, "size": list(v.res),
                                                          "anchor": v.px((0, WALL_Y - 0.1, 0))}
                clear(root)
            # The boss door's leaf alone, so the game can rattle it.
            pal = INSIDE[name]
            root = empty("BossLeaf", None)
            arch_door(root, (0, WALL_Y - 0.05, 0), BOSS_W, BOSS_H, pal["boss"], frame=pal["stone"], studs=True, leaf_only=True)
            u0, u1, w0, w1 = v.bounds(root, 0.04)
            v.frame(u0, u1, w0, w1, INSIDE_PPU)
            fname = f"{name}_boss_closed.png"
            render(os.path.join(OUT, fname))
            entry["boss_closed"] = {"file": fname, "size": list(v.res), "anchor": v.px((0, WALL_Y - 0.1, 0))}
            clear(root)
        manifest["worlds"][name] = entry

    with open(manifest_path, "w") as f:
        json.dump(manifest, f, indent=1)
    print("manifest", manifest_path)


if __name__ == "__main__":
    main()
