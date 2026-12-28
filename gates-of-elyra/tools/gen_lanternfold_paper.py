#!/usr/bin/env python3
"""Bake Lanternfold in CUT PAPER, lit from behind: assets/sprites/paper/*. Run from anywhere:

  python3 gates-of-elyra/tools/gen_lanternfold_paper.py [name ...]      (trees screen bits maps props; all of them if none)

The drawing engine is tools/paperart/sheets.py, the things tools/paperart/lanternfold.py. Tools only (numpy, scipy, Pillow)."""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np                                   # noqa: E402
from PIL import Image, ImageFilter                   # noqa: E402
from paperart import lanternfold as L                # noqa: E402

ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "assets", "sprites", "paper")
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


def main():
    want = sys.argv[1:] or ["trees", "props", "bits", "screen", "maps"]
    os.makedirs(OUT, exist_ok=True)
    if "maps" in want:
        L.light(json.load(open(SPEC))).save(f"{OUT}/light.png", optimize=True)
        L.ground_tile().save(f"{OUT}/ground.png", optimize=True)
    if "screen" in want:
        L.screen().save(f"{OUT}/screen@3x.png")
    if {"trees", "props", "bits"} & set(want):       # (the shadows are made from all of them)
        with ProcessPoolExecutor(4) as pool:
            all_ = list(pool.map(_tree, L.TREES)) + list(pool.map(_prop, L.PROPS))
            bits = list(pool.map(_bit, L.BITS))
        sheet, at = shelve([(n, im) for n, im, _ in bits], 420)
        sheet.save(f"{OUT}/bits@3x.png", optimize=True)
        # every shape once more, small and soft and only its outline, for the shadow it throws along the ground
        small = []
        for n, im, _ in all_ + bits:
            a = Image.new("L", (im.width + 12, im.height + 12))
            a.paste(im.getchannel("A"), (6, 6))
            a = a.filter(ImageFilter.GaussianBlur(1.6)).resize(((im.width + 12) // 3, (im.height + 12) // 3), Image.BOX)
            small.append((n, Image.merge("RGBA", [Image.new("L", a.size, 255)] * 3 + [a])))
        shades, where = shelve(small, 512)
        shades.save(f"{OUT}/shadows.png", optimize=True)
        json.dump({"_comment": "tools/gen_lanternfold_paper.py: where each picture is in bits@3x.png (texels) and in shadows.png (px, with a 2 px margin; foot: px of picture below the ground).",
                   "bits": at, "shadows": where, "foot": {n: f for n, _, f in all_ + bits}}, open(os.path.join(ROOT, "data", "lf_paper.json"), "w"))


if __name__ == "__main__":
    main()
