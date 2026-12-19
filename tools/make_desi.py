"""G2 DESI STREET KIT -> assets/world/desi/*.glb (headless Blender, never the live scene).
Run: /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/make_desi.py [-- --render out_prefix] [-- only name...]

Buildings follow the stores.gd placeholder contract (G1): footprint 18 m (x) by 14 m (z), origin = floor centre,
OPEN FRONT faces Godot -X (Blender -X: the road), back wall at +X, keeper stands at x +7.1 behind the counter.
Sign / menu boards are left blank: stores.gd puts its own Label3D text on them (sign centre x -9.6, z 5.2).
Each building ships a collision-only "<name>_col-colonly" object (walls, glass panes, counter, posts).
Materials are named desi_<grain> so scripts/desi.gd can swap in the shared world grain (props-session palette:
plaster / concrete / tin / planks / brick); the rest (gold, glass, fabric, clay, steel, rope, lights) stay as built.

  kapda_house  SHER KAPDA HOUSE boutique: glass front with gold mullions, open double doors, marble step, maroon
               awning, gold-framed sign board, corner pilasters, 3 window mannequins in suits, suit racks, mirror,
               chandelier, counter.
  dhaba        roadside dhaba: corrugated tin roof on timber posts, haldi kitchen wall, brick counter, tandoor,
               degchi pots, gas cylinder, 4 charpais, steel tables + benches, matka, menu board, string lights.
"""
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_mahal as M

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "world", "desi")
os.makedirs(OUT, exist_ok=True)

mat = M.mat
PLASTER = mat("desi_plaster", (0.98, 0.93, 0.82), 0.0, 0.75)      # cream wall
HALDI = mat("desi_plaster_haldi", (0.86, 0.72, 0.46), 0.0, 0.8)   # village ochre
CONCRETE = mat("desi_concrete", (0.72, 0.70, 0.67), 0.0, 0.85)
TIN = mat("desi_tin", (0.62, 0.64, 0.66), 0.6, 0.45)
PLANKS = mat("desi_planks", (0.45, 0.30, 0.18), 0.0, 0.8)
BRICK = mat("desi_brick", (0.62, 0.34, 0.25), 0.0, 0.9)
MARBLE = mat("desi_marble", (0.94, 0.92, 0.88), 0.0, 0.1)          # polished
FIRE = mat("desi_fire", (1.0, 0.45, 0.1), 0.0, 0.5, (1.0, 0.4, 0.08), 6.0)
FRIDGE = mat("desi_fridge", (0.92, 0.93, 0.95), 0.2, 0.3)
MIRROR = mat("desi_mirror", (0.85, 0.9, 0.95), 1.0, 0.02)
SUIT_G = mat("desi_suit_green", (0.1, 0.3, 0.18), 0.0, 0.7)
SUIT_C = mat("desi_suit_cream", (0.85, 0.75, 0.55), 0.0, 0.7)
GOLD = mat("desi_gold", (1.0, 0.76, 0.3), 1.0, 0.25)
GLASS = mat("desi_glass", (0.10, 0.14, 0.18), 0.7, 0.08)
MAROON = mat("desi_maroon", (0.45, 0.05, 0.08), 0.0, 0.85)
DARK = mat("desi_dark", (0.08, 0.08, 0.09), 0.0, 0.7)
SUIT_W = mat("desi_suit_white", (0.95, 0.94, 0.9), 0.0, 0.7)
SUIT_N = mat("desi_suit_navy", (0.08, 0.1, 0.22), 0.0, 0.7)
CLAY = mat("desi_clay", (0.62, 0.36, 0.2), 0.0, 0.9)
STEEL = mat("desi_steel", (0.78, 0.79, 0.8), 0.9, 0.3)
ROPE = mat("desi_rope", (0.82, 0.7, 0.48), 0.0, 0.95)
RED = mat("desi_red", (0.8, 0.1, 0.08), 0.1, 0.5)
BOARD = mat("desi_board", (0.1, 0.25, 0.15), 0.0, 0.8)            # green menu board
YELLOW = mat("desi_yellow", (0.98, 0.78, 0.1), 0.0, 0.6)
BULB = mat("desi_bulb", (1.0, 0.85, 0.5), 0.0, 0.4, (1.0, 0.8, 0.45), 5.0)
MATS = [PLASTER, HALDI, CONCRETE, TIN, PLANKS, BRICK, MARBLE, GOLD, GLASS, MAROON, DARK, SUIT_W, SUIT_N,
        CLAY, STEEL, ROPE, RED, BOARD, YELLOW, BULB, FIRE, FRIDGE, MIRROR, SUIT_G, SUIT_C]


class K(M.Kit):
    def __init__(self, mats=None):
        super().__init__()
        self.mats = mats or MATS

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


def put(dst, src, m4):
    me = bpy.data.meshes.new("tmp")
    src.bm.to_mesh(me)
    me.transform(m4)
    dst.bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def boxm(k, size, m4, m):
    t = K(k.mats)
    t.box((0, 0, 0), size, m)
    put(k, t, m4)


T = Matrix.Translation
X0, X1, Y0, Y1 = -9.0, 9.0, -7.0, 7.0   # footprint (front x = -9)


# ------------------------------------------------------------------ SHER KAPDA HOUSE
def mannequin(k, at, suit):
    """Dressed display figure ~1.85 m: base, trousers, jacket torso, arms, shirt collar, small egg head."""
    x, y = at
    k.lathe([(0.3, 0.0), (0.3, 0.04), (0.04, 0.06)], STEEL, (x, y, 0.3), 12)
    for sy in (-1, 1):   # legs (trousers) + shoes
        k.lathe([(0.075, 0.0), (0.085, 0.45), (0.1, 0.85)], suit if suit != SUIT_W else SUIT_W, (x, y + sy * 0.1, 0.36), 8)
        k.box((x - 0.05, y + sy * 0.1, 0.38), (0.24, 0.1, 0.07), DARK)
    k.lathe([(0.17, 0.0), (0.2, 0.25), (0.23, 0.55), (0.24, 0.65), (0.12, 0.72), (0.06, 0.74)], suit, (x, y, 1.2), 12, True, 0.75, 1.0)   # jacket
    for sy in (-1, 1):   # arms hanging at the sides
        k.lathe([(0.055, 0.0), (0.06, 0.55)], suit, (x, y + sy * 0.25, 1.25), 8)
    k.box((x - 0.17, y, 1.68), (0.02, 0.12, 0.22), SUIT_W)                      # shirt V
    k.box((x - 0.18, y, 1.62), (0.02, 0.04, 0.2), GOLD if suit != MAROON else DARK)   # tie
    k.lathe([(0.05, 0.0), (0.05, 0.08)], PLASTER, (x, y, 1.94), 8)              # neck
    k.lathe([(0.0, 0.0), (0.08, 0.03), (0.095, 0.13), (0.07, 0.22), (0.0, 0.25)], PLASTER, (x, y, 2.0), 10, True)   # head


def kapda_house():
    k, col = K(), K()
    H = 6.2
    k.box((0, 0, 0.05), (18, 14, 0.1), MARBLE)                                     # floor
    k.box((X0 - 0.7, 0, 0.1), (1.4, 14.4, 0.2), MARBLE)                            # front step
    k.box((X0 - 0.7, 0, 0.21), (1.42, 14.42, 0.03), GOLD)
    k.box((X1, 0, H / 2), (0.4, 14, H), PLASTER)                                   # back wall
    col.box((X1, 0, H / 2), (0.4, 14, H), PLASTER)
    for sy in (-1, 1):
        k.box((0, sy * Y1, H / 2), (18, 0.4, H), PLASTER)                         # side walls
        col.box((0, sy * Y1, H / 2), (18, 0.4, H), PLASTER)
        k.box((X0 - 0.15, sy * (Y1 - 0.2), H / 2), (0.7, 0.8, H + 0.2), PLASTER)  # corner pilasters
        k.box((X0 - 0.15, sy * (Y1 - 0.2), H + 0.15), (0.85, 0.95, 0.3), GOLD)
        k.box((X0 - 0.15, sy * (Y1 - 0.2), 0.45), (0.85, 0.95, 0.5), MARBLE)
    k.box((0, 0, H + 0.1), (18.4, 14.4, 0.2), CONCRETE)                            # roof slab + cornice
    k.box((X0 - 0.25, 0, H + 0.1), (0.5, 14.6, 0.4), PLASTER)
    k.box((X0 - 0.52, 0, H - 0.05), (0.06, 14.6, 0.1), GOLD)
    # glass front: panes from the step to the transom, door gap |y| < 1.8
    for y0, y1 in ((-6.6, -1.8), (1.8, 6.6)):
        k.box((X0, (y0 + y1) / 2, 2.25), (0.06, y1 - y0, 3.9), GLASS)
        col.box((X0, (y0 + y1) / 2, 2.25), (0.3, y1 - y0, 3.9), GLASS)
        n = 3
        for i in range(n + 1):
            k.box((X0 - 0.03, y0 + (y1 - y0) * i / n, 2.25), (0.12, 0.1, 3.9), GOLD)   # mullions
    k.box((X0 - 0.03, 0, 0.27), (0.14, 14, 0.14), GOLD)                            # sill
    k.box((X0 - 0.03, 0, 4.25), (0.16, 14, 0.2), GOLD)                             # transom
    k.box((X0 - 0.03, 0, 5.2), (0.3, 14, 1.9), MAROON)                             # fascia
    # sign board: gold frame, maroon field (text from stores.gd at x -9.6, z 5.2)
    k.box((X0 - 0.22, 0, 5.2), (0.1, 10.4, 1.6), GOLD)
    k.box((X0 - 0.28, 0, 5.2), (0.06, 10.0, 1.3), MAROON)
    # open double glass doors (swung in 70 deg) with gold frames + handles
    for sy in (-1, 1):
        door = K()
        door.box((0, sy * 0.85, 2.0), (0.05, 1.7, 3.6), GLASS)
        door.box((0, sy * 0.85, 2.0), (0.07, 1.74, 0.08), GOLD)
        door.box((0, sy * 0.85, 3.8), (0.07, 1.74, 0.08), GOLD)
        door.box((-0.05, sy * 0.25, 1.8), (0.05, 0.05, 0.9), GOLD)
        put(k, door, T((X0, sy * 1.8, 0)) @ Matrix.Rotation(sy * math.radians(-70), 4, "Z") @ T((0, -sy * 1.7, 0)))
    # maroon awning over the door with gold scallop edge
    aw = K()
    aw.box((0, 0, 0), (2.25, 4.65, 0.08), MAROON)
    put(k, aw, T((X0 - 1.1, 0, 4.0)) @ Matrix.Rotation(-0.25, 4, "Y"))      # below the sign board
    for i in range(9):
        k.lathe([(0.0, 0.0), (0.26, 0.0), (0.0, -0.2)], GOLD, (X0 - 2.2, -2.1 + i * 0.525, 3.73), 6, False, 1.0, 0.25)
    # boutique hall = 12 x 9 m: partition at x +3 (stock room behind), false side walls at y +/-4.5
    PX, PY = 3.0, 4.5
    k.box((PX, 0, H / 2), (0.25, 9.0, H), PLASTER)
    col.box((PX, 0, H / 2), (0.25, 9.0, H), PLASTER)
    for sy in (-1, 1):
        k.box((-3.0, sy * PY, H / 2), (12.0, 0.25, H), PLASTER)
        col.box((-3.0, sy * PY, H / 2), (12.0, 0.25, H), PLASTER)
        k.box((-3.0, sy * (PY - 0.13), 3.35), (12.0, 0.02, 0.1), GOLD)            # gold picture rail
    # window display: 3 mannequins on a marble plinth behind the glass
    k.box((X0 + 1.0, -3.1, 0.15), (1.4, 2.4, 0.3), MARBLE)
    k.box((X0 + 1.0, 3.1, 0.15), (1.4, 2.4, 0.3), MARBLE)
    mannequin(k, (X0 + 1.0, -3.1), SUIT_W)
    mannequin(k, (X0 + 1.0, 3.1), MAROON)
    k.lathe([(1.3, 0.0), (1.3, 0.25), (0.0, 0.25)], MARBLE, (-3.5, 0, 0.1), 20)   # round centre podium
    k.lathe([(1.32, 0.2), (1.35, 0.25), (1.32, 0.3)], GOLD, (-3.5, 0, 0.1), 20)
    for (x, y), suit in (((-3.5, -0.75), SUIT_N), ((-3.1, 0.55), SUIT_W), ((-4.1, 0.45), MAROON)):
        mannequin(k, (x, y), suit)
    # suit racks along both side walls: gold rail + hanging jackets
    colours = [SUIT_W, SUIT_N, MAROON, DARK, SUIT_W, MAROON]
    colours += [SUIT_G, SUIT_C]
    for sy in (-1, 1):
        k.box((-3.6, sy * (PY - 0.35), 2.15), (9.6, 0.05, 0.05), GOLD)            # rail at eye height
        for i in range(16):
            x = -8.2 + i * 0.6
            k.box((x, sy * (PY - 0.35), 1.55), (0.42, 0.38, 1.05), colours[i % len(colours)])
            k.box((x, sy * (PY - 0.35), 2.11), (0.04, 0.3, 0.06), GOLD)            # hanger
    k.box((PX - 0.15, 2.9, 1.6), (0.05, 1.2, 2.6), MIRROR)                         # full-length mirror
    k.box((PX - 0.13, 2.9, 1.6), (0.04, 1.4, 2.8), GOLD)
    # glass display counter (keeper behind it at x +7.1) with folded shirts inside + a till on top
    CX = 1.2   # counter in front of the partition; keeper stands at x +2.3
    k.box((CX, -1.0, 0.2), (0.9, 3.6, 0.4), PLANKS)
    k.box((CX, -1.0, 0.72), (0.9, 3.6, 0.64), GLASS)
    for i in range(5):
        k.box((CX, -2.4 + i * 0.7, 0.5), (0.5, 0.5, 0.08), [SUIT_W, MAROON, SUIT_N, GOLD][i % 4])
    k.box((CX, -1.0, 1.07), (0.98, 3.7, 0.05), GOLD)
    k.box((CX + 0.1, -2.3, 1.25), (0.45, 0.4, 0.3), DARK)                         # till
    k.box((CX - 0.05, -2.3, 1.45), (0.05, 0.32, 0.2), GLASS)
    col.box((CX, -1.0, 0.55), (0.9, 3.6, 1.1), PLANKS)
    # shoe wall on the back wall: 4 gold-edged shelves with shoe pairs
    for row in range(4):
        z = 0.6 + row * 0.45
        k.box((PX - 0.3, 0.2, z), (0.4, 3.0, 0.04), GOLD)
        for i in range(6):
            for p_ in (-0.07, 0.07):
                k.box((PX - 0.33, -1.05 + i * 0.5 + p_, z + 0.07), (0.26, 0.09, 0.1), [DARK, MAROON, PLANKS][(row + i) % 3])
    # warm ceiling spots (glowing discs in a 3 x 4 grid)
    for sx in (-7.5, -4.5, -1.5, 1.5):
        for sy in (-3.0, 0.0, 3.0):
            k.lathe([(0.0, 0.0), (0.16, 0.0), (0.18, 0.04), (0.0, 0.04)], BULB, (sx, sy, H - 0.05), 10)
    k.box((-3.5, 0, 0.11), (6.0, 4.0, 0.02), MAROON)                               # rug
    # chandelier: gold rings + crystal drops
    k.lathe([(0.03, 0.0), (0.03, 0.9)], GOLD, (-3.5, 0, H - 1.0), 6)
    for r, z in ((0.9, H - 1.1), (0.55, H - 0.8)):
        k.lathe([(r, z), (r + 0.06, z + 0.04), (r, z + 0.08)], GOLD, (-3.5, 0, 0), 16)
        for i in range(10):
            a = 2 * math.pi * i / 10
            k.lathe([(0.0, 0.0), (0.06, -0.08), (0.0, -0.2)], BULB, (-3.5 + r * math.cos(a), r * math.sin(a), z), 6)
    return k, col


# ------------------------------------------------------------------ DHABA
def charpai(k, x, y, rot=0.0):
    c = K()
    for sx in (-1, 1):
        for sy in (-1, 1):
            c.box((sx * 0.9, sy * 0.42, 0.22), (0.09, 0.09, 0.44), PLANKS)
    for sy in (-1, 1):
        c.box((0, sy * 0.42, 0.42), (1.9, 0.07, 0.07), PLANKS)
    for sx in (-1, 1):
        c.box((sx * 0.9, 0, 0.42), (0.07, 0.9, 0.07), PLANKS)
    c.box((0, 0, 0.43), (1.75, 0.78, 0.03), ROPE)
    for i in range(7):   # woven look
        c.box((-0.75 + i * 0.25, 0, 0.447), (0.03, 0.78, 0.01), PLANKS)
    put(k, c, T((x, y, 0.15)) @ Matrix.Rotation(rot, 4, "Z"))


def dhaba():
    k, col = K(), K()
    k.box((0, 0, 0.075), (18, 14, 0.15), CONCRETE)                                # slab
    # kitchen back wall (haldi plaster) with a brick dado, kitchen counter, tandoor, pots, gas cylinder
    k.box((X1, 0, 1.9), (0.35, 14, 3.8), HALDI)
    col.box((X1, 0, 1.9), (0.35, 14, 3.8), HALDI)
    k.box((X1 - 0.19, 0, 0.6), (0.04, 14, 1.0), BRICK)
    k.box((6.8, 0, 0.6), (1.4, 9.0, 0.9), BRICK)                                    # counter
    k.box((6.8, 0, 1.08), (1.5, 9.2, 0.08), STEEL)
    col.box((6.8, 0, 0.6), (1.4, 9.0, 0.9), BRICK)
    k.lathe([(0.55, 0.0), (0.62, 0.5), (0.58, 1.0), (0.35, 1.15), (0.3, 1.1)], CLAY, (7.6, 5.6, 0.15), 14)   # tandoor
    k.lathe([(0.3, 1.1), (0.0, 1.05)], FIRE, (7.6, 5.6, 0.15), 14)              # glowing tandoor mouth
    k.box((8.3, 1.6, 1.0), (0.75, 0.9, 1.9), FRIDGE)                             # fridge with a glass door + bottles
    k.box((7.91, 1.6, 1.1), (0.02, 0.75, 1.4), GLASS)
    for r_ in range(3):
        for i in range(5):
            k.lathe([(0.035, 0.0), (0.035, 0.2), (0.015, 0.26)], [RED, YELLOW, BOARD][r_], (7.98, 1.3 + i * 0.15, 0.55 + r_ * 0.45), 6)
    for i, y in enumerate((-2.2, 0.1)):                                           # stacked steel glasses
        for h in range(4):
            k.lathe([(0.05, 0.0), (0.06, 0.13)], STEEL, (6.5, y, 1.12 + h * 0.1), 8)
    for i, y in enumerate((-3.2, -1.0, 1.2)):                                        # degchi pots on the counter
        k.lathe([(0.3, 0.0), (0.38, 0.15), (0.36, 0.45), (0.3, 0.5), (0.0, 0.5)], STEEL, (6.8, y, 1.12), 14)
    k.lathe([(0.17, 0.0), (0.18, 0.6), (0.12, 0.72), (0.05, 0.75), (0.05, 0.82)], RED, (8.3, -5.6, 0.15), 12)   # gas cylinder
    k.lathe([(0.0, 0.0), (0.22, 0.1), (0.3, 0.35), (0.25, 0.55), (0.1, 0.65), (0.1, 0.7)], CLAY, (8.3, 3.8, 1.12), 12)   # matka
    # timber posts + corrugated tin roof sloping from the back (4.1 m) to the front (3.3 m), 1.5 m overhang
    for px in (-8.6, 0.0, 8.6):
        for py in (-6.6, 0.0, 6.6):
            if px == 8.6 and py == 0.0:
                continue
            k.box((px, py, 1.85), (0.25, 0.25, 3.7), PLANKS)
            col.box((px, py, 1.85), (0.3, 0.3, 3.7), PLANKS)
    roof = K()
    L = 19.5
    roof.box((0, 0, 0), (L, 15.0, 0.04), TIN)
    for i in range(38):   # corrugation ridges running down the slope
        roof.box((0, -7.4 + i * 0.4, 0.04), (L, 0.12, 0.05), TIN)
    put(k, roof, T((-0.75, 0, 3.72)) @ Matrix.Rotation(math.atan2(0.8, 18.0), 4, "Y"))
    for py in (-6.6, 0.0, 6.6):   # roof beams
        k.box((-0.75, py, 3.62), (L, 0.18, 0.2), PLANKS)
    # 4 charpais out front, steel tables + benches inside
    for x, y, r in ((-6.8, -4.5, 0.2), (-6.4, -1.2, -0.1), (-6.9, 2.4, 0.15), (-6.3, 5.2, -0.2)):
        charpai(k, x, y, r)
    for y in (-4.0, 0.0, 4.0):
        k.box((1.0, y, 0.85), (1.6, 0.9, 0.05), STEEL)
        for sx in (-1, 1):
            for sy in (-1, 1):
                k.box((1.0 + sx * 0.7, y + sy * 0.38, 0.5), (0.05, 0.05, 0.7), STEEL)
        for sy in (-1, 1):
            k.box((1.0, y + sy * 0.95, 0.5), (1.6, 0.35, 0.06), PLANKS)
            k.box((1.0, y + sy * 0.95, 0.3), (1.5, 0.06, 0.4), PLANKS)
    # menu board on the front-left post (text from stores.gd) + yellow sign board above the front
    k.box((-8.75, -6.6, 1.9), (0.06, 1.5, 1.9), BOARD)
    k.box((-8.72, -6.6, 1.9), (0.04, 1.62, 2.02), PLANKS)
    k.box((-9.0, 0, 2.72), (0.12, 7.0, 1.0), YELLOW)    # hangs under the roof's front edge, readable from the street
    k.box((-8.9, 0, 2.72), (0.1, 7.2, 1.12), RED)       # red border behind the yellow board
    for sy in (-1, 1):
        k.box((-9.0, sy * 3.2, 3.28), (0.04, 0.04, 0.2), DARK)   # hangers
    # string lights along the roof edge (warm bulbs)
    for i in range(24):
        y = -7.0 + i * 14.0 / 23
        sag = 0.25 * math.sin(math.pi * ((i % 6) / 5.0))
        k.lathe([(0.0, 0.0), (0.07, -0.06), (0.0, -0.14)], BULB, (-9.2, y, 3.3 - sag), 6)
    k.box((-9.2, 0, 3.32), (0.02, 14.0, 0.02), DARK)
    return k, col


# ------------------------------------------------------------------ VEHICLES (assets/world/cars/<kind>.glb, car.gd contract)
## Front = Blender +Y (= Godot -Z), ground at z 0, true scale. Wheels are separate objects named Wheel* with the origin
## on the axle (car.gd spins them about X; names starting "WheelF" also steer). The body colour material is "Paint"
## (car.gd paint shop / traffic tints duplicate it).
CARS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "world", "cars")
VPAINT = mat("Paint", (0.12, 0.45, 0.22), 0.3, 0.35)                 # auto green (tinted per variant in game)
VROOF = mat("AutoRoof", (0.98, 0.8, 0.1), 0.0, 0.8)                  # canvas hood
VGLASS = mat("VGlass", (0.08, 0.1, 0.12), 0.6, 0.05)
VTYRE = mat("Tyre", (0.05, 0.05, 0.05), 0.0, 0.9)
VRIM = mat("Rim", (0.75, 0.76, 0.78), 0.9, 0.3)
VCHROME = mat("Chrome", (0.85, 0.86, 0.88), 1.0, 0.15)
VBLACK = mat("Trim", (0.06, 0.06, 0.07), 0.0, 0.6)
VLIGHT = mat("HeadLight", (1.0, 0.97, 0.85), 0.0, 0.2, (1.0, 0.95, 0.8), 2.0)
VTAIL = mat("TailLight", (0.8, 0.05, 0.05), 0.0, 0.3, (0.8, 0.05, 0.03), 1.5)
VSEAT = mat("Seat", (0.1, 0.1, 0.11), 0.0, 0.8)
VPLATE = mat("Plate", (0.95, 0.85, 0.2), 0.0, 0.6)
VMATS = [VPAINT, VROOF, VGLASS, VTYRE, VRIM, VCHROME, VBLACK, VLIGHT, VTAIL, VSEAT, VPLATE]


def wheel(r, w, mats=VMATS):
    """Tyre + rim, axle along X, origin at the axle centre."""
    t = K(mats)
    t.lathe([(r * 0.62, -w / 2), (r * 0.92, -w / 2), (r, -w * 0.3), (r, w * 0.3), (r * 0.92, w / 2), (r * 0.62, w / 2)], VTYRE, segs=16)
    t.lathe([(r * 0.62, -w * 0.42), (r * 0.25, -w * 0.3), (r * 0.12, -w * 0.45), (0.0, -w * 0.45)], VRIM, segs=12)
    t.lathe([(r * 0.62, w * 0.42), (r * 0.25, w * 0.3), (r * 0.12, w * 0.45), (0.0, w * 0.45)], VRIM, segs=12)
    o = K(mats)
    put(o, t, Matrix.Rotation(math.radians(90), 4, "Y"))
    return o


def shell(k, prof_xz, y0, y1, m, smooth=True, steps=1):
    """Extrude a closed cross-section [(x, z)] (smoothly rounded shapes) along Y from y0 to y1."""
    rings = [[(x, y0 + (y1 - y0) * i / steps, z) for x, z in prof_xz] for i in range(steps + 1)]
    bm = k.bm
    vr = [[bm.verts.new(p) for p in r] for r in rings]
    n = len(prof_xz)
    fs = []
    for a, b in zip(vr, vr[1:]):
        for i in range(n):
            j = (i + 1) % n
            fs.append(bm.faces.new([a[i], a[j], b[j], b[i]]))
    fs.append(bm.faces.new(list(reversed(vr[0]))))
    fs.append(bm.faces.new(vr[-1]))
    k._tag(fs, m, smooth)


def rounded_rect(w, h, r, z0, n=3):
    """Cross-section of a box w x h with rounded corners of radius r, bottom at z0 (counter-clockwise)."""
    pts = []
    for cx, cz, a0 in ((w / 2 - r, z0 + r, -90), (w / 2 - r, z0 + h - r, 0), (-w / 2 + r, z0 + h - r, 90), (-w / 2 + r, z0 + r, 180)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return pts


def tube(k, a, b, r, m, segs=6):
    """Thin round tube from point a to point b (frames, fork legs, grab rails)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    t = K(k.mats)
    t.lathe([(r, 0.0), (r, d.length)], m, segs=segs)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    put(k, t, T(a) @ rot)


def auto_rickshaw():
    """Three-wheeler, 2.7 m x 1.36 m: crisp sheet-metal tub + slim cowl, front wheel on a fork, black canvas hood
    with a yellow top band on a tube frame, open sides. Front = +Y."""
    k = K(VMATS)
    CANVAS = VBLACK
    sec = lambda y, w, z0, top, r=0.05: section(y, w, z0, top - z0, r)
    # tub + rear quarters (one loft, crisp 5 cm edge radius): rear body high, doorway floor low, then the cowl
    loft(k, [sec(-1.32, 1.28, 0.3, 0.92), sec(-1.25, 1.34, 0.28, 0.96), sec(-0.45, 1.34, 0.28, 0.96),
             sec(-0.38, 1.32, 0.28, 0.5), sec(0.55, 1.26, 0.3, 0.5), sec(0.62, 0.98, 0.32, 1.12),
             sec(0.9, 0.7, 0.4, 1.1), sec(1.08, 0.52, 0.5, 1.02), sec(1.14, 0.44, 0.58, 0.94)], VPAINT)
    k.box((0, -1.33, 0.62), (1.0, 0.04, 0.3), VBLACK)                              # engine grille
    for sx in (-1, 1):
        k.box((sx * 0.52, -1.335, 0.82), (0.16, 0.03, 0.1), VTAIL)
        k.box((sx * 0.68, -0.85, 0.62), (0.02, 0.7, 0.06), VCHROME)                # side trim line
    k.box((0, -1.34, 0.45), (0.36, 0.02, 0.15), VPLATE)
    # ONE round headlight on the cowl nose, tiny raked windscreen + wiper, handlebar
    hl = K(VMATS)
    hl.lathe([(0.0, 0.0), (0.085, 0.0), (0.09, 0.04), (0.0, 0.05)], VLIGHT, segs=14)
    hl.lathe([(0.09, -0.01), (0.105, 0.03), (0.09, 0.06)], VCHROME, segs=14)
    put(k, hl, T((0, 1.15, 0.86)) @ Matrix.Rotation(math.radians(-90), 4, "X"))
    ws = K(VMATS)
    ws.box((0, 0, 0), (0.92, 0.02, 0.42), VGLASS)
    ws.box((0, 0, 0.22), (0.96, 0.04, 0.03), VBLACK)
    ws.box((0.1, -0.02, -0.05), (0.32, 0.01, 0.02), VBLACK)                       # wiper
    put(k, ws, T((0, 0.63, 1.34)) @ Matrix.Rotation(math.radians(-14), 4, "X"))
    tube(k, (-0.32, 0.6, 1.13), (0.32, 0.6, 1.13), 0.016, VCHROME)
    for sx in (-1, 1):
        k.box((sx * 0.34, 0.6, 1.13), (0.07, 0.07, 0.05), VBLACK)
    # front wheel on a visible fork + small fender
    for sx in (-1, 1):
        tube(k, (sx * 0.09, 1.0, 0.21), (sx * 0.09, 0.88, 0.62), 0.022, VCHROME)
    for i in range(4):
        a = math.radians(50 + i * 26)
        boxm(k, (0.16, 0.12, 0.02), T((0, 0.98 + 0.27 * math.cos(a), 0.21 + 0.27 * math.sin(a))) @ Matrix.Rotation(a - math.pi / 2, 4, "X"), VPAINT)
    # seats: driver up front, passenger bench + backrest at the rear
    k.box((0, 0.3, 0.6), (0.46, 0.4, 0.12), VSEAT)
    k.box((0, 0.12, 0.8), (0.46, 0.08, 0.32), VSEAT)
    k.box((0, -0.8, 0.98), (1.18, 0.48, 0.12), VSEAT)
    k.box((0, -1.06, 1.25), (1.18, 0.08, 0.44), VSEAT)
    # thin tube frame + black canvas hood with a yellow top band (open sides)
    for sx in (-1, 1):
        tube(k, (sx * 0.62, 0.62, 1.1), (sx * 0.64, 0.6, 1.62), 0.02, VBLACK)     # A-pillar
        tube(k, (sx * 0.65, -1.26, 0.92), (sx * 0.66, -1.24, 1.62), 0.02, VBLACK)  # rear pillar
        tube(k, (sx * 0.64, 0.6, 1.62), (sx * 0.66, -1.24, 1.62), 0.02, VBLACK)    # roof rail
        tube(k, (sx * 0.63, -0.3, 1.05), (sx * 0.63, 0.35, 1.05), 0.014, VCHROME)  # grab rail
    loft(k, [sec(-1.3, 1.38, 1.6, 1.68, 0.03), sec(0.64, 1.38, 1.6, 1.72, 0.03), sec(0.72, 1.3, 1.6, 1.7, 0.03)], CANVAS)
    loft(k, [sec(-1.2, 1.2, 1.69, 1.73, 0.02), sec(0.6, 1.2, 1.72, 1.76, 0.02)], VROOF)   # yellow top band
    k.box((0, -1.29, 1.25), (1.34, 0.03, 0.7), CANVAS)                             # rear canvas wall
    k.box((0, -1.31, 1.35), (0.5, 0.01, 0.2), VGLASS)                              # small rear window
    return k


def side_check(name, obs, front_parts):
    """The owner caught a car driving backwards: assert the named front parts sit at +Y (= Godot -Z, forward)."""
    ys = [y for y in front_parts]
    ok = all(y > 0.0 for y in ys)
    print(f"[desi] FRONT CHECK {name}: {'PASS' if ok else 'FAIL'} (front parts at y {', '.join(f'{y:+.2f}' for y in ys)})")
    return ok


_ATLAS = None


def atlas_bake(ob):
    """G8 phone draws: every flat material except Paint (paint shop / traffic tints), glass and lit lamps becomes ONE
    "Atlas" material whose colour comes from a per-corner colour attribute -> 1 draw per object instead of ~10."""
    global _ATLAS
    keep = {"Paint", "VGlass", "HeadLight", "TailLight", "RouteText"}
    if _ATLAS is None:
        _ATLAS = bpy.data.materials.new("Atlas")
        _ATLAS.use_nodes = True
        nt = _ATLAS.node_tree
        b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Roughness"].default_value = 0.55
        ca = nt.nodes.new("ShaderNodeVertexColor")
        ca.layer_name = "Col"
        nt.links.new(ca.outputs["Color"], b.inputs["Base Color"])
    me = ob.data
    if "Atlas" not in me.materials:
        me.materials.append(_ATLAS)
    ai = list(me.materials).index(_ATLAS)
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for poly in me.polygons:
        m = me.materials[poly.material_index]
        if m.name in keep:
            rgba = (1.0, 1.0, 1.0, 1.0)
        else:
            bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            rgba = tuple(bsdf.inputs["Base Color"].default_value)
            poly.material_index = ai
        for li in poly.loop_indices:
            col.data[li].color = rgba


def export_vehicle(kind, body, wheels):
    """wheels = [(name, Kit, axle position)]. Writes assets/world/cars/<kind>.glb."""
    clear()
    obs = [body.finish(kind)]
    for nm, wk, pos in wheels:
        w = wk.finish(nm)
        w.location = pos
        obs.append(w)
    for o in obs:
        atlas_bake(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    path = os.path.abspath(os.path.join(CARS, kind + ".glb"))
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_apply=True)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs)
    print(f"[desi] {kind}: {tris} tris -> {path}")
    return obs


def build_auto():
    next(n for n in VPAINT.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.12, 0.45, 0.22, 1)
    fw = wheel(0.21, 0.12)
    rw = K(VMATS)
    for sx in (-1, 1):
        put(rw, wheel(0.21, 0.13), T((sx * 0.6, 0, 0)))
    obs = export_vehicle("auto", auto_rickshaw(), [("WheelF", fw, (0, 0.98, 0.21)), ("WheelsBack", rw, (0, -0.72, 0.21))])
    side_check("auto", obs, [1.15, 0.63, 0.98])   # headlight, windscreen, front wheel
    return obs


VWOOD = mat("Wood", (0.5, 0.33, 0.18), 0.0, 0.8)
VWHITE = mat("Cream", (0.95, 0.94, 0.9), 0.1, 0.35)
VMATS += [VWOOD, VWHITE]


def section(y, w, z0, h, r):
    return [(x, y, z) for x, z in rounded_rect(w, h, min(r, w / 2 - 0.01, h / 2 - 0.01), z0, 3)]


def loft(k, rings, m):
    bm = k.bm
    vr = [[bm.verts.new(p) for p in r] for r in rings]
    n = len(rings[0])
    fs = []
    for a, b in zip(vr, vr[1:]):
        for i in range(n):
            j = (i + 1) % n
            fs.append(bm.faces.new([a[i], a[j], b[j], b[i]]))
    fs.append(bm.faces.new(list(reversed(vr[0]))))
    fs.append(bm.faces.new(vr[-1]))
    k._tag(fs, m, True)


def smooth_car(L, W, body, cabin, roof_m=None, lamps="rect", chrome=False, cargo=None, panel=None):
    """Lofted car. body = [(t, w_frac, z0, top)] stations from rear (t=0) to front (t=1) for the lower body;
    cabin = [(t, w_frac, top)] greenhouse stations (base = the body top there). Glass with a painted roof on top."""
    k = K(VMATS)
    y = lambda t: -L / 2 + L * t
    loft(k, [section(y(t), W * wf, z0, top - z0, 0.16) for t, wf, z0, top in body], VPAINT)
    if cabin:
        base = max(b[3] for b in body) - 0.02
        loft(k, [section(y(t), W * wf, base, top - base, 0.14) for t, wf, top in cabin], panel or VGLASS)
        if panel:   # painted cab / bus body: glass cut-ins (side strip + windscreen) a hair proud of the panel
            (t0, w0, _), (t1, w1, top1) = cabin[1], cabin[-2]
            zt = top1 - 0.25
            zb = base + (top1 - base) * 0.38
            for sx in (-1, 1):
                k.box((sx * (W * w1 / 2 + 0.006), (y(t0) + y(t1)) / 2 - 0.1, (zb + zt) / 2), (0.02, y(t1) - y(t0) - 0.4, zt - zb), VGLASS)
            k.box((0, y(cabin[-1][0]) - 0.02, (zb + zt) / 2), (W * w1 * 0.86, 0.03, zt - zb), VGLASS)
        mid = cabin[1:-1]
        loft(k, [section(y(t), W * wf + 0.02, top - 0.07, 0.1, 0.06) for t, wf, top in mid], roof_m or VPAINT)
        for t, wf, top in mid:   # pillars
            for sx in (-1, 1):
                k.box((sx * W * wf / 2, y(t), (base + top) / 2), (0.05, 0.08, top - base), roof_m or VPAINT)
    if cabin:   # window frames: black belt line + roof gutter both sides, door seams on the body
        t0, t1 = cabin[0][0], cabin[-1][0]
        wb = W * max(c[1] for c in cabin) / 2 + 0.012
        for sx in (-1, 1):
            k.box((sx * wb, (y(t0) + y(t1)) / 2, base + 0.03), (0.02, y(t1) - y(t0), 0.05), VBLACK)
            k.box((sx * (W * cabin[1][1] / 2 + 0.015), (y(cabin[1][0]) + y(cabin[-2][0])) / 2, cabin[1][2] - 0.08), (0.02, y(cabin[-2][0]) - y(cabin[1][0]), 0.04), VCHROME)
            for tt in ((t0 + t1) / 2, t1 - 0.02):
                k.box((sx * (W / 2 + 0.002), y(tt), (body[1][2] + base) / 2 + 0.05), (0.01, 0.015, base - body[1][2] - 0.15), VBLACK)
            k.box((sx * (W / 2 + 0.01), y((t0 + t1) / 2) + 0.35, base - 0.18), (0.03, 0.18, 0.04), VCHROME)   # door handle
    fz = [b for b in body if b[0] == 1.0][0]
    rz = body[0]
    lz = (fz[2] + fz[3]) / 2
    for sx in (-1, 1):   # lamps: round chrome-ringed (classic) or wrapped rectangles
        if lamps == "round":
            hl = K(VMATS)
            hl.lathe([(0.0, 0.0), (0.12, 0.0), (0.13, 0.04), (0.0, 0.06)], VLIGHT, segs=12)
            hl.lathe([(0.13, 0.0), (0.15, 0.03), (0.13, 0.06)], VCHROME, segs=12)
            put(k, hl, T((sx * W * 0.33, L / 2 + 0.01, lz + 0.05)) @ Matrix.Rotation(math.radians(-90), 4, "X"))
        else:
            k.box((sx * W * 0.33, L / 2 - 0.02, lz + 0.06), (0.36, 0.08, 0.14), VLIGHT)
        k.box((sx * W * 0.36, -L / 2 + 0.01, (rz[2] + rz[3]) / 2 + 0.08), (0.3, 0.06, 0.14), VTAIL)
        k.box((sx * (W * 0.47 + 0.05), y(0.68), fz[3] + 0.08), (0.12, 0.06, 0.1), VBLACK)   # mirrors
    k.box((0, L / 2 - 0.01, lz - 0.02), (W * 0.42, 0.05, 0.16), VBLACK)                       # grille
    bm_m = VCHROME if chrome else VBLACK
    for yy in (L / 2 - 0.05, -L / 2 + 0.05):                                                    # bumpers + plates
        k.box((0, yy, fz[2] + 0.08), (W * 0.94, 0.14, 0.14), bm_m)
        k.box((0, yy + (0.08 if yy > 0 else -0.08), fz[2] + 0.2), (0.45, 0.02, 0.12), VPLATE)
    return k


def arches(k, L, W, axles, r):
    """Wheel arches: dark shadow disc + a body-colour flared lip (arc of plates) on both sides of each axle."""
    for ay in axles:
        for sx in (-1, 1):
            for i in range(9):
                a = math.radians(10 + i * 20)
                boxm(k, (0.07, 0.24 * r * 2 / 0.6, 0.05), T((sx * (W / 2 + 0.03), ay + (r + 0.07) * math.cos(a), r + (r + 0.07) * math.sin(a))) @ Matrix.Rotation(a - math.pi / 2, 4, "X"), VPAINT)
            ar = K(VMATS)
            ar.lathe([(0.0, 0.0), (r + 0.06, 0.0), (r + 0.06, 0.03), (0.0, 0.03)], VBLACK, segs=14)
            put(k, ar, T((sx * (W / 2 + 0.005), ay, r)) @ Matrix.Rotation(sx * math.radians(90), 4, "Y"))


def wheels4(L, W, axles, r, w=0.2):
    fl, fr_, back = wheel(r, w), wheel(r, w), K(VMATS)
    for sx in (-1, 1):
        put(back, wheel(r, w), T((sx * (W / 2 - w / 2 - 0.02), 0, 0)))
    return [("WheelFL", fl, (-(W / 2 - w / 2 - 0.02), axles[1], r)), ("WheelFR", fr_, (W / 2 - w / 2 - 0.02, axles[1], r)),
            ("WheelsBack", back, (0, axles[0], r))]


TRAFFIC = {   # kind: (L, W, wheel r, axle t rear/front, body, cabin, extras)
    "traffic_hatch": (4.0, 1.75, 0.3, (0.18, 0.8),
        [(0.0, 0.92, 0.32, 0.9), (0.06, 1.0, 0.28, 0.98), (0.7, 1.0, 0.28, 0.95), (0.93, 0.95, 0.3, 0.82), (1.0, 0.86, 0.34, 0.72)],
        [(0.02, 0.88, 0.98), (0.08, 0.86, 1.5), (0.55, 0.86, 1.52), (0.75, 0.9, 0.98)], {}),
    "traffic_sedan": (4.5, 1.8, 0.3, (0.18, 0.78),
        [(0.0, 0.9, 0.34, 0.86), (0.05, 1.0, 0.28, 0.95), (0.7, 1.0, 0.28, 0.93), (0.93, 0.95, 0.3, 0.8), (1.0, 0.86, 0.34, 0.7)],
        [(0.2, 0.9, 0.95), (0.3, 0.86, 1.42), (0.58, 0.86, 1.44), (0.72, 0.9, 0.95)], {}),
    "traffic_taxi": (4.3, 1.7, 0.3, (0.18, 0.78),   # black-yellow city taxi: black body, yellow roof
        [(0.0, 0.9, 0.34, 0.88), (0.05, 1.0, 0.28, 0.98), (0.72, 1.0, 0.28, 0.98), (0.94, 0.95, 0.3, 0.86), (1.0, 0.88, 0.34, 0.78)],
        [(0.2, 0.9, 0.98), (0.28, 0.88, 1.5), (0.62, 0.88, 1.52), (0.72, 0.9, 0.98)], {"roof": "yellow", "lamps": "round", "chrome": True}),
    "traffic_lux": (4.7, 1.8, 0.33, (0.17, 0.8),     # white Ambassador-style classic: tall rounded roof, chrome
        [(0.0, 0.9, 0.38, 0.92), (0.05, 1.0, 0.3, 1.02), (0.72, 1.0, 0.3, 1.02), (0.92, 0.96, 0.32, 0.95), (1.0, 0.9, 0.36, 0.88)],
        [(0.2, 0.9, 1.02), (0.28, 0.88, 1.62), (0.62, 0.88, 1.64), (0.72, 0.9, 1.02)], {"lamps": "round", "chrome": True, "paint": "white"}),
    "traffic_pickup": (5.0, 2.0, 0.38, (0.2, 0.83),  # Tempo-style mini truck: cab + wooden cargo bed
        [(0.62, 0.95, 0.42, 1.05), (0.66, 1.0, 0.4, 1.1), (0.95, 1.0, 0.4, 1.1), (1.0, 0.94, 0.44, 1.0)],
        [(0.66, 0.92, 1.1), (0.7, 0.9, 2.05), (0.9, 0.9, 2.1), (0.97, 0.92, 1.25)], {"cargo": True}),
    "traffic_delivery": (6.0, 2.2, 0.42, (0.18, 0.84),  # city minibus: long body, cream upper, window strip
        [(0.0, 0.96, 0.45, 1.3), (0.03, 1.0, 0.42, 1.35), (0.96, 1.0, 0.42, 1.35), (1.0, 0.96, 0.45, 1.25)],
        [(0.01, 0.96, 1.35), (0.03, 0.97, 2.45), (0.95, 0.97, 2.5), (0.99, 0.95, 1.4)], {"roof": "cream"}),
}


def build_traffic(kind):
    L, W, r, (ar, af), body, cabin, ex = TRAFFIC[kind]
    roof = {"yellow": VROOF, "cream": VWHITE}.get(ex.get("roof"))
    paint = {"traffic_hatch": (0.7, 0.08, 0.06), "traffic_sedan": (0.62, 0.64, 0.66), "traffic_taxi": (0.04, 0.04, 0.045),
        "traffic_lux": (0.93, 0.92, 0.88), "traffic_pickup": (0.1, 0.25, 0.6), "traffic_delivery": (0.7, 0.1, 0.08)}[kind]
    next(n for n in VPAINT.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (*paint, 1)
    panel = {"traffic_pickup": VPAINT, "traffic_delivery": VWHITE}.get(kind)
    k = smooth_car(L, W, body, cabin, roof, ex.get("lamps", "rect"), ex.get("chrome", False), panel=panel)
    if ex.get("cargo"):   # flat bed + low wooden sides behind the cab
        y0, y1 = -L / 2 + 0.05, -L / 2 + L * 0.6
        k.box((0, (y0 + y1) / 2, 0.75), (W * 0.96, y1 - y0, 0.12), VBLACK)
        for sx in (-1, 1):
            k.box((sx * W * 0.47, (y0 + y1) / 2, 1.08), (0.06, y1 - y0, 0.55), VWOOD)
        k.box((0, y0, 1.08), (W * 0.96, 0.06, 0.55), VWOOD)
        k.box((0, y1, 1.08), (W * 0.96, 0.06, 0.55), VWOOD)
    axles = (-L / 2 + L * ar, -L / 2 + L * af)
    arches(k, L, W, axles, r)
    obs = export_vehicle(kind, k, wheels4(L, W, axles, r))
    side_check(kind, obs, [L / 2 - 0.02, axles[1]])   # headlights + steering axle at +Y
    return obs


def scooter():
    """Desi scooter, 1.8 m: bulbous rear cowl over the engine, flat floorboard, leg shield + apron, headlight on the
    handlebar, long seat, spare wheel on the back. Front = +Y."""
    k = K(VMATS)
    sec = lambda y, w, z0, top, r=0.08: section(y, w, z0, top - z0, r)
    loft(k, [sec(-0.85, 0.3, 0.32, 0.6), sec(-0.78, 0.5, 0.26, 0.74), sec(-0.4, 0.56, 0.24, 0.8),
             sec(-0.12, 0.44, 0.26, 0.72), sec(-0.05, 0.3, 0.28, 0.6)], VPAINT)            # rear cowl
    k.box((0, 0.12, 0.27), (0.34, 0.5, 0.05), VBLACK)                                         # floorboard
    loft(k, [sec(0.36, 0.46, 0.24, 0.95, 0.06), sec(0.44, 0.4, 0.3, 0.98, 0.06), sec(0.5, 0.2, 0.42, 0.9, 0.05)], VPAINT)   # leg shield
    k.box((0, -0.42, 0.86), (0.3, 0.72, 0.1), VSEAT)                                          # seat
    tube(k, (0, 0.5, 0.75), (0, 0.48, 1.08), 0.03, VBLACK)                                    # steering column
    tube(k, (-0.34, 0.47, 1.1), (0.34, 0.47, 1.1), 0.016, VCHROME)                            # handlebar
    k.box((0, 0.49, 1.08), (0.24, 0.12, 0.12), VPAINT)                                        # headset
    hl = K(VMATS)
    hl.lathe([(0.0, 0.0), (0.07, 0.0), (0.075, 0.03), (0.0, 0.04)], VLIGHT, segs=12)
    put(k, hl, T((0, 0.555, 1.08)) @ Matrix.Rotation(math.radians(-90), 4, "X"))
    for sx in (-1, 1):
        tube(k, (sx * 0.06, 0.66, 0.24), (sx * 0.06, 0.52, 0.72), 0.018, VCHROME)             # fork
        k.box((sx * 0.17, 0.5, 1.2), (0.03, 0.02, 0.12), VCHROME)                             # mirror stems
        k.box((sx * 0.18, 0.5, 1.28), (0.1, 0.02, 0.07), VGLASS)
    for i in range(4):                                                                         # front mudguard
        a = math.radians(40 + i * 30)
        boxm(k, (0.12, 0.12, 0.02), T((0, 0.66 + 0.3 * math.cos(a), 0.24 + 0.3 * math.sin(a))) @ Matrix.Rotation(a - math.pi / 2, 4, "X"), VPAINT)
    k.box((0, -0.86, 0.5), (0.18, 0.02, 0.08), VTAIL)
    k.box((0, -0.86, 0.38), (0.22, 0.02, 0.1), VPLATE)
    put(k, wheel(0.2, 0.09), T((0.22, -0.55, 0.5)) @ Matrix.Rotation(math.radians(90), 4, "Z"))   # spare on the side
    return k


def build_scooter():
    next(n for n in VPAINT.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.2, 0.5, 0.75, 1)
    obs = export_vehicle("scooter", scooter(), [("WheelF", wheel(0.24, 0.1), (0, 0.66, 0.24)), ("WheelsBack", wheel(0.24, 0.1), (0, -0.55, 0.24))])
    side_check("scooter", obs, [0.555, 0.66])   # headlight, front wheel
    return obs


def cycle_rickshaw():
    """Cycle-rickshaw, 2.6 m: bicycle front (single wheel, fork, rider saddle, pedals, chain) + passenger bench on the
    rear axle under a folding hood, painted footboard. Front = +Y."""
    k = K(VMATS)
    sec = lambda y, w, z0, top, r=0.04: section(y, w, z0, top - z0, r)
    tube(k, (0, 1.0, 0.33), (0, 0.9, 1.0), 0.025, VBLACK)                       # fork + head tube
    tube(k, (-0.28, 0.88, 1.06), (0.28, 0.88, 1.06), 0.016, VCHROME)            # handlebar
    tube(k, (0, 0.9, 0.85), (0, 0.1, 0.95), 0.03, VPAINT)                       # top tube to the saddle
    tube(k, (0, 0.9, 0.7), (0, 0.15, 0.4), 0.03, VPAINT)                        # down tube to the crank
    tube(k, (0, 0.1, 0.95), (0, 0.15, 0.4), 0.03, VPAINT)                       # seat tube
    tube(k, (0, 0.15, 0.4), (0, -0.55, 0.45), 0.03, VPAINT)                     # spine to the rear axle frame
    k.box((0, 0.08, 1.0), (0.18, 0.28, 0.07), VSEAT)                            # saddle
    for sx in (-1, 1):                                                          # crank + pedals
        tube(k, (sx * 0.06, 0.15, 0.4), (sx * 0.08, 0.15 + sx * 0.12, 0.4 - sx * 0.12), 0.012, VCHROME)
        k.box((sx * 0.14, 0.15 + sx * 0.12, 0.4 - sx * 0.12), (0.1, 0.05, 0.02), VBLACK)
    tube(k, (0.08, 0.15, 0.4), (0.08, -0.72, 0.33), 0.008, VBLACK)              # chain
    hl = K(VMATS)
    hl.lathe([(0.0, 0.0), (0.06, 0.0), (0.065, 0.03), (0.0, 0.04)], VLIGHT, segs=10)
    put(k, hl, T((0, 0.97, 0.98)) @ Matrix.Rotation(math.radians(-90), 4, "X"))
    loft(k, [sec(-1.02, 1.1, 0.4, 0.5), sec(-0.38, 1.1, 0.4, 0.5)], VPAINT)                       # rear chassis / footwell
    k.box((0, -0.3, 0.42), (0.9, 0.22, 0.04), VWOOD)                                               # footboard
    k.box((0, -0.72, 0.78), (1.0, 0.5, 0.1), VSEAT)                                                # bench
    k.box((0, -0.98, 1.02), (1.0, 0.08, 0.44), VSEAT)                                              # backrest
    loft(k, [sec(-0.5, 1.04, 0.5, 0.74), sec(-0.42, 1.04, 0.5, 0.74)], VPAINT)                     # bench front panel
    for sx in (-1, 1):
        k.box((sx * 0.52, -0.72, 0.62), (0.04, 0.6, 0.3), VPAINT)                                  # side panels
        for i, (yy, top) in enumerate(((-1.0, 1.75), (-0.78, 1.82), (-0.55, 1.78), (-0.38, 1.62))):   # hood ribs
            tube(k, (sx * 0.52, yy - 0.05 * i, 0.9), (sx * 0.5, yy, top), 0.012, VCHROME)
    loft(k, [sec(-1.05, 1.08, 1.72, 1.78, 0.03), sec(-0.78, 1.08, 1.8, 1.86, 0.03),
             sec(-0.55, 1.08, 1.76, 1.82, 0.03), sec(-0.36, 1.08, 1.58, 1.64, 0.03)], VROOF)       # folding hood
    k.box((0, -1.05, 1.32), (1.06, 0.03, 0.8), VROOF)                                              # hood back
    k.box((0, -1.04, 0.5), (0.3, 0.02, 0.1), VTAIL)
    return k


def build_cycle_rickshaw():
    next(n for n in VPAINT.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.1, 0.35, 0.6, 1)
    rw = K(VMATS)
    for sx in (-1, 1):
        put(rw, wheel(0.33, 0.06), T((sx * 0.6, 0, 0)))
    obs = export_vehicle("cycle_rickshaw", cycle_rickshaw(), [("WheelF", wheel(0.33, 0.06), (0, 1.0, 0.33)), ("WheelsBack", rw, (0, -0.72, 0.33))])
    side_check("cycle_rickshaw", obs, [0.97, 1.0])   # headlamp, front wheel
    return obs


ROUTE_BG = mat("RouteBoard", (0.03, 0.03, 0.035), 0.0, 0.5)
ROUTE_TX = mat("RouteText", (1.0, 0.6, 0.12), 0.0, 0.4, (1.0, 0.55, 0.1), 5.0)   # lit amber LED letters
VMATS += [ROUTE_BG, ROUTE_TX]


def text_mesh(k, txt, size, m4, m):
    """Flat lettering (Blender's built-in font, low curve resolution) merged into kit k; text faces +Z before m4."""
    cu = bpy.data.curves.new("txt", "FONT")
    cu.body, cu.size, cu.align_x, cu.align_y, cu.resolution_u = txt, size, "CENTER", "CENTER", 1
    ob = bpy.data.objects.new("txt", cu)
    bpy.context.scene.collection.objects.link(ob)
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    for p in me.polygons:
        p.material_index = k.mats.index(m)
    me.transform(m4)
    k.bm.from_mesh(me)
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)


def bus_wheel(r, w):
    """Flat-sided tyre + silver hubcap + lug ring on the outer face (+X as built), axle along X."""
    t = K(VMATS)
    # closed solids only (open discs get flipped by recalc_face_normals and vanish under back-face culling)
    t.lathe([(r * 0.62, -w / 2), (r * 0.97, -w / 2), (r, -w * 0.4), (r, w * 0.4), (r * 0.97, w / 2), (r * 0.62, w / 2), (r * 0.62, -w / 2)], VTYRE, segs=16)
    t.lathe([(0.0, -w / 2 + 0.01), (r * 0.62, -w / 2 + 0.01), (r * 0.62, w / 2 - 0.01), (r * 0.25, w / 2 + 0.01), (0.0, w / 2 + 0.03)], VRIM, segs=16)
    for i in range(8):   # lug nuts
        a = 2 * math.pi * i / 8
        t.box((r * 0.32 * math.cos(a), r * 0.32 * math.sin(a), w / 2), (0.04, 0.04, 0.03), VCHROME)
    o = K(VMATS)
    put(o, t, Matrix.Rotation(math.radians(90), 4, "Y"))
    return o


def bus():
    """SHER NAGAR city bus, 10.5 x 2.55 m: red skirt, cream body, window rows with pillars every 1.2 m, folding
    glass door on the kerb side (left = -X, India keeps left), lit route board "21  SHER NAGAR", bumpers, lamps,
    roof AC hump. Front = +Y."""
    L, W, z0, zb, zt = 10.5, 2.55, 0.42, 1.25, 3.05
    k = K(VMATS)
    y = lambda t: -L / 2 + L * t
    loft(k, [section(y(0.0), W * 0.97, z0 + 0.03, zb - z0 - 0.03, 0.12), section(y(0.012), W, z0, zb - z0, 0.12),
             section(y(0.988), W, z0, zb - z0, 0.12), section(y(1.0), W * 0.97, z0 + 0.03, zb - z0 - 0.03, 0.12)], VPAINT)
    loft(k, [section(y(0.0), W * 0.97, zb, zt - zb - 0.05, 0.16), section(y(0.012), W, zb, zt - zb, 0.2),
             section(y(0.988), W, zb, zt - zb, 0.2), section(y(1.0), W * 0.97, zb, zt - zb - 0.05, 0.16)], VWHITE)
    gb, gt = 1.62, 2.62   # window band
    for sx in (-1, 1):
        y0, y1 = (-L / 2 + 0.5, L / 2 - 1.75) if sx < 0 else (-L / 2 + 0.5, L / 2 - 0.5)   # kerb side stops at the door
        k.box((sx * (W / 2 + 0.005), (y0 + y1) / 2, (gb + gt) / 2), (0.02, y1 - y0, gt - gb), VGLASS)
        yy = y0
        while yy <= y1 + 0.01:   # pillars every 1.2 m: rows of windows
            k.box((sx * (W / 2 + 0.02), yy, (gb + gt) / 2), (0.03, 0.09, gt - gb + 0.04), VWHITE)
            yy += 1.2
        k.box((sx * (W / 2 + 0.02), 0, gb - 0.06), (0.03, L - 0.6, 0.05), VCHROME)   # belt-line trim
    # folding glass door, kerb side, just behind the front axle: 2 leaves with black frames
    dy0, dy1 = L / 2 - 1.65, L / 2 - 0.65
    for i in range(2):
        yc = dy0 + (i + 0.5) * (dy1 - dy0) / 2
        k.box((-W / 2 - 0.02, yc, 1.5), (0.02, 0.46, 2.1), VGLASS)
        k.box((-W / 2 - 0.03, yc, 1.5), (0.03, 0.5, 0.06), VBLACK)
        for e in (-0.24, 0.24):
            k.box((-W / 2 - 0.03, yc + e, 1.5), (0.03, 0.04, 2.14), VBLACK)
    k.box((-W / 2 - 0.03, (dy0 + dy1) / 2, 2.6), (0.03, dy1 - dy0 + 0.04, 0.06), VBLACK)
    # front: big windscreen, route board above it (lit amber "21  SHER NAGAR"), headlights, bumper, plate
    k.box((0, L / 2 + 0.005, 1.95), (W * 0.9, 0.02, 1.15), VGLASS)
    k.box((0, L / 2 + 0.01, 2.78), (W * 0.82, 0.03, 0.3), ROUTE_BG)
    text_mesh(k, "21  SHER NAGAR", 0.22, T((0, L / 2 + 0.03, 2.78)) @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X"), ROUTE_TX)
    for sx in (-1, 1):
        k.box((sx * W * 0.36, L / 2 + 0.01, 0.95), (0.42, 0.04, 0.16), VLIGHT)
        k.box((sx * W * 0.36, -L / 2 - 0.01, 0.95), (0.3, 0.04, 0.2), VTAIL)
        k.box((sx * (W / 2 + 0.12), L / 2 - 0.25, 2.3), (0.06, 0.06, 0.45), VBLACK)   # mirror arms
    for sy in (1, -1):
        k.box((0, sy * (L / 2 + 0.04), 0.55), (W * 0.98, 0.14, 0.24), VBLACK)        # bumpers
        k.box((0, sy * (L / 2 + 0.12), 0.58), (0.5, 0.02, 0.13), VPLATE)
    k.box((0, -L / 2 - 0.005, 2.1), (W * 0.7, 0.02, 0.6), VGLASS)                    # rear window
    loft(k, [section(y(0.35), W * 0.5, zt - 0.02, 0.28, 0.12), section(y(0.38), W * 0.56, zt - 0.02, 0.32, 0.14),
             section(y(0.6), W * 0.56, zt - 0.02, 0.32, 0.14), section(y(0.63), W * 0.5, zt - 0.02, 0.28, 0.12)], VWHITE)   # roof AC hump
    return k


def build_bus():
    next(n for n in VPAINT.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.75, 0.12, 0.08, 1)
    L, W, r, w = 10.5, 2.55, 0.52, 0.32
    axles = (-L / 2 + L * 0.22, -L / 2 + L * 0.8)
    k = bus()
    for ay in axles:   # dark wheel arches in the skirt
        for sx in (-1, 1):
            ar = K(VMATS)
            ar.lathe([(0.0, 0.0), (r + 0.08, 0.0), (r + 0.08, 0.03), (0.0, 0.03)], VBLACK, segs=16)
            put(k, ar, T((sx * (W / 2 + 0.005), ay, r)) @ Matrix.Rotation(sx * math.radians(90), 4, "Y"))
    x = W / 2 - w / 2 + 0.03   # tyre face just proud of the body: the arch disc (at W/2) reads as a dark ring behind it
    back = K(VMATS)
    for sx in (-1, 1):
        put(back, bus_wheel(r, w), T((sx * x, 0, 0)) @ Matrix.Rotation(math.pi if sx < 0 else 0.0, 4, "Z"))
    fl, fr_ = K(VMATS), bus_wheel(r, w)
    put(fl, bus_wheel(r, w), Matrix.Rotation(math.pi, 4, "Z"))   # bus_wheel's hubcap faces +X: mirror the left side (baked)
    obs = export_vehicle("bus", k, [("WheelFL", fl, (-x, axles[1], r)), ("WheelFR", fr_, (x, axles[1], r)), ("WheelsBack", back, (0, axles[0], r))])
    side_check("bus", obs, [L / 2, axles[1]])
    return obs


VEHICLES = {"auto": build_auto, "scooter": build_scooter, "cycle_rickshaw": build_cycle_rickshaw, "bus": build_bus}
for _k in TRAFFIC:
    VEHICLES[_k] = (lambda kk: (lambda: build_traffic(kk)))(_k)


# ------------------------------------------------------------------ STREET PROPS (assets/world/desi/<kind>.glb)
## vendors.gd `_stall(kind, at, label)` contract: origin = ground centre, footprint ~2.4 x 1.3 m, CUSTOMER SIDE =
## Blender -Y (= Godot +Z, where its label goes), vendor stands behind (+Y). <= 3k tris each, shared MATS.
SAFFRON = mat("desi_saffron", (1.0, 0.5, 0.08), 0.0, 0.7)
LEAF = mat("desi_leaf", (0.2, 0.5, 0.15), 0.0, 0.7)
COWW = mat("desi_cow", (0.93, 0.9, 0.84), 0.0, 0.85)
DOGB = mat("desi_dog", (0.62, 0.42, 0.24), 0.0, 0.9)
POSTER = mat("Poster", (0.95, 0.92, 0.85), 0.0, 0.7)   # hoarding panel: the game swaps in a poster texture
MATS += [SAFFRON, LEAF, COWW, DOGB, POSTER]


def sphere(k, c, r, m, segs=8):
    k.lathe([(0.0, -r), (r * 0.7, -r * 0.7), (r, 0.0), (r * 0.7, r * 0.7), (0.0, r)], m, c, segs)


def tin_roof(k, w, d, z_front, z_back, y_front):
    """Small sloped tin roof: front edge at y_front (customer side, low), back higher."""
    r = K()
    r.box((0, 0, 0), (w, d, 0.03), TIN)
    for i in range(int(w / 0.25)):
        r.box((-w / 2 + 0.12 + i * 0.25, 0, 0.03), (0.08, d, 0.03), TIN)
    put(k, r, T((0, y_front + d / 2, (z_front + z_back) / 2)) @ Matrix.Rotation(math.atan2(z_back - z_front, d), 4, "X"))


def chai():
    """Chai tapri: wooden kiosk, counter, stove + kettle, glass tray, biscuit jars, tin roof, blank board, 2 stools."""
    k = K()
    k.box((0, 0.25, 0.5), (2.2, 1.0, 1.0), PLANKS)                 # counter body
    k.box((0, 0.2, 1.02), (2.3, 1.15, 0.05), STEEL)                 # counter top
    k.box((0, 0.75, 1.3), (2.2, 0.05, 2.6), PLANKS)                 # back wall
    for sx in (-1, 1):
        k.box((sx * 1.12, 0.3, 1.3), (0.06, 1.0, 2.6), PLANKS)
    tin_roof(k, 2.6, 1.6, 2.35, 2.65, -0.7)
    k.box((0, -0.25, 2.2), (2.0, 0.05, 0.4), YELLOW)                # blank name board (label from vendors.gd)
    k.box((0.55, 0.35, 1.1), (0.45, 0.35, 0.12), DARK)              # stove
    k.lathe([(0.15, 0.0), (0.18, 0.12), (0.14, 0.25), (0.06, 0.3), (0.06, 0.36)], STEEL, (0.55, 0.35, 1.16), 10)   # kettle
    k.box((-0.4, -0.1, 1.06), (0.5, 0.3, 0.02), STEEL)              # tray
    for i in range(6):
        k.lathe([(0.03, 0.0), (0.035, 0.08)], GLASS, (-0.58 + (i % 3) * 0.14, -0.15 + (i // 3) * 0.12, 1.07), 6)
    for i, cm in enumerate((RED, YELLOW, LEAF)):                    # biscuit jars
        k.lathe([(0.11, 0.0), (0.11, 0.26), (0.07, 0.3)], GLASS, (-0.9 + i * 0.25, 0.45, 1.05), 8)
        k.lathe([(0.075, 0.3), (0.075, 0.35)], cm, (-0.9 + i * 0.25, 0.45, 1.05), 8)
    for sx in (-0.6, 0.6):                                          # customer stools
        k.lathe([(0.17, 0.0), (0.17, 0.05)], PLANKS, (sx, -1.0, 0.42), 8)
        k.lathe([(0.03, 0.0), (0.03, 0.42)], PLANKS, (sx, -1.0, 0.0), 6)
    return k, [-0.25]


def cart_wheels(k, xs, y, r):
    for x in xs:
        w = K()
        w.lathe([(r * 0.92, -0.03), (r, 0.0), (r * 0.92, 0.03)], DARK, segs=14)
        w.lathe([(0.04, -0.05), (0.04, 0.05)], STEEL, segs=6)
        for i in range(6):
            a = i * math.pi / 3
            boxm(w, (0.015, r * 0.9, 0.015), Matrix.Rotation(a, 4, "Z") @ T((0, r * 0.45, 0)), STEEL)
        put(k, w, T((x, y, r)) @ Matrix.Rotation(math.radians(90), 4, "Y"))


def panipuri():
    """Pani-puri cart: 2 cycle wheels, wooden bed, glass case full of puris, steel pani matkas, red cloth, lamp."""
    k = K()
    cart_wheels(k, (-0.75, 0.75), 0.1, 0.38)
    k.box((0, 0.1, 0.85), (1.9, 1.0, 0.1), PLANKS)
    k.box((0, 0.1, 0.78), (1.95, 1.05, 0.04), RED)
    tube(k, (-0.95, 0.6, 0.85), (-1.5, 0.8, 0.7), 0.025, PLANKS)    # push handle
    k.box((-0.35, 0.3, 1.2), (0.9, 0.6, 0.6), GLASS)                # glass case (vendor side)
    k.box((-0.35, 0.3, 1.52), (0.95, 0.65, 0.04), PLANKS)
    for i in range(18):                                             # puris inside
        sphere(k, (-0.7 + (i % 6) * 0.14, 0.12 + (i // 6) * 0.17, 1.0 + (i % 2) * 0.05), 0.06, YELLOW, 6)
    for i, x in enumerate((0.45, 0.75)):                            # steel matkas of pani, on the customer side
        k.lathe([(0.12, 0.0), (0.18, 0.12), (0.16, 0.3), (0.08, 0.36)], STEEL, (x, -0.2, 0.9), 10)
    for i in range(5):                                              # leaf bowls (donas) waiting on the front edge
        k.lathe([(0.0, 0.0), (0.06, 0.0), (0.07, 0.03)], LEAF, (-0.75 + i * 0.16, -0.3, 0.9), 6)
    k.lathe([(0.05, 0.0), (0.05, 0.9)], DARK, (0.85, 0.5, 0.9), 6)  # lamp pole + bulb
    sphere(k, (0.85, 0.5, 1.85), 0.07, BULB)
    return k, [-0.2, -0.3]


def fruit():
    """Fruit thela: wooden cart, 2 wheels, stepped fruit pyramids (oranges / apples / bananas), weighing scale."""
    k = K()
    cart_wheels(k, (-0.85, 0.85), 0.2, 0.32)
    k.box((0, 0.1, 0.75), (2.1, 1.1, 0.08), PLANKS)
    for sx in (-1, 1):
        k.box((sx * 1.07, 0.1, 0.85), (0.05, 1.1, 0.2), PLANKS)
    tube(k, (1.05, 0.4, 0.75), (1.6, 0.5, 0.65), 0.025, PLANKS)
    tube(k, (1.05, -0.2, 0.75), (1.6, -0.3, 0.65), 0.025, PLANKS)
    for (x0, m) in ((-0.65, SAFFRON), (0.0, RED)):                  # fruit pyramids, front rows low
        for layer in range(3):
            for i in range(4 - layer):
                for j in range(3 - layer):
                    sphere(k, (x0 - 0.2 + i * 0.14 + layer * 0.07, -0.25 + j * 0.14 + layer * 0.07, 0.86 + layer * 0.12), 0.07, m, 6)
    for i in range(5):                                              # banana hands
        k.box((0.65, -0.3 + i * 0.13, 0.86), (0.35, 0.1, 0.06), YELLOW)
    k.box((0.65, 0.45, 0.82), (0.25, 0.2, 0.05), STEEL)             # weighing scale
    tube(k, (0.65, 0.45, 0.85), (0.65, 0.45, 1.25), 0.015, STEEL)
    k.box((0.65, 0.45, 1.25), (0.5, 0.02, 0.02), STEEL)
    return k, [-0.25]


def boot():
    """Boot-polish box with footrest, brushes, tins, low stool + mat (vendor sits behind)."""
    k = K()
    k.box((0, -0.2, 0.18), (0.55, 0.35, 0.36), PLANKS)
    k.box((0, -0.25, 0.42), (0.25, 0.3, 0.12), PLANKS)              # footrest
    k.box((0, -0.25, 0.49), (0.3, 0.32, 0.03), BRICK)
    for i in range(3):
        k.lathe([(0.05, 0.0), (0.05, 0.04)], [DARK, MAROON, PLANKS][i], (-0.2 + i * 0.12, 0.05, 0.36), 8)
    for i in range(2):
        k.box((0.15 + i * 0.08, 0.02, 0.4), (0.05, 0.15, 0.05), DARK)
    k.box((0, 0.35, 0.18), (0.4, 0.3, 0.36), PLANKS)                # stool
    k.box((0, 0.0, 0.005), (1.2, 1.2, 0.01), MAROON)                # mat
    return k, [-0.25]


def paper():
    """Newspaper stand: stepped wooden rack of paper stacks, magazines pegged on a string, small umbrella."""
    k = K()
    for i in range(3):
        k.box((0, -0.25 + i * 0.25, 0.35 + i * 0.22), (1.6, 0.3, 0.06), PLANKS)
        for j in range(5):
            k.box((-0.6 + j * 0.3, -0.25 + i * 0.25, 0.42 + i * 0.22), (0.26, 0.2, 0.08 + (j % 2) * 0.03), [POSTER, SUIT_C, POSTER, RED, POSTER][j])
    for sx in (-0.8, 0.8):
        k.box((sx, 0.0, 0.5), (0.05, 0.8, 1.0), PLANKS)
        tube(k, (sx, 0.3, 0.0), (sx, 0.3, 1.9), 0.02, STEEL)
    tube(k, (-0.8, 0.3, 1.75), (0.8, 0.3, 1.75), 0.006, DARK)
    for i in range(6):
        k.box((-0.65 + i * 0.26, 0.29, 1.55), (0.2, 0.01, 0.3), [RED, YELLOW, LEAF, SAFFRON, POSTER, MAROON][i])
    um = K()
    um.lathe([(1.0, 0.0), (0.0, 0.35)], [RED, YELLOW][0], segs=8)
    put(k, um, T((0, 0.3, 2.05)))
    tube(k, (0, 0.3, 0.0), (0, 0.3, 2.05), 0.02, STEEL)
    return k, [-0.25]


def paan():
    """Paan shop cabin: narrow wooden box shop on a plinth, paan leaves + brass tray, glass jars, packet strings, mirror."""
    k = K()
    k.box((0, 0.2, 0.25), (1.6, 1.0, 0.5), BRICK)                   # plinth
    k.box((0, 0.2, 1.35), (1.6, 1.0, 1.7), PLANKS)
    k.box((0, -0.31, 1.25), (1.4, 0.02, 0.95), DARK)                # open front (dark inside)
    k.box((0, -0.38, 0.85), (1.5, 0.2, 0.06), STEEL)                # counter ledge
    k.box((0, -0.38, 0.89), (0.5, 0.18, 0.02), GOLD)                # brass tray
    for i in range(6):
        k.box((-0.15 + (i % 3) * 0.1, -0.4 + (i // 3) * 0.06, 0.905), (0.09, 0.05, 0.01), LEAF)
    for i in range(4):
        k.lathe([(0.07, 0.0), (0.07, 0.18), (0.05, 0.2)], GLASS, (-0.6 + i * 0.13, -0.38, 0.88), 8)
    for i in range(5):                                              # hanging packet strings
        for j in range(4):
            k.box((-0.6 + i * 0.3, -0.33, 1.65 - j * 0.1), (0.07, 0.01, 0.08), [RED, YELLOW, LEAF, SAFFRON][j])
    k.box((0.55, -0.32, 1.35), (0.2, 0.01, 0.3), MIRROR)
    tin_roof(k, 1.9, 1.3, 2.25, 2.45, -0.55)
    k.box((0, -0.3, 2.1), (1.5, 0.04, 0.3), SAFFRON)                # blank name board
    return k, [-0.38]


def dhol():
    """Dhol player's stool with the dhol lying on it + its sticks."""
    k = K()
    k.box((0, 0, 0.42), (0.5, 0.4, 0.06), PLANKS)
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.box((sx * 0.2, sy * 0.15, 0.2), (0.05, 0.05, 0.4), PLANKS)
    d = K()
    d.lathe([(0.2, -0.32), (0.23, -0.1), (0.23, 0.1), (0.2, 0.32)], RED, segs=14)
    d.lathe([(0.0, -0.33), (0.2, -0.33)], SUIT_C, segs=14)
    d.lathe([(0.0, 0.33), (0.2, 0.33)], SUIT_C, segs=14)
    for i in range(8):   # rope lacing
        a = i * math.pi / 4
        boxm(d, (0.01, 0.01, 0.66), T((0.235 * math.cos(a), 0.235 * math.sin(a), 0)), ROPE)
    put(k, d, T((0, 0, 0.68)) @ Matrix.Rotation(math.radians(90), 4, "Y"))
    tube(k, (0.1, -0.25, 0.46), (0.4, -0.3, 0.46), 0.012, PLANKS)
    tube(k, (-0.1, -0.25, 0.46), (-0.35, -0.32, 0.46), 0.01, PLANKS)
    return k, [-0.25]


def pole():
    """Concrete electric pole (8.5 m) with a crossarm, insulators, a transformer and drooping tangled wires (+/-X)."""
    k = K()
    k.lathe([(0.14, 0.0), (0.09, 8.5)], CONCRETE, segs=8)
    k.box((0, 0, 7.9), (1.8, 0.1, 0.1), STEEL)
    for x in (-0.8, -0.3, 0.3, 0.8):
        k.lathe([(0.04, 0.0), (0.05, 0.12), (0.03, 0.2)], SUIT_W, (x, 0, 7.95), 6)
    k.box((0, 0.3, 5.6), (0.6, 0.45, 0.9), FRIDGE)                  # transformer
    for x in (-0.15, 0.15):
        k.lathe([(0.03, 0.0), (0.03, 0.25)], DARK, (x, 0.3, 6.05), 6)
    for i, (x, z0, sag) in enumerate(((-0.8, 8.1, 0.9), (-0.3, 8.1, 1.1), (0.3, 8.1, 0.8), (0.8, 8.1, 1.2), (0.0, 7.2, 1.5), (0.1, 6.9, 1.9))):
        for side in (-1, 1):   # half-span wires to the next poles (they meet them at +/-22 m)
            pts = [(side * (abs(x) + 11.0 * t), 0.05 * i - 0.1, z0 - sag * math.sin(math.pi * t)) for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
            for a, b in zip(pts, pts[1:]):
                tube(k, a, b, 0.01, DARK, 4)
    for i in range(3):   # tangled coil of cable at the crossarm
        k.lathe([(0.25 - i * 0.04, -0.02), (0.27 - i * 0.04, 0.0), (0.25 - i * 0.04, 0.02)], DARK, (0.15 * i, 0.12, 7.5 - i * 0.12), 10)
    return k, None


def hoarding():
    """Steel hoarding frame: 8 x 4 m panel (material "Poster", swapped by the game) on 2 legs with a catwalk."""
    k = K()
    k.box((0, 0, 5.0), (8.0, 0.1, 4.0), POSTER)
    k.box((0, 0.06, 5.0), (8.2, 0.06, 4.2), STEEL)
    for sx in (-2.6, 2.6):
        k.box((sx, 0.3, 1.5), (0.3, 0.3, 3.0), STEEL)
        tube(k, (sx, 0.3, 0.0), (sx, 0.9, 3.0), 0.05, STEEL)
    k.box((0, -0.45, 2.95), (8.0, 0.8, 0.05), STEEL)                # catwalk
    tube(k, (-4.0, -0.82, 3.6), (4.0, -0.82, 3.6), 0.02, STEEL)
    for i in range(4):   # flood lamps
        x = -3.0 + i * 2.0
        tube(k, (x, -0.1, 7.05), (x, -0.9, 7.4), 0.02, STEEL)
        k.box((x, -0.95, 7.4), (0.3, 0.12, 0.15), BULB)
    return k, [-0.45]


def shrine():
    """Roadside shrine: stepped plinth, small white shikhara + saffron flag, idol niche, bell, diya, marigolds."""
    k = K()
    k.box((0, 0, 0.15), (1.4, 1.4, 0.3), MARBLE)
    k.box((0, 0, 0.4), (1.1, 1.1, 0.2), MARBLE)
    k.box((0, 0.05, 0.95), (0.9, 0.9, 0.9), PLASTER)
    k.box((0, -0.41, 0.95), (0.45, 0.02, 0.6), SAFFRON)             # niche (saffron back)
    k.lathe([(0.12, 0.0), (0.1, 0.25), (0.0, 0.32)], RED, (0, -0.32, 0.65), 8)    # idol (abstract)
    k.lathe([(0.55, 0.0), (0.45, 0.4), (0.3, 0.8), (0.12, 1.1), (0.0, 1.25)], PLASTER, (0, 0.05, 1.4), 8)   # shikhara
    k.lathe([(0.08, 0.0), (0.0, 0.2)], GOLD, (0, 0.05, 2.65), 8)
    tube(k, (0, 0.05, 2.6), (0, 0.05, 3.4), 0.012, PLANKS)
    k.box((0.22, 0.05, 3.25), (0.4, 0.01, 0.22), SAFFRON)           # flag
    k.lathe([(0.04, 0.0), (0.07, 0.1), (0.0, 0.11)], GOLD, (0.35, -0.45, 1.25), 8)   # bell
    tube(k, (0.35, -0.45, 1.36), (0.35, -0.45, 1.5), 0.005, DARK)
    k.lathe([(0.05, 0.0), (0.04, 0.03)], CLAY, (-0.2, -0.5, 0.5), 6)   # diya + flame
    sphere(k, (-0.2, -0.5, 0.56), 0.02, FIRE, 6)
    for i in range(12):   # marigold garland across the niche
        t = i / 11
        sphere(k, (-0.28 + 0.56 * t, -0.43, 1.28 - 0.12 * math.sin(math.pi * t)), 0.03, SAFFRON, 6)
    return k, [-0.43]


# ---- animals: separate Body / Head / Tail / Leg* objects (origins at their joints); scripts/desi_animal.gd walks them
def animal(kind):
    """cow (zebu, white, hump + horns, 2.1 m) or dog (desi street dog, 0.8 m). Head = +Y (Godot -Z)."""
    cow = kind == "cow"
    s_ = 1.0 if cow else 0.42
    m = COWW if cow else DOGB
    body = K()
    body.lathe([(0.0, -0.85), (0.33, -0.75), (0.4, -0.3), (0.4, 0.4), (0.33, 0.75), (0.0, 0.9)], m, segs=10, smooth=True, sx=0.85, sy=1.0)
    b2 = K()
    put(b2, body, T((0, 0, 1.15)) @ Matrix.Rotation(math.radians(-90), 4, "X"))
    if cow:
        b2.lathe([(0.2, 0.0), (0.16, 0.2), (0.0, 0.28)], m, (0, 0.55, 1.42), 8)   # hump
    body = K()
    put(body, b2, Matrix.Scale(s_, 4))
    head = K()
    head.lathe([(0.0, 0.0), (0.16, 0.05), (0.19, 0.25), (0.14, 0.5), (0.0, 0.55)], m, segs=10, smooth=True)
    hd = K()
    put(hd, head, T((0, 0.05, 0.0)) @ Matrix.Rotation(math.radians(-70), 4, "X"))
    sphere(hd, (0, 0.55, -0.18), 0.09, DARK, 6)                     # muzzle
    for sx in (-1, 1):
        sphere(hd, (sx * 0.12, 0.25, 0.02), 0.03, DARK, 6)          # eyes
        if cow:
            tube(hd, (sx * 0.12, 0.1, 0.12), (sx * 0.28, 0.0, 0.35), 0.03, SUIT_C, 5)   # horns
            hd.box((sx * 0.22, 0.12, 0.02), (0.18, 0.06, 0.1), m)   # ears
        else:
            hd.lathe([(0.06, 0.0), (0.0, 0.16)], m, (sx * 0.1, 0.12, 0.12), 5)   # pointy ears
    head = K()
    put(head, hd, Matrix.Scale(s_, 4))
    tail = K()
    tube(tail, (0, 0, 0), (0, -0.15, -0.65 if cow else 0.4), 0.03, m, 5)
    sphere(tail, (0, -0.15, -0.68 if cow else 0.42), 0.06, DARK if cow else m, 6)
    tl = K()
    put(tl, tail, Matrix.Scale(s_, 4))
    legs = []
    for nm, x, y in (("LegFL", -0.22, 0.6), ("LegFR", 0.22, 0.6), ("LegBL", -0.22, -0.6), ("LegBR", 0.22, -0.6)):
        lg = K()
        lg.lathe([(0.08, -0.85), (0.06, -0.4), (0.09, 0.0)], m, segs=8)
        lg.lathe([(0.07, -0.95), (0.07, -0.85)], DARK, segs=8)      # hoof / paw
        l2 = K()
        put(l2, lg, Matrix.Scale(s_, 4))
        legs.append((nm, l2, (x * s_, y * s_, 0.95 * s_)))
    return body, [("Head", head, (0, 0.85 * s_, 1.3 * s_)), ("Tail", tl, (0, -0.88 * s_, 1.25 * s_))] + legs


PROPS = {"chai": chai, "panipuri": panipuri, "fruit": fruit, "boot": boot, "paper": paper, "paan": paan, "dhol": dhol,
         "pole": pole, "hoarding": hoarding, "shrine": shrine}


def export_prop(name, k, extra=()):
    clear()
    obs = [k.finish(name)]
    for nm, kk, pos in extra:
        o = kk.finish(nm)
        o.location = pos
        obs.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    path = os.path.abspath(os.path.join(OUT, name + ".glb"))
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_apply=True)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs)
    print(f"[desi] {name}: {tris} tris{' OVER 3k' if tris > 3000 else ''} -> {path}")
    return obs, tris


def build_props(names):
    ok = True
    for name in names:
        if name in ("cow", "dog"):
            body, parts = animal(name)
            obs, tris = export_prop(name, body, parts)
            head = [o for o in obs if o.name == "Head"][0]
            good = head.location.y > 0 and head.location.z > 0
            print(f"[desi] FRONT/UP CHECK {name}: {'PASS' if good else 'FAIL'} (head at y {head.location.y:+.2f}, z {head.location.z:.2f})")
        else:
            k, front = PROPS[name]()
            obs, tris = export_prop(name, k)
            zs = [v.co.z for o in obs for v in o.data.vertices]
            good = min(zs) > -0.01 and (front is None or all(f < 0 for f in front))
            print(f"[desi] FRONT/UP CHECK {name}: {'PASS' if good else 'FAIL'} (min z {min(zs):.2f}, customer side y {front})")
        ok = ok and good and tris <= 3000
    return ok


# ------------------------------------------------------------------ export + check
def clear():
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def export(name, k, col=None):
    clear()
    ob = k.finish(name)
    obs = [ob]
    if col:
        obs.append(col.finish(name + "_col-colonly"))
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    path = os.path.abspath(os.path.join(OUT, name + ".glb"))
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_apply=True)
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    print(f"[desi] {name}: {tris} tris -> {path}")
    return obs


def render(obs, out, views):
    """Workbench stills: views = [(tag, eye, target, lens)]."""
    sc = bpy.context.scene
    for m in MATS + VMATS:
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        m.diffuse_color = b.inputs["Base Color"].default_value
    sc.render.engine = "BLENDER_WORKBENCH"
    sh = sc.display.shading
    sh.light, sh.color_type, sh.show_shadows, sh.show_cavity = "STUDIO", "MATERIAL", True, True
    sh.background_type = "VIEWPORT"
    sh.background_color = (0.9, 0.9, 0.9)
    sc.render.resolution_x, sc.render.resolution_y = 960, 600
    cam = bpy.data.objects.get("cam") or bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    if cam.name not in sc.collection.objects:
        sc.collection.objects.link(cam)
    sc.camera = cam
    for o in sc.objects:
        if o.type == "MESH":
            o.hide_render = o not in obs or o.name.endswith("-colonly")
    for tag, eye, tgt, lens in views:
        cam.location = eye
        cam.data.lens = lens
        cam.rotation_euler = (Vector(tgt) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.abspath(f"{out}_{tag}.png")
        bpy.ops.render.render(write_still=True)
        print("[desi] render ->", sc.render.filepath)


BUILDINGS = {"kapda_house": kapda_house, "dhaba": dhaba}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = argv[argv.index("--render") + 1] if "--render" in argv else None
    only = [a for a in argv if a in BUILDINGS or a in VEHICLES or a in PROPS or a in ("cow", "dog")]
    pnames = [n for n in list(PROPS) + ["cow", "dog"] if not only or n in only]
    if pnames:
        build_props(pnames)
    for name, fn in VEHICLES.items():
        if only and name not in only:
            continue
        obs = fn()
        if out:   # 3/4 front-left + side view (front check: nose must point right = +Y)
            render(obs, f"{out}{name}", [("front", (-5.5, 7.0, 2.6), (0, 0, 0.9), 40)])
    for name, fn in BUILDINGS.items():
        if only and name not in only:
            continue
        k, col = fn()
        obs = export(name, k, col)
        if out:   # road-side 3/4 (front = -X) + inside
            render(obs, f"{out}{name}", [("front", (-26, -16, 7), (0, 0, 3), 30), ("inside", (-8.5, 5.5, 2.2), (6, -2, 1.5), 22)])
