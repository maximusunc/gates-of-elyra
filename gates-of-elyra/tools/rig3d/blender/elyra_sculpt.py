"""
One smooth skin from an animal's measurements (docs/3d-character-rigs-plan.md, Phase 3). Used by elyra_fox.py;
the other animals will use it too. numpy only, which Blender brings with it.

An animal is described as TUBES: a list of stations along a body part, each a centre and how wide and tall the
part is there (a real fox's chest is taller than it's wide; its muzzle tapers). A smooth curve runs through the
stations. Every tube becomes a "signed distance" (how far each point of a grid is from its surface, negative
inside), the tubes are melted together with a soft join, and skin() wraps a mesh round the zero level: one closed
surface of even quads, with no seams between a leg and the body, so it can bend.

Coordinates here are the animal's own, in metres: f forward, x to its left, z up. x is mirrored: describe the
left side only.
"""

import numpy as np


def curve(points, steps=6):
    """A smooth (Catmull-Rom) curve through rows of numbers."""
    p = np.asarray(points, float)
    if len(p) < 3:
        t = np.linspace(0, 1, steps + 1)[:, None]
        return p[0] * (1 - t) + p[-1] * t
    ext = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(ext) - 2):
        a, b, c, d = ext[i - 1:i + 3]
        for t in np.arange(steps) / steps:
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2
                              + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-1])
    return np.array(out)


class Field:
    """A grid of distances round the animal, f by x by z."""

    def __init__(self, lo, hi, voxel):
        self.v = voxel
        self.lo = np.array(lo, float)
        n = np.ceil((np.array(hi) - self.lo) / voxel).astype(int) + 1
        n[1] += 1 - n[1] % 2                      # an odd count across, so x = 0 is a column of the grid
        self.lo[1] = -(n[1] // 2) * voxel
        self.axes = [self.lo[k] + voxel * np.arange(n[k]) for k in range(3)]
        self.d = np.full(n, 1.0)

    def _box(self, lo, hi):
        s = []
        for k in range(3):
            a = max(0, int(np.floor((lo[k] - self.lo[k]) / self.v)))
            b = min(self.d.shape[k], int(np.ceil((hi[k] - self.lo[k]) / self.v)) + 1)
            s.append(slice(a, b))
        return tuple(s)

    def _points(self, box, mirror):
        f, x, z = np.meshgrid(*[self.axes[k][box[k]] for k in range(3)], indexing="ij")
        return np.stack([f, np.abs(x) if mirror else x, z], -1)

    def _merge(self, box, d, k):
        """Adds a part; k is how far (in metres) the join melts. Negative k carves the part out instead."""
        old = self.d[box]
        if k < 0:
            k, a, b = -k, old, -d
            h = np.clip(0.5 - 0.5 * (b - a) / k, 0, 1)      # smooth maximum
            self.d[box] = b * (1 - h) + a * h + k * h * (1 - h)
            return
        k = max(k, 1e-6)
        h = np.clip(0.5 + 0.5 * (old - d) / k, 0, 1)
        self.d[box] = old * (1 - h) + d * h - k * h * (1 - h)

    def tube(self, stations, join=0.01, steps=6, facing=0.0, mirror=True):
        """stations: (f, x, z, half width across, half height), in metres. A paired part (any x > 0) appears on
        both sides, unless mirror is False (a tail curling to one side). facing turns the part's flat front outward, in
        degrees (an ear's)."""
        a = np.radians(facing)
        across = np.array([-np.sin(a), np.cos(a), 0.0])
        s = curve(stations, steps)
        paired = mirror and bool((np.abs(s[:, 1]) > 1e-6).any())
        c, r = s[:, :3], np.maximum(s[:, 3:5], 1e-3)
        m = r.max() + 2 * abs(join) + 2 * self.v
        lo, hi = c.min(0) - m, c.max(0) + m
        if paired:
            lo[1] = -hi[1]
        box = self._box(lo, hi)
        p = self._points(box, paired)
        best = np.full(p.shape[:3], 1e3)
        for i in range(len(c) - 1):
            a, e = c[i], c[i + 1] - c[i]
            length = np.linalg.norm(e)
            if length < 1e-9:
                continue
            t_axis = e / length
            side = across - t_axis * (across @ t_axis)
            side /= np.linalg.norm(side)
            up = np.cross(t_axis, side)
            q = p - a
            t = q @ t_axis
            tc = np.clip(t, 0, length)
            over = t - tc
            u = tc / length
            w = r[i, 0] * (1 - u) + r[i + 1, 0] * u
            h = r[i, 1] * (1 - u) + r[i + 1, 1] * u
            end = np.minimum(w, h)
            b, n = q @ side, q @ up
            k0 = np.sqrt((b / w) ** 2 + (n / h) ** 2 + (over / end) ** 2)
            k1 = np.sqrt((b / w ** 2) ** 2 + (n / h ** 2) ** 2 + (over / end ** 2) ** 2)
            d = np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -end)
            best = np.minimum(best, d)
        self._merge(box, best, join)

    def ball(self, centre, half, join=0.01):
        """An ellipsoid: centre (f, x, z), half sizes (f, x, z). Off the middle, it appears on both sides."""
        c, r = np.array(centre, float), np.array(half, float)
        paired = abs(c[1]) > 1e-6
        m = r + 2 * abs(join) + 2 * self.v
        lo, hi = c - m, c + m
        if paired:
            lo[1] = -hi[1]
        box = self._box(lo, hi)
        q = self._points(box, paired) - c
        k0 = np.sqrt(((q / r) ** 2).sum(-1))
        k1 = np.sqrt(((q / r ** 2) ** 2).sum(-1))
        self._merge(box, np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -r.min()), join)

    def box(self, centre, half, edge, join=0.01):
        """A box: centre (f, x, z), half sizes (f, x, z), its edges rounded by `edge`. It sits on the middle."""
        c, r = np.array(centre, float), np.array(half, float)
        m = r + 2 * abs(join) + 2 * self.v
        box = self._box(c - m, c + m)
        q = np.abs(self._points(box, False) - c) - (r - edge)
        self._merge(box, np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - edge, join)

    def skin(self, smooth=2):
        """(vertices, quads) of the zero level. "Surface nets": one vertex in each grid cell the surface passes
        through, at the middle of where it crosses the cell's edges; a quad round every crossed grid edge."""
        d = self.d
        inside = d < 0
        n = np.array(d.shape) - 1
        total = np.zeros((*n, 3))
        count = np.zeros(n)
        corners = [(a, b, c) for a in (0, 1) for b in (0, 1) for c in (0, 1)]

        def at(arr, o):
            return arr[o[0]:o[0] + n[0], o[1]:o[1] + n[1], o[2]:o[2] + n[2]]

        for o in corners:
            for k in range(3):
                if o[k]:
                    continue
                e = list(o)
                e[k] = 1
                da, db = at(d, o), at(d, e)
                cross = at(inside, o) != at(inside, e)
                t = np.where(cross, da / np.where(cross, da - db, 1.0), 0.0)
                for j in range(3):
                    total[..., j] += cross * (o[j] + (t if j == k else 0.0))
                count += cross
        has = count > 0
        index = np.full(n, -1)
        index[has] = np.arange(has.sum())
        cell = np.argwhere(has)
        verts = self.lo + self.v * (cell + total[has] / count[has][:, None])

        quads = []
        for k in range(3):
            i, j = (k + 1) % 3, (k + 2) % 3
            a = np.moveaxis(inside, (k, i, j), (0, 1, 2))
            ix = np.moveaxis(index, (k, i, j), (0, 1, 2))
            cross = a[:-1, 1:-1, 1:-1] != a[1:, 1:-1, 1:-1]
            p, q, r = np.nonzero(cross)
            q, r = q + 1, r + 1
            quad = np.stack([ix[p, q - 1, r - 1], ix[p, q, r - 1], ix[p, q, r], ix[p, q - 1, r]], 1)
            flip = ~a[p, q, r]
            quad[flip] = quad[flip][:, ::-1]
            quads.append(quad)
        quads = np.vstack(quads)
        for _ in range(smooth):
            verts = relax(verts, quads)
        return verts, quads


def relax(verts, quads, amount=0.5):
    """Moves every vertex toward the middle of its neighbours, then a little back out, so it smooths without
    shrinking."""
    edges = np.vstack([quads[:, [0, 1]], quads[:, [1, 2]], quads[:, [2, 3]], quads[:, [3, 0]]])
    edges = np.vstack([edges, edges[:, ::-1]])
    n = np.bincount(edges[:, 0], minlength=len(verts))[:, None]

    def mean(v):
        return np.stack([np.bincount(edges[:, 0], v[edges[:, 1], k], len(verts)) for k in range(3)], 1) / n

    verts = verts + amount * (mean(verts) - verts)
    return verts - (amount + 0.03) * (mean(verts) - verts)


def _away(points, shape):
    """Roughly how far (in metres) each point is from one shape's surface, negative inside. x is mirrored."""
    p = np.stack([points[:, 0], np.abs(points[:, 1]), points[:, 2]], 1)
    if shape[0] == "ball":
        n = np.sqrt((((p - np.array(shape[1])) / np.array(shape[2])) ** 2).sum(1))
        return (n - 1) * min(shape[2])
    s = curve(shape[1])
    best = np.full(len(p), 1e3)
    for a, b in zip(s, s[1:]):
        e = b[:3] - a[:3]
        u = np.clip((p - a[:3]) @ e / max(e @ e, 1e-12), 0, 1)
        q = p - a[:3] - u[:, None] * e
        r = a[3:5] * (1 - u[:, None]) + b[3:5] * u[:, None]
        n = np.sqrt((q[:, 1] / r[:, 0]) ** 2 + (q[:, 0] ** 2 + q[:, 2] ** 2) / r[:, 1] ** 2)
        best = np.minimum(best, (n - 1) * r.min(1))
    return best


def part_weights(points, parts, bones, blend=0.006):
    """Which bones each bit of skin follows, from the PART it was sculpted as, not from which bone is nearest: with its
    legs folded, a rabbit's shins lie right under its belly, and nearness gives them the belly. parts: (bone names
    without their side, its shapes); bones: {name: (head, tail)}. A bit of skin belongs to the part whose surface it lies
    on, handed over across about `blend` metres where two meet, and within a part to its nearest bones. Returns
    (weights, names)."""
    names = [n for n in bones if any(n.split(".")[0] in own or n in own for own, _ in parts)]
    away = np.stack([np.min([_away(points, s) for s in shapes], axis=0) for _, shapes in parts], 1)
    share = np.exp(-(away - away.min(1, keepdims=True)) / blend)
    share /= share.sum(1, keepdims=True)
    out = np.zeros((len(points), len(names)))
    for k, (own, _) in enumerate(parts):
        near = np.zeros_like(out)
        for i, n in enumerate(names):
            if not (n in own or n.split(".")[0] in own):
                continue
            a, b = (np.asarray(v, float) for v in bones[n])
            u = np.clip((points - a) @ (b - a) / max((b - a) @ (b - a), 1e-12), 0, 1)
            near[:, i] = 1 / (np.linalg.norm(points - a - u[:, None] * (b - a), axis=1) ** 4 + 1e-9)
            if n[-2:] in (".L", ".R"):
                near[:, i] *= (points[:, 1] >= 0) == n.endswith("L")
        out += share[:, [k]] * near / near.sum(1, keepdims=True)
    return out, names


def even_weights(weights, names, across, quads, middle=0.016, rounds=8, most=4, soft=False):
    """Tidies automatic weights (a row per vertex, a column per bone). A left leg's bones let go of the skin past
    the body's middle, the change from bone to bone is spread out so a bend is a curve and not a crease, and each
    vertex keeps its strongest few. across: each vertex's place from right (-) to left (+), in metres.
    soft: a vertex lets go of its weaker bones gradually (all its weights drop by the strongest one it loses), so
    neighbours that keep different bones still move alike; cut off sharply, the skin between them tears."""
    w = weights.copy()
    for i, name in enumerate(names):
        if name[-2:] in (".L", ".R"):
            t = np.clip((across * (1 if name.endswith("L") else -1) + middle) / (2 * middle), 0, 1)
            w[:, i] *= t * t * (3 - 2 * t)
    a = np.concatenate([quads[:, k] for k in range(4)] + [quads[:, (k + 1) % 4] for k in range(4)])
    b = np.concatenate([quads[:, (k + 1) % 4] for k in range(4)] + [quads[:, k] for k in range(4)])
    n = np.bincount(a, minlength=len(w))
    for _ in range(rounds):
        near = np.stack([np.bincount(a, w[b, i], len(w)) for i in range(w.shape[1])], 1) / n[:, None]
        w = 0.5 * w + 0.5 * near
    if w.shape[1] <= most:
        return w / w.sum(axis=1, keepdims=True)
    order = np.sort(w, axis=1)
    if soft:
        w = np.maximum(w - order[:, [-most - 1]], 0)
    else:
        w[w < order[:, [-most]]] = 0
    return w / w.sum(axis=1, keepdims=True)
