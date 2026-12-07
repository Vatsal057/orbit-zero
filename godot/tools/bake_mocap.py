#!/usr/bin/env python3
"""Bake Bandai Namco Research BVH motion capture onto the ORBIT ZERO suit rig.

Stdlib only. Input is plain-text BVH data only (never executed). Output is
a JSON pose table that godot/tools/generate_animations.gd merges into the
saved AnimationLibrary, replacing the procedural glide/talk/react/wave
clips and adding reach_inspect. idle_float stays procedural: the Bandai
dataset has no idle clip.

Method (documented here because the BVH skeleton is unusual):
- Forward kinematics with rotation order Rz*Rx*Ry (channels are listed
  Zrotation, Xrotation, Yrotation). This order was verified against the
  data: it is the only one of the four orders that puts the head ~140 cm
  up, hands at the sides and feet near the floor at frame 0, and makes
  the walk clip travel along +Z.
- The BVH skeleton's local frames are bone-aligned (each joint's +X
  roughly points along its bone, and the right side is mirrored), so
  joint rotations are NOT copied directly onto rig pivots. Instead,
  per-frame GLOBAL joint orientations are computed, and each rig pivot
  gets the local rotation that reproduces the recorded global
  orientation, aligned so that BVH frame 0 equals the rig NEUTRAL pose
  (see generate_animations.gd). Left/right are never swapped: the
  alignment is computed per joint from its own frame-0 orientation.
- BVH world axes: Y up, character walks toward +Z, left side +X.
  The Godot rig faces -Z with left side -X. Global orientations are
  therefore conjugated by a 180-degree rotation about Y:
  G_godot = M * G_bvh * M^-1, M = rotation about Y by 180 degrees.
- Zero-G adaptation (applied after the orientation bake): root
  translation is stripped entirely (Hips position is fixed), leg motion
  is damped to 20% so legs trail instead of walking, and pelvis
  rotation is damped to 50%. Upper-body motion is kept as recorded.
- Looping clips (talk, glide) are blended over their last 25% back
  toward the first pose. One-shot clips (wave, react) are blended over
  their last 20% toward the neutral pose so the arm lowers / the flinch
  settles instead of snapping.

Joint mapping (BVH global orientation -> rig pivot):
  Hips -> Hips (rotation only; position fixed)
  Chest -> TorsoPivot (includes Spine, since Chest is global)
  Head -> HeadPivot (includes Neck, since Head is global)
  UpperArm_L/R -> ShoulderL/R, LowerArm_L/R -> ElbowL/R
  UpperLeg_L/R -> HipL/R, LowerLeg_L/R -> KneeL/R

Usage (from the repo root, after placing the named BVH files in
godot/tools/mocap_sources/):
  python3 godot/tools/bake_mocap.py
Writes godot/tools/mocap_sources/mocap_poses.json and prints
diagnostics. Then run tools/generate_animations.gd in Godot to rebuild
the saved library.
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC_DIR = os.path.join(HERE, "mocap_sources")
OUT_PATH = os.path.join(SRC_DIR, "mocap_poses.json")

# Rig NEUTRAL pose, degrees, copied from generate_animations.gd.
# Godot Basis.from_euler default order is YXZ: R = Ry * Rx * Rz.
NEUTRAL = {
    "Hips/TorsoPivot": (0, 0, 0),
    "Hips/HeadPivot": (0, 0, 0),
    "Hips/ShoulderL": (8, 0, -12),
    "Hips/ShoulderL/ElbowL": (-18, 0, 0),
    "Hips/ShoulderR": (8, 0, 12),
    "Hips/ShoulderR/ElbowR": (-18, 0, 0),
    "Hips/HipL": (0, 0, 0),
    "Hips/HipL/KneeL": (6, 0, 0),
    "Hips/HipR": (0, 0, 0),
    "Hips/HipR/KneeR": (6, 0, 0),
}

# (BVH joint, rig pivot path). Rig parent chain is implicit in the path.
MAPPING = [
    ("Hips", "Hips"),
    ("Chest", "Hips/TorsoPivot"),
    ("Head", "Hips/HeadPivot"),
    ("UpperArm_L", "Hips/ShoulderL"),
    ("LowerArm_L", "Hips/ShoulderL/ElbowL"),
    ("UpperArm_R", "Hips/ShoulderR"),
    ("LowerArm_R", "Hips/ShoulderR/ElbowR"),
    ("UpperLeg_L", "Hips/HipL"),
    ("LowerLeg_L", "Hips/HipL/KneeL"),
    ("UpperLeg_R", "Hips/HipR"),
    ("LowerLeg_R", "Hips/HipR/KneeR"),
]

CLIPS = [
    # (animation, bvh filename, loop_mode, source role)
    ("wave", "dataset-1_byebye_normal_001.bvh", "none", "byebye, normal style"),
    ("talk", "dataset-1_respond_normal_001.bvh", "linear", "respond, normal style"),
    ("reach_inspect", "dataset-1_guide_normal_001.bvh", "linear", "guide, normal style"),
    ("react", "dataset-1_walk-back_normal_001.bvh", "none", "walk-back, normal style"),
    ("glide", "dataset-1_walk_normal_001.bvh", "linear", "walk, normal style"),
]

# Damping factors applied to the baked local rotation, as a slerp
# toward the neutral local rotation (1.0 = recorded motion unchanged).
DAMP = {"Hips": 0.5}
LEG_PIVOTS = {"Hips/HipL", "Hips/HipL/KneeL", "Hips/HipR", "Hips/HipR/KneeR"}


# ---------- quaternion helpers: quaternions are (x, y, z, w) ----------
def q_mul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (
        aw * bx + ax * bw + ay * bz - az * by,
        aw * by - ax * bz + ay * bw + az * bx,
        aw * bz + ax * by - ay * bx + az * bw,
        aw * bw - ax * bx - ay * by - az * bz,
    )


def q_conj(q):
    return (-q[0], -q[1], -q[2], q[3])


def q_inv(q):
    return q_conj(q)  # unit quaternions only


def q_norm(q):
    n = math.sqrt(sum(c * c for c in q))
    return tuple(c / n for c in q)


def q_from_matrix(m):
    tr = m[0][0] + m[1][1] + m[2][2]
    if tr > 0:
        s = math.sqrt(tr + 1.0) * 2
        w = 0.25 * s
        x = (m[2][1] - m[1][2]) / s
        y = (m[0][2] - m[2][0]) / s
        z = (m[1][0] - m[0][1]) / s
    elif m[0][0] > m[1][1] and m[0][0] > m[2][2]:
        s = math.sqrt(1.0 + m[0][0] - m[1][1] - m[2][2]) * 2
        w = (m[2][1] - m[1][2]) / s
        x = 0.25 * s
        y = (m[0][1] + m[1][0]) / s
        z = (m[0][2] + m[2][0]) / s
    elif m[1][1] > m[2][2]:
        s = math.sqrt(1.0 + m[1][1] - m[0][0] - m[2][2]) * 2
        w = (m[0][2] - m[2][0]) / s
        x = (m[0][1] + m[1][0]) / s
        y = 0.25 * s
        z = (m[1][2] + m[2][1]) / s
    else:
        s = math.sqrt(1.0 + m[2][2] - m[0][0] - m[1][1]) * 2
        w = (m[1][0] - m[0][1]) / s
        x = (m[0][2] + m[2][0]) / s
        y = (m[1][2] + m[2][1]) / s
        z = 0.25 * s
    return q_norm((x, y, z, w))


def q_from_euler_yxz(deg):
    """Godot Basis.from_euler default order YXZ: R = Ry * Rx * Rz."""
    x, y, z = (math.radians(d) for d in deg)
    cx, sx = math.cos(x / 2), math.sin(x / 2)
    cy, sy = math.cos(y / 2), math.sin(y / 2)
    cz, sz = math.cos(z / 2), math.sin(z / 2)
    qy = (0.0, sy, 0.0, cy)
    qx = (sx, 0.0, 0.0, cx)
    qz = (0.0, 0.0, sz, cz)
    return q_norm(q_mul(q_mul(qy, qx), qz))


def q_slerp(a, b, t):
    dot = sum(x * y for x, y in zip(a, b))
    if dot < 0:
        b = tuple(-c for c in b)
        dot = -dot
    if dot > 0.9995:
        return q_norm(tuple(x + t * (y - x) for x, y in zip(a, b)))
    theta = math.acos(max(-1.0, min(1.0, dot)))
    s = math.sin(theta)
    return tuple(
        (math.sin((1 - t) * theta) * x + math.sin(t * theta) * y) / s
        for x, y in zip(a, b)
    )


def q_angle_deg(a, b):
    dot = abs(sum(x * y for x, y in zip(a, b)))
    return math.degrees(2 * math.acos(max(-1.0, min(1.0, dot))))


def mat_mul(A, B):
    return [[sum(A[i][k] * B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def mat_vec(A, v):
    return [sum(A[i][k] * v[k] for k in range(3)) for i in range(3)]


def rot(axis, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    if axis == "X":
        return [[1, 0, 0], [0, c, -s], [0, s, c]]
    if axis == "Y":
        return [[c, 0, s], [0, 1, 0], [-s, 0, c]]
    return [[c, -s, 0], [s, c, 0], [0, 0, 1]]


# ---------- BVH parsing (text only) ----------
def parse_bvh(path):
    with open(path, "r", encoding="utf-8", errors="strict") as f:
        text = f.read()
    if not text.lstrip().startswith("HIERARCHY"):
        raise ValueError("%s does not start with HIERARCHY" % path)
    lines = text.splitlines()
    joints = []
    stack = []
    i = 0
    while i < len(lines):
        t = lines[i].strip().split()
        if not t:
            i += 1
            continue
        if t[0] in ("ROOT", "JOINT"):
            name = t[1]
            off = None
            ch = None
            j = i + 1
            while j < len(lines):
                tt = lines[j].strip().split()
                if tt and tt[0] == "OFFSET":
                    off = [float(x) for x in tt[1:4]]
                if tt and tt[0] == "CHANNELS":
                    ch = tt[2:]
                if off is not None and ch is not None:
                    break
                j += 1
            joints.append({"name": name, "parent": stack[-1] if stack else -1,
                           "offset": off, "channels": ch})
            stack.append(len(joints) - 1)
            i = j + 1
            continue
        if t[0] == "End":
            stack.append(-999)
            i += 1
            continue
        if t[0] == "}":
            if stack:
                stack.pop()
            i += 1
            continue
        if t[0] == "MOTION":
            break
        i += 1
    mi = next(k for k, l in enumerate(lines) if l.strip() == "MOTION")
    frames = int(lines[mi + 1].split()[1])
    frame_time = float(lines[mi + 2].split()[2])
    floats = []
    for line in lines[mi + 3:]:
        for tok in line.split():
            floats.append(float(tok))
    nch = sum(len(j["channels"]) for j in joints)
    if len(floats) < frames * nch:
        raise ValueError("%s: only %d floats for %d frames x %d channels"
                         % (path, len(floats), frames, nch))
    data = [floats[k * nch:(k + 1) * nch] for k in range(frames)]
    return joints, frames, frame_time, data


def fk_globals(joints, vals):
    """Global orientation quaternions per joint, BVH space, conv Rz*Rx*Ry."""
    ptr = 0
    globals_ = []
    for j in joints:
        v = {}
        for c in j["channels"]:
            v[c] = vals[ptr]
            ptr += 1
        r = mat_mul(mat_mul(rot("Z", v["Zrotation"]), rot("X", v["Xrotation"])),
                    rot("Y", v["Yrotation"]))
        q = q_from_matrix(r)
        if j["parent"] < 0:
            globals_.append(q)
        else:
            globals_.append(q_mul(globals_[j["parent"]], q))
    return globals_


def neutral_globals():
    """Rig neutral global orientations, from the NEUTRAL table."""
    out = {}
    out["Hips"] = (0.0, 0.0, 0.0, 1.0)
    chain = {
        "Hips/TorsoPivot": ("Hips", "Hips/TorsoPivot"),
        "Hips/HeadPivot": ("Hips", "Hips/HeadPivot"),
        "Hips/ShoulderL": ("Hips", "Hips/ShoulderL"),
        "Hips/ShoulderR": ("Hips", "Hips/ShoulderR"),
        "Hips/HipL": ("Hips", "Hips/HipL"),
        "Hips/HipR": ("Hips", "Hips/HipR"),
    }
    for path, (parent, _) in chain.items():
        out[path] = q_mul(out[parent], q_from_euler_yxz(NEUTRAL[path]))
    out["Hips/ShoulderL/ElbowL"] = q_mul(out["Hips/ShoulderL"],
                                         q_from_euler_yxz(NEUTRAL["Hips/ShoulderL/ElbowL"]))
    out["Hips/ShoulderR/ElbowR"] = q_mul(out["Hips/ShoulderR"],
                                         q_from_euler_yxz(NEUTRAL["Hips/ShoulderR/ElbowR"]))
    out["Hips/HipL/KneeL"] = q_mul(out["Hips/HipL"],
                                   q_from_euler_yxz(NEUTRAL["Hips/HipL/KneeL"]))
    out["Hips/HipR/KneeR"] = q_mul(out["Hips/HipR"],
                                   q_from_euler_yxz(NEUTRAL["Hips/HipR/KneeR"]))
    return out


def parent_path(path):
    return path.rsplit("/", 1)[0] if "/" in path else None


def bake_clip(bvh_path):
    joints, frames, frame_time, data = parse_bvh(bvh_path)
    index = {j["name"]: k for k, j in enumerate(joints)}
    rest = fk_globals(joints, data[0])
    m180 = (0.0, 1.0, 0.0, 0.0)  # 180 degrees about Y
    neut = neutral_globals()
    # Alignment per mapped joint: A = (M*G0)^-1 * NeutralGlobal
    align = {}
    for bvh_name, rig_path in MAPPING:
        g0 = q_mul(m180, q_mul(rest[index[bvh_name]], q_conj(m180)))
        align[rig_path] = q_mul(q_inv(g0), neut[rig_path])
    # Per-frame rig globals, then locals.
    per_frame_locals = []  # list of {rig_path: quat}
    for fi in range(frames):
        g = fk_globals(joints, data[fi])
        desired = {}
        for bvh_name, rig_path in MAPPING:
            gm = q_mul(m180, q_mul(g[index[bvh_name]], q_conj(m180)))
            desired[rig_path] = q_mul(gm, align[rig_path])
        locals_ = {}
        for bvh_name, rig_path in MAPPING:
            pp = parent_path(rig_path)
            parent_global = desired[pp] if pp else (0.0, 0.0, 0.0, 1.0)
            locals_[rig_path] = q_mul(q_inv(parent_global), desired[rig_path])
        per_frame_locals.append(locals_)
    # Self-check before adaptation: rebuilding globals from locals must
    # reproduce the desired globals (frame 0 must equal NEUTRAL exactly).
    max_err = 0.0
    for fi in (0, frames // 2, frames - 1):
        rebuilt = {}
        for bvh_name, rig_path in MAPPING:
            pp = parent_path(rig_path)
            pg = rebuilt[pp] if pp else (0.0, 0.0, 0.0, 1.0)
            rebuilt[rig_path] = q_mul(pg, per_frame_locals[fi][rig_path])
        g = fk_globals(joints, data[fi])
        for bvh_name, rig_path in MAPPING:
            gm = q_mul(m180, q_mul(g[index[bvh_name]], q_conj(m180)))
            target = q_mul(gm, align[rig_path])
            max_err = max(max_err, q_angle_deg(rebuilt[rig_path], target))
    return {
        "frames": frames, "frame_time": frame_time,
        "locals": per_frame_locals, "max_rebuild_error_deg": max_err,
        "joints": [j["name"] for j in joints],
    }


def adapt(locals_list, loop_mode):
    """Zero-G adaptation + loop/end blending, in local quaternion space."""
    n = len(locals_list)
    out = []
    for fi, frame in enumerate(locals_list):
        adapted = {}
        for path, q in frame.items():
            neutral_local = q_from_euler_yxz(NEUTRAL[path]) if path in NEUTRAL else (0.0, 0.0, 0.0, 1.0)
            keep = DAMP.get(path, 0.2 if path in LEG_PIVOTS else 1.0)
            adapted[path] = q_slerp(neutral_local, q, keep) if keep < 1.0 else q
        out.append(adapted)
    # Blend toward first pose (loops) or neutral (one-shots) at the end.
    blend_span = max(2, n // 4) if loop_mode == "linear" else max(2, n // 5)
    for k in range(blend_span):
        fi = n - blend_span + k
        t = (k + 1) / float(blend_span)
        target = out[0] if loop_mode == "linear" else None
        for path in out[fi]:
            if loop_mode == "linear":
                out[fi][path] = q_slerp(out[fi][path], target[path], t)
            else:
                neutral_local = q_from_euler_yxz(NEUTRAL[path]) if path in NEUTRAL else (0.0, 0.0, 0.0, 1.0)
                out[fi][path] = q_slerp(out[fi][path], neutral_local, t)
    return out


def main():
    os.makedirs(SRC_DIR, exist_ok=True)
    # Wave source choice, measured: pick the bye/byebye clip whose
    # right upper arm swings furthest from its frame-0 direction.
    wave_choice = None
    wave_ranges = {}
    for cand in ("dataset-1_bye_normal_001.bvh", "dataset-1_byebye_normal_001.bvh"):
        p = os.path.join(SRC_DIR, cand)
        if not os.path.exists(p):
            continue
        joints, frames, ft, data = parse_bvh(p)
        idx = {j["name"]: k for k, j in enumerate(joints)}
        g0 = fk_globals(joints, data[0])[idx["UpperArm_R"]]
        swing = 0.0
        for fi in range(frames):
            swing = max(swing, q_angle_deg(g0, fk_globals(joints, data[fi])[idx["UpperArm_R"]]))
        wave_ranges[cand] = round(swing, 1)
    if wave_ranges:
        wave_choice = max(wave_ranges, key=wave_ranges.get)
        print("[MOCAP] wave candidates %s -> %s" % (wave_ranges, wave_choice))
        CLIPS[0] = ("wave", wave_choice, "none", wave_choice.replace("dataset-1_", "").replace("_001.bvh", "") + ", normal style")

    animations = {}
    for anim_name, filename, loop_mode, role in CLIPS:
        path = os.path.join(SRC_DIR, filename)
        if not os.path.exists(path):
            print("[MOCAP] MISSING %s, skipping %s" % (filename, anim_name))
            continue
        baked = bake_clip(path)
        adapted = adapt(baked["locals"], loop_mode)
        # Downsample to every 2nd frame (30 fps -> 15 fps keys).
        sampled = adapted[::2]
        if sampled[-1] is not adapted[-1]:
            sampled.append(adapted[-1])
        length = (len(adapted) - 1) * baked["frame_time"]
        tracks = {}
        for bvh_name, rig_path in MAPPING:
            keys = []
            prev = None
            for ki, frame in enumerate(sampled):
                t = min(ki * 2 * baked["frame_time"], length)
                q = frame[rig_path]
                if prev is not None and sum(a * b for a, b in zip(q, prev)) < 0:
                    q = tuple(-c for c in q)
                keys.append([round(t, 4), [round(c, 5) for c in q]])
                prev = q
            tracks[rig_path] = keys
        # Hips position: fixed, translation stripped.
        tracks["Hips:position"] = [[0.0, [0.0, 0.95, 0.0]],
                                   [round(length, 4), [0.0, 0.95, 0.0]]]
        # Range diagnostics: max swing of each pivot from its first key.
        ranges = {}
        for rig_path, keys in tracks.items():
            if rig_path.endswith(":position"):
                continue
            q0 = tuple(keys[0][1])
            ranges[rig_path] = round(max(q_angle_deg(q0, tuple(k[1])) for k in keys), 1)
        animations[anim_name] = {
            "length": round(length, 4),
            "loop_mode": loop_mode,
            "source_file": filename,
            "source_role": role,
            "tracks": tracks,
            "pivot_ranges_deg": ranges,
            "rebuild_error_deg": round(baked["max_rebuild_error_deg"], 4),
        }
        print("[MOCAP] %s <- %s frames=%d length=%.2fs rebuild_err=%.4fdeg ranges=%s"
              % (anim_name, filename, baked["frames"], length,
                 baked["max_rebuild_error_deg"], ranges))
    result = {
        "source": "Bandai Namco Research Motion Dataset 1 (CC BY-NC 4.0)",
        "animations": animations,
    }
    with open(OUT_PATH, "w", encoding="utf-8") as f:
        json.dump(result, f, indent=1)
    print("[MOCAP] wrote %s (%d animations)" % (OUT_PATH, len(animations)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
