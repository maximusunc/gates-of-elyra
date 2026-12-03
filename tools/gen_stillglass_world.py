#!/usr/bin/env python3
"""Generate STILLGLASS, the mirror lake, as a world spec.

A quiet (3400 x 2600), walk-and-wonder world: a perfectly flat silver lake, pale reeds, grey-green willows
and birches, and a sky that matches the water exactly. The lake mirrors whatever stands at its edge (the
reflection layer, `atmosphere.reflections`), and its reflections are slightly wrong: tall silver pines and a
pale great oak stand in the water that stand nowhere on the shore.

Its one SECRET (docs/home-world-and-secrets-design.md, "Stillglass"): a stone that only exists in the
reflection. Stand your companion at the water's edge and, once it settles, its reflection becomes a different
animal, turns and walks off along the north shore; follow it on the bank, step for step, to where it stops
and the real stone surfaces (reveal type "reflection"; ReflectionWalker / ReflectionDirector). The player's
own reflection is ordinary. All the numbers live in this file's data, not in code.

Hand-authored: regions, the lake's circles, the shore path's route, every lore line, the art override.
Procedural (seeded): the scatter of trees and props, kept clear of the shore path, the lake and the landing.
The lake's outline is computed exactly as the client draws it (WorldArt._organic_ring), so the shore path
lies on the real waterline. The ponds' own collision is a plain circle, which would disagree with that wobbly
bank by up to ~50 px, so the world turns pond collision OFF and walls the real shoreline with a chain of
invisible solid props ("sg_shore", an `unseen` type), so you stop at the water you can see.

Art comes from gates-of-elyra/tools/gen_stillglass.py. Writes the server seed and the client test fixture.
Run from the repo root:  python3 tools/gen_stillglass_world.py
"""
import json
import math
import random

random.seed(0x57111)

BOUNDS_MIN = (-1700, -1300)
BOUNDS_MAX = (1700, 1300)
PLAYER_SPAWN = [-1250, 700]
COMPANION_SPAWN = [-1280, 730]
PORTALS = [
    {"id": "stillglass_way_home", "type": "portal", "position": [-1322, 700], "color": [0.78, 0.88, 1.0], "label": "the way back to the Vale",
     "target_world": "11111111-1111-1111-1111-111111111111", "target_portal": "vale_gateway"},
]

REGIONS = [
    ("sedge_landing",  (-1700, 500),  (-600, 1300),  (0.80, 0.90, 0.88)),
    ("south_shore",    (-600, 750),   (1700, 1300),  (0.82, 0.90, 0.92)),
    ("west_marsh",     (-1700, -150), (-600, 500),   (0.78, 0.90, 0.86)),
    ("still_water",    (-600, -150),  (1100, 750),   (0.86, 0.92, 0.98)),
    ("east_shallows",  (1100, -150),  (1700, 750),   (0.82, 0.90, 0.96)),
    ("grey_orchard",   (-1700, -1300), (-600, -150), (0.76, 0.88, 0.84)),
    ("silverbank",     (-600, -1300), (700, -150),   (0.84, 0.92, 0.96)),
    ("quiet_end",      (700, -1300),  (1700, -150),  (0.88, 0.92, 1.00)),
]

# ── the lake: four overlapping circles; centres are nudged for round north banks ────────────────────
SILVER = [0.70, 0.77, 0.82]
NOMINAL = [((-640, 170), 430), ((-200, 200), 470), ((260, 180), 470), ((700, 230), 400)]


def phase_for(cx, cy):
    return (cx * 0.013 + cy * 0.021) % math.tau


def organic_radius(a, r, s):
    return r * (1.0 + 0.11 * math.sin(3 * a + s) + 0.06 * math.sin(5 * a - s * 1.7) + 0.035 * math.sin(8 * a + s * 2.3))


def ring(cx, cy, r, segments=56):
    s = phase_for(cx, cy)
    pts = []
    for i in range(segments):
        a = math.tau * i / segments
        k = organic_radius(a, r, s)
        pts.append((cx + math.cos(a) * k, cy + math.sin(a) * k))
    return pts


PONDS = [{"center": [c[0], c[1]], "radius": r, "color": SILVER} for c, r in NOMINAL]
RINGS = [ring(p["center"][0], p["center"][1], p["radius"]) for p in PONDS]


def in_poly(p, poly):
    x, y = p
    inside = False
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if (a[1] > y) != (b[1] > y) and x < a[0] + (y - a[1]) / (b[1] - a[1]) * (b[0] - a[0]):
            inside = not inside
    return inside


BBOX = [(min(q[0] for q in rg), min(q[1] for q in rg), max(q[0] for q in rg), max(q[1] for q in rg)) for rg in RINGS]


def is_water(p):
    for rg, (x0, y0, x1, y1) in zip(RINGS, BBOX):
        if x0 <= p[0] <= x1 and y0 <= p[1] <= y1 and in_poly(p, rg):
            return True
    return False


_WL = {}


def waterline(x, y0=-450.0, y1=700.0):
    """The y of the north waterline at x: the first water going down from y0."""
    key = round(x)
    if key not in _WL:
        _WL[key] = _waterline(float(key), y0, y1)
    return _WL[key]


def _waterline(x, y0, y1):
    y = y0
    while y < y1:
        if is_water((x, y)):
            lo, hi = y - 2.0, y
            for _ in range(10):
                mid = (lo + hi) / 2
                if is_water((x, mid)):
                    hi = mid
                else:
                    lo = mid
            return hi
        y += 3.0
    return None


# ── THE SHORE PATH: waterline points along the north bank, west to east ─────────────────────────────
START_X, END_X, STEP = -760, 900, 85
PATH = [(START_X, round(waterline(START_X), 1))]
while PATH[-1][0] < END_X:
    x0, y0 = PATH[-1]
    step = float(STEP)
    while True:
        x = min(END_X, x0 + step)
        y = waterline(x)
        if math.hypot(x - x0, y - y0) <= 95 or step < 6:
            break
        step *= 0.8
    PATH.append((round(x), round(y, 1)))
for (x, y) in PATH:
    assert is_water((x, y + 14)) and not is_water((x, y - 22)), "the shore path must stand on a north bank: %s" % ((x, y),)
START = PATH[0]
TRAIL = PATH[1:]
END = PATH[-1]
STONE = (END[0], round(END[1] - 16, 1))    # the stone surfaces on the bank, just up from where the reflection stops
assert not is_water(STONE)
TRAIL_LINE = PATH
path_len = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(PATH[:-1], PATH[1:]))
print("shore path: %d waypoints, %d px, start %s, stone %s" % (len(PATH), path_len, START, STONE))


def dist_to_path(p):
    best = 1e9
    for a, b in zip(PATH[:-1], PATH[1:]):
        ax, ay = a
        bx, by = b
        dx, dy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - ay) * dy) / max(1e-9, dx * dx + dy * dy)))
        best = min(best, math.hypot(p[0] - (ax + dx * t), p[1] - (ay + dy * t)))
    return best


def near_lake(p, margin):
    return any(math.hypot(p[0] - pd["center"][0], p[1] - pd["center"][1]) < pd["radius"] * 1.25 + margin for pd in PONDS)


def prop(id, type, pos, color, label, lore=None, tags=None, solid=None, radius=None):
    p = {"id": id, "type": type, "position": [round(pos[0]), round(pos[1])], "color": [round(c, 2) for c in color], "label": label}
    if tags:
        p["tags"] = tags
    if lore:
        p["interactive"] = True
        p["lore"] = lore
    if solid is not None:
        p["solid"] = solid
    if radius is not None:
        p["collision_radius"] = radius
    return p


WHITE = (1.0, 1.0, 1.0)


def bank(x, gap):
    """A point `gap` px up the north bank from the waterline at x."""
    return (x, waterline(x) - gap)


# ── hand-placed props ───────────────────────────────────────────────────────────────────────────────
SPECIAL = [
    prop("landing_stone", "sg_sign_stone", (-1180, 650), WHITE, "a scratched stone",
         "Lines cut into the face of a slab, in a careful hand: 'Whoever walks beside you can see what the water sees. Stand them at the edge, "
         "up on the north bank, and be still. Then watch the water, and follow.'", solid=True, radius=8),
    prop("landing_cairn", "sg_cairn", (-1360, 760), WHITE, "a little cairn",
         "Three stones, stacked by someone who wanted to be remembered by a pile of stones. You add nothing. It is already enough.", solid=True, radius=7),
    prop("start_cairn", "sg_cairn", (START[0] - 70, START[1] - 78), WHITE, "a cairn at the bank",
         "The stones at the top of this one are wet, though nothing has splashed them. The bank here drops straight to the water. "
         "Stand quietly at its edge with your companion beside you.", solid=True, radius=7),
    prop("end_cairn", "sg_cairn", (END[0] + 90, END[1] - 70), WHITE, "a leaning cairn",
         "A cairn that leans toward the water, as if it were trying to see something in it.", solid=True, radius=7),
    prop("old_post", "sg_post", bank(-420, 92), WHITE, "a mooring post",
         "A post to tie a boat to. The rope round it has frayed to nothing. There has never been a boat on this lake, and the post knows it.", solid=True, radius=5),
    prop("old_post_2", "sg_post", bank(560, 92), WHITE, "another post",
         "A second post, standing a long way from the first. Between them the lake does exactly what the sky does.", solid=True, radius=5),
    prop("flat_stone_a", "sg_flat_stone", (-980, 520), WHITE, "a flat stone",
         "A flat grey stone. Skip it and it will cross the whole lake without a sound. You do not, because the lake is so quiet."),
    prop("flat_stone_b", "sg_flat_stone", bank(300, 110), WHITE, "a skipping stone",
         "A good skipping stone. Whatever you throw in here, the water gives a second one back, a little too neat."),
    prop("drift_log", "sg_driftlog", (-200, 740), WHITE, "a bleached log",
         "A bleached log on the south shore. Across the water the north bank is exactly as far away as it looks, which is not what you expected."),
    prop("south_boulder", "sg_boulder", (700, 900), WHITE, "a grey boulder",
         "A boulder with a patient face. The lake has no reflection of this bank. From here, you notice that, and it feels like being left out of a game.", solid=True, radius=8),
    prop("west_boulder", "sg_boulder", (-1400, 120), WHITE, "a boulder at the marsh",
         "Silver-green lichen, and under it the faint print of a hand that rested here.", solid=True, radius=8),
]

placed = [(p["position"][0], p["position"][1], 26) for p in SPECIAL]
LANDMARKS = [
    {"type": "great_willow", "position": [-1250, -650]},
    {"type": "great_oak", "position": [1250, -720]},
    {"type": "great_willow", "position": [200, 1050]},
]
for lm in LANDMARKS:
    placed.append((lm["position"][0], lm["position"][1], 70))

# the phantoms: reflections with nothing on the shore. Each stands at a spot on the north bank 10..30 px up
# from the waterline, well off the walked path and away from every real tree; only the image is ever drawn.
PHANTOM_X = [(-1000, 0), (-880, 1), (-520, 2), (-380, 4), (-120, 1), (20, 0), (150, 5), (330, 2), (470, 3), (600, 1), (760, 0), (1010, 3), (-700, 4)]
PHANTOMS = []
for x, v in PHANTOM_X:
    y = waterline(x)
    gap = random.uniform(10, 26)
    PHANTOMS.append([x, round(y - gap, 1), v])
phantom_src = [(p[0], p[1]) for p in PHANTOMS]


def clear(x, y, r):
    if not (BOUNDS_MIN[0] + 140 <= x <= BOUNDS_MAX[0] - 140 and BOUNDS_MIN[1] + 140 <= y <= BOUNDS_MAX[1] - 140):
        return False
    if math.hypot(x - PLAYER_SPAWN[0], y - PLAYER_SPAWN[1]) < 190:
        return False
    if near_lake((x, y), r) and (is_water((x, y)) or any(is_water((x + dx, y + dy)) for dx, dy in ((r, 0), (-r, 0), (0, r), (0, -r)))):
        return False
    if is_water((x, y + 18)):   # keep the very edge clear of trunks: a tree on the edge hides its own reflection's root
        return False
    # the whole walk stays open: you walk the bank, the companion beside you
    if dist_to_path((x, y)) < 74 + r:
        return False
    if any(math.hypot(x - px, y - py) < 56 + r for px, py in phantom_src):
        return False
    if math.hypot(x - STONE[0], y - STONE[1]) < 110 + r or math.hypot(x - START[0], y - START[1]) < 110 + r:
        return False
    return all(math.hypot(x - px, y - py) >= r + pr for px, py, pr in placed)


def scatter(region_id, n, r, tries=5000, band=None):
    rmin, rmax = next((a, b) for rid, a, b, _ in REGIONS if rid == region_id)
    out = []
    for _ in range(tries):
        if len(out) >= n:
            break
        x = random.uniform(rmin[0], rmax[0])
        y = random.uniform(rmin[1], rmax[1])
        if band is not None:
            # prefer the bank: within `band` px above the north waterline
            wl = waterline(x)
            if wl is None or not (wl - band[1] <= y <= wl - band[0]):
                continue
        if clear(x, y, r):
            placed.append((x, y, r))
            out.append((round(x), round(y)))
    return out


TREES = []
PROPS = []


def trees(region, n, kind, r=26, band=None):
    for x, y in scatter(region, n, r, band=band):
        TREES.append([x, y, kind])


def props(region, n, type, label, r=16, solid=None, radius=None, band=None):
    for i, (x, y) in enumerate(scatter(region, n, r, band=band)):
        PROPS.append(prop("%s_%s_%d" % (region, type, i), type, (x, y), WHITE, label, solid=solid, radius=radius))


# The bank itself: willows and birches standing 76..170 px up from the waterline, so their images hang in the
# water (the reflection layer reaches 140 px) with room between for the walk.
for reg in ("grey_orchard", "silverbank", "quiet_end"):
    trees(reg, 14 if reg == "silverbank" else 10, "willow", 26, band=(76, 150))
    trees(reg, 14 if reg == "silverbank" else 10, "birch", 22, band=(76, 160))
    trees(reg, 5, "round", 26, band=(90, 170))
# the quiet northern woods, behind the bank
trees("grey_orchard", 45, "round", 26)
trees("grey_orchard", 20, "oak", 30)
trees("silverbank", 40, "round", 26)
trees("silverbank", 18, "oak", 30)
trees("quiet_end", 36, "round", 26)
trees("quiet_end", 16, "oak", 30)
props("silverbank", 12, "sg_reedclump", "a clump of reeds", r=18)
props("grey_orchard", 8, "sg_flat_stone", "a flat stone", r=18)
props("quiet_end", 8, "sg_boulder", "a grey boulder", r=18, solid=True, radius=8)
# the lake's other shores: reeds, a few trees, open turf
trees("sedge_landing", 22, "willow", 26)
trees("sedge_landing", 14, "birch", 22)
props("sedge_landing", 14, "sg_reedclump", "a clump of reeds", r=18)
trees("west_marsh", 20, "willow", 26)
trees("west_marsh", 10, "round", 26)
props("west_marsh", 18, "sg_reedclump", "a clump of reeds", r=18)
props("west_marsh", 6, "sg_boulder", "a grey boulder", r=18, solid=True, radius=8)
trees("south_shore", 30, "round", 26)
trees("south_shore", 20, "birch", 22)
trees("south_shore", 10, "oak", 30)
props("south_shore", 20, "sg_reedclump", "a clump of reeds", r=18)
props("south_shore", 8, "sg_flat_stone", "a flat stone", r=18)
trees("east_shallows", 24, "willow", 26)
trees("east_shallows", 12, "round", 26)
props("east_shallows", 16, "sg_reedclump", "a clump of reeds", r=18)
trees("still_water", 6, "willow", 26)



def shore_chain(spacing=14.0, inset=-2.0):
    """Centres along the union's outer boundary, a little inside the drawn waterline."""
    pts = []
    for pd, rg in zip(PONDS, RINGS):
        n = len(rg)
        for i in range(n):
            a, b = rg[i], rg[(i + 1) % n]
            seg = math.hypot(b[0] - a[0], b[1] - a[1])
            k = max(1, int(seg / spacing))
            for j in range(k):
                t = j / k
                x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                if any(o is not rg and in_poly((x, y), o) for o in RINGS):
                    continue
                dx, dy = pd["center"][0] - x, pd["center"][1] - y
                dl = math.hypot(dx, dy) or 1.0
                pts.append((x + dx / dl * inset, y + dy / dl * inset))
    return pts


SHORE = [{"id": "shore_%d" % i, "type": "sg_shore", "position": [round(x), round(y)], "color": [1.0, 1.0, 1.0], "label": "", "solid": True, "collision_radius": 8}
         for i, (x, y) in enumerate(shore_chain())]
print("shore wall:", len(SHORE), "solid posts")

# ── LIVING BY THE LAKE (docs/worlds/stillglass.md) ───────────────────────────────────────────────────
# Laid AFTER the scatter (so nothing elsewhere moves): what stands where these go is dropped (CLEARINGS). Two kit
# pieces (docs/world-kit.md: the world's items and pickups, seats and gestures, one daily find) and the rest is the
# lake's own, in its world director (scripts/presentation/mechanics/worlds/stillglass.gd) and server hook
# (server/lib/server/worlds/stillglass.ex), which both read the `stillglass` block below.
AUDIO = "res://assets/audio/"
SPR = "res://assets/sprites/"
rng_life = random.Random(0x57113)
ITEMS = [   # the lake's own small things (ids 1340-1359)
    {"id": 1340, "key": "sg_skip_stone", "name": "Skipping Stone", "category": "material", "color": [0.74, 0.78, 0.84], "sell": 1,
     "pickup": "a flat skipping stone"},
    {"id": 1341, "key": "sg_mirror_pebble", "name": "Mirror Pebble", "category": "trinket", "color": [0.86, 0.92, 0.98], "sell": 2},
    {"id": 1342, "key": "sg_lily", "name": "Dry Water-Lily", "category": "trinket", "color": [0.96, 0.94, 0.98], "sell": 2},
    {"id": 1343, "key": "sg_silver_feather", "name": "Silver Feather", "category": "trinket", "color": [0.84, 0.88, 0.96], "sell": 2},
]


def point_x(x0, x1):
    """The x in [x0, x1] where the north bank juts furthest out into the lake (the waterline's lowest point)."""
    best = None
    for x in range(x0, x1 + 1, 2):
        y = waterline(x)
        if y is not None and (best is None or y > best[1]):
            best = (x, y)
    return best


# THE LISTENING STEPS: flat stones laid down to the water on the little point mid-way along the north bank, a place
# to sit side by side (the reflected boat rows past in front of them) and watch your reflections sit with you. Hum together and the lake hums back.
STEP_X, STEP_WL = point_x(-120, 20)
STEP_SEATS = []
for k, dx in enumerate((-88, -66, -44, -22, 0)):
    x = STEP_X + dx
    STEP_SEATS.append(("sg_step_%d" % k, x, waterline(x) - 13))   # sat on the step's top, feet on its face
STEPS_CENTER = (STEP_X - 44, round(STEP_WL + 80))    # the water in front of the steps, where the lake answers
assert is_water(STEPS_CENTER)

# THE LOOKING STONE: one smooth stone at the Quiet End, past where the walk ends. Sit still on it and the lake forgets
# it is day: only the water goes to night, full of stars, with you and your companion reflected in it.
LOOK_X = 1012
LOOK_WL = waterline(LOOK_X)
LOOK_AT = (LOOK_X, round(LOOK_WL - 20))
LOOK_FACE = (-0.5, 0.866)

# THE SKIPPING LEDGES: flat rocks at the water's edge, each throwing out across open water.
LEDGES = []


def ledge_on_south(x):
    y = 1100
    while not is_water((x, y)):
        y -= 2
    return (x, y + 16)


def ledge_on_west(y):
    x = -1300
    while not is_water((x, y)):
        x += 2
    return (x - 16, y)


for lid, at, d in (("sg_ledge_west", ledge_on_west(260), (1.0, -0.12)),
                   ("sg_ledge_south", ledge_on_south(-40), (0.1, -1.0)),
                   ("sg_ledge_north", (180, round(waterline(180) - 16)), (-0.15, 1.0))):
    n = math.hypot(*d)
    LEDGES.append({"id": lid, "at": [round(at[0]), round(at[1])], "dir": [round(d[0] / n, 3), round(d[1] / n, 3)]})
for lg in LEDGES:
    ax, ay = lg["at"]
    assert not is_water((ax, ay)), lg
    for k in range(1, 9):   # the whole flight lies over open water
        assert is_water((ax + lg["dir"][0] * 44 * k, ay + lg["dir"][1] * 44 * k)), ("flight leaves the water", lg["id"], k)

# THE REFLECTED BOAT: a little rowing boat that is only ever in the water, never on it. It lies moored below the two
# old posts in turn and rows itself across between them, on a loop that is a pure function of the shared clock.
POSTS = [p for p in SPECIAL if p["id"] in ("old_post", "old_post_2")]
BOAT_POSTS = []
for p in POSTS:
    px = p["position"][0]
    wl = waterline(px + 26)
    moor = (px + 26, round(wl + 22))
    gift = (px + 6, round(waterline(px + 6) - 14))
    assert is_water(moor) and not is_water(gift)
    BOAT_POSTS.append({"post": list(p["position"]), "moor": list(moor), "gift": list(gift)})
BOAT_ROUTE = [BOAT_POSTS[0]["moor"]]
for x in range(BOAT_POSTS[0]["moor"][0] + 90, BOAT_POSTS[1]["moor"][0] - 40, 90):
    y = max(waterline(x) + 70, (BOAT_POSTS[0]["moor"][1] + BOAT_POSTS[1]["moor"][1]) / 2 - 20)
    BOAT_ROUTE.append([x, round(y)])
BOAT_ROUTE.append(BOAT_POSTS[1]["moor"])
for a, b in zip(BOAT_ROUTE[:-1], BOAT_ROUTE[1:]):
    for k in range(11):
        q = (a[0] + (b[0] - a[0]) * k / 10, a[1] + (b[1] - a[1]) * k / 10)
        assert is_water(q) and is_water((q[0], q[1] + 20)), ("the boat runs aground", q)

# THE SILVER FEATHER: a feather on the north bank, left by one of the lake's other animals (a daily find that shows
# only when you and your companion come by together).
FEATHER_SPOTS = []
for x in (-930, -640, -260, 40, 330, 760, 1040):
    FEATHER_SPOTS.append([x, round(waterline(x) - 34)])

LIFE_PLACED = ([(x, y, 18) for _, x, y in STEP_SEATS] + [(LOOK_AT[0], LOOK_AT[1], 24)]
               + [(lg["at"][0], lg["at"][1], 26) for lg in LEDGES] + [(g[0], g[1], 16) for g in (bp["gift"] for bp in BOAT_POSTS)]
               + [(x, y, 16) for x, y in FEATHER_SPOTS])
CLEARINGS = ([(STEP_X, STEP_WL - 30, 110), (LOOK_AT[0], LOOK_AT[1], 70)] + [(lg["at"][0], lg["at"][1], 60) for lg in LEDGES]
             + [(bp["gift"][0], bp["gift"][1], 40) for bp in BOAT_POSTS])


def _in_clearing(x, y):
    return any(math.hypot(x - cx, y - cy) < cr for cx, cy, cr in CLEARINGS)


TREES[:] = [t for t in TREES if not _in_clearing(t[0], t[1])]
PROPS[:] = [p for p in PROPS if not _in_clearing(*p["position"])]


def free_of(p, r, extra=()):
    for t in TREES:
        if math.hypot(p[0] - t[0], p[1] - t[1]) < r + 14:
            return False
    for q in SPECIAL + PROPS:
        if math.hypot(p[0] - q["position"][0], p[1] - q["position"][1]) < r + 12:
            return False
    for x, y, pr in LIFE_PLACED + list(extra):
        if math.hypot(p[0] - x, p[1] - y) < r + pr:
            return False
    if math.hypot(p[0] - PLAYER_SPAWN[0], p[1] - PLAYER_SPAWN[1]) < 40:
        return False
    return True


LIFE_PROPS = []
SEATS = []
for sid, x, y in STEP_SEATS:
    LIFE_PROPS.append(prop(sid, "sg_step", (x, waterline(x) - 6), WHITE, "a step down to the water"))
    SEATS.append({"id": sid, "at": [x, round(y)], "face": [0, 1], "off": [x, round(y) - 16], "pose_lift": -2})
LIFE_PROPS[0]["interactive"] = True
LIFE_PROPS[0]["lore"] = ("Flat stones laid down the bank to the water, worn hollow in the middle by people sitting. Sit here with someone "
                         "and the lake has two of you each. Hum, and see what it does.")
LIFE_PROPS[0]["label"] = "the listening steps"
LIFE_PROPS.append(prop("sg_looking_stone", "sg_looking_stone", (LOOK_AT[0], LOOK_AT[1] + 2), WHITE, "the looking stone",
                       "A smooth stone on the point, just big enough for one and a companion. It is cold, and the lake in front of it is "
                       "darker than the rest, as if it were remembering something. Sit, and keep still a while.", tags=["quiet", "odd"]))
SEATS.append({"id": "sg_looking_stone", "at": [LOOK_AT[0], LOOK_AT[1]], "face": list(LOOK_FACE), "off": [LOOK_AT[0] + 8, LOOK_AT[1] - 16],
              "pose_lift": -3})
for lg in LEDGES:
    LIFE_PROPS.append(prop(lg["id"], "sg_ledge", lg["at"], WHITE, "a skipping ledge",
                           "A flat rock at the very edge of the water, the right height for skipping stones. Whatever you throw in here, "
                           "the lake throws a second one back, upside down, and now and then it does not stop when yours does.",
                           tags=["water", "play"]))

# SKIPPING STONES lying along the shore, back for everyone a few minutes after you take one (kit pickups).
PICKUPS = []


def stone_spots(n, test, salt):
    rng = random.Random(salt)
    out, tries = [], 0
    while len(out) < n and tries < 40000:
        tries += 1
        p = (round(rng.uniform(-1300, 1300)), round(rng.uniform(-700, 900)))
        if is_water(p) or not test(p) or not free_of(p, 12, [(x, y, 52) for x, y in out]):
            continue
        out.append(p)
    assert len(out) == n, "too few skipping stones: %d" % len(out)
    LIFE_PLACED.extend((x, y, 10) for x, y in out)
    return out


def near_water(p, lo, hi):
    """Dry, with water between lo and hi px away in some direction."""
    for a in range(0, 360, 20):
        dx, dy = math.cos(math.radians(a)), math.sin(math.radians(a))
        if any(is_water((p[0] + dx * d, p[1] + dy * d)) for d in range(lo, hi + 1, 6)) and not any(
                is_water((p[0] + dx * d, p[1] + dy * d)) for d in range(0, lo, 4)):
            return True
    return False


for i, (x, y) in enumerate(stone_spots(9, lambda p: p[1] > 400 and near_water(p, 20, 60), 0x5161)
                           + stone_spots(5, lambda p: p[0] < -900 and near_water(p, 20, 60), 0x5162)
                           + stone_spots(4, lambda p: p[1] < 0 and dist_to_path(p) > 50 and near_water(p, 40, 90), 0x5163)):
    PICKUPS.append({"id": "sg_skip_stone_%d" % (i + 1), "kind": "sg_skip_stone", "position": [x, y], "regrow_seconds": 300})

SIT_LINES = ["You sit at the water's edge. Down in the lake, you sit down too.",
             "You sit very still. The lake keeps still with you."]

HANGOUT = {
    "gestures": ["wave", "yawn", "hum"],
    "hum": {"sounds": [AUDIO + "sg_hum_%d.ogg" % i for i in range(3)], "volume_db": -15},
    "daily_finds": [
        {"key": "sg_feather", "spots": FEATHER_SPOTS, "rule": {"mode": "shuffle", "per_day": 1, "salt": 53},
         "reach": 60, "coins": 3, "item": "sg_silver_feather", "count": 1, "per": "day",
         "show": "together", "show_within": 150, "companion_within": 170, "notice": 210,
         "label": "a silver feather", "item_name": "a silver feather", "verb": "Take",
         "lore": "A long feather, silver-grey and perfectly dry, lying on the bank. No bird like it has ever stood on this shore. "
                 "Something walked along the water here, on the other side.",
         "look": {"icon": "sg_silver_feather", "size": 14, "glow": [0.88, 0.94, 1.0]},
         "lines": {"found": "Your companion stops and stares at the bank. There's a feather there that wasn't a moment ago.",
                   "given": "You pick up the feather. It's lighter than a feather should be. %d coins{item}.",
                   "already": "You've found today's feather. Another will be left tomorrow, somewhere along the bank.",
                   "away": "Walk up to the feather to take it."}},
    ],
}

LIFE = {
    "skip": {
        "ledges": LEDGES, "reach": 56, "item": "sg_skip_stone", "gap_ms": 2500, "odd_every": 4, "sure_after": 2,
        "gift": {"coins": 3, "item": "sg_mirror_pebble"},
        "flight": {"first": 70, "shrink": 0.78, "height": 0.32, "speed": 230.0, "odd_hops": 3, "odd_step": 40.0, "lift": 14.0},
        "lines": {
            "need": "You'll need a flat stone. They lie along the shore, by the water.",
            "far": "Walk up to the ledge to skip a stone from it.",
            "first": "The stone skips across the lake. Under it, upside down, its reflection skips too.",
            "odd": "Your stone sinks. Its reflection doesn't: it skips on alone, three more, very neat.",
            "gift": "Something comes back across the water and lands at your feet: a pebble, dry, polished like a mirror. %d coins.",
            "companion": "Your companion watches the water where the stone went in, ears up.",
        },
    },
    "steps": {
        "seats": [s[0] for s in STEP_SEATS], "center": list(STEPS_CENTER), "reach": 140.0, "window": 5.0, "cooldown": 14.0,
        "sounds": [AUDIO + "sg_chime_0.ogg", AUDIO + "sg_chime_1.ogg"], "volume_db": -10,
        "lines": {"hum": "Rings spread out on the water from where your reflection sits.",
                  "answer": "The lake hums back: one low note, from somewhere out in the middle.",
                  "again": "The lake hums back."},
    },
    "boat": {
        "posts": BOAT_POSTS, "route": BOAT_ROUTE, "moor_s": 150, "cross_s": 110, "offset_s": 37,
        "sprite": SPR + "sg_boat.png", "foot": [18, 19],
        "gift": {"coins": 4, "item": "sg_lily", "reach": 62, "sprite": SPR + "sg_lily_gift.png"},
        "notice": 300.0,
        "lines": {
            "notice": "Your companion has seen something in the water: a little boat, upside down, with nobody in it. Nobody on top of it, either.",
            "moored": "The boat in the water has come in under the old post, as if someone had tied it up.",
            "gift_label": "a dry water-lily",
            "gift_lore": "A water-lily on the bank by the post, white and dry as paper. There are no lilies on this lake. The boat brought it.",
            "given": "You pick up the lily. It smells of a summer somewhere else. %d coins.",
            "already": "You've had a lily today. The boat comes back and forth; tomorrow it will bring another.",
            "gone": "The boat has slipped its mooring. It'll be back.",
            "far": "Walk up to the lily to take it.",
        },
    },
    "kept_night": {
        "every": 5, "salt": 23, "level": 0.62,
        "lines": {"first": "The stars are out, down in the water. Only in the water: the sky is the same pale silver as ever.",
                  "companion": "Your companion stands at the edge and looks down into the night for a long while."},
    },
    "looking": {
        "seats": ["sg_looking_stone"], "sit_seconds": 4.0, "fade_in": 9.0, "linger": 15.0, "fade_out": 10.0,
        "look": [-90, 150], "zoom": 0.86, "ease": 0.9,
        "lines": {"evening": "The lake forgets it is day. Down in the water the stars come out round your reflection, and a moon rises.",
                  "again": "Down in the water, the stars come out again.",
                  "companion": "Your companion lays its head against you. In the water, its reflection does the same."},
    },
    "night": {
        "moon": [820, 160], "moon_radius": 13,
        "deep": [0.06, 0.09, 0.20], "high": [0.16, 0.22, 0.40], "star": [0.94, 0.96, 1.0], "density": 0.022,
    },
}
assert is_water(LIFE["night"]["moon"])
for x, y in FEATHER_SPOTS:
    assert not is_water((x, y)) and is_water((x, y + 50)), (x, y)

ALL_PROPS = SPECIAL + PROPS + LIFE_PROPS + SHORE

# ── the world's own ART OVERRIDE (deep-merged over data/art.json by ArtStyle.load_style) ─────────────
S = "res://assets/sprites/"


def ramp(*rows):
    return [list(r) for r in rows]


def tree_variants(names):
    return [{"trunk": S + "sg_%s_trunk.png" % n, "canopy": S + "sg_%s_canopy.png" % n} for n in names]


WILLOWS = ["willow_a", "willow_b"]
BIRCHES = ["birch_a", "birch_b", "birch_c"]
ROUNDS = ["round_a", "round_b"]
OAKS = ["oak_a", "oak_b"]
ART = {
    # the sky matches the water: pale silver, a touch of blue
    "palette": {
        "ground_top": [0.62, 0.72, 0.68], "ground_bottom": [0.52, 0.62, 0.60],
        "foliage_dark": [0.24, 0.34, 0.32], "foliage_mid": [0.44, 0.56, 0.52], "foliage_light": [0.74, 0.84, 0.80],
        "bark": [0.40, 0.38, 0.34], "water": [0.70, 0.77, 0.82], "rim": [0.92, 0.96, 0.98],
        "shadow": [0.18, 0.24, 0.30], "grass": [0.62, 0.72, 0.68], "water_rim": [0.93, 0.97, 1.0, 0.7],
    },
    "light": {"shadow_alpha": 0.16, "rim_strength": 0.15},
    "entities": {
        "portal": {"frame_tint": [0.80, 0.90, 1.0]},
        "ground": {
            "render": "pixel", "terrain": S + "sg_terrain.png", "tile": 128,
            "details": S + "sg_details.png", "details_index": "res://data/sg_details.json",
            "shade": 0.1,
            "ramps": {
                "grass": ramp((0.54, 0.65, 0.61), (0.58, 0.69, 0.65), (0.62, 0.73, 0.68), (0.78, 0.88, 0.84)),
                "lush": ramp((0.51, 0.62, 0.58), (0.55, 0.66, 0.62), (0.59, 0.70, 0.65), (0.75, 0.85, 0.81)),
                "meadow": ramp((0.57, 0.68, 0.63), (0.61, 0.72, 0.67), (0.65, 0.76, 0.70), (0.82, 0.91, 0.86)),
                "dirt": ramp((0.52, 0.55, 0.54), (0.58, 0.61, 0.60), (0.64, 0.67, 0.65), (0.78, 0.80, 0.78)),
                "sand": ramp((0.66, 0.72, 0.72), (0.72, 0.78, 0.77), (0.78, 0.84, 0.82), (0.92, 0.96, 0.94)),
                "path": ramp((0.56, 0.60, 0.58), (0.64, 0.68, 0.65), (0.72, 0.76, 0.72), (0.84, 0.88, 0.84)),
                "worn": ramp((0.54, 0.64, 0.60), (0.62, 0.72, 0.66), (0.70, 0.79, 0.72), (0.84, 0.91, 0.86)),
            },
            "accents": [[0.94, 0.96, 1.0]],
            "patches": {"lush": {"scale": 0.0034, "threshold": 0.50}, "meadow": {"scale": 0.005, "threshold": 0.62},
                        "dirt": {"scale": 0.006, "threshold": 1.6}},
            "clump": {"scale": 0.008, "dark": 0.36, "light": 0.64},
            "scatter": {
                "density": 0.5,
                "open": [
                    {"names": ["sedge_a", "sedge_b"], "weight": 20, "count": [1, 3], "sway": 0.25},
                    {"names": ["clover"], "weight": 12, "count": [1, 3]},
                    {"names": ["moonwort"], "weight": 9, "count": [1, 2]},
                    {"names": ["pebbles"], "weight": 10, "count": [1, 2]},
                    {"names": ["flatstone"], "weight": 4},
                    {"names": ["twig", "feather"], "weight": 4},
                ],
                "under_trees": {"names": ["twig", "clover"], "ring": ["moonwort"]},
                "path_edge": [],
                "reeds": ["silverreed"],
                "lilies": [],
            },
        },
        "understory": {"render": "sprite", "prefix": S + "sg_understory_", "types": ["bush_a", "bush_b", "stump"], "density": 0.4},
        "ambient_life": {"butterflies": {"count": 0}, "fireflies": {"count": 0}, "clouds": {"count": 2, "alpha": 0.05, "speed": 4},
                         "leaves": {"rate": 0.25, "colors": [[0.84, 0.92, 0.88], [0.92, 0.96, 0.96]]}},
        "tree": {"render": "sprite", "sway": 0.3, "variants": tree_variants(WILLOWS * 2 + BIRCHES * 2 + ROUNDS * 2 + OAKS)},
        "willow": {"render": "sprite", "sway": 0.4, "variants": tree_variants(WILLOWS)},
        "birch": {"render": "sprite", "sway": 0.4, "variants": tree_variants(BIRCHES)},
        "round": {"render": "sprite", "sway": 0.3, "variants": tree_variants(ROUNDS)},
        "oak": {"render": "sprite", "sway": 0.25, "variants": tree_variants(OAKS)},
        "great_tree": {"render": "sprite", "sway": 0.2, "variants": tree_variants(["great_oak"])},
        "great_willow": {"render": "sprite", "sway": 0.25, "variants": tree_variants(["great_willow"])},
        "great_oak": {"render": "sprite", "sway": 0.2, "variants": tree_variants(["great_oak"])},
        "water": {"render": "sprite", "tile": S + "sg_water.png", "world_tile": 64},
        "pool": {"render": "sprite", "tile": S + "sg_water.png", "world_tile": 64},
        "river": {"render": "sprite", "tile": S + "sg_water.png", "world_tile": 64},
        "props": {"unseen": ["sg_shore"], "extra_types": ["sg_boulder", "sg_flat_stone", "sg_cairn", "sg_driftlog", "sg_reedclump", "sg_post", "sg_sign_stone",
                                                           "sg_step", "sg_looking_stone", "sg_ledge"]},
    },
    "daycycle": {"enabled": True, "period_sec": 480, "loop": True, "stops": [
        {"t": 0.0, "tint": [0.95, 0.98, 1.02], "vignette": [0.50, 0.58, 0.66], "vstrength": 0.28},
        {"t": 1.0, "tint": [0.92, 0.95, 1.02], "vignette": [0.44, 0.52, 0.64], "vstrength": 0.34},
    ]},
}

PHANTOM_SPRITES = [{"trunk": S + "sg_ghost_%s_trunk.png" % n, "canopy": S + "sg_ghost_%s_canopy.png" % n}
                   for n in ["pine_a", "pine_b", "pine_c", "willow", "birch", "great"]]

ATMOSPHERE = {
    "day_tint": [0.95, 0.98, 1.02],
    "vignette": {"strength": 0.28, "color": [0.50, 0.58, 0.66]},
    "wind": {"strength": 0.5, "speed": 0.4},
    "pollen": {"amount": 18, "color": [0.92, 0.96, 1.0]},
    "region_tint_alpha": 0.04,
    "grass": {"max": 0},
    "sparkles": {"count": 260, "colors": [[0.96, 0.98, 1.0], [0.80, 0.90, 1.0]]},
    # THE REFLECTION LAYER (ReflectionLayer): every actor and tree near the lake's north bank is drawn
    # mirrored in the water, clipped to it; `phantoms` are trees in the water with nothing on the shore
    # ([x, base_y, sprite]: where the tree's base would stand, 10..26 px up from the waterline).
    "reflections": {
        "reach": 110.0, "tree_reach": 150.0, "strength": 0.8, "silver": [0.50, 0.60, 0.72], "silver_mix": 0.30,
        "wobble": 1.0, "fade_len": 96.0, "phantom_strength": 0.9, "phantom_tint": [0.84, 0.92, 1.0],
        "phantom_sprites": PHANTOM_SPRITES, "phantoms": PHANTOMS,
    },
}

HEADER = ("STILLGLASS - a mirror lake. A walk-and-wonder world (no goal, no puzzle): a perfectly flat silver lake, pale reeds, "
          "grey-green willows and birches, a sky that matches the water. The lake mirrors whatever stands at its north bank "
          "(atmosphere.reflections: the reflection layer), and its reflections are slightly wrong (the 'phantoms': tall silver "
          "pines and a great oak in the water with nothing on the shore). Eight regions: Sedge Landing (where you arrive), South "
          "Shore, West Marsh, Still Water, East Shallows, Grey Orchard, Silverbank and Quiet End. It RE-SKINS ITSELF through its "
          "'art' block (deep-merged over data/art.json): its own turf + litter atlas, silver-green trees (tree entries "
          "[x, y, kind]: willow/birch/round/oak), silver water. Its secret is a stone that only exists in the reflection: see the "
          "'secret' block (reveal type 'reflection'). Generated by tools/gen_stillglass_world.py (art: gates-of-elyra/tools/gen_stillglass.py) "
          "- edit that and re-run, don't hand-tune positions.")

SECRET_COMMENT = ("This world's one SECRET (docs/home-world-and-secrets-design.md, 'Stillglass'). reveal.type 'reflection': stand the "
                  "companion at the water's edge by 'start' and, once it settles, its reflection turns into a different animal "
                  "(picked from 'species_pool', never the one worn) and walks the shore along 'trail' (waterline waypoints, the last is "
                  "where the stone surfaces), waiting when the player falls behind (ReflectionWalker / ReflectionDirector); at the end the "
                  "prop rises. The server honours a claim only here, within 'radius' of 'position'.")
SECRET = {
    "id": "mirror_stone",
    "position": list(STONE),
    "radius": 120.0,
    "prop": {"type": "mirror_stone", "color": [0.80, 0.88, 0.96], "label": "a stone from the water", "tags": ["cold", "smooth", "odd", "quiet"]},
    "lore": "A smooth grey stone, cold as the lake, and so still it seems to be listening. It is dry. When you look at it, the water below holds its picture a moment longer than it should.",
    "reveal": {
        "type": "reflection",
        "species_pool": ["cat", "fox", "rabbit", "bird", "wolf"],
        "start": [START[0], START[1]],
        "trail": [list(p) for p in TRAIL],
        "edge_radius": 190.0, "player_radius": 280.0, "linger_seconds": 1.2, "linger_speed": 34.0, "approach_offset": [0.0, -26.0],
        "settle_seconds": 1.0, "settle_speed": 14.0, "turn_seconds": 1.8, "pace": 68.0,
        "wait_distance": 200.0, "resume_distance": 120.0, "companion_radius": 380.0, "give_up_distance": 760.0,
        "waypoint_reach": 8.0, "done_hold": 6.0, "stone_delay": 1.0, "drift_hold": 30.0, "gaze": 1.0,
        "notice_range_low": 280.0, "notice_range_high": 620.0, "notice_cooldown_low": 16.0, "notice_cooldown_high": 6.0, "notice_hold": 2.5,
        "lines": {
            "notice": "Your companion stops and gazes at the water, head tilted. Something down there has caught its eye.",
            "approach": "Your companion pads to the edge and looks down at itself.",
            "gather": "The water stirs round your companion's reflection. It is not quite keeping still.",
            "turn": "Your companion's reflection is someone else now. It turns its back on you.",
            "set_off": "It walks off along the water, and glances back, once, to see whether you will follow.",
            "wait": "The reflection stands and waits, up to its ankles in nothing, until you catch up.",
            "lost": "The reflection goes back to being only a reflection. It remembers where it got to.",
            "follow": "Your companion keeps its eyes on the reflection, and walks the bank beside it. You walk after them both.",
        },
        "reveal_line": "The reflection stops, and the water rings round its feet. On the bank, where it stands, a stone has come up out of the ground. It is dry.",
    },
    "found_line": "The stone was only ever in the lake. Your companion's other self showed you where, and then it went back to being a reflection.",
    "home_line": "Something has changed at home.",
    "qualities": ["quiet", "watery", "old"],
    "keepsake": {
        "id": "mirror_dish", "type": "kept_mirror_stone", "color": [0.80, 0.88, 0.96], "label": "a stone and its reflection, in a dish of water",
        "line": "A little stone in a dish of still water. The reflection is a touch too bright, and sometimes, if you look at the right moment, it is not quite facing the same way.",
        "temperament": {"curiosity": 0.7, "energy": 0.4, "clinginess": 0.5},
    },
}


def line(obj):
    return "\t\t" + json.dumps(obj, separators=(", ", ": "), ensure_ascii=False)


def block(items):
    return ",\n".join(line(x) for x in items)


region_objs = [{"id": r[0], "min": list(r[1]), "max": list(r[2]), "tint": [round(c, 2) for c in r[3]]} for r in REGIONS]
out = ["{"]
out.append('\t"_comment": %s,' % json.dumps(HEADER))
out.append('\t"world_id": "stillglass",')
out.append('\t"intro": %s,' % json.dumps("A lake so still it keeps a second copy of everything, and does not always copy faithfully. Stand a while at its edge."))
out.append('\t"regions": [\n%s\n\t],' % block(region_objs))
out.append('\t"bounds": { "min": %s, "max": %s },' % (json.dumps(list(BOUNDS_MIN)), json.dumps(list(BOUNDS_MAX))))
out.append('\t"music": { "track": "res://assets/music/stillglass.ogg", "volume_db": -22 },')  # tools/music/scores/stillglass.score
out.append('\t"border": { "ring": true, "spacing": 120, "inset": 24, "jitter": 34, "rows": 2, "row_gap": 60 },')
out.append('\t"collision": { "tree_radius": 7, "great_tree_radius": 16, "pond_blocks": false, "body_radius": 6, "margin": 2 },')
out.append('\t"ground_color": [0.60, 0.70, 0.66],')
out.append('\t"art": %s,' % json.dumps(ART, indent="\t").replace("\n", "\n\t"))
out.append('\t"atmosphere": %s,' % json.dumps(ATMOSPHERE, separators=(", ", ": ")))
out.append('\t"player_spawn": %s,' % json.dumps(PLAYER_SPAWN))
out.append('\t"companion_spawn": %s,' % json.dumps(COMPANION_SPAWN))
out.append('\t"ponds": [\n%s\n\t],' % block(PONDS))
out.append('\t"paths": [],')
out.append('\t"landmarks": [\n%s\n\t],' % block(LANDMARKS))
out.append('\t"trees": [\n%s\n\t],' % block(TREES))
out.append('\t"props": [\n%s\n\t],' % block(ALL_PROPS))
out.append('\t"items": [\n%s\n\t],' % block(ITEMS))
out.append('\t"pickups": [\n%s\n\t],' % block(PICKUPS))
out.append('\t"seats": [\n%s\n\t],' % block(SEATS))
out.append('\t"sit_lines": %s,' % json.dumps(SIT_LINES, ensure_ascii=False))
out.append('\t"hangout": %s,' % json.dumps(HANGOUT, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
out.append('\t"stillglass": %s,' % json.dumps(LIFE, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
out.append('\t"_secret_comment": %s,' % json.dumps(SECRET_COMMENT))
out.append('\t"secret": %s,' % json.dumps(SECRET, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
out.append('\t"portals": [\n%s\n\t]' % block(PORTALS))
out.append("}")
text = "\n".join(out) + "\n"

# ── validate ─────────────────────────────────────────────────────────────────────────────────────────
d = json.loads(text)
ids = [p["id"] for p in d["props"]]
assert len(ids) == len(set(ids)), "duplicate ids"
for p in d["props"]:
    assert bool(p.get("interactive")) == bool(p.get("lore")), "interactive iff lore: %s" % p["id"]
    x, y = p["position"]
    assert BOUNDS_MIN[0] < x < BOUNDS_MAX[0] and BOUNDS_MIN[1] < y < BOUNDS_MAX[1], p["id"]
    assert p["id"].startswith("shore_") or not is_water((x, y)), "prop in the water: %s" % p["id"]
for t in d["trees"]:
    assert not is_water((t[0], t[1])), "tree in the water: %s" % t
for a, b in zip(PATH[:-1], PATH[1:]):
    assert math.hypot(b[0] - a[0], b[1] - a[1]) < 120, "shore path leg too long"
for t in d["trees"]:
    assert dist_to_path((t[0], t[1])) > 70, "a tree stands on the walk: %s" % t
for p in d["props"]:
    if p["id"] in ("start_cairn", "end_cairn") or p["id"].startswith("shore_"):
        continue
    assert dist_to_path(p["position"]) > 40 or p["id"].startswith("sg_"), "a prop stands on the walk: %s" % p["id"]
kinds = {}
for t in d["trees"]:
    kinds[t[2]] = kinds.get(t[2], 0) + 1
print("props:", len(d["props"]), "| trees:", kinds, "| phantoms:", len(PHANTOMS))
for path in ["server/priv/world_seeds/stillglass.json", "gates-of-elyra/tests/world_fixtures/stillglass.json"]:
    open(path, "w").write(text)
print("wrote both files")
