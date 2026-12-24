#!/usr/bin/env python3
"""Bake the engraved Ruin (tools/etchart/ruin.py) into assets/sprites/etch/ (`@3x`: three texels a game px), and the wards'
index data/ru_pieces_etch.json. Name pieces to bake only those ("atlas", "pieces", or a thing's name).

Run from anywhere:  python3 gates-of-elyra/tools/gen_ruin_etch.py [name ...]
"""
import json
import os
import sys
from multiprocessing import Pool

os.environ.setdefault("OMP_NUM_THREADS", "1")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "etchart"))
import ruin as art  # noqa: E402

OUT = os.path.join(HERE, "..", "assets", "sprites", "etch")


def save(im, name):
    im.save(os.path.join(OUT, name + "@3x.png"), optimize=True)
    print("wrote", name, im.size)


if __name__ == "__main__":
    want = sys.argv[1:]
    on = lambda n: not want or n in want
    os.makedirs(OUT, exist_ok=True)
    with Pool(os.cpu_count() or 2) as pool:
        if on("atlas"):
            save(art.atlas(pool), "halls")
        if on("pieces"):
            im, index = art.pieces(pool)
            save(im, "pieces")
            with open(os.path.join(HERE, "..", "data", "ru_pieces_etch.json"), "w") as f:
                json.dump({"frames": index, "reliefs": json.load(open(os.path.join(HERE, "..", "data", "ru_pieces.json")))["reliefs"]}, f, indent=1, sort_keys=True)
        names = [n for n in art.THINGS if on(n)]
        for n, im in zip(names, pool.imap(art.make, [art.THINGS[n] for n in names])):
            save(im, n)
