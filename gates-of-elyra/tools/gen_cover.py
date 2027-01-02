#!/usr/bin/env python3
"""WHAT THE COMPANION CAN HIDE BEHIND (L-14, docs/companion-design.md, "It tries things on you").

Looks at every world's trees as they are drawn from above, and works out, for each kind, how far north of its foot a
companion has to stand to be out of sight behind the crown, and how far it has to lean out to one side for its face to
show. Writes data/cover.json: { world: { kind: [[up, lean], ...] } }, in world pixels, one pair for each of the kind's
pictures in order (null for one that hides nothing), since which picture a tree wears goes by where it stands
(WorldData.variant_at). A kind that hides nothing at all (a flower on a thin stalk, a low bush) is left out.

It reads the world specs the tests keep (tests/world_fixtures) and data/art.json. Run it again when a world's trees or
their pictures change, or for a new world:

    python3 tools/gen_cover.py

It also writes down what it measured ("_of": a mark for each world, of its kinds of tree and their pictures), so that
tests/test_companion_tries.gd can tell when the table is out of date.
"""
import glob
import hashlib
import json
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WIDE, TALL = 20, 22       # a companion standing facing you (the animals are 14 to 18 wide, 12 to 24 tall)
HIDDEN = 0.84             # this much of it out of sight counts as hidden
SHOWN = 0.7               # ...and this much of its face in the open as showing
FARTHEST = 46             # no further behind than this: it's behind the tree, not somewhere beyond it
WIDEST = 46               # no further to lean than this: a peek is a quick thing
# Worlds that never show it behind anything: Glyphfall draws its visitors over the page, Farmeadow is seen from inside.
NOT_IN = ("glyphfall", "farmeadow", "kit_test")
# Walls, counters and the like have no "behind" to go to.
NOT_THESE = ("wall", "bar", "booth", "picket", "fence")


def merge(a, b):
    out = dict(a)
    for k, v in b.items():
        out[k] = merge(out[k], v) if isinstance(v, dict) and isinstance(out.get(k), dict) else v
    return out


GLOW = HERE + "/assets/sprites/glow/things.png"      # Nocthollow's own (tools/nightlight/pack.py), which its trees name a picture of


CLAY = {}     # The Riverbank's (tools/riverbank_look/pack.py), all in one sheet, while it's that world's turn: {"sheet": where it is, "at": where each one is in it}
OIL = {}      # Loftreach's (tools/oilpaint/install.py), a file each, while it's that world's turn: {"at": their folder, "feet": where each one's foot is}


def files(art):
    """The pictures it is drawn from: [(which, where)]."""
    if art.get("picture") and OIL:
        return [(art["picture"], OIL["at"] + art["picture"] + "@3x.png")]
    if art.get("picture"):
        return [(art["picture"], CLAY["sheet"] if CLAY else GLOW)]
    keys = ("trunk", "canopy") if art.get("trunk") and art.get("canopy") else ("sprite",)
    paths = [(k, str(art.get(k, "")).replace("res://", HERE + "/")) for k in keys]
    return [(k, p) for k, p in paths if p and os.path.exists(p)]


def mark_of(kinds, ents):
    """A short mark that changes when a world's kinds of tree do, or any picture of one."""
    said = []
    for kind, great in sorted(kinds.items()):
        art = ents.get(kind) or ents.get("great_tree" if great else "tree") or {}
        for v in art.get("variants") or [{}]:
            for _k, path in files(merge(art, v)):
                said.append(kind + (_k if art.get("picture") or v.get("picture") else "") + hashlib.md5(open(path, "rb").read()).hexdigest())
    return hashlib.md5("|".join(said).encode()).hexdigest()[:8]


def px_of(path):
    """World pixels a texel covers: finer art says so in its name (HiArt.scale_of)."""
    return 1 / 3 if "@3x" in path else 0.5 if "@2x" in path else 1.0


def picture(art):
    """The kind's picture as an array of how solid each world pixel is, or None."""
    if art.get("picture") and OIL:       # as OilLoft stands it: its foot in the middle
        im = Image.open(files(art)[0][1]).convert("RGBA").getchannel("A")
        fx, fy = OIL["feet"][art["picture"]]
        half = max(fx, im.width - fx)
        cut = Image.new("L", (round(half * 2), round(fy) + 24))
        cut.paste(im, (round(half - fx), 0))
        return np.asarray(cut.resize((round(cut.width / 3), round(cut.height / 3)), Image.BOX)) / 255.0
    if art.get("picture") and CLAY:      # as ClayThings stands it: its foot in the middle, and every kind's as far up
        x, y, w, h, fx, fy, _sort = CLAY["at"][art["picture"]]
        half = max(fx, w - fx)
        cut = Image.new("L", (round(half * 2), round(fy) + 24))
        cut.paste(Image.open(CLAY["sheet"]).convert("RGBA").getchannel("A").crop((x, y, x + w, y + h)), (round(half - fx), 0))
        return np.asarray(cut.resize((round(cut.width / 3), round(cut.height / 3)), Image.BOX)) / 255.0
    if art.get("picture"):   # cut out as GlowWood does: its foot in the middle
        x, y, w, h, fx, _fy, px = json.load(open(HERE + "/data/nh_glow.json"))["things"]["at"][art["picture"]]
        half = max(fx, w - fx)
        cut = Image.new("L", (round(half * 2), h))
        cut.paste(Image.open(GLOW).convert("RGBA").getchannel("A").crop((x, y, x + w, y + h)), (round(half - fx), 0))
        return np.asarray(cut.resize((round(cut.width / px), round(h / px)), Image.BOX)) / 255.0
    layers = [Image.open(p).convert("RGBA") for _k, p in files(art)]
    if not layers:
        return None
    w, h = max(i.width for i in layers), max(i.height for i in layers)
    solid = np.zeros((h, w))
    for i in layers:   # stood on the same line, one over the other (TreeView._draw_sprite)
        x, y = (w - i.width) // 2, h - i.height
        solid[y:, x:x + i.width] = np.maximum(solid[y:, x:x + i.width], np.asarray(i)[:, :, 3] / 255.0)
    scale = float(art.get("tex_scale", 0) or 0) or min(px_of(p) for _k, p in files(art))
    if scale != 1.0:
        size = (max(1, round(w * scale)), max(1, round(h * scale)))
        solid = np.asarray(Image.fromarray((solid * 255).astype("uint8")).resize(size, Image.BOX)) / 255.0
    return solid


def covered(solid, foot, left, right, low, high):
    """How much of the box from `left` to `right` of the foot and `low` to `high` above it the picture covers."""
    h, w = solid.shape
    x0, x1 = round(w / 2 + left), round(w / 2 + right)
    y0, y1 = round(h - foot - high), round(h - foot - low)
    part = solid[max(0, y0):max(0, min(h, y1)), max(0, x0):max(0, min(w, x1))]
    return part.sum() / max((x1 - x0) * (y1 - y0), 1)


def cover_of(solid, foot, radius):
    """[up, lean] for one picture, or None when it hides nothing."""
    best = None
    for up in range(int(radius) + 8, FARTHEST + 1):   # clear of its trunk
        hid = covered(solid, foot, -WIDE / 2, WIDE / 2, up, up + TALL)
        if hid < HIDDEN:
            continue
        for out in range(8, WIDEST + 1):
            # Its face is at the front of it, a few pixels ahead of its middle and in its upper half.
            face = max(covered(solid, foot, s * (out + 7) - 5, s * (out + 7) + 5, up + 7, up + 20) for s in (-1, 1))
            if face <= 1.0 - SHOWN:
                # Well hidden, close behind the trunk and a short lean are each worth something.
                score = hid * 40.0 - out - 0.4 * up
                if best is None or score > best[0] + 0.5:
                    best = (score, up, out)
                break
    return [best[1], best[2]] if best else None


def main():
    base = json.load(open(HERE + "/data/art.json"))
    out = {}
    marks = {}
    for path in sorted(glob.glob(HERE + "/tests/world_fixtures/*.json")):
        world = json.load(open(path))
        name = world.get("world_id", "")
        if not world.get("trees") or name in NOT_IN or name in marks:
            continue
        ents = merge(base, world.get("art", {}))["entities"]
        solid = world.get("collision", {})
        kinds = {(t[2] if len(t) > 2 else "tree"): False for t in world["trees"] + world.get("border_trees", [])}
        kinds.update({m.get("type", "great_tree"): True for m in world.get("landmarks", [])})
        OIL.clear()
        CLAY.clear()
        if ents.get("ground", {}).get("render") == "clay":
            CLAY.update(sheet=ents["ground"]["tiles"].replace("res://", HERE + "/") + "things.png", at=json.load(open(ents["ground"]["index"].replace("res://", HERE + "/")))["things"])
        if ents.get("ground", {}).get("render") == "oil":
            OIL.update(at=ents["ground"]["tiles"].replace("res://", HERE + "/"), feet=json.load(open(ents["ground"]["index"].replace("res://", HERE + "/")))["feet"])
        marks[name] = mark_of(kinds, ents)
        found = {}
        for kind, great in sorted(kinds.items()):
            if any(w in kind for w in NOT_THESE):
                continue
            art = ents.get(kind) or ents.get("great_tree" if great else "tree")
            if not art or art.get("float") or art.get("angles") or art.get("card"):
                continue
            base_art = {k: v for k, v in art.items() if k != "variants"}
            arts = [merge(base_art, v) for v in art.get("variants", [{}])]
            pictures = [picture(a) for a in arts]
            foot = float(art.get("foot", -1))
            foot = (8.0 if great else 6.0) if foot < 0 else foot
            if OIL or CLAY:
                foot = 8.0
            elif arts[0].get("picture"):
                q = json.load(open(HERE + "/data/nh_glow.json"))["things"]["at"][arts[0]["picture"]]
                foot = (q[3] - q[5]) / q[6]
            radius = solid.get("kind_radius", {}).get(kind, solid.get("great_tree_radius", 16) if great else solid.get("tree_radius", 7))
            hides = [cover_of(p, foot, radius) if p is not None else None for p in pictures]
            if any(hides):
                found[kind] = hides
        if found:
            out[name] = found
            print("%-12s %s" % (name, "  ".join("%s %s" % (k, " ".join("%d/%d" % tuple(p) if p else "-" for p in v)) for k, v in found.items())))
        else:
            print("%-12s nothing to hide behind" % name)
    with open(HERE + "/data/cover.json", "w") as f:
        f.write('{\n "_comment": "WHAT THE COMPANION CAN HIDE BEHIND (L-14): for each world and kind of tree, a pair for each of its pictures: how far north of its foot to stand to be out of sight, and how far to lean out for its face to show. Made by tools/gen_cover.py from the pictures; don\'t edit it by hand.",\n')
        f.write(' "_of": %s,\n' % json.dumps(marks))
        f.write(",\n".join(' "%s": %s' % (w, json.dumps(k)) for w, k in out.items()))
        f.write("\n}\n")


if __name__ == "__main__":
    main()
