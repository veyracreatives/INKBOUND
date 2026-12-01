"""Builds Pyra, the Ember Witch (boss 2), and renders her sprites - cartoon shading with
ink outlines on a transparent background, the same look as Glacius (make_ice_wizard.py).

Run (no Blender window needed):
  E:\blender\blender.exe --background --factory-startup --python tools/blender/make_fire_witch.py -- out=assets/boss
  (optional: poses=idle,strike)

Writes fire_idle.png, fire_cast.png, fire_raise.png (staff to the sky: meteors),
fire_slam.png (staff into the rock: fire pillars), fire_summon.png (the flaming sword
forming in her hands), fire_strike.png (mid-swing) and fire_hurt.png (640x800), and
prints where the staff orb / sword tip lands in each picture ("anchor ...") for
game/bosses.gd.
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

# Warm shading: shadows go a deep plum, not cold blue.
WARM = (0.62, 0.42, 0.55)
MAT = {
    "dress": toon("Dress", "#a3243f", shade=WARM),
    "dress_dark": toon("DressDark", "#5e1430", shade=WARM),
    "corset": toon("Corset", "#2e1230", shade=WARM),
    "cape": toon("Cape", "#24102e", shade=WARM),
    "cape_in": toon("CapeIn", "#ff6a2a", 0.4, shade=WARM),
    "skin": toon("Skin", "#f6d3d8", shade=WARM),
    "hair": toon("Hair", "#e8452a", 0.15, shade=WARM),
    "hair_tip": toon("HairTip", "#ffb347", 1.2, shade=WARM),
    "lips": toon("Lips", "#c2185b", shade=WARM),
    "lash": toon("Lash", "#1a0b1e", shade=WARM),
    "eye": toon("Eye", "#ffb72e", 3.0, shade=WARM),
    "hat": toon("Hat", "#2a1236", shade=WARM),
    "band": toon("Band", "#ff7a1a", 1.5, shade=WARM),
    "gold": toon("Gold", "#ffc94a", 0.3, shade=WARM),
    "staff": toon("Staff", "#5a3424", shade=WARM),
    "orb": toon("Orb", "#ff8a1f", 3.0, shade=WARM),
    "flame": toon("Flame", "#ffd23a", 3.0, shade=WARM),
    "flame_deep": toon("FlameDeep", "#ff5a14", 2.0, shade=WARM),
    "blade": toon("Blade", "#ffe6a0", 2.6, shade=WARM),
    "rock": toon("Rock", "#3a2430", shade=WARM),
    "lava": toon("Lava", "#ff6a1a", 2.6, shade=WARM),
}


def flame(name, size, loc, parent=None, rot=(0, 0, 0)):
    """A little cartoon flame: a glowing teardrop with a hotter core."""
    e = empty(name, loc, parent)
    e.rotation_euler = rot
    sphere(name + "Out", size, MAT["flame_deep"], (0, 0, 0), (0.8, 0.8, 1.0), e)
    cone(name + "Tip", size * 0.75, 0.0, size * 2.0, MAT["flame_deep"], (0, 0, size * 1.1), parent=e, seg=12)
    sphere(name + "In", size * 0.6, MAT["flame"], (0, -size * 0.25, -size * 0.1), (0.8, 0.8, 1.0), e)
    cone(name + "InTip", size * 0.45, 0.0, size * 1.2, MAT["flame"], (0, -size * 0.25, size * 0.6), parent=e, seg=10)
    return e


# --- The volcanic rock she floats over --------------------------------------------------
crystal("Rock", 0.8, 0.36, MAT["rock"], (0, 0.05, 0.0), scale=(1, 0.7, 0.45))
for i, (x, y) in enumerate(((-0.4, -0.38), (0.25, -0.42), (0.5, -0.2), (-0.15, -0.46))):
    cone("LavaCrack%d" % i, 0.03, 0.03, 0.22, MAT["lava"], (x, y, 0.07), (R(90), 0, R(30 * i)), seg=6)

# --- Body ---------------------------------------------------------------------------------
root = empty("Witch", (0, 0, 0))
# A tattered cape behind her: dark outside, glowing ember lining, pointed hem.
cone("Cape", 0.74, 0.24, 1.55, MAT["cape"], (0, 0.42, 0.82), (R(6), 0, 0), root)
cone("CapeLining", 0.66, 0.2, 1.42, MAT["cape_in"], (0, 0.36, 0.86), (R(6), 0, 0), root)
# A flared skirt and a fitted bodice with a gold-laced corset.
cone("Skirt", 0.66, 0.2, 1.1, MAT["dress"], (0, 0, 0.58), parent=root)
for i in range(7):
    a = R(-90 + (i - 3) * 22)
    cone("SkirtPoint%d" % i, 0.1, 0.0, 0.24, MAT["dress_dark"], (math.cos(a) * 0.62, math.sin(a) * 0.62, 0.04),
         (R(180), 0, 0), root, seg=6)
cone("Bodice", 0.22, 0.27, 0.55, MAT["dress"], (0, 0, 1.3), parent=root)
cone("Corset", 0.24, 0.21, 0.32, MAT["corset"], (0, -0.01, 1.16), parent=root)
for i in range(3):
    torus("Lace%d" % i, 0.035, 0.012, MAT["gold"], (0, -0.24, 1.07 + i * 0.09), root)
sphere("Brooch", 0.06, MAT["orb"], (0, -0.24, 1.42), (1, 0.6, 1), root)
# A tall pointed collar standing up behind her head.
for s in (-1, 1):
    cone("Collar%d" % s, 0.12, 0.0, 0.36, MAT["corset"], (s * 0.22, 0.16, 1.66), (R(-14), R(s * 30), 0), root, seg=4)
for s in (-1, 1):
    sphere("Shoulder%d" % s, 0.12, MAT["dress_dark"], (s * 0.27, 0, 1.5), (1.2, 1, 0.8), root)

# --- Head -----------------------------------------------------------------------------------
head = empty("Head", (0, -0.03, 1.84), root)
sphere("Face", 0.27, MAT["skin"], (0, 0, 0), (0.95, 0.9, 1.06), head)
sphere("Chin", 0.12, MAT["skin"], (0, -0.14, -0.2), (1.0, 0.9, 0.9), head)
eyes = []
for s in (-1, 1):
    eyes.append(sphere("Eye%d" % s, 0.055, MAT["eye"], (s * 0.1, -0.24, 0.03), (1.35, 0.45, 0.85), head))
    # Long lashes flicking outward and sharp arched brows.
    for k in range(3):
        cone("Lash%d_%d" % (s, k), 0.012, 0.0, 0.08, MAT["lash"], (s * (0.12 + k * 0.03), -0.25, 0.09 - k * 0.012),
             (R(-70), R(s * (35 + k * 20)), 0), head, seg=5)
    sphere("Brow%d" % s, 0.06, MAT["lash"], (s * 0.11, -0.25, 0.14), (1.7, 0.35, 0.3), head, rot=(0, R(s * -18), 0))
cone("Nose", 0.035, 0.0, 0.11, MAT["skin"], (0, -0.29, -0.04), (R(100), 0, 0), head, seg=10)
# A sly smirk.
sphere("Lips", 0.06, MAT["lips"], (0.02, -0.25, -0.13), (1.4, 0.5, 0.5), head, rot=(0, R(-10), 0))
# Fiery hair: long locks falling behind and over her shoulders, glowing at the tips.
for i, (x, y, z, rx, ry, ln) in enumerate((
        (-0.22, 0.08, -0.15, -15, -20, 0.9), (0.22, 0.08, -0.15, -15, 20, 0.9), (-0.1, 0.18, -0.2, -8, -8, 1.05),
        (0.1, 0.18, -0.2, -8, 8, 1.05), (0.0, 0.22, -0.1, -4, 0, 1.1), (-0.27, -0.02, -0.05, -22, -32, 0.7),
        (0.27, -0.02, -0.05, -22, 32, 0.7))):
    lock = empty("Lock%d" % i, (x, y, z), head)
    lock.rotation_euler = (R(rx + 180), R(ry), 0)
    cone("Hair%d" % i, 0.11, 0.03, ln, MAT["hair"], (0, 0, ln * 0.5), parent=lock, seg=14)
    cone("HairTip%d" % i, 0.03, 0.0, 0.18, MAT["hair_tip"], (0, 0, ln + 0.08), parent=lock, seg=8)
sphere("HairTop", 0.29, MAT["hair"], (0, 0.05, 0.08), (1.0, 0.95, 0.75), head)
sphere("Fringe", 0.16, MAT["hair"], (0.09, -0.16, 0.17), (1.4, 0.5, 0.45), head, rot=(0, R(-20), 0))
# The witch's hat: a wide brim and a tall crooked cone that bends back, a glowing band.
hat = empty("Hat", (0, 0.08, 0.27), head)
hat.rotation_euler = (R(-14), R(-8), 0)
torus("Brim", 0.42, 0.045, MAT["hat"], (0, 0, 0), hat)
sphere("BrimDisc", 0.42, MAT["hat"], (0, 0, 0), (1, 1, 0.06), hat)
cone("HatLow", 0.3, 0.16, 0.55, MAT["hat"], (0, 0.02, 0.28), (R(8), 0, 0), hat)
cone("HatHigh", 0.16, 0.02, 0.62, MAT["hat"], (0, 0.2, 0.78), (R(38), 0, 0), hat)
cone("HatBand", 0.29, 0.27, 0.08, MAT["band"], (0, 0.0, 0.07), parent=hat)
sphere("HatBuckle", 0.06, MAT["gold"], (0, -0.28, 0.07), (1.2, 0.4, 1.0), hat)
flame("HatFlame", 0.06, (0, 0.42, 1.04), hat)

# --- Arms, staff and the fire sword ---------------------------------------------------
arm_r = empty("ArmR", (0.29, 0, 1.48), root)
cone("SleeveR", 0.07, 0.17, 0.62, MAT["dress_dark"], (0.1, -0.05, -0.26), (R(10), R(-26), 0), arm_r)
hand_r = sphere("HandR", 0.07, MAT["skin"], (0.22, -0.1, -0.56), parent=arm_r)
staff = empty("Staff", (0.22, -0.1, -0.56), arm_r)
cone("Pole", 0.035, 0.025, 2.0, MAT["staff"], (0, 0, 0.3), parent=staff, seg=10)
for i in range(3):
    cone("Twig%d" % i, 0.025, 0.0, 0.3, MAT["staff"], (0, 0, 1.2), (R(30 * math.cos(i * 2.1)), R(30 * math.sin(i * 2.1)), 0),
         staff, seg=6)
orb = sphere("Orb", 0.11, MAT["orb"], (0, 0, 1.38), parent=staff)
flame("OrbFlame", 0.1, (0, 0, 1.52), staff)
# The sword - hidden until she summons it.
sword = empty("Sword", (0.22, -0.1, -0.56), arm_r)
cone("Grip", 0.035, 0.035, 0.3, MAT["staff"], (0, 0, 0.0), parent=sword, seg=10)
cone("Guard", 0.06, 0.06, 0.36, MAT["gold"], (0, 0, 0.18), (0, R(90), 0), sword, seg=10)
blade = crystal("Blade", 0.08, 1.45, MAT["blade"], (0, 0, 0.82), parent=sword, sides=4, scale=(1.0, 0.25, 1.0))
for i in range(5):
    flame("BladeFlame%d" % i, 0.045 + 0.01 * (i % 2), ((-1) ** i * 0.07, 0, 0.35 + i * 0.25), sword, (0, R((-1) ** i * 25), 0))
sword_tip = empty("SwordTip", (0, 0, 1.45), sword)
arm_l = empty("ArmL", (-0.29, 0, 1.48), root)
cone("SleeveL", 0.07, 0.17, 0.62, MAT["dress_dark"], (-0.1, -0.05, -0.26), (R(10), R(26), 0), arm_l)
hand_l = sphere("HandL", 0.07, MAT["skin"], (-0.22, -0.1, -0.56), parent=arm_l)
fire_hand = flame("HandFlame", 0.12, (-0.24, -0.14, -0.7), arm_l)

# --- Embers drifting around her ---------------------------------------------------------
for i, p in enumerate(((-0.85, -0.1, 1.2), (0.9, 0.1, 1.9), (-0.7, 0.15, 2.3), (0.82, -0.15, 0.6), (-0.95, 0.0, 0.5))):
    flame("Ember%d" % i, 0.085, p)

# --- Render setup -----------------------------------------------------------------------
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
cam.data.type = "ORTHO"
cam.data.ortho_scale = 3.95
cam.location = (0.9, -6.0, 1.78)
cam.rotation_euler = (R(90), 0, R(8.5))
scene.camera = cam
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 4.0
sun.rotation_euler = (R(55), R(-25), R(-35))
scene.collection.objects.link(sun)
world = bpy.data.worlds.new("W")
world.color = (0.45, 0.35, 0.38)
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
lineset.linestyle.color = (0.16, 0.05, 0.12)
lineset.linestyle.thickness = 3.2
lineset.select_by_visibility = True
lineset.select_silhouette = True
lineset.select_border = True
lineset.select_crease = False


def show(ob, on):
    for o in [ob] + list(ob.children_recursive):
        o.hide_render = not on


def hold_world(item, rot):
    """Puts the staff or sword in her right hand with a fixed rotation in the world."""
    bpy.context.view_layer.update()
    at = hand_r.matrix_world.translation.copy()
    item.matrix_world = Matrix.Translation(at) @ rot.to_4x4()


def glow(mat, strength):
    MAT[mat].node_tree.nodes["Emission"].inputs["Strength"].default_value = strength


def pose(name):
    root.rotation_euler = (0, 0, 0)
    head.rotation_euler = (0, 0, 0)
    arm_r.rotation_euler = (0, 0, 0)
    arm_l.rotation_euler = (0, 0, 0)
    for item in (staff, sword):
        item.matrix_parent_inverse = Matrix.Identity(4)
        item.location = (0.22, -0.1, -0.56)
        item.rotation_euler = (0, 0, 0)
    for e in eyes:
        e.scale = (1, 1, 1)
    show(staff, True)
    show(sword, False)
    show(fire_hand, True)
    glow("eye", 1.8)
    glow("orb", 3.0)
    glow("blade", 2.6)
    anchor = orb
    if name == "cast":
        # Staff thrust forward, the other hand flung out with a fireball.
        arm_r.rotation_euler = (R(-55), R(-20), 0)
        staff.rotation_euler = (R(40), 0, 0)
        arm_l.rotation_euler = (R(-50), R(70), 0)
        head.rotation_euler = (R(6), R(-6), 0)
        glow("orb", 6.0)
    elif name == "raise":
        # Both arms up, the staff held high: fire is coming down from the sky.
        arm_r.rotation_euler = (R(-168), R(-8), 0)
        arm_l.rotation_euler = (R(-150), R(25), 0)
        head.rotation_euler = (R(-12), 0, 0)
        hold_world(staff, Matrix.Rotation(R(-6), 3, "Y"))
        glow("orb", 7.0)
        glow("eye", 2.6)
    elif name == "slam":
        # Staff driven down into the rock: fire pillars burst up.
        arm_r.rotation_euler = (R(-90), R(-12), 0)
        arm_l.rotation_euler = (R(-20), R(75), 0)
        head.rotation_euler = (R(12), 0, 0)
        hold_world(staff, Matrix.Rotation(R(180), 3, "X"))
        glow("orb", 6.0)
    elif name == "summon":
        # The sword forming: held upright in front of her in both hands, blazing.
        show(staff, False)
        show(sword, True)
        show(fire_hand, False)
        arm_r.rotation_euler = (R(-70), R(-35), 0)
        arm_l.rotation_euler = (R(-70), R(35), 0)
        head.rotation_euler = (R(4), 0, 0)
        hold_world(sword, Matrix.Rotation(R(-4), 3, "Y"))
        glow("blade", 4.5)
        glow("eye", 2.6)
        anchor = sword_tip
    elif name == "strike":
        # Mid-swing: the sword slashing down and across at Inky.
        show(staff, False)
        show(sword, True)
        root.rotation_euler = (R(8), 0, R(-14))
        arm_r.rotation_euler = (R(-40), R(-70), 0)
        arm_l.rotation_euler = (R(-25), R(60), 0)
        head.rotation_euler = (R(10), R(-10), 0)
        hold_world(sword, Matrix.Rotation(R(-118), 3, "Y") @ Matrix.Rotation(R(20), 3, "X"))
        glow("blade", 5.0)
        glow("eye", 2.6)
        anchor = sword_tip
    elif name == "hurt":
        root.rotation_euler = (R(10), R(-8), 0)
        head.rotation_euler = (R(14), R(10), 0)
        arm_l.rotation_euler = (R(-35), R(40), 0)
        arm_r.rotation_euler = (R(20), 0, 0)
        for e in eyes:
            e.scale = (0.9, 1.0, 2.4)
        glow("orb", 1.2)
        glow("eye", 1.4)
    bpy.context.view_layer.update()
    gp = anchor.matrix_world.translation
    uv = world_to_camera_view(scene, cam, gp)
    print("anchor %s %d %d" % (name, round(uv.x * W), round((1.0 - uv.y) * H)))
    scene.render.filepath = os.path.join(OUT, "fire_%s.png" % name)
    bpy.ops.render.render(write_still=True)
    print("rendered", scene.render.filepath)


for p in opts.get("poses", "idle,cast,raise,slam,summon,strike,hurt").split(","):
    pose(p)
