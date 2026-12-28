#!/usr/bin/env python3
"""Bake Lanternfold in CUT PAPER, lit from behind: assets/sprites/paper/*. Run from anywhere:

  python3 gates-of-elyra/tools/gen_lanternfold_paper.py [name ...]      (trees props more screen bits maps cast; all of them if none)

The drawing engine is tools/paperart/sheets.py, the things tools/paperart/lanternfold.py. Tools only (numpy, scipy, Pillow)."""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np                                   # noqa: E402
from PIL import Image, ImageFilter                   # noqa: E402
from paperart import cast as C                       # noqa: E402
from paperart import lanternfold as L                # noqa: E402

ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "assets", "sprites", "paper")
STANDS = os.path.join(HERE, "paperart", "lanternfold_stands.json")      # everything standing there (paperart/README.md)
SPEC = os.path.join(ROOT, "tests", "world_fixtures", "lanternfold.json")


def _tree(n):
    trunk, crown = L.tree(n)
    a, b = trunk.image(), crown.image()
    a.save(f"{OUT}/{n}_trunk@3x.png", optimize=True)
    b.save(f"{OUT}/{n}_canopy@3x.png", optimize=True)
    a.alpha_composite(b)
    return n, a, L.FOOT


def _prop(n):
    im = L.PROPS[n]().image()
    im.save(f"{OUT}/prop_{n}@3x.png", optimize=True)
    return n, im, 8


def _more(n):
    L.MORE[n]().image().save(f"{OUT}/{n}@3x.png", optimize=True)


def _bit(n):
    return n, L.bit(n).image(), 5


def shelve(items, width):
    """Pack pictures in rows: [(name, image)] -> sheet, { name: [x, y, w, h] }."""
    x = y = row = 0
    at = {}
    for n, im in items:
        if x + im.width + 2 > width:
            x, y, row = 0, y + row + 2, 0
        at[n] = [x, y, im.width, im.height]
        x += im.width + 2
        row = max(row, im.height)
    sheet = Image.new("RGBA", (width, y + row))
    for n, im in items:
        sheet.paste(im, tuple(at[n][:2]))
    return sheet, at


def _where(v):
    """As Godot rounds it (roundi)."""
    return int(np.floor(abs(v) + .5)) * (1 if v >= 0 else -1)


def _through(n):
    path = f"{OUT}/{n}_canopy@3x.png"
    if os.path.exists(path):
        im = Image.open(f"{OUT}/{n}_trunk@3x.png")
        im.alpha_composite(Image.open(path))
        foot = L.FOOT
    else:
        im = Image.open(f"{OUT}/prop_{n}@3x.png")
        foot = 8
    return n, C.through(im, n, foot), im.width / 3, im.height / 3 - foot


def cast():
    """The lantern's light, and everything in its way."""
    spec = json.load(open(SPEC))
    index = json.load(open(INDEX))
    stands = json.load(open(STANDS))
    bits = L.scatter(spec)
    sheet = Image.open(f"{OUT}/bits@3x.png")
    with ProcessPoolExecutor(4) as pool:
        got = list(pool.map(_through, sorted({s[0] for s in stands} - {"lf_great_lantern"})))
    pics = {n: t for n, t, _, _ in got}
    size = {n: (w, h) for n, _, w, h in got}
    for n in L.BITS:
        if not n.startswith("scrap"):
            x, y, w, h = index["bits"][n]
            pics[n] = C.through(sheet.crop((x, y, x + w, y + h)), n, 5)
    b = spec["buildings"][0]
    lamp = C.Lamp(b["lantern"], stands + bits, pics)
    x0, y0 = spec["bounds"]["min"]
    x1, y1 = spec["bounds"]["max"]
    vis = lamp.ground(x0, y0, x1, y1, wall=(0, b["rect"][1] + b["rect"][3], 250))
    g = np.random.default_rng(3).uniform(-.5, .5, vis.shape[:2])[..., None]
    Image.fromarray(np.clip(vis * 255 + .5 + g, 0, 255).astype(np.uint8), "RGB").save(f"{OUT}/vis.png", optimize=True)
    own = [i for i, t in enumerate(lamp.things) if t[0] in size]
    across = 32
    tiles = np.ones(((len(own) // across + 1) * C.TH, across * C.TW, 3))
    at = {}
    for k, i in enumerate(own):
        n, x, y = lamp.things[i]
        r, c = k // across * C.TH, k % across * C.TW
        t = lamp.tile(i, *size[n])
        if n in ("lf_moon", "lf_cart"):                  # (you're meant to find these: thin paper, and not lost in a shadow)
            t = 1 - (1 - t) * .5
        tiles[r:r + C.TH, c:c + C.TW] = t
        at["%d,%d" % (_where(x), _where(y))] = [k % across, k // across]
    Image.fromarray((np.clip(tiles, 0, 1) * 255 + .5).astype(np.uint8), "RGB").save(f"{OUT}/tiles.png", optimize=True)
    index["tiles"] = at
    index["scatter"] = bits
    json.dump(index, open(INDEX, "w"))


INDEX = os.path.join(ROOT, "data", "lf_paper.json")


def main():
    want = sys.argv[1:] or ["trees", "props", "more", "bits", "screen", "maps", "cast"]
    os.makedirs(OUT, exist_ok=True)
    if "maps" in want:
        L.ramp().save(f"{OUT}/ramp.png")
        L.drum().save(f"{OUT}/drum.png", optimize=True)
        L.ground_tile().save(f"{OUT}/ground.png", optimize=True)
    if "screen" in want:
        L.screen().save(f"{OUT}/screen@3x.png")
    with ProcessPoolExecutor(4) as pool:
        if "trees" in want:
            list(pool.map(_tree, L.TREES))
        if "props" in want:
            list(pool.map(_prop, L.PROPS))
        if "more" in want:
            list(pool.map(_more, L.MORE))
            L.mote().save(f"{OUT}/mote@3x.png", optimize=True)
            L.portal_light().save(f"{OUT}/portal_ring@3x.png", optimize=True)
            L.portal_swirl().save(f"{OUT}/portal_swirl@3x.png", optimize=True)
            L.offcut().image().save(os.path.join(ROOT, "assets", "sprites", "pickup_lf_offcut@3x.png"), optimize=True)
        if "bits" in want:
            sheet, at = shelve([(n, im) for n, im, _ in pool.map(_bit, L.BITS)], 420)
            sheet.save(f"{OUT}/bits@3x.png", optimize=True)
            json.dump({"_comment": "tools/gen_lanternfold_paper.py: where each small picture is in bits@3x.png (texels), where they all stand (scatter), and each standing thing's tile in tiles.png.", "bits": at}, open(INDEX, "w"))
    if "cast" in want or "bits" in want:
        cast()


if __name__ == "__main__":
    main()
