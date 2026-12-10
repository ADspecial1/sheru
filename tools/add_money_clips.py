# Add custom "paisa" (money-throw swagger) and "tied" (bound struggle loop) clips
# to an existing art/models/<kind>_fighter.blend and re-export assets/characters/<kind>/<kind>.glb.
# Run: /Applications/Blender.app/Contents/MacOS/Blender -b art/models/<kind>_fighter.blend -P tools/add_money_clips.py -- <kind>
import bpy, os, sys, math
from mathutils import Euler, Quaternion

args = sys.argv[sys.argv.index("--") + 1:]
kind = args[0]
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
P = "mixamorig:"

arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
game = next(o for o in bpy.data.objects if o.type == "MESH")
arm.data.pose_position = "POSE"
bpy.context.view_layer.objects.active = arm


def capture_pose(action_name, frame=1):
    arm.animation_data.action = bpy.data.actions[action_name]
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()
    snap = {}
    for pb in arm.pose.bones:
        snap[pb.name] = (pb.location.copy(), pb.rotation_quaternion.copy())
    return snap


def apply_snap(snap, deltas=None):
    deltas = deltas or {}
    for bname, (loc, q) in snap.items():
        pb = arm.pose.bones[bname]
        pb.rotation_mode = "QUATERNION"
        pb.location = loc.copy()
        dq = Quaternion()
        short = bname.replace(P, "")
        if short in deltas:
            ex, ey, ez = deltas[short]
            dq = Euler((math.radians(ex), math.radians(ey), math.radians(ez)), "XYZ").to_quaternion()
        pb.rotation_quaternion = q @ dq
    if "Hips_loc" in deltas:
        dx, dy, dz = deltas["Hips_loc"]
        arm.pose.bones[P + "Hips"].location += bpy.app.driver_namespace.get("_v", arm.pose.bones[P + "Hips"].location) * 0
        arm.pose.bones[P + "Hips"].location.x += dx
        arm.pose.bones[P + "Hips"].location.y += dy
        arm.pose.bones[P + "Hips"].location.z += dz


def key_all(frame, bones=None):
    for pb in arm.pose.bones:
        if bones and pb.name.replace(P, "") not in bones:
            continue
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        if pb.name == P + "Hips":
            pb.keyframe_insert("location", frame=frame)


def make_action(name, frame_end):
    if name in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions[name])
    for tr in list(arm.animation_data.nla_tracks):
        if tr.name == name:
            arm.animation_data.nla_tracks.remove(tr)
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm.animation_data.action = act
    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = frame_end
    return act


def park(act):
    tr = arm.animation_data.nla_tracks.new()
    tr.name = act.name
    tr.strips.new(act.name, int(act.frame_range[0]), act)
    tr.mute = True


idle_pose = capture_pose("idle", 1)
stand_pose = capture_pose("stand", 1)

# 1. PAISA: fighting stance -> crouch/grab cash -> explosive double-arm skyward cash throw -> swagger hold -> idle
act_paisa = make_action("paisa", 50)
apply_snap(idle_pose)
key_all(1)

# Wind-up: crouch slightly, torso leans forward/back, hands pull down near jacket pockets
apply_snap(idle_pose, {
    "Hips_loc": (0.0, -5.0, 0.0),
    "Spine": (10, 0, 0),
    "Spine1": (8, 0, 0),
    "Head": (-10, 0, 0),
    "LeftArm": (20, 15, 10),
    "LeftForeArm": (0, 0, 20),
    "RightArm": (20, -15, -10),
    "RightForeArm": (0, 0, -20),
})
key_all(10)

# Release / Throw: chest proud, head tilted back in swagger, both arms flung wide open & upward!
apply_snap(idle_pose, {
    "Hips_loc": (0.0, 2.5, 0.0),
    "Spine": (-8, 12, 0),
    "Spine1": (-10, 8, 0),
    "Spine2": (-10, 6, 0),
    "Head": (-16, -18, 0),
    "LeftShoulder": (-15, 0, 10),
    "LeftArm": (-75, -25, 35),
    "LeftForeArm": (-10, 0, -45),
    "RightShoulder": (-15, 0, -10),
    "RightArm": (-75, 25, -40),
    "RightForeArm": (-10, 0, 50),
})
key_all(21)

# Swagger hold: arms open high-wide while notes rain down
apply_snap(idle_pose, {
    "Hips_loc": (0.0, 1.5, 0.0),
    "Spine": (-6, 8, 0),
    "Spine1": (-8, 5, 0),
    "Spine2": (-6, 4, 0),
    "Head": (-12, -14, 0),
    "LeftShoulder": (-10, 0, 8),
    "LeftArm": (-58, -22, 28),
    "LeftForeArm": (-5, 0, -35),
    "RightShoulder": (-10, 0, -8),
    "RightArm": (-58, 22, -32),
    "RightForeArm": (-5, 0, 40),
})
key_all(34)

apply_snap(idle_pose)
key_all(50)
park(act_paisa)

# 2. TIED: grounded stand, arms pinned tightly to ribs/front, struggling torso & head loop
act_tied = make_action("tied", 37)
tied_base = {
    "Hips_loc": (0.0, -3.0, 0.0),
    "LeftUpLeg": (-8, 0, 4),
    "LeftLeg": (14, 0, 0),
    "LeftFoot": (-6, 0, 0),
    "RightUpLeg": (-8, 0, -4),
    "RightLeg": (14, 0, 0),
    "RightFoot": (-6, 0, 0),
    "LeftShoulder": (6, 0, -8),
    "LeftArm": (10, 16, -24),
    "LeftForeArm": (0, 0, 62),
    "RightShoulder": (6, 0, 8),
    "RightArm": (10, -16, 24),
    "RightForeArm": (0, 0, -62),
}

def set_tied_frame(frame, twist, lean, head_y, head_x):
    d = dict(tied_base)
    d["Spine"] = (lean, twist * 0.4, twist * 0.25)
    d["Spine1"] = (lean * 0.8, twist * 0.5, twist * 0.3)
    d["Spine2"] = (lean * 0.5, twist * 0.5, twist * 0.2)
    d["Head"] = (head_x, head_y, -twist * 0.3)
    apply_snap(stand_pose, d)
    key_all(frame)

set_tied_frame(1,  -8,  6, -12,  8)
set_tied_frame(10,  8, -4,  10, -4)
set_tied_frame(19, -6,  8, -14, 12)
set_tied_frame(28, 10,  2,  14,  2)
set_tied_frame(37, -8,  6, -12,  8)
park(act_tied)

arm.animation_data.action = None
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, f"art/models/{kind}_fighter.blend"))
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True)
game.select_set(True)
glb = os.path.join(ROOT, f"assets/characters/{kind}/{kind}.glb")
bpy.ops.export_scene.gltf(filepath=glb, use_selection=True, export_skins=True, export_animations=True,
                          export_animation_mode="NLA_TRACKS", export_apply=False)
print("UPDATED", kind, "->", glb)
