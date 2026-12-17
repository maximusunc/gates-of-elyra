#!/usr/bin/env python3
"""Bake KEEPING THE SANCTUARY's pixel art (tools/pixelart/ruin.py) into game assets (docs/worlds/the-ruin.md).

Writes, each with a .import sidecar (lossless, nearest-friendly, the same recipe as the other bakers):

  assets/sprites/ru_sconce.png                   a wall sconce: cold, burning low, burning
  assets/sprites/ru_lily.png                     a grove-lily: closed, half open, open, picked
  assets/sprites/ru_tally.png, ru_bench.png, ru_seat_stone.png   the Wardens' tally stone, its bench, a fallen stone
  assets/sprites/items/ru_charcoal.png, ru_rubbing.png, ru_grove_lily.png   the Ruin's three items
  assets/sprites/items/ru_flame.png              the Use button's picture for sending the flame
  assets/sprites/ru_halls.png                    the buried halls' ground atlas: floors, wall tops, wall faces (ru_stone.gdshader)
  assets/sprites/ru_pieces.png + data/ru_pieces.json   the wards and the story in stone, drawn by RuinArt
  assets/sprites/ru_pillar*.png, ru_statue.png, ru_urn.png, ru_rubble_*.png,
  assets/sprites/ru_block_*, ru_heap_*, ru_slab, ru_drums, ru_wallfall   more of the halls' standing things (tree kinds)
  assets/sprites/ru_prop_<type>_base.png        the Ruin's props (the facade, the steps, rubble, a basin...)

Prefix ru_, so it edits no shared art. The Ruin's director (mechanics/worlds/the-ruin.gd) draws them itself. Requires
Pillow (tools-only); the PNGs are committed. After regenerating run `godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_the_ruin.py [--preview out.png]
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import ruin as art  # noqa: E402
import ruin_halls as halls  # noqa: E402
import vale  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))


def _save(img, rel):
    path = os.path.join(ROOT, rel)
    img.save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel)


def export_halls():
    _save(halls.atlas(), "assets/sprites/ru_halls.png")
    sheet, index = halls.pieces_atlas()
    _save(sheet, "assets/sprites/ru_pieces.png")
    import json
    with open(os.path.join(ROOT, "data", "ru_pieces.json"), "w") as f:
        json.dump({"frames": index, "reliefs": halls.MURALS}, f, indent=1, sort_keys=True)
        f.write("\n")
    print("wrote data/ru_pieces.json")
    standing = {
        "ru_pillar": halls.pillar(1), "ru_pillar_broken": halls.pillar(2, broken=True),
        "ru_statue": halls.statue(3), "ru_urn": halls.urn(4),
        "ru_rubble_a": halls.rubble(5), "ru_rubble_b": halls.rubble(6, w=34, h=24, n=5),
        "ru_rubble_c": halls.rubble(7, w=46, h=30, n=9),
        "ru_block_a": halls.big_block(31), "ru_block_b": halls.big_block(32),
        "ru_heap_a": halls.big_heap(33), "ru_heap_b": halls.big_heap(34),
        "ru_slab": halls.ceiling_slab(35), "ru_drums": halls.column_drums(36), "ru_wallfall": halls.wall_fall(37),
    }
    standing["ru_proc_stone"] = halls.proc_stone()
    for name, img in standing.items():
        _save(img, "assets/sprites/%s.png" % name)
    props = {
        "roots": halls.roots_flat(8), "stairs": halls.steps(9), "mushrooms": vale.p_mushrooms(),
        "wildflowers": vale.p_wildflowers(), "basin": halls.basin(10), "log": halls.beam(11),
        "rubble_pile": halls.rubble(12, w=48, h=32, n=10), "rubble_heap": halls.rubble_heap(13),
        "broken_pillar": halls.toppled_pillar(14), "crystal": halls.crystal(15), "facade": halls.facade(16),
        "carving": halls.lintel(17),
    }
    for name, img in props.items():
        _save(img, "assets/sprites/ru_prop_%s_base.png" % name)


def export_all():
    export_halls()
    _save(art.sconce_atlas(), "assets/sprites/ru_sconce.png")
    _save(art.lily_atlas(), "assets/sprites/ru_lily.png")
    for name, make in art.PROPS.items():
        _save(make(), "assets/sprites/%s.png" % name)
    os.makedirs(os.path.join(ROOT, "assets", "sprites", "items"), exist_ok=True)
    for key, make in list(art.ITEMS.items()) + list(art.ICONS.items()):
        _save(make(), "assets/sprites/items/%s.png" % key)


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--preview":
        art.preview(sys.argv[2])
    else:
        export_all()
