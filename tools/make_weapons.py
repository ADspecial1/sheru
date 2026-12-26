"""The owner's 12 weapon designs (art/weapons_concept) + 6 guns (art/weapons_ref) as light game models, built by code.
blender -b art/head_v3/sheru_v3.blend -P tools/make_weapons.py [-- id ...]  -> assets/weapons/<id>.glb   (surfaces are named; scripts/weapon_models.gd gives them their shared materials)
Metres, barrel/blade along +Y (Godot -Z), up +Z, origin = right fist. Empties: Muzzle, Fore (left hand), Mag, Eject."""
import os, sys, math, random
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = f"{ROOT}/assets/weapons"; TEX = f"{ROOT}/art/weapons_tex"
only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
# lion emblem: Sheru's own head, cast in gold
dg = bpy.context.evaluated_depsgraph_get(); LV, LF = [], []
for o in bpy.data.objects:
    if o.type == "MESH" and "head" in o.name.lower() and "hair" not in o.name.lower(): print("[head]", o.name, len(o.data.polygons))
src = max((o for o in bpy.data.objects if o.type == "MESH" and "head" in o.name.lower()), key=lambda o: len(o.data.polygons))
me = src.data.copy(); me.transform(src.matrix_world); h = bpy.data.objects.new("H", me); bpy.context.scene.collection.objects.link(h)
z0 = max(v.co.z for v in me.vertices) - 0.42; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < z0], context="VERTS"); bm.to_mesh(me); bm.free()
md = h.modifiers.new("d", "DECIMATE"); md.ratio = min(1, 1500 / max(1, len(me.polygons))); ev = h.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
P = np.array([v.co for v in ev.vertices]); c = (P.max(0) + P.min(0)) / 2; P = (P - c) / (P[:, 2].max() - P[:, 2].min()); LV = [Vector(p) for p in P]; LF = [tuple(p.vertices) for p in ev.polygons]   # faces -Y, 1 m tall
print("[lion]", len(LF), "faces")
bpy.ops.wm.read_factory_settings(use_empty=True)

#        texture, tile metres, metallic, roughness, tint, glow
MAT = {"gold": ("gold", .3, .55, .28, 1, 0), "engraved": ("engraved", .055, .55, .32, 1, 0), "black": ("black", .3, .45, .42, 1, 0), "marble": ("marble", .13, .3, .35, 1, 0),
       "carbon": ("carbon", .06, .25, .38, 1, 0), "steel": ("steel", .3, .6, .3, 1, 0), "rust": ("rust", .16, .3, .75, 1, 0), "hazard": ("hazard", .11, .1, .7, 1, 0),
       "wood": ("wood", .16, 0, .42, 1, 0), "wrap": ("wrap", .07, 0, .9, 1, 0), "grip": ("black", .2, 0, .8, 1, 0), "cash": ("cash", .11, 0, .85, 1, 0),
       "copper": (None, 1, .5, .4, (.72, .34, .17), 0), "ivory": (None, 1, 0, .35, (.93, .89, .80), 0), "glow": (None, 1, 0, .4, (.20, .78, 1), 2.2), "ruby": (None, 1, .2, .2, (.65, .02, .06), 0),
       "glass": (None, 1, .4, .08, (.05, .09, .14), 0), "dial": (None, 1, 0, .5, (.88, .85, .76), 0)}
def material(k):
    if k in bpy.data.materials: return bpy.data.materials[k]
    tex, _, metal, rough, tint, glow = MAT[k]; m = bpy.data.materials.new(k); m.use_nodes = True; nt = m.node_tree; b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    if tex:
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{TEX}/{tex}.png", check_existing=True); nt.links.new(t.outputs[0], b.inputs["Base Color"])
    else: b.inputs["Base Color"].default_value = (*tint, 1)
    if glow: b.inputs["Emission Color"].default_value = (*tint, 1); b.inputs["Emission Strength"].default_value = glow
    return m

class W:
    def __init__(s): s.bm = bmesh.new(); s.mats = []; s.e = {}
    def slot(s, k):
        if k not in s.mats: s.mats.append(k)
        return s.mats.index(k)
    def add(s, vs, fs, k, M=None):
        i = s.slot(k); V = [s.bm.verts.new(M @ Vector(v) if M else Vector(v)) for v in vs]
        for f in fs:
            try: q = s.bm.faces.new([V[j] for j in f]); q.material_index = i; q.smooth = True
            except ValueError: pass
    def box(s, c, d, k, bev=.004, rx=0, ry=0, rz=0, taper=1.0):
        """bevelled box; taper: scale of the +Z end"""
        x, y, z = (a / 2 for a in d); b = min(bev, x * .9, y * .9, z * .9); t = bmesh.new(); bmesh.ops.create_cube(t, size=2)
        for v in t.verts: v.co = Vector((v.co.x * x, v.co.y * y, v.co.z * z))
        if b > 0: bmesh.ops.bevel(t, geom=list(t.edges), offset=b, segments=1, affect="EDGES")
        for v in t.verts:
            if v.co.z > 0: v.co.x *= taper; v.co.y *= taper
        t.verts.ensure_lookup_table(); t.verts.index_update(); M = Matrix.Translation(c) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")
        s.add([v.co.copy() for v in t.verts], [[v.index for v in f.verts] for f in t.faces], k, M); t.free()
    def lathe(s, prof, k, x=0, z=0, seg=16, M=None, cap=True):
        """prof = [(y, r), ...] round the Y axis; M replaces the plain offset"""
        M = M or Matrix.Translation((x, 0, z)); vs, fs = [], []
        for y, r in prof: vs += [(math.cos(a) * r, y, math.sin(a) * r) for a in (2 * math.pi * i / seg for i in range(seg))]
        for j in range(len(prof) - 1): fs += [(j * seg + i, (j + 1) * seg + i, (j + 1) * seg + (i + 1) % seg, j * seg + (i + 1) % seg) for i in range(seg)]
        if cap:
            if prof[0][1] > 1e-4: fs.append(tuple(range(seg)))
            if prof[-1][1] > 1e-4: fs.append(tuple(reversed(range((len(prof) - 1) * seg, len(prof) * seg))))
        s.add(vs, fs, k, M)
    def cyl(s, y0, y1, r, k, x=0, z=0, seg=14, r2=None): c = min(.003, r * .2); r2 = r if r2 is None else r2; s.lathe([(y0, r - c), (y0 + c, r), (y1 - c, r2), (y1, r2 - c)], k, x, z, seg)
    def ring(s, y, w, r, k, x=0, z=0, seg=16): s.lathe([(y - w / 2, r * .93), (y - w * .3, r), (y + w * .3, r), (y + w / 2, r * .93)], k, x, z, seg)
    def rod(s, a, b, r, k, seg=8, r2=None):
        a, b = Vector(a), Vector(b); M = Matrix.Translation(a) @ Y.rotation_difference(b - a).to_matrix().to_4x4(); s.lathe([(0, r), ((b - a).length, r if r2 is None else r2)], k, seg=seg, M=M)
    def pipe(s, pts, r, k, seg=6):
        pts = [Vector(p) for p in pts]; vs, fs, n = [], [], len(pts); ref = None
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized(); ref = (ref - t * ref.dot(t)).normalized() if ref else t.orthogonal().normalized(); q = t.cross(ref)
            vs += [p + (ref * math.cos(a) + q * math.sin(a)) * r for a in (2 * math.pi * j / seg for j in range(seg))]
        for i in range(n - 1): fs += [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for j in range(seg)]
        fs += [tuple(reversed(range(seg))), tuple(range((n - 1) * seg, n * seg))]; s.add(vs, fs, k)
    def loop(s, c, r, w, k, n1=X, n2=Z, seg=16, a0=0, a1=2 * math.pi): c = Vector(c); s.pipe([c + (n1 * math.cos(a) + n2 * math.sin(a)) * r for a in (a0 + (a1 - a0) * i / seg for i in range(seg + 1))], w, k)
    def plate(s, pts, w, k, x=0, bev=.003):
        """side outline [(y, z)...] with thickness w along X"""
        t = bmesh.new(); f = t.faces.new([t.verts.new((x - w / 2, y, z)) for y, z in pts]); ex = bmesh.ops.extrude_face_region(t, geom=[f])
        for v in ex["geom"]:
            if isinstance(v, bmesh.types.BMVert): v.co.x += w
        bmesh.ops.recalc_face_normals(t, faces=t.faces)
        if bev: bmesh.ops.bevel(t, geom=[e for e in t.edges if len({round(v.co.x, 5) for v in e.verts}) == 1], offset=bev, segments=1, affect="EDGES")
        t.verts.index_update(); s.add([v.co.copy() for v in t.verts], [[v.index for v in q.verts] for q in t.faces], k); t.free()
    def lion(s, c, size, face, up=Z, k="gold"):
        face, up = Vector(face).normalized(), Vector(up); y = -face; x = y.cross(up).normalized(); z = x.cross(y); M = Matrix.Translation(c) @ Matrix((x, y, z)).transposed().to_4x4() @ Matrix.Scale(size, 4); s.add(LV, LF, k, M)
    def at(s, n, p): s.e[n] = Vector(p)
    def guard(s, y, z, k, r=.026): s.loop((0, y, z), r, .0035, k, Y, Z, 12, math.pi, 2 * math.pi + .1); s.rod((0, y, z + .004), (0, y + .006, z - .018), .0035, "gold", 6)
    def pgrip(s, k, trim=None, L=.1, w=.03, y=0, z=0, lean=.3):   # pistol grip under (y, z), leaning back
        s.box((0, y - math.sin(lean) * L * .5, z - math.cos(lean) * L * .5), (w, .042, L), k, .009, rx=-lean)
        if trim: s.box((0, y - math.sin(lean) * L, z - math.cos(lean) * L), (w + .004, .05, .012), trim, .004, rx=-lean)
    def fgrip(s, y, z, k, trim=None, L=.1):
        s.lathe([(0, .015), (.012, .018), (L * .5, .015), (L * .9, .018), (L, .014)], k, seg=10, M=Matrix.Translation((0, y, z)) @ Matrix.Rotation(-math.pi / 2, 4, "X"))
        if trim: s.box((0, y, z), (.036, .044, .02), trim); s.box((0, y, z - L), (.038, .04, .012), trim)
    def scope(s, y, z, L, r, k, trim):
        s.lathe([(y - L / 2, r * 1.15), (y - L * .32, r * 1.15), (y - L * .22, r * .75), (y + L * .18, r * .75), (y + L * .3, r * 1.3), (y + L / 2, r * 1.35)], k, z=z)
        s.ring(y - L * .46, .012, r * 1.22, trim, z=z); s.ring(y + L * .46, .012, r * 1.42, trim, z=z)
        for q in (y - L / 2 - .0005, y + L / 2 + .0005): s.cyl(min(q, q - .001), q + .001, r * 1.05, "glass", z=z)
        s.rod((0, y, z), (0, y, z + r * 1.7), r * .5, trim, 10); s.rod((0, y, z), (r * 1.6, y, z), r * .45, trim, 10)
        for q in (-L * .14, L * .12): s.box((0, y + q, z - r), (.018, .016, r * 1.6), k)

def bake(w, name):
    bm = w.bm; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); bm.faces.ensure_lookup_table()
    uv = bm.loops.layers.uv.new("UVMap"); col = bm.loops.layers.color.new("Col"); tree = BVHTree.FromBMesh(bm); rnd = random.Random(1)
    dirs = [Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized() for _ in range(28)]; size = max((v.co.length for v in bm.verts)); far = size * .12
    for f in bm.faces:
        tile = MAT[w.mats[f.material_index]][1]; n = f.normal; ax = max(range(3), key=lambda i: abs(n[i])); a, b = [(1, 2), (1, 0), (1, 0)][0 if ax == 0 else 1] if ax != 1 else (0, 2)
        if ax == 2: a, b = 1, 0
        glow = MAT[w.mats[f.material_index]][5]
        for l in f.loops:
            p = l.vert.co; l[uv].uv = (p[a] / tile, p[b] / tile); vn = (l.vert.normal * .4 + n).normalized(); o = p.lerp(f.calc_center_median(), .12) + n * .0012; hit = tot = 0
            for d in dirs:
                k = d.dot(vn)
                if k < 0: d, k = -d, -k
                r = tree.ray_cast(o, d, far); tot += k; hit += k * (1 - r[3] / far) if r[0] else 0
            v = 1.0 if glow else max(.25, 1 - 1.25 * hit / tot); l[col] = (v, v, v, 1)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for k in w.mats: me.materials.append(material(k))
    me.set_sharp_from_angle(angle=math.radians(38)); objs = [o]
    for n, p in w.e.items(): e = bpy.data.objects.new(n, None); e.location = p; bpy.context.scene.collection.objects.link(e); objs.append(e)
    bpy.ops.object.select_all(action="DESELECT")
    for x in objs: x.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", use_selection=True, export_apply=True, export_vertex_color="ACTIVE", export_animations=False, export_image_format="NONE")
    P = np.array([v.co for v in me.vertices]); print("[weapon]", name, "tris", sum(len(p.vertices) - 2 for p in me.polygons), "mats", len(w.mats), "size", (P.max(0) - P.min(0)).round(2), flush=True)
    for x in objs: bpy.data.objects.remove(x)

def pistol(w):
    w.box((0, .055, .052), (.030, .20, .034), "black", .005); w.box((0, .045, .028), (.027, .175, .022), "engraved", .004); w.box((0, .115, .026), (.022, .05, .02), "gold", .004)
    for i in range(6): w.box((0, -.032 + i * .006, .053), (.0325, .0025, .028), "steel", .0005)
    w.box((.0155, .06, .058), (.003, .045, .013), "gold", .001); w.cyl(.15, .163, .0095, "gold", z=.053); w.cyl(.1632, .1636, .006, "glass", z=.053)
    w.box((0, .145, .073), (.005, .008, .009), "gold", .001); w.box((0, -.035, .073), (.018, .008, .009), "black", .001); w.pgrip("grip", "gold", .1, .031, .0, .024); w.guard(.052, .018, "gold"); w.lion((.017, -.013, -.03), .026, X); w.lion((-.017, -.013, -.03), .026, -X)
    w.at("Muzzle", (0, .165, .053)); w.at("Fore", (-.012, .012, -.075)); w.at("Mag", (0, -.03, -.09)); w.at("Eject", (.018, .06, .062))
def revolver(w):
    w.cyl(.1, .27, .0125, "black", z=.062); w.box((0, .19, .078), (.008, .15, .008), "gold", .001); w.box((0, .165, .044), (.014, .12, .016), "engraved", .004); w.cyl(.268, .276, .0145, "gold", z=.062); w.cyl(.2762, .2766, .008, "glass", z=.062)
    w.box((0, .045, .072), (.022, .12, .016), "black", .004); w.box((0, .04, .024), (.024, .115, .016), "engraved", .004); w.box((0, -.012, .045), (.026, .03, .06), "engraved", .006); w.box((0, .1, .048), (.024, .014, .05), "engraved", .004)
    w.cyl(.008, .088, .029, "steel", z=.047, seg=18)
    for i in range(6): a = i * math.pi / 3; w.cyl(.03, .09, .0075, "black", x=math.cos(a) * .0265, z=.047 + math.sin(a) * .0265, seg=8)
    w.box((0, -.032, .074), (.01, .014, .03), "gold", .002, rx=.6); w.box((0, .262, .088), (.004, .016, .014), "gold", .001)
    w.plate([(-.03, .05), (.012, .03), (.006, -.015), (-.012, -.06), (-.02, -.085), (-.062, -.08), (-.056, -.04), (-.042, .0)], .03, "wood", bev=.008); w.lion((.017, -.03, -.035), .03, X); w.lion((-.017, -.03, -.035), .03, -X); w.guard(.048, .012, "gold", .028)
    w.at("Muzzle", (0, .278, .062)); w.at("Fore", (-.012, .012, -.075)); w.at("Mag", (0, .05, .03)); w.at("Eject", (.03, .04, .05))
def donali(w):
    for x in (-.0155, .0155): w.cyl(.1, .72, .0145, "steel", x=x, z=.066); w.cyl(.7202, .7206, .0105, "glass", x=x, z=.066)
    w.box((0, .4, .078), (.008, .62, .006), "gold", .001); w.ring(.705, .016, .031, "gold", z=.066); w.lathe([(.705, .003), (.72, .004)], "gold", z=.085, seg=8)
    w.box((0, .05, .055), (.046, .13, .058), "engraved", .007); w.lion((.024, .05, .055), .044, X); w.lion((-.024, .05, .055), .044, -X)
    w.lathe([(.13, .024), (.16, .031), (.27, .029), (.36, .022), (.38, .012)], "wood", z=.044); w.ring(.25, .01, .0315, "gold", z=.044)
    w.plate([(-.01, .078), (-.01, .03), (-.05, -.012), (-.1, -.02), (-.3, -.075), (-.335, -.075), (-.335, .05), (-.3, .055), (-.1, .045)], .038, "wood", bev=.009); w.box((0, -.342, -.012), (.041, .018, .132), "gold", .005)
    w.guard(.03, .02, "gold", .03); w.box((0, -.012, .09), (.01, .03, .008), "gold", .002)
    w.at("Muzzle", (0, .725, .066)); w.at("Fore", (0, .27, .01)); w.at("Mag", (0, .09, .06)); w.at("Eject", (0, .08, .08))
def toofan(w):
    w.box((0, .06, .062), (.044, .3, .056), "black", .008); w.box((.0225, .07, .062), (.003, .17, .032), "engraved", .001); w.box((-.0225, .07, .062), (.003, .17, .032), "engraved", .001); w.box((0, .06, .094), (.02, .26, .008), "steel", .001)
    for i in range(12): w.box((0, -.05 + i * .02, .1), (.022, .009, .006), "black", .001)
    w.cyl(.2, .33, .019, "black", z=.062)
    for i in range(4): w.ring(.225 + i * .025, .008, .021, "gold", z=.062)
    w.cyl(.33, .37, .0125, "gold", z=.062); w.cyl(.3702, .3706, .008, "glass", z=.062); w.box((0, .15, .0), (.028, .045, .09), "black", .005, rx=.05); w.box((0, .153, -.075), (.024, .04, .11), "black", .004, rx=.1); w.box((0, .159, -.133), (.03, .046, .014), "gold", .003, rx=.1)
    w.pgrip("grip", "gold", .095, .032, 0, .036); w.guard(.05, .032, "gold"); w.box((0, .19, .108), (.006, .01, .024), "gold", .001); w.box((0, -.06, .108), (.02, .01, .02), "gold", .001)
    for z in (.078, .045): w.rod((0, -.08, z), (0, -.27, z - .012), .007, "steel", 8)
    w.box((0, -.278, .04), (.03, .022, .13), "grip", .006); w.lion((.024, -.045, .06), .04, X); w.lion((-.024, -.045, .06), .04, -X)
    w.at("Muzzle", (0, .372, .062)); w.at("Fore", (0, .235, .012)); w.at("Mag", (0, .155, -.09)); w.at("Eject", (.024, .1, .075))
def baaz(w):
    w.cyl(.18, .86, .0125, "black", z=.07); w.lathe([(.86, .013), (.87, .02), (.94, .02), (.95, .014)], "gold", z=.07); w.cyl(.9502, .9506, .008, "glass", z=.07)
    for y in (.885, .91): w.box((0, y, .07), (.044, .01, .012), "black", .002)
    w.box((0, .09, .068), (.04, .24, .045), "engraved", .007); w.plate([(.45, .062), (.45, .034), (.2, .022), (.06, .018), (-.01, .03), (-.02, .075), (.06, .08), (.2, .07)], .046, "black", bev=.007)
    w.plate([(-.0, .07), (-.0, .02), (-.035, -.07), (-.075, -.07), (-.08, -.015), (-.17, -.03), (-.34, -.07), (-.37, -.07), (-.37, .062), (-.2, .066), (-.1, .045), (-.05, .06)], .038, "black", bev=.009); w.box((0, -.378, -.004), (.042, .018, .134), "gold", .005); w.box((0, -.24, .07), (.036, .12, .02), "engraved", .006)
    w.box((0, .11, .0), (.03, .075, .06), "black", .004, rx=.06); w.box((0, .11, -.034), (.033, .08, .01), "gold", .003, rx=.06); w.guard(.045, .018, "gold", .028); w.rod((.02, .0, .075), (.062, -.022, .06), .005, "gold"); w.lathe([(0, .004), (.008, .011), (.018, .009), (.022, .003)], "gold", seg=10, M=Matrix.Translation((.058, -.03, .058)) @ Matrix.Rotation(-.6, 4, "Z"))
    w.scope(.08, .135, .3, .024, "black", "gold")
    for x in (-1, 1): w.rod((x * .012, .43, .035), (x * .075, .47, -.15), .006, "steel"); w.box((x * .077, .471, -.153), (.022, .022, .01), "gold", .003)
    w.lion((.024, .14, .048), .036, X); w.lion((-.024, .14, .048), .036, -X); w.at("Muzzle", (0, .952, .07)); w.at("Fore", (0, .31, .0)); w.at("Mag", (0, .11, -.02)); w.at("Eject", (.022, .1, .085))
def brahmastra(w):
    z = .1; w.lathe([(-.42, .052), (.36, .052)], "marble", z=z, seg=20); w.lathe([(.34, .055), (.36, .066), (.45, .066), (.47, .078), (.5, .098), (.525, .098), (.525, .078), (.46, .055), (.4, .05)], "engraved", z=z, seg=22, cap=False)
    w.lathe([(-.6, .03), (-.6, .096), (-.585, .102), (-.56, .098), (-.5, .066), (-.44, .056), (-.4, .056)], "engraved", z=z, seg=22); w.cyl(-.602, -.5995, .075, "glass", z=z)
    w.lathe([(.36, .036), (.56, .036)], "marble", z=z); w.ring(.565, .03, .04, "gold", z=z); w.lathe([(.58, .038), (.66, .024), (.67, .024)], "marble", z=z); w.lathe([(.665, .026), (.70, .014), (.712, .006), (.715, 0)], "gold", z=z)
    for y in (.3, .13, -.14, -.3): w.ring(y, .022, .0565, "engraved", z=z, seg=20)
    for x in (-1, 1): w.pipe([(x * .03, .3, z + .055), (x * .03, .1, z + .058), (x * .03, .06, z + .052)], .005, "gold"); w.pipe([(x * .055, -.1, z + .03), (x * .058, -.16, z + .032), (x * .058, -.36, z + .032)], .005, "gold")
    w.box((0, -.01, z - .02), (.112, .17, .1), "black", .012); w.box((0, .02, .035), (.045, .13, .03), "black", .006)
    for x in (-1, 1): w.box((x * .057, -.02, z - .005), (.004, .11, .1), "engraved", .002); w.lion((x * .062, -.02, z), .1, (x, .15, 0)); w.rod((x * .02, .09, .03), (x * .02, -.05, .03), .004, "gold")
    w.scope(.0, z + .105, .16, .022, "black", "gold"); w.pgrip("grip", "gold", .11, .034, 0, .025); w.guard(.052, .022, "gold", .028); w.fgrip(.2, .045, "grip", "gold", .12)
    w.plate([(-.11, .045), (-.12, .005), (-.2, -.025), (-.24, -.03), (-.25, -.015), (-.16, .03), (-.15, .05)], .035, "black", bev=.006); w.at("Muzzle", (0, .72, z)); w.at("Fore", (0, .2, -.01)); w.at("Mag", (0, .56, z)); w.at("Back", (0, -.6, z))
def kabaad_top(w):
    z = .1; w.lathe([(-.4, .052), (-.18, .054), (-.17, .058), (.1, .058), (.11, .054), (.4, .054)], "rust", z=z, seg=16); w.lathe([(.36, .06), (.37, .082), (.47, .084), (.48, .078), (.48, .066), (.38, .056)], "rust", z=z, seg=16, cap=False)
    w.lathe([(-.56, .04), (-.56, .088), (-.545, .09), (-.5, .066), (-.45, .055), (-.4, .06), (-.385, .06)], "steel", z=z, seg=16); w.cyl(-.5615, -.5595, .07, "glass", z=z)
    w.cyl(.2, .33, .0565, "hazard", z=z, seg=16); w.cyl(-.36, -.29, .0545, "hazard", z=z, seg=16); w.lathe([(.38, .034), (.55, .036), (.57, .042), (.6, .04), (.655, .02), (.67, .014), (.7, .014), (.7, 0)], "rust", z=z)
    for i in range(4): a = i * math.pi / 2 + .78; w.box((math.cos(a) * .05, .5, z + math.sin(a) * .05), (.03, .07, .005), "rust", .001, ry=-a)
    w.ring(.565, .008, .045, "copper", z=z); w.box((0, .0, z + .045), (.07, .2, .03), "steel", .004, rz=.04)
    for i in range(5):
        for x in (-.036, .036): w.lathe([(0, .006), (.006, .004)], "steel", seg=6, M=Matrix.Translation((x, -.08 + i * .04, z + .058)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    for i in range(10): a = i * math.pi / 5; w.cyl(.482, .488, .006, "steel", x=math.cos(a) * .074, z=z + math.sin(a) * .074, seg=6)
    for x, y, q in ((.06, -.05, z + .01), (.06, .06, z - .03), (-.06, .02, z)):
        sx = 1 if x > 0 else -1; M = Matrix.Translation((x, y, q)) @ Matrix.Rotation(-sx * math.pi / 2, 4, "Z"); w.lathe([(-.01, .026), (.01, .027), (.013, .023)], "copper", seg=14, M=M); w.lathe([(.0125, .022), (.0135, .022)], "dial", seg=14, M=M); w.box((x + sx * .0145, y, q + .006), (.001, .003, .02), "ruby", 0, rx=.5)
    w.pipe([(.05, -.05, z - .02), (.075, -.07, z - .04), (.07, -.1, z - .05), (.055, -.16, z - .04), (.05, -.22, z)], .008, "copper"); w.pipe([(.045, -.12, z + .04), (.05, -.2, z + .06), (.035, -.27, z + .05)], .006, "copper"); w.lathe([(-.25, .008), (-.24, .024), (-.15, .024), (-.13, .008)], "steel", x=.065, z=z - .06, seg=12)
    w.box((0, .42, z + .1), (.014, .02, .04), "rust", .002); w.box((0, -.1, z + .08), (.014, .1, .018), "rust", .002); w.box((0, -.13, z + .105), (.02, .008, .04), "rust", .002); w.rod((0, -.33, z), (0, -.33, z + .085), .006, "steel"); w.rod((-.022, -.33, z + .085), (.022, -.33, z + .085), .005, "steel")
    w.box((0, .02, .035), (.045, .14, .04), "rust", .004); w.pgrip("wrap", "rust", .11, .036, 0, .025); w.guard(.052, .018, "rust", .028); w.pipe([(0, .28, .055), (0, .25, .035), (0, .215, .03), (0, .2, .01), (0, .2, -.09)], .017, "rust", 10); w.cyl(-.005, .005, .001, "rust"); w.lathe([(0, .0195), (.06, .0195)], "wrap", seg=10, M=Matrix.Translation((0, .2, 0)) @ Matrix.Rotation(-math.pi / 2, 4, "X"))
    for a, b, k in (((0, -.3, .05), (0, -.6, .02), "rust"), ((0, -.33, .04), (0, -.6, -.1), "rust"), ((0, -.6, .04), (0, -.6, -.12), "rust"), ((0, -.42, .038), (0, -.5, .03), "wrap"), ((0, -.46, -.02), (0, -.46, .03), "wrap")): w.rod(a, b, .016 if k == "wrap" else .013, k, 8)
    w.at("Muzzle", (0, .7, z)); w.at("Fore", (0, .2, -.03)); w.at("Mag", (0, .55, z)); w.at("Back", (0, -.56, z))
def dahaad(w):
    z = .1; w.box((0, .02, z), (.15, .26, .16), "black", .018); w.box((0, .02, z + .09), (.07, .2, .035), "carbon", .008); w.box((0, .08, z + .115), (.03, .1, .02), "gold", .004); w.box((0, .165, z), (.19, .05, .19), "black", .016); w.lathe([(-.34, .06), (-.13, .066)], "black", z=z + .02, seg=16); w.lathe([(-.31, .062), (-.17, .067)], "glow", z=z + .02, seg=16)
    for i in range(8): a = i * math.pi / 4; w.rod((math.cos(a) * .066, -.33, z + .02 + math.sin(a) * .066), (math.cos(a) * .07, -.14, z + .02 + math.sin(a) * .07), .008, "black", 6)
    w.ring(-.33, .02, .074, "gold", z=z + .02); w.ring(-.14, .02, .078, "gold", z=z + .02); w.box((0, -.37, z - .02), (.05, .05, .2), "grip", .01); w.box((0, -.25, z - .075), (.035, .24, .03), "black", .006)
    for x in (-1, 1):
        w.box((x * .077, .0, z + .03), (.006, .16, .04), "carbon", .002); w.box((x * .079, -.02, z - .03), (.008, .12, .014), "gold", .002); w.pipe([(x * .07, -.13, z - .03), (x * .095, -.16, z - .05), (x * .085, -.22, z - .055), (x * .06, -.28, z - .02)], .005, "glow")
        for q in (-1, 1):
            cx, cz = x * .055, z + q * .055; w.cyl(.18, .3, .046, "carbon", x=cx, z=cz, seg=14); w.ring(.3, .02, .05, "gold", x=cx, z=cz); w.cyl(.3, .52, .034, "glow", x=cx, z=cz, seg=12)
            for i in range(6): a = i * math.pi / 3; w.rod((cx + math.cos(a) * .037, .3, cz + math.sin(a) * .037), (cx + math.cos(a) * .037, .52, cz + math.sin(a) * .037), .011, "black", 5)
            for y in (.35, .41, .47): w.ring(y, .008, .043, "black", x=cx, z=cz, seg=12)
            w.ring(.52, .02, .05, "gold", x=cx, z=cz); w.lathe([(.53, .044), (.54, .049), (.62, .049), (.63, .044)], "black", x=cx, z=cz, seg=14); w.ring(.612, .012, .0505, "gold", x=cx, z=cz); w.ring(.628, .008, .046, "glow", x=cx, z=cz); w.cyl(.629, .6315, .034, "glow", x=cx, z=cz, seg=12)
            w.pipe([(cx + math.cos(t * 1.1) * .054, .32 + t * .0105, cz + math.sin(t * 1.1) * .054) for t in range(18)], .0035, "glow", 5)
    w.scope(-.02, z + .15, .13, .018, "black", "gold"); w.pgrip("grip", None, .11, .036, 0, .025); w.guard(.052, .022, "gold", .028); w.fgrip(.2, .015, "grip", "black", .11); w.lion((.081, .06, z), .06, X); w.lion((-.081, .06, z), .06, -X)
    w.at("Muzzle", (0, .635, z)); w.at("Fore", (0, .2, -.04)); w.at("Mag", (0, -.24, z)); w.at("Eject", (.08, .05, z))
def paisa_top(w):
    z = .085; w.box((0, .02, z), (.085, .2, .085), "black", .012); w.lathe([(.11, .062), (.3, .066)], "cash", z=z, seg=20); w.ring(.12, .02, .069, "gold", z=z, seg=20); w.ring(.295, .024, .072, "engraved", z=z, seg=20)
    for i in range(4): a = i * math.pi / 2 + .78; w.rod((math.cos(a) * .068, .11, z + math.sin(a) * .068), (math.cos(a) * .07, .3, z + math.sin(a) * .07), .006, "gold")
    for x, q, d in ((0, .085, (.19, .024)), (0, -.085, (.19, .024)), (.085, 0, (.024, .19)), (-.085, 0, (.024, .19))): w.box((x, .345, z + q), (d[0], .09, d[1]), "black", .007); w.box((x * .99, .392, z + q * .99), (d[0] * 1.02, .01, d[1] * 1.05), "engraved", .002)
    w.box((0, .31, z), (.16, .012, .16), "glass", .002); w.lion((0, .33, z), .125, Y)
    for i in range(7): w.box((.012 * math.sin(i * 2.1), .0 + i * .014, z + .075 + .008 * math.sin(i)), (.1, .002, .06), "cash", 0, rx=.25 - i * .09, ry=.3 * math.sin(i * 1.7))
    w.box((0, .04, z + .046), (.05, .13, .016), "gold", .004); w.box((0, -.08, z), (.06, .05, .06), "engraved", .01)
    for x in (-1, 1): w.lathe([(0, .02), (.008, .02), (.01, .014)], "gold", seg=12, M=Matrix.Translation((x * .042, -.03, z)) @ Matrix.Rotation(-x * math.pi / 2, 4, "Z")); w.box((x * .044, .05, z), (.004, .07, .04), "engraved", .001)
    w.pgrip("grip", "gold", .11, .036, 0, .04); w.guard(.054, .034, "gold", .028); w.fgrip(.21, .02, "grip", "gold", .1); w.at("Muzzle", (0, .4, z)); w.at("Fore", (0, .21, -.035)); w.at("Mag", (0, .05, z + .06))
def sone_bomb(w):
    w.lathe([(-.045, .012), (-.04, .024), (-.02, .034), (.005, .037), (.03, .031), (.045, .019)], "carbon", seg=20, M=Matrix.Rotation(math.pi / 2, 4, "X"))
    for i in range(8): a = i * math.pi / 4; w.pipe([(math.cos(a) * r, math.sin(a) * r, q) for q, r in ((-.045, .013), (-.04, .025), (-.02, .035), (.005, .038), (.03, .032), (.046, .02))], .0026, "gold")
    for q, r in ((-.028, .0315), (-.011, .0365), (.006, .0378), (.023, .0345)): w.loop((0, 0, q), r, .0026, "gold", X, Y, 20)
    R = Matrix.Rotation(math.pi / 2, 4, "X"); w.lathe([(.042, .021), (.046, .019), (.06, .016), (.062, .018)], "engraved", M=R, seg=16); w.box((0, .002, .073), (.02, .034, .026), "gold", .003); w.plate([(-.012, .088), (.022, .09), (.034, .07), (.046, .02), (.046, -.02), (.041, -.02), (.04, .02), (.028, .066), (.018, .084), (-.012, .083)], .016, "engraved", bev=.001); w.lion((0, .042, .045), .022, Y); w.loop((.018, -.004, .058), .014, .002, "ruby", Y, Z, 14); w.at("Muzzle", (0, 0, 0))
def kabaad_bomb(w):
    R = Matrix.Rotation(math.pi / 2, 4, "X"); w.lathe([(-.065, .028), (-.06, .034), (.045, .034), (.056, .026), (.06, .014)], "rust", M=R, seg=16); w.lathe([(-.04, .0355), (-.012, .036)], "wrap", M=R, seg=16)
    for q in (-.062, .046): w.lathe([(q, .0355), (q + .005, .0355)], "steel", M=R, seg=16)
    for q, t in ((.004, .1), (.014, -.12), (.024, .08)):
        w.pipe([(math.cos(a) * .037, math.sin(a) * .037, q + math.sin(a + q * 90) * .006) for a in (i * math.pi / 8 for i in range(17))], .0016, "steel", 5)
        for i in range(5): a = i * 1.257 + q * 100; p = Vector((math.cos(a) * .037, math.sin(a) * .037, q)); d = Vector((math.cos(a + t * 5), math.sin(a + t * 5), .6)).normalized() * .012; w.rod(p - d, p + d, .0012, "steel", 4)
    w.box((0, .0, .072), (.018, .026, .026), "rust", .002); w.plate([(-.01, .088), (.02, .088), (.036, .07), (.042, .01), (.038, .01), (.03, .066), (.018, .083), (-.01, .083)], .012, "steel", bev=.0008); w.rod((.018, -.012, .055), (.022, -.016, .076), .006, "rust"); w.loop((-.016, -.012, .07), .014, .0018, "steel", Y, Z, 12); w.at("Muzzle", (0, 0, 0))
def bijli_gola(w):
    R = Matrix.Rotation(math.pi / 2, 4, "X"); N = 10; w.lathe([(-math.cos(math.pi * i / N) * .044, math.sin(math.pi * i / N) * .044) for i in range(N + 1)], "glow", M=R, seg=18)
    for s in (-1, 1): w.lathe([(s * math.cos(t) * .048, math.sin(t) * .048) for t in (.05, .3, .55, .78, .9)][::-s], "carbon", M=R, seg=18); w.loop((0, 0, s * .03), .038, .003, "gold", X, Y, 20)
    for i in range(6):
        a = i * math.pi / 3; w.pipe([(math.cos(a) * math.cos(b) * .047, math.sin(a) * math.cos(b) * .047, math.sin(b) * .047) for b in (-.75, -.35, 0, .35, .75)], .0045, "gold" if i % 2 else "black")
        b = a + .52; w.box((math.cos(b) * .046, math.sin(b) * .046, 0), (.006, .02, .018), "gold", .002, rz=b)
    w.lathe([(.044, .018), (.052, .018), (.055, .012), (.062, .011)], "engraved", M=R, seg=14); w.box((0, 0, .064), (.014, .026, .01), "black", .002); w.loop((0, .016, .064), .011, .002, "gold", Y, Z, 12); w.at("Muzzle", (0, 0, 0))
def talwar(w):
    c = [(.09 + i * .062, .0 + (i / 12) ** 2 * .2) for i in range(13)]; back = [(y, z + .02 - .004 * (i / 12)) for i, (y, z) in enumerate(c)]; edge = [(y + .012 * i / 12, z - .02 + .012 * max(0, i - 8) / 4) for i, (y, z) in enumerate(c)]; tip = (c[-1][0] + .07, c[-1][1] + .05)
    vs, fs = [], []
    for (by, bz), (ey, ez) in zip(back, edge): vs += [(-.003, by, bz), (.003, by, bz), (.0035, (by + ey) / 2, (bz + ez) / 2 + .002), (0, ey, ez), (-.0035, (by + ey) / 2, (bz + ez) / 2 + .002)]
    for i in range(12): fs += [(i * 5 + j, i * 5 + (j + 1) % 5, i * 5 + 5 + (j + 1) % 5, i * 5 + 5 + j) for j in range(5)]
    vs.append((0, *tip)); n = len(vs) - 1; fs += [(60 + j, 60 + (j + 1) % 5, n) for j in range(5)]; w.add(vs, fs, "steel")
    for x in (-1, 1): w.add([(x * .0036, y, z + q) for y, z in c[:9] for q in (.016, .003)], [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(8)], "engraved")
    w.lathe([(-.07, .012), (-.05, .015), (.0, .0135), (.05, .016), (.07, .014)], "engraved", seg=12)
    for y in (-.05, -.02, .01, .04): w.ring(y, .006, .0175, "gold", seg=12)
    w.box((0, .078, 0), (.022, .022, .13), "engraved", .006); w.box((0, .1, 0), (.012, .05, .045), "engraved", .004, taper=.6)
    for s in (-1, 1): w.lathe([(-.008, .005), (0, .012), (.008, .005)], "gold", z=s * .066, x=0, seg=10, M=Matrix.Translation((0, .078, s * .07)))
    w.pipe([(0, .078, -.06), (0, .05, -.075), (0, .0, -.07), (0, -.05, -.05), (0, -.075, -.03), (0, -.07, -.018)], .006, "gold"); w.lion((0, -.1, 0), .062, -Y); w.at("Muzzle", (0, .9, .2))
def hathoda(w):
    w.lathe([(-.09, .014), (.5, .013)], "grip", seg=12)
    for y, r in ((-.09, .024), (-.075, .026), (.09, .02), (.13, .018), (.33, .018), (.4, .02), (.47, .026)): w.ring(y, .022, r, "engraved", seg=12)
    w.lathe([(-.125, .01), (-.115, .026), (-.1, .026), (-.09, .018)], "gold", seg=8); R = Matrix.Translation((0, .53, 0)) @ Matrix.Rotation(math.pi / 2, 4, "X")
    w.lathe([(-.1, .052), (.1, .052)], "black", seg=8, M=R)
    for s in (-1, 1): w.lathe([(s * a, r) for a, r in ((.075, .058), (.085, .068), (.13, .068), (.142, .058))][::s], "engraved", seg=8, M=R); w.lathe([(s * .141, .045), (s * .15, .036)][::s], "gold", seg=8, M=R); w.lion((0, .53, s * .15), .06, (0, 0, s), Y)
    w.ring(.53, .05, .03, "gold"); w.lathe([(-.022, .06), (.022, .06)], "engraved", seg=8, M=R); w.at("Muzzle", (0, .53, 0))
def kaanta(w):
    w.lathe([(-.09, .017), (.1, .018)], "wrap", seg=12); w.lathe([(.09, .02), (.11, .024), (.35, .032), (.6, .036), (.61, .03)], "rust", seg=14); w.ring(-.095, .03, .025, "rust")
    for y in (.12, .3, .47, .59): w.ring(y, .018, .024 + y * .028, "steel")
    w.pipe([(math.cos(t * .7) * (.03 + t * .0004), .15 + t * .011, math.sin(t * .7) * (.03 + t * .0004)) for t in range(40)], .003, "steel", 5); r = random.Random(3)
    for i in range(22): a = i * 2.4; y = .2 + i * .018; d = Vector((math.cos(a), r.uniform(-.3, .4), math.sin(a))).normalized(); p = Vector((0, y, 0)); w.rod(p + d * .025, p + d * r.uniform(.07, .1), .006, "steel", 6, .0004)
    for i in range(3): w.loop((0, -.12 - i * .022, 0), .012, .0035, "steel", Y, Z if i % 2 else X, 10)
    w.at("Muzzle", (0, .6, 0))
def bijli_gada(w):
    w.lathe([(-.1, .016), (.42, .017)], "carbon", seg=12); w.pipe([(math.cos(t * .5) * .0185, -.02 + t * .011, math.sin(t * .5) * .0185) for t in range(40)], .0045, "gold", 5); w.pipe([(math.cos(t * .5 + 3) * .018, -.02 + t * .011, math.sin(t * .5 + 3) * .018) for t in range(40)], .0028, "glow", 5)
    for y, r in ((-.1, .026), (.05, .023), (.4, .03), (.44, .036)): w.ring(y, .026, r, "engraved")
    w.lathe([(-.15, 0), (-.135, .014), (-.115, .016)], "glow", seg=6); C = Vector((0, .55, 0)); N = 10; q = .11
    w.lathe([(.55 - math.cos(math.pi * i / N) * q, math.sin(math.pi * i / N) * q) for i in range(N + 1)], "carbon", seg=18)
    for y, r in ((.47, .078), (.63, .078)): w.lathe([(y - .012, r - .008), (y - .005, r + .006), (y + .005, r + .006), (y + .012, r - .008)], "glow", seg=20)
    for i in range(5): a = i * 1.257; w.pipe([C + Vector((math.cos(a) * math.sin(t), -math.cos(t), math.sin(a) * math.sin(t))) * .113 for t in (.35, .7, 1.1, 1.57, 2.05, 2.5, 2.85)], .009, "engraved", 6); w.pipe([C + Vector((math.cos(a + .63 + .09 * (-1) ** j) * math.sin(t), -math.cos(t), math.sin(a + .63 + .09 * (-1) ** j) * math.sin(t))) * .1115 for j, t in enumerate((.8, 1.1, 1.4, 1.7, 2.0, 2.3))], .003, "glow", 5)
    for i in range(14):
        t = math.acos(1 - 2 * (i + .5) / 14); a = i * 2.4; d = Vector((math.cos(a) * math.sin(t), -math.cos(t), math.sin(a) * math.sin(t)))
        if d.y < -.8: continue
        w.rod(C + d * .1, C + d * .118, .017, "glow", 8, .014); w.rod(C + d * .112, C + d * .16, .013, "gold", 8, .0005)
    w.lathe([(.65, .03), (.68, .034), (.7, .02), (.725, 0)], "glow", seg=6); w.at("Muzzle", (0, .55, 0))
def chhadi(w):   # held just under the lion knob
    w.lathe([(-.06, .012), (.86, .0085)], "ivory", seg=12); w.lathe([(.8, .0105), (.86, .0105), (.93, .003), (.935, 0)], "gold", seg=12); w.lathe([(-.08, .012), (-.07, .018), (-.02, .0165), (.05, .0145), (.06, .0125)], "engraved", seg=12); w.lathe([(-.125, .012), (-.115, .024), (-.1, .03), (-.085, .026), (-.075, .015)], "gold", seg=12); w.lion((0, -.125, 0), .11, -X, -Y); w.at("Muzzle", (0, .9, 0))
def mukke(w):   # across the knuckles: finger holes along X
    for i in range(4): w.loop(((i - 1.5) * .027, .03, 0), .0135, .0052, "gold", X, Y, 16)
    w.pipe([((i - 3) * .017, .043 - abs(i - 3) * .0015, 0) for i in range(7)], .006, "engraved"); w.pipe([(-.05, .02, 0), (-.045, -.004, 0), (-.036, -.018, 0), (0, -.024, 0), (.036, -.018, 0), (.045, -.004, 0), (.05, .02, 0)], .0085, "engraved", 8); w.lion((0, .036, .008), .032, Z, Y); w.at("Muzzle", (0, .05, 0))
ALL = [pistol, revolver, donali, toofan, baaz, kabaad_top, brahmastra, paisa_top, dahaad, kabaad_bomb, sone_bomb, bijli_gola, talwar, hathoda, kaanta, bijli_gada, chhadi, mukke]
for f in ALL:
    if only and f.__name__ not in only: continue
    w = W(); f(w); bake(w, f.__name__)
