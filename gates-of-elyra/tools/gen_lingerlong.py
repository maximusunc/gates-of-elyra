#!/usr/bin/env python3
"""Bake Lingerlong's SMOOTH art (tools/softart/lingerlong.py) into game assets.

Like Bobbledown's baker, this is not pixel art: images are supersampled, anti-aliased and saved at twice
the world resolution ("@2x"; the client draws an @2x image at half size with linear filtering). Every
standing sprite carries a soft mirror reflection baked below its foot line (the plaza's floor is
polished); how far the foot line sits above the image's bottom edge is written to data/ll_details.json.

Writes, each with a .import sidecar:

  assets/sprites/ll_<thing>@2x.png                  tall, y-sorted sprites (palms as trunk + canopy, the
                                                    great palm, columns, the arch and its two doorway views,
                                                    busts and their plinth, lamps, the parasol, the fountain)
  assets/sprites/ll_<prop>_{base,tint,gloss}@2x.png low props (tint is grayscale, x the instance colour;
                                                    gloss is untinted and sits on top)
  assets/sprites/ll_{marble,caustics,clouds}.png    tileable shader textures (NOT @2x)
  data/ll_details.json                              per sprite: foot, w, h (world px) and, for props, layers

and, for living there (docs/worlds/lingerlong.md; target "life" makes only these):

  assets/sprites/ll_reserved.png, ll_cake_slice.png the saved seat's card and the birthday slice (daily finds), 1x
  assets/sprites/ll_cake_table@2x.png, ll_balloon@2x.png   the birthday's table and a balloon (the world director)
  assets/sprites/items/ll_*.png                     the world's item icons (and the Use button's card)

ll_details.json is keyed by file name without "@2x.png" (props by their bare name, e.g. "ll_bench", whose
files are ll_bench_<layer>@2x.png). `w` and `h` are the whole image in world px (half its pixel size); `foot`
is world px from the image's bottom edge up to the foot line, where the thing meets the floor. The fountain's
two images instead put that line through the fountain's CENTRE ("anchor": "center"), so both draw at the
fountain's centre point; the top is drawn y-sorted over the basin.

Requires Pillow + numpy (tools-only). After regenerating, run `godot --headless --path gates-of-elyra --import`.
Run from anywhere:  python3 gates-of-elyra/tools/gen_lingerlong.py   (optionally: sprites | props | textures)
"""

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "softart"))
sys.path.insert(0, HERE)

import lingerlong as art  # noqa: E402
import lounge  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))
SPRITES = os.path.join(ROOT, "assets", "sprites")
ITEMS = os.path.join(SPRITES, "items")
DETAILS = os.path.join(ROOT, "data", "ll_details.json")


def _save(img, name, folder=SPRITES):
    path = os.path.join(folder, name)
    img.save(path, optimize=True)
    rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel)


def _entry(img, foot):
    return {"foot": foot, "w": img.width // 2, "h": img.height // 2}


def export_all(only=None):
    os.makedirs(SPRITES, exist_ok=True)
    details = {}
    if os.path.exists(DETAILS):
        with open(DETAILS) as f:
            details = json.load(f)
    if only in (None, "sprites"):
        for stem, (img, foot) in art.tall_sprites().items():
            _save(img, stem + "@2x.png")
            details[stem] = _entry(img, foot)
        details["ll_fountain_base"]["anchor"] = "center"
        details["ll_fountain_top"]["anchor"] = "center"
        # where the light sits, in world px above the foot line (for the world's prop lights)
        for stem in ("ll_lamp", "ll_lamp_lit"):
            details[stem]["light_y"] = art.LAMP_LIGHT_Y
        details["ll_arch"]["door"] = {"w": art.ARCH_DOOR_W, "h": art.ARCH_DOOR_H}
    if only in (None, "props"):
        for name in art.PROPS:
            base, tint, gloss, layers = art.make_prop(name)
            _save(base, "ll_%s_base@2x.png" % name)
            if tint is not None:
                _save(tint, "ll_%s_tint@2x.png" % name)
            if gloss is not None:
                _save(gloss, "ll_%s_gloss@2x.png" % name)
            details["ll_" + name] = dict(_entry(base, art.FOOT_PROP // 2), layers=layers)
        details["ll_table_set"]["light_y"] = art.TABLE_LIGHT_Y
    if only in (None, "lounge"):
        for stem, (img, foot) in lounge.tall_sprites().items():
            _save(img, stem + "@2x.png")
            details[stem] = _entry(img, foot)
        for name in lounge.PROPS:
            base, tint, gloss, layers = lounge.make_prop(name)
            _save(base, "ll_%s_base@2x.png" % name)
            if tint is not None:
                _save(tint, "ll_%s_tint@2x.png" % name)
            if gloss is not None:
                _save(gloss, "ll_%s_gloss@2x.png" % name)
            details["ll_" + name] = dict(_entry(base, art.FOOT_PROP // 2), layers=layers)
        _save(lounge.tex_wood(), "ll_wood.png")
        img = lounge.easel_piece()
        _save(img, "ll_easel@2x.png")
        details["ll_easel"] = _entry(img, lounge.FOOT_M // 2)
        img = lounge.painting_view("lounge")
        _save(img, "ll_painting_lounge@2x.png")
        details["ll_painting_lounge"] = _entry(img, lounge.FOOT_M // 2)
        img = lounge.painting_view("midnight")
        _save(img, "ll_painting_midnight@2x.png")
        details["ll_painting_midnight"] = _entry(img, lounge.FOOT_M // 2)
        x0, y0, x1, y1 = lounge.PAINT_CANVAS
        foot = (lounge.WALL_CAP + lounge.WALL_FACE) // 2
        details["ll_wall_painting"]["canvas"] = {"x": x0 // 2 - lounge.WALL_W // 4, "y": y0 // 2 - foot,
                                                 "w": (x1 - x0) // 2, "h": (y1 - y0) // 2}
    if only in (None, "life"):
        _save(art.reserved_card(), "ll_reserved.png")
        _save(art.cake_slice_find(), "ll_cake_slice.png")
        img = art.cake_table()
        _save(img, "ll_cake_table@2x.png")
        details["ll_cake_table"] = _entry(img, art.CAKE_TABLE_FOOT)
        _save(art.balloon(), "ll_balloon@2x.png")
        os.makedirs(ITEMS, exist_ok=True)
        for key in art.ITEM_ICONS:
            _save(art.item_icon(key), "%s.png" % key, ITEMS)
    if only in (None, "textures"):
        _save(art.tex_marble(), "ll_marble.png")
        _save(art.tex_caustics(), "ll_caustics.png")
        _save(art.tex_clouds(), "ll_clouds.png")
    with open(DETAILS, "w") as f:
        json.dump(dict(sorted(details.items())), f, indent="\t")
        f.write("\n")
    print("wrote", os.path.relpath(DETAILS, ROOT))


if __name__ == "__main__":
    export_all(sys.argv[1] if len(sys.argv) > 1 else None)
