#!/usr/bin/env python3
"""Draw the 3D player in the smooth styles: Soft, Button, Storybook and Inked (docs/player-3d-look-plan.md, "One model,
five styles"). Pixel has its own finish (bake_pals.py).

    python3 gates-of-elyra/tools/rig3d/styles.py --out DIR [--godot PATH] [--facts DIR] [--look '{"height": 1.2, "belly": 1}']

Two steps:
  1. Godot renders the model as FACTS (tests/bake_rig3d_facts.gd), at 4x the sheet's size: which part each texel is, how
     far away, which way it faces; and the eyes, mouths and the rest of a face as drawn in each style.
  2. This script finishes the facts, once per style, in data/rig/styles.json's own numbers:
       fill     every part its flat colour (a look's; any colour), muted or stronger as the style says
       shade    one flat band down the side away from the light, darker, or in the style's pattern (pencil hatching,
                printed dots)
       face     the drawn eyes, mouth, nose and cheeks, set on the head where it is in this pose and turned with it
       lines    wherever one part meets another, or a nearer bit passes a farther one, and round the outside
       shrink   4 x 4 texels to one, which is what makes the edges smooth

The game draws the same thing itself, on the graphics chip (PlayerSheets, PlayerStudio): check_player.py holds the two
together. This one is the easier to read and to try things in; nothing in the game reads what it writes. Needs Pillow and numpy.
"""

import argparse
import concurrent.futures
import json
import math
import os
import shutil
import subprocess
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))
STYLES = ["soft", "button", "storybook", "inked"]
COLUMNS = [["idle", 0]] + [["walk", i] for i in range(8)] + [["run", i] for i in range(16)] + [["sit", 0], ["lie", 0], ["lie_up", 0], ["hold", 0]]
FACE_US = 14                               # degrees the drawn face is turned back toward us on a diagonal
FACE_LIFT = 14                             # and how much higher it sits, for being seen from above
TILE, TILE_PX = 64, 4                      # the face drawings' tiles (bake_rig3d_facts.gd: TILE, twice TILE_PX)
EYES = ["round", "dot", "calm", "happy", "big", "shut", "screen", "screen_shut"]      # ...and which column is what (PlayerFace)
MOUTHS = ["smile", "open", "cat", "flat", "fang", "screen", "dino", "dino_fang"]
MOUTH, BLUSH, FRECKLES, NOSE, NOSTRILS, GLASSES = 16, 24, 25, 27, 28, 29
SIDE, BALL, FLAT, FLAT_SIDE = range(4)     # how a drawing lies: on the side of the head, on the ball of it, on a robot's front, on its side
MOUTH_AT = {"critter": (62, 25, 106, 42), "dino": (55, 33, 98, 49)}      # on a muzzle: how low, how far out in front of the ball, and from the side
ROBOT_FRONT = 94                           # how far a robot's flat screens stand from the middle of its head
TEXELS = 40 / 580 * 2 * 4                  # texels to one of the units the player was measured in

LINE, INK, DARK_TO, LIGHT_TO, PAPER = "#33251f", "#141014", "#3b2647", "#fff4d8", "#b9ab96"

# Each part's colour, shade and lines: data/rig3d/player.json, "sheets" (the game's own renderer reads them too).
LIVE = json.load(open(os.path.join(GAME, "data", "rig3d", "player.json")))["sheets"]
PARTS = {n: (p["colour"], p["shade_from"], p["darker"]) for n, p in LIVE["parts"].items()}
LIGHT_TILT = {n: p["tilt"] for n, p in LIVE["parts"].items() if "tilt" in p}      # 15 if not said
STEP = {n: p["step"] for n, p in LIVE["parts"].items()}
SEWN = [(n, to, clear) for n, p in LIVE["parts"].items() for to, clear in p.get("sewn", ())]
LIMBS = [n for n, p in LIVE["parts"].items() if p.get("limb")]
FAR = 0.22                                 # from the side, the far arm and leg are this much darker


# ------------------------------------------------------------------ colours (as PlayerStudio and FaceCanvas do them)

def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


def mix(a, b, t):
    return a + (b - a) * t


def tone(c, style):
    mute = style.get("mute", 0.0)
    if mute > 0:
        return mix(c, rgb(PAPER), mute)
    return np.clip(c + (c - c.mean()) * -mute, 0, 255)


def colour_of(look, what):
    """What a part takes its colour from: a look's own, or one worked out from it (or white, for something it doesn't wear)."""
    skin = rgb(look["skin"])
    if what == "mask":
        return {"critter": mix(skin, rgb(LIGHT_TO), 0.55), "robot": rgb("#1d2c3a")}.get(look["kind"], rgb(look["spots"]) if look["spots"] else mix(skin, rgb(DARK_TO), 0.25))
    if what == "spike":
        return rgb(look["spots"]) if look["spots"] else mix(skin, rgb(DARK_TO), 0.3)
    if what == "dark":
        return rgb("#3a2a2a" if look["kind"] == "critter" else LINE)
    if what == "tuft":
        return mix(skin, rgb(LIGHT_TO), 0.6 if look["tail"] == "fluffy" else 0.3)
    if what == "ear_in" and look["kind"] == "robot":
        return mix(skin, rgb(DARK_TO), 0.35)
    if what == "ear_in":
        return rgb("#f2a6a0") if look["ear"] == "cat" else mix(rgb(look["skin"]), rgb(DARK_TO), 0.2)
    if what == "sleeve":      # under a cape, a poncho or a waistcoat the arms are the shirt's
        return rgb(look["accent" if look["top"] in ("cape", "poncho", "waistcoat") else "top_color"])
    if what == "hat_fold":
        return mix(rgb(look["hat_color"]), rgb(DARK_TO), 0.2)
    if what == "leaf":
        return rgb("#6f9a4e")
    if what in ("band", "seam"):
        return mix(rgb(look["top_color"]), rgb(DARK_TO), 0.15 if what == "band" else 0.45)
    return rgb("#f2c65a" if what == "gold" else look[what] or "#ffffff")


def takes(part, look):
    """What may be drawn on a part of the model, added up: 1 everything a face has, 2 the mouth and the nose, 4 the glasses (PlayerFace.takes)."""
    glasses = 4 if look["glasses"] else 0
    mask = 2 + glasses if look["kind"] == "critter" else 1
    return {"skin": glasses if look["kind"] == "robot" else 1, "mask": mask, "beard": 2 + glasses, "hair": glasses, "ear": glasses, "ear_in": glasses}.get(part, 0)


# ------------------------------------------------------------------ the facts

def decode(what, turn):
    a = np.asarray(what, np.float32) / 255
    solid = a[..., 3] > 0.5
    part = np.where(solid, np.rint((a[..., 0] - 0.3) / 0.7 * 64), 0).astype(int)
    depth = np.where(solid, (np.rint((a[..., 1] - 0.3) / 0.7 * 128) + (a[..., 2] - 0.3) / 0.7) / 128 * 3.0, 9.0)
    n = (np.asarray(turn, np.float32)[..., :3] / 255 - 0.65) / 0.35
    return solid, part, depth, n


def moved(a, dx, dy, fill):
    """a, with every texel holding its neighbour dx to the right and dy down."""
    out = np.full_like(a, fill)
    h, w = a.shape[:2]
    out[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)] = a[max(0, dy):h - max(0, -dy), max(0, dx):w - max(0, -dx)]
    return out


SIDES = ((1, 0), (-1, 0), (0, 1), (0, -1))


def grown(m):
    return m | np.any([moved(m, dx, dy, False) for dx, dy in SIDES], axis=0)


def edges(solid, part, depth, step_of, joined=()):
    """The texels on the near side and on the far side of every line. joined: pairs of parts sewn together (SEWN), which only get
    a line where one stands so far clear of the other."""
    near, far = np.zeros(solid.shape, bool), np.zeros(solid.shape, bool)
    step = step_of[part]
    for dx, dy in SIDES:
        s, p, d = moved(solid, dx, dy, False), moved(part, dx, dy, 0), moved(depth, dx, dy, 9.0)
        line = (part != p) | (np.abs(depth - d) > np.where(depth < d, step, step_of[p]))
        for a, b, clear in joined:
            line &= ~((((part == a) & (p == b)) | ((part == b) & (p == a))) & (np.abs(depth - d) < clear))
        near |= solid & line & (depth <= d)
        far |= line & (s | solid) & (depth > d)
    return near, far


# ------------------------------------------------------------------ the face

def face_marks(row, action, look, has_nose):
    """What is drawn on the head: (tile column, tile row, x, y, how it lies there, how far out in front of that): PlayerFace.marks."""
    kind, robot, shut = look["kind"], look["kind"] == "robot", action.startswith("lie")
    eyes = ("screen_shut" if shut else "screen") if robot else "shut" if shut else look["eyes_style"]
    eye, high, said = EYES.index(eyes) * 2, {"big": 4, "screen": 8, "screen_shut": 10}.get(eyes, 12), "screen" if robot else look["mouth_style"]
    out = []
    if row in ("down", "down_right"):
        on = FLAT if robot else BALL
        if look["blush"] and not robot:
            out += [(BLUSH, 0, 62, 40, on, 0), (BLUSH, 0, -62, 40, on, 0)]
        if look["freckles"] and not robot:
            out += [(FRECKLES, 0, 62, 36, on, 0), (FRECKLES + 1, 0, -62, 36, on, 0)]
        out += [(eye, 0, 38, high, on, 0), (eye + 1, 0, -38, high, on, 0)]
        if kind == "dino":
            out += [(NOSTRILS, 0, 0, 30, on, 24)]
        elif (look["nose"] or has_nose) and kind in ("person", "alien"):
            out += [(NOSE, 0, 3, 30, on, 0)]
        low, far = MOUTH_AT.get(kind, (46, 0))[:2]
        out += [(MOUTH + MOUTHS.index(said), 0, 0, low, on, far)]
        if look["glasses"]:
            out += [(GLASSES, 0, 33, 12, on, 0), (GLASSES + 1, 0, -33, 12, on, 0)] + [(GLASSES + 2, 0, -82, 8, on, 0)] * (row != "down" and not robot)
    elif row == "right":
        on = FLAT_SIDE if robot else SIDE
        if kind == "dino":
            said = "dino_fang" if said == "fang" else "dino"
        if look["blush"] and not robot:
            out += [(BLUSH, 1, 52, 40, on, 0)]
        if look["freckles"] and not robot:
            out += [(FRECKLES, 1, 50, 36, on, 0)]
        out += [(eye, 1, 58, 2, on, 0) if robot else (eye, 1, 60, high + (-14 if kind == "dino" else 6), on, 0)]
        if kind == "dino":
            out += [(NOSTRILS, 1, 122, 8, on, 0)]
        along, low = MOUTH_AT.get(kind, (0, 0) + ((58, 42) if robot else (78, 50)))[2:]
        out += [(MOUTH + MOUTHS.index(said), 1, along, low, on, 0)]
        if look["glasses"]:
            down = -16 if kind == "dino" else 0
            out += [(GLASSES, 1, 58, 12 + down, on, 0), (GLASSES + 1, 1, 14, 6 + down, on, 0)]
    return out


def draw_face(size, tiles, head, row, action, lift, look, style, only=1):
    """The face's drawings, on a clear cell: premultiplied, 0..1. only: which of them (takes)."""
    out = np.zeros((size, size, 4), np.float32)
    at = np.array(head["at"] + [0.0])
    left, up, ahead = (np.array(head[k]) for k in ("left", "up", "ahead"))
    c, s = math.cos(math.radians(lift)), math.sin(math.radians(lift))
    front, beside = ahead, left
    if row == "down_right":     # turned back toward us a little, or the far eye is a sliver on the edge
        t = math.radians(FACE_US)
        ahead, left = ahead * math.cos(t) - left * math.sin(t), left * math.cos(t) + ahead * math.sin(t)
    up2, ahead2 = up * c - ahead * s, ahead * c + up * s
    for col, view, x, y, lies, out_front in face_marks(row, action, look, style.get("nose", False)):
        if not (only & 1 or only & 4 and col >= GLASSES or only & 2 and (MOUTH <= col < BLUSH or col == NOSE)):
            continue
        if lies == FLAT:
            p, tx, ty = at + x * beside - y * up + ROBOT_FRONT * front, beside, -up
        elif lies == FLAT_SIDE:
            p, tx, ty = at + x * front - y * up + ROBOT_FRONT * np.sign(beside[2]) * beside, ahead, -up
        elif lies == BALL:
            z = math.sqrt(100 ** 2 - x * x - y * y)
            p, tx, ty = at + x * left - y * up2 + z * ahead2 + out_front * ahead, left - ahead2 * (x / z), -up2 - ahead2 * (y / z)
            if (p - at)[2] < 0:
                continue
        else:
            p, tx, ty = at + x * ahead - y * up, ahead, -up
        # drawn for someone facing us: turned, it may get narrower but never wider
        tx, ty = (t * min(1.0, np.linalg.norm(left) / np.linalg.norm(t[:2])) for t in (tx, ty))
        m = np.linalg.inv(np.array([tx[:2], ty[:2]]).T) * TILE_PX      # the picture -> the tile
        o = np.array([(col + 0.5) * TILE, (view + 0.5) * TILE]) * TILE_PX - m @ p[:2]
        box = [col * TILE * TILE_PX, view * TILE * TILE_PX]
        tile = tiles.crop((box[0], box[1], box[0] + TILE * TILE_PX, box[1] + TILE * TILE_PX))
        # drawn four times too big and shrunk: the tile's own pixels are finer than the picture's
        k = 4
        big = tile.transform((size * k, size * k), Image.AFFINE,
                             (m[0, 0] / k, m[0, 1] / k, o[0] - box[0], m[1, 0] / k, m[1, 1] / k, o[1] - box[1]), Image.BILINEAR)
        d = np.asarray(big, np.float32).reshape(size, k, size, k, 4).mean(axis=(1, 3)) / 255
        if col >= FRECKLES:      # drawn black: the colour depends on the look
            ink = colour_of(look, "glasses") if col >= GLASSES else mix(rgb(look["skin"]), rgb(DARK_TO), 0.45 if col >= NOSE else 0.4)
            d[..., :3] += (d[..., 3:] - d[..., :1]) * tone(ink, style) / 255
        out = d + out * (1 - d[..., 3:])
    return out


# ------------------------------------------------------------------ one cell

def pattern(name, h, w, foot, action):
    """How much of each texel the pencil's strokes or the printed dots cover. They're counted from the corner of the game's
    own cell, wherever this picture's is, so the two match."""
    tile = 2.0 * 4
    y, x = np.mgrid[0:h, 0:w] + 0.5
    (cw, ch), wide = LIVE["cell"], 2 if action == "lie" else 1
    x += cw * wide * 4 - w / 2
    y += (ch - LIVE["foot"] + foot) * 8 - h
    a = math.radians(40 if name == "hatch" else 45)
    u, v = (x * math.cos(a) + y * math.sin(a)) / tile % 1, (-x * math.sin(a) + y * math.cos(a)) / tile % 1
    if name == "hatch":
        return (u < 0.36).astype(np.float32)
    return (np.hypot(u - 0.5, v - 0.5) < 0.34).astype(np.float32)


def finish(what, turn, head, row, action, parts, look, name, tiles, foot, cut=None):
    """cut: how far up from the bottom the picture stops (game pixels): seated with their back to us, the seat hides it."""
    style = json.load(open(os.path.join(GAME, "data", "rig", "styles.json")))[name]
    if cut is not None:
        what = what.copy()
        what.paste((0, 0, 0, 0), (0, what.height - int(cut * 8), what.width, what.height))
    solid, part, depth, n = decode(what, turn)
    h, w = solid.shape
    # how far toward us each texel is from the line they stand on (0: on it), from its depth and its height in the picture
    tip = math.radians(20)
    toward = -(depth - 1.5) * math.cos(tip) - ((h - 0.5 - np.arange(h)[:, None]) / 256 - foot / 32) * math.sin(tip)
    names = {v: k for k, v in parts.items()}
    count = max(names) + 1
    fill, dark, start, step = np.zeros((count, 3)), np.zeros((count, 3)), np.full(count, 2.0), np.full(count, 9.0)
    raw = np.zeros((count, 3))
    for i, p in names.items():
        role, begins, much = PARTS[p]
        raw[i] = colour_of(look, role)
        fill[i], dark[i] = tone(raw[i], style), tone(mix(raw[i], rgb(DARK_TO), much), style)
        start[i], step[i] = begins, STEP[p]
    colour = fill[part]
    tilt = np.radians([LIGHT_TILT.get(names.get(i), 15) for i in range(count)])[part]
    away = n[..., 0] * np.cos(tilt) - n[..., 1] * np.sin(tilt)
    shade = solid & (away > start[part])
    if style.get("pattern"):
        ink, much = (DARK_TO, 0.38) if style["pattern"] == "hatch" else (INK, 0.55)
        cover = (pattern(style["pattern"], h, w, foot, action) * much * shade)[..., None]
        colour = mix(colour, rgb(ink), cover)
    else:
        colour = np.where(shade[..., None], dark[part], colour)
    # the light on the hair: a crescent on the crown, toward the light
    if "hair" in parts:
        lit = (n @ np.array([-0.30, 0.86, 0.41]) > 0.90) & (n @ np.array([-0.05, 0.62, 0.78]) < 0.90) & (part == parts["hair"])
        glow = tone(mix(rgb(look["hair_color"]), rgb(LIGHT_TO), 0.16), style)
        colour = np.where(lit[..., None], mix(colour, glow, 0.7), colour)
    if head:
        for only in {takes(p, look) for p in parts} - {0}:
            f = draw_face(h, tiles, head, row, action, FACE_LIFT, look, style, only)
            on = np.isin(part, [i for p, i in parts.items() if takes(p, look) == only])[..., None]
            colour = np.where(on, f[..., :3] * 255 + colour * (1 - f[..., 3:]), colour)
    if row == "right":
        far_limb = np.isin(part, [parts[p] for p in LIMBS if p in parts]) & (toward < -0.05)
        colour = np.where(far_limb[..., None], mix(colour, rgb(DARK_TO), FAR), colour)
    alpha = solid.astype(np.float32)
    if style.get("line"):
        near, far = edges(solid, part, depth, step, [(parts[p], parts[q], clear) for p, q, clear in SEWN if p in parts and q in parts and not (p == "mask" and look["kind"] == "robot")])
        weight = style.get("lw", 1.0)
        line = far if weight < 0.8 else (near | far if weight < 1.4 else near | grown(far))
        if style.get("tint"):
            # the line takes the colour of the part it goes round
            owner = np.where(near, part, 0)
            for dx, dy in SIDES:
                d = moved(np.where(near, part, 0), dx, dy, 0)
                owner = np.where((owner == 0) & far, d, owner)
            inks = np.array([mix(raw[i], rgb(DARK_TO), style["tint"]) for i in range(count)])
            ink = inks[owner]
        else:
            ink = np.broadcast_to(rgb(INK if weight > 1.2 else LINE), colour.shape)
        if style.get("sketch"):
            again, its = moved(line, -1, -1, False), moved(ink, -1, -1, 0)
            colour = np.where(again[..., None], mix(np.where(solid[..., None], colour, its), its, 0.45), colour)
            alpha = np.maximum(alpha, again * 0.45)
        colour = np.where(line[..., None], ink, colour)
        alpha = np.where(line, 1.0, alpha)
    k = 4
    a = alpha.reshape(h // k, k, w // k, k).mean(axis=(1, 3))
    c = (colour * alpha[..., None]).reshape(h // k, k, w // k, k, 3).mean(axis=(1, 3)) / np.maximum(a, 1e-6)[..., None]
    return Image.fromarray(np.dstack([np.clip(c, 0, 255), a * 255]).round().astype(np.uint8), "RGBA")


def sheet(facts, name, look, body=None):
    """body: whose facts, if they aren't named after the style."""
    body = body or name
    meta = json.load(open(os.path.join(facts, body + ".json")))
    what, turn = (Image.open(os.path.join(facts, "%s.%s.png" % (body, x))).convert("RGBA") for x in ("what", "turn"))
    tiles = Image.open(os.path.join(facts, name + ".face.png")).convert("RGBA")
    (cw, ch), k = meta["cell"], meta["k"]
    out = Image.new("RGBA", (cw * len(meta["columns"]), ch * len(meta["rows"])))
    for r, row in enumerate(meta["rows"]):
        for c, (action, _) in enumerate(meta["columns"]):
            if meta["heads"][r][c] is None:
                continue
            box = (c * cw * k, r * ch * k, (c + 1) * cw * k, (r + 1) * ch * k)
            cut = meta.get("place", {}).get(action, {}).get("cut", {}).get(row)
            out.paste(finish(what.crop(box), turn.crop(box), meta["heads"][r][c], row, action, meta["parts"], look, name, tiles, meta["foot"], cut), (c * cw, r * ch))
    return out


def render_facts(out, godot, name, look):
    style = json.load(open(os.path.join(GAME, "data", "rig", "styles.json")))[name]
    os.makedirs(out, exist_ok=True)
    job = os.path.join(out, name + ".job.json")
    with open(job, "w") as f:
        json.dump({"columns": COLUMNS, "bodies": {name: {"headk": style["headk"], "hk": style["hk"], "look": look}}}, f)
    cmd = [godot, "--audio-driver", "Dummy", "--path", GAME, "--script", "res://tests/bake_rig3d_facts.gd", "--",
           os.path.join(GAME, "data", "rig3d", "player.json"), out, job]
    if sys.platform.startswith("linux") and not os.environ.get("DISPLAY") and shutil.which("xvfb-run"):
        cmd = ["xvfb-run", "-a", "-s", "-screen 0 1280x720x24"] + cmd
    done = subprocess.run(cmd, capture_output=True, text=True)
    if done.returncode != 0:
        raise SystemExit(done.stdout + done.stderr + "\nGodot couldn't render the facts (exit %d)" % done.returncode)


def make(name, a, facts):
    look = json.load(open(os.path.join(GAME, "data", "rig", "options.json")))["defaults"]
    look.update(json.loads(a.look))
    if not a.facts:
        render_facts(facts, a.godot, name, look)
    path = os.path.join(a.out, "player_%s.png" % name)
    sheet(facts, name, look).save(path)
    return path


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--out", required=True, help="write the sheets here, to look at")
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--facts", help="use the facts already in this folder")
    ap.add_argument("--look", default="{}", help="what differs from the starter look, as JSON")
    a = ap.parse_args()
    facts = a.facts or os.path.join(a.out, "facts")
    os.makedirs(a.out, exist_ok=True)
    with concurrent.futures.ProcessPoolExecutor(max_workers=min(len(STYLES), os.cpu_count() or 1)) as pool:
        for path in pool.map(make, STYLES, [a] * len(STYLES), [facts] * len(STYLES)):
            print("wrote", path)


if __name__ == "__main__":
    main()
