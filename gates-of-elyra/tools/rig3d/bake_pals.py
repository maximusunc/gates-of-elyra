#!/usr/bin/env python3
"""Bake an animal's sprite sheets from its 3D model (docs/3d-character-rigs-plan.md, Phase 3).

The five animals have a "finish" in their file: they are drawn in the smooth look the players' Soft style has, by
soft_pals.py. What follows is the pixel look, for a kind without one, or with --pixel.

    python3 gates-of-elyra/tools/rig3d/bake_pals.py fox [--out DIR | --install] [--godot PATH] [--codes DIR] [--look JSON] [--pixel]

Two steps:
  1. Godot renders the model's CODE sheet (tests/bake_rig3d_codes.gd): every facing and frame at 4x the sheet's
     size (which is itself the kind's "density" times the game's, 2 for the fox), each texel
     saying which tone it is, how far from the camera and how much it matters. --godot names the Godot binary
     (default: $GODOT, else "godot"); on Linux without a screen it's run under xvfb-run. --codes DIR skips this
     step and reads DIR/<kind>.codes.png from an earlier run.
  2. This script turns the code into pixel art, once per coat (the kind's "variants"):
       vote     each 4x4 block becomes the tone most of it holds; eyes and the nose count six times, so they
                survive at 1x
       clean    a lone pixel goes, a hole inside the figure fills, a pixel unlike all its neighbours joins them
       lines    where a nearer part covers a farther one (a leg over the body), the farther pixel takes its
                region's line colour, so the parts stay apart
       stamp    a small feature (an eye, a mouth: a tone with a "stamp": [wide, tall]) isn't voted at all, which would
                change its shape from frame to frame. It's drawn as that many pixels where the model has it, as a
                pixel artist places one, on the tone it lies "over", keeping off the figure's edge if it can
       outline  every empty pixel beside the figure takes the outline colour, as tools/pixelart's add_outline does

The kind's description is data/rig3d/<kind>.json (the live companion, LiveRig, reads it too). --out DIR writes the sheets there to look at (the default
is a folder in the system's temp dir); --install writes them over the game's own (its "out", e.g.
assets/pals/fox_0.png) with their Godot .import sidecars. A kind with "poses" (sitting, lying down, asleep...) gets a
second sheet per coat, made the same way. Requires Pillow and numpy, like the other tools.
"""

import argparse
import importlib
import json
import os
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

import soft_pals

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))
KINDS = os.path.join(GAME, "data", "rig3d")

OPAQUE_VOTES = 7          # a final pixel is solid when at least this many of its K*K texels are
STRONG = 6 * 3            # ...or when a high-weight tone (an eye) has this many weighted votes
LINE_DEPTH = 0.08 / 3.0   # where two tones meet, a step farther than 0.08 units (in the code's 0..1 depth) is a line
BIG_STEP = 0.12 / 3.0     # within one tone, a step this big is a line, in regions with "self_lines" (a leg passing a leg)


# ------------------------------------------------------------------ the code

def decode(img, step=0.035):
    """The renderer's code: (solid, tone index, depth 0..1, weight) per texel."""
    a = np.asarray(img.convert("RGBA")).astype(np.float32) / 255.0
    solid = a[..., 3] > 0.5
    idx = np.where(solid, np.rint((a[..., 0] - 0.3) / step), 0).astype(int)
    depth = (a[..., 1] - 0.3) / 0.7
    weight = np.where(solid, np.rint((a[..., 2] - 0.3) / 0.1), 0).astype(int)
    return solid, idx, depth, weight


def vote(solid, idx, depth, weight, k):
    """Down to 1x: a block is solid if enough of it is; it takes the tone with the most weighted votes, and that
    tone's average depth."""
    h, w = solid.shape[0] // k, solid.shape[1] // k
    blk = lambda x: x.reshape(h, k, w, k).swapaxes(1, 2).reshape(h, w, k * k)
    s, i, d, p = blk(solid), blk(idx), blk(depth), blk(weight)
    best = np.zeros((h, w), int)
    best_score = np.zeros((h, w))
    for t in np.unique(i[s]):
        score = ((s & (i == t)) * p).sum(axis=2)
        better = score > best_score
        best[better], best_score[better] = t, score[better]
    out_solid = (s.sum(axis=2) >= OPAQUE_VOTES) | (best_score >= STRONG)
    mine = s & (i == best[..., None])
    out_depth = np.where(mine, d, 0).sum(axis=2) / np.maximum(mine.sum(axis=2), 1)
    return out_solid, np.where(out_solid, best, 0), out_depth


def _neighbours(a, fill):
    """The four neighbours of every pixel, stacked: up, down, left, right."""
    pad = np.pad(a, 1, constant_values=fill)
    return np.stack([pad[:-2, 1:-1], pad[2:, 1:-1], pad[1:-1, :-2], pad[1:-1, 2:]])


def clean(solid, idx, depth, weight_of):
    """A lone pixel goes; a hole closed on all four sides fills; a pixel whose tone none of its neighbours share,
    with at least three solid neighbours, takes their commonest tone (never an eye or the nose)."""
    ns = _neighbours(solid, False)
    solid = solid & ~(ns.sum(axis=0) == 0)
    ns = _neighbours(solid, False)
    ni = _neighbours(idx, 0)
    nd = _neighbours(depth, 0.0)

    def commonest(where):
        out = np.zeros(idx.shape, int)
        best = np.zeros(idx.shape, int)
        for t in np.unique(ni[ns]):
            c = ((ni == t) & ns).sum(axis=0)
            better = where & (c > best)
            out[better], best[better] = t, c[better]
        return out

    hole = ~solid & (ns.sum(axis=0) == 4)
    idx = np.where(hole, commonest(hole), idx)
    depth = np.where(hole, (nd * ns).sum(axis=0) / 4.0, depth)
    solid = solid | hole

    ns = _neighbours(solid, False)
    ni = _neighbours(idx, 0)
    alone = solid & ~((ni == idx) & ns).any(axis=0) & (ns.sum(axis=0) >= 3)
    plain = np.vectorize(lambda t: weight_of.get(t, 1) <= 1)(idx) if idx.size else alone
    alone &= plain
    idx = np.where(alone, commonest(alone), idx)
    return solid, idx, depth


def inside_lines(solid, idx, depth, self_lines, near_steps):
    """The pixels just behind a nearer part of another tone (by more than LINE_DEPTH, or that nearer tone's own
    "line_step", in units: near_steps, tone index -> step), or, in a region that asks for
    it (self_lines: the tone indices), of the same tone by more than BIG_STEP. Like a pixel artist: the crown behind
    the ears, all coat, gets no line; a far leg behind a near one does."""
    ns = _neighbours(solid, False)
    nd = _neighbours(depth, 0.0)
    ni = _neighbours(idx, 0)
    step = depth[None] - nd
    mine = np.isin(idx, list(self_lines))[None]
    need = np.full(ni.shape, LINE_DEPTH)
    for i, near in near_steps.items():
        need[ni == i] = near / 3.0
    return solid & (ns & (((step > need) & (ni != idx[None])) | ((step > BIG_STEP) & mine))).any(axis=0)


def drawn_stamps(kind, look):
    """The player's own stamps: a mark's name -> ([its rows of letters, widest first], [the same, shut]), or None where
    this look has none. The same as PlayerFace.stamps."""
    every = kind["stamps"]
    if look["kind"] == "robot":              # its cheeks and nose are the eyes and mouth its screen shows from the side
        return {m: (every[n], every["screen_shut" if n == "screen" else n]) for m, n in {
            "blush_l": "screen", "blush_r": "screen", "nose": "screen_mouth", "mouth": "screen_mouth", "eye_l": "screen", "eye_r": "screen"}.items()}
    cheek = {(1, 1): "both", (1, 0): "blush", (0, 1): "freckles", (0, 0): None}[bool(look["blush"]), bool(look["freckles"])]
    eyes, mouth, nose = look["eyes_style"], "cat_muzzle" if look["kind"] == "critter" and look["mouth_style"] == "cat" else look["mouth_style"], "nose" if look["nose"] and look["kind"] in ("person", "alien") else None
    out = {"blush_l": cheek, "blush_r": cheek, "nose": nose, "mouth": mouth, "eye_l": eyes, "eye_r": eyes}
    return {m: n and (every[n], every["shut" if m.startswith("eye") else n]) for m, n in out.items()}


def place_stamps(solid, idx, k, features, placed=None):
    """The small features' pixels: [(tone index, or None and the letter of its ink, mask)]. features: [(tone index, its
    texels, (wide, tall), the tone it lies over, and for the player its drawings: drawn_stamps)]. Turned away it gets
    narrower; squashed to less than half its height (a blink) it's one pixel tall, or its shut drawing. placed: filled with
    where each went: tone index -> (left, top, wide, tall)."""
    out = []
    h, w = solid.shape
    for t, texels, (wide, tall), over, rows in features:
        if texels.sum() < k:
            continue
        ys, xs = np.nonzero(texels)
        seen_w, seen_h = (np.ptp(xs) + 1) / k, (np.ptp(ys) + 1) / k
        sw, sh = int(np.clip(np.rint(seen_w), 1, wide)), tall
        shut = int(seen_h < tall * 0.45)
        if shut:
            sh = 1
        if rows:
            room = max(np.floor(seen_w * len(rows[shut][0][0]) / wide + 0.5), 1)
            rows = next((r for r in rows[shut] if len(r[0]) <= room), rows[shut][-1])
            sw, sh = len(rows[0]), len(rows)
        left = int(np.floor((xs.min() + xs.max() + 1) / 2 / k - sw / 2 + 0.5))
        top = int(np.floor((ys.min() + ys.max() + 1) / 2 / k - sh / 2 + 0.5))
        ground = np.pad(solid & (idx == over), 8)

        def fit(dx):
            y, x = top + 8, left + dx + 8
            beside = ground[y:y + sh, x - 1].mean() + ground[y:y + sh, x + sw].mean()
            return 10 * ground[y:y + sh, x:x + sw].mean() + 3 * beside - abs(dx)

        left += max((0, 1, -1, 2, -2), key=fit)
        if placed is not None:
            placed[t] = (max(left, 0), max(top, 0), sw, sh)
        if rows:
            for y, row in enumerate(rows):
                for x, ink in enumerate(row):
                    v, u = top + y, left + x
                    if ink != "." and 0 <= v < h and 0 <= u < w and solid[v, u] and idx[v, u] == over:
                        m = np.zeros((h, w), bool)
                        m[v, u] = True
                        out.append((None, ink, m))
            continue
        m = np.zeros((h, w), bool)
        m[max(top, 0):top + sh, max(left, 0):left + sw] = True
        out.append((t, None, m & solid & (idx == over)))
    return out


def place_rims(solid, idx, over, eyes, rims, arm):
    """Glasses: a rim round each eye, by how wide that is drawn (data/rig3d/player.json, "rims"), and the bridge from one to
    the other, or the arm from the near one alone. eyes: their left, their right: (left, top, wide, tall) or None."""
    m = np.zeros(solid.shape, bool)
    at = []
    for eye in eyes:
        if eye is None:
            at.append(None)
            continue
        rim = rims[str(eye[2])]
        x, y = (eye[k] + int(np.floor((eye[k + 2] - rim["eye"][k]) / 2 + 0.5)) for k in (0, 1))
        at.append((x, y, len(rim["rows"][0])))
        for v, row in enumerate(rim["rows"]):
            for u, ink in enumerate(row):
                if ink != "." and 0 <= y + v < m.shape[0] and 0 <= x + u < m.shape[1]:
                    m[y + v, x + u] = True
    left, right = at
    if right:
        x0, x1 = (right[0] + right[2], left[0]) if left else (right[0] - (rims["arm"] if arm else 0), right[0])
        m[right[1] + rims["row"], max(x0, 0):max(x1, 0)] = True
    return m & solid & (idx == over)


def outline(solid):
    """The empty pixels beside the figure (four neighbours, as tools/pixelart/generator.add_outline)."""
    return ~solid & _neighbours(solid, False).any(axis=0)


def finish(cell_code, k, tones, colours, stamps=None, inks=None, step=0.035, rims=None, arm=True, face="skin"):
    """One cell's code (K times the size) to a finished RGBA cell. tones: index -> tone dict; colours: role ->
    (r, g, b). rims: the player's glasses, if they wear any (and whether their arm is drawn), and face: what they are drawn on."""
    weight_of = {int(i): t["priority"] for i, t in tones.items()}
    solid, idx, depth, weight = decode(cell_code, step)
    features = []
    for t, (size, over, rows) in (stamps or {}).items():       # voted as what they lie on, then drawn on top
        if rows is not None:
            features.append((t, solid & (idx == t), size, over, rows))
        weight = np.where(idx == t, 1, weight)
        idx = np.where(idx == t, over, idx)
    solid, idx, depth = vote(solid, idx, depth, weight, k)
    solid, idx, depth = clean(solid, idx, depth, weight_of)
    self_lines = {int(i) for i, t in tones.items() if t.get("self_lines")}
    near_steps = {int(i): t["line_step"] for i, t in tones.items() if t.get("line_step")}
    behind = inside_lines(solid, idx, depth, self_lines, near_steps)
    edge = outline(solid)
    h, w = solid.shape
    out = np.zeros((h, w, 4), np.uint8)
    for i, t in tones.items():
        i = int(i)
        m = solid & (idx == i)
        if m.any():
            out[m & ~behind, :3] = colours[t["role"]]
            out[m & behind, :3] = colours[t["line"]]
        out[m, 3] = 255
    eyes = {}
    drawn = place_stamps(solid, idx, k, features, eyes)
    if rims:
        of = {t["region"]: int(i) for i, t in tones.items()}
        m = place_rims(solid, idx, of[face], [eyes.get(of["eye_l"]), eyes.get(of["eye_r"])], rims, arm)
        out[m, :3] = colours["glasses"]
    for t, ink, m in drawn:
        out[m, :3] = colours[inks[ink] if ink else tones[str(t)]["role"]]
    out[edge, :3] = colours["outline"]
    out[edge, 3] = 255
    return Image.fromarray(out, "RGBA")


FACE_INKS = {"white": "#ffffff", "mouth_in": "#8a3a3a", "tongue": "#e8807a"}     # the same on everyone


def STARTER():
    """What a player's look is where it doesn't say."""
    return json.load(open(os.path.join(GAME, "data", "rig", "options.json")))["defaults"]


def hex_rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def bake(codes_png, meta, variant, kind=None):
    """The whole sheet for one coat. kind: its json, for its stamps ("tones") and for "place": how far up from the cell's
    bottom (game pixels) a pose is cut off, by facing ("cut"): seated with their back to us, the seat hides the legs."""
    k, (cw, ch) = meta["k"], meta["cell"]
    codes = Image.open(codes_png)
    cols, rows = len(meta["columns"]), len(meta["rows"])
    colours = {role: hex_rgb(v) for role, v in variant.items() if isinstance(v, str) and v.startswith("#")}
    index = {t["region"]: int(i) for i, t in reversed(list(meta["tones"].items()))}
    drawn, inks, look, rims = {}, {}, {}, None
    if kind and "stamps" in kind:
        look = dict(STARTER(), **kind.get("look", {}))
        drawn, inks = drawn_stamps(kind, look), kind["stamps"]["inks"]
        rims = kind["rims"] if look["glasses"] else None
        colours = {**{r: hex_rgb(v) for r, v in FACE_INKS.items()}, "freckle": colours["skin_line"], **colours}
    robot = look.get("kind") == "robot"

    def over(n, t):                          # PlayerFace.stamped_on
        if n == "mouth" and look.get("kind") == "critter":
            return index["mask"]
        if look.get("beard") and (n == "mouth" or robot and n == "nose"):
            return index["beard"]
        return index["mask" if robot else t["over"]]
    stamps = {index[n]: (t["stamp"], over(n, t), drawn.get(n, ())) for n, t in ((kind or {}).get("tones") or {}).items() if t.get("stamp")}
    cheeks = {index[n] for n in ("blush_l", "blush_r")} if robot else set()
    side = cheeks | {index["nose"]} if robot else set()
    place, density = (kind or {}).get("place", {}), meta.get("density", 1)
    sheet = Image.new("RGBA", (cols * cw, rows * ch), (0, 0, 0, 0))
    for r in range(rows):
        for c in range(cols):
            box = (c * cw * k, r * ch * k, (c + 1) * cw * k, (r + 1) * ch * k)
            code = codes.crop(box)
            cut = place.get(meta["columns"][c][0], {}).get("cut", {}).get(meta["rows"][r])
            if cut is not None:
                code.paste((0, 0, 0, 0), (0, (ch - int(cut * density)) * k, cw * k, ch * k))
            # PlayerFace.stamped
            shown = lambda t: not robot or (t in cheeks if meta["columns"][c][0] == "lie" else meta["rows"][r] == "right" or t not in side)
            here = {t: (size, on, rows if shown(t) else None) for t, (size, on, rows) in stamps.items()}
            sheet.paste(finish(code, k, meta["tones"], colours, here, inks, meta.get("tone_step", 0.035), rims, meta["columns"][c][0] != "lie", "mask" if robot else "skin"), (c * cw, r * ch))
    return sheet


# ------------------------------------------------------------------ running Godot

def render_codes(kind_json, out_dir, godot):
    cmd = [godot, "--path", GAME, "--script", "res://tests/bake_rig3d_codes.gd", "--", kind_json, out_dir]
    if sys.platform.startswith("linux") and not os.environ.get("DISPLAY") and shutil.which("xvfb-run"):
        cmd = ["xvfb-run", "-a", "-s", "-screen 0 1280x720x24"] + cmd
    print("rendering the code:", " ".join(cmd))
    done = subprocess.run(cmd, capture_output=True, text=True)
    if done.returncode != 0:
        sys.stdout.write(done.stdout)
        sys.stderr.write(done.stderr)
        raise SystemExit("Godot couldn't render the code (exit %d)" % done.returncode)


def import_text(res_path):
    """The .import sidecar gen_pals.py writes (lossless, no mipmaps), so a sheet imports the same way."""
    sys.path.insert(0, os.path.join(GAME, "tools"))
    import gen_pals
    return gen_pals.import_text(res_path)


def check_gaits(name, kind, entry):
    """The game turns the legs over by the ground each stride covers (data/pals.json "gaits"); if that isn't the
    stride the rig was posed with, the paws slide. Reads it off the rig's own description."""
    sys.path.insert(0, os.path.join(HERE, "blender"))
    rig = importlib.import_module("elyra_" + name)
    first, at = {}, 0
    for action, frames in kind["columns"]:
        first[at] = (action, frames)
        at += frames
    for g in entry.get("gaits", []):
        action, frames = first.get(g["col"], (None, 0))
        gait = rig.ANIMAL.GAITS.get(action)
        if "beat" in g and action in rig.ANIMAL.GAITS and frames == g["frames"]:
            continue                                     # wings beat by time: no ground to match
        if gait is None or frames != g["frames"] or abs(gait.stride() - g["stride"]) > 0.15:
            raise SystemExit("Not installed: data/pals.json has a gait of %s; the sheet has %s there, %d frames, "
                             "%.1f px a stride." % (g, action, frames, gait.stride() if gait else 0))


def posed(kind):
    """The kind as its second sheet is baked: its "poses" block over the rest."""
    p = kind["poses"]
    tones = {n: dict(t, **p.get("tones", {}).get(n, {})) for n, t in kind["tones"].items()}
    return dict(kind, tones=tones, out=p["out"], columns=p["columns"], turns=p.get("turns", {}), wrap=p["wrap"])


def fold(sheet, wrap, cw, ch, rows):
    """A wide sheet's columns, `wrap` to a band, each band under the one before (PalSprite.cell_at finds a cell in it)."""
    bands = -(-(sheet.width // cw) // wrap)
    out = Image.new("RGBA", (wrap * cw, bands * rows * ch), (0, 0, 0, 0))
    for b in range(bands):
        out.paste(sheet.crop((b * wrap * cw, 0, (b + 1) * wrap * cw, rows * ch)), (0, b * rows * ch))
    return out


def make_sheets(kind, kind_json, codes_dir, out_dir, a):
    """Every coat's sheet of one set of columns, over the game's own (no out_dir) or in out_dir."""
    if not a.codes:
        render_codes(kind_json, codes_dir, a.godot)
    codes_png, what, turn = (os.path.join(codes_dir, a.kind + x) for x in (".codes.png", ".what.png", ".turn.png"))
    meta = json.load(open(os.path.join(codes_dir, a.kind + ".codes.json")))
    for v, variant in enumerate(kind["variants"]):
        sheet = soft_pals.sheet(what, turn, meta, variant, kind) if "finish" in kind else bake(codes_png, meta, variant, kind)
        if "wrap" in kind:
            sheet = fold(sheet, kind["wrap"], *meta["cell"], len(meta["rows"]))
        if "finish" in kind:
            sheet = soft_pals.fewer_colours(sheet)
        rel = kind["out"] % v if "%" in kind["out"] else kind["out"]
        if out_dir is None:
            path = os.path.join(GAME, rel)
            sheet.save(path, optimize=True)
            if not os.path.exists(path + ".import"):     # one that's there keeps its uid
                with open(path + ".import", "w") as f:
                    f.write(import_text("res://" + rel))
        else:
            os.makedirs(out_dir, exist_ok=True)
            path = os.path.join(out_dir, os.path.basename(rel))
            sheet.save(path, optimize=True)
        print("wrote", path, "(%s)" % variant.get("name", v))


def measure_poses(name, kind, density):
    """Writes data/pal_poses.json, so the game needn't read it off the sheets: for each pose it stays in, the empty cell
    under it in each facing (sheet px), so it's drawn sitting ON the ground, and how high its head is (game px), seen the way its standing height is read (data/pals.json "head_row")."""
    p = kind["poses"]
    reg = json.load(open(os.path.join(GAME, "data", "pals.json")))
    head_row = reg["rows"][reg["species"][name].get("head_row", "down")]
    sheet = np.asarray(Image.open(os.path.join(GAME, p["out"] % 0)).convert("RGBA"))[..., 3] >= 128     # (as PalView.lowest_solid)
    cw, ch = (int(c) * density for c in kind["cell"])
    rows, out, col = len(kind["facings"]), {}, 0
    for action, frames in p["columns"]:
        if action in p["settles"]:
            feet, high = [], 0
            for r in range(rows):
                cells = [sheet[(r + rows * (c // p["wrap"])) * ch:][:ch, (c % p["wrap"]) * cw:][:, :cw]
                         for c in range(col, col + frames)]
                ys = np.nonzero(np.any(cells, axis=(0, 2)))[0]
                feet.append(int(ch - 1 - ys.max()))
                if r == head_row:
                    high = int(ys.max() + 1 - ys.min())
            out[action] = {"feet": feet, "high": high / density}
        col += frames
    path = os.path.join(GAME, "data", "pal_poses.json")
    every = json.load(open(path)) if os.path.exists(path) else {}
    every["_comment"] = ("Written by tools/rig3d/bake_pals.py --install, measured off the pose sheets. feet: the empty cell "
                         "under it in each facing (sheet px); high: how high its head is (game px).")
    every[name] = out
    lines = ['\t%s: %s' % (json.dumps(k), json.dumps(every[k])) for k in sorted(every)]
    with open(path, "w") as f:
        f.write("{\n" + ",\n".join(lines) + "\n}\n")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("kind")
    ap.add_argument("--out", help="write the sheets here, to look at")
    ap.add_argument("--install", action="store_true", help="write the sheets over the game's own")
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--codes", help="use the code sheet already in this folder")
    ap.add_argument("--look", help='the player only: what differs from the starter, as JSON, e.g. {"height": 1.2, "hair": "bun"} (the colours are the variants\')')
    ap.add_argument("--pixel", action="store_true", help="in the pixel look, whatever the kind's \"finish\" says")
    a = ap.parse_args()

    kind_json = os.path.join(KINDS, a.kind + ".json")
    kind = json.load(open(kind_json))
    if a.install:
        pals = json.load(open(os.path.join(GAME, "data", "pals.json")))
        entry = pals["species"].get(a.kind, {})
        reads = [*entry.get("cell", pals["frame"]), entry.get("density", 1)]
        makes = [*kind["cell"], kind.get("density", 1)]
        if reads != makes:
            raise SystemExit("Not installed: these sheets have %dx%d cells at density %d and the game reads %dx%d at %d "
                             "(data/pals.json). Use --out to look at them." % (*makes, *reads))
        check_gaits(a.kind, kind, entry)
    codes_dir = a.codes or tempfile.mkdtemp(prefix="rig3d_codes_")
    if a.look or a.pixel:
        if a.look:
            kind["look"] = json.loads(a.look)
        if a.pixel:
            kind.pop("finish", None)
        os.makedirs(codes_dir, exist_ok=True)
        kind_json = os.path.join(codes_dir, a.kind + ".json")
        with open(kind_json, "w") as f:
            json.dump(kind, f)
    whole = kind
    out_dir = None if a.install else (a.out or tempfile.mkdtemp(prefix="rig3d_%s_" % a.kind))
    make_sheets(kind, kind_json, codes_dir, out_dir, a)
    if "poses" in kind:
        kind = posed(kind)
        codes_dir = os.path.join(codes_dir, "poses")
        os.makedirs(codes_dir, exist_ok=True)
        kind_json = os.path.join(codes_dir, a.kind + ".json")
        with open(kind_json, "w") as f:
            json.dump(kind, f)
        make_sheets(kind, kind_json, codes_dir, out_dir, a)
        if a.install:
            measure_poses(a.kind, json.load(open(os.path.join(GAME, "data", "rig3d", a.kind + ".json"))), int(kind["density"]))
    big = whole.get("big")
    if big and "finish" in whole:                    # the same animal, finer, for where it is shown large
        big = dict(whole, **big, variants=whole["variants"][:1], facings=[f for f in whole["facings"] if f[0] == big["facing"]])
        codes_dir = os.path.join(codes_dir, "big")
        os.makedirs(codes_dir, exist_ok=True)
        kind_json = os.path.join(codes_dir, a.kind + ".json")
        with open(kind_json, "w") as f:
            json.dump(big, f)
        make_sheets(big, kind_json, codes_dir, out_dir, argparse.Namespace(**dict(vars(a), codes=None)))
    if a.install:
        print("Now re-import: godot --headless --path gates-of-elyra --import")
        if a.kind == "fox":
            print("...and run tools/gen_loading.py: the loading page, the splash and the app icon show this fox")


if __name__ == "__main__":
    main()
