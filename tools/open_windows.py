"""See-through windows for the traffic cars, so the baked drivers show (car.gd SEATS). Idempotent: run after make_desi.py / import_kenney_cars.py.
blender -b -P tools/open_windows.py [-- kind ...]
Desi kit: cut the painted panel behind every VGlass pane. Kenney: the pale window faces of the colour map become VGlass. Then VGlass turns clear."""
import os, sys
import bpy, bmesh
import numpy as np
from mathutils import Vector
CARS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/world/cars")
PANEL = ["bus", "traffic_pickup", "traffic_delivery"]
KENNEY = ["traffic_police", "traffic_suv", "traffic_van", "traffic_ambulance", "traffic_fire", "traffic_garbage"]
CLEAR = ["auto", "traffic_sedan", "traffic_hatch", "traffic_taxi", "traffic_lux"]
only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else PANEL + KENNEY + CLEAR

def clear_glass(m):
    m.name = "VGlass"; m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    for l in list(b.inputs["Base Color"].links): m.node_tree.links.remove(l)
    b.inputs["Base Color"].default_value = (0.05, 0.07, 0.08, 1); b.inputs["Alpha"].default_value = 0.28
    b.inputs["Metallic"].default_value = 0.0; b.inputs["Roughness"].default_value = 0.05; m.use_backface_culling = False
    try: m.surface_render_method = "BLENDED"
    except Exception: m.blend_method = "BLEND"

def panes(bm, gi):
    """Bounding boxes of the loose glass boxes."""
    seen, res = set(), []
    for f in bm.faces:
        if f.material_index != gi or f in seen: continue
        st, isl = [f], []; seen.add(f)
        while st:
            x = st.pop(); isl.append(x)
            for v in x.verts:
                for g in v.link_faces:
                    if g.material_index == gi and g not in seen: seen.add(g); st.append(g)
        P = np.array([v.co for x in isl for v in x.verts]); res.append((P.min(0), P.max(0)))
    return res

for kind in only:
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f"{CARS}/{kind}.glb")
    o = max((o for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith("Wheel")), key=lambda o: len(o.data.polygons)); me = o.data
    names = [m.name.split(".")[0] for m in me.materials]; n = 0
    if kind in KENNEY and "VGlass" not in names:
        im = next(x.image for x in me.materials[0].node_tree.nodes if x.type == "TEX_IMAGE"); T = np.array(im.pixels[:]).reshape(im.size[1], im.size[0], -1); h, w = T.shape[:2]
        me.materials.append(bpy.data.materials.new("VGlass")); uv = me.uv_layers[0].data
        for p in me.polygons:
            u = np.mean([uv[l].uv[:] for l in p.loop_indices], axis=0); c = T[int(u[1] % 1 * (h - 1)), int(u[0] % 1 * (w - 1)), :3]
            if c[2] > 0.985 and 0.80 < c[0] < 0.975: p.material_index = len(me.materials) - 1; n += 1
        me.materials[0].use_backface_culling = False
    elif kind in PANEL:
        amin = 0.04 if kind == "traffic_pickup" else 0.25   # its cab panels are small triangles
        gi = names.index("VGlass"); bm = bmesh.new(); bm.from_mesh(me)
        for lo, hi in panes(bm, gi):
            ax = int(np.argmin(hi - lo)); uvw = [i for i in range(3) if i != ax]; mid = (lo + hi) / 2
            def near(f):
                q = f.calc_center_median(); V = np.array([v.co for v in f.verts])
                return f.material_index != gi and abs(f.normal[ax]) > 0.75 and np.abs(V[:, ax] - mid[ax]).min() < 0.4 and all(V[:, i].max() > lo[i] and V[:, i].min() < hi[i] for i in uvw) and names[f.material_index] in ("Atlas", "Paint") and f.calc_area() > amin
            for i in uvw:
                for val in (lo[i] + 0.02, hi[i] - 0.02):
                    fs = [f for f in bm.faces if near(f)]; no = Vector((0, 0, 0)); no[i] = 1; co = Vector((0, 0, 0)); co[i] = val
                    bmesh.ops.bisect_plane(bm, geom=list({x for f in fs for x in (*f.verts, *f.edges, f)}), plane_co=co, plane_no=no)
            dead = []
            for f in bm.faces:
                q = f.calc_center_median()
                if f.material_index != gi and names[f.material_index] in ("Atlas", "Paint") and abs(f.normal[ax]) > 0.75 and abs(q[ax] - mid[ax]) < 0.4 and all(lo[i] < q[i] < hi[i] for i in uvw) \
                   and all(all(lo[i] - 0.01 < v.co[i] < hi[i] + 0.01 for i in uvw) for v in f.verts) and f.calc_area() > (0.01 if amin < 0.25 else 0.12): dead.append(f)
            n += len(dead); bmesh.ops.delete(bm, geom=dead, context="FACES")
        bm.to_mesh(me); bm.free()
    for m in me.materials:
        if m.name.split(".")[0] == "VGlass": clear_glass(m)
        elif kind not in ("auto",): m.use_backface_culling = False
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=f"{CARS}/{kind}.glb", use_selection=True, export_apply=True, export_vertex_color="ACTIVE", export_animations=False)
    print("[windows]", kind, "faces opened:", n, [m.name for m in me.materials])
