"""Extra attacks from Mixamo, one file for every fighter (Beast adds it to each AnimationPlayer).
blender -b --factory-startup -P tools/make_moves.py   art/mixamo/clips/moves/*.fbx (Without Skin) -> assets/characters/moves.glb
Finds when each blow lands, trims around it and writes Fighter.ATTACK_AT."""
import bpy, glob, os, re
from mathutils import Vector
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); P = "mixamorig:"
bpy.ops.wm.read_factory_settings(use_empty=True)
def fbx(p):
    had = set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=p); return [o for o in bpy.data.objects if o not in had]
new = fbx(f"{ROOT}/art/mixamo/sheru_rigged_idle.fbx"); arm = next(o for o in new if o.type == "ARMATURE"); arm.name = "moves_rig"
for o in new:
    if o is not arm: bpy.data.objects.remove(o)
arm.animation_data.action = None
BONES = [b.name for b in arm.data.bones]            # parents first
TB = {n: arm.data.bones[n].matrix_local.to_quaternion() for n in BONES}
PAR = {n: arm.data.bones[n].parent.name if arm.data.bones[n].parent else None for n in BONES}
LIMB = {"m_body": ("Hand",), "m_hook": ("Hand",), "air_punch": ("Hand",), "m_elbow": ("ForeArm",), "m_knee": ("Leg",)}    # what hits; the rest: feet
BEFORE, AFTER = 14, 26      # frames kept around the blow
for pb in arm.pose.bones: pb.rotation_mode = "QUATERNION"
at = {}
for path in sorted(glob.glob(f"{ROOT}/art/mixamo/clips/moves/*.fbx")):
    name = os.path.splitext(os.path.basename(path))[0]; objs = fbx(path)
    src = next(o for o in objs if o.type == "ARMATURE"); f0, f1 = (int(x) for x in src.animation_data.action.frame_range)
    SB = {n: src.data.bones[n].matrix_local.to_quaternion() for n in BONES}
    ratio = arm.data.bones[P + "Hips"].head_local.y / src.data.bones[P + "Hips"].head_local.y
    frames, best = [], (-9, 0, "")
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f); pose = src.pose.bones
        # the turn away from rest, bone by bone in armature space, put on our own rest pose
        G = {n: (pose[n].matrix.to_quaternion() @ SB[n].inverted()) @ TB[n] for n in BONES}
        hips = pose[P + "Hips"].head.copy(); frames.append((G, hips.y * ratio))
        for b in LIMB.get(name, ("Foot",)):
            for s in ("Left", "Right"):
                r = (pose[P + s + b].head - hips).z      # armature space: +Z forward
                if r > best[0]: best = (r, f - f0, s + b)
    a, b = max(0, best[1] - BEFORE), min(len(frames) - 1, best[1] + (8 if name == "air_punch" else AFTER))   # its source goes on into a crouch
    act = bpy.data.actions.new(name); act.use_fake_user = True; arm.animation_data.action = act
    air = name.startswith("air_"); last = {}
    for i, (G, h) in enumerate(frames[a:b + 1]):
        for n in BONES:
            p = PAR[n]
            rest = TB[p].inverted() @ TB[n] if p else TB[n]
            q = rest.inverted() @ (G[p].inverted() @ G[n] if p else G[n])
            if n in last and last[n].dot(q) < 0: q.negate()
            last[n] = q; pb = arm.pose.bones[n]; pb.rotation_quaternion = q; pb.keyframe_insert("rotation_quaternion", frame=i + 1)
        pb = arm.pose.bones[P + "Hips"]        # the game moves the fighter: height only, and none in the air (the jump gives it)
        pb.location = TB[P + "Hips"].inverted() @ Vector((0, 0 if air else h - arm.data.bones[P + "Hips"].head_local.y, 0)); pb.keyframe_insert("location", frame=i + 1)
    for o in objs: bpy.data.objects.remove(o)
    arm.animation_data.action = None
    tr = arm.animation_data.nla_tracks.new(); tr.name = name; tr.strips.new(name, 1, act); tr.mute = True
    at[name] = round((best[1] - a) / (b - a), 2)
    print(f"[moves] {name}: source {f1 - f0} frames, blow at {best[1]} with {best[2]}, reach {best[0]:.0f} cm, kept {b - a}")
gd = f"{ROOT}/scripts/fighter.gd"; t = open(gd).read()
t = re.sub(r"const ATTACK_AT := \{[^}]*\}", "const ATTACK_AT := {" + ", ".join(f'"{k}": {v}' for k, v in at.items()) + "}", t); open(gd, "w").write(t)
bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{ROOT}/assets/characters/moves.glb", use_selection=True, export_animations=True, export_animation_mode="NLA_TRACKS")
print("[moves] WROTE")
