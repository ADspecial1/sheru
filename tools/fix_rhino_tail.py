# Tester 2026-12-14 "clothes glitch on bodyguards": the rhino is built from vikrant.blend (tiger) and kept the tiger's
# long tail (make_troops.py removes Tail_ only for bhalu/naag). After the bake it is part of the one rhino_Game mesh and
# hangs from the hips to the floor over the suit trousers (grey stripe down the back, between the legs).
# This deletes the tail's loose parts from art/models/rhino_fighter.blend and re-exports the GLB exactly like
# build_fighter.py / add_money_clips.py (all 25 clips are in the blend).
#   /Applications/Blender.app/Contents/MacOS/Blender -b art/models/rhino_fighter.blend -P tools/fix_rhino_tail.py [-- --write]
# Without --write it only lists the parts it would delete.
import bpy, bmesh, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WRITE = "--write" in sys.argv
ob = bpy.data.objects["rhino_Game"]
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
mw = ob.matrix_world
bm = bmesh.new()
bm.from_mesh(ob.data)
bm.verts.ensure_lookup_table()
zs = [(mw @ v.co).z for v in bm.verts]
H = max(zs) - min(zs)
z0 = min(zs)

parts, seen = [], set()
for v in bm.verts:
    if v.index in seen:
        continue
    stack, comp = [v], []
    seen.add(v.index)
    while stack:
        a = stack.pop()
        comp.append(a)
        for e in a.link_edges:
            b = e.other_vert(a)
            if b.index not in seen:
                seen.add(b.index)
                stack.append(b)
    parts.append(comp)

tail = []
for comp in parts:
    ws = [mw @ v.co for v in comp]
    xs = [w.x for w in ws]; ys = [w.y for w in ws]; zz = [w.z - z0 for w in ws]
    centred = abs((min(xs) + max(xs)) / 2) < 0.03 * H and max(xs) - min(xs) < 0.05 * H
    long_down = max(zz) - min(zz) > 0.3 * H and max(zz) < 0.6 * H
    behind = max(ys) > 0.08 * H  # Blender +Y = the model's back (glTF +Z front)
    tuft = min(ys) > 0.15 * H  # the tail-tip fur spikes: wholly far behind the body (its back is ~0.09 H)
    if (centred and long_down and behind) or tuft:
        tail.append(comp)
        print("TAIL part verts=%d x[%.3f,%.3f] y[%.3f,%.3f] z[%.3f,%.3f] (H %.2f)" % (len(comp), min(xs), max(xs), min(ys), max(ys), min(zz), max(zz), H))
print("TAIL parts:", len(tail), "of", len(parts))
if WRITE and tail:
    bmesh.ops.delete(bm, geom=[v for comp in tail for v in comp], context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art/models/rhino_fighter.blend"))
    bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True); ob.select_set(True)
    glb = os.path.join(ROOT, "assets/characters/rhino/rhino.glb")
    bpy.ops.export_scene.gltf(filepath=glb, use_selection=True, export_skins=True, export_animations=True,
                              export_animation_mode="NLA_TRACKS", export_apply=False)
    print("WROTE", glb)
