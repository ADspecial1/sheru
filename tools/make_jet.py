"""SHER-1 private jet + SHERU INTERNATIONAL AIRPORT kit -> assets/world/air/*.glb (headless Blender, never the live scene).
Run: /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/make_jet.py [-- --render out.png]

jet.glb      Sheru's private jet: nose = Blender +Y (= Godot -Z, like the cars), origin on the ground under the
             centre of the main gear, wheels touching z=0. Nodes: Jet (body), GearNose, GearMain (separate so
             plane.gd can tuck them away in flight). Materials jet_paint / jet_gold / jet_glass / jet_dark / jet_metal.
terminal.glb glass + concrete terminal with a wave roof, 120 x 32 m, front (apron side) = -Y.
hangar.glb   barrel-vault hangar, 48 x 40 m, open front = -Y.
tower.glb    control tower, 34 m, glass cab.
Airport materials are named air_<grain> (concrete / tin / cream / glass / dark) so coast.gd can swap in the
shared world-triplanar grain from assets/world/tex (palette from the props session).
"""
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_mahal as M

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "world", "air")
os.makedirs(OUT, exist_ok=True)

PAINT = M.mat("jet_paint", (0.96, 0.95, 0.92), 0.1, 0.15)
JGOLD = M.mat("jet_gold", (1.0, 0.74, 0.28), 1.0, 0.25)
JGLASS = M.mat("jet_glass", (0.05, 0.07, 0.10), 0.7, 0.05)
JDARK = M.mat("jet_dark", (0.07, 0.07, 0.08), 0.0, 0.7)
JMETAL = M.mat("jet_metal", (0.72, 0.73, 0.75), 0.8, 0.3)
JSILVER = M.mat("jet_silver", (0.84, 0.85, 0.87), 0.85, 0.22)
JCARBON = M.mat("jet_carbon", (0.16, 0.16, 0.17), 0.35, 0.3)
JNAVR = M.mat("jet_nav_red", (1.0, 0.1, 0.08), 0.0, 0.3, (1.0, 0.1, 0.05), 6.0)
JNAVG = M.mat("jet_nav_green", (0.1, 1.0, 0.3), 0.0, 0.3, (0.1, 1.0, 0.25), 6.0)
JSTROBE = M.mat("jet_strobe", (1.0, 1.0, 1.0), 0.0, 0.3, (1.0, 1.0, 1.0), 4.0)
CONCRETE = M.mat("air_concrete", (0.72, 0.70, 0.67), 0.0, 0.8)
TIN = M.mat("air_tin", (0.62, 0.64, 0.66), 0.6, 0.45)
CREAM = M.mat("air_cream", (0.98, 0.93, 0.82), 0.0, 0.7)
AGLASS = M.mat("air_glass", (0.10, 0.14, 0.18), 0.7, 0.08)
ADARK = M.mat("air_dark", (0.12, 0.12, 0.13), 0.0, 0.8)
JMATS = [PAINT, JGOLD, JGLASS, JDARK, JMETAL, JSILVER, JCARBON, JNAVR, JNAVG, JSTROBE]
AMATS = [CONCRETE, TIN, CREAM, AGLASS, ADARK, JGOLD]


class K(M.Kit):
    """make_mahal.Kit with its own material list."""
    def __init__(self, mats):
        super().__init__()
        self.mats = mats

    def _tag(self, faces, m, smooth=False):
        for f in faces:
            f.material_index = self.mats.index(m)
            f.smooth = smooth

    def finish(self, name):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def put(dst, src, mat):
    me = bpy.data.meshes.new("tmp")
    src.bm.to_mesh(me)
    me.transform(mat)
    dst.bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def loft(k, rings, m, smooth=False, caps=True):
    """Skin consecutive closed rings of 3D points (same count) + optional end caps."""
    bm = k.bm
    vr = [[bm.verts.new(p) for p in r] for r in rings]
    fs = []
    n = len(rings[0])
    for a, b in zip(vr, vr[1:]):
        for i in range(n):
            j = (i + 1) % n
            fs.append(bm.faces.new([a[i], a[j], b[j], b[i]]))
    if caps:
        fs.append(bm.faces.new(list(reversed(vr[0]))))
        fs.append(bm.faces.new(vr[-1]))
    k._tag(fs, m, smooth)


def foil(le, chord, t, f):
    """Airfoil section as 6 points, given a function f(along, up) -> 3D point. along 0 = leading edge."""
    pts = [(0.0, 0.0), (0.12, 0.5), (0.45, 0.55), (1.0, 0.04), (0.45, -0.35), (0.12, -0.3)]
    return [f(le - chord * a, t * u) for a, u in pts]


def wing(k, sx, root_x, tip_x, root_le, root_c, tip_le, tip_c, root_z, tip_z, root_t, tip_t, m=None):
    """Horizontal surface from root to tip (side sx). Sections in the (y, z) plane at x."""
    rings = []
    for x, le, c, z, t in ((root_x, root_le, root_c, root_z, root_t), (tip_x, tip_le, tip_c, tip_z, tip_t)):
        r = foil(le, c, t, lambda y, u, x=x, z=z: (sx * x, y, z + u))
        rings.append(r if sx > 0 else list(reversed(r)))
    loft(k, rings, m or PAINT)


def fin(k, x, z0, z1, le0, c0, le1, c1, t0, t1, m=None):
    """Vertical surface (fin / winglet): sections in the (y, x) plane at heights z0 -> z1."""
    rings = [foil(le, c, t, lambda y, u, z=z: (x + u, y, z)) for z, le, c, t in ((z0, le0, c0, t0), (z1, le1, c1, t1))]
    loft(k, rings, m or PAINT)


def along_y(k, prof, m, at=(0, 0, 0), segs=20, smooth=True, sw=1.0, sh=1.0):
    """Lathe a (radius, s) profile around the Y axis; s runs from +Y (nose) backwards. sw/sh = width/height scale."""
    t = K(k.mats)
    t.lathe(prof, m, segs=segs, smooth=smooth, sx=sw, sy=sh)
    put(k, t, Matrix.Translation(at) @ Matrix.Rotation(math.radians(90), 4, "X"))


def boxm(k, size, mat4, m):
    t = K(k.mats)
    t.box((0, 0, 0), size, m)
    put(k, t, mat4)


def rad_at(prof, s):
    """Radius of a lathe profile at distance s from the nose (linear between points)."""
    for (r0, s0), (r1, s1) in zip(prof, prof[1:]):
        if s0 <= s <= s1:
            return r0 + (r1 - r0) * (s - s0) / max(1e-6, s1 - s0)
    return 0.0


def ribbon(k, prof, nose_y, zc, s0, s1, phi_lo, phi_hi, m, sw=1.0, sh=1.0, off=0.014, n=24, nphi=3):
    """Paint-on band over a lathed body: from s0 to s1 (metres behind the nose), between angles phi_lo(s) and
    phi_hi(s) round the cross-section (0 = right side, pi/2 = top, pi = left). Sits `off` proud of the skin."""
    bm = k.bm
    rows = []
    for i in range(n + 1):
        sv = s0 + (s1 - s0) * i / n
        r = rad_at(prof, sv) + off
        lo, hi = phi_lo(sv), phi_hi(sv)
        rows.append([bm.verts.new((sw * r * math.cos(ph), nose_y - sv, zc + sh * r * math.sin(ph)))
                     for ph in (lo + (hi - lo) * j / nphi for j in range(nphi + 1))])
    fs = []
    for a, b in zip(rows, rows[1:]):
        for j in range(nphi):
            fs.append(bm.faces.new([a[j], b[j], b[j + 1], a[j + 1]]))
    k._tag(fs, m, True)


def ease(a, b, s0, s1):
    """Smooth ramp a -> b over s0..s1 (for swooshes)."""
    return lambda s: a + (b - a) * (lambda t: t * t * (3 - 2 * t))(min(1.0, max(0.0, (s - s0) / (s1 - s0))))


# ------------------------------------------------------------------ the jet
FUS_Z = 2.15          # fuselage centre height
NOSE_Y = 10.0         # nose tip


def jet_body():
    k = K(JMATS)
    # fuselage: lathed along Y, s = metres back from the nose
    prof = [(0.0, 0.0), (0.42, 0.25), (0.8, 0.8), (1.08, 1.7), (1.24, 3.0), (1.28, 4.5), (1.28, 12.5),
            (1.18, 14.5), (0.95, 16.6), (0.62, 18.4), (0.3, 19.6), (0.0, 20.2)]
    along_y(k, prof, PAINT, (0, NOSE_Y, FUS_Z), 24)
    # gold double swoosh rising from the nose to the tail + a carbon sweep under the engines (both sides)
    def band(f, below, above, m, s0, s1):
        """f(s) = angle on the right side; mirrored onto the left (pi - angle)."""
        ribbon(k, prof, NOSE_Y, FUS_Z, s0, s1, lambda s: f(s) - below, lambda s: f(s) + above, m)
        ribbon(k, prof, NOSE_Y, FUS_Z, s0, s1, lambda s: math.pi - f(s) - above, lambda s: math.pi - f(s) + below, m)
    band(ease(-0.62, 0.55, 2.5, 15.5), 0.11, 0.11, JGOLD, 2.5, 15.5)
    band(ease(-0.85, 0.36, 2.5, 15.5), 0.06, 0.06, JGOLD, 3.0, 15.5)
    band(ease(-0.95, -0.05, 9.0, 16.5), 0.09, 0.05, JCARBON, 9.0, 16.5)
    for sx in (-1, 1):
        for i in range(6):   # oval cabin windows
            t = K(k.mats)
            t.lathe([(0.0, 0.0), (1.0, 0.0), (1.0, 0.05), (0.0, 0.05)], JGLASS, segs=10, sx=0.27, sy=0.19)
            put(k, t, Matrix.Translation((sx * 1.262, NOSE_Y - 5.0 - i * 1.1, FUS_Z + 0.3)) @ Matrix.Rotation(sx * math.radians(90), 4, "Y"))
        # cockpit side windows, tilted with the nose taper
        boxm(k, (0.04, 0.9, 0.42), Matrix.Translation((sx * 1.11, NOSE_Y - 2.0, FUS_Z + 0.5)) @ Matrix.Rotation(sx * math.radians(14), 4, "Z"), JGLASS)
    # windscreen: a glass band wrapped over the nose, split by a white centre post
    ribbon(k, prof, NOSE_Y, FUS_Z, 1.25, 2.35, lambda s: 0.42, lambda s: math.pi / 2 - 0.05, JGLASS, off=0.012)
    ribbon(k, prof, NOSE_Y, FUS_Z, 1.25, 2.35, lambda s: math.pi / 2 + 0.05, lambda s: math.pi - 0.42, JGLASS, off=0.012)
    # main door outline (left) + gold lion crest disc on the nose
    boxm(k, (0.04, 0.9, 1.7), Matrix.Translation((-1.285, NOSE_Y - 3.3, FUS_Z - 0.05)), JDARK)
    boxm(k, (0.03, 0.82, 1.62), Matrix.Translation((-1.295, NOSE_Y - 3.3, FUS_Z - 0.05)), PAINT)
    # low swept wings with dihedral, gold leading edge, winglets
    for sx in (-1, 1):
        wing(k, sx, 0.9, 9.4, NOSE_Y - 7.2, 4.6, NOSE_Y - 10.3, 1.5, FUS_Z - 0.85, FUS_Z - 0.35, 0.42, 0.14, JSILVER)
        fin(k, sx * 9.4, FUS_Z - 0.4, FUS_Z + 1.3, NOSE_Y - 10.3, 1.5, NOSE_Y - 11.3, 0.7, 0.12, 0.06)
        fin(k, sx * 9.42, FUS_Z + 0.5, FUS_Z + 1.32, NOSE_Y - 10.85, 1.15, NOSE_Y - 11.3, 0.72, 0.13, 0.07, JCARBON)
        for x in (3.2, 5.4, 7.4):   # flap-track fairings under the wing
            y0 = NOSE_Y - 7.2 - (x - 0.9) / 8.5 * 3.1 - 2.2
            along_y(k, [(0.0, 0.0), (0.12, 0.3), (0.13, 1.2), (0.0, 1.9)], JSILVER, (sx * x, y0 + 0.8, FUS_Z - 0.85 + (x - 0.9) / 8.5 * 0.5 - 0.05), 8, sh=0.8)
    # wing-body fairing
    along_y(k, [(0.0, 0.0), (0.7, 0.6), (0.9, 2.5), (0.85, 5.0), (0.0, 6.0)], PAINT, (0, NOSE_Y - 6.6, FUS_Z - 0.85), 12)
    # T-tail: swept fin + stabiliser on top, gold fin tip
    fin(k, 0.0, FUS_Z + 0.9, FUS_Z + 4.4, NOSE_Y - 15.2, 4.2, NOSE_Y - 18.0, 1.9, 0.32, 0.18)
    fin(k, 0.0, FUS_Z + 1.0, FUS_Z + 4.45, NOSE_Y - 15.15, 1.0, NOSE_Y - 17.95, 0.55, 0.34, 0.2, JCARBON)   # carbon leading edge
    fin(k, 0.0, FUS_Z + 3.9, FUS_Z + 4.45, NOSE_Y - 17.7, 2.1, NOSE_Y - 18.0, 1.9, 0.34, 0.2, JCARBON)
    for sx in (-1, 1):
        wing(k, sx, 0.0, 3.7, NOSE_Y - 17.9, 2.0, NOSE_Y - 19.3, 0.95, FUS_Z + 4.45, FUS_Z + 4.6, 0.2, 0.1, JSILVER)
    # gold swoosh up the fin (both faces)
    for sx in (-1, 1):
        for i in range(6):
            z = FUS_Z + 1.4 + i * 0.42
            le = NOSE_Y - 15.2 - (z - FUS_Z - 0.9) / 3.5 * 2.8
            boxm(k, (0.02, 1.0, 0.09), Matrix.Translation((sx * 0.17, le - 0.9 - i * 0.12, z)) @ Matrix.Rotation(math.radians(-22), 4, "X"), JGOLD)
    # twin rear engines on pylons, gold intake lips, dark intakes + exhausts
    for sx in (-1, 1):
        x, y, z = sx * 2.05, NOSE_Y - 13.8, FUS_Z + 0.55
        along_y(k, [(0.0, -0.05), (0.62, 0.0), (0.7, 0.3), (0.7, 2.6), (0.55, 3.6), (0.35, 3.8), (0.0, 3.85)], JMETAL, (x, y, z), 16)
        along_y(k, [(0.71, 0.0), (0.76, 0.12), (0.71, 0.25), (0.6, 0.25)], JSILVER, (x, y + 0.02, z), 16)
        along_y(k, [(0.71, 0.45), (0.73, 0.5), (0.73, 0.85), (0.71, 0.9)], JGOLD, (x, y, z), 16)   # gold nacelle ring
        for b in range(12):   # fan blades in the intake + gold spinner
            boxm(k, (0.08, 0.03, 0.5), Matrix.Translation((x, y - 0.12, z)) @ Matrix.Rotation(b * math.pi / 6, 4, "Y") @ Matrix.Translation((0, 0, 0.3)) @ Matrix.Rotation(0.5, 4, "Z"), JMETAL)
        along_y(k, [(0.0, 0.0), (0.12, 0.08), (0.2, 0.25)], JGOLD, (x, y - 0.05, z), 10)
        along_y(k, [(0.0, 0.0), (0.58, 0.02), (0.58, 0.12), (0.0, 0.12)], JDARK, (x, y + 0.03, z), 16, False)
        along_y(k, [(0.0, 0.0), (0.33, 0.02), (0.33, 0.1), (0.0, 0.1)], JDARK, (x, y - 3.78, z), 12, False)
        boxm(k, (abs(x) - 1.0, 1.8, 0.22), Matrix.Translation((sx * (1.0 + (abs(x) - 1.0) / 2), y - 1.6, z)), PAINT)
    # navigation lights: red left winglet tip, green right, white strobe on the tail cone
    for sx, m in ((-1, JNAVR), (1, JNAVG)):
        k.lathe([(0.0, -0.12), (0.12, 0.0), (0.0, 0.12)], m, (sx * 9.45, NOSE_Y - 11.0, FUS_Z + 1.35), 8)
    k.lathe([(0.0, -0.1), (0.1, 0.0), (0.0, 0.1)], JSTROBE, (0, NOSE_Y - 20.25, FUS_Z), 8)
    # gold lion crest on both sides of the fin: disc, raised rim, crown of three points
    for sx in (-1, 1):
        cr = K(JMATS)
        cr.lathe([(0.0, 0.0), (0.62, 0.0), (0.62, 0.04), (0.0, 0.04)], JGOLD, segs=20)
        cr.lathe([(0.48, 0.04), (0.55, 0.07), (0.48, 0.09), (0.42, 0.06)], JGOLD, segs=20)
        cr.lathe([(0.0, 0.04), (0.38, 0.04), (0.38, 0.06), (0.0, 0.06)], JCARBON, segs=16)
        for i, h in ((-1, 0.22), (0, 0.32), (1, 0.22)):
            boxm(cr, (0.09, 0.05 + h, 0.03), Matrix.Translation((i * 0.15, 0.08 + h / 2, 0.075)), JGOLD)
        axes = Matrix(((0, 0, sx, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # local x -> along, y -> up, z -> out of the fin
        put(k, cr, Matrix.Translation((sx * 0.16, NOSE_Y - 17.0, FUS_Z + 2.5)) @ axes)
    return k


def gear(nose):
    """Landing gear leg: wheel(s) on z=0, strut up to the body. Origin = the top of the strut (hinge)."""
    k = K(JMATS)
    if nose:
        top, r, xs = 1.2, 0.3, (-0.18, 0.18)
    else:
        top, r, xs = 1.45, 0.4, (-0.22, 0.22)
    k.lathe([(0.07, 0.0), (0.07, top - r)], JMETAL, (0, 0, -top + r), 8)     # strut
    for x in xs:   # tyres + gold hubs, axle along X
        t = K(JMATS)
        t.lathe([(r * 0.55, -0.13), (r, -0.12), (r, 0.12), (r * 0.55, 0.13), (0.0, 0.13)], JDARK, segs=14)
        t.lathe([(r * 0.5, 0.135), (r * 0.25, 0.15), (0.0, 0.16)], JGOLD, segs=10)
        put(k, t, Matrix.Translation((x * (1 if x > 0 else 1) + (0.13 if x > 0 else -0.13), 0, -top + r)) @ Matrix.Rotation(math.radians(90 if x > 0 else -90), 4, "Y"))
    return k, top



# ------------------------------------------------------------------ SHERU ONE helicopter (owner concept art/air_concept/heli.png)
H_NOSE = 3.8          # nose tip (Blender +Y); rotor axis at y = 0.4 (= Godot z -0.4, where heli.gd had it)
H_Z = 1.6             # cabin centre height
H_ROTOR = (0.0, 0.4, 3.75)
H_FAN = (0.0, -6.2, 2.45)


def heli_body():
    k = K(JMATS)
    prof = [(0.0, 0.0), (0.55, 0.15), (0.95, 0.6), (1.22, 1.4), (1.3, 2.4), (1.28, 3.6), (1.18, 4.6), (0.92, 5.6), (0.55, 6.4), (0.0, 6.7)]
    SW, SH = 0.86, 1.0
    along_y(k, prof, PAINT, (0, H_NOSE, H_Z), 24, sw=SW, sh=SH)
    rb = lambda *a, **kw: ribbon(k, prof, H_NOSE, H_Z, *a, sw=SW, sh=SH, **kw)
    # carbon belly band + gold pinstripes on both edges
    rb(0.5, 6.3, lambda s: math.pi + 0.42, lambda s: 2 * math.pi - 0.42, JCARBON)
    for e in (math.pi + 0.42, 2 * math.pi - 0.42):
        rb(0.6, 6.2, lambda s, e=e: e - 0.03, lambda s, e=e: e + 0.03, JGOLD, off=0.02)
    # wrap-around canopy + chin windows + big cabin windows (carbon frames)
    rb(0.25, 2.5, ease(-0.15, 0.25, 0.25, 2.5), ease(math.pi + 0.15, math.pi - 0.25, 0.25, 2.5), JGLASS, off=0.018, nphi=10)
    for lo, hi in ((-0.95, -0.35), (math.pi + 0.35, math.pi + 0.95)):
        rb(0.45, 1.9, lambda s, a=lo: a, lambda s, b=hi: b, JGLASS, off=0.018)
    for a, b in ((-0.2, 0.75), (math.pi - 0.75, math.pi + 0.2)):
        rb(2.6, 5.1, lambda s, a=a: a - 0.05, lambda s, b=b: b + 0.05, JCARBON, off=0.016)
        for s0, s1 in ((2.7, 3.55), (3.65, 4.4), (4.5, 5.0)):
            rb(s0, s1, lambda s, a=a: a, lambda s, b=b: b, JGLASS, off=0.022)
    # gold waistline from nose to tail boom (both sides)
    for side in (0.0, math.pi):
        rb(0.9, 6.4, lambda s, side=side: side + (-0.28 if side == 0 else 0.25), lambda s, side=side: side + (-0.25 if side == 0 else 0.28), JGOLD, off=0.024)
    # engine cowling hump, carbon intakes, gold exhausts
    along_y(k, [(0.0, 0.0), (0.7, 0.5), (0.85, 1.5), (0.85, 3.4), (0.6, 4.2), (0.0, 4.5)], PAINT, (0, 1.9, H_Z + 1.05), 16, sw=1.0, sh=0.75)
    for sx in (-1, 1):
        boxm(k, (0.05, 0.8, 0.45), Matrix.Translation((sx * 0.83, 0.2, H_Z + 1.2)), JCARBON)
        along_y(k, [(0.0, 0.0), (0.15, 0.0), (0.17, 0.3), (0.0, 0.3)], JGOLD, (sx * 0.32, -2.45, H_Z + 1.55), 10)
    # mast fairing (carbon) + gold collar
    k.lathe([(0.55, 0), (0.42, 0.45), (0.2, 0.6)], JCARBON, (H_ROTOR[0], H_ROTOR[1], H_Z + 1.55), 12)
    k.lathe([(0.57, -0.05), (0.6, 0.05), (0.57, 0.12)], JGOLD, (H_ROTOR[0], H_ROTOR[1], H_Z + 1.55), 12)
    # tail boom with a gold stripe on top
    bprof = [(0.55, 0.0), (0.42, 1.0), (0.3, 3.4), (0.27, 4.0)]
    along_y(k, bprof, PAINT, (0, -2.2, H_Z + 0.75), 14)
    ribbon(k, bprof, -2.2, H_Z + 0.75, 0.3, 3.9, lambda s: math.pi / 2 - 0.18, lambda s: math.pi / 2 + 0.18, JGOLD)
    # fenestron: shroud ring (white outside, gold inner lip), fin above, ventral fin below
    fx, fy, fz = H_FAN
    duct = K(JMATS)   # built in XZ, extruded along Y, then turned so the plate stands in the YZ plane
    n = 24
    inner = [(0.62 * math.cos(2 * math.pi * i / n), 0.62 * math.sin(2 * math.pi * i / n)) for i in range(n)]
    def sup(t, a, b, e=4.0):
        c, s_ = math.cos(t), math.sin(t)
        return (a * math.copysign(abs(c) ** (2 / e), c), b * math.copysign(abs(s_) ** (2 / e), s_))
    outer = [sup(2 * math.pi * i / n, 1.0, 1.0) for i in range(n)]
    duct.ring(outer, inner, -0.18, 0.18, PAINT)
    duct.ring([(x * 1.02, z * 1.02) for x, z in inner], inner, -0.2, -0.12, JGOLD)
    duct.ring([(x * 1.02, z * 1.02) for x, z in inner], inner, 0.12, 0.2, JGOLD)
    put(k, duct, Matrix.Translation((fx, fy, fz)) @ Matrix.Rotation(math.radians(90), 4, "Z"))
    fin(k, 0.0, fz + 0.8, fz + 1.75, fy + 0.9, 1.9, fy + 0.1, 1.05, 0.3, 0.16)
    fin(k, 0.0, fz + 1.45, fz + 1.8, fy + 0.15, 1.2, fy - 0.05, 1.0, 0.31, 0.17, JCARBON)
    fin(k, 0.0, fz - 1.1, fz - 0.75, fy + 0.5, 1.4, fy + 0.2, 0.9, 0.22, 0.12)
    # horizontal stabiliser with end plates
    for sx in (-1, 1):
        wing(k, sx, 0.2, 1.5, -5.0, 0.8, -5.2, 0.6, H_Z + 0.65, H_Z + 0.65, 0.1, 0.08)
        fin(k, sx * 1.5, H_Z + 0.35, H_Z + 1.0, -5.1, 0.7, -5.25, 0.55, 0.08, 0.06, JCARBON)
    for sx, m in ((-1, JNAVR), (1, JNAVG)):   # nav lights on the stabiliser end plates
        k.lathe([(0.0, -0.08), (0.08, 0.0), (0.0, 0.08)], m, (sx * 1.55, -5.15, H_Z + 1.05), 8)
    k.lathe([(0.0, -0.07), (0.07, 0.0), (0.0, 0.07)], JSTROBE, (0, -6.0, H_FAN[2] + 1.85), 8)
    # skids: two tubes with turned-up noses, cross tubes with gold collars
    for sx in (-1, 1):
        along_y(k, [(0.0, -0.05), (0.07, 0.0), (0.07, 3.8), (0.0, 3.85)], JMETAL, (sx * 1.1, 2.0, 0.08), 8)
        tip = K(JMATS)
        tip.lathe([(0.07, 0.0), (0.07, 0.5), (0.0, 0.55)], JMETAL, segs=8)
        put(k, tip, Matrix.Translation((sx * 1.1, 2.0, 0.08)) @ Matrix.Rotation(math.radians(-60), 4, "X"))
        boxm(k, (0.18, 2.4, 0.05), Matrix.Translation((sx * 1.1, 0.0, 0.2)), JGOLD)
    for y in (1.1, -1.0):
        cross = K(JMATS)
        cross.lathe([(0.06, -1.15), (0.06, 1.15)], JMETAL, segs=8)
        put(k, cross, Matrix.Translation((0, y, 0.75)) @ Matrix.Rotation(math.radians(90), 4, "Y"))
        for sx in (-1, 1):
            k.lathe([(0.06, 0.0), (0.06, 0.75)], JMETAL, (sx * 1.1, y, 0.08), 8)
            k.lathe([(0.09, 0.0), (0.09, 0.08)], JGOLD, (sx * 0.95, y, 0.72), 8)
    return k


def heli_rotor():
    """5 blades + gold hub cap, origin at the hub (spins about Z = Godot Y)."""
    k = K(JMATS)
    k.lathe([(0.0, -0.15), (0.45, -0.1), (0.5, 0.05), (0.35, 0.22), (0.0, 0.32)], JGOLD, segs=16)
    for b in range(5):
        a = b * 2 * math.pi / 5
        boxm(k, (5.3, 0.34, 0.05), Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((3.0, 0, 0)) @ Matrix.Rotation(0.06, 4, "X"), JMETAL)
        boxm(k, (0.45, 0.35, 0.055), Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((5.45, 0, 0)), JGOLD)
        boxm(k, (0.6, 0.18, 0.12), Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((0.55, 0, 0)), JMETAL)
    return k


def heli_fan():
    """Fenestron fan: 10 blades + gold hub, origin at the duct centre, axis X (spins about X)."""
    k = K(JMATS)
    k.lathe([(0.0, -0.12), (0.18, -0.1), (0.2, 0.1), (0.0, 0.14)], JGOLD, segs=12)
    for b in range(10):
        boxm(k, (0.06, 0.12, 0.42), Matrix.Rotation(b * math.pi / 5, 4, "Z") @ Matrix.Translation((0, 0, 0.38)) @ Matrix.Rotation(0.4, 4, "Z"), JMETAL)
    t = K(JMATS)
    put(t, k, Matrix.Rotation(math.radians(90), 4, "Y"))
    return t

# ------------------------------------------------------------------ airport kit
def terminal():
    """120 x 32 m terminal: plinth, glass curtain wall with concrete mullions, cream side blocks,
    wave roof with deep eaves, gold fascia band. Front (apron side) = -Y. Origin at the ground, centre."""
    k = K(AMATS)
    W, D, H = 120.0, 32.0, 13.0
    k.box((0, 0, 0.4), (W + 2, D + 2, 0.8), CONCRETE)
    k.box((0, 0, H / 2), (W - 0.6, D - 0.6, H), AGLASS)                         # glass box
    for i in range(31):                                                       # mullions (front + back)
        x = -W / 2 + i * W / 30
        for sy in (-1, 1):
            k.box((x, sy * D / 2, H / 2), (0.5, 0.6, H), CONCRETE)
    for z in (4.6, 9.0):                                                      # floor bands
        for sy in (-1, 1):
            k.box((0, sy * D / 2, z), (W, 0.7, 0.5), CONCRETE)
    for sx in (-1, 1):                                                        # cream end blocks
        k.box((sx * (W / 2 + 6), 0, H / 2 + 1), (12, D + 2, H + 2), CREAM)
        k.box((sx * (W / 2 + 6), -D / 2 - 1.05, H / 2 + 1), (8, 0.2, H - 2), AGLASS)
    # wave roof: lofted sine sheet, 2 m eaves front and back
    n = 24
    for sgn, z0 in ((1, 0.0), (-1, -0.45)):
        pass
    top, bot = [], []
    for i in range(n + 1):
        x = -W / 2 - 4 + (W + 8) * i / n
        z = H + 1.2 + 1.6 * math.sin(math.pi * 2 * i / n)
        top.append((x, z))
    bm = k.bm
    vs = [[bm.verts.new((x, y, z + dz)) for x, z in top] for y in (-D / 2 - 4, D / 2 + 4) for dz in (0.0, -0.6)]
    fs = []
    for a, b in ((vs[0], vs[2]), (vs[3], vs[1]), (vs[1], vs[0]), (vs[2], vs[3])):
        for i in range(n):
            fs.append(bm.faces.new([a[i], a[i + 1], b[i + 1], b[i]]))
    for v in (0, n):
        fs.append(bm.faces.new([vs[0][v], vs[1][v], vs[3][v], vs[2][v]]))
    k._tag(fs, CREAM)
    for sy in (-1, 1):   # gold fascia under the eaves
        k.box((0, sy * (D / 2 + 4.05), H + 0.5), (W + 8, 0.12, 0.5), JGOLD)
    for i in range(9):   # entrance canopy columns (front)
        x = -32 + i * 8
        k.lathe([(0.35, 0), (0.3, 8.0), (0.5, 8.3)], CONCRETE, (x, -D / 2 - 7, 0.8), 10)
    k.box((0, -D / 2 - 6, 9.2), (70, 14, 0.6), CREAM)
    k.box((0, -D / 2 - 13.05, 9.2), (70, 0.12, 0.6), JGOLD)
    return k


def hangar():
    """48 m wide, 40 m deep barrel-vault hangar, tin roof, open front (-Y), concrete back + side walls."""
    k = K(AMATS)
    W, D, R = 48.0, 40.0, 24.0
    k.box((0, 0, 0.05), (W, D, 0.1), CONCRETE)
    n = 16
    bm = k.bm
    arcs = []
    for y in (-D / 2, D / 2):
        for rr in (R, R - 0.6):
            arcs.append([bm.verts.new((rr * math.cos(math.pi * i / n), y, 4.0 + rr * 0.55 * math.sin(math.pi * i / n))) for i in range(n + 1)])
    fs = []
    for i in range(n):
        fs.append(bm.faces.new([arcs[0][i], arcs[2][i], arcs[2][i + 1], arcs[0][i + 1]]))   # outer
        fs.append(bm.faces.new([arcs[1][i], arcs[1][i + 1], arcs[3][i + 1], arcs[3][i]]))   # inner
        fs.append(bm.faces.new([arcs[0][i], arcs[0][i + 1], arcs[1][i + 1], arcs[1][i]]))   # front rim
    k._tag(fs, TIN)
    for sx in (-1, 1):
        k.box((sx * (R - 0.3), 0, 2.0), (0.6, D, 4.0), CONCRETE)
    back = [(R * math.cos(math.pi * i / n), 4.0 + R * 0.55 * math.sin(math.pi * i / n)) for i in range(n + 1)]
    k.slab([(-R, 0.0)] + list(reversed(back))[0:0] + [(x, z) for x, z in reversed(back)] + [(R, 0.0)], D / 2 - 0.5, D / 2, CONCRETE)
    k.ring([(x * 1.0, z) for x, z in [(-R, 0.0)] + [(x, z) for x, z in reversed(back)] + [(R, 0.0)]],
           [(x * 0.97, z * 0.97) for x, z in [(-R, 0.0)] + [(x, z) for x, z in reversed(back)] + [(R, 0.0)]], -D / 2 - 0.4, -D / 2, JGOLD) if False else None
    k.box((0, -D / 2 - 0.2, 4.0 + R * 0.55 + 0.3), (14, 0.3, 2.2), CREAM)    # name board (label in code)
    return k


def control_tower():
    k = K(AMATS)
    k.lathe([(3.2, 0), (3.2, 1.0), (2.4, 1.4), (2.1, 26.0)], CONCRETE, segs=12)
    k.lathe([(2.2, 26.0), (5.2, 26.4), (5.2, 27.0), (2.2, 27.0)], CONCRETE, segs=12, smooth=False)
    k.lathe([(4.6, 27.0), (5.4, 31.0)], AGLASS, segs=12, smooth=False)        # flared glass cab
    k.lathe([(5.8, 31.0), (5.8, 31.6), (1.0, 32.0)], CREAM, segs=12, smooth=False)
    k.lathe([(5.85, 31.0), (5.95, 31.3), (5.85, 31.6)], JGOLD, segs=12)
    k.lathe([(0.12, 32.0), (0.05, 36.0)], ADARK, segs=6)                       # antenna mast
    k.lathe([(0.3, 36.0), (0.0, 36.5)], JGOLD, segs=8)
    for i in range(3):
        a = 2 * math.pi * i / 3
        k.box((1.2 * math.cos(a), 1.2 * math.sin(a), 33.5), (0.08, 0.08, 3.0), ADARK)
    return k


# ------------------------------------------------------------------ export
def clear():
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def export(name, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    path = os.path.abspath(os.path.join(OUT, name + ".glb"))
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_apply=True)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs if o.type == "MESH")
    print(f"[air] {name}: {tris} tris -> {path}")


if __name__ == "__main__":
    clear()
    body = jet_body().finish("Jet")
    gn, gn_top = gear(True)
    gm, gm_top = gear(False)
    nose = gn.finish("GearNose")
    nose.location = (0, NOSE_Y - 2.6, gn_top)
    mains = []
    main = K(JMATS)
    for sx in (-1, 1):
        put(main, gm, Matrix.Translation((sx * 1.9, 0, 0)))
    gmain = main.finish("GearMain")
    gmain.location = (0, 0, gm_top)
    # origin = ground under the main gear: body sits so the main gear axle is at y 0
    body.location = (0, -(NOSE_Y - 8.2) + 0.0, 0)
    nose.location.y += body.location.y
    jet_obs = [body, nose, gmain]
    export("jet", jet_obs)
    hb = heli_body().finish("Heli")
    hr = heli_rotor().finish("Rotor")
    hr.location = H_ROTOR
    hf = heli_fan().finish("Fan")
    hf.location = H_FAN
    heli_obs = [hb, hr, hf]
    export("heli", heli_obs)
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    renders = []
    if "--render" in argv:
        renders.append(("jet", list(jet_obs)))
    for name, fn in (("terminal", terminal), ("hangar", hangar), ("tower", control_tower)):
        if "--render" in argv and name != "jet":
            for o in list(bpy.context.scene.objects):
                o.hide_render = True
        ob = fn().finish(name)
        export(name, [ob])
    if "--render" in argv:   # jet 3/4 view, Workbench, then a kit line-up
        sc = bpy.context.scene
        for m in JMATS + AMATS:
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            m.diffuse_color = b.inputs["Base Color"].default_value
        sc.render.engine = "BLENDER_WORKBENCH"
        sh = sc.display.shading
        sh.light, sh.color_type, sh.show_shadows, sh.show_cavity = "STUDIO", "MATERIAL", True, True
        sc.render.resolution_x, sc.render.resolution_y = 1280, 720
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        sc.collection.objects.link(cam)
        sc.camera = cam
        out = os.path.abspath(argv[argv.index("--render") + 1])
        shots = [("jet", (17, 16, 7), (0, 0, 2), 35), ("jet_side", (-26, -3, 3), (0, -1, 2.5), 40),
                 ("kit", (-60, -190, 70), (0, -40, 8), 30)]
        objs = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH"}
        for o in objs.values():
            o.hide_render = False
        objs["terminal"].location = (-40, -20, 0)
        objs["hangar"].location = (60, -20, 0)
        objs["tower"].location = (10, 10, 0)
        for o in jet_obs:
            o.location.x += 0
        for tag, loc, tgt, lens in shots:
            if tag == "kit":
                for o in jet_obs:
                    o.location.y -= 70
            cam.location = loc
            cam.data.lens = lens
            cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = out.replace(".png", f"_{tag}.png")
            bpy.ops.render.render(write_still=True)
            print("[air] render ->", sc.render.filepath)
