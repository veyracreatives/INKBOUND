"""Renders the main menu's pop-up storybook: an open book with a grassy cliff on the left
page (where 3D Inky stands in the game), a teal ink road swooping across to the ink-pot
house on the right page, and pop-up cards of clouds, a sun and far hills behind.

The camera here matches the game's menu camera, so the 3D Inky can be placed on the cliff:
menu_book.json stores the camera, the crop of the render inside the full frame, where Inky
stands, and animated spots (sparkles, butterflies, lit windows, the road's path).

Run (no Blender window needed):
  E:\\blender\\blender.exe --background --factory-startup --python tools/blender/make_menu_book.py -- out=assets/menu
"""
import json
import math
import os
import random
import sys

import bmesh
import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_houses as hk  # noqa: E402  (shared toon materials, primitives and the ink-pot house)

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opts = dict(a.split("=", 1) for a in argv if "=" in a)
OUT = os.path.abspath(opts.get("out", "assets/menu"))
os.makedirs(OUT, exist_ok=True)

FRAME = (1080, 2400)          # full frame (portrait); the game maps its width to the screen width
FOV = 30.0                    # horizontal field of view, same as the game's Camera3D
CAM_POS = Vector((0.0, -11.8, 5.4))
CAM_TARGET = Vector((0.0, 0.35, -0.25))
PAGE_Z = 0.36                 # height of the page surface (away from the spine)
CLIFF_TOP = 1.25
INKY_SPOT = Vector((-1.5, -0.6, CLIFF_TOP + 0.02))

scene = hk.scene
cam = hk.cam
cam.data.type = "PERSP"
cam.data.sensor_fit = "HORIZONTAL"
cam.data.angle = math.radians(FOV)
cam.location = CAM_POS
cam.rotation_euler = (CAM_TARGET - CAM_POS).to_track_quat("-Z", "Y").to_euler()
scene.render.resolution_x, scene.render.resolution_y = FRAME
hk.sun.rotation_euler = (math.radians(48), math.radians(-30), math.radians(-28))

part, empty, toon, mesh_object = hk.part, hk.empty, hk.toon, hk.mesh_object
bm_sphere, bm_cone, bm_box, bm_prism = hk.bm_sphere, hk.bm_cone, hk.bm_box, hk.bm_prism


def page_profile(sign):
    """(x, z) outline of one page stack, from the spine outwards: dips into the gutter,
    rises, then curls up a little at the outer edge."""
    pts = []
    n = 26
    for i in range(n + 1):
        u = i / n
        x = sign * (0.07 + u * 3.25)
        rise = min(1.0, u / 0.16)
        rise = rise * rise * (3 - 2 * rise)
        z = 0.12 + 0.26 * rise - 0.05 * u + 0.07 * max(0.0, (u - 0.88) / 0.12) ** 2
        pts.append((x, z))
    pts.append((sign * 3.32, 0.1))
    pts.append((sign * 0.07, 0.1))
    if sign < 0:
        pts.reverse()
    return pts


def page_z(x):
    u = max(0.0, min(1.0, (abs(x) - 0.07) / 3.25))
    rise = min(1.0, u / 0.16)
    rise = rise * rise * (3 - 2 * rise)
    return 0.12 + 0.26 * rise - 0.05 * u


def book(root):
    part("Cover", bm_box(7.0, 4.1, 0.1, 0.04), "#4a3550", root, (0, 0, 0.0), smooth=False, outline=0.035)
    part("Spine", bm_box(0.3, 4.12, 0.12, 0.05), "#3a2840", root, (0, 0, 0.0), smooth=False, outline=0.0)
    for sign in (-1, 1):
        bm = bm_prism(page_profile(sign), 3.75)
        for f in bm.faces:
            f.material_index = 1 if f.normal.z > 0.55 else 0
        mats = [toon("#f6e8c8", lines=("Z", 0.03, "#dcc8a0")), toon("#fff5de")]
        mesh_object("Pages", bm, mats, smooth=False, outline=0.03, parent=root)


def cliff(root, rng):
    """A grassy pop-up cliff with lavender rock faces on the left page."""
    cx, cy = -1.95, -0.3
    n = 40
    wa = rng.uniform(0, 6.28)
    outline = []
    for k in range(n):
        t = 2 * math.pi * k / n
        r = 1.0 + 0.07 * math.sin(3 * t + wa) + 0.04 * math.sin(5 * t)
        outline.append((math.cos(t) * r * 0.98, math.sin(t) * r * 0.78))
    bm = bmesh.new()
    center = bm.verts.new((cx, cy, CLIFF_TOP + 0.03))
    inner = [bm.verts.new((cx + x * 0.86, cy + y * 0.86, CLIFF_TOP + 0.03)) for x, y in outline]
    rim = [bm.verts.new((cx + x, cy + y, CLIFF_TOP)) for x, y in outline]
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((center, inner[k], inner[k2])).material_index = 0
        bm.faces.new((inner[k], rim[k], rim[k2], inner[k2])).material_index = 1
    prev = rim
    rings = [(0.1, 0.98, 0.0, 2), (0.3, 0.93, 0.05, 3), (0.55, 0.9, 0.07, 3), (0.8, 0.94, 0.07, 3), (1.0, 1.05, 0.04, 3)]
    for frac, sc, jit, mat in rings:
        z = CLIFF_TOP - (CLIFF_TOP - PAGE_Z + 0.02) * frac
        cur = []
        for x, y in outline:
            px = cx + x * sc + rng.uniform(-jit, jit)
            py = cy + y * sc + rng.uniform(-jit, jit)
            cur.append(bm.verts.new((px, py, z + (rng.uniform(-0.05, 0.05) if frac < 1.0 else 0.0))))
        for k in range(n):
            k2 = (k + 1) % n
            bm.faces.new((prev[k], prev[k2], cur[k2], cur[k])).material_index = mat
        prev = cur
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mats = [toon("#93d66b"), toon("#6cbf52"), toon("#8a6a4a"), toon("#a497c4", lines=("Z", 0.16, "#8d80b0"))]
    mesh_object("Cliff", bm, mats, smooth=False, outline=0.03, parent=root)
    # Grass tufts hanging over the front edge.
    for k in range(n):
        x, y = outline[k]
        if y < -0.2 and k % 2 == 0:
            part("Tuft", bm_sphere(rng.uniform(0.07, 0.11), 1.2, 1, 1.4), "#6cbf52", root,
                 (cx + x * 1.0, cy + y * 1.0, CLIFF_TOP - 0.1), outline=0.012)
    # Plants on the back and left of the cliff top (Inky's spot at the front right stays clear).
    for i in range(7):
        a = math.radians(rng.uniform(95, 250))
        p = (cx + math.cos(a) * rng.uniform(0.45, 0.85), cy + math.sin(a) * rng.uniform(0.35, 0.6), CLIFF_TOP)
        part("Bush", bm_sphere(rng.uniform(0.16, 0.26), 1, 1, 0.85), rng.choice(["#58b84a", "#6fc95a"]), root,
             (p[0], p[1], p[2] + 0.08))
    hk.flower_patch(root, (cx - 0.35, cy - 0.35, CLIFF_TOP + 0.02), rng, ["#ffffff", "#ffffff", "#ffe36b"], n=7,
                    spread=0.32, stem=True)
    hk.flower_patch(root, (cx + 0.1, cy + 0.45, CLIFF_TOP + 0.02), rng, ["#ffffff", "#ff8fb1"], n=5, spread=0.25,
                    stem=True)
    fern(root, (cx - 0.75, cy + 0.35, CLIFF_TOP), rng, 1.0)
    fern(root, (-3.15, 0.4, PAGE_Z - 0.05), rng, 1.5)
    hk.fx(root, "butterfly", (cx - 0.3, cy - 0.2, CLIFF_TOP + 0.5), "#ff8fb1")


def fern(root, loc, rng, s):
    """A clump of big curved leaves."""
    f = empty("Fern", root, loc)
    for k in range(9):
        a = rng.uniform(-1.3, 1.3) + math.pi * 0.5 * (1 if k % 2 else -1) * 0.2
        tilt = rng.uniform(0.35, 0.85)
        leaf = part("Leaf", bm_sphere(0.5 * s, 0.26, 1.0, 0.06, 12, 8), rng.choice(["#4fae48", "#5cbf4a", "#6fd15a"]), f,
                    (0, 0, 0), rot=(tilt, 0, a), smooth=False, outline=0.015)
        d = Vector((math.sin(a) * math.sin(tilt) * -1, math.cos(a) * math.sin(tilt), math.cos(tilt))) * 0.42 * s
        leaf.location = (d.x * 0.4, -d.y * 0.4, d.z)


def ink_road(root, a, b, c1, c2):
    """A teal brush stroke of ink from the cliff to the house, with splashes at the start."""
    pts = []
    n = 48
    for i in range(n + 1):
        t = i / n
        p = (1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * c1 + 3 * (1 - t) * t * t * c2 + t ** 3 * b
        pts.append(p)
    for layer, (width, thick, col, glow, dz) in enumerate([(0.5, 0.06, "#23a9b8", 0.12, 0.0),
                                                           (0.14, 0.02, "#8ff0f2", 0.35, 0.045)]):
        bm = bmesh.new()
        rows = []
        for i, p in enumerate(pts):
            tan = (pts[min(i + 1, n)] - pts[max(i - 1, 0)]).normalized()
            side = tan.cross(Vector((0, 0, 1))).normalized()
            t = i / n
            taper = min(1.0, t / 0.08) * (0.75 + 0.25 * min(1.0, (1 - t) / 0.15))
            wv = width * (0.8 + 0.12 * math.sin(t * 17.0) + 0.08 * math.sin(t * 41.0)) * taper * 0.5
            up = Vector((0, 0, dz))
            off = side * (0.05 * math.sin(t * 9.0) if layer == 1 else 0.0)
            rows.append([bm.verts.new(p + up + off + side * wv), bm.verts.new(p + up + off - side * wv),
                         bm.verts.new(p + up + off - side * wv - Vector((0, 0, thick))),
                         bm.verts.new(p + up + off + side * wv - Vector((0, 0, thick)))])
        for i in range(n):
            r0, r1 = rows[i], rows[i + 1]
            for k in range(4):
                k2 = (k + 1) % 4
                bm.faces.new((r0[k], r1[k], r1[k2], r0[k2]))
        bm.faces.new(list(reversed(rows[0])))
        bm.faces.new(rows[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mesh_object("InkRoad", bm, [toon(col, glow)], smooth=True, outline=0.02 if layer == 0 else 0.0, parent=root)
    rng = random.Random(4)
    for i in range(4):
        p = a + Vector((0.25 + i * 0.16, rng.uniform(-0.45, -0.3), 0.12 + rng.uniform(0.0, 0.25)))
        part("Splash", bm_sphere(0.035 + 0.012 * (3 - i), 1, 1, 1.15), "#23a9b8", root, tuple(p), glow=0.12, outline=0.01)
    return pts


def cloud_card(root, loc, w, h, col, rng, depth=0.05):
    """A flat cut-out cloud standing up like a pop-up card (outline of a row of puffs)."""
    bumps = rng.randint(3, 5)
    circles = []
    for i in range(bumps):
        x = -w * 0.5 + w * (i + 0.5) / bumps
        r = w / bumps * rng.uniform(0.62, 0.8) * (1.0 + 0.35 * math.sin(math.pi * (i + 0.5) / bumps))
        circles.append((x, min(h - r, r * 0.9), r))
    c0 = (0.0, h * 0.25)
    pts = [(w * 0.5 + 0.05, 0.0)]
    for k in range(1, 48):
        a = math.pi * k / 48
        d = (math.cos(a), math.sin(a))
        best = 0.0
        for cx, cy, r in circles:
            ox, oy = cx - c0[0], cy - c0[1]
            bq = ox * d[0] + oy * d[1]
            disc = bq * bq - (ox * ox + oy * oy - r * r)
            if disc >= 0:
                best = max(best, bq + math.sqrt(disc))
        if best > 0:
            pts.append((c0[0] + d[0] * best, max(0.0, c0[1] + d[1] * best)))
    pts.append((-w * 0.5 - 0.05, 0.0))
    part("Cloud", bm_prism(list(reversed(pts)), depth), col, root, loc, smooth=False, outline=0.02)


def backdrop(root, rng):
    y = 1.05
    part("Sun", bm_cone(0.42, 0.42, 0.05, 32), "#ffe08a", root, (0.7, y + 0.3, 2.2), rot=(math.pi / 2, 0, 0),
         glow=0.5, outline=0.0)
    hills = [(-2.2, 0.0), (-2.2, 0.55), (-1.4, 0.9), (-0.7, 0.7), (-0.2, 1.05), (0.1, 1.05), (0.1, 1.5), (0.22, 1.5),
             (0.22, 1.75), (0.32, 1.95), (0.42, 1.75), (0.42, 1.4), (0.6, 1.4), (0.6, 1.65), (0.68, 1.8), (0.76, 1.65),
             (0.76, 1.2), (1.2, 0.95), (1.9, 1.15), (2.6, 0.75), (2.6, 0.0)]
    part("Hills", bm_prism(hills, 0.04), "#c3b3ea", root, (0.0, y + 0.45, PAGE_Z - 0.1), smooth=False, outline=0.018)
    cloud_card(root, (-2.25, y, PAGE_Z - 0.1), 2.3, 1.75, "#d6c8f6", rng)
    cloud_card(root, (2.35, y + 0.1, PAGE_Z - 0.1), 2.1, 1.55, "#d6c8f6", rng)
    cloud_card(root, (0.1, y + 0.6, PAGE_Z + 0.9), 1.6, 0.6, "#e6dcfb", rng)
    cloud_card(root, (-1.0, y + 0.7, PAGE_Z + 1.95), 1.3, 0.45, "#e6dcfb", rng)


def house(root, rng):
    loc = Vector((1.9, 0.0, page_z(1.9)))
    part("Mound", bm_sphere(1.0, 1.55, 1.15, 0.32, 28, 12), "#93d66b", root, (loc.x, loc.y, loc.z - 0.05))
    h = empty("HouseRoot", root, tuple(loc + Vector((0, 0, 0.22))), (0, 0, -0.32))
    h.scale = (0.58, 0.58, 0.58)
    hk.house_meadow(h, rng, base=False)
    bpy.context.view_layer.update()
    # Front of the stepping stones (house space) -> world: where the ink road lands.
    return h.matrix_world @ Vector((0.55, -2.25, 0.02))


def bounds_ndc(root):
    bpy.context.view_layer.update()
    xs, ys = [], []
    for ob in [root] + list(root.children_recursive):
        if ob.type != "MESH":
            continue
        mw = ob.matrix_world
        for v in ob.data.vertices:
            q = world_to_camera_view(scene, cam, mw @ v.co)
            if q.z > 0:
                xs.append(q.x)
                ys.append(q.y)
    return max(0.0, min(xs)), min(1.0, max(xs)), max(0.0, min(ys)), min(1.0, max(ys))


def ndc_top(p):
    q = world_to_camera_view(scene, cam, Vector(p))
    return [round(q.x, 5), round(1.0 - q.y, 5)]


def main():
    rng = random.Random(77)
    root = empty("MenuBook", None)
    book(root)
    cliff(root, rng)
    backdrop(root, rng)
    road_end = house(root, rng)
    a = Vector((INKY_SPOT.x + 0.42, INKY_SPOT.y - 0.05, CLIFF_TOP + 0.02))
    road = ink_road(root, a, road_end, a + Vector((1.1, -0.7, 0.55)), road_end + Vector((-1.5, -0.2, 0.2)))
    x0, x1, y0, y1 = bounds_ndc(root)
    m = 0.01
    x0, x1, y0, y1 = max(0.0, x0 - m), min(1.0, x1 + m), max(0.0, y0 - m), min(1.0, y1 + m)
    scene.render.use_border = True
    scene.render.use_crop_to_border = True
    scene.render.border_min_x, scene.render.border_max_x = x0, x1
    scene.render.border_min_y, scene.render.border_max_y = y0, y1
    hk.render(os.path.join(OUT, "menu_book.png"))

    fx = []
    for ob in root.children_recursive:
        name = ob.name
        if "_ink" in name:
            continue
        if name.startswith("FX_"):
            fx.append({"kind": name[3:].split(".")[0], "p": ndc_top(ob.matrix_world.translation),
                       "color": ob.get("color", "#ffffff")})
        elif name.startswith("Glass") and ob.type == "MESH":
            pts = [ndc_top(ob.matrix_world @ Vector(c)) for c in ob.bound_box]
            cxn = sum(q[0] for q in pts) / 8
            cyn = sum(q[1] for q in pts) / 8
            r = max(max(q[0] for q in pts) - min(q[0] for q in pts), max(q[1] for q in pts) - min(q[1] for q in pts)) / 2
            fx.append({"kind": "light", "p": [round(cxn, 5), round(cyn, 5)], "r": round(r, 5), "color": "#ffd36b"})
    data = {
        "file": "menu_book.png",
        "frame": list(FRAME),
        "crop": [round(x0, 5), round(1.0 - y1, 5), round(x1, 5), round(1.0 - y0, 5)],
        "fov": FOV,
        "camera": list(CAM_POS),
        "target": list(CAM_TARGET),
        "inky": list(INKY_SPOT),
        "fx": fx,
        "road": [ndc_top(p) for p in road[::3]],
    }
    with open(os.path.join(OUT, "menu_book.json"), "w") as f:
        json.dump(data, f, indent=1)
    print("crop", data["crop"], "fx", len(fx))


main()
