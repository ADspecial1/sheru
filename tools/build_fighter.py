# Fighter GLB = baked game mesh (art/models/<kind>_game.blend) on the Mixamo skeleton + Mixamo clips.
# Mixamo rigs only the body (it rejects loose parts like chains/mane), so we keep our own mesh and
# remap its vertex groups (from our simple rig) onto mixamorig bones. Background only:
#   /Applications/Blender.app/Contents/MacOS/Blender -b art/models/<kind>_game.blend -P tools/build_fighter.py -- <kind> [skeleton_kind]
# Inputs: art/mixamo/<skeleton_kind>_rigged_idle.fbx (With Skin) + art/mixamo/clips/<clip>.fbx (Without Skin).
# Characters on the shared base body reuse Sheru's Mixamo skeleton: pass skeleton_kind=sheru (no new upload).
# Output: assets/characters/<kind>/<kind>.glb, art/models/<kind>_fighter.blend
import bpy, os, sys, glob

args = sys.argv[sys.argv.index("--") + 1:]
kind = args[0]; skel_kind = args[1] if len(args) > 1 else kind
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MIX = os.path.join(ROOT, "art/mixamo")
IN_PLACE = {"walk_fwd", "walk_back", "dodge", "walk", "run"}  # game moves the fighter; strip hips travel
P = "mixamorig:"
REMAP = {"hips": "Hips", "neck": "Neck", "head": "Head"}
for s, S in (("L", "Left"), ("R", "Right")):
    REMAP.update({f"shoulder.{s}": f"{S}Shoulder", f"upperarm.{s}": f"{S}Arm", f"forearm.{s}": f"{S}ForeArm",
                  f"hand.{s}": f"{S}Hand", f"thigh.{s}": f"{S}UpLeg", f"shin.{s}": f"{S}Leg", f"foot.{s}": f"{S}Foot"})

old_rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
game = next(o for o in bpy.data.objects if o.type == "MESH")
old_rig.data.pose_position = "REST"; bpy.context.view_layer.update()

def fbx(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    return [o for o in bpy.data.objects if o not in before]

# 1. Mixamo skeleton (+ its idle clip); drop Mixamo's body copy, we keep our baked mesh
new = fbx(os.path.join(MIX, f"{skel_kind}_rigged_idle.fbx"))
arm = next(o for o in new if o.type == "ARMATURE"); arm.name = arm.data.name = f"{kind}_rig"
for o in new:
    if o.type == "MESH": bpy.data.objects.remove(o)
arm.animation_data.action.name = "idle"
arm.data.pose_position = "REST"; bpy.context.view_layer.update()

# 2. remap vertex groups; our single spine group is split across Spine/Spine1/Spine2 by height
mw = game.matrix_world.copy(); game.parent = None; game.matrix_world = mw
for m in list(game.modifiers): game.modifiers.remove(m)
for vg in game.vertex_groups:
    if vg.name in REMAP: vg.name = P + REMAP[vg.name]
spine = game.vertex_groups.get("spine")
if spine:
    names = [P + n for n in ("Spine", "Spine1", "Spine2")]
    zs = [(arm.matrix_world @ arm.data.bones[n].head_local).z for n in names]
    groups = [game.vertex_groups.get(n) or game.vertex_groups.new(name=n) for n in names]
    for v in game.data.vertices:
        w = next((g.weight for g in v.groups if g.group == spine.index), 0.0)
        if w == 0.0: continue
        z = (game.matrix_world @ v.co).z
        # piecewise-linear split between the three spine joints
        if z <= zs[0]: ws = (1, 0, 0)
        elif z >= zs[2]: ws = (0, 0, 1)
        elif z < zs[1]: t = (z - zs[0]) / (zs[1] - zs[0]); ws = (1 - t, t, 0)
        else: t = (z - zs[1]) / (zs[2] - zs[1]); ws = (0, 1 - t, t)
        for g, k in zip(groups, ws):
            if k > 0: g.add([v.index], w * k, "ADD")
    game.vertex_groups.remove(spine)
# auto-weights skip small loose islands (pocket square, pin, buttons): they stayed in the air on knockdowns.
# Give every unweighted vertex the weights of its nearest weighted vertex.
from mathutils.kdtree import KDTree
vs = game.data.vertices
weighted = [v for v in vs if any(g.weight > 0 for g in v.groups)]
kd = KDTree(len(weighted))
for i, v in enumerate(weighted): kd.insert(v.co, i)
kd.balance()
loose = [v for v in vs if not any(g.weight > 0 for g in v.groups)]
for v in loose:
    src = weighted[kd.find(v.co)[1]]
    for g in src.groups:
        if g.weight > 0: game.vertex_groups[g.group].add([v.index], g.weight, "REPLACE")
print("UNWEIGHTED fixed", len(loose))
unknown = [vg.name for vg in game.vertex_groups if vg.name not in arm.data.bones]
assert not unknown, f"unmapped vertex groups: {unknown}"
game.parent = arm; game.matrix_parent_inverse = arm.matrix_world.inverted()
game.modifiers.new("Armature", "ARMATURE").object = arm
bpy.data.objects.remove(old_rig)
for a in [a for a in bpy.data.actions if a.name == "stance"]: bpy.data.actions.remove(a)

# 3. clips: import, steal the action, delete the imported skeleton; park every clip on an NLA track
def park(action):
    tr = arm.animation_data.nla_tracks.new(); tr.name = action.name
    tr.strips.new(action.name, int(action.frame_range[0]), action); tr.mute = True
park(arm.animation_data.action)
for path in sorted(glob.glob(os.path.join(MIX, "clips", "*.fbx"))):
    name = os.path.splitext(os.path.basename(path))[0]
    objs = fbx(path)
    src = next(o for o in objs if o.type == "ARMATURE")
    act = src.animation_data.action; act.name = name
    if name in IN_PLACE:  # hips location: index 1 is up (Mixamo armature space is Y-up)
        for fc in act.fcurves if hasattr(act, "fcurves") else [c for l in act.layers for s in l.strips for b in s.channelbags for c in b.fcurves]:
            if fc.data_path == f'pose.bones["{P}Hips"].location' and fc.array_index in (0, 2):
                v0 = fc.keyframe_points[0].co[1]
                for k in fc.keyframe_points: k.co[1] = v0; k.handle_left[1] = v0; k.handle_right[1] = v0
    act.use_fake_user = True
    for o in objs: bpy.data.objects.remove(o)
    park(act)
    print("CLIP", name, act.frame_range[:])
arm.animation_data.action = None
arm.data.pose_position = "POSE"

# 4. save + export
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, f"art/models/{kind}_fighter.blend"))
bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True); game.select_set(True)
glb = os.path.join(ROOT, f"assets/characters/{kind}/{kind}.glb")
bpy.ops.export_scene.gltf(filepath=glb, use_selection=True, export_skins=True, export_animations=True,
                          export_animation_mode="NLA_TRACKS", export_apply=False)
print("WROTE", glb, "bones", len(arm.data.bones))
