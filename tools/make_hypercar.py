# Sheru's 10 hero cars (owner's concept art 2026-12-10, art/cars_concept/): original procedural models, no real brands
# or badges. Smooth body shaped by a side profile + plan taper, then per-face two-tone / rust / hex-glow paint, neon
# strips, wings, cages, blowers, jet wings. Body paint material is "Paint" (paint shop recolours it).
# Wheels: WheelFL / WheelFR / WheelsBack (the game spins them). Front = +Y in Blender = -Z in Godot.
#   /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/make_hypercar.py [-- kind ...]
import bpy, bmesh, math, os, sys, random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/world/cars")

RUST = (0.32, 0.16, 0.08)
# L/W/roof/nose/tail/cab as before; extras:
#  paint2 + p2 ("top" centre panels | "lower" lower body | "rear" rear half sides | "hex" random mosaic | "rust" patches)
#  neon (emissive strips), rims (glowing rims), under (underglow), ride (body floor height), r (wheel radius)
#  wing size, fin (shark fin), blower, bullbar, cage, spare, turbo (twin pods), jet (wings/fins/thrusters), halo
DESIGNS = {
    # Dubey Cars showroom
    "racer":    dict(L=4.6, W=2.0, roof=1.32, nose=0.86, tail=0.9, cab=(0.38, 0.72), paint=RUST, metal=0.35, rough=0.85,
                     paint2=(0.22, 0.2, 0.18), p2="rust", accent=(0.1, 0.09, 0.08), spoiler="wing", blower=True, bullbar=True,
                     r=0.44, tw=0.38, ride=0.42, pipes=True),
    "bijli":    dict(L=4.6, W=2.1, roof=1.12, nose=0.55, tail=0.92, cab=(0.33, 0.62), paint=(0.35, 0.85, 0.05), metal=0.4,
                     rough=0.25, paint2=(0.015, 0.015, 0.018), p2="top", accent=(0.012, 0.012, 0.014), spoiler="wing",
                     wedge=True, rims=(0.3, 1.0, 0.1), turbo=True, neon=(0.8, 1.0, 0.9)),
    "hyper":    dict(L=4.5, W=2.0, roof=1.08, nose=0.42, tail=0.9, cab=(0.34, 0.64), paint=(0.55, 0.05, 0.6), metal=0.5,
                     rough=0.2, paint2=(0.85, 0.1, 0.55), p2="lower", accent=(0.06, 0.02, 0.07), spoiler="wing", wedge=True,
                     neon=(0.85, 1.0, 0.0), under=(0.9, 0.1, 1.0)),
    "rajav12":  dict(L=4.8, W=2.08, roof=1.14, nose=0.6, tail=0.98, cab=(0.32, 0.68), paint=(0.78, 0.8, 0.84), metal=0.55,
                     rough=0.22, paint2=(0.04, 0.07, 0.18), p2="top", accent=(0.02, 0.02, 0.03), spoiler="lip"),
    "sherx":    dict(L=4.7, W=2.05, roof=1.0, nose=0.4, tail=0.92, cab=(0.36, 0.6), paint=(0.95, 0.94, 0.9), metal=0.2,
                     rough=0.15, paint2=(1.0, 0.68, 0.18), p2="rear", accent=(0.02, 0.02, 0.025), spoiler="wing", wedge=True,
                     halo=True, fin=True, neon=(1.0, 0.95, 0.85)),
    "toofansv": dict(L=4.9, W=2.1, roof=1.08, nose=0.36, tail=0.95, cab=(0.3, 0.58), paint=(0.02, 0.02, 0.025), metal=0.3,
                     rough=0.35, paint2=(0.75, 0.02, 0.02), p2="rear", accent=(0.012, 0.012, 0.014), spoiler="wing",
                     wedge=True, fin=True, neon=(1.0, 1.0, 1.0)),
    "vajra":    dict(L=4.75, W=2.12, roof=1.1, nose=0.42, tail=0.98, cab=(0.34, 0.64), paint=(0.15, 0.45, 0.85), metal=0.8,
                     rough=0.15, paint2=(0.45, 0.12, 0.7), p2="lower", accent=(0.02, 0.02, 0.04), spoiler="wing", wedge=True,
                     neon=(0.1, 0.9, 1.0), rims=(0.9, 0.2, 1.0)),
    # hidden cars (found under covers around the city)
    "sonesher": dict(L=4.8, W=2.12, roof=1.1, nose=0.45, tail=0.96, cab=(0.35, 0.63), paint=(0.16, 0.05, 0.24), metal=0.6,
                     rough=0.2, paint2=(1.0, 0.28, 0.02), p2="hex", glow2=True, accent=(0.02, 0.02, 0.025), spoiler="wing",
                     rims=(0.6, 0.2, 1.0)),
    "bhoot":    dict(L=5.0, W=1.9, roof=1.12, nose=0.5, tail=0.8, cab=(0.25, 0.55), paint=(0.45, 0.5, 0.85), metal=0.8,
                     rough=0.15, paint2=(0.6, 0.35, 0.8), p2="lower", accent=(0.12, 0.13, 0.2), spoiler="none", jet=True,
                     rims=(0.3, 0.8, 1.0), r=0.42),
    "barfani":  dict(L=3.9, W=2.0, roof=1.55, nose=0.95, tail=1.0, cab=(0.3, 0.7), paint=RUST, metal=0.35, rough=0.85,
                     paint2=(0.25, 0.24, 0.22), p2="rust", accent=(0.1, 0.09, 0.08), spoiler="none", cage=True, spare=True,
                     bullbar=True, blower=True, r=0.56, tw=0.45, ride=0.75),
}


def mat(name, col, metal=0.0, rough=0.4, emit=None, strength=4.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        key = "Emission Color" if "Emission Color" in b.inputs else "Emission"
        b.inputs[key].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = strength
    return m


def smooth_box(name, size):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(o.data)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=6, use_grid_fill=True)
    bmesh.update_edit_mesh(o.data)
    bpy.ops.object.mode_set(mode="OBJECT")
    return o


def box(loc, scale, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = scale
    o.data.materials.append(m)
    return o


def cyl(loc, r, depth, m, rot=(0, 0, 0), verts=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.data.materials.append(m)
    return o


def tube(a, b, r, m):
    """Cylinder from point a to point b (roll cages, bull bars, pipes)."""
    ax, ay, az = a
    bx, by, bz = b
    dx, dy, dz = bx - ax, by - ay, bz - az
    ln = math.sqrt(dx * dx + dy * dy + dz * dz)
    o = cyl(((ax + bx) / 2, (ay + by) / 2, (az + bz) / 2), r, ln, m, verts=10)
    o.rotation_mode = "QUATERNION"
    from mathutils import Vector
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector((dx, dy, dz)).normalized())
    return o


def build(kind, d):
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    rng = random.Random(kind)
    L, W = d["L"], d["W"]
    ride = d.get("ride", 0.3)
    paint = mat("Paint", d["paint"], d.get("metal", 0.6), d.get("rough", 0.22))
    p2 = None
    if "paint2" in d:
        p2 = mat("Paint2", d["paint2"], 0.5 if d["p2"] != "rust" else 0.2, 0.3 if d["p2"] != "rust" else 0.95,
                 emit=d["paint2"] if d.get("glow2") else None, strength=0.9)
    wedge = d.get("wedge", False)
    accent = mat("Accent", d["accent"], 0.5, 0.35)
    glass = mat("Glass", (0.01, 0.012, 0.02), 0.3, 0.05)
    tyre = mat("Tyre", (0.015, 0.015, 0.015), 0.0, 0.9)
    rim = mat("Rim", (0.8, 0.8, 0.85), 1.0, 0.2, emit=d.get("rims"), strength=3.0)
    head = mat("HeadLight", (1, 1, 1), 0, 0.2, emit=d.get("glow", (1.0, 0.95, 0.85)))
    tail = mat("TailLight", (0.6, 0.0, 0.0), 0, 0.3, emit=(1.0, 0.05, 0.02))
    neon = mat("Neon", d["neon"], 0, 0.3, emit=d["neon"], strength=5.0) if d.get("neon") else None
    chrome = mat("Chrome", (0.75, 0.72, 0.68), 1.0, 0.25)
    # ---- body: box → profile. u = 0 nose .. 1 tail
    body = smooth_box("Body", (W, L, 1.0))
    c0, c1 = d["cab"]
    for v in body.data.vertices:
        u = min(1.0, max(0.0, 0.5 - v.co.y / L))
        s = abs(v.co.x) / (W / 2)
        t = v.co.z + 0.5
        shoulder = d["nose"] + (d["tail"] - d["nose"]) * (min(1.0, u / 0.6) if wedge else min(1.0, u / 0.85) ** 0.6)
        z_top = shoulder - 0.08 * s * s
        v.co.z = ride + (z_top - ride) * t
        taper = 1.0 - 0.28 * max(0.0, 0.18 - u) / 0.18 - 0.06 * max(0.0, u - 0.92) / 0.08
        if d.get("jet"):   # pointed nose
            taper = 1.0 - 0.55 * max(0.0, 0.35 - u) / 0.35
        hips = 1.0 + 0.04 * math.exp(-((u - 0.78) / 0.1) ** 2)
        v.co.x *= taper * hips
        v.co.x *= 0.96 + 0.04 * t
    body.data.materials.append(paint)
    if p2:
        body.data.materials.append(p2)
    bv = body.modifiers.new("bevel", "BEVEL")
    bv.width = 0.03
    bv.segments = 2
    bv.limit_method = "ANGLE"
    bv.angle_limit = math.radians(30)
    bpy.ops.object.modifier_apply(modifier="bevel")
    if not wedge:
        m = body.modifiers.new("sub", "SUBSURF")
        m.levels = 1
        bpy.ops.object.modifier_apply(modifier="sub")
    # ---- second colour, per face (two-tone top, lower body, rear sides, hex mosaic, rust patches)
    if p2:
        mode = d["p2"]
        patches = [(rng.uniform(-W / 2, W / 2), rng.uniform(-L / 2, L / 2), rng.uniform(0.2, 0.45)) for _ in range(14)]
        for f in body.data.polygons:
            c, n = f.center, f.normal
            u = 0.5 - c.y / L
            on = False
            if mode == "top":
                on = n.z > 0.55 and abs(c.x) < W * 0.27
            elif mode == "lower":
                on = c.z < ride + 0.28 or (abs(n.x) > 0.6 and 0.3 < u < 0.7 and c.z < ride + 0.45)
            elif mode == "rear":
                on = abs(n.x) > 0.5 and u > 0.55 and c.z > ride + 0.12
            elif mode == "hex":
                on = rng.random() < 0.28 and n.z > -0.3   # scattered glowing cells
            elif mode == "rust":
                on = any((c.x - px) ** 2 + (c.y - py) ** 2 < pr * pr for px, py, pr in patches)
            if on:
                f.material_index = 1
    try:
        bpy.ops.object.shade_auto_smooth(angle=math.radians(40 if wedge else 60))
        bpy.ops.object.modifier_apply(modifier=body.modifiers[-1].name)
    except Exception:
        bpy.ops.object.shade_smooth()
    # ---- canopy
    cy = L / 2 - (c0 + c1) / 2 * L
    uc = (c0 + c1) / 2
    base = d["nose"] + (d["tail"] - d["nose"]) * min(1.0, uc / 0.85) ** 0.6 - 0.12
    bpy.ops.mesh.primitive_uv_sphere_add(segments=8 if wedge else 32, ring_count=6 if wedge else 16, radius=1, location=(0, 0, 0))
    cab = bpy.context.active_object
    cab.name = "Canopy"
    cab.scale = (W * (0.26 if d.get("jet") else 0.33), (c1 - c0) * L * 0.55, d["roof"] - base)
    bpy.ops.object.transform_apply(scale=True)
    for v in cab.data.vertices:
        v.co.z = max(v.co.z, 0.0)
        v.co.y -= v.co.z * (0.5 if not d.get("blower") else 0.2)
        v.co.z += base
        v.co.y += cy
    cab.data.materials.append(glass)
    if d.get("cage"):
        bpy.data.objects.remove(cab)
    elif d.get("blower"):   # muscle car: flat-topped roof (paint) with glass below
        for v in cab.data.vertices:
            v.co.x *= 1.25
            v.co.z = min(v.co.z, d["roof"] - 0.02)
        cab.data.materials.clear()
        cab.data.materials.append(paint)
        box((0, cy + (c1 - c0) * L * 0.33, base + 0.17), (W * 0.62, 0.05, 0.26), glass, rot=(-0.7, 0, 0))
        for sx in (1, -1):
            box((sx * W * 0.4, cy, base + 0.2), (0.02, (c1 - c0) * L * 0.6, 0.2), glass)
    if wedge:
        bpy.ops.object.shade_flat()
    else:
        bpy.ops.object.shade_smooth()
    top_z = d["roof"]
    # ---- skirts + intakes (accent)
    for sx in (1, -1):
        box((sx * W * 0.46, 0, ride - 0.06), (0.05, L * 0.62, 0.05), accent)
        if not d.get("cage"):
            box((sx * W * 0.47, -L * 0.08, ride + 0.12), (0.06, L * 0.18, 0.16), accent)
    # ---- neon: skirt strips, shoulder flash, front intake outline
    if neon:
        for sx in (1, -1):
            box((sx * W * 0.475, 0, ride + 0.02), (0.02, L * 0.6, 0.025), neon)
            box((sx * W * 0.45, L * 0.05, ride + 0.38), (0.02, L * 0.32, 0.02), neon, rot=(0.12, 0, 0))
            box((sx * W * 0.22, L / 2 - 0.08, ride + 0.05), (W * 0.18, 0.02, 0.02), neon)
    if d.get("under"):   # underglow
        ug = mat("Underglow", d["under"], 0, 0.5, emit=d["under"], strength=6.0)
        box((0, 0, 0.06), (W * 0.82, L * 0.82, 0.02), ug)
    # ---- lights
    for sx in (1, -1):
        if wedge:
            for ang, dx, dz in ((0.0, 0.0, 0.0), (0.7, -0.07, 0.05), (-0.7, -0.07, -0.05)):
                o = box((sx * (W * 0.32 + dx), L / 2 - 0.35, d["nose"] + 0.02 + dz), (0.2, 0.04, 0.03), head)
                o.rotation_euler = (0, sx * ang, -sx * 0.25)
            o = box((sx * W * 0.45, -L * 0.12, ride + 0.32), (0.08, L * 0.12, 0.2), accent)
            o.rotation_euler.x = 0.35
            continue
        if d.get("blower") or d.get("cage"):   # round headlights
            cyl((sx * W * 0.32, L / 2 - 0.02, d["nose"] - 0.12), 0.11, 0.06, head, rot=(math.pi / 2, 0, 0))
            continue
        o = box((sx * W * 0.3, L / 2 - 0.12, d["nose"] - 0.04), (W * 0.22, 0.05, 0.045), head)
        o.rotation_euler.z = -sx * 0.18
    if wedge:
        for k in range(5):
            box((-W * 0.3 + k * W * 0.15, -L / 2 + 0.15, ride + 0.02), (0.03, 0.4, 0.16), accent)
    box((0, -L / 2 + 0.03, d["tail"] - 0.12), (W * 0.86, 0.04, 0.05), tail)
    # ---- spoiler
    ty = -L / 2 + 0.3
    wing_z = d["tail"] + (0.5 if wedge or d.get("blower") else 0.3)
    if d["spoiler"] == "wing":
        for sx in (1, -1):
            box((sx * W * 0.3, ty, (d["tail"] + wing_z) / 2), (0.05, 0.14, wing_z - d["tail"] + 0.05), accent)
        box((0, ty - 0.08, wing_z), (W * 1.02, 0.42, 0.04), accent, rot=(0.12, 0, 0))
        for sx in (1, -1):   # end plates
            box((sx * W * 0.51, ty - 0.08, wing_z + 0.05), (0.03, 0.5, 0.22), p2 if p2 and d["p2"] in ("rear", "top") else accent)
    elif d["spoiler"] == "duck":
        box((0, ty + 0.05, d["tail"] + 0.03), (W * 0.86, 0.3, 0.06), accent, rot=(-0.25, 0, 0))
    elif d["spoiler"] == "lip":
        box((0, -L / 2 + 0.12, d["tail"] + 0.02), (W * 0.8, 0.12, 0.03), accent)
    # ---- extras
    if d.get("fin"):   # shark fin on the engine cover
        o = box((0, -L * 0.28, d["tail"] + 0.15), (0.03, L * 0.36, 0.3), p2 or accent)
        o.rotation_euler.x = 0.08
    if d.get("halo"):   # open-cockpit halo bar (gold)
        gold = mat("Gold", (1.0, 0.7, 0.2), 1.0, 0.2)
        tube((0, cy + (c1 - c0) * L * 0.4, base + 0.12), (0, cy, top_z + 0.08), 0.035, gold)
        for sx in (1, -1):
            tube((0, cy, top_z + 0.08), (sx * W * 0.25, cy - (c1 - c0) * L * 0.25, base + 0.1), 0.035, gold)
    if d.get("turbo"):   # twin turbine pods on the rear deck
        for sx in (1, -1):
            cyl((sx * W * 0.2, -L * 0.3, d["tail"] + 0.12), 0.14, 0.45, chrome, rot=(math.pi / 2, 0, 0))
            cyl((sx * W * 0.2, -L * 0.3 - 0.24, d["tail"] + 0.12), 0.1, 0.04, accent, rot=(math.pi / 2, 0, 0))
    if d.get("blower"):   # supercharger through the bonnet + scoop
        by = L * 0.3 if not d.get("cage") else L * 0.36
        hz = d["nose"] + 0.1
        box((0, by, hz + 0.08), (0.42, 0.55, 0.22), chrome)
        box((0, by + 0.05, hz + 0.28), (0.5, 0.42, 0.14), chrome)
        for k in (-1, 0, 1):
            cyl((k * 0.15, by + 0.12, hz + 0.42), 0.07, 0.16, accent)
        for sx in (1, -1):
            for k in range(4):
                tube((sx * 0.25, by - 0.2 + k * 0.13, hz + 0.05), (sx * (W / 2 + 0.05), by - 0.25 + k * 0.13, ride + 0.1), 0.03, chrome)
    if d.get("pipes"):   # side exhausts
        for sx in (1, -1):
            tube((sx * (W / 2 + 0.03), L * 0.1, ride + 0.02), (sx * (W / 2 + 0.03), -L * 0.25, ride + 0.02), 0.06, chrome)
    if d.get("bullbar"):
        y0 = L / 2 + 0.12
        for sx in (1, -1):
            tube((sx * W * 0.32, y0, ride - 0.05), (sx * W * 0.32, y0, d["nose"] + 0.05), 0.05, accent)
            o = box((sx * W * 0.4, y0 + 0.05, ride + 0.12), (0.06, 0.3, 0.06), accent)
            o.rotation_euler.z = sx * 0.3
        tube((-W * 0.42, y0, d["nose"] - 0.05), (W * 0.42, y0, d["nose"] - 0.05), 0.05, accent)
        tube((-W * 0.45, y0, ride + 0.1), (W * 0.45, y0, ride + 0.1), 0.05, accent)
    if d.get("cage"):   # roll cage over an open tub + mesh side panels
        z1 = top_z + 0.25
        pts = [(sx * W * 0.38, y) for sx in (1, -1) for y in (L * 0.12, -L * 0.28)]
        for x, y in pts:
            tube((x, y, d["nose"] - 0.1), (x * 0.9, y, z1), 0.04, accent)
        for y in (L * 0.12, -L * 0.28):
            tube((-W * 0.34, y, z1), (W * 0.34, y, z1), 0.04, accent)
        for sx in (1, -1):
            tube((sx * W * 0.34, L * 0.12, z1), (sx * W * 0.34, -L * 0.28, z1), 0.04, accent)
            tube((sx * W * 0.34, L * 0.12, z1), (sx * W * 0.4, L * 0.36, d["nose"] + 0.05), 0.035, accent)
            mesh = mat("Mesh", (0.08, 0.08, 0.08), 0.8, 0.6)
            box((sx * W * 0.37, -L * 0.08, (d["nose"] + z1) / 2), (0.01, L * 0.36, z1 - d["nose"]), mesh)
        tube((-W * 0.3, L * 0.12, z1), (W * 0.3, -L * 0.28, z1), 0.03, accent)
    if d.get("spare"):   # spare tyre + red fuel can on the back
        cyl((0, -L / 2 - 0.05, d["tail"] + 0.35), 0.42, 0.25, tyre, rot=(math.pi / 2, 0, 0), verts=20)
        red = mat("Can", (0.7, 0.05, 0.03), 0.3, 0.5)
        box((W * 0.32, -L / 2 + 0.25, d["tail"] + 0.25), (0.22, 0.14, 0.32), red)
    if d.get("jet"):   # swept wings, twin fins, thrusters
        glow = mat("Thrust", (0.3, 0.8, 1.0), 0, 0.3, emit=(0.3, 0.85, 1.0), strength=8.0)
        for sx in (1, -1):
            o = box((sx * (W / 2 + 0.75), -L * 0.12, ride + 0.32), (1.6, 1.1, 0.06), paint)
            o.rotation_euler = (0, sx * -0.12, sx * 0.45)
            o = box((sx * (W / 2 + 1.45), -L * 0.28, ride + 0.38), (0.12, 0.5, 0.05), p2 or accent)
            o = box((sx * W * 0.26, -L * 0.38, d["tail"] + 0.25), (0.05, 0.55, 0.45), p2 or accent)
            o.rotation_euler = (0.5, sx * 0.25, 0)
            cyl((sx * W * 0.24, -L / 2 + 0.05, d["tail"] - 0.18), 0.2, 0.5, accent, rot=(math.pi / 2, 0, 0))
            cyl((sx * W * 0.24, -L / 2 - 0.2, d["tail"] - 0.18), 0.15, 0.04, glow, rot=(math.pi / 2, 0, 0))
            box((sx * (W / 2 + 0.02), L * 0.18, ride + 0.3), (0.03, L * 0.2, 0.04), glow)
    # ---- wheels (tyre + rim + 5 spokes); back pair is one object so it spins about one axle
    r = d.get("r", 0.41 if wedge else 0.39)
    tw = d.get("tw", 0.3)
    for name, y in (("WheelFL", L * 0.32), ("WheelFR", L * 0.32), ("WheelsBack", -L * 0.3)):
        sides = (1,) if name == "WheelFL" else ((-1,) if name == "WheelFR" else (1, -1))
        parts = []
        for sx in sides:
            x = sx * (W / 2 - 0.12 + (0.12 if d.get("cage") or d.get("bullbar") else 0.0))
            parts.append(cyl((x, y, r), r, tw, tyre, rot=(0, math.pi / 2, 0), verts=28))
            if d.get("cage") or d.get("bullbar"):   # chunky tread blocks
                for k in range(14):
                    a = k / 14 * math.tau
                    o = box((x, y + math.cos(a) * r, r + math.sin(a) * r), (tw * 0.95, 0.08, 0.07), tyre)
                    o.rotation_euler.x = -a
                    parts.append(o)
            parts.append(cyl((x, y, r), r * 0.62, tw + 0.01, rim, rot=(0, math.pi / 2, 0), verts=24))
            for k in range(5):
                a = k / 5 * math.tau
                o = box((x + sx * (tw / 2 + 0.01), y + math.cos(a) * r * 0.3, r + math.sin(a) * r * 0.3), (0.03, 0.05, r * 0.56), accent)
                o.rotation_euler.x = -a
                parts.append(o)
        bpy.ops.object.select_all(action="DESELECT")
        for p in parts:
            p.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        bpy.ops.object.join()
        w = bpy.context.active_object
        w.name = name
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
    # join every non-wheel part into Body
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.data.objects:
        if o.type == "MESH" and not o.name.startswith("Wheel"):
            o.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, kind + ".glb"), use_selection=True, export_apply=True)
    print("HYPERCAR", kind, len(body.data.polygons))


only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(DESIGNS)
for k in only:
    build(k, DESIGNS[k])
