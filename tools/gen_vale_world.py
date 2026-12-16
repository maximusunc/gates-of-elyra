#!/usr/bin/env python3
"""Lay out the Vale: the hub world, a lush, sparse old forest with the Gateway at its heart.

Writes server/priv/world_seeds/vale.json and its test fixture gates-of-elyra/tests/world_fixtures/vale.json.
The art it names is baked by gates-of-elyra/tools/gen_vale.py (tools/pixelart/vale.py).

The shape of the place (3200 x 2600 world px, centred on the Gateway):

  * THE THRESHOLD: a round clearing in the middle, the great gate at its north side. You wake in the GROVE a
    short walk east of it, so the gate is at the edge of the screen from the first moment; the trail between is
    the first thing you see. The Commons lantern stands just south-west of the gate; the finding's warm light
    and the signpost sit on the way.
  * Around it, a forest that thickens toward the edges of the world and thins into GLADES: the Overlook (north
    east, the bench and the leaning pillar), the Hollow (west, the mossy log), the Meadow (south, the basin and
    the fallen stone), the Birchwood (north west, bluebells and a fairy ring), the Pines (the north edge), and
    a big LAKE in the south east. A BROOK runs from a spring in the north down to the lake; the trail to the
    Overlook crosses it on a little footbridge.
  * Nothing is ruled: there are no region washes, the world's edge is a deep wood rather than a treeline ring,
    paths curve (PathShape), water is overlapping organic ponds, and every tree, bush and stone is placed by a
    density field (thick in the woods, thin in the glades, never on a path) with a minimum spacing.
  * Everything upright is a standing sprite (a tree KIND: trees, ferns, flowers, mushrooms, stones, logs, reeds,
    and the props marked "upright"), so the perspective view stands it up. Only litter lies flat.

Deterministic (seeded): re-running gives the same world. Run from the repo root:
    python3 tools/gen_vale_world.py
"""

import json
import math
import os
import random

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SEED_PATH = os.path.join(ROOT, "server/priv/world_seeds/vale.json")
FIXTURE_PATH = os.path.join(ROOT, "gates-of-elyra/tests/world_fixtures/vale.json")
SPRITES = "res://assets/sprites/"

rng = random.Random(0x7A1E)

BOUNDS = ((-1600, -1300), (1600, 1300))
GATE = (0, -70)
SPAWN = (300, 70)

# ---------------------------------------------------------------- places
GLADES = {
    # name: (centre, radius) -- open ground; trees thin out toward the middle
    "threshold": ((0, 10), 300),
    "grove": ((330, 60), 120),
    "commons": ((-370, 220), 160),
    "finding": ((140, 190), 100),
    "overlook": ((900, -760), 200),
    "hollow": ((-1000, 250), 170),
    "meadow": ((-300, 780), 380),
    "birchwood": ((-760, -620), 150),
    "spring": ((-260, -1030), 110),
    "lakeshore": ((420, 820), 170),
    "pond": ((450, 250), 90),
}

# ---------------------------------------------------------------- water
def pond_seed(c):
    return (c[0] * 0.013 + c[1] * 0.021) % math.tau


def pond_radius_at(a, r, seed):
    """PondShape.radius_at: the one bank formula the client, collision and the server's pal sim all read."""
    return r * (1.0 + 0.11 * math.sin(3 * a + seed) + 0.06 * math.sin(5 * a - seed * 1.7) + 0.035 * math.sin(8 * a + seed * 2.3))


def in_pond(p, pond, pad=0.0):
    c, r = pond["center"], pond["radius"]
    dx, dy = p[0] - c[0], p[1] - c[1]
    d = math.hypot(dx, dy)
    if d < 1e-6:
        return True
    return d < pond_radius_at(math.atan2(dy, dx), r, pond_seed(c)) + pad


POND_COLOR = [0.24, 0.42, 0.44]
ponds = []


def add_pond(c, r):
    ponds.append({"center": [round(c[0]), round(c[1])], "radius": round(r), "color": POND_COLOR})


# the fishing pond just south-east of where you wake (the starter rod's post stands on its north-west bank)
FISH_POND = (450, 250)
add_pond(FISH_POND, 50)
add_pond((492, 270), 30)

# the lake in the south east: a few big overlapping bodies make one water with a wandering shore
for c, r in (((760, 900), 170), ((960, 820), 150), ((600, 1010), 120), ((1110, 960), 130), ((880, 1080), 140),
             ((700, 760), 90), ((1210, 800), 80), ((900, 1010), 110)):
    add_pond(c, r)

# the hollow's still pool
add_pond((-1160, 430), 60)
add_pond((-1110, 470), 40)

# the spring in the north, and the brook it feeds, winding down to the lake
SPRING = (-260, -1060)
add_pond(SPRING, 54)
BROOK = [(-230, -1010), (-150, -900), (-60, -820), (60, -790), (180, -760), (300, -700), (380, -610),
         (440, -500), (520, -420), (640, -380), (740, -300), (790, -180), (800, -40), (850, 80),
         (930, 200), (960, 340), (930, 480), (890, 600), (840, 720)]
BRIDGE = (240, -735)        # where the Overlook trail crosses (the brook runs east-west here)


def _brook_points(step=20.0):
    pts = []
    for (a, b) in zip(BROOK, BROOK[1:]):
        n = max(1, int(math.dist(a, b) / step))
        for k in range(n):
            t = k / n
            pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    pts.append(BROOK[-1])
    return pts


for i, p in enumerate(_brook_points()):
    if math.dist(p, BRIDGE) < 36:
        continue   # the footbridge's gap: dry ground under the planks
    w = 21 + 5 * math.sin(i * 0.7) + 3 * math.sin(i * 1.9) + min(10, i * 0.25)
    add_pond(p, w)

# ---------------------------------------------------------------- paths
PATH_COLOR = [0.5, 0.42, 0.3]
TRAILS = [
    # the first walk: from where you wake, past the signpost, to the gate
    [SPAWN, (200, 40), (110, 30), (40, 0), (GATE[0], GATE[1] + 60)],
    # gate -> the Commons -> the Meadow
    [(-20, 0), (-150, 120), (-260, 200), (-300, 380), (-320, 560), (-300, 700)],
    # a short spur off it to the Commons' fire
    [(-260, 200), (-300, 210), (-322, 212)],
    # gate -> west, through the Hollow
    [(-60, -10), (-300, -40), (-560, 40), (-800, 150), (-990, 240)],
    # gate -> north east, over the brook, up to the Overlook
    [(40, -40), (150, -230), (220, -450), (240, -620), (BRIDGE[0], BRIDGE[1] + 40), (BRIDGE[0], BRIDGE[1] - 40),
     (300, -830), (520, -860), (720, -800), (880, -760)],
    # gate -> north west, into the Birchwood and on to the spring
    [(-40, -60), (-260, -260), (-520, -460), (-760, -600), (-600, -820), (-380, -980)],
    # the grove -> the pond's bank -> down to the lakeshore
    [SPAWN, (380, 160), (380, 330), (360, 520), (430, 730)],
    # the Meadow -> along the south to the lakeshore, and on down to the water's edge
    [(-300, 700), (-60, 820), (180, 800), (430, 730), (520, 760), (585, 775)],
]


def path_segments():
    segs = []
    for tr in TRAILS:
        for a, b in zip(tr, tr[1:]):
            segs.append({"from": [round(a[0]), round(a[1])], "to": [round(b[0]), round(b[1])], "color": PATH_COLOR})
    return segs


def dist_to_seg(p, a, b):
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    l2 = dx * dx + dy * dy
    t = 0 if l2 == 0 else max(0, min(1, ((p[0] - ax) * dx + (p[1] - ay) * dy) / l2))
    return math.hypot(p[0] - ax - dx * t, p[1] - ay - dy * t)


def path_dist(p):
    best = 1e9
    for tr in TRAILS:
        for a, b in zip(tr, tr[1:]):
            best = min(best, dist_to_seg(p, a, b))
    return best


def water_dist(p):
    """Rough distance to the nearest water's edge (negative inside)."""
    best = 1e9
    for pd in ponds:
        c = pd["center"]
        dx, dy = p[0] - c[0], p[1] - c[1]
        d = math.hypot(dx, dy)
        edge = pond_radius_at(math.atan2(dy, dx), pd["radius"], pond_seed(c)) if d > 1e-6 else pd["radius"]
        best = min(best, d - edge)
    return best


# ---------------------------------------------------------------- noise
def _hash(ix, iy, s):
    h = (ix * 374761393 + iy * 668265263 + s * 2147483647) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def vnoise(x, y, scale, s=0):
    fx, fy = x / scale, y / scale
    ix, iy = math.floor(fx), math.floor(fy)
    tx, ty = fx - ix, fy - iy
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    a = _hash(ix, iy, s) * (1 - tx) + _hash(ix + 1, iy, s) * tx
    b = _hash(ix, iy + 1, s) * (1 - tx) + _hash(ix + 1, iy + 1, s) * tx
    return a * (1 - ty) + b * ty


def fbm(x, y, scale, s=0):
    return (vnoise(x, y, scale, s) * 0.6 + vnoise(x, y, scale / 2.3, s + 7) * 0.3 + vnoise(x, y, scale / 5.1, s + 13) * 0.1)


def smooth(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- the forest's density
def edge_dist(p):
    (x0, y0), (x1, y1) = BOUNDS
    return min(p[0] - x0, x1 - p[0], p[1] - y0, y1 - p[1])


def density(p):
    """0..1: how wooded this spot is. Deep wood at the world's edge, groves and glades in between."""
    # groves with open ground between them: the inner wood is clumps you can see past, not a wall of canopy
    d = 0.04 + (fbm(p[0], p[1], 380, 1) - 0.5) * 2.0 + (vnoise(p[0], p[1], 150, 5) - 0.5) * 1.0
    # the deep wood that is the world's edge, its inner boundary wandering in and out
    reach = 200 + 120 * fbm(p[0], p[1], 300, 2)
    d += smooth(reach, 40, edge_dist(p)) * 1.3
    for (c, r) in GLADES.values():
        k = math.dist(p, c) / r
        d -= (1 - smooth(0.7, 1.4, k)) * 1.2
    # every path runs through open ground, so you can always see where it goes
    pd = path_dist(p)
    d -= (1 - smooth(30, 120, pd)) * 0.9
    return max(0.0, min(1.0, d))


# ---------------------------------------------------------------- tree species, by where they grow
def species_at(p, rr):
    wd = water_dist(p)
    if wd < 90 and rr.random() < 0.55:
        return "willow"
    birch = fbm(p[0], p[1], 520, 21) + (0.35 if math.dist(p, GLADES["birchwood"][0]) < 520 else 0)
    if birch > 0.82:
        return "birch"
    pine = (0.5 if p[1] < -1000 else 0) + (0.25 if p[1] < -800 and p[0] > 300 else 0) + fbm(p[0], p[1], 360, 23) * 0.6
    if pine > 0.68:
        return "fir"
    if rr.random() < 0.08:
        return "birch"
    return "oak" if fbm(p[0], p[1], 480, 25) + (0.15 if p[0] < 0 else -0.1) > 0.5 else "beech"


# crown radius (spacing), trunk collision radius
TREE_SIZE = {"oak": (44, 9), "beech": (38, 8), "birch": (22, 5), "fir": (26, 7), "willow": (44, 8), "hawthorn": (24, 5)}

# ---------------------------------------------------------------- placing
placed = []     # [(x, y, kind, spacing)]


def clear_of(p, r, kinds=None):
    for (x, y, k, s) in placed:
        if kinds is not None and k not in kinds:
            continue
        if math.hypot(p[0] - x, p[1] - y) < r + s:
            return False
    return True


def on_land(p, pad=8.0):
    if edge_dist(p) < 6:
        return False
    return all(not in_pond(p, pd, pad) for pd in ponds)


KEEP_CLEAR = []   # [(x, y, r)]: props and spawn points nothing may sit on


def kept_clear(p, extra=0.0):
    return any(math.hypot(p[0] - x, p[1] - y) < r + extra for (x, y, r) in KEEP_CLEAR)


# The props: ids, labels and lore kept from the old Vale (the companion's memory keys off the id); new homes.
PROPS = [
    {"id": "signpost", "type": "signpost", "position": [118, 6], "color": [0.58, 0.43, 0.3], "label": "a leaning signpost",
     "tags": ["made"], "upright": True, "shadow": 9},
    {"id": "dig_mound", "type": "dig_mound", "position": [420, -40], "color": [0.45, 0.34, 0.24], "label": "a mound of loose earth",
     "tags": ["earth", "odd"], "interactive": True,
     "lore": "The soil here is freshly turned and soft — something might be buried just under it. A digging shape could help.",
     "affordances": {"fox": "unearth"},
     "form_effects": {"unearth": {
         "hint": "Your fox-formed companion digs at the loose earth — and noses up a smooth, cool stone.",
         "spent_hint": "The earth here is already turned over.",
         "reveal": {"id": "unearthed_curio", "label": "a smooth, cool stone", "type": "chime_stone", "color": [0.66, 0.7, 0.78],
                    "tags": ["shiny", "stone"], "lore": "A river-worn stone, still cool from the earth — your companion nosed it up with pride.",
                    "offset": [22, -6]}}}, "upright": True, "shadow": 12},
    {"id": "berry_bush", "type": "berry_bush", "position": [520, 20], "color": [0.3, 0.46, 0.3], "label": "a bush heavy with berries",
     "tags": ["food", "plant"], "interactive": True,
     "lore": "The branches are alive with small movement, and it all goes still when you step close.",
     "affordances": {"cat": "coax"},
     "form_effects": {"coax": {
         "hint": "Your cat-formed companion folds its paws and goes statue-still beneath the branches — until the bush forgets it's there and fills, all at once, with birdsong.",
         "spent_hint": "The birds know that shape now. They keep their song to themselves."}}, "upright": True, "shadow": 16},
    {"id": "chime_stone", "type": "chime_stone", "position": [230, -110], "color": [0.66, 0.7, 0.78], "label": "a humming stone",
     "tags": ["sound", "stone"], "upright": True, "shadow": 9},
    {"id": "mushrooms", "type": "mushrooms", "position": [-640, -560], "color": [0.86, 0.34, 0.32], "label": "a ring of red mushrooms",
     "tags": ["fungus", "odd"], "upright": True, "shadow": 0, "solid": False},
    {"id": "crystal", "type": "crystal", "position": [150, 200], "color": [0.62, 0.86, 0.8], "label": "a strange, warm light",
     "tags": ["shiny", "light"], "upright": True, "shadow": 10},
    {"id": "lantern", "type": "lantern", "position": [-380, 200], "color": [0.95, 0.78, 0.42], "label": "the common fire",
     "tags": ["light", "made", "warm"], "upright": True, "shadow": 9},
    {"id": "bench", "type": "bench", "position": [870, -770], "color": [0.55, 0.4, 0.28], "label": "a weathered bench",
     "tags": ["made", "rest"], "upright": True, "shadow": 15},
    {"id": "log", "type": "log", "position": [-1000, 300], "color": [0.46, 0.34, 0.26], "label": "a mossy fallen log",
     "tags": ["wood", "rest"], "interactive": True,
     "lore": "The trunk is hollow all the way through, and something pale is growing deep in the dark of it. Too narrow for a hand.",
     "affordances": {"rabbit": "wriggle"},
     "form_effects": {"wriggle": {
         "hint": "Your rabbit-formed companion folds itself into the hollow, wriggles, and backs out nosing a cluster of pale mushrooms into the light.",
         "spent_hint": "The hollow is empty now — just cool wood and the smell of moss.",
         "reveal": {"id": "hollow_mushrooms", "label": "a cluster of pale mushrooms", "type": "mushrooms", "color": [0.86, 0.84, 0.76],
                    "tags": ["fungus", "odd"], "lore": "Pale as candle wax, and cold to the touch. They grew their whole lives in the dark of the log.",
                    "offset": [-6, 20]}}}, "upright": True, "shadow": 18},
    {"id": "wildflowers", "type": "wildflowers", "position": [-250, 800], "color": [0.88, 0.46, 0.58], "label": "a patch of wildflowers",
     "tags": ["flower", "fragrant"], "upright": True, "shadow": 0},
    {"id": "basin", "type": "basin", "position": [-430, 830], "color": [0.7, 0.74, 0.8], "label": "a quiet stone basin",
     "tags": ["water", "still"], "upright": True, "shadow": 11},
    {"id": "fallen_stone", "type": "rubble_pile", "position": [-150, 690], "color": [0.56, 0.56, 0.58], "label": "a fallen stone, half-sunk in moss",
     "tags": ["stone", "old"], "interactive": True,
     "lore": "It has lain here long enough for the moss to close over its edges. There's a seam of dry earth beneath the lip — it hasn't always lain face-down.",
     "affordances": {"wolf": "heave"},
     "form_effects": {"heave": {
         "hint": "Your wolf-formed companion sets its shoulder to the stone and heaves — and the underside comes up carved.",
         "spent_hint": "The stone lies where your companion rolled it, carved face to the sky.",
         "reveal": {"id": "uncovered_carving", "label": "a weathered carving", "type": "carving", "color": [0.6, 0.58, 0.54],
                    "tags": ["made", "old", "odd"],
                    "lore": "Two shapes walking, cut deep enough to outlast the weather — a tall one, and a low one at its heel. Whoever cut it knew the feeling.",
                    "offset": [30, 10]}}}, "upright": True, "shadow": 16},
    {"id": "leaning_pillar", "type": "broken_pillar", "position": [990, -850], "color": [0.68, 0.66, 0.62], "label": "a leaning pillar, broken off short",
     "tags": ["made", "old", "high"], "interactive": True,
     "lore": "Whatever it held up is long gone. It stands a little taller than you can reach — from the top of it you could see the whole overlook.",
     "affordances": {"bird": "survey"},
     "form_effects": {"survey": {
         "hint": "Your bird-formed companion drops onto the pillar top, turns once against the sky, and comes back low and insistent — there's something out in the far grass.",
         "spent_hint": "Your companion has already shown you what it saw from up there.",
         "reveal": {"id": "spotted_blooms", "label": "a hidden flush of late blooms", "type": "wildflowers", "color": [0.92, 0.72, 0.84],
                    "tags": ["flower", "fragrant", "hidden"],
                    "lore": "Deep in the grass where nothing walks, a whole drift of them, opened for no one. You'd never have found this from the ground.",
                    "position": [1110, -1010]}}}, "upright": True, "shadow": 11},
    {"id": "rod_post", "type": "rod_post", "position": [400, 204], "color": [0.52, 0.4, 0.28], "label": "a fishing rod resting on a post",
     "tags": ["made"], "interactive": True, "gives": "rod",
     "lore": "A weathered post at the pond's edge, with a hook worn smooth where a rod has rested.", "upright": True, "shadow": 6},
    # flat: the footbridge over the brook (walked on, so it lies in the ground layer under everyone)
    {"id": "footbridge", "type": "vale_bridge", "position": [BRIDGE[0], BRIDGE[1] + 22], "color": [0.55, 0.4, 0.28],
     "label": "a plank footbridge", "tags": ["made"], "solid": False},
]
for it in PROPS:
    KEEP_CLEAR.append((it["position"][0], it["position"][1], 26))
KEEP_CLEAR += [(GATE[0], GATE[1], 120), (GATE[0], GATE[1] + 60, 60), (SPAWN[0], SPAWN[1], 46), (BRIDGE[0], BRIDGE[1], 48),
               (SPRING[0] + 70, SPRING[1] + 40, 30)]
# the seats round the Commons lantern, and the reveals' landing spots, stay open
for it in PROPS:
    rv = it.get("form_effects", {})
    for fx in rv.values():
        r = fx.get("reveal")
        if r:
            pos = r.get("position") or [it["position"][0] + r["offset"][0], it["position"][1] + r["offset"][1]]
            KEEP_CLEAR.append((pos[0], pos[1], 20))

# ---------------------------------------------------------------- trees
trees = []
landmarks = [
    {"type": "great_oak", "position": [-1060, 120]},     # the Old Oak over the Hollow
    {"type": "great_beech", "position": [1120, -560]},   # the great beech by the Overlook
    {"type": "great_oak", "position": [-120, -420]},     # the one you see over the gate from the clearing
    {"type": "great_beech", "position": [-620, 1040]},   # the meadow's south rim
]
for lm in landmarks:
    placed.append((lm["position"][0], lm["position"][1], "great", 80))
    KEEP_CLEAR.append((lm["position"][0], lm["position"][1], 30))


def try_tree(p, kind, scale=1.0):
    sp, _ = TREE_SIZE[kind]
    sp *= scale
    if not on_land(p, 14 if kind != "willow" else 8):
        return False
    if kept_clear(p, 10) or path_dist(p) < 22:
        return False
    if not clear_of(p, sp * 0.62):
        return False
    placed.append((p[0], p[1], kind, sp * 0.62))
    trees.append([round(p[0]), round(p[1]), "vale_" + kind])
    return True


# dart-throwing over the whole world: denser where the wood is denser
(x0, y0), (x1, y1) = BOUNDS
cands = []
for _ in range(60000):
    cands.append((rng.uniform(x0 + 8, x1 - 8), rng.uniform(y0 + 8, y1 - 8)))
for p in cands:
    d = density(p)
    if rng.random() > d * d * 0.75 + 0.004:
        continue
    kind = species_at(p, rng)
    # a hawthorn where a glade gives way to the wood
    if 0.12 < d < 0.4 and rng.random() < 0.3:
        kind = "hawthorn"
    try_tree(p, kind, 1.0 if d > 0.6 else 1.4)

# the wood goes on past the edge: a band of trees just outside the bounds, so a view from inside (the perspective
# view) never sees out onto bare ground
OUTER = 150
for _ in range(9000):
    p = (rng.uniform(x0 - OUTER, x1 + OUTER), rng.uniform(y0 - OUTER, y1 + OUTER))
    if edge_dist(p) > -12:
        continue
    kind = species_at(p, rng)
    if kind == "willow":
        kind = "oak"
    sp = TREE_SIZE[kind][0] * 0.62
    if clear_of(p, sp):
        placed.append((p[0], p[1], kind, sp))
        trees.append([round(p[0]), round(p[1]), "vale_" + kind])

# ---------------------------------------------------------------- understory
under = []


def try_under(p, kind, spacing, solid_r=0.0):
    if not on_land(p, 6 if not kind.startswith("reeds") else -3):
        return False
    if kept_clear(p, 4) or path_dist(p) < (14 if solid_r == 0 else 24):
        return False
    # never on a trunk; soft things may tuck in under a crown
    for (x, y, k, s) in placed:
        lim = spacing + (TREE_SIZE[k][1] + 4 if k in TREE_SIZE else (20 if k == "great" else s))
        if math.hypot(p[0] - x, p[1] - y) < lim:
            return False
    placed.append((p[0], p[1], kind, spacing))
    under.append([round(p[0]), round(p[1]), "vale_" + kind])
    return True


def pick(options):
    tot = sum(w for _, w in options)
    r = rng.random() * tot
    for o, w in options:
        r -= w
        if r <= 0:
            return o
    return options[-1][0]


FOREST_FLOOR = [("fern_a", 10), ("fern_b", 7), ("fern_c", 8), ("bush_a", 4), ("bush_b", 3), ("bush_c", 2),
                ("mushrooms_red", 2), ("mushrooms_tan", 3), ("rock_a", 2), ("rock_b", 2), ("stump", 1.2), ("log", 0.8),
                ("log_b", 0.8), ("grass_c", 2), ("bluebells", 1)]
GLADE_EDGE = [("grass_a", 6), ("grass_b", 5), ("bush_bloom", 2), ("bush_berry", 1.5), ("bush_a", 3), ("foxglove", 1),
              ("campion", 1.5), ("fern_a", 3), ("rock_a", 1), ("rocks", 0.8)]
OPEN = [("grass_a", 5), ("grass_c", 6), ("daisies", 5), ("buttercups", 5), ("meadow_mix", 4), ("campion", 2),
        ("rock_b", 0.8), ("boulder", 0.25)]
BIRCH_FLOOR = [("bluebells", 8), ("fern_c", 5), ("grass_c", 4), ("mushrooms_tan", 2), ("rock_b", 1)]
SOLID = {"rock_a": 7, "rock_b": 5, "boulder": 15, "rocks": 10, "log": 10, "log_b": 9, "stump": 7}

for _ in range(52000):
    p = (rng.uniform(x0 + 10, x1 - 10), rng.uniform(y0 + 10, y1 - 10))
    d = density(p)
    birchy = math.dist(p, GLADES["birchwood"][0]) < 480
    if d > 0.55:
        if rng.random() > 0.11:
            continue
        kind = pick(BIRCH_FLOOR if birchy and rng.random() < 0.6 else FOREST_FLOOR)
    elif d > 0.18:
        if rng.random() > 0.12:
            continue
        kind = pick(GLADE_EDGE)
    else:
        if rng.random() > 0.035:
            continue
        kind = pick(OPEN)
    # flowers come in drifts: a few of the same kind round the first
    n = 1
    if kind in ("daisies", "buttercups", "bluebells", "campion", "meadow_mix", "fern_a", "fern_c", "grass_c", "foxglove"):
        n = rng.randint(2, 5)
    sp = 9 if kind not in SOLID else SOLID[kind] + 6
    for k in range(n):
        q = p if k == 0 else (p[0] + rng.gauss(0, 16), p[1] + rng.gauss(0, 11))
        try_under(q, kind, sp, SOLID.get(kind, 0))

# the Meadow: drifts of flowers through its grass, thickest toward the middle
MEADOW_C, MEADOW_R = GLADES["meadow"]
MEADOW_MIX = [("daisies", 4), ("buttercups", 4), ("meadow_mix", 3), ("campion", 2), ("grass_a", 2), ("grass_c", 2)]
for _ in range(45):
    a = rng.uniform(0, math.tau)
    rr = MEADOW_R * 0.85 * math.sqrt(rng.random())
    c = (MEADOW_C[0] + math.cos(a) * rr, MEADOW_C[1] + math.sin(a) * rr * 0.8)
    kind = pick(MEADOW_MIX)
    for k in range(rng.randint(2, 5)):
        q = (c[0] + rng.gauss(0, 24), c[1] + rng.gauss(0, 15))
        try_under(q, kind if rng.random() < 0.7 else pick(MEADOW_MIX), 11)

# reeds along every shore, in clumps
for pd in ponds:
    c, r = pd["center"], pd["radius"]
    for k in range(int(r * 0.12) + 1):
        if rng.random() < 0.5:
            continue
        a = rng.uniform(0, math.tau)
        edge = pond_radius_at(a, r, pond_seed(c))
        p = (c[0] + math.cos(a) * (edge + 2), c[1] + math.sin(a) * (edge + 2))
        if any(in_pond(p, o, -2) for o in ponds):
            continue
        try_under(p, "reeds" if rng.random() < 0.6 else "reeds_b", 10)

# the Commons: log seats round the lantern
for (dx, dy, kind) in ((-50, 26, "log_b"), (44, 30, "log"), (-2, 58, "log_b")):
    p = (-380 + dx, 200 + dy)
    placed.append((p[0], p[1], kind, 14))
    under.append([round(p[0]), round(p[1]), "vale_" + kind])

# the Threshold: a few old standing stones round the clearing's rim, half lost in grass
for k in range(7):
    a = -math.pi * 0.95 + k / 6 * math.pi * 0.9 + math.pi
    p = (GATE[0] + math.cos(a) * 240, GATE[1] + 70 + math.sin(a) * 190)
    if path_dist(p) > 30 and on_land(p):
        placed.append((p[0], p[1], "standing", 12))
        under.append([round(p[0]), round(p[1]), "vale_rock_a" if k % 2 else "vale_boulder"])

trees_all = trees + under
trees_all.sort(key=lambda t: (t[1], t[0]))

# ---------------------------------------------------------------- the art block
def tree_variants(names):
    return [{"trunk": SPRITES + "vale_%s_trunk.png" % n, "canopy": SPRITES + "vale_%s_canopy.png" % n} for n in names]


def plant(name, sway, shadow, shade=0, litter=False):
    e = {"render": "sprite", "sprite": SPRITES + "vale_u_%s.png" % name, "sway": sway, "shadow": shadow, "ground_shade": shade,
         "small": True}
    if litter:
        e["litter"] = True
    return e


entities = {
    "portal": {"frame_tint": [0.96, 1.0, 0.94]},
    "ground": {
        "render": "pixel",
        "terrain": SPRITES + "vale_terrain.png",
        "tile": 128,
        "details": SPRITES + "vale_details.png",
        "details_index": "res://data/vale_details.json",
        "shade": 0.9,
        "shade_floor": 0.4,
        "shade_floor_kind": 1,
        "dapple": 0.32,
        "ramps": None,      # filled from the art module's GROUND_RAMPS below
        "accents": None,
        "patches": {"lush": {"scale": 0.0042, "threshold": 0.6}, "meadow": {"scale": 0.0034, "threshold": 0.64},
                    "dirt": {"scale": 0.006, "threshold": 2.0}},
        "clump": {"scale": 0.012, "dark": 0.36, "light": 0.64},
        "scatter": {
            "density": 0.9,
            "open": [
                {"names": ["tuft_a", "tuft_b", "tuft_c"], "weight": 40, "count": [4, 10], "sway": 0.3, "tinted": True},
                {"names": ["clover"], "weight": 12, "count": [2, 6]},
                {"names": ["pebbles", "pebble"], "weight": 6},
                {"names": ["petals"], "weight": 5, "count": [1, 3]},
                {"names": ["leaf_gold", "leaf_green", "leaves"], "weight": 6, "count": [1, 3]},
                {"names": ["twig"], "weight": 3},
            ],
            "grass_tint": [0.8, 0.96, 0.7],
            "under_trees": {"names": ["leaf_gold", "leaf_rust", "leaf_green", "leaves", "acorn", "twig"], "ring": []},
            "path_edge": ["pebbles", "pebble", "pebbles", "leaf_gold"],
            "reeds": [],
            "lilies": ["lily", "lily", "lily_b", "lily_bloom"],
        },
    },
    "understory": {"render": "sprite", "prefix": SPRITES + "vale_u_", "types": [], "density": 0.0},
    "ambient_life": {
        "butterflies": {"count": 10, "colors": [[0.98, 0.9, 0.5], [0.98, 0.98, 0.94], [0.96, 0.66, 0.34], [0.72, 0.8, 1.0], [0.92, 0.7, 0.86]]},
        "fireflies": {"count": 18, "color": [0.92, 1.0, 0.6]},
        "clouds": {"count": 6, "alpha": 0.1, "speed": 7},
        "leaves": {"rate": 0.45, "colors": [[0.62, 0.72, 0.32], [0.82, 0.68, 0.3], [0.74, 0.5, 0.26]]},
    },
    "water": {"render": "sprite", "tile": SPRITES + "vale_pond.png", "world_tile": 64},
    "pool": {"render": "sprite", "tile": SPRITES + "vale_pond.png", "world_tile": 64},
    "river": {"render": "sprite", "tile": SPRITES + "vale_pond.png", "world_tile": 64},
    "props": {"render": "sprite", "prefix": SPRITES + "vale_prop_",
              "types": ["signpost", "dig_mound", "berry_bush", "chime_stone", "mushrooms", "crystal", "lantern", "bench",
                        "log", "wildflowers", "basin", "rubble_pile", "carving", "broken_pillar", "rod_post", "vale_bridge"]},
    # the plain "tree" (any fallback) is an oak
    "tree": {"render": "sprite", "see_through": True, "sway": 0.5, "shadow": 22, "ground_shade": 40, "litter": True,
             "variants": tree_variants(["oak_a", "oak_b", "oak_c"])},
    "vale_oak": {"render": "sprite", "see_through": True, "sway": 0.5, "shadow": 22, "ground_shade": 42, "litter": True,
                 "variants": tree_variants(["oak_a", "oak_b", "oak_c"])},
    "vale_beech": {"render": "sprite", "see_through": True, "sway": 0.55, "shadow": 19, "ground_shade": 36, "litter": True,
                   "variants": tree_variants(["beech_a", "beech_b", "beech_c"])},
    "vale_birch": {"render": "sprite", "see_through": True, "sway": 0.8, "shadow": 12, "ground_shade": 22, "litter": True,
                   "variants": tree_variants(["birch_a", "birch_b", "birch_c"])},
    "vale_fir": {"render": "sprite", "see_through": True, "sway": 0.3, "shadow": 15, "ground_shade": 28,
                 "variants": tree_variants(["fir_a", "fir_b", "fir_c"])},
    "vale_willow": {"render": "sprite", "see_through": True, "sway": 0.7, "shadow": 22, "ground_shade": 40, "litter": True,
                    "variants": tree_variants(["willow_a", "willow_b"])},
    "vale_hawthorn": {"render": "sprite", "see_through": True, "sway": 0.45, "shadow": 12, "ground_shade": 20,
                      "variants": tree_variants(["hawthorn_a", "hawthorn_b", "hawthorn_c"])},
    "great_oak": {"render": "sprite", "see_through": True, "sway": 0.25, "shadow": 46, "variants": tree_variants(["great_oak"])},
    "great_beech": {"render": "sprite", "see_through": True, "sway": 0.25, "shadow": 42, "variants": tree_variants(["great_beech"])},
}
PLANTS = {
    "fern_a": (0.25, 6), "fern_b": (0.25, 7), "fern_c": (0.25, 5), "grass_a": (0.35, 0), "grass_b": (0.35, 0),
    "grass_c": (0.35, 0), "daisies": (0.3, 0), "buttercups": (0.3, 0), "campion": (0.3, 0), "meadow_mix": (0.3, 0),
    "foxglove": (0.3, 0), "bluebells": (0.3, 0), "bush_a": (0.15, 9), "bush_b": (0.15, 11), "bush_c": (0.15, 8),
    "bush_berry": (0.15, 9), "bush_bloom": (0.15, 9), "mushrooms_red": (0.0, 0), "mushrooms_tan": (0.0, 0),
    "rock_a": (0.0, 8), "rock_b": (0.0, 6), "boulder": (0.0, 15), "rocks": (0.0, 11), "log": (0.0, 14), "log_b": (0.0, 12),
    "stump": (0.0, 8), "reeds": (0.3, 0), "reeds_b": (0.3, 0),
}
for name, (sway, shadow) in PLANTS.items():
    entities["vale_" + name] = plant(name, sway, shadow, 10 if name.startswith("bush") else 0)

# the art module's ground colours (kept there so the tiles and their ramps live together)
import sys  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "gates-of-elyra/tools/pixelart"))
import vale as vale_art  # noqa: E402
entities["ground"]["ramps"] = vale_art.GROUND_RAMPS
entities["ground"]["accents"] = vale_art.GROUND_ACCENTS

kind_radius = {"vale_" + k: v[1] for k, v in TREE_SIZE.items()}
for name in PLANTS:
    kind_radius["vale_" + name] = SOLID.get(name, 0)

art = {
    "palette": {
        "ground_top": [0.36, 0.53, 0.25], "ground_bottom": [0.29, 0.46, 0.21],
        "foliage_dark": [0.17, 0.34, 0.24], "foliage_mid": [0.30, 0.50, 0.28], "foliage_light": [0.48, 0.64, 0.30],
        "bark": [0.37, 0.27, 0.21], "water": [0.22, 0.4, 0.42], "rim": [1.0, 0.96, 0.82],
        "shadow": [0.06, 0.12, 0.1], "water_rim": [0.72, 0.84, 0.76, 0.42],
    },
    "light": {"shadow_alpha": 0.22, "rim_strength": 0.2},
    "entities": entities,
    "daycycle": {
        "enabled": True, "period_sec": 600, "loop": True,
        "stops": [
            {"t": 0.0, "tint": [1.06, 1.02, 0.88], "vignette": [0.05, 0.07, 0.04], "vstrength": 0.24},
            {"t": 0.6, "tint": [1.07, 1.01, 0.85], "vignette": [0.06, 0.07, 0.04], "vstrength": 0.26},
            {"t": 1.0, "tint": [0.93, 0.84, 0.8], "vignette": [0.1, 0.07, 0.1], "vstrength": 0.36},
        ],
    },
}

# ---------------------------------------------------------------- regions (for the companion's discovery bond)
def rect(c, r):
    return {"min": [round(c[0] - r), round(c[1] - r)], "max": [round(c[0] + r), round(c[1] + r)]}


regions = []
for rid, key, r in (("threshold", "threshold", 220), ("grove", "grove", 110), ("finding", "finding", 90),
                    ("commons", "commons", 120), ("overlook", "overlook", 200), ("hollow", "hollow", 200),
                    ("meadow", "meadow", 280), ("birchwood", "birchwood", 260), ("spring", "spring", 130),
                    ("lakeshore", "lakeshore", 200)):
    regions.append(dict({"id": rid}, **rect(GLADES[key][0], r)))
regions.insert(2, dict({"id": "pals"}, **rect((200, -90), 110)))
regions.append(dict({"id": "pines"}, **{"min": [-700, -1300], "max": [1600, -1000]}))

# ---------------------------------------------------------------- ambient pals: the old ones, re-homed
old = json.load(open(SEED_PATH))
pals = old["ambient_pals"]
HOMES = [((200, -90), 110), ((330, -10), 90), ((-760, -620), 140), ((-1000, 300), 120), ((-300, 760), 200),
         ((880, -700), 140), ((420, 640), 140), ((-260, -980), 100), ((-560, 120), 120), ((700, -200), 110)]
for i, pal in enumerate(pals):
    (c, rr) = HOMES[i % len(HOMES)]
    for _ in range(200):
        p = (c[0] + rng.uniform(-rr * 0.6, rr * 0.6), c[1] + rng.uniform(-rr * 0.6, rr * 0.6))
        if on_land(p, 20) and clear_of(p, 6):
            break
    pal["home"] = [round(p[0]), round(p[1])]
    pal["roam_radius"] = min(160, round(rr * 0.9))

# ---------------------------------------------------------------- the spec
spec = {
    "_comment": "The Vale: the hub world, a lush, sparse old forest with the Gateway in a clearing at its heart. You wake in "
                "the grove a short walk east of the gate; around the clearing the wood opens into glades (the Overlook, the "
                "Hollow, the Meadow, the Birchwood, the spring, the lakeshore) and thickens into deep forest at the edges. "
                "GENERATED by tools/gen_vale_world.py (layout) over gates-of-elyra/tools/gen_vale.py (art): edit those, "
                "not this file.",
    "world_id": "vale",
    "_chopping_comment": "The Vale is the companion's place: its trees are for keeping, so no axe works here (home building; Server.Harvest).",
    "chopping": False,
    "_regions_comment": "Named AREAS for new-area discovery (a bond source): the companion's bond deepens the first time it reaches each. "
                        "Rectangles in world space, first match wins; no tints (the ground carries the mood).",
    "regions": regions,
    "bounds": {"min": list(BOUNDS[0]), "max": list(BOUNDS[1])},
    "_border_comment": "No treeline ring: the world's edge is the deep wood the generator grows there.",
    "border": {"ring": False},
    "collision": {"tree_radius": 7, "great_tree_radius": 18, "pond_blocks": True, "body_radius": 6, "margin": 2,
                  "kind_radius": kind_radius},
    "landmarks": landmarks,
    "ground_color": [0.33, 0.49, 0.24],
    "music": old.get("music", {"track": "res://assets/music/vale.ogg", "volume_db": -22}),
    "art": art,
    "atmosphere": {
        "day_tint": [1.06, 1.02, 0.88],
        "vignette": {"strength": 0.24, "color": [0.05, 0.07, 0.04]},
        "wind": {"strength": 2.4, "speed": 1.0},
        "ground_noise": {"contrast": 0.1, "tint": [0.26, 0.34, 0.2]},
        "pollen": {"amount": 30, "color": [1.0, 0.96, 0.78]},
        "glow": {"pulse_speed": 1.3},
    },
    "player_spawn": list(SPAWN),
    "companion_spawn": [SPAWN[0] - 28, SPAWN[1] + 18],
    "ponds": ponds,
    "path_meander": 12,
    "paths": path_segments(),
    "trees": trees_all,
    "_props_comment": "Each has a stable 'id' (the companion's memory keys off it). 'upright' props stand in the depth-sorted "
                      "layer as their own sprites (Scenery._add_upright_props), so you walk behind them and a perspective "
                      "view stands them up; the footbridge lies flat.",
    "props": PROPS,
    "_gateway_comment": old.get("_gateway_comment", ""),
    "gateway": dict(old["gateway"], position=list(GATE)),
    "_ambient_pals_comment": old.get("_ambient_pals_comment", ""),
    "ambient_pals": pals,
}

def compact_json(obj):
    """Indented JSON, but any list of plain numbers/strings (a point, a colour, a tree) kept on one line."""
    import re
    text = json.dumps(obj, indent=1, ensure_ascii=False)
    flat = re.compile(r"\[\s*((?:-?[\d.eE+-]+|\"[^\"\n]*\")(?:,\s*(?:-?[\d.eE+-]+|\"[^\"\n]*\"))*)\s*\]")
    text = flat.sub(lambda m: "[" + ", ".join(x.strip() for x in m.group(1).split(",")) + "]", text)
    # a list of such one-liners (the trees) packs several to a line
    return text + "\n"


for path in (SEED_PATH, FIXTURE_PATH):
    out = dict(spec)
    if path == FIXTURE_PATH:
        out.pop("_music_comment", None)
    with open(path, "w") as f:
        f.write(compact_json(out))

kinds = {}
for t in trees_all:
    kinds[t[2]] = kinds.get(t[2], 0) + 1
print("trees %d, understory %d, ponds %d" % (len(trees), len(under), len(ponds)))
print(sorted(kinds.items(), key=lambda kv: -kv[1]))
