#!/usr/bin/env python3
"""Redraws the townspeople's baked sheets (tests/bake_npc_sheets.gd) with 64 colours each: you can't see it (Soft is flat
colours and the blends along their edges), and it halves what the Bazaar's art adds to the download. The game still holds
them as ordinary pictures.

    python3 tools/rig3d/fewer_colours.py [folder]        (needs Pillow)
"""
import pathlib
import sys

import numpy as np
from PIL import Image

FOLDER = pathlib.Path(__file__).parents[2] / "assets/sprites/rig_baked"

files = sorted(pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else FOLDER).glob("*.png"))
before = sum(f.stat().st_size for f in files)
for f in files:
    img = Image.open(f)
    if img.mode == "P":
        continue        # done already
    a = np.array(img.convert("RGBA"))
    a[a[..., 3] == 0] = 0
    Image.fromarray(a).quantize(64, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).save(f, optimize=True)
print(f"{len(files)} sheets: {before / 1e6:.1f} MB, now {sum(f.stat().st_size for f in files) / 1e6:.1f} MB")
