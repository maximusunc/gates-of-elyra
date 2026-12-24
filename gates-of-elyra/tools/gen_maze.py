#!/usr/bin/env python3
"""Bake the Maze's small pictures (tools/pixelart/maze.py) into assets/sprites/items/, each with its .import sidecar: the clippings
(an item), and the Use button's twine and paw. The world itself is embroidered: gen_maze_thread.py.

Run from anywhere:  python3 gates-of-elyra/tools/gen_maze.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import maze as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

if __name__ == "__main__":
    for key, make in list(art.ITEMS.items()) + list(art.ICONS.items()):
        rel = "assets/sprites/items/%s.png" % key
        path = os.path.join(HERE, "..", rel)
        make().save(path, optimize=True)
        with open(path + ".import", "w") as f:
            f.write(import_text("res://" + rel))
        print("wrote", rel)
