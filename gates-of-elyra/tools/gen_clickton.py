#!/usr/bin/env python3
"""Bake CLICKTON's brick art (tools/brickart/bricks.py) into game assets. Everything is built of studs.

Writes, each with a .import sidecar:

  assets/sprites/ck_terrain.png                      the baseplate the ground is made of (5 kinds side by side)
  assets/sprites/ck_details.png + data/ck_details.json   loose bricks lying about
  assets/sprites/ck_{wall,roof,slope,plate_stud,plate_flat,plate_road,rainbow_brick}.png
                                                     greyscale tiles the client tints per building / plate
  assets/sprites/ck_tree_<variant>_{trunk,canopy}.png, ck_great_<variant>_{trunk,canopy}.png
  assets/sprites/prop_brick_<name>_{base,tint}.png   props

Requires Pillow (tools-only). After regenerating run `godot --headless --path gates-of-elyra --import`.
Run from anywhere:  python3 gates-of-elyra/tools/gen_clickton.py
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "brickart"))
sys.path.insert(0, HERE)

import bricks as art  # noqa: E402
import clickton_living as living  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))
SPRITES = os.path.join(ROOT, "assets", "sprites")


def _save(img, rel):
    path = os.path.join(ROOT, rel)
    img.save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel)


def export_all():
    os.makedirs(SPRITES, exist_ok=True)
    _save(art.terrain_atlas(), "assets/sprites/ck_terrain.png")
    atlas, index = art.detail_atlas()
    _save(atlas, "assets/sprites/ck_details.png")
    with open(os.path.join(ROOT, "data", "ck_details.json"), "w") as f:
        f.write("{\n" + ",\n".join('\t"%s": %s' % (k, json.dumps(v)) for k, v in index.items()) + "\n}\n")
    _save(art.wall_tile(), "assets/sprites/ck_wall.png")
    _save(art.stud_tile(32), "assets/sprites/ck_roof.png")
    _save(art.roof_slope_tile(), "assets/sprites/ck_slope.png")
    _save(art.stud_tile(32), "assets/sprites/ck_plate_stud.png")
    _save(art.stud_tile(32, flat=True), "assets/sprites/ck_plate_flat.png")
    _save(art.road_tile(), "assets/sprites/ck_plate_road.png")
    _save(art.rainbow_brick(), "assets/sprites/ck_rainbow_brick.png")
    for v in art.TREE_VARIANTS:
        trunk, canopy = art.make_tree(v)
        _save(trunk, "assets/sprites/ck_tree_%s_trunk.png" % v)
        _save(canopy, "assets/sprites/ck_tree_%s_canopy.png" % v)
    for v in ("green", "autumn"):
        trunk, canopy = art.make_tree(v, great=True)
        _save(trunk, "assets/sprites/ck_great_%s_trunk.png" % v)
        _save(canopy, "assets/sprites/ck_great_%s_canopy.png" % v)
    for name in art.PROPS:
        base, tint = art.make_prop(name)
        _save(base, "assets/sprites/prop_%s_base.png" % name)
        if tint is not None:
            _save(tint, "assets/sprites/prop_%s_tint.png" % name)


# ── LIVING IN CLICKTON (docs/worlds/clickton.md) ─────────────────────────────────────────────────────
HARBOUR_COLS = 57      # the Harbour Wall's length in single bricks (tools/gen_clickton_world.py reads data/ck_models.json)


def export_living():
    """The Lot's model atlases (+ data/ck_models.json), its props, the Harbour Wall, the Pick-a-Brick counter, the carried
    brick. All are drawn by the client as Sprite2Ds in the depth-sorted layer, so they're named ck_*, not prop_*."""
    models = []
    for f in living.MODELS:
        atlas, idx = living.model_atlas(f())
        rel = "assets/sprites/ck_model_%s.png" % idx["key"]
        _save(atlas, rel)
        idx["atlas"] = "res://" + rel
        models.append(idx)
    for name, model in (("ck_plan", living.prop_plan()), ("ck_brick_bin", living.prop_brick_bin()),
                        ("ck_pick_counter", living.pick_counter())):
        _save(art.with_shadow(art.render(model), model), "assets/sprites/%s.png" % name)
    _save(living.harbour_wall(HARBOUR_COLS), "assets/sprites/ck_harbour_wall.png")
    _save(living.carried_brick(), "assets/sprites/ck_carried_brick.png")
    index = {"models": models, "harbour": {"cols": HARBOUR_COLS, "rows": living.WALL_ROWS, "stud": living.W,
             "course": 3 * living.PL, "foot": living.FOOT, "pad": 2},
             "pick": [{"name": n, "color": [round(v / 255, 3) for v in c]} for n, c in living.PICK]}
    with open(os.path.join(ROOT, "data", "ck_models.json"), "w") as f:
        json.dump(index, f, indent="\t")
        f.write("\n")
    print("wrote data/ck_models.json")


def export_sounds():
    """The click: a small plastic snap (a bright tick over a short hollow knock), four of them a little different,
    and two softer 'pops' for a brick coming off. numpy + ffmpeg (libvorbis), like gen_chimes.py."""
    import subprocess
    import wave
    import numpy as np
    sr = 44100
    out = os.path.join(ROOT, "assets", "audio")
    os.makedirs(out, exist_ok=True)
    rng = np.random.default_rng(7)

    def snap(tick_hz, knock_hz, knock_amp, length=0.09):
        t = np.arange(int(sr * length)) / sr
        tick = rng.standard_normal(t.size) * np.exp(-t / 0.0016)
        ring = sum(np.sin(2 * np.pi * tick_hz * k * t + k) * np.exp(-t / (0.004 / k)) for k in (1.0, 1.37, 1.91))
        knock = np.sin(2 * np.pi * knock_hz * t) * np.exp(-t / 0.012) * knock_amp
        y = 0.55 * tick + 0.5 * ring + knock
        ramp = int(sr * 0.0004)
        y[:ramp] *= np.linspace(0, 1, ramp)
        return y

    def write(name, y):
        y = y / np.max(np.abs(y)) * 0.7
        wav = os.path.join(out, name + ".wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(sr)
            w.writeframes((y * 32767).astype(np.int16).tobytes())
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "4",
                        os.path.join(out, name + ".ogg")], check=True)
        os.remove(wav)
        print("wrote assets/audio/%s.ogg" % name)

    for i, (tick, knock) in enumerate([(3400, 820), (3800, 900), (3100, 760), (4200, 980)]):
        write("ck_click_%d" % i, snap(tick, knock, 0.9))
    for i, (tick, knock) in enumerate([(5200, 1300), (4700, 1150)]):
        write("ck_pop_%d" % i, snap(tick, knock, 0.35, 0.06))


if __name__ == "__main__":
    if "living" in sys.argv[1:]:
        export_living()
    elif "sounds" in sys.argv[1:]:
        export_sounds()
    else:
        export_all()
        export_living()
        export_sounds()
