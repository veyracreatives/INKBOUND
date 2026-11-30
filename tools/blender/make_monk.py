"""Builds Elder Sumi, the old ink-mage monk who teaches boss fights, and renders his
sprites (cartoon shading with ink outlines, transparent background).

Run (no Blender window needed):
  E:\\blender\\blender.exe --background --factory-startup --python tools/blender/make_monk.py -- out=assets/boss

Writes monk_idle.png, monk_cast.png and monk_hurt.png (640x800).
"""
import bpy
import bmesh
import math
import os
import sys

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opts = dict(a.split("=", 1) for a in argv if "=" in a)
OUT = os.path.abspath(opts.get("out", "assets/boss"))
os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def lin(hexstr):
    h = hexstr.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


def toon(name, hexstr, glow=0.0):
    """Two-tone cartoon material (lit / shadow), optionally glowing."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    diff = nt.nodes.new("ShaderNodeBsdfDiffuse")
    s2r = nt.nodes.new("ShaderNodeShaderToRGB")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    emit = nt.nodes.new("ShaderNodeEmission")
    rgb = lin(hexstr)
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.62, 0.58, 0.78, 1.0)
    ramp.color_ramp.elements[1].position = 0.35
    ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    nt.links.new(diff.outputs["BSDF"], s2r.inputs["Shader"])
    nt.links.new(s2r.outputs["Color"], ramp.inputs["Fac"])
    mix.inputs["Factor"].default_value = 1.0
    nt.links.new(ramp.outputs["Color"], mix.inputs["A"])
    mix.inputs["B"].default_value = (*rgb, 1.0)
    nt.links.new(mix.outputs["Result"], emit.inputs["Color"])
    emit.inputs["Strength"].default_value = 1.0 + glow
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    m.diffuse_color = (*rgb, 1.0)
    return m


MAT = {
    "robe": toon("Robe", "#4b3c93"),
    "robe_dark": toon("RobeDark", "#33296b"),
    "sash": toon("Sash", "#ff8a2a"),
    "skin": toon("Skin", "#f2c49b"),
    "beard": toon("Beard", "#f6f2ea"),
    "eye": toon("Eye", "#2a2350"),
    "bead": toon("Bead", "#8a4a2a"),
    "staff": toon("Staff", "#7a4a2a"),
    "orb": toon("Orb", "#49c6ff", 1.5),
    "cheek": toon("Cheek", "#ff9db0"),
    "gold": toon("Gold", "#ffc93c"),
}


def obj(name, bm, mat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = rot
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = smooth
    if parent is not None:
        ob.parent = parent
    return ob


def sphere(name, r, mat, loc, scale=(1, 1, 1), parent=None, seg=24):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=r)
    for v in bm.verts:
        v.co.x *= scale[0]
        v.co.y *= scale[1]
        v.co.z *= scale[2]
    return obj(name, bm, mat, loc, parent=parent)


def cone(name, r1, r2, depth, mat, loc, rot=(0, 0, 0), parent=None, seg=32):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=depth)
    return obj(name, bm, mat, loc, rot, parent)


def empty(name, loc, parent=None):
    e = bpy.data.objects.new(name, None)
    scene.collection.objects.link(e)
    e.location = loc
    if parent is not None:
        e.parent = parent
    return e


# --- Body ---------------------------------------------------------------------
root = empty("Monk", (0, 0, 0))
robe = cone("Robe", 0.62, 0.26, 1.35, MAT["robe"], (0, 0, 0.68), parent=root)
cone("RobeHem", 0.66, 0.6, 0.12, MAT["robe_dark"], (0, 0, 0.06), parent=root)
bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=0.34, radius2=0.34, depth=0.1)
obj("Sash", bm, MAT["sash"], (0, 0, 0.92), parent=root)
cone("SashTail", 0.08, 0.04, 0.42, MAT["sash"], (0.18, -0.3, 0.72), (math.radians(12), 0, 0), root)
# Collar.
cone("Collar", 0.33, 0.24, 0.16, MAT["robe_dark"], (0, 0, 1.36), parent=root)

# --- Head ---------------------------------------------------------------------
head = empty("Head", (0, 0, 1.68), root)
sphere("Face", 0.3, MAT["skin"], (0, 0, 0), (1, 0.95, 1.05), head)
sphere("Topknot", 0.09, MAT["beard"], (0, 0.04, 0.32), parent=head)
for s in (-1, 1):
    sphere("Ear%d" % s, 0.07, MAT["skin"], (s * 0.29, 0.02, 0.0), (0.6, 1, 1.2), head)
    sphere("Cheek%d" % s, 0.06, MAT["cheek"], (s * 0.15, -0.25, -0.06), (1, 0.4, 0.7), head)
    sphere("Brow%d" % s, 0.11, MAT["beard"], (s * 0.12, -0.24, 0.12), (1.4, 0.5, 0.45), head)
    sphere("Mustache%d" % s, 0.1, MAT["beard"], (s * 0.1, -0.27, -0.12), (1.6, 0.6, 0.55), head)
eyes = []
for s in (-1, 1):
    # Calm, mostly-closed eyes (squashed dark ovals) - opened wide for the hurt pose.
    eyes.append(sphere("Eye%d" % s, 0.045, MAT["eye"], (s * 0.11, -0.28, 0.04), (1.2, 0.5, 0.35), head))
nose = sphere("Nose", 0.055, MAT["skin"], (0, -0.31, -0.03), (1, 1, 1), head)
beard = cone("Beard", 0.03, 0.26, 0.8, MAT["beard"], (0, -0.36, -0.46), (math.radians(-14), 0, 0), head)

# --- Prayer beads ---------------------------------------------------------------
for i in range(14):
    a = -math.pi * 0.95 + i * (math.pi * 0.9 / 13.0)
    sphere("Bead%d" % i, 0.045, MAT["bead"], (math.cos(a) * 0.3, math.sin(a) * 0.3 * 0.85 - 0.02, 1.22 - abs(math.cos(a)) * 0.05),
           parent=root, seg=12)
sphere("BeadBig", 0.065, MAT["gold"], (0, -0.3, 1.14), parent=root, seg=12)

# --- Arms and staff ---------------------------------------------------------------
arm_r = empty("ArmR", (0.3, 0, 1.3), root)
cone("SleeveR", 0.1, 0.17, 0.62, MAT["robe"], (0.12, -0.05, -0.26), (math.radians(10), math.radians(-28), 0), arm_r)
sphere("HandR", 0.085, MAT["skin"], (0.26, -0.1, -0.55), parent=arm_r)
staff = empty("Staff", (0.26, -0.1, -0.55), arm_r)
cone("Pole", 0.035, 0.035, 2.1, MAT["staff"], (0, 0, 0.35), parent=staff, seg=12)
bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.16, radius2=0.16, depth=0.05)
hook = obj("Hook", bm, MAT["gold"], (0, 0, 1.42), (math.radians(90), 0, 0), staff)
orb = sphere("Orb", 0.13, MAT["orb"], (0, 0, 1.42), parent=staff)
arm_l = empty("ArmL", (-0.3, 0, 1.3), root)
cone("SleeveL", 0.1, 0.17, 0.62, MAT["robe"], (-0.12, -0.05, -0.26), (math.radians(10), math.radians(28), 0), arm_l)
hand_l = sphere("HandL", 0.085, MAT["skin"], (-0.26, -0.1, -0.55), parent=arm_l)

# --- Render setup -----------------------------------------------------------------
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
cam.data.type = "ORTHO"
cam.data.ortho_scale = 3.1
cam.location = (0.9, -6.0, 1.45)
cam.rotation_euler = (math.radians(90), 0, math.radians(8.5))
scene.camera = cam
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 4.0
sun.rotation_euler = (math.radians(55), math.radians(-25), math.radians(-35))
scene.collection.objects.link(sun)
world = bpy.data.worlds.new("W")
world.color = (0.35, 0.33, 0.4)
scene.world = world
for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        continue
scene.render.film_transparent = True
scene.render.resolution_x = 640
scene.render.resolution_y = 800
scene.view_settings.view_transform = "Standard"
scene.render.use_freestyle = True
scene.render.line_thickness_mode = "ABSOLUTE"
scene.render.line_thickness = 3.2
fs = scene.view_layers[0].freestyle_settings
lineset = fs.linesets[0] if len(fs.linesets) > 0 else fs.linesets.new("Ink")
if lineset.linestyle is None:
    lineset.linestyle = bpy.data.linestyles.new("Ink")
lineset.linestyle.color = (0.11, 0.09, 0.24)
lineset.linestyle.thickness = 3.2
lineset.select_by_visibility = True
lineset.select_silhouette = True
lineset.select_border = True
lineset.select_crease = False


def pose(name):
    root.rotation_euler = (0, 0, 0)
    head.rotation_euler = (0, 0, 0)
    arm_r.rotation_euler = (0, 0, 0)
    arm_l.rotation_euler = (0, 0, 0)
    staff.rotation_euler = (0, 0, 0)
    for e in eyes:
        e.scale = (1, 1, 1)
    MAT["orb"].node_tree.nodes["Emission"].inputs["Strength"].default_value = 2.5
    if name == "cast":
        # Staff thrust up and forward, other hand raised, orb blazing.
        arm_r.rotation_euler = (math.radians(-55), math.radians(-20), 0)
        staff.rotation_euler = (math.radians(40), 0, 0)
        arm_l.rotation_euler = (math.radians(-70), math.radians(25), 0)
        head.rotation_euler = (math.radians(8), 0, 0)
        MAT["orb"].node_tree.nodes["Emission"].inputs["Strength"].default_value = 5.0
    elif name == "hurt":
        root.rotation_euler = (math.radians(10), math.radians(-8), 0)
        head.rotation_euler = (math.radians(14), math.radians(10), 0)
        arm_l.rotation_euler = (math.radians(-35), math.radians(40), 0)
        arm_r.rotation_euler = (math.radians(20), 0, 0)
        for e in eyes:
            e.scale = (0.9, 1.0, 2.8)
    scene.render.filepath = os.path.join(OUT, "monk_%s.png" % name)
    bpy.ops.render.render(write_still=True)
    print("rendered", scene.render.filepath)


for p in ("idle", "cast", "hurt"):
    pose(p)
