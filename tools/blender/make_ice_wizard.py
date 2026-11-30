"""Builds Glacius, the Ice Wizard boss, and renders his sprites (cartoon shading with
ink outlines, transparent background) - same look as Elder Sumi (make_monk.py).

Run (no Blender window needed):
  E:\\blender\\blender.exe --background --factory-startup --python tools/blender/make_ice_wizard.py -- out=assets/boss

Writes ice_idle.png, ice_cast.png, ice_raise.png (staff held up to the sky),
ice_slam.png (staff driven into the ice) and ice_hurt.png (640x800), and prints where
the staff crystal lands in each picture ("anchor ...") for game/bosses.gd.
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Matrix, Vector
from bpy_extras.object_utils import world_to_camera_view

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opts = dict(a.split("=", 1) for a in argv if "=" in a)
OUT = os.path.abspath(opts.get("out", "assets/boss"))
os.makedirs(OUT, exist_ok=True)
W, H = 640, 800

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def lin(hexstr):
    h = hexstr.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


def toon(name, hexstr, glow=0.0, shade=(0.55, 0.64, 0.86)):
    """Two-tone cartoon material (lit / cold blue shadow), optionally glowing."""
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
    emit.name = "Emission"
    rgb = lin(hexstr)
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (*shade, 1.0)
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
    "robe": toon("Robe", "#3a78d4"),
    "robe_dark": toon("RobeDark", "#23468f"),
    "cape": toon("Cape", "#1b2b5e"),
    "fur": toon("Fur", "#f2fbff"),
    "skin": toon("Skin", "#cde8ff"),
    "beard": toon("Beard", "#eef9ff"),
    "brow": toon("Brow", "#ffffff"),
    "eye": toon("Eye", "#7ffcff", 3.0),
    "nose": toon("Nose", "#b4d8f5"),
    "hat": toon("Hat", "#20387d"),
    "band": toon("Band", "#8ff6ff", 1.2),
    "ice": toon("Ice", "#a8ecff", 0.3),
    "crystal": toon("Crystal", "#8ff6ff", 2.0),
    "staff": toon("Staff", "#56688f"),
    "silver": toon("Silver", "#c9d6ee"),
    "floe": toon("Floe", "#d8f6ff"),
}


def obj(name, bm, mat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, smooth=True, scale=(1, 1, 1)):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = rot
    ob.scale = scale
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = smooth
    if parent is not None:
        ob.parent = parent
    return ob


def sphere(name, r, mat, loc, scale=(1, 1, 1), parent=None, seg=24, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=r)
    for v in bm.verts:
        v.co.x *= scale[0]
        v.co.y *= scale[1]
        v.co.z *= scale[2]
    return obj(name, bm, mat, loc, rot, parent=parent)


def cone(name, r1, r2, depth, mat, loc, rot=(0, 0, 0), parent=None, seg=32, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=depth)
    return obj(name, bm, mat, loc, rot, parent, smooth)


def torus(name, major, minor, mat, loc, parent=None, seg=40, ring=12):
    bm = bmesh.new()
    grid = []
    for i in range(seg):
        a = i * math.tau / seg
        row = []
        for j in range(ring):
            b = j * math.tau / ring
            r = major + minor * math.cos(b)
            row.append(bm.verts.new((r * math.cos(a), r * math.sin(a), minor * math.sin(b))))
        grid.append(row)
    for i in range(seg):
        for j in range(ring):
            bm.faces.new((grid[i][j], grid[(i + 1) % seg][j], grid[(i + 1) % seg][(j + 1) % ring], grid[i][(j + 1) % ring]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj(name, bm, mat, loc, parent=parent)


def crystal(name, r, h, mat, loc, rot=(0, 0, 0), parent=None, sides=6, scale=(1, 1, 1)):
    """A faceted ice crystal: a long six-sided double point."""
    bm = bmesh.new()
    top = bm.verts.new((0, 0, h * 0.62))
    bot = bm.verts.new((0, 0, -h * 0.38))
    ring = [bm.verts.new((r * math.cos(i * math.tau / sides), r * math.sin(i * math.tau / sides), 0)) for i in range(sides)]
    for i in range(sides):
        a, b = ring[i], ring[(i + 1) % sides]
        bm.faces.new((a, b, top))
        bm.faces.new((b, a, bot))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj(name, bm, mat, loc, rot, parent, smooth=False, scale=scale)


def empty(name, loc, parent=None):
    e = bpy.data.objects.new(name, None)
    scene.collection.objects.link(e)
    e.location = loc
    if parent is not None:
        e.parent = parent
    return e


R = math.radians

# --- Ice floe he hovers on ------------------------------------------------------------
crystal("Floe", 0.78, 0.34, MAT["floe"], (0, 0.05, 0.02), scale=(1, 0.7, 0.45))

# --- Body ---------------------------------------------------------------------------
root = empty("Wizard", (0, 0, 0))
cone("Cape", 0.78, 0.3, 1.5, MAT["cape"], (0, 0.16, 0.78), parent=root)
cone("Robe", 0.64, 0.25, 1.45, MAT["robe"], (0, 0, 0.8), parent=root)
# A darker front panel with crystal clasps.
cone("Panel", 0.2, 0.1, 1.3, MAT["robe_dark"], (0, -0.36, 0.72), (R(-16), 0, 0), root, seg=16)
for i, z in enumerate((0.45, 0.75)):
    crystal("Clasp%d" % i, 0.05, 0.16, MAT["crystal"], (0, -0.42 + z * 0.12, z), (R(90), 0, 0), root)
torus("HemFur", 0.64, 0.08, MAT["fur"], (0, 0, 0.1), root)
cone("Belt", 0.36, 0.36, 0.1, MAT["robe_dark"], (0, 0, 1.0), parent=root)
crystal("Buckle", 0.07, 0.2, MAT["crystal"], (0, -0.37, 1.0), (R(90), 0, 0), root)
torus("CollarFur", 0.27, 0.09, MAT["fur"], (0, 0, 1.46), root)
# Shoulders: clusters of ice crystals.
for s in (-1, 1):
    sphere("Shoulder%d" % s, 0.16, MAT["robe_dark"], (s * 0.33, 0, 1.36), (1.2, 1, 0.8), root)
    for k, (dx, dz, tilt, size) in enumerate(((0.06, 0.12, 25, 0.42), (0.16, 0.04, 55, 0.32), (-0.04, 0.1, 5, 0.26))):
        crystal("Pauldron%d_%d" % (s, k), 0.06, size, MAT["ice"], (s * (0.36 + dx), 0.02, 1.4 + dz), (0, R(s * tilt), 0), root)

# --- Head ---------------------------------------------------------------------------
head = empty("Head", (0, -0.04, 1.76), root)
sphere("Face", 0.33, MAT["skin"], (0, 0, 0), (1, 0.92, 1.0), head)
for s in (-1, 1):
    cone("Ear%d" % s, 0.06, 0.0, 0.22, MAT["skin"], (s * 0.34, 0.04, 0.03), (0, R(s * 70), 0), head, seg=10)
    # Sharp angry brows slanting down to the nose.
    sphere("Brow%d" % s, 0.085, MAT["brow"], (s * 0.13, -0.29, 0.12), (1.6, 0.45, 0.35), head, rot=(0, R(s * 24), 0))
    sphere("Mustache%d" % s, 0.09, MAT["beard"], (s * 0.1, -0.3, -0.15), (1.6, 0.6, 0.45), head, rot=(0, R(s * -20), 0))
eyes = [sphere("Eye%d" % s, 0.06, MAT["eye"], (s * 0.12, -0.3, 0.03), (1.3, 0.45, 0.75), head) for s in (-1, 1)]
cone("Nose", 0.055, 0.0, 0.2, MAT["nose"], (0, -0.37, -0.05), (R(100), 0, 0), head, seg=12)
beard = cone("Beard", 0.12, 0.27, 0.9, MAT["beard"], (0, -0.3, -0.66), (R(-10), 0, 0), head)
# Icicle tips on the beard.
for i, x in enumerate((-0.12, 0.0, 0.12)):
    cone("BeardIce%d" % i, 0.045, 0.0, 0.18, MAT["ice"], (x, -0.38, -1.16 + abs(x) * 0.6), (R(180), 0, 0), head, seg=6)
# The tall wizard hat, tipped back, with a glowing band, a crown of ice and icicles.
hat = empty("Hat", (0, 0.06, 0.3), head)
hat.rotation_euler = (R(8), 0, 0)
torus("Brim", 0.36, 0.06, MAT["hat"], (0, 0, 0), hat)
cone("HatCone", 0.33, 0.02, 1.0, MAT["hat"], (0, 0.14, 0.48), (R(16), 0, 0), hat)
cone("HatBand", 0.31, 0.29, 0.08, MAT["band"], (0, 0.01, 0.07), (R(3), 0, 0), hat)
for i in range(5):
    a = R(-90 + (i - 2) * 30)
    crystal("Crown%d" % i, 0.045, 0.26 - abs(i - 2) * 0.04, MAT["ice"],
            (math.cos(a) * 0.3, math.sin(a) * 0.3, 0.16), (R(-20 * math.sin(a) * -1), R(20 * math.cos(a)), 0), hat)
for i in range(7):
    a = R(-90 + (i - 3) * 26)
    cone("Icicle%d" % i, 0.025, 0.0, 0.1 + (i % 2) * 0.06, MAT["ice"],
         (math.cos(a) * 0.38, math.sin(a) * 0.38, -0.09), (R(180), 0, 0), hat, seg=6)
sphere("HatTip", 0.06, MAT["crystal"], (0, 0.3, 0.98), parent=hat)

# --- Arms and staff ---------------------------------------------------------------
arm_r = empty("ArmR", (0.32, 0, 1.34), root)
cone("SleeveR", 0.1, 0.2, 0.64, MAT["robe"], (0.12, -0.05, -0.26), (R(10), R(-28), 0), arm_r)
torus("CuffR", 0.15, 0.05, MAT["fur"], (0.22, -0.09, -0.5), arm_r)
hand_r = sphere("HandR", 0.085, MAT["skin"], (0.26, -0.1, -0.55), parent=arm_r)
staff = empty("Staff", (0.26, -0.1, -0.55), arm_r)
cone("Pole", 0.04, 0.03, 2.1, MAT["staff"], (0, 0, 0.35), parent=staff, seg=12)
cone("Ferrule", 0.05, 0.0, 0.14, MAT["silver"], (0, 0, -0.75), (R(180), 0, 0), staff, seg=12)
torus("Ring", 0.05, 0.02, MAT["silver"], (0, 0, 1.18), staff)
for i in range(3):
    a = i * math.tau / 3
    cone("Prong%d" % i, 0.03, 0.0, 0.42, MAT["silver"], (math.cos(a) * 0.08, math.sin(a) * 0.08, 1.38),
         (R(-18 * math.sin(a)), R(18 * math.cos(a)), 0), staff, seg=8)
gem = crystal("Gem", 0.12, 0.5, MAT["crystal"], (0, 0, 1.5), parent=staff)
arm_l = empty("ArmL", (-0.32, 0, 1.34), root)
cone("SleeveL", 0.1, 0.2, 0.64, MAT["robe"], (-0.12, -0.05, -0.26), (R(10), R(28), 0), arm_l)
torus("CuffL", 0.15, 0.05, MAT["fur"], (-0.22, -0.09, -0.5), arm_l)
sphere("HandL", 0.085, MAT["skin"], (-0.26, -0.1, -0.55), parent=arm_l)
# A little swirl of frost over his open hand.
frost = empty("Frost", (-0.3, -0.16, -0.72), arm_l)
for i in range(3):
    a = i * math.tau / 3
    crystal("Frost%d" % i, 0.035, 0.18, MAT["crystal"], (math.cos(a) * 0.1, math.sin(a) * 0.1, 0), (0, R(90), a), frost)

# --- Shards floating around him ---------------------------------------------------------
shards = []
for i, (p, rz) in enumerate((((-0.82, -0.1, 1.1), 20), ((0.86, 0.1, 1.85), -30), ((-0.66, 0.15, 2.15), 35), ((0.78, -0.15, 0.55), -15))):
    shards.append(crystal("Shard%d" % i, 0.07, 0.32, MAT["ice"], p, (0, R(rz), 0)))

# --- Render setup -----------------------------------------------------------------
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
cam.data.type = "ORTHO"
cam.data.ortho_scale = 3.95
cam.location = (0.9, -6.0, 1.74)
cam.rotation_euler = (R(90), 0, R(8.5))
scene.camera = cam
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 4.0
sun.rotation_euler = (R(55), R(-25), R(-35))
scene.collection.objects.link(sun)
world = bpy.data.worlds.new("W")
world.color = (0.35, 0.38, 0.45)
scene.world = world
for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        continue
scene.render.film_transparent = True
scene.render.resolution_x = W
scene.render.resolution_y = H
scene.view_settings.view_transform = "Standard"
scene.render.use_freestyle = True
scene.render.line_thickness_mode = "ABSOLUTE"
scene.render.line_thickness = 3.2
fs = scene.view_layers[0].freestyle_settings
lineset = fs.linesets[0] if len(fs.linesets) > 0 else fs.linesets.new("Ink")
if lineset.linestyle is None:
    lineset.linestyle = bpy.data.linestyles.new("Ink")
lineset.linestyle.color = (0.06, 0.1, 0.24)
lineset.linestyle.thickness = 3.2
lineset.select_by_visibility = True
lineset.select_silhouette = True
lineset.select_border = True
lineset.select_crease = False


def glow(strength):
    MAT["crystal"].node_tree.nodes["Emission"].inputs["Strength"].default_value = strength


def set_staff_world(rot):
    """Puts the staff in the right hand with a fixed rotation in the world."""
    bpy.context.view_layer.update()
    at = hand_r.matrix_world.translation.copy()
    staff.matrix_world = Matrix.Translation(at) @ rot.to_4x4()


def pose(name):
    root.rotation_euler = (0, 0, 0)
    head.rotation_euler = (0, 0, 0)
    arm_r.rotation_euler = (0, 0, 0)
    arm_l.rotation_euler = (0, 0, 0)
    staff.matrix_parent_inverse = Matrix.Identity(4)
    staff.location = (0.26, -0.1, -0.55)
    staff.rotation_euler = (0, 0, 0)
    for e in eyes:
        e.scale = (1, 1, 1)
    MAT["eye"].node_tree.nodes["Emission"].inputs["Strength"].default_value = 1.8
    glow(3.0)
    if name == "cast":
        # Staff thrust up and forward, other hand flung out, crystal blazing.
        arm_r.rotation_euler = (R(-55), R(-20), 0)
        staff.rotation_euler = (R(40), 0, 0)
        arm_l.rotation_euler = (R(-40), R(70), 0)
        head.rotation_euler = (R(6), 0, 0)
        glow(6.0)
    elif name == "raise":
        # Both arms up, staff held high to the sky: something big is coming.
        arm_r.rotation_euler = (R(-168), R(-8), 0)
        arm_l.rotation_euler = (R(-150), R(25), 0)
        head.rotation_euler = (R(-10), 0, 0)
        set_staff_world(Matrix.Rotation(R(-6), 3, "Y"))
        glow(7.0)
        MAT["eye"].node_tree.nodes["Emission"].inputs["Strength"].default_value = 2.6
    elif name == "slam":
        # Staff driven point-down into the ice in front of him, free hand thrown wide.
        arm_r.rotation_euler = (R(-90), R(-12), 0)
        arm_l.rotation_euler = (R(-20), R(75), 0)
        head.rotation_euler = (R(12), 0, 0)
        set_staff_world(Matrix.Rotation(R(180), 3, "X"))
        glow(6.0)
    elif name == "hurt":
        root.rotation_euler = (R(10), R(-8), 0)
        head.rotation_euler = (R(14), R(10), 0)
        arm_l.rotation_euler = (R(-35), R(40), 0)
        arm_r.rotation_euler = (R(20), 0, 0)
        for e in eyes:
            e.scale = (0.9, 1.0, 2.6)
        glow(1.2)
        MAT["eye"].node_tree.nodes["Emission"].inputs["Strength"].default_value = 1.5
    bpy.context.view_layer.update()
    gp = gem.matrix_world @ Vector((0, 0, 0.06))
    uv = world_to_camera_view(scene, cam, gp)
    print("anchor %s %d %d" % (name, round(uv.x * W), round((1.0 - uv.y) * H)))
    scene.render.filepath = os.path.join(OUT, "ice_%s.png" % name)
    bpy.ops.render.render(write_still=True)
    print("rendered", scene.render.filepath)


for p in ("idle", "cast", "raise", "slam", "hurt"):
    pose(p)
