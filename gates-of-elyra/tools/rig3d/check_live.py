#!/usr/bin/env python3
"""Checks that an animal drawn live looks exactly like the same animal baked (docs/3d-character-rigs-plan.md, "Drawn live").

    python3 gates-of-elyra/tools/rig3d/check_live.py fox [--godot PATH] [--out DIR]

The player's own companion is drawn by the graphics chip (LiveRig and its three shaders); everyone else's comes from
sheets baked by bake_pals.py. Two makers of one look, so this holds them together: it bakes the walk, every facing and
coat, in the live picture's cell, has LiveRig draw the same poses (tests/check_live_rig.gd), and compares them pixel by
pixel. It fails if they differ, or if the live animal's feet aren't on the ground. Run it after changing a shader, the
bake's finish, or a kind's model or description. Needs Pillow, numpy and a Godot that can draw (under xvfb-run on a
machine without a screen, which it does by itself).
"""

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

import bake_pals


def run_live(kind, out, godot):
    cmd = [godot, "--path", bake_pals.GAME, "--audio-driver", "Dummy", "--script", "res://tests/check_live_rig.gd",
           "--", kind, out]
    if sys.platform.startswith("linux") and not os.environ.get("DISPLAY") and shutil.which("xvfb-run"):
        cmd = ["xvfb-run", "-a", "-s", "-screen 0 640x480x24"] + cmd
    done = subprocess.run(cmd, capture_output=True, text=True)
    for line in done.stdout.splitlines():
        if line.startswith("feet"):
            print("  " + line)
    if done.returncode not in (0, 1) or not os.path.exists(os.path.join(out, kind + "_live_0.png")):
        sys.stdout.write(done.stdout)
        sys.stderr.write(done.stderr)
        raise SystemExit("the live rig couldn't be drawn (exit %d)" % done.returncode)
    return done.returncode


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("kind")
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--out", help="keep the pictures here")
    a = ap.parse_args()
    out = os.path.abspath(a.out or tempfile.mkdtemp(prefix="rig3d_live_"))
    os.makedirs(out, exist_ok=True)

    kind = json.load(open(os.path.join(bake_pals.KINDS, a.kind + ".json")))
    kind.pop("finish", None)            # the live picture is still pixel art; the sheets no longer are ("finish": soft_pals.py)
    live = kind["live"]
    walk = next(c for c in kind["columns"] if c[0] == live["walk"])
    kind.update(cell=[live["cell"], live["cell"]], foot=live["foot"], columns=[walk])   # the baker, in the live picture's cell
    kind_json = os.path.join(out, a.kind + ".json")
    json.dump(kind, open(kind_json, "w"))
    bake_pals.render_codes(kind_json, out, a.godot)
    meta = json.load(open(os.path.join(out, a.kind + ".codes.json")))

    failed = run_live(a.kind, out, a.godot)
    for v, variant in enumerate(kind["variants"]):
        baked = bake_pals.bake(os.path.join(out, a.kind + ".codes.png"), meta, variant)
        baked.save(os.path.join(out, "%s_baked_%d.png" % (a.kind, v)))
        want = np.asarray(baked).astype(int)
        got = np.asarray(Image.open(os.path.join(out, "%s_live_%d.png" % (a.kind, v))).convert("RGBA")).astype(int)
        if want.shape != got.shape:
            raise SystemExit("the two pictures aren't the same size: %s and %s" % (want.shape, got.shape))
        wrong = (np.abs(want - got).max(axis=2) > 1) & ((want[..., 3] > 0) | (got[..., 3] > 0))
        drawn = (want[..., 3] > 0).sum()
        print("  %-10s %d of %d pixels differ" % (variant.get("name", v), wrong.sum(), drawn))
        if wrong.any():
            failed = 1
            y, x = np.argwhere(wrong)[0]
            print("    first at column %d, row %d, pixel (%d, %d): baked %s, live %s" % (
                x // live["cell"], y // live["cell"], x % live["cell"], y % live["cell"], want[y, x], got[y, x]))
    print("check_live: %s" % ("FAILED (pictures in %s)" % out if failed else "%s looks the same baked and live" % a.kind))
    return failed


if __name__ == "__main__":
    sys.exit(main())
