"""H2: Sheru's fighter build. One muscle pass over every skinned piece (body, hands, all outfits, accessories), so they
always fit each other. Called last by make_wardrobe.py and sheru_head.py: change the numbers here, rerun both.
Also moves the arm and leg chains outward on the rig itself: real broad shoulders and a fighter's stance in every clip."""
import bpy
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree

SH, HIP = 0.078, 0.0         # metres each shoulder / hip joint moves outward
HAND = 1.12                    # paws
REACH = 0.88                   # arm length
#        height  width  depth
TORSO = [(0.70, 1.0, 1.0), (1.60, 1.0, 1.0)]    # the build itself is in sheru_suit.py now; tables kept for tuning
#        |x|    thickness (deltoid, biceps, elbow, forearm, wrist)
ARM = [(0.18, 1.0), (0.82, 1.0)]
#        height thickness (ankle, calf, knee, thigh)
LEG = [(0.10, 1.0), (0.98, 1.0)]


def _lut(tab, x, c=1):
    t = np.array(tab)
    return np.interp(x, t[:, 0], t[:, c])


def apply(rig, objs):
    J = {b.name.split(":")[-1]: np.array(rig.matrix_world @ b.head_local) for b in rig.data.bones}
    for ob in objs:
        mw = ob.matrix_world.copy()
        inv = mw.inverted()
        P = np.array([mw @ v.co for v in ob.data.vertices])
        out, tot = np.zeros_like(P), np.zeros(len(P))
        kind = [g.name.split(":")[-1] for g in ob.vertex_groups]
        W = np.zeros((len(P), len(kind)))
        for v in ob.data.vertices:
            for g in v.groups:
                W[v.index, g.group] = g.weight
        ref = bpy.data.objects.get("Suit_Ref")
        if ob.name == "Sheru_Hair" and ref:   # the back of the mane lies on the coat: same weights as the cloth under it
            kd = KDTree(len(ref.data.vertices))
            for v in ref.data.vertices:
                kd.insert(ref.matrix_world @ v.co, v.index)
            kd.balance()
            names = [g.name.split(":")[-1] for g in ref.vertex_groups]
            hips_ = kind.index("Hips") if "Hips" in kind else -1
            for i in np.where((P[:, 1] > 0.03) & (P[:, 2] < 1.68))[0]:
                if hips_ >= 0 and W[i, hips_] > 0.9:   # tail tuft
                    continue
                t = min(1.0, (1.68 - P[i, 2]) / 0.14)
                n_ = np.zeros(len(kind))
                for g in ref.data.vertices[kd.find(Vector(P[i]))[1]].groups:
                    if names[g.group] in kind:
                        n_[kind.index(names[g.group])] += g.weight
                if n_.sum() > 0.5:
                    W[i] = W[i] * (1 - t) + n_ / n_.sum() * t
                    for q, g in enumerate(ob.vertex_groups):
                        if W[i, q] > 0.005:
                            g.add([int(i)], float(W[i, q]), "REPLACE")
                        else:
                            g.remove([int(i)])
        for i, n in enumerate(kind):
            w = W[:, i:i + 1]
            if not w.any():
                continue
            s = 1.0 if n.startswith("Left") else -1.0
            Q = P.copy()
            if n.endswith("Hand"):
                h = J[n]
                a = J[n.replace("Hand", "Arm")]
                Q = h + (P - h) * HAND + (s * SH + (h[0] - a[0]) * (REACH - 1), 0, 0)
            elif n.endswith("Arm"):
                a, b = J[n.replace("ForeArm", "Arm")], J[n[:len(n) - len("ForeArm" if "Fore" in n else "Arm")] + "Hand"]
                t = np.clip((P[:, 0] - a[0]) / (b[0] - a[0]), 0, 1)[:, None]
                ax = a + (b - a) * t
                k = _lut(ARM, np.abs(P[:, 0]))
                Q[:, 1:] = ax[:, 1:] + (P[:, 1:] - ax[:, 1:]) * k[:, None]
                Q[:, 0] += s * SH + np.where(s * (P[:, 0] - a[0]) > 0, (P[:, 0] - a[0]) * (REACH - 1), 0)
            elif n.endswith(("UpLeg", "Leg", "Foot", "ToeBase")):
                c = J[("Left" if s > 0 else "Right") + "Leg"]
                k = _lut(LEG, P[:, 2])
                Q[:, 0] = c[0] + (P[:, 0] - c[0]) * k + s * HIP
                Q[:, 1] = c[1] + (P[:, 1] - c[1]) * np.where(P[:, 2] < 0.115, 0.92, k)
            elif n.startswith(("Hips", "Spine", "Hem")) or n.endswith("Shoulder"):
                Q[:, 0] = P[:, 0] * _lut(TORSO, P[:, 2], 1)
                Q[:, 1] = P[:, 1] * np.where(P[:, 1] < 0.12, _lut(TORSO, P[:, 2], 2), 1.0 + (_lut(TORSO, P[:, 2], 2) - 1.0) * 0.12 / np.maximum(P[:, 1], 0.12))
                if n.endswith("Shoulder"):
                    Q[:, 0] += s * SH * 0.6
                    Q[:, 2] += 0.012
            out += Q * w
            tot += w[:, 0]
        ok = tot > 1e-4
        P[ok] = out[ok] / tot[ok, None]
        for v, p in zip(ob.data.vertices, P):
            v.co = inv @ Vector(p)
        ob.data.update()

    # coats hang clear of whatever is worn under them: at each height and direction, outside the widest trousers
    legs = [(o.name, np.array([o.matrix_world @ v.co for v in o.data.vertices])) for o in objs if o.name in ("Bot_trousers", "Bot_churidar", "Bot_dhoti")]
    if legs:
        L = np.concatenate([p[(p[:, 2] > 0.5) & ((n != "Bot_dhoti") | ((p[:, 2] > 0.74) & (np.abs(p[:, 0]) > 0.1)))] for n, p in legs])   # not the dhoti's front flap
        la, lr = np.arctan2(L[:, 1], L[:, 0]), np.hypot(L[:, 0], L[:, 1])
        for ob in objs:
            if ob.name not in ("Top_sherwani", "Top_kurta", "Top_bandhgala", "Top_jacket"):
                continue
            mw = ob.matrix_world
            inv = mw.inverted()
            for v in ob.data.vertices:
                p = mw @ v.co
                if not (0.5 < p.z < 1.0 and abs(p.x) < 0.4):
                    continue
                a, r = np.arctan2(p.y, p.x), np.hypot(p.x, p.y)
                near = (np.abs(L[:, 2] - p.z) < 0.035) & (np.abs((la - a + np.pi) % (2 * np.pi) - np.pi) < 0.22)
                if near.any():
                    want = lr[near].max() + 0.016
                    if r > 0.05:
                        want = max(r, want + 0.025 * np.exp(min(0.0, r - want) / 0.025))   # layers keep their order
                        v.co = inv @ Vector((p.x * want / r, p.y * want / r, p.z))

    bpy.ops.object.select_all(action="DESELECT")
    rig.hide_set(False)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    m3 = rig.matrix_world.to_3x3().inverted()
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    for b in eb:
        if b.name.split(":")[-1] in ("LeftArm", "RightArm", "LeftUpLeg", "RightUpLeg"):
            b.use_connect = False
    moved = {}
    for b in eb:
        names = [b.name.split(":")[-1]] + [q.name.split(":")[-1] for q in b.parent_recursive]
        for n, d in (("LeftArm", SH), ("RightArm", -SH), ("LeftUpLeg", HIP), ("RightUpLeg", -HIP)):
            if n in names:
                moved[b.name] = m3 @ Vector((d, 0, 0))
    for n, side in (("Left", 1), ("Right", -1)):   # shorter arms: elbow and wrist (with the fingers) move in
        a = J[n + "Arm"][0]
        for b in eb:
            chain = [b.name.split(":")[-1]] + [q.name.split(":")[-1] for q in b.parent_recursive]
            j = n + "Hand" if n + "Hand" in chain else (n + "ForeArm" if n + "ForeArm" in chain else "")
            if j:
                moved[b.name] = m3 @ Vector((side * SH + (J[j][0] - a) * (REACH - 1), 0, 0))
    pos = {b.name: (b.head.copy(), b.tail.copy()) for b in eb}   # connected children share points: set from the originals
    kids = {n: next((c.name for c in eb[n].children if c.name in moved and (c.head - pos[n][1]).length < 1e-4), n) for n in moved}
    for n, d in moved.items():
        kid = kids[n]
        eb[n].head, eb[n].tail = pos[n][0] + d, pos[n][1] + moved[kid]
    bpy.ops.object.mode_set(mode="OBJECT")
    print("[muscle]", len(objs), "meshes,", len(moved), "bones moved")
