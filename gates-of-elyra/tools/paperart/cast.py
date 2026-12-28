"""ONE LAMP. Works out what the great lantern's light reaches in Lanternfold, and what stands in its way: every tree, post and tuft
throws its own outline away from the lantern, over the ground and up whatever stands behind it.

Every thing is a flat piece of paper standing square to the lantern. A ray from the lantern to a place crosses it at some height and
some way along, and what the picture lets through there is what is left of the light: nothing through a trunk, all of it through a
window cut in a wall, a little, in its own colour, through a leaf. The further behind the thing the softer the edge.

The lantern hangs as high as each shadow needs for its length to suit (HANG): a real one would throw the far wood into the dark.

  vis.png     the ground, STEP px a texel: how much of the light arrives, and in what colour
  tiles.png   each standing thing's own small picture of the same: what falls on IT (TW x TH; which is whose: "tiles" in lf_paper.json)
"""
import numpy as np
from scipy import ndimage as ndi

STEP = 2
FLAT = .80            # the ground is seen at a slant: up and down the picture is this much shorter
TW, TH = 24, 32
BLURS = (.8, 2., 4., 7.5)
LAMP_R = 15.          # how wide the light is (what makes a far edge soft)


def shut_length(d):
    """How long the shadow of a TALL thing is, that far from the lantern."""
    return 190 + .085 * d


TALL = 90.


def hang(d):
    """How high the lantern hangs, for what stands d away."""
    return TALL * (1 + d / shut_length(d))


def through(im, name, foot):
    """What a picture lets through, 1 px a texel, blurred four ways: [blur, z up from the ground, x, rgb]; it stands on row 0."""
    a = np.asarray(im, float) / 255.
    k = 3
    h, w = a.shape[0] // k * k, a.shape[1] // k * k
    a = a[:h, :w]
    al = a[..., 3]
    c = a[..., :3]
    lum = c.max(-1)
    paper = np.clip((lum - .32) / .25, 0, 1)[..., None]            # card lets nothing through
    t = paper * np.clip(c, 0, 1) ** 1.7 * .34
    if name in ("lf_cutout_house", "lf_cutout_tower"):
        t = np.where((c[..., 0] > .85)[..., None], .95, t * .3)
    t = (1 - al[..., None]) + al[..., None] * t
    t = t.reshape(h // k, k, w // k, k, 3).mean((1, 3))
    t = t[:t.shape[0] - foot][::-1]                                # up from the ground
    pad = 16
    t = np.pad(t, ((0, pad), (pad, pad), (0, 0)), constant_values=1.)
    t = np.concatenate([np.repeat(t[:1], 12, 0), t])               # (its foot goes on into the ground, so a blur doesn't lift it)
    return np.stack([np.stack([ndi.gaussian_filter(t[..., i], b, mode="nearest") if b else t[..., i] for i in range(3)], -1) for b in BLURS])


def look(T, x, z, blur):
    """T at x across from its middle and z up, blurred so many px."""
    n, h, w, _ = T.shape
    lv = np.interp(blur, BLURS, range(len(BLURS)))
    u, v = x + w / 2 - .5, z + 12
    inside = (u >= 0) & (u <= w - 1) & (v >= 0) & (v <= h - 1)
    u, v = np.clip(u, 0, w - 1.001), np.clip(v, 0, h - 1.001)
    l0 = np.minimum(lv.astype(int), n - 2)
    u0, v0 = u.astype(int), v.astype(int)
    fl, fu, fv = (lv - l0)[..., None], (u - u0)[..., None], (v - v0)[..., None]
    out = 0
    for dl in (0, 1):
        for du in (0, 1):
            for dv in (0, 1):
                k = (fl if dl else 1 - fl) * (fu if du else 1 - fu) * (fv if dv else 1 - fv)
                out = out + k * T[l0 + dl, v0 + dv, u0 + du]
    return np.where(inside[..., None], out, 1.)


class Lamp:
    def __init__(self, at, things, pictures):
        """things: [name, x, y]; pictures: name -> through()."""
        self.at = np.array(at, float)
        self.T = pictures
        self.things = [t for t in things if t[0] in pictures]
        p = np.array([[t[1], t[2]] for t in self.things], float) - self.at
        p[:, 1] /= FLAT
        self.p = p
        self.d = np.hypot(p[:, 0], p[:, 1])
        self.e = p / np.maximum(self.d, 1)[:, None]

    def ground(self, x0, y0, x1, y1, wall=None):
        w, h = (x1 - x0) // STEP, (y1 - y0) // STEP
        out = np.ones((h, w, 3))
        for i, (n, x, y) in enumerate(self.things):
            d = self.d[i]
            if d < 24:
                continue
            T = self.T[n]
            tall, wide = T.shape[1] - 12 - 16, T.shape[2] / 2
            H = hang(d)
            far = d / max(1 - tall / H, .1)
            e = self.e[i]
            q = np.array([-e[1], e[0]])
            cor = np.array([e * s + q * k * wide * s / d for s in (d - 3, far) for k in (-1, 1)])
            cor[:, 1] *= FLAT
            cor += self.at
            a = np.floor((cor.min(0) - (x0, y0)) / STEP).astype(int) - 2
            b = np.ceil((cor.max(0) - (x0, y0)) / STEP).astype(int) + 3
            a, b = np.maximum(a, 0), np.minimum(b, (w, h))
            if (b <= a).any():
                continue
            yy, xx = np.mgrid[a[1]:b[1], a[0]:b[0]] * STEP + STEP / 2.
            gx, gy = xx + x0 - self.at[0], (yy + y0 - self.at[1]) / FLAT
            s = gx * e[0] + gy * e[1]
            s_ = np.maximum(s, 1)
            t = d / s_
            see = look(T, (gx * q[0] + gy * q[1]) * t * (1 if q[0] >= 0 else -1), H * (1 - t), LAMP_R * np.clip(1 - t, 0, 1))
            see = np.where((s > d)[..., None], see, 1.)
            fade = np.clip((s - d) / max(far - d, 1), 0, 1)[..., None] ** 2 * .35      # what light the paper all about gives back
            out[a[1]:b[1], a[0]:b[0]] *= see + (1 - see) * fade
        if wall:                                                 # the cliff: nothing gets past it
            (wx, wy, half) = wall
            yy, xx = np.mgrid[0:h, 0:w] * STEP + STEP / 2.
            gx, gy = xx + x0 - self.at[0], yy + y0 - self.at[1]
            dy = wy - self.at[1]
            at_x = gx * dy / np.minimum(gy, -1e-3)
            hid = (gy < dy) * np.clip((half - np.abs(at_x + self.at[0] - wx)) / 9 + .5, 0, 1)
            out *= (1 - hid)[..., None]
        return out

    def tile(self, i, w, h):
        """What falls on thing i itself, w px wide and h tall: [TH, TW, rgb], its foot last."""
        n, x, y = self.things[i]
        px = (np.arange(TW) + .5) / TW * w - w / 2
        pz = (1 - (np.arange(TH) + .5) / TH) * h
        X, Z = np.meshgrid(px, pz)
        P = np.stack([X + self.p[i, 0], np.full_like(X, self.p[i, 1])], -1)
        out = np.ones((TH, TW, 3))
        ang = np.abs((np.arctan2(self.p[:, 0], self.p[:, 1]) - np.arctan2(self.p[i, 0], self.p[i, 1]) + np.pi) % (2 * np.pi) - np.pi)
        near = (self.d < self.d[i] - 4) & (self.d > 24) & (ang * np.maximum(self.d, 60) < 130) & (self.d[i] < self.d * 2.2)
        for j in np.nonzero(near)[0]:
            e = self.e[j]
            q = np.array([-e[1], e[0]])
            t = self.d[j] / np.maximum(P @ e, 1)
            H = hang(self.d[j])
            see = look(self.T[self.things[j][0]], (P @ q) * t * (1 if q[0] >= 0 else -1), H * (1 - t) + Z * t, 1.4 + LAMP_R * np.clip(1 - t, 0, 1))
            out *= np.where((t < 1)[..., None], see, 1.)
        return out
