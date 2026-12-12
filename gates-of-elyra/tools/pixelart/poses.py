"""Small idle acts for the companion animals (A-3 in docs/companion-design.md): sit,
sniff, stretch.

WHY THIS IS NOT ASCII MAPS. The standing animals are hand-typed 32x32 maps, and the walks
are derived from them by moving legs. A new POSE (sitting, head down, a bow) is a new
drawing, and typing one pixel by pixel goes badly: you can't see the animal while you
type it. So a pose here is first a REFERENCE PICTURE: the animal drawn large and smooth
from a few shapes (a rump, a chest, a neck, a head, legs as thick lines), in 32-unit
sprite coordinates. That picture is what gets looked at and corrected. The pixel sprite
is then MADE FROM IT: each sprite pixel takes the shade that covers most of its square,
and the usual outline goes round it. Fix the picture, not the pixels.

Shades are the animals' own three (animals.py): 1 dark, 2 base, 3 light, plus E the eye.

    python poses.py [outdir]     # pose_refs.png (the pictures), pose_pixels.png (the sprites)
"""

import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import animals                      # noqa: E402
import directions                   # noqa: E402
from generator import paint, add_outline, OUTLINE   # noqa: E402

N = 32            # sprite cell
K = 8             # reference pixels per sprite pixel when voting
GROUND = 26.0     # the ground line every animal's feet stand on
TONES = {"d": 1, "b": 2, "l": 3, "E": 4}


class Study:
    """One pose: a list of filled polygons (tone, points), later ones on top."""

    def __init__(self):
        self.shapes = []
        self.heads = []      # (species, cx, cy, tilt): the hand-drawn pixel head, for the sprite
        self._in_head = False

    # -- primitives (sprite units; y down) --
    def poly(self, pts, tone):
        self.shapes.append((tone, [(float(x), float(y)) for x, y in pts], self._in_head))

    def ell(self, cx, cy, rx, ry, tone, rot=0.0):
        c, s = math.cos(math.radians(rot)), math.sin(math.radians(rot))
        pts = []
        for i in range(40):
            a = math.tau * i / 40
            x, y = rx * math.cos(a), ry * math.sin(a)
            pts.append((cx + x * c - y * s, cy + x * s + y * c))
        self.poly(pts, tone)

    def rim(self, cx, cy, rx, ry, rot=0.0, edge="b", fill="l", w=1.0):
        """The animals' look: a base-shade edge round a light middle."""
        self.ell(cx, cy, rx, ry, edge, rot)
        self.ell(cx, cy, max(rx - w, 0.2), max(ry - w, 0.2), fill, rot)

    def limb(self, pts, width, tone):
        """A thick line with round ends and joints: a leg, a neck, a tail."""
        r = width / 2.0
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            dx, dy = x1 - x0, y1 - y0
            n = math.hypot(dx, dy) or 1.0
            px, py = -dy / n * r, dx / n * r
            self.poly([(x0 + px, y0 + py), (x1 + px, y1 + py), (x1 - px, y1 - py), (x0 - px, y0 - py)], tone)
        for x, y in pts:
            self.ell(x, y, r, r, tone)

    def leg(self, pts, width=2.0):
        """A leg in the animals' two shades: base, with its back edge dark."""
        self.limb(pts, width, "b")
        self.limb([(x - width * 0.25, y) for x, y in pts], width * 0.5, "d")

    # -- rendering --
    def head(self, species, cx, cy, tilt=0.0, stamp="side"):
        """The head: drawn smooth for the picture; for the sprite, the animal's OWN pixel head
        (cut from its standing map, so a sitting fox has the face of the walking one) is set
        down at the same place and tilt."""
        if stamp == "picture":
            # A head at a steep tilt: no stamp survives the turn, and at this size the pose is
            # read from the OUTLINE (a long muzzle reaching the ground), not the face. So the
            # sprite's head is made from the picture, like the body.
            HEAD_DRAW[species](self, cx, cy, tilt)
            return
        self._in_head = True
        HEAD_DRAW[species](self, cx, cy, tilt)
        self._in_head = False
        self.heads.append((species, cx, cy, tilt, stamp))

    def _tone_image(self, scale, pixel_heads=False):
        """An 'L' image of tone codes (0 empty) at `scale` px per sprite unit, no smoothing."""
        img = Image.new("L", (N * scale, N * scale), 0)
        d = ImageDraw.Draw(img)
        for tone, pts, in_head in self.shapes:
            if in_head and pixel_heads:
                continue
            d.polygon([(x * scale, y * scale) for x, y in pts], fill=TONES[tone])
        if pixel_heads:
            for species, cx, cy, tilt, which in self.heads:
                stamp, (ox, oy) = _head_stamp(species, scale, which)
                # Whole-pixel placement when upright (or when the stamp is already drawn at
                # its tilt), so the hand-drawn head lands exactly.
                if abs(tilt) < 8 or which != "side":
                    x0, y0 = round(cx - ox) * scale, round(cy - oy) * scale
                    img.paste(stamp, (x0, y0), stamp.point(lambda v: 255 if v else 0))
                else:
                    big = Image.new("L", (stamp.width * 3, stamp.height * 3), 0)
                    big.paste(stamp, (stamp.width, stamp.height))
                    pivot = (stamp.width + ox * scale, stamp.height + oy * scale)
                    rot = big.rotate(-tilt, resample=Image.NEAREST, center=pivot)
                    x0, y0 = int(round(cx * scale - pivot[0])), int(round(cy * scale - pivot[1]))
                    img.paste(rot, (x0, y0), rot.point(lambda v: 255 if v else 0))
        return img

    def reference(self, ramp, scale=8, bg=(86, 128, 84)):
        """The picture to look at: smooth, in the animal's colours, outlined."""
        big = scale * 3
        tones = self._tone_image(big)
        cols = {1: ramp[0], 2: ramp[1], 3: ramp[2], 4: (20, 16, 20)}
        rgb = Image.new("RGBA", tones.size, (0, 0, 0, 0))
        px, tp = rgb.load(), tones.load()
        for y in range(tones.height):
            for x in range(tones.width):
                t = tp[x, y]
                if t:
                    px[x, y] = cols[t] + (255,)
        mask = tones.point(lambda v: 255 if v else 0)
        halo = mask.filter(ImageFilter.MaxFilter(2 * (big // 3) + 1))
        out = Image.new("RGBA", tones.size, bg + (255,))
        out.paste(Image.new("RGBA", tones.size, OUTLINE), (0, 0), halo)
        out.alpha_composite(rgb)
        return out.resize((N * scale, N * scale), Image.LANCZOS)

    def grid(self):
        """The sprite's shade map: each pixel takes the shade covering most of its square."""
        tones = self._tone_image(K, pixel_heads=True)
        tp = tones.load()
        rows = []
        for gy in range(N):
            row = ""
            for gx in range(N):
                count = [0, 0, 0, 0, 0]
                for y in range(K):
                    for x in range(K):
                        count[tp[gx * K + x, gy * K + y]] += 1
                filled = K * K - count[0]
                if filled < K * K * 0.45:
                    row += "."
                elif count[4] >= K * K * 0.2:
                    row += "E"
                else:
                    best = max((1, 2, 3), key=lambda t: count[t])
                    row += str(best)
            rows.append(row)
        return rows

    def sprite(self, ramp):
        img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        paint(img, self.grid(), ramp)
        add_outline(img)
        return img


# Where each animal's head is in its standing side map: (x0, y0, x1, y1) inclusive, and the
# centre of the skull, which is what a pose places.
HEAD_BOX = {
    "fox": ((16, 8, 26, 15), (20.0, 12.0)),
    "cat": ((15, 10, 23, 16), (19.0, 13.8)),
}
_CODE = {"1": 1, "2": 2, "3": 3, "E": 4}


# Heads drawn by hand at a tilt a turned stamp can't survive: nose to the ground.
# (rows, centre of the skull in the stamp)
HEAD_DOWN = {
    "fox": ([
        ".2...2....",
        ".21.12....",
        ".2222222..",
        ".23333332.",
        ".2333E332.",
        ".23333332.",
        "..2233332.",
        "....23332.",
        ".....2331.",
        "......22..",
    ], (4.5, 4.5)),
    "cat": ([
        ".2...2...",
        ".21.12...",
        ".2222222.",
        ".23333332",
        ".23333332",
        ".2333E332",
        "..2333321",
        "...2222..",
    ], (4.5, 4.5)),
}


def _head_stamp(species, scale, which="side"):
    if which == "down":
        rows, (cx, cy) = HEAD_DOWN[species]
        grid, x0, y0, x1, y1 = rows, 0, 0, len(rows[0]) - 1, len(rows) - 1
    else:
        (x0, y0, x1, y1), (cx, cy) = HEAD_BOX[species]
        grid = directions.SIDE_MAPS[species]
    img = Image.new("L", ((x1 - x0 + 1) * scale, (y1 - y0 + 1) * scale), 0)
    d = ImageDraw.Draw(img)
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            t = _CODE.get(grid[y][x], 0)
            if t:
                d.rectangle([(x - x0) * scale, (y - y0) * scale, (x - x0 + 1) * scale - 1, (y - y0 + 1) * scale - 1], fill=t)
    return img, (cx - x0, cy - y0)


# ───────────────────────────── the fox ─────────────────────────────
# Side view, facing right. Standing, its head is about x16-23, y8-15 and its back at y16.

def _fox_head(s, cx, cy, tilt=0.0):
    """Head centred (cx, cy); tilt in degrees, positive = nose down."""
    c, sn = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))

    def at(x, y):
        return (cx + x * c - y * sn, cy + x * sn + y * c)

    # ears (behind the skull)
    for ex in (-2.3, 1.7):
        s.poly([at(ex - 1.2, -2.2), at(ex + 0.2, -6.0), at(ex + 1.4, -2.2)], "b")
        s.poly([at(ex - 0.3, -2.6), at(ex + 0.2, -4.4), at(ex + 0.7, -2.6)], "d")
    # snout
    s.poly([at(2.6, -0.6), at(7.4, 1.0), at(7.2, 2.2), at(2.6, 3.0)], "l")
    hx, hy = at(0, 0)
    s.rim(hx, hy, 4.2, 3.7, tilt)
    s.poly([at(2.6, -0.2), at(7.0, 1.1), at(6.9, 2.0), at(2.6, 2.6)], "l")
    nx, ny = at(7.1, 1.4)
    s.ell(nx, ny, 0.75, 0.75, "d")
    ex, ey = at(1.6, -0.6)
    s.ell(ex, ey, 0.62, 0.62, "E")


def _fox_tail(s, pts, width=3.2):
    s.limb(pts, width, "b")
    tx, ty = pts[-1]
    s.ell(tx, ty, width * 0.62, width * 0.62, "l")


def fox_sit():
    s = Study()
    _fox_tail(s, [(9.6, 24.4), (6.4, 24.6), (4.8, 23.2)], 2.8)
    s.leg([(20.4, 19.0), (20.6, 25.2)], 1.8)                 # far front leg
    s.rim(12.2, 22.0, 4.3, 3.9)                              # haunch
    s.limb([(13.0, 21.2), (18.0, 17.4)], 6.2, "b")            # back, sloping up to the shoulders
    s.limb([(14.0, 21.6), (18.2, 18.4)], 4.0, "l")            # chest and belly
    s.limb([(11.4, 25.3), (15.4, 25.3)], 1.6, "d")            # hind foot
    s.leg([(18.6, 19.0), (18.8, 25.2)], 2.0)                 # near front leg
    s.limb([(18.2, 16.8), (19.2, 14.2)], 4.0, "l")            # neck ruff
    s.head("fox", 19.6, 11.0, -4)
    return s


def fox_sniff():
    s = Study()
    _fox_tail(s, [(8.0, 17.2), (5.2, 15.6), (3.6, 13.6)], 2.8)
    s.leg([(11.4, 20.5), (10.8, 25.2)], 1.8)                 # far hind
    s.leg([(20.2, 21.2), (20.8, 25.2)], 1.8)                 # far front
    s.rim(14.4, 19.0, 7.4, 3.0, 9)                           # body, shoulders dipped
    s.leg([(9.6, 20.5), (9.0, 25.2)], 2.0)                   # near hind
    s.leg([(18.6, 21.2), (19.0, 25.2)], 2.0)                 # near front
    s.limb([(20.4, 19.4), (22.8, 20.6)], 3.8, "b")            # neck, reaching down
    s.head("fox", 23.4, 20.6, 40, "picture")
    return s


def fox_stretch():
    s = Study()
    _fox_tail(s, [(8.8, 16.0), (6.4, 13.4), (6.2, 10.6)], 2.8)
    s.leg([(11.0, 19.0), (11.4, 25.2)], 1.8)                 # far hind, straight
    s.limb([(19.4, 23.2), (25.6, 25.0)], 1.6, "d")            # far foreleg along the ground
    s.rim(10.4, 17.8, 3.8, 3.2)                              # rump, held high
    s.limb([(10.8, 18.0), (19.0, 22.0)], 5.4, "b")            # back sloping down to the shoulders
    s.limb([(11.8, 18.8), (18.8, 22.2)], 3.2, "l")
    s.leg([(9.0, 19.0), (9.4, 25.2)], 2.0)                   # near hind
    s.limb([(19.0, 24.0), (25.0, 25.4)], 1.8, "b")            # near foreleg along the ground
    s.limb([(19.4, 21.4), (21.0, 19.8)], 3.6, "l")            # neck
    s.head("fox", 21.8, 18.8, -6)
    return s


# ───────────────────────────── the cat ─────────────────────────────
# Smaller: standing, its head is about x15-22, y10-16 and its back at y17.

def _cat_head(s, cx, cy, tilt=0.0):
    c, sn = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))

    def at(x, y):
        return (cx + x * c - y * sn, cy + x * sn + y * c)

    for ex in (-2.0, 1.6):
        s.poly([at(ex - 1.1, -1.8), at(ex + 0.1, -4.6), at(ex + 1.3, -1.8)], "b")
        s.poly([at(ex - 0.3, -2.2), at(ex + 0.1, -3.4), at(ex + 0.6, -2.2)], "d")
    hx, hy = at(0, 0)
    s.rim(hx, hy, 3.9, 3.2, tilt)
    mx, my = at(3.6, 1.2)
    s.ell(mx, my, 0.7, 0.7, "d")                              # nose
    ex, ey = at(1.9, -0.5)
    s.ell(ex, ey, 0.62, 0.62, "E")


def cat_sit():
    s = Study()
    s.limb([(8.4, 24.9), (13.5, 25.4), (16.4, 25.4)], 1.6, "b")   # tail wrapped round its feet
    s.leg([(20.4, 19.6), (20.6, 25.2)], 1.6)
    s.rim(11.4, 22.0, 4.2, 3.9)                              # haunch
    s.limb([(12.6, 20.8), (17.8, 17.6)], 5.4, "b")
    s.limb([(13.4, 21.2), (17.8, 18.4)], 3.4, "l")
    s.limb([(10.6, 25.3), (14.4, 25.3)], 1.5, "d")
    s.leg([(18.8, 19.6), (19.0, 25.2)], 1.8)
    s.head("cat", 18.6, 13.6, -3)
    return s


def cat_sniff():
    s = Study()
    s.limb([(7.8, 18.6), (5.6, 17.0), (5.4, 14.0)], 1.7, "b")     # tail up, curious
    s.leg([(10.8, 20.5), (10.4, 25.2)], 1.7)
    s.leg([(19.0, 21.2), (19.6, 25.2)], 1.7)
    s.rim(13.4, 19.9, 6.8, 3.0, 8)
    s.leg([(9.0, 20.5), (8.6, 25.2)], 1.9)
    s.leg([(17.4, 21.4), (17.8, 25.2)], 1.9)
    s.limb([(18.8, 20.0), (20.8, 21.2)], 3.6, "b")
    s.head("cat", 21.6, 21.4, 34, "picture")
    return s


def cat_stretch():
    s = Study()
    s.limb([(7.6, 15.6), (5.6, 12.4), (6.4, 9.4)], 1.7, "b")      # tail up and over
    s.leg([(10.2, 18.5), (10.8, 25.2)], 1.7)
    s.limb([(18.4, 23.2), (24.8, 25.0)], 1.5, "d")
    s.rim(9.6, 17.4, 4.0, 3.5)
    s.limb([(10.0, 17.6), (18.0, 22.0)], 5.6, "b")
    s.limb([(11.0, 18.5), (17.8, 22.2)], 3.4, "l")
    s.leg([(8.4, 18.5), (8.8, 25.2)], 1.9)
    s.limb([(17.8, 24.0), (24.2, 25.4)], 1.8, "b")
    s.head("cat", 20.6, 19.4, -5)
    return s


HEAD_DRAW = {"fox": _fox_head, "cat": _cat_head}

POSES = {
    "fox": {"sit": fox_sit, "sniff": fox_sniff, "stretch": fox_stretch},
    "cat": {"sit": cat_sit, "sniff": cat_sniff, "stretch": cat_stretch},
}


def _standing(species, variant=0):
    return directions.make_daemon_facing(species, "right", variant)


def sheets(outdir, variant=0, ref_scale=8, pix_scale=8):
    """pose_refs.png: the reference pictures. pose_pixels.png: the standing sprite and
    the three sprites made from the pictures, at the same size, for comparing."""
    names = ["sit", "sniff", "stretch"]
    bg = (86, 128, 84)
    cw = N * ref_scale
    refs = Image.new("RGBA", (cw * len(names), cw * len(POSES)), bg + (255,))
    pix = Image.new("RGBA", (N * (len(names) + 1), N * len(POSES)), bg + (255,))
    for r, (species, poses) in enumerate(POSES.items()):
        ramp = animals.SPECIES[species][1][variant]
        st = _standing(species, variant)
        pix.paste(st, (0, r * N), st)
        for c, name in enumerate(names):
            study = poses[name]()
            refs.paste(study.reference(ramp, ref_scale, bg), (c * cw, r * cw))
            spr = study.sprite(ramp)
            pix.paste(spr, ((c + 1) * N, r * N), spr)
    refs.save(os.path.join(outdir, "pose_refs.png"))
    pix.resize((pix.width * pix_scale, pix.height * pix_scale), Image.NEAREST).save(os.path.join(outdir, "pose_pixels.png"))


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    sheets(out)
    print("saved pose_refs.png, pose_pixels.png in", out)
