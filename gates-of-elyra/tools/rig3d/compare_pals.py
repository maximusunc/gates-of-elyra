#!/usr/bin/env python3
"""Pictures of an animal's baked sheets beside today's, for looking at a bake (docs/3d-character-rigs-plan.md).

    python3 gates-of-elyra/tools/rig3d/compare_pals.py fox <baked_dir> <out_dir> [vale.png]

<baked_dir> holds <kind>_<v>.png from bake_pals.py --out; today's are the game's own (assets/pals/), as committed in
git's HEAD, so a run after --install still compares with what was there before. A new sheet may have more pixels to
the game pixel ("density") and a wider cell; both are drawn at the same size in the world. Writes, at 6x the game's
size (twice what a 1920x1080 screen shows, so every pixel comes out even), but the last at 3x, as that screen shows it:
  <kind>_compare.png   every coat: today's sheet above the new one (half the trot, then two frames of the idle)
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
S = 6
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


class Sheet:
    """One sheet: its picture, its cell in sheet pixels, and its sheet pixels per game pixel."""

    def __init__(self, image, cell, density):
        self.image, self.cell, self.density = image, cell, density

    def at(self, r, c, scale=S):
        """One cell at `scale` screen pixels per game pixel, on a tile as wide as WIDE. Where a sheet pixel isn't a
        whole number of screen pixels (2 to the game pixel on a 3x screen), its edge pixels are blended, so none
        comes out fatter than another."""
        w, h = self.cell
        im = self.image.crop((c * w, r * h, (c + 1) * w, (r + 1) * h)).resize((w * scale, h * scale), Image.NEAREST)
        if self.density > 1:
            im = im.convert("RGBa").resize((w * scale // self.density, h * scale // self.density), Image.BOX)
            im = im.convert("RGBA")
        tile = Image.new("RGBA", (WIDE[0] * scale, WIDE[1] * scale))
        tile.paste(im, ((tile.width - im.width) // 2, tile.height - im.height))
        return tile


WIDE = (40, 32)     # a tile, in game pixels


def main(kind_name, baked, out, vale=None):
    kind = json.load(open(os.path.join(GAME, "data", "rig3d", kind_name + ".json")))
    global WIDE
    WIDE = tuple(kind["cell"])
    density = int(kind.get("density", 1))
    rows = len(kind["facings"])
    moves = int(kind["columns"][0][1])
    os.makedirs(out, exist_ok=True)
    pairs = []
    for v, variant in enumerate(kind["variants"]):
        rel = kind["out"] % v
        new = Image.open(os.path.join(baked, os.path.basename(rel))).convert("RGBA")
        was = today(rel)
        old_cell, old_density = (32, 32), 1        # the hand-drawn layout...
        if was.size == new.size:                   # ...or the committed sheet is itself a bake
            old_cell, old_density = (WIDE[0] * density, WIDE[1] * density), density
        pairs.append((variant.get("name", str(v)), Sheet(was, old_cell, old_density),
                      Sheet(new, (WIDE[0] * density, WIDE[1] * density), density)))
    tw, th = WIDE[0] * S, WIDE[1] * S

    # The sheets, every coat.
    picks = [0, 1, 2, 3, moves, moves + 4]
    label_w, gap = 130, 10
    h = sum(2 * (rows * th + gap) + 30 for _ in pairs) + 50
    canvas = Image.new("RGBA", (label_w + len(picks) * tw + gap, h), GRASS)
    d = ImageDraw.Draw(canvas)
    d.text((10, 10), "%s: today's sheet above the one baked from the 3D model (half the trot, then the idle)" % kind_name,
           font=font(20), fill=INK)
    y = 50
    for name, old, new in pairs:
        d.text((10, y), name, font=font(18), fill=INK)
        y += 26
        for label, sheet in (("today", old), ("3D", new)):
            d.text((10, y + 8), label, font=font(16), fill=INK)
            for r in range(rows):
                for j, c in enumerate(picks):
                    canvas.alpha_composite(sheet.at(r, c), (label_w + j * tw, y + r * th))
            y += rows * th + gap
    canvas.save(os.path.join(out, kind_name + "_compare.png"))

    # Moving, the first coat.
    _, old, new = pairs[0]
    for anim, start, n, ms in (("trot", 0, moves, 100), ("idle", moves, int(kind["columns"][1][1]), 200)):
        frames = []
        for i in range(n):
            fr = Image.new("RGBA", (rows * tw, 2 * th), GRASS)
            for r in range(rows):
                fr.alpha_composite(old.at(r, start + i), (r * tw, 0))
                fr.alpha_composite(new.at(r, start + i), (r * tw, th))
            frames.append(fr.convert("RGB"))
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
                crop.alpha_composite(sheet.at(r, moves, 3), (x - 12 + j * 110, 200))
            dw.rectangle((x - 6, 300, x + 200, 326), fill=(50, 50, 60, 210))
            dw.text((x, 304), label, font=font(16), fill=(240, 240, 240, 255))
        crop.save(os.path.join(out, kind_name + "_in_world.png"))
    print("wrote", out)


if __name__ == "__main__":
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(2)
    main(*sys.argv[1:5])
