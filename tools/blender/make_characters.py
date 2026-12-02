"""Builds the playable characters (besides Inky, see make_models.py) as .glb files.

Run (no Blender window needed):
  E:\\blender\\blender.exe --background --factory-startup --python tools/blender/make_characters.py -- out=assets/models preview=<png>

Each character shares Inky's parts and names, so the game animates them the same way:
  Body, EyeL/EyeR (+ PupilL/PupilR, ShineL/ShineR), Mouth, CheekL/CheekR, Scarf, ScarfTail,
  FootL/FootR - under a root empty called "Inky".
Extra parts are named for how the game animates them:
  Flame*  flicker (fire)        Crystal*  shimmer       Wave*  sway from its base
  Bolt*   crackle               OrbitPivot  spins (with its children)    Glow* glow only
Front is -Y in Blender (+Z in Godot). Colours here are only for the preview; the game paints
its own cartoon materials (game/characters.gd).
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
ONLY = [s for s in opts.get("only", "").split(",") if s]
os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def lin(hexstr):
    h = hexstr.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


_mats = {}


def mat(hexstr, emit=0.0):
    key = (hexstr, emit)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new("M" + hexstr)
    m.use_nodes = True
    rgb = lin(hexstr)
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.4
    if emit > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit
    m.diffuse_color = (*rgb, 1.0)
    _mats[key] = m
    return m


def new_object(name, bm, material, parent=None, location=(0, 0, 0), smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = smooth
    me.materials.append(material)
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    if parent is not None:
        ob.parent = parent
    ob.location = location
    return ob


def empty(name, parent=None, location=(0, 0, 0)):
    ob = bpy.data.objects.new(name, None)
    scene.collection.objects.link(ob)
    if parent is not None:
        ob.parent = parent
    ob.location = location
    return ob


def lathe_bm(profile, segs=48):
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


def sphere_bm(rx, ry, rz, segs=32, rings=16):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    bmesh.ops.scale(bm, vec=(rx, ry, rz), verts=bm.verts)
    return bm


# ---------------------------------------------------------------- body shapes
# Each returns (profile for the lathe, radius-at-height function).

def teardrop(width, half_h, base_z, power=0.9):
    def r_at(z):
        c = max(-1.0, min(1.0, (z - half_h - base_z) / half_h))
        t = math.acos(c)
        return math.sin(t) * (math.sin(t / 2.0) ** power) * width
    pts = []
    rings = 64
    for i in range(rings + 1):
        t = math.pi * i / rings
        r = math.sin(t) * (math.sin(t / 2.0) ** power) * width
        pts.append((r if 0 < i < rings else 0.0, math.cos(t) * half_h + half_h + base_z))
    return pts, r_at


def blob(rx, rz, base_z):
    """A round (rx == rz) or bean-shaped body."""
    cz = base_z + rz

    def r_at(z):
        k = max(-1.0, min(1.0, (z - cz) / rz))
        return rx * math.sqrt(max(0.0, 1.0 - k * k))
    pts = []
    rings = 56
    for i in range(rings + 1):
        a = math.pi * i / rings
        r = math.sin(a) * rx
        pts.append((r if 0 < i < rings else 0.0, cz + math.cos(a) * rz))
    return pts, r_at


def smooth(ob, levels=1):
    """Rounds a part off (applied on export)."""
    m = ob.modifiers.new("Smooth", "SUBSURF")
    m.levels = levels
    m.render_levels = levels
    return ob


def capsule_bm(r, half, segs=24, rings=12):
    """A rounded stick along Z, centred on the origin."""
    bm = sphere_bm(r, r, r, segs, rings)
    for v in bm.verts:
        v.co.z += half if v.co.z > 0 else -half
    return bm


def face_and_body(root, body, r_at, body_col, feet_col, eye_z=0.66, cheek_z=0.47, mouth_z=0.5,
                  scarf_z=0.3, foot_x=0.19, cheek_col="#ff8fb1", iris="#3a2a6a", brow="#2a2148",
                  arm_z=0.42, feet=True, brow_tilt=0.12):
    """Body (a bmesh or a lathe profile), big glossy eyes with an iris and two sparkles,
    eyebrows, cheeks, a smile, a scarf, stubby arms and feet - the shared body plan."""
    bm_body = lathe_bm(body, 64) if isinstance(body, list) else body
    new_object("Body", bm_body, mat(body_col), root)
    for side, sx in (("L", -1), ("R", 1)):
        x = 0.2 * sx
        r = r_at(eye_z)
        y = -math.sqrt(max(0.0, r * r - x * x)) + 0.06
        eye = new_object("Eye" + side, sphere_bm(0.155, 0.1, 0.195, 40, 20), mat("#ffffff"), root, (x, y, eye_z))
        new_object("Iris" + side, sphere_bm(0.105, 0.04, 0.125, 32, 16), mat(iris), eye, (0.0, -0.07, -0.015))
        new_object("Pupil" + side, sphere_bm(0.062, 0.03, 0.074, 24, 12), mat("#140f24"), eye, (0.0, -0.093, -0.015))
        new_object("Shine" + side, sphere_bm(0.036, 0.015, 0.036, 12, 8), mat("#ffffff"), eye, (-0.035, -0.122, 0.045))
        new_object("ShineSmall" + side, sphere_bm(0.016, 0.01, 0.016, 10, 6), mat("#ffffff"), eye, (0.04, -0.118, -0.05))
        # Eyebrow: a little rounded stick above the eye.
        bz = eye_z + 0.235
        br = r_at(bz)
        by = -math.sqrt(max(0.0, br * br - x * x)) + 0.02
        b = new_object("Brow" + side, capsule_bm(0.022, 0.05, 16, 8), mat(brow), root, (x * 1.05, by, bz))
        b.rotation_euler = (0.0, math.pi / 2 + sx * brow_tilt, 0.0)
        cr = r_at(cheek_z)
        cx = 0.34 * sx
        cy = -math.sqrt(max(0.0, cr * cr - cx * cx)) + 0.01
        cheek = smooth(new_object("Cheek" + side, sphere_bm(0.075, 0.02, 0.045, 16, 8), mat(cheek_col), root,
                                  (cx, cy, cheek_z)))
        cheek.rotation_euler = (0.0, 0.0, -0.55 * sx)
        # Arm: a pivot at the shoulder (the game swings it) holding a rounded nub.
        ar = r_at(arm_z)
        arm = empty("Arm" + side, root, (sx * (ar - 0.04), 0.02, arm_z))
        nub = smooth(new_object("ArmMesh" + side, capsule_bm(0.075, 0.07), mat(body_col), arm, (sx * 0.08, 0.0, -0.1)))
        nub.rotation_euler = (0.0, sx * 0.75, 0.0)
    # Smile: the lower half of a small torus.
    bm = bmesh.new()
    maj, mnr, segs, rs = 0.075, 0.02, 24, 10
    grid = []
    for i in range(segs // 2 + 1):
        a = math.pi + math.pi * i / (segs // 2)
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
    new_object("Mouth", bm, mat("#1b1b2f"), root, (0.0, -r_at(mouth_z) + 0.005, mouth_z))
    # Scarf.
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, segments=64, radius1=r_at(scarf_z - 0.07) + 0.05,
                          radius2=r_at(scarf_z + 0.07) + 0.05, depth=0.16)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.05)
    scarf = smooth(new_object("Scarf", bm, mat("#ff6a3d"), root, (0.0, 0.0, scarf_z)))
    scarf.rotation_euler = (0.08, 0.0, 0.0)
    bm = bmesh.new()
    n = 11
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
    tail = smooth(new_object("ScarfTail", bm, mat("#ff6a3d"), root, (r_at(scarf_z) - 0.02, 0.08, scarf_z + 0.05)))
    tail.rotation_euler = (0.25, -0.65, 0.2)
    if feet:
        for side, sx in (("L", -1), ("R", 1)):
            smooth(new_object("Foot" + side, sphere_bm(0.15, 0.19, 0.085), mat(feet_col), root, (foot_x * sx, -0.07, 0.07)))


def flame(name, parent, loc, width, height, col, tilt=(0, 0), emit=1.5):
    """A flame tongue: a teardrop pointing up, origin at its base (so it flickers from there)."""
    pts, _ = teardrop(width, height * 0.5, 0.0, 1.4)
    ob = new_object(name, lathe_bm(pts, 24), mat(col, emit), parent, loc)
    ob.rotation_euler = (tilt[0], tilt[1], 0.0)
    return ob


def crystal(name, parent, loc, w, h, col, tilt=(0, 0)):
    pts = [(0.0, 0.0), (w, h * 0.22), (w * 0.9, h * 0.7), (0.0, h)]
    ob = new_object(name, lathe_bm(pts, 6), mat(col, 0.4), parent, loc, smooth=False)
    ob.rotation_euler = (tilt[0], tilt[1], 0.0)
    return ob


def prism(name, parent, loc, poly, depth, col, emit=0.0):
    """A flat shape (points in X/Z) given thickness along Y."""
    bm = bmesh.new()
    front = [bm.verts.new((x, -depth / 2, z)) for x, z in poly]
    back = [bm.verts.new((x, depth / 2, z)) for x, z in poly]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(poly)
    for i in range(n):
        bm.faces.new((front[i], front[(i + 1) % n], back[(i + 1) % n], back[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_object(name, bm, mat(col, emit), parent, loc, smooth=False)


def star_points(r_out, r_in, n=5):
    pts = []
    for i in range(n * 2):
        a = math.pi / 2 + math.pi * i / n
        r = r_out if i % 2 == 0 else r_in
        pts.append((math.cos(a) * r, math.sin(a) * r))
    return pts


# ---------------------------------------------------------------- the characters

def make_blaze(root):
    pts, r_at = teardrop(0.72, 0.57, 0.08)
    face_and_body(root, pts, r_at, "#ff6a2a", "#b8361a", cheek_col="#ffd23f", iris="#c2410c", brow="#7a1f0a", brow_tilt=-0.25)
    flame("FlameA", root, (0.0, 0.04, 0.86), 0.36, 0.9, "#ffb03a", (0.1, 0.0))
    flame("FlameB", root, (-0.26, 0.08, 0.74), 0.26, 0.6, "#ff7a1f", (0.12, -0.5))
    flame("FlameC", root, (0.27, 0.08, 0.72), 0.24, 0.55, "#ff7a1f", (0.12, 0.55))
    flame("FlameCore", root, (0.0, -0.14, 0.9), 0.2, 0.55, "#ffe36b", (0.2, 0.0), 2.5)


def make_frost(root):
    pts, r_at = blob(0.66, 0.6, 0.08)
    face_and_body(root, pts, r_at, "#eaf6ff", "#8ab4ff", eye_z=0.72, cheek_z=0.52, mouth_z=0.55,
                  foot_x=0.22, cheek_col="#9fd8ff", iris="#3f8fe0", brow="#6a9ad0", arm_z=0.48)
    crown = empty("Crown", root, (0.0, 0.0, 1.2))
    crystal("Crystal1", crown, (0.0, 0.0, 0.0), 0.13, 0.62, "#9fe3ff")
    for i, a in enumerate([-0.95, -0.45, 0.45, 0.95]):
        x = math.sin(a) * 0.3
        y = -math.cos(a) * 0.1 + 0.04
        crystal("Crystal%d" % (i + 2), crown, (x, y, -0.04 - abs(a) * 0.08), 0.1, 0.46 - abs(a) * 0.1,
                "#cdefff", (0.0, a * 0.7))


def make_sprout(root):
    pts, r_at = blob(0.6, 0.66, 0.08)
    face_and_body(root, pts, r_at, "#7ad94f", "#3f8a3a", eye_z=0.78, cheek_z=0.56, mouth_z=0.6, cheek_col="#ffb3c9",
                  iris="#5a3a1a", brow="#2f5a1a", arm_z=0.5)
    sway = empty("WaveSprout", root, (0.0, 0.0, 1.36))
    stem = lathe_bm([(0.0, 0.0), (0.035, 0.0), (0.03, 0.24), (0.0, 0.24)], 12)
    new_object("SproutStem", stem, mat("#3f8a3a"), sway)
    for side, sx in (("L", -1), ("R", 1)):
        leaf = new_object("Leaf" + side, sphere_bm(0.22, 0.04, 0.1), mat("#56c23a"), sway, (sx * 0.19, 0.0, 0.25))
        leaf.rotation_euler = (0.0, sx * 0.45, 0.0)
    new_object("Bud", sphere_bm(0.06, 0.06, 0.06, 16, 8), mat("#ffd23f"), sway, (0.0, 0.0, 0.27))


def make_splash(root):
    pts, r_at = blob(0.66, 0.6, 0.08)
    face_and_body(root, pts, r_at, "#3fc8ff", "#1f7fc8", eye_z=0.72, cheek_z=0.52, mouth_z=0.55,
                  foot_x=0.22, cheek_col="#ff9fc8", iris="#1f5fa8", brow="#1a4f8a", arm_z=0.48)
    crest = empty("WaveCrest", root, (0.0, 0.05, 1.12))
    # A curling wave: shrinking blobs along a curl.
    for i in range(8):
        f = i / 7.0
        a = f * 3.2
        r = 0.24 * (1.0 - 0.72 * f)
        new_object("Curl%d" % i, sphere_bm(r, r, r, 20, 10), mat("#8fe0ff" if i % 2 else "#5fd0ff"), crest,
                   (math.sin(a) * 0.3 - 0.08, 0.0, (1 - math.cos(a)) * 0.28))
    new_object("GlowDrop", sphere_bm(0.08, 0.08, 0.1, 16, 8), mat("#ffffff", 0.5), crest, (0.34, -0.04, 0.62))


def make_volt(root):
    pts, r_at = teardrop(0.7, 0.6, 0.08)
    face_and_body(root, pts, r_at, "#ffd23f", "#c98a12", cheek_col="#7fd6ff", iris="#2f7fd0", brow="#8a5a0a", brow_tilt=-0.3)
    bolt = [(-0.05, 0.0), (0.06, 0.0), (0.0, 0.18), (0.13, 0.18), (-0.06, 0.62), (0.0, 0.3), (-0.12, 0.3)]
    prism("BoltZap", root, (0.0, 0.0, 1.12), bolt, 0.08, "#fff3a0", 1.8)
    for side, sx in (("L", -1), ("R", 1)):
        new_object("GlowCheek" + side, sphere_bm(0.05, 0.02, 0.05, 12, 8), mat("#7fd6ff", 1.0), root,
                   (0.42 * sx, -0.42, 0.45))


def make_nova(root):
    pts, r_at = blob(0.64, 0.62, 0.08)
    face_and_body(root, pts, r_at, "#8a4fe0", "#4b2a8a", eye_z=0.72, cheek_z=0.52, mouth_z=0.55,
                  foot_x=0.22, cheek_col="#ff8fe0", iris="#d0a030", brow="#3a1a6a", arm_z=0.48)
    star = prism("GlowStar", root, (0.0, 0.0, 1.38), star_points(0.3, 0.13), 0.12, "#ffd86b", 1.4)
    star.rotation_euler = (0.0, 0.2, 0.0)
    pivot = empty("OrbitPivot", root, (0.0, 0.0, 0.72))
    planet = new_object("OrbitPlanet", sphere_bm(0.12, 0.12, 0.12, 20, 10), mat("#5fd0ff", 0.3), pivot, (0.98, 0.0, 0.12))
    bm = bmesh.new()
    segs, rs, R, rr = 32, 6, 0.2, 0.018
    grid = []
    for i in range(segs):
        a = 2 * math.pi * i / segs
        ring = []
        for j in range(rs):
            b = 2 * math.pi * j / rs
            ring.append(bm.verts.new(((R + rr * math.cos(b)) * math.cos(a), (R + rr * math.cos(b)) * math.sin(a), rr * math.sin(b))))
        grid.append(ring)
    for i in range(segs):
        for j in range(rs):
            a, b = grid[i], grid[(i + 1) % segs]
            bm.faces.new((a[j], a[(j + 1) % rs], b[(j + 1) % rs], b[j]))
    ring_ob = new_object("OrbitRing", bm, mat("#ffd86b"), planet)
    ring_ob.rotation_euler = (0.5, 0.3, 0.0)
    new_object("OrbitMoon", sphere_bm(0.06, 0.06, 0.06, 12, 8), mat("#ff8fe0", 0.3), pivot, (-0.92, 0.1, -0.08))


def make_inky(root):
    pts, r_at = teardrop(0.70, 0.62, 0.08)
    face_and_body(root, pts, r_at, "#3a7bf0", "#1d3f8f", iris="#1d3f8f", brow="#1b1b2f")


def make_rocky(root):
    pts, r_at = blob(0.76, 0.52, 0.08)
    face_and_body(root, pts, r_at, "#b8a48c", "#7a6a58", eye_z=0.66, cheek_z=0.46, mouth_z=0.5, scarf_z=0.28,
                  foot_x=0.26, cheek_col="#ff9f8a", iris="#5a3a1a", brow="#4a3a2a", arm_z=0.42, brow_tilt=0.2)
    for i, (x, z, r) in enumerate([(-0.45, 0.85, 0.07), (0.5, 0.78, 0.06), (0.28, 1.0, 0.05), (-0.2, 1.05, 0.045),
                                   (0.62, 0.55, 0.05)]):
        y = -math.sqrt(max(0.0, r_at(z) ** 2 - x * x)) + 0.02
        new_object("Spot%d" % i, sphere_bm(r, 0.02, r * 0.8, 12, 6), mat("#8a7a66"), root, (x, y, z))
    cactus = empty("WaveCactus", root, (0.08, 0.05, 1.08))
    smooth(new_object("CactusBody", capsule_bm(0.075, 0.12), mat("#4fb36b"), cactus, (0.0, 0.0, 0.17)))
    arm = smooth(new_object("CactusArm", capsule_bm(0.045, 0.05), mat("#4fb36b"), cactus, (0.1, 0.0, 0.2)))
    arm.rotation_euler = (0.0, 0.5, 0.0)
    flower = empty("FlowerTop", cactus, (0.0, 0.0, 0.38))
    for k in range(5):
        a = 2 * math.pi * k / 5
        new_object("Petal%d" % k, sphere_bm(0.055, 0.025, 0.035, 12, 6), mat("#ff6fae"), flower,
                   (math.cos(a) * 0.055, math.sin(a) * 0.055, 0.0))
    new_object("FlowerHeart", sphere_bm(0.035, 0.035, 0.03, 12, 6), mat("#ffd23f"), flower, (0, 0, 0.012))


def make_shelly(root):
    pts, r_at = blob(0.62, 0.6, 0.08)
    shell = smooth(new_object("ShellBack", sphere_bm(0.7, 0.36, 0.6, 40, 20), mat("#e0a96a"), root, (0.0, 0.36, 0.72)))
    shell.rotation_euler = (-0.25, 0.0, 0.0)
    for k, (x, z) in enumerate([(0.0, 0.95), (-0.28, 0.72), (0.28, 0.72), (0.0, 0.5), (-0.2, 1.08), (0.2, 1.08)]):
        new_object("ShellPlate%d" % k, sphere_bm(0.15, 0.07, 0.13, 16, 8), mat("#b8783a"), root, (x * 1.15, 0.7, z))
    face_and_body(root, pts, r_at, "#3fbfa8", "#1f7f70", eye_z=0.72, cheek_z=0.52, mouth_z=0.55,
                  foot_x=0.22, cheek_col="#ff9fb8", iris="#1f5f8a", brow="#1a5a50", arm_z=0.48)
    new_object("GlowPearl", sphere_bm(0.07, 0.07, 0.07, 16, 8), mat("#fff6f0", 0.4), root, (0.16, 0.02, 1.27))
    clip = new_object("PearlShell", sphere_bm(0.1, 0.03, 0.08, 16, 8), mat("#ff8fb1"), root, (0.16, 0.08, 1.25))
    clip.rotation_euler = (0.4, 0.0, 0.3)


def make_gummy(root):
    pts, r_at = blob(0.66, 0.62, 0.08)
    face_and_body(root, pts, r_at, "#ff6fae", "#c8407e", eye_z=0.74, cheek_z=0.53, mouth_z=0.57,
                  foot_x=0.22, cheek_col="#ffd0e6", iris="#8a2a5a", brow="#8a2a5a", arm_z=0.48)
    cols = ["#ffd23f", "#5fd0ff", "#7ad94f", "#ffffff", "#b07cff", "#ff8a3d"]
    k = 0
    for ring_z, count in ((1.08, 6), (1.22, 4)):
        for i in range(count):
            a = 2 * math.pi * i / count + ring_z
            rr = r_at(ring_z) - 0.01
            sp = new_object("Sprinkle%d" % k, capsule_bm(0.018, 0.028, 10, 6), mat(cols[k % len(cols)]), root,
                            (math.cos(a) * rr, math.sin(a) * rr, ring_z))
            sp.rotation_euler = (a * 1.3, 1.1 + a, a)
            k += 1
    new_object("Cherry", sphere_bm(0.11, 0.11, 0.1, 24, 12), mat("#e8364f", 0.15), root, (0.0, 0.02, 1.36))
    stem = new_object("CherryStem", capsule_bm(0.015, 0.08, 8, 6), mat("#4a7a2a"), root, (0.04, 0.02, 1.5))
    stem.rotation_euler = (0.0, 0.4, 0.0)


def make_cog(root):
    pts, r_at = teardrop(0.7, 0.6, 0.08)
    face_and_body(root, pts, r_at, "#d9a441", "#8a6a2e", cheek_col="#ff9f6a", iris="#2f8a8a", brow="#5a4a2a")
    for i, z in enumerate([0.55, 0.7, 0.85]):
        for sx in (-1, 1):
            x = sx * (r_at(z) - 0.01)
            new_object("Rivet%d%s" % (i, "L" if sx < 0 else "R"), sphere_bm(0.03, 0.03, 0.03, 10, 6), mat("#8a6a2e"),
                       root, (x, -0.06, z))
    post = new_object("GearPost", capsule_bm(0.03, 0.05, 10, 6), mat("#8a6a2e"), root, (0.0, 0.0, 1.27))
    gear = empty("GearTop", root, (0.0, 0.0, 1.38))
    gear.rotation_euler = (math.pi / 2, 0.0, 0.0)
    new_object("GearDisc", lathe_bm([(0.0, -0.035), (0.17, -0.035), (0.17, 0.035), (0.0, 0.035)], 32), mat("#c0c4cc"),
               gear, (0, 0, 0), smooth=False)
    for k in range(10):
        a = 2 * math.pi * k / 10
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(0.06, 0.06, 0.07), verts=bm.verts)
        tooth = new_object("GearTooth%d" % k, bm, mat("#c0c4cc"), gear, (math.cos(a) * 0.19, math.sin(a) * 0.19, 0.0),
                           smooth=False)
        tooth.rotation_euler = (0.0, 0.0, a)
    new_object("GearHub", lathe_bm([(0.0, -0.05), (0.05, -0.05), (0.05, 0.05), (0.0, 0.05)], 16), mat("#8a6a2e"), gear)
    ant = new_object("Antenna", capsule_bm(0.014, 0.12, 8, 6), mat("#8a6a2e"), root, (0.34, 0.05, 1.05))
    ant.rotation_euler = (0.0, 0.35, 0.0)
    new_object("GlowBulb", sphere_bm(0.05, 0.05, 0.05, 16, 8), mat("#7fe0ff", 1.0), root, (0.43, 0.05, 1.24))


def cloud_bm():
    bm = bmesh.new()
    for (x, y, z, r) in [(0.0, 0.0, 0.66, 0.56), (-0.46, 0.05, 0.5, 0.36), (0.46, 0.05, 0.5, 0.36),
                         (-0.27, 0.05, 1.0, 0.33), (0.27, 0.05, 1.0, 0.33), (0.0, 0.08, 1.08, 0.36),
                         (-0.2, 0.15, 0.3, 0.32), (0.2, 0.15, 0.3, 0.32)]:
        tmp = sphere_bm(r, r, r, 32, 16)
        tmp.verts.ensure_lookup_table()
        me = bpy.data.meshes.new("tmp")
        tmp.to_mesh(me)
        tmp.free()
        for v in me.vertices:
            v.co.x += x
            v.co.y += y
            v.co.z += z
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    return bm


def make_nimbus(root):
    _, r_at = blob(0.56, 0.56, 0.1)
    face_and_body(root, cloud_bm(), r_at, "#e6ecf5", "#8a96b8", eye_z=0.7, cheek_z=0.52, mouth_z=0.55,
                  foot_x=0.22, cheek_col="#b8c8ff", iris="#4a5a9a", brow="#5a6a8a", arm_z=0.5, brow_tilt=-0.15)
    new_object("GlowBolt", lathe_bm([(0.0, 0.0), (0.04, 0.05), (0.0, 0.18)], 6), mat("#ffe14d", 1.2), root, (0.5, 0.1, 0.12),
               smooth=False)


def ghost_body():
    pts = []
    rings = 56
    for i in range(rings + 1):
        f = i / rings
        if f < 0.55:
            a = (f / 0.55) * (math.pi * 0.5)
            pts.append((math.sin(a) * 0.62 if i > 0 else 0.0, 0.72 + math.cos(a) * 0.62))
        else:
            g = (f - 0.55) / 0.45
            pts.append((0.62 + 0.08 * g * g, 0.72 - g * 0.62))
    pts.append((0.0, 0.2))
    bm = lathe_bm(pts, 64)
    for v in bm.verts:
        if v.co.z < 0.3 and (v.co.x * v.co.x + v.co.y * v.co.y) > 0.3:
            ang = math.atan2(v.co.y, v.co.x)
            v.co.z += 0.06 * math.sin(ang * 6.0)
    return bm


def make_boo(root):
    def r_at(z):
        if z >= 0.72:
            k = max(-1.0, min(1.0, (z - 0.72) / 0.62))
            return 0.62 * math.sqrt(max(0.0, 1.0 - k * k))
        return 0.62
    face_and_body(root, ghost_body(), r_at, "#f4f0ff", "#c9b8ff", eye_z=0.8, cheek_z=0.6, mouth_z=0.62, scarf_z=0.36,
                  cheek_col="#ffb3d1", iris="#6a4ab8", brow="#8a7ab8", arm_z=0.55, feet=False, brow_tilt=-0.2)


CHARS = {"inky": make_inky, "blaze": make_blaze, "frost": make_frost, "sprout": make_sprout, "splash": make_splash,
         "volt": make_volt, "nova": make_nova, "rocky": make_rocky, "shelly": make_shelly, "gummy": make_gummy,
         "cog": make_cog, "nimbus": make_nimbus, "boo": make_boo}


def export(path, root):
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    for c in root.children_recursive:
        c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True)
    print("exported", path)


roots = []
for i, (cid, fn) in enumerate(CHARS.items()):
    if ONLY and cid not in ONLY:
        continue
    root = empty("Inky")
    fn(root)
    export(os.path.join(OUT, "char_%s.glb" % cid), root)
    root.location = (i * 1.9, 0.0, 0.0)
    roots.append(root)

# ---------------------------------------------------------------- preview render
if PREVIEW and roots:
    n = len(roots)
    cx = (roots[0].location.x + roots[-1].location.x) / 2
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 1.9 * n + 0.6
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (cx, -8.0, 1.0)
    cam.rotation_euler = (math.radians(88), 0.0, 0.0)
    scene.camera = cam
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(50), math.radians(-20), math.radians(-30))
    scene.collection.objects.link(sun)
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.85, 0.82, 0.95, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in
        bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
    scene.render.resolution_x = 260 * n
    scene.render.resolution_y = 380
    scene.render.filepath = os.path.abspath(PREVIEW)
    bpy.ops.render.render(write_still=True)
    print("preview", PREVIEW)
