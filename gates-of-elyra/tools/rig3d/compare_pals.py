#!/usr/bin/env python3
"""Pictures of an animal's baked sheets beside today's, for looking at a bake (docs/3d-character-rigs-plan.md).

    python3 gates-of-elyra/tools/rig3d/compare_pals.py fox <baked_dir> <out_dir> [vale.png]

<baked_dir> holds <kind>_<v>.png from bake_pals.py --out; today's are the game's own (assets/pals/), as committed in
git's HEAD, so a run after --install still compares with what was there before. Writes, at 3x (a 1920x1080 screen):
  <kind>_compare.png   every coat: today's sheet above the new one (the trot, then the idle's first four frames)
  <kind>_trot.gif, <kind>_idle.gif   the five facings moving, today's row above the new
  <kind>_in_world.png  both standing on a screenshot of a world, if one is given (tests/shot_world.gd)
"""

import io
import json
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))
S = 3
GRASS = (150, 178, 118, 255)
INK = (40, 44, 36, 255)


def font(size):
    for f in ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "C:/Windows/Fonts/segoeui.ttf"):
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def today(rel):
    """The committed sheet (git HEAD), or the file on disk if git can't say."""
    try:
        data = subprocess.run(["git", "show", "HEAD:gates-of-elyra/" + rel], cwd=GAME, capture_output=True,
                              check=True).stdout
        return Image.open(io.BytesIO(data)).convert("RGBA")
    except (subprocess.CalledProcessError, OSError):
        return Image.open(os.path.join(GAME, rel)).convert("RGBA")


def cell(sheet, r, c, size):
    return sheet.crop((c * size, r * size, (c + 1) * size, (r + 1) * size))


def big(im):
    return im.resize((im.width * S, im.height * S), Image.NEAREST)


def main(kind_name, baked, out, vale=None):
    kind = json.load(open(os.path.join(GAME, "data", "rig3d", kind_name + ".json")))
    size = int(kind["cell"])
    rows = len(kind["facings"])
    moves = int(kind["columns"][0][1])
    os.makedirs(out, exist_ok=True)
    pairs = []
    for v, variant in enumerate(kind["variants"]):
        rel = kind["out"] % v
        pairs.append((variant.get("name", str(v)), today(rel), Image.open(os.path.join(baked, os.path.basename(rel)))
                      .convert("RGBA")))

    # The sheets, every coat.
    cols = moves + 4
    label_w, gap = 130, 10
    h = sum(2 * (rows * size * S + gap) + 30 for _ in pairs) + 50
    canvas = Image.new("RGBA", (label_w + cols * size * S + gap, h), GRASS)
    d = ImageDraw.Draw(canvas)
    d.text((10, 10), "%s: today's sheet above the one baked from the 3D model (the trot, then the idle)" % kind_name,
           font=font(20), fill=INK)
    y = 50
    for name, old, new in pairs:
        d.text((10, y), name, font=font(18), fill=INK)
        y += 26
        for label, sheet in (("today", old), ("3D", new)):
            d.text((10, y + 8), label, font=font(16), fill=INK)
            canvas.alpha_composite(big(sheet.crop((0, 0, cols * size, rows * size))), (label_w, y))
            y += rows * size * S + gap
    canvas.save(os.path.join(out, kind_name + "_compare.png"))

    # Moving, the first coat.
    _, old, new = pairs[0]
    for anim, start, n, ms in (("trot", 0, moves, 100), ("idle", moves, int(kind["columns"][1][1]), 200)):
        frames = []
        for i in range(n):
            fr = Image.new("RGBA", (rows * size, 2 * size), GRASS)
            for r in range(rows):
                fr.alpha_composite(cell(old, r, start + i, size), (r * size, 0))
                fr.alpha_composite(cell(new, r, start + i, size), (r * size, size))
            frames.append(big(fr).convert("RGB"))
        frames[0].save(os.path.join(out, "%s_%s.gif" % (kind_name, anim)), save_all=True,
                       append_images=frames[1:], duration=ms, loop=0)

    # In a world: standing (the idle's first frame), facing right and down.
    if vale:
        world = Image.open(vale).convert("RGBA")
        crop = world.crop((760, 120, 1520, 620))
        dw = ImageDraw.Draw(crop)
        for k, (label, sheet) in enumerate((("today", old), ("3D", new))):
            x = 220 + k * 260
            for j, r in enumerate((2, 0)):
                crop.alpha_composite(big(cell(sheet, r, moves, size)), (x + j * 110, 200))
            dw.rectangle((x - 6, 300, x + 200, 326), fill=(50, 50, 60, 210))
            dw.text((x, 304), label, font=font(16), fill=(240, 240, 240, 255))
        crop.save(os.path.join(out, kind_name + "_in_world.png"))
    print("wrote", out)


if __name__ == "__main__":
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(2)
    main(*sys.argv[1:5])
