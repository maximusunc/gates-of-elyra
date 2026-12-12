"""Animals from artist-made 3D models: a rigged, animated glTF model is posed, seen from
our five facings and reduced to the same fine pixel art animal_rig.py makes.

Why: a puppet of spheres got the anatomy wrong (the owner: "the legs look all wonky"). A
real model has real legs, and its walk was animated by somebody who knew how a fox moves.
What we add: the acts the model has no animation for (sit, sniff, stretch, lie) are bone
rotations laid over a moment of one it does have; the model is made a little wider and
bigger-headed than life so it reads at 30 pixels; eyes are set on the head bone; and the
coat's three shades are read from the model's own texture, so our coats still recolour it.

numpy + Pillow only: a small .glb reader, skinning, and a z-buffered triangle fill.
"""
import io
import json
import math
import struct

import numpy as np
from PIL import Image

import animal_rig as R

_CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
_NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def quat_mat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def quat_mul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return np.array([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
                     aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz])


def quat_axis(axis, deg):
    h = math.radians(deg) / 2
    q = [0.0, 0.0, 0.0, math.cos(h)]
    q["xyz".index(axis)] = math.sin(h)
    return np.array(q)


def _trs(t, r, s):
    m = np.eye(4)
    m[:3, :3] = quat_mat(r) * np.asarray(s)[None, :]
    m[:3, 3] = t
    return m


class Model:
    """One skinned mesh out of a .glb, with its skeleton and animations."""

    def __init__(self, path):
        raw = open(path, "rb").read()
        assert raw[:4] == b"glTF", path
        n = struct.unpack("<I", raw[12:16])[0]
        self.j = json.loads(raw[20:20 + n])
        self.bin = raw[20 + n + 8:]
        j = self.j
        self.nodes = j["nodes"]
        self.names = {nd.get("name", str(i)): i for i, nd in enumerate(self.nodes)}
        self.parent = {}
        for i, nd in enumerate(self.nodes):
            for c in nd.get("children", []):
                self.parent[c] = i
        for i, nd in enumerate(self.nodes):
            if "mesh" in nd and "skin" in nd:
                p = j["meshes"][nd["mesh"]]["primitives"][0]
                a = p["attributes"]
                self.pos = self.acc(a["POSITION"]).astype(float)
                self.idx = self.acc(p["indices"]).astype(int).reshape(-1, 3) if "indices" in p else np.arange(len(self.pos)).reshape(-1, 3)
                self.uv = self.acc(a["TEXCOORD_0"]).astype(float)
                self.vj = self.acc(a["JOINTS_0"]).astype(int)
                self.vw = self.acc(a["WEIGHTS_0"]).astype(float)
                sk = j["skins"][nd["skin"]]
                self.joints = sk["joints"]
                self.ibm = self.acc(sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)
                t = j["materials"][p["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
                bv = j["bufferViews"][j["images"][j["textures"][t]["source"]]["bufferView"]]
                off = bv.get("byteOffset", 0)
                self.tex = np.asarray(Image.open(io.BytesIO(self.bin[off:off + bv["byteLength"]])).convert("RGB")).astype(float)
                break
        self.anims = {a.get("name", str(i)): a for i, a in enumerate(j.get("animations", []))}
        self._curves = {}

    def acc(self, i):
        a = self.j["accessors"][i]
        bv = self.j["bufferViews"][a["bufferView"]]
        dt, nc = _CT[a["componentType"]], _NC[a["type"]]
        off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = bv.get("byteStride", 0)
        if stride and stride != np.dtype(dt).itemsize * nc:
            return np.stack([np.frombuffer(self.bin, dt, nc, off + k * stride) for k in range(a["count"])])
        return np.frombuffer(self.bin, dt, a["count"] * nc, off).reshape(a["count"], nc)

    def duration(self, name):
        return max(float(self.j["accessors"][s["input"]]["max"][0]) for s in self.anims[name]["samplers"])

    def local(self, name=None, t=0.0):
        """Every node's [translation, rotation, scale] at time t of an animation (None: at rest)."""
        out = [[np.array(nd.get("translation", [0, 0, 0]), float), np.array(nd.get("rotation", [0, 0, 0, 1]), float),
                np.array(nd.get("scale", [1, 1, 1]), float)] for nd in self.nodes]
        if name is None:
            return out
        a = self.anims[name]
        for ci, ch in enumerate(a["channels"]):
            key = (name, ci)
            if key not in self._curves:
                s = a["samplers"][ch["sampler"]]
                self._curves[key] = (self.acc(s["input"]).ravel(), self.acc(s["output"]).astype(float))
            times, vals = self._curves[key]
            if len(times) > 1:
                k = int(np.clip(np.searchsorted(times, t) - 1, 0, len(times) - 2))
                f = float(np.clip((t - times[k]) / max(times[k + 1] - times[k], 1e-9), 0, 1))
                a0, a1 = vals[k], vals[k + 1]
                if ch["target"]["path"] == "rotation":
                    if np.dot(a0, a1) < 0:
                        a1 = -a1
                    v = a0 * (1 - f) + a1 * f
                    v = v / np.linalg.norm(v)
                else:
                    v = a0 * (1 - f) + a1 * f
            else:
                v = vals[0]
            out[ch["target"]["node"]][{"translation": 0, "rotation": 1, "scale": 2}[ch["target"]["path"]]] = v
        return out

    def world(self, loc):
        mats = [None] * len(self.nodes)

        def get(i):
            if mats[i] is None:
                m = _trs(*loc[i])
                mats[i] = get(self.parent[i]) @ m if i in self.parent else m
            return mats[i]
        return [get(i) for i in range(len(self.nodes))]

    def skinned(self, w):
        jm = np.stack([w[j] @ self.ibm[k] for k, j in enumerate(self.joints)])
        ph = np.concatenate([self.pos, np.ones((len(self.pos), 1))], axis=1)
        pos = np.zeros((len(ph), 3))
        for c in range(4):
            pos += self.vw[:, c:c + 1] * np.einsum("nij,nj->ni", jm[self.vj[:, c]], ph)[:, :3]
        return pos


def _fill(tris, n):
    """tris (T,3,3): screen x, y and depth (bigger = nearer). -> triangle number + 1, depth, two barycentrics."""
    val = np.zeros((n, n), np.int32)
    dep = np.full((n, n), -1e18)
    b0, b1 = np.zeros((n, n)), np.zeros((n, n))
    for i, (a, b, c) in enumerate(tris):
        x0, x1 = int(max(0, math.floor(min(a[0], b[0], c[0])))), int(min(n - 1, math.ceil(max(a[0], b[0], c[0]))))
        y0, y1 = int(max(0, math.floor(min(a[1], b[1], c[1])))), int(min(n - 1, math.ceil(max(a[1], b[1], c[1]))))
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if x0 > x1 or y0 > y1 or abs(den) < 1e-12:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        l0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
        l1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        l2 = 1 - l0 - l1
        z = l0 * a[2] + l1 * b[2] + l2 * c[2]
        sub = dep[y0:y1 + 1, x0:x1 + 1]
        win = (l0 >= 0) & (l1 >= 0) & (l2 >= 0) & (z > sub)
        sub[win] = z[win]
        val[y0:y1 + 1, x0:x1 + 1][win] = i + 1
        b0[y0:y1 + 1, x0:x1 + 1][win] = l0[win]
        b1[y0:y1 + 1, x0:x1 + 1][win] = l1[win]
    return val, dep, b0, b1


_OCTA = (((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)),
         ((0, 2, 4), (0, 4, 3), (0, 3, 5), (0, 5, 2), (1, 4, 2), (1, 3, 4), (1, 5, 3), (1, 2, 5)))


class Posed:
    """One pose of a ModelAnimal, ready to be seen from any side (animal_rig.render asks it)."""

    def __init__(self, animal, tris, eyes):
        self.animal, self.tris, self.eyes = animal, tris, eyes

    def render(self, yaw_deg):
        a = self.animal
        t = np.concatenate([self.tris, self.eyes]) if len(self.eyes) else self.tris
        n = R.CELL * R.SS
        k = R.CELL / R.UNITS * R.SS
        ya = math.radians(yaw_deg)
        ca, sa, cp, sp = math.cos(ya), math.sin(ya), math.cos(R.PITCH), math.sin(R.PITCH)
        x, y, z = t[..., 0], t[..., 1], t[..., 2]
        vx, tw = x * ca - z * sa, x * sa + z * ca
        scr = np.stack([(R.UNITS / 2 + vx) * k, (R.GROUND - (y * cp - tw * sp)) * k, (y * sp + tw * cp) * k], axis=-1)
        val, dep, b0, b1 = _fill(scr, n)
        hit = val > 0
        m = a.model
        ti = np.clip(val - 1, 0, len(self.tris) - 1)
        uv = m.uv[m.idx[ti]]
        l0, l1 = b0[..., None], b1[..., None]
        u = uv[..., 0, :] * l0 + uv[..., 1, :] * l1 + uv[..., 2, :] * (1 - l0 - l1)
        th, tw_ = m.tex.shape[:2]
        px = m.tex[np.clip((u[..., 1] * th).astype(int), 0, th - 1), np.clip((u[..., 0] * tw_).astype(int), 0, tw_ - 1)]
        tone = a.shade(px)
        tone[val > len(self.tris)] = R.E
        tone[~hit] = 0
        return R._vote(tone, np.where(hit, dep, -1e9))


class ModelAnimal:
    """A species drawn from a .glb. `spec`:

    scale       model units -> ours (the old sprites' units: 32 across a cell)
    wide        the model made this much wider than life (a real fox is a sliver head-on)
    grow        {bone: scale} bones made bigger than life (the head)
    shift       moved forward in its cell by this much
    eye, eye_r  where an eye sits in the head bone's own space (x, y, |z|), and its size
    head        the head bone's name
    axes        how the model's x, y, z become ours (forward, up, right): three (axis, sign)

    A pose is {"anim": name or None, "t": seconds, "bones": {name: (about_z, about_y, about_x) degrees
    laid over that moment}, "move": {name: (dx, dy, dz) in the bone's parent's space}, "blink": bool}.
    Whatever the pose, the lowest point is put on the ground.
    """

    def __init__(self, path, spec):
        self.model, self.c = Model(path), spec

    def shade(self, px):
        mx, mn = px.max(-1), px.min(-1)
        sat = (mx - mn) / np.maximum(mx, 1)
        tone = np.full(px.shape[:-1], R.B, np.uint8)
        tone[(mx > 200) & (sat < 0.3)] = R.L
        tone[mx < 120] = R.D
        tone[mx < 50] = R.E
        return tone

    def _turn(self, loc, turn, about="side"):
        """Tip bones in the side-on plane: `turn` {bone: degrees} says how far each bone's
        direction should swing from where the animation left it, nose-up positive, measured
        against the GROUND (not its parent). A bone not named swings with its parent, so
        "thigh +90, shank 0" folds the knee and leaves the shank pointing where it did."""
        m, c = self.model, self.c
        unit = {"x": np.array([1.0, 0, 0]), "y": np.array([0, 1.0, 0]), "z": np.array([0, 0, 1.0])}
        f = unit[c["axes"][0][0]] * c["axes"][0][1]
        u = unit[c["axes"][1][0]] * c["axes"][1][1]
        side = np.cross(f, u) if about == "side" else u
        w = m.world(loc)
        want = {m.names[k]: v for k, v in turn.items()}
        done = {}

        def swing(i):
            if i not in done:
                up = swing(m.parent[i]) if i in m.parent else 0.0
                done[i] = want.get(i, up)
                d = done[i] - up
                if d and i in m.parent:
                    rp = w[m.parent[i]][:3, :3]
                    rp = rp / np.linalg.norm(rp, axis=0, keepdims=True)
                    ax = rp.T @ side
                    h = math.radians(d) / 2
                    loc[i][1] = quat_mul(np.append(ax * math.sin(h), math.cos(h)), loc[i][1])
            return done[i]
        for i in range(len(m.nodes)):
            swing(i)

    def joints(self, pose=None):
        """{bone: (forward, up from the lowest joint)} in the model's units: for laying a pose out."""
        m, c, q = self.model, self.c, dict(pose or {})
        loc = m.local(q.get("anim"), q.get("t", 0.0))
        if q.get("turn"):
            self._turn(loc, q["turn"])
        w = m.world(loc)
        fi, ui = "xyz".index(c["axes"][0][0]), "xyz".index(c["axes"][1][0])
        pts = {n: (w[i][fi, 3] * c["axes"][0][1], w[i][ui, 3] * c["axes"][1][1]) for n, i in m.names.items()}
        return pts

    def build(self, pose=None):
        c, q, m = self.c, dict(pose or {}), self.model
        loc = m.local(q.get("anim"), q.get("t", 0.0))
        for name, s in c.get("grow", {}).items():
            loc[m.names[name]][2] = loc[m.names[name]][2] * s
        for name, ang in q.get("bones", {}).items():
            i = m.names[name]
            if not isinstance(ang, (tuple, list)):
                ang = (ang, 0, 0)
            for axis, deg in zip("zyx", ang):
                if deg:
                    loc[i][1] = quat_mul(loc[i][1], quat_axis(axis, deg))
        if q.get("turn"):
            self._turn(loc, q["turn"])
        if q.get("yaw"):            # the same, swung round the upright: a tail brought round the body
            self._turn(loc, q["yaw"], "up")
        for name, d in q.get("move", {}).items():
            loc[m.names[name]][0] = loc[m.names[name]][0] + np.asarray(d, float)
        w = m.world(loc)
        pos = m.skinned(w)
        eyes = []
        if not q.get("blink", False) and "eye" in c:
            hm = w[m.names[c["head"]]]
            ex, ey, ez = c["eye"]
            for side in (-1, 1):
                ctr = (hm @ np.array([ex, ey, ez * side, 1.0]))[:3]
                pts = [ctr + np.array(v) * c["eye_r"] for v in _OCTA[0]]
                eyes += [[pts[i], pts[j], pts[k]] for i, j, k in _OCTA[1]]
        tris = pos[m.idx]
        eyes = np.array(eyes).reshape(-1, 3, 3)

        def ours(t):
            out = np.zeros(t.shape)
            for o, (axis, sign) in enumerate(c["axes"]):
                out[..., o] = t[..., "xyz".index(axis)] * sign * c["scale"]
            out[..., 2] *= c.get("wide", 1.0)
            return out
        tris, eyes = ours(tris), ours(eyes)
        ground = tris[..., 1].min()
        for t in (tris, eyes):
            if len(t):
                t[..., 1] -= ground
                t[..., 0] += c.get("shift", 0.0) + q.get("shift", 0.0)
        return Posed(self, tris, eyes)
