"""Builds game/assets/base_body/base_body.bin from the MakeHuman base mesh (CC0 1.0).

Owner direction, 2026-12-24: the characters start from a free, no-strings human base model,
with our clothes and colours still made in code (CLAUDE.md hard rule 3, art bible section 3).
This tool is the only place the outside model is read. It:

1. loads the MakeHuman base mesh and shapes it into a young adult man (the macro targets);
2. poses it with MakeHuman's own rig and weights (linear blend skinning): the fingers curled
   into a fist for the fist meshes, the jaw dropped for the Zombai;
3. fits it to our AvatarSkeleton at rest (metres, +Z forward, +X the figure's left, feet at
   y = 0): the head by its landmarks (eyes, nose, mouth, chin, crown, ears) onto the sculpted
   head's, so the painted brows, lips and lids, the eyeballs, the hair and the hood still sit
   right; the hands by the wrist and the knuckles onto our wrists, palms toward the thighs;
4. keeps only the skin that shows (the head and the neck down into the collar, the hands and
   the forearms up into the bracers) and writes them, triangulated, as plain arrays.

Run:  tools/base_body/fetch_makehuman.sh /tmp/makehuman
      python3 tools/base_body/build_base_body.py /tmp/makehuman
The game never reads MakeHuman's files, only the .bin this writes (RealBody.base_mesh).
"""
import json
import os
import struct
import sys

import numpy as np
import pyfqmr  # build-time only (pip install pyfqmr): quadric mesh simplification

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "game", "assets", "base_body", "base_body.bin")

# the macro shape: a young adult man of average muscle and weight
MACRO = [("macrodetails/universal-male-young-averagemuscle-averageweight", 1.0),
         ("macrodetails/caucasian-male-young", 1.0)]
# Appearance "face" (Narrow, Square, Round, Strong brow) as MakeHuman head shapes
FACES = [[("head/head-oval", 0.7), ("head/head-scale-horiz-decr", 0.3)],
         [("head/head-square", 0.8)],
         [("head/head-round", 0.8), ("head/head-fat-incr", 0.3)],
         [("head/head-rectangular", 0.6), ("head/head-angle-in", 0.4)]]
# a Zombai's face: older, wasted, the jaw hanging open (radians)
ZOMBAI = [("head/head-age-incr", 0.8), ("head/head-fat-decr", 0.6)]
ZOMBAI_JAW = 0.16

# the sculpted head's landmarks (RealBody._head, EYE_C): where the MakeHuman head is fitted
OUR_EYE = np.array([0.032, 1.668, 0.0705])  # the left eyeball's centre
OUR_NOSE = np.array([0.0, 1.626, 0.117])  # the tip
OUR_MOUTH = np.array([0.0, 1.5927, 0.094])  # the middle of the lips' line
OUR_CHIN = np.array([0.0, 1.545, 0.078])
OUR_CROWN_Y = 1.783
OUR_BACK_Z = -0.115
OUR_EAR_X = 0.083
NECK_CUT = 1.42  # the skin kept goes down to here inside the collar
# our wrists and forearms at rest (AvatarSkeleton)
ELBOW = np.array([0.2629, 1.1113, 0.0])
WRIST = np.array([0.2872, 0.8424, 0.0])
ARM_CUT = 0.935  # the hands' skin goes up to here inside the bracer

HEAD_BONES = ("head", "jaw", "eye", "levator", "oculi", "orbicularis", "oris", "risorius",
              "temporalis", "tongue", "special")
HAND_BONES = ("wrist", "metacarpal", "finger")


def load(mh):
    vs, faces, group = [], [], None
    for line in open(os.path.join(mh, "data/3dobjs/base.obj")):
        if line.startswith("v "):
            vs.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("g "):
            group = line.split()[1]
        elif line.startswith("f ") and group == "body":
            faces.append([int(t.split("/")[0]) - 1 for t in line.split()[1:]])
    skel = json.load(open(os.path.join(mh, "data/rigs/default.mhskel")))
    weights = json.load(open(os.path.join(mh, "data/rigs/default_weights.mhw")))["weights"]
    return np.array(vs), np.array(faces), skel, weights


def morph(mh, v, targets):
    v = v.copy()
    for name, w in targets:
        for line in open(os.path.join(mh, "data/targets", name + ".target")):
            if line.startswith("#") or not line.strip():
                continue
            a = line.split()
            v[int(a[0])] += w * np.array([float(x) for x in a[1:4]])
    return v


def joints(v, skel):
    return {k: v[i].mean(0) for k, i in skel["joints"].items()}


def rot(axis, ang):
    axis = axis / np.linalg.norm(axis)
    k = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + np.sin(ang) * k + (1 - np.cos(ang)) * (k @ k)


def pose(v, skel, weights, turns):
    """Linear blend skinning: `turns` {bone: angle about its rotation plane's normal}."""
    j = joints(v, skel)
    bones = skel["bones"]
    mats = {}

    def world(b):
        if b in mats:
            return mats[b]
        par = bones[b]["parent"]
        m = world(par) if par else np.eye(4)
        if b in turns:
            pl = [j[x] for x in skel["planes"][bones[b]["rotation_plane"]]]
            n = np.cross(pl[1] - pl[0], pl[2] - pl[0])
            h = j[bones[b]["head"]]
            r = np.eye(4)
            r[:3, :3] = rot(n, turns[b])
            t1, t2 = np.eye(4), np.eye(4)
            t1[:3, 3] = h
            t2[:3, 3] = -h
            m = m @ t1 @ r @ t2
        mats[b] = m
        return m

    out = np.zeros_like(v)
    tot = np.zeros(len(v))
    hv = np.c_[v, np.ones(len(v))]
    for b, lst in weights.items():
        m = world(b)
        idx = np.array([i for i, _ in lst])
        w = np.array([x for _, x in lst])
        out[idx] += w[:, None] * (hv[idx] @ m.T)[:, :3]
        tot[idx] += w
    free = tot < 1e-6
    out[free] = v[free]
    out[~free] /= tot[~free][:, None]
    return out


def bone_weight(weights, n, prefixes):
    w = np.zeros(n)
    for b, lst in weights.items():
        if b.startswith(prefixes):
            for i, x in lst:
                w[i] += x
    return w


def to_metres(v, ground):
    return (v - np.array([0.0, ground, 0.0])) * 0.1


def fit_head(v, head_idx, j):
    """Per-axis scale and offset taking the MakeHuman head's landmarks onto ours."""
    h = v[head_idx]
    eye = (j["eye.L____head"] + j["eye.R____head"] * np.array([-1, 1, 1])) / 2
    mid = h[np.abs(h[:, 0]) < 0.004]
    nose = mid[np.argmax(mid[:, 2])]
    # the chin: the lowest point of the face's midline; the lips' line a third of the way
    # from the nose to it (the face's surface there, not the mouth's inside)
    chin_band = mid[(mid[:, 2] > nose[2] - 0.07) & (mid[:, 1] < nose[1] - 0.04)]
    chin = chin_band[np.argmin(chin_band[:, 1])]
    my = nose[1] - 0.4 * (nose[1] - chin[1])
    band = mid[np.abs(mid[:, 1] - my) < 0.004]
    mouth = np.array([0.0, my, band[:, 2].max()])
    crown = h[:, 1].max()
    back = h[(h[:, 1] > eye[1] - 0.01) & (h[:, 1] < eye[1] + 0.06)][:, 2].min()
    ear = np.abs(h[(h[:, 1] > eye[1] - 0.03) & (h[:, 1] < eye[1] + 0.02)][:, 0]).max()
    pairs = {0: [(eye[0], OUR_EYE[0]), (ear, OUR_EAR_X), (0.0, 0.0)],
             1: [(eye[1], OUR_EYE[1]), (nose[1], OUR_NOSE[1]), (mouth[1], OUR_MOUTH[1]),
                 (chin[1], OUR_CHIN[1]), (crown, OUR_CROWN_Y)],
             2: [(eye[2], OUR_EYE[2]), (nose[2], OUR_NOSE[2]), (mouth[2], OUR_MOUTH[2]),
                 (chin[2], OUR_CHIN[2]), (back, OUR_BACK_Z)]}
    scale, off = np.ones(3), np.zeros(3)
    for ax, pr in pairs.items():
        a = np.array(pr)
        if ax == 0:  # symmetric: a scale through x = 0
            scale[ax] = (a[:, 0] @ a[:, 1]) / (a[:, 0] @ a[:, 0])
            continue
        s, o = np.polyfit(a[:, 0], a[:, 1], 1)
        scale[ax], off[ax] = s, o
    print("head fit: scale", scale.round(3), "offset", off.round(3),
          "landmarks eye", eye.round(3), "nose", nose.round(3), "mouth", mouth.round(3), "chin", chin.round(3))
    return scale, off


def hand_frame(j, s):
    """An orthonormal frame at the wrist: forearm direction, index-to-little knuckle line."""
    elbow = j["lowerarm01.%s____head" % s]
    wrist = j["wrist.%s____head" % s]
    a = wrist - elbow
    a /= np.linalg.norm(a)
    k = j["finger5-1.%s____head" % s] - j["finger2-1.%s____head" % s]
    k -= a * (k @ a)
    k /= np.linalg.norm(k)
    return wrist, np.c_[a, k, np.cross(a, k)]


def build(mh):
    base, faces, skel, weights = load(mh)
    n = len(base)
    w_head = bone_weight(weights, n, HEAD_BONES)
    w_neck = bone_weight(weights, n, ("neck",))
    w_hand = bone_weight(weights, n, HAND_BONES)
    w_fore = bone_weight(weights, n, ("lowerarm",))
    used = np.unique(faces)
    body = morph(mh, base, MACRO)
    ground = body[used, 1].min()
    meshes = {}

    def head_mesh(targets, jaw):
        v = morph(mh, body, targets)
        if jaw:
            v = pose(v, skel, weights, {"jaw": jaw})
        vm = to_metres(v, ground)
        j = {k: to_metres(x, ground) for k, x in joints(v, skel).items()}
        head_idx = np.where(w_head > 0.5)[0]
        head_idx = head_idx[np.isin(head_idx, used)]
        scale, off = fit_head(vm, head_idx, j)
        # the fit fades out down the neck, so the base of the neck stays where the collar is
        t = np.clip((vm[:, 1] - NECK_CUT) / 0.12, 0.0, 1.0)
        t = t * t * (3 - 2 * t)
        fitted = vm * scale + off
        vm = vm + (fitted - vm) * np.maximum(t, np.clip(w_head, 0, 1))[:, None]
        keep = [f for f in faces if ((w_head[f] + w_neck[f]).max() > 0.05) and vm[f, 1].min() > NECK_CUT]
        return vm, keep

    def hand_mesh(turns):
        v = pose(body, skel, weights, turns) if turns else body
        vm = to_metres(v, ground)
        j = {k: to_metres(x, ground) for k, x in joints(v, skel).items()}
        out = vm.copy()
        for s, x in (("L", 1.0), ("R", -1.0)):
            src, frame = hand_frame({k: jj for k, jj in j.items()}, s)
            a = WRIST * np.array([x, 1, 1]) - ELBOW * np.array([x, 1, 1])
            a /= np.linalg.norm(a)
            k = np.array([0.0, 0.0, -1.0])  # index forward, little finger back: thumb forward
            k -= a * (k @ a)
            k /= np.linalg.norm(k)
            ours = np.c_[a, k, np.cross(a, k)]
            r = ours @ frame.T
            side = (vm[:, 0] * x) > 0.05
            out[side] = (vm[side] - src) @ r.T + WRIST * np.array([x, 1, 1])
        keep = [f for f in faces if (w_hand[f] + w_fore[f]).max() > 0.05
                and out[f, 1].max() < ARM_CUT and np.abs(out[f, 0]).min() > 0.15]
        return out, keep

    for i, targets in enumerate(FACES):
        meshes["head%d" % i] = head_mesh(targets, 0.0)
        meshes["zhead%d" % i] = head_mesh(targets + ZOMBAI, ZOMBAI_JAW)
    meshes["hands"] = hand_mesh(curl(RELAXED))
    meshes["fists"] = hand_mesh(curl(FIST))
    return meshes


# triangles each mesh is simplified to (RealBody.MAX_TRIS: about what the sculpted head and
# hands cost)
BUDGET = {"head": 6200, "hands": 2600}


def simplify(v, quads, target):
    """Triangulates the kept quads and simplifies them to about `target` triangles, the open
    edges (inside the collar and the bracers) kept where they are."""
    idx = np.unique(np.array(quads))
    remap = np.full(len(v), -1)
    remap[idx] = np.arange(len(idx))
    q = remap[np.array(quads)]
    tris = np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    s = pyfqmr.Simplify()
    s.setMesh(v[idx].astype(np.float64), tris.astype(np.int32))
    s.simplify_mesh(target_count=target, aggressiveness=5, preserve_border=True, verbose=0)
    vv, ff, _ = s.getMesh()
    return np.asarray(vv), np.asarray(ff)


# finger curls (radians at the knuckle, the middle and the end joint; then the thumb's three,
# from its root in the ball of the thumb)
# about each bone's rotation plane: a relaxed hanging hand, and a fist
RELAXED = [0.22, 0.32, 0.22, 0.0, 0.1, 0.12]
FIST = [1.35, 1.6, 1.0, 0.45, 0.6, 0.8]
CURL_SIGN = -1.0  # MakeHuman's rotation planes face the back of the hand


def curl(c):
    t = {}
    for s in ("L", "R"):
        for f in range(2, 6):
            for k in range(3):
                t["finger%d-%d.%s" % (f, k + 1, s)] = CURL_SIGN * c[k]
        for k in range(3):
            t["finger1-%d.%s" % (k + 1, s)] = CURL_SIGN * c[3 + k]
    return t


def write(meshes, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as fh:
        fh.write(b"ZBB1")
        fh.write(struct.pack("<I", len(meshes)))
        for name, (v, quads) in meshes.items():
            vv, ff = simplify(v, quads, BUDGET["head" if "head" in name else "hands"])
            nb = name.encode()
            fh.write(struct.pack("<I", len(nb)) + nb)
            fh.write(struct.pack("<II", len(vv), ff.size))
            fh.write(np.asarray(vv, dtype="<f4").tobytes())
            fh.write(np.asarray(ff, dtype="<u4").ravel().tobytes())
            print("%-7s %5d vertices %5d triangles" % (name, len(vv), len(ff)))


if __name__ == "__main__":
    mh = sys.argv[1] if len(sys.argv) > 1 else "/tmp/makehuman"
    write(build(os.path.join(mh, "makehuman") if os.path.isdir(os.path.join(mh, "makehuman")) else mh), OUT)
