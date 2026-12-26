"""Hero cars: cut the last shreds of the scanned tyre out of the body (they showed as a second, torn tyre behind the clean
wheel when it steers). traffic_suv: the spare wheel was part of the rear axle and swung round the car; it joins the body.
Safe to run again.  Blender -b -P tools/clean_tyres.py -- <kind> [<kind> ...]"""
import bpy, bmesh, os, sys
import numpy as np

CARS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/world/cars")

OPEN = {"barfani", "brute", "safari", "jungleking", "sonabhalu"}   # buggy + lifted trucks: open wheels, no arches to line
NUDGE = {"aagbaaz": 0.2}   # rear axle was cut this far (m) behind its arch


def bounds(o):
    P = np.array([o.matrix_world @ v.co for v in o.data.vertices])
    return P, P.min(0), P.max(0)


def islands(bm):
    left = set(bm.faces)
    while left:
        isle, todo = [], [left.pop()]
        while todo:
            f = todo.pop(); isle.append(f)
            for v in f.verts:
                for g in v.link_faces:
                    if g in left:
                        left.discard(g); todo.append(g)
        yield isle


for kind in sys.argv[sys.argv.index("--") + 1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CARS, kind + ".glb"))
    ms = [o for o in bpy.data.objects if o.type == "MESH"]
    wheels = [o for o in ms if o.name.startswith("Wheel")]
    body = max((o for o in ms if o not in wheels), key=lambda o: len(o.data.polygons))
    n = 0
    if kind == "traffic_suv":
        w = next(o for o in wheels if o.name == "WheelsBack")
        r = next(o for o in wheels if o.name == "WheelFL").dimensions.z / 2
        c = w.matrix_world.translation
        for p in w.data.polygons:
            q = w.matrix_world @ p.center
            p.select = ((q.y - c.y) ** 2 + (q.z - c.z) ** 2) ** 0.5 > r * 1.02
            n += p.select
        for v in w.data.vertices: v.select = False
        for e in w.data.edges: e.select = False
        bpy.context.view_layer.objects.active = w
        bpy.ops.object.select_all(action="DESELECT"); w.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_mode(type="FACE")
        if n: bpy.ops.mesh.separate(type="SELECTED")
        bpy.ops.object.mode_set(mode="OBJECT")
        spare = [o for o in bpy.context.selected_objects if o is not w]
        if spare:
            bpy.ops.object.select_all(action="DESELECT"); spare[0].select_set(True); body.select_set(True)
            bpy.context.view_layer.objects.active = body; bpy.ops.object.join()
    else:
        if kind in NUDGE and "WheelWell" not in body.data.materials:
            next(o for o in wheels if o.name == "WheelsBack").location.y += NUDGE[kind]
            bpy.context.view_layer.update()
        spots = []   # y, z, radius, inner |x|, outer |x|
        for w in wheels:
            P, lo, hi = bounds(w)
            xo = np.abs(P[:, 0]).max()
            out = np.abs(P[:, 0])
            tw = xo - out.min() if w.name.startswith("WheelF") else 0.36
            spots.append(((lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2, (hi[2] - lo[2]) / 2, xo - 1.2 * tw, xo + 0.12))
        bm = bmesh.new(); bm.from_mesh(body.data); bm.transform(body.matrix_world)
        dead = []
        for f in bm.faces:
            c = f.calc_center_median()
            for y, z, r, xi, xo in spots:
                if xi < abs(c.x) < xo:
                    d = ((c.y - y) ** 2 + (c.z - z) ** 2) ** 0.5
                    # the arch above stays whole; under the axle only faces lying wholly near the tread are old tyre
                    if all(((v.co.y - y) ** 2 + (v.co.z - z) ** 2) ** 0.5 < r * (1.18 if c.z < z - 0.1 * r else 1.03) for v in f.verts):
                        dead.append(f); break
        n = len(dead)
        bmesh.ops.delete(bm, geom=dead, context="FACES")
        crumbs = []
        for isle in islands(bm):
            if len(isle) > 80: continue
            vs = [v.co for f in isle for v in f.verts]
            if any(all(abs(v.x) > xi - 0.15 and ((v.y - y) ** 2 + (v.z - z) ** 2) ** 0.5 < r * 1.25 for v in vs) for y, z, r, xi, _ in spots):
                crumbs += isle
        n += len(crumbs)
        bmesh.ops.delete(bm, geom=crumbs, context="FACES")
        if kind not in OPEN and "WheelWell" not in body.data.materials:   # dark wheel well: no daylight through the cut
            mat = bpy.data.materials.new("WheelWell"); mat.use_nodes = True
            b = next(q for q in mat.node_tree.nodes if q.type == "BSDF_PRINCIPLED")
            b.inputs["Base Color"].default_value = (0.012, 0.012, 0.014, 1); b.inputs["Roughness"].default_value = 1.0
            mat.use_backface_culling = False
            body.data.materials.append(mat); slot = len(body.data.materials) - 1
            for y, z, r, xi, xo in spots:
                for s in (1, -1):
                    a, o = s * (xi - 0.06), s * (xo - 0.25)
                    ring = lambda x, k: [bm.verts.new((x, y + k * r * np.cos(t), z + k * r * np.sin(t))) for t in np.linspace(0.12, np.pi - 0.12, 15)]
                    inn, out = ring(a, 1.3), ring(o, 1.07)   # a cone: wide where the body hides it, tight at the fender
                    new = [bm.faces.new((inn[i], inn[i + 1], out[i + 1], out[i])) for i in range(14)] + [bm.faces.new(inn)]
                    for f in new: f.material_index = slot
        bm.transform(body.matrix_world.inverted()); bm.to_mesh(body.data); bm.free()
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(CARS, kind + ".glb"), use_selection=True, export_image_format="JPEG", export_jpeg_quality=95)
    print("CLEANED", kind, n, "faces, wheels", [o.name for o in wheels])
