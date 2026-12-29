"""The feathers Dozewood's trees are stuffed with: one that drifts out of a tree (assets/sprites/pillow/feather@3x.png) and the one in your
bag (assets/sprites/items/dz_feather.png). A curled plume of soft barbs, drawn large and brought down. No Blender: `python3 feather.py`."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "sprites")
N = 960


def plume(size, wide=.40, barbs=150, outline=0.0):
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(4)
    t = np.linspace(0, 1, 200)
    # the quill: up from the lower left, curling over to the right
    x = N * (.20 + .50 * t + .14 * np.sin(t * np.pi * .9) * -1 + .10 * t ** 3)
    y = N * (.90 - .84 * t + .10 * t ** 4)
    at = lambda k: (np.interp(k, t, x), np.interp(k, t, y))
    for far in (True, False):
        for k in np.linspace(.20, .985, barbs):
            px, py = at(k); qx, qy = at(min(1, k + .02)); ox, oy = at(max(0, k - .02))
            a = np.arctan2(qy - oy, qx - ox)
            if any(abs(k - g) < .022 for g in ((.52, .74) if far else (.44, .66))):      # (a split in the vane)
                continue
            w = N * wide * np.sin(np.pi * min(1, (k - .14) / .86) ** .75) ** .8 + N * .02
            side = -1 if far else 1
            w *= (.95 if far else .80) * r.uniform(.86, 1.06)
            lean = a + side * r.uniform(.72, .92)
            pts = [(px + np.cos(lean - side * .5 * s * s) * w * s, py + np.sin(lean - side * .5 * s * s) * w * s) for s in np.linspace(0, 1, 9)]
            v = r.uniform(-7, 7)
            c = np.array([226, 218, 240] if far else [255, 252, 248]) + v
            d.line(pts, fill=tuple(int(max(0, min(255, q))) for q in c) + (255,), width=int(N * .017), joint="curve")
    # loose down at its foot
    for _ in range(26):
        k = r.uniform(.14, .26); px, py = at(k); a = r.uniform(0, 2 * np.pi); w = N * r.uniform(.05, .11)
        d.line([(px, py), (px + np.cos(a) * w * .6, py + np.sin(a) * w * .5), (px + np.cos(a + .5) * w, py + np.sin(a + .5) * w)], fill=(240, 234, 247, 255), width=int(N * .012))
    d.line([at(k) for k in np.linspace(0, .93, 60)], fill=(214, 190, 176, 255), width=int(N * .020), joint="curve")
    if outline:
        a = im.getchannel("A").filter(ImageFilter.MaxFilter(2 * int(N * outline / 2) + 1)).filter(ImageFilter.GaussianBlur(N * .004))
        back = Image.new("RGBA", (N, N), (126, 108, 150, 255)); back.putalpha(a); back.alpha_composite(im); im = back
    return im.resize((size, size), Image.BOX)


if __name__ == "__main__":
    plume(30).save(os.path.join(OUT, "pillow", "feather@3x.png"))
    plume(24, outline=.05).save(os.path.join(OUT, "items", "dz_feather.png"))
