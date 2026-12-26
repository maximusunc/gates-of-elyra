#!/usr/bin/env python3
"""Checks that a player drawn live looks like the same player drawn by the slower scripts, in all five styles
(docs/player-3d-look-plan.md, step 3).

    python3 gates-of-elyra/tools/rig3d/check_player.py [--godot PATH] [--out DIR] [--bodies starter,tall]

The game draws a player on the graphics chip (PlayerStudio and its shaders). styles.py and bake_pals.py draw the same
thing in Python, which is easier to read and to try things in. This holds them together: a few very different people, in
every style, drawn both ways and compared pixel by pixel. A few pixels in a thousand may differ: the two keep how far away
things are at different finenesses, so now and then a line falls one pixel over, and a drawn eye is shrunk two different
ways. More than that is a mistake in one of them. Run it
after changing a shader, either script, or the model. About five minutes (--bodies for only some). Needs Pillow, numpy and a Godot that can draw (under
xvfb-run on a machine without a screen, which it does by itself).
"""

import argparse
import concurrent.futures
import json
import os
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

import bake_pals
import styles

CELL, FOOT = 64, 10                        # the scripts draw in a square cell, big enough to lie down in
COLUMNS = [["idle", 0], ["walk", 2], ["run", 0], ["run", 4], ["run", 10], ["sit", 0], ["hold", 0], ["lie", 0], ["lie_up", 0]]
SIZE = "others"                            # which of the game's sheets to draw: enough of each movement, and quicker
FRAMES = {"idle": 16, "run": 16, "walk": 8}
BODIES = {
    "starter": {},
    "tall": {"hair": "bun", "ear": "pointy", "eyes_style": "calm", "mouth_style": "open", "nose": True, "head_shape": "oval", "height": 1.2, "build": 0.8, "legs_len": 1.15, "head": 0.85, "skin": "#7a4a2e", "hair_color": "#2a2228", "top": "coat", "top_color": "#e0b04c", "bottom_color": "#5a4a72", "shoes": "#e8dcc8", "glasses": "#4a3a5a", "scarf": "#c9603d"},
    "round": {"hair": "curly", "ear": "cat", "eyes_style": "big", "mouth_style": "fang", "blush": False, "freckles": True, "head_shape": "wide", "height": 0.85, "build": 1.3, "belly": 1.0, "head": 1.15, "skin": "#d8a07a", "hair_color": "#c8c4d4", "top": "overalls", "top_color": "#5f8a5a", "bottom_color": "#6e4e36", "shoes": "#3e2818"},
    "braids": {"hair": "braids", "ear": "floppy", "eyes_style": "happy", "mouth_style": "cat", "freckles": True, "hair_color": "#d8a24a", "accent": "#5fa8a0", "top": "dress", "bottom": "none", "scarf": "#e8dcc0"},
    "mohawk": {"hair": "mohawk", "ear": "bear", "eyes_style": "dot", "mouth_style": "flat", "head_shape": "square", "skin": "#a86f4a", "hair_color": "#4fb0a8", "nose": True, "beard": "#d8a24a", "glasses": "#3a2a2a", "top": "tee", "bottom": "shorts"},
    "critter": {"kind": "critter", "hair": "none", "ear": "cat", "mouth_style": "cat", "skin": "#d8783a", "top": "sweater", "top_color": "#4f9a94", "belly_color": "#f4e6cc", "belly": 0.5, "tail": "fluffy", "glasses": "#33251f", "antennae": "#f2c65a"},
    "dino": {"kind": "dino", "hair": "none", "ear": "none", "mouth_style": "fang", "skin": "#7fb069", "spots": "#4f8a4a", "top": "dress", "top_color": "#f2c14e", "belly_color": "#f4e6cc", "tail": "dino", "head": 1.05, "horns": "#f4e6cc", "height": 1.15, "legs_len": 1.2},
    "alien": {"kind": "alien", "hair": "none", "ear": "none", "eyes_style": "big", "nose": True, "skin": "#b8a2e0", "beard": "#6b4630", "top": "coat", "belly_color": "#f2c65a", "tail": "stub", "antennae": "#f2c14e", "freckles": True, "height": 0.85},
    "robot": {"kind": "robot", "skin": "#9fb4c4", "top": "overalls", "belly_color": "#7ff0e0", "tail": "dino", "glasses": "#c9603d", "scarf": "#c9603d", "head": 0.9},
    # what the tailor and the hatter sell (a few worn together)
    "caped": {"hair": "long", "top": "cape", "top_color": "#a8414f", "bottom": "baggy", "hat": "witch", "hat_color": "#4b3a66"},
    "robed": {"hair": "curly", "top": "robe", "top_color": "#3f6a8a", "accent": "#f2c65a", "hat": "turban", "hat_color": "#3f8c86"},
    "poncho": {"kind": "critter", "ear": "cat", "hair": "none", "top": "poncho", "bottom": "skirt", "hat": "straw", "belly_color": "#f4e6cc", "tail": "fluffy"},
    "vested": {"hair": "braids", "top": "waistcoat", "hat": "flowers", "hat_color": "#d77a9a", "head_shape": "wide"},
}
OFF = 24                                   # a pixel differs if it's more than this off (of 255; in Pixel, at all)
MANY = 0.004                               # ...and this many may


def godot(a, script, *args):
    cmd = [a.godot, "--audio-driver", "Dummy", "--path", bake_pals.GAME, "--script", "res://tests/" + script, "--", *args]
    if sys.platform.startswith("linux") and not os.environ.get("DISPLAY") and shutil.which("xvfb-run"):
        cmd = ["xvfb-run", "-a", "-s", "-screen 0 640x480x24"] + cmd
    done = subprocess.run(cmd, capture_output=True, text=True)
    if done.returncode != 0 or "SCRIPT ERROR" in done.stderr + done.stdout:
        raise SystemExit(done.stdout + done.stderr + "\n%s failed (exit %d)" % (script, done.returncode))


def dump(path, what):
    with open(path, "w") as f:
        json.dump(what, f)
    return path


def drawn_slowly(out, name, look, style):
    """The scripts' own sheet, and its columns."""
    if style == "pixel":
        colours = json.load(open(os.path.join(out, "live", name + "_pixel.colours.json")))
        folder = os.path.join(out, "codes_" + name)
        meta = json.load(open(os.path.join(folder, "player.codes.json")))
        kind = json.load(open(os.path.join(out, name + ".json")))
        return bake_pals.bake(os.path.join(folder, "player.codes.png"), meta, colours, kind), meta["columns"]
    return styles.sheet(os.path.join(out, "facts_" + name), style, look), COLUMNS


def compare(job):
    out, name, look, style, plan = job
    sheet, columns = drawn_slowly(out, name, look, style)
    sheet.save(os.path.join(out, "%s_%s.png" % (name, style)))
    live = Image.open(os.path.join(out, "live", "%s_%s.png" % (name, style))).convert("RGBA")
    (cw, ch), foot = plan["cell"], plan["foot"]
    starts, at = {}, 0
    for action in ("idle", "run", "walk", "sit", "hold", "lie"):
        starts[action] = at
        at += int(plan["sizes"][SIZE].get(action, 1))
    starts["lie_up"] = starts["lie"]
    drawn = wrong = 0
    worst = (0, "")
    for c, (action, i) in enumerate(columns):
        gap = FRAMES.get(action, 1) // int(plan["sizes"][SIZE].get(action, 1))
        if i % gap:
            continue
        for r, row in enumerate(styles_rows()):
            wide = 2 if action == "lie" else 1
            if action == "lie" and row != "right" or action == "lie_up" and row != "down":
                continue
            slot = {"lie": 0, "lie_up": 1}.get(action, r)
            x = (starts[action] + i // gap) * cw * 2
            got = live.crop((x, slot * ch * 2, x + cw * 2 * wide, (slot + 1) * ch * 2))
            left, top = (c * CELL + CELL // 2 - cw * wide // 2) * 2, (r * CELL + CELL - FOOT - ch + foot) * 2
            want = sheet.crop((left, top, left + cw * 2 * wide, top + ch * 2))
            g, w = (np.asarray(p, np.float32) for p in (got, want))
            g, w = (np.dstack([p[..., :3] * p[..., 3:] / 255, p[..., 3]]) for p in (g, w))
            off = np.abs(g - w).max(axis=2)
            bad = int((off > (1 if style == "pixel" else OFF)).sum())
            drawn += int((w[..., 3] > 0).sum())
            wrong += bad
            worst = max(worst, (bad, "%s %d, %s, up to %d" % (action, i, row, off.max())))
    failed = wrong > MANY * drawn
    return failed, "  %-8s %-10s %5d of %d pixels differ%s" % (name, style, wrong, drawn, "  (most in %s: %d)" % worst[::-1] if wrong else "")


def styles_rows():
    return ["down", "down_right", "right", "up_right", "up"]


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--out", help="keep the pictures here")
    ap.add_argument("--bodies", default=",".join(BODIES))
    a = ap.parse_args()
    out = os.path.abspath(a.out or tempfile.mkdtemp(prefix="rig3d_player_"))
    os.makedirs(out, exist_ok=True)
    kind = json.load(open(os.path.join(bake_pals.KINDS, "player.json")))
    live, both = kind["sheets"], json.load(open(os.path.join(bake_pals.GAME, "data", "rig", "styles.json")))
    defaults = json.load(open(os.path.join(bake_pals.GAME, "data", "rig", "options.json")))["defaults"]
    place = {k: {f: v for f, v in p.items() if f == "rows"} for k, p in kind["place"].items()}
    for k, p in live["place"].items():
        place.setdefault(k, {}).update(p)
        if "cut" in p:
            place[k]["cut"] = {row: up - live["foot"] + FOOT for row, up in p["cut"].items()}
    kind.update(cell=[CELL, CELL], foot=FOOT, place=place, columns=[["idle", 1], ["walk", 3], ["run", 5], ["sit", 1], ["hold", 1], ["lie", 1], ["lie_up", 1]])
    bodies = {n: BODIES[n] for n in a.bodies.split(",")}
    every = ["pixel"] + styles.STYLES
    runs = [("check_live_player.gd", os.path.join(out, "live"), dump(os.path.join(out, "live.json"), [
        {"name": "%s_%s" % (n, s), "look": look, "style": s, "size": SIZE} for n, look in bodies.items() for s in every]))]
    for n, look in bodies.items():
        me = dump(os.path.join(out, n + ".json"), dict(kind, look=look))
        runs.append(("bake_rig3d_codes.gd", me, os.path.join(out, "codes_" + n)))
        runs.append(("bake_rig3d_facts.gd", me, os.path.join(out, "facts_" + n), dump(os.path.join(out, n + ".job.json"), {
            "columns": COLUMNS, "bodies": {s: {"headk": both[s]["headk"], "hk": both[s]["hk"], "look": look} for s in styles.STYLES}})))
    with concurrent.futures.ThreadPoolExecutor(3) as pool:
        list(pool.map(lambda run: godot(a, *run), runs))
    # the scripts name a kind's codes after its file
    for n in bodies:
        for f in ("codes.png", "codes.json"):
            os.replace(os.path.join(out, "codes_" + n, "%s.%s" % (n, f)), os.path.join(out, "codes_" + n, "player." + f))
    jobs = [(out, n, dict(defaults, **look), s, live) for n, look in bodies.items() for s in every]
    failed = False
    with concurrent.futures.ProcessPoolExecutor(3) as pool:
        for bad, line in pool.map(compare, jobs):
            print(line + ("  FAILED" if bad else ""))
            failed = failed or bad
    print("check_player: %s" % ("FAILED (pictures in %s)" % out if failed else "drawn live, players look as the scripts draw them"))
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
