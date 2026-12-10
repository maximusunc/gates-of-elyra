#!/usr/bin/env python3
"""Generate EBBMERE, the tidal flats, as a world spec.

A wide (3600 x 2600), calm, salty walk-and-wonder world: wet sand that holds the sky, tide pools, creeks,
shell ridges, a stranded rowboat and a lighthouse on a rocky point. The TIDE slowly goes out and comes back on
a shared clock (a pure function of UTC time: tide.period_s, so everyone sees the same water). The drawn
waterline, the sand you can wade and where things are buried all follow it.

How the tide is drawn and read: the world carries a baked SEABED, one 16-bit value per 16 px cell (`tide.field`),
elevation 0..1. The water covers a point whenever the tide level is above its elevation, so one grid says
where the waterline is at every moment. Elevation under `deep_elev` is open sea, too deep to wade; it is
walled with invisible posts (the Stillglass lesson: a drawn shore and a collision shape must agree, so the
posts are placed from the very grid the shader samples). Everything else, however far the tide covers it, is
wadeable.

Its one SECRET (docs/home-world-and-secrets-design.md, "Ebbmere"): a sand-dollar that rises only at the
lowest tide, buried on the far bar (reveal type "tide"). While the tide is out the companion sniffs out the
buried spots; tap one and a form that can dig (fox, rabbit, wolf) digs it. Most give up shells, or a crab that
scuttles off; the one on the far bar gives up the sand-dollar, but only in this tide's lowest window.

Hand-authored: regions, the creeks, bars, pools' rules, the lighthouse point, every lore line, the art
override. Procedural (seeded): pools, dig spots, the scatter of props and dune trees. Writes the server seed
and the client test fixture. Run from the repo root:  python3 tools/gen_ebbmere_world.py
"""
import base64
import json
import math
import random

random.seed(0xEBB)

BOUNDS_MIN = (-1800, -1300)
BOUNDS_MAX = (1800, 1300)
PLAYER_SPAWN = [-1250, 860]
COMPANION_SPAWN = [-1280, 890]
PORTALS = [
    {"id": "ebbmere_way_home", "type": "portal", "position": [-1410, 860], "color": [0.80, 0.90, 0.92], "label": "the way back to the Vale",
     "target_world": "11111111-1111-1111-1111-111111111111", "target_portal": "vale_gateway"},
]

REGIONS = [
    ("dune_landing",  (-1800, 500),   (-600, 1300),  (0.96, 0.92, 0.84)),
    ("wrack_line",    (-600, 500),    (1800, 1300),  (0.96, 0.93, 0.86)),
    ("cockle_ridge",  (-1800, -200),  (-600, 500),   (0.94, 0.90, 0.84)),
    ("pool_terrace",  (-600, -200),   (700, 500),    (0.92, 0.92, 0.88)),
    ("the_creeks",    (700, -200),    (1800, 500),   (0.90, 0.92, 0.90)),
    ("far_bars",      (-1800, -700),  (1000, -200),  (0.88, 0.92, 0.94)),
    ("lantern_point", (1000, -700),   (1800, -200),  (0.94, 0.92, 0.88)),
    ("greywater",     (-1800, -1300), (1800, -700),  (0.84, 0.90, 0.94)),
]

# ── THE TIDE: one cosine per period, a pure function of UTC time (TideClock / Server.Tide) ──────────
TIDE = {"period_s": 360.0, "epoch_s": 0.0, "level_low": 0.30, "level_high": 0.78, "yield_level": 0.345}
DEEP_ELEV = 0.26
EXPOSE_MARGIN = 0.012
DOLLAR_ELEV = TIDE["yield_level"] + EXPOSE_MARGIN     # the bar shows exactly while the level is under yield_level
CELL = 16
GW = int((BOUNDS_MAX[0] - BOUNDS_MIN[0]) / CELL)      # 225
GH = int(math.ceil((BOUNDS_MAX[1] - BOUNDS_MIN[1]) / CELL))   # 163


def sm(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def shelf_y(x):
    return -880 + 70 * math.sin(x / 310.0) + 40 * math.sin(x / 130.0 + 1.0)


CREEKS = [
    [(-900, 330), (-950, 40), (-800, -240), (-860, -520), (-790, -820)],
    [(300, 520), (240, 220), (420, -90), (380, -420), (450, -760)],
    [(900, 450), (960, 150), (1060, -150), (1110, -420), (1060, -780)],
]
CREEK_FLOOR = 0.285
CREEK_HALF = 24.0
BARS = [   # shell ridges: a long low rise
    ((-1560, -60), (-1240, 40), (-980, 190)),
    ((-420, 120), (-120, 60), (200, 110), (520, 40)),
    ((-300, -380), (0, -430), (330, -360)),
    ((1150, 330), (1400, 270), (1650, 330)),
    ((-1450, 330), (-1250, 280)),
]
LIGHT_BASE = (1400, -160)
LIGHT_ELEV = 0.99
DOLLAR_X = -430.0
DOLLAR = (DOLLAR_X, round(shelf_y(DOLLAR_X) + 150.0))


def seg_dist(p, a, b):
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - ay) * dy) / max(1e-9, dx * dx + dy * dy)))
    return math.hypot(p[0] - (ax + dx * t), p[1] - (ay + dy * t))


def poly_dist(p, pts):
    return min(seg_dist(p, a, b) for a, b in zip(pts[:-1], pts[1:]))


POOLS = []     # (x, y, radius); filled below from the base field


def base_elev(x, y):
    d = y - shelf_y(x)
    if d <= 0:
        return 0.28 - 0.23 * sm(0, 90, -d)
    t = d / 1500.0
    if t <= 1.0:
        e = 0.28 + 0.52 * (0.85 * t + 0.15 * t * t)
    else:
        e = 0.80 + 0.17 * sm(0.0, 1.0, (t - 1.0) / 0.25)
    e += 0.018 * math.sin(x / 170.0 + 1.3 * math.sin(y / 230.0)) + 0.014 * math.sin(y / 97.0 + x / 310.0) + 0.010 * math.sin((x + y) / 61.0)
    for bar in BARS:
        dist = poly_dist((x, y), list(bar))
        e += 0.07 * math.exp(-(dist / 55.0) ** 2)
    return e


def elev(x, y):
    e = base_elev(x, y)
    d = y - shelf_y(x)
    if d > 0:
        e = max(e, 0.275)
    # the rocky point the lighthouse stands on: always dry
    r = math.hypot(x - LIGHT_BASE[0], y - LIGHT_BASE[1])
    w = 1.0 - sm(95, 210, r)
    e = e + (max(e, LIGHT_ELEV) - e) * w
    # creeks and pools carry water through every tide (their floor is under the lowest water, over the sea's depth)
    for creek in CREEKS:
        dist = poly_dist((x, y), creek)
        if dist < CREEK_HALF * 3:
            e = min(e, CREEK_FLOOR + 0.22 * (dist / (CREEK_HALF * 3)) ** 2 * 3.0 if dist > CREEK_HALF else CREEK_FLOOR)
    for (px, py, pr) in POOLS:
        dist = math.hypot(x - px, y - py)
        if dist < pr * 1.6:
            e = min(e, CREEK_FLOOR + 0.3 * sm(pr * 0.7, pr * 1.6, dist))
    # the far bar: a low sandbar whose top shows exactly while the tide is at its lowest
    dd = math.hypot(x - DOLLAR[0], y - DOLLAR[1])
    wb = 1.0 - sm(45, 100, dd)
    e = e + (DOLLAR_ELEV - e) * wb
    return max(0.0, min(1.0, e))


def pick_pools():
    rng = random.Random(0xB00)
    out = []
    tries = 0
    while len(out) < 15 and tries < 4000:
        tries += 1
        x = rng.uniform(-1650, 1650)
        y = rng.uniform(-560, 460)
        b = base_elev(x, y)
        if not (0.42 <= b <= 0.66):
            continue
        if math.hypot(x - LIGHT_BASE[0], y - LIGHT_BASE[1]) < 330 or math.hypot(x - DOLLAR[0], y - DOLLAR[1]) < 200:
            continue
        if any(poly_dist((x, y), c) < 110 for c in CREEKS):
            continue
        r = rng.uniform(34, 72)
        if any(math.hypot(x - ox, y - oy) < r + orr + 150 for ox, oy, orr in out):
            continue
        out.append((round(x), round(y), round(r)))
    return out


POOLS = pick_pools()

# ── bake the seabed ─────────────────────────────────────────────────────────────────────────────────
FIELD = [0] * (GW * GH)     # 16-bit elevations (a single byte stair-stepped the gentle flats into squares)
for j in range(GH):
    for i in range(GW):
        FIELD[j * GW + i] = int(round(elev(BOUNDS_MIN[0] + (i + 0.5) * CELL, BOUNDS_MIN[1] + (j + 0.5) * CELL) * 65535.0))


def _at(i, j):
    return FIELD[max(0, min(GH - 1, j)) * GW + max(0, min(GW - 1, i))] / 65535.0


def field_elev(x, y):
    """The same bilinear read TideField.elev_at does (cell centres), so posts and spots agree with the client."""
    fx = (x - BOUNDS_MIN[0]) / CELL - 0.5
    fy = (y - BOUNDS_MIN[1]) / CELL - 0.5
    x0, y0 = math.floor(fx), math.floor(fy)
    tx, ty = fx - x0, fy - y0
    top = _at(x0, y0) * (1 - tx) + _at(x0 + 1, y0) * tx
    bot = _at(x0, y0 + 1) * (1 - tx) + _at(x0 + 1, y0 + 1) * tx
    return top * (1 - ty) + bot * ty


def is_deep(x, y):
    return field_elev(x, y) < DEEP_ELEV


# the deep sea's edge, walled with invisible posts so you stop at the drop-off you can see
POSTS = []
STEP = 12
for gy in range(int(BOUNDS_MIN[1]) + 6, int(BOUNDS_MAX[1]), STEP):
    for gx in range(int(BOUNDS_MIN[0]) + 6, int(BOUNDS_MAX[0]), STEP):
        if is_deep(gx, gy):
            continue
        if any(is_deep(gx + dx, gy + dy) for dx, dy in ((STEP, 0), (-STEP, 0), (0, STEP), (0, -STEP), (STEP, STEP), (-STEP, -STEP))):
            POSTS.append((gx, gy))
SHORE = [{"id": "shore_%d" % i, "type": "eb_shore", "position": [x, y], "color": [1.0, 1.0, 1.0], "label": "", "solid": True, "collision_radius": 8}
         for i, (x, y) in enumerate(POSTS)]
print("seabed %dx%d cells, %d pools, %d shore posts" % (GW, GH, len(POOLS), len(POSTS)))


def near_posts(p, r):
    return any(math.hypot(p[0] - x, p[1] - y) < r for x, y in POSTS)


# ── dig spots ───────────────────────────────────────────────────────────────────────────────────────
def find_spots():
    rng = random.Random(0xD16)
    out = []
    tries = 0
    while len(out) < 26 and tries < 20000:
        tries += 1
        x = rng.uniform(-1700, 1700)
        y = rng.uniform(-720, 560)
        e = field_elev(x, y)
        if not (0.37 <= e <= 0.74):
            continue
        if any(math.hypot(x - px, y - py) < pr * 1.8 + 30 for px, py, pr in POOLS):
            continue
        if any(poly_dist((x, y), c) < CREEK_HALF * 2.4 for c in CREEKS):
            continue
        if math.hypot(x - LIGHT_BASE[0], y - LIGHT_BASE[1]) < 260 or math.hypot(x - DOLLAR[0], y - DOLLAR[1]) < 150:
            continue
        if near_posts((x, y), 60):
            continue
        if any(math.hypot(x - ox, y - oy) < 150 for ox, oy, _ in out):
            continue
        out.append((round(x), round(y), round(e, 3)))
    return out


SPOT_POS = find_spots()
DIG_SPOTS = [{"id": "bar_dollar", "position": [DOLLAR[0], DOLLAR[1]]}]
DIG_SPOTS += [{"id": "spot_%02d" % i, "position": [x, y]} for i, (x, y, _) in enumerate(SPOT_POS)]
assert len(DIG_SPOTS) >= 20, "too few dig spots: %d" % len(DIG_SPOTS)
dollar_e = field_elev(*DOLLAR)
assert abs(dollar_e - DOLLAR_ELEV) < 0.006, "the far bar must stand at the yield level + margin (%.4f vs %.4f)" % (dollar_e, DOLLAR_ELEV)
assert not is_deep(*DOLLAR)
print("dollar spot", DOLLAR, "elev %.4f" % dollar_e, "| %d spots" % len(DIG_SPOTS))


# ── props and trees ─────────────────────────────────────────────────────────────────────────────────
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
GAUGE = (-1160, 770)
SPECIAL = [
    prop("landing_stone", "eb_tide_stone", (-1170, 810), WHITE, "a stone with waves cut in it",
         "Wavy lines are cut into the face of the stone, row on row, and under them a few words in a careful hand: 'It goes out, it comes back. "
         "Go down to the flats while the water is away. Your companion has a nose for what it leaves behind. Lowest of all, the far bars show, "
         "and what is under them rises.'", solid=True, radius=8),
    prop("landing_cairn", "eb_cairn", (-1370, 920), WHITE, "a little cairn",
         "Three stones, stacked above the high-water line by someone who trusted the tide to leave them alone. It has.", solid=True, radius=7),
    prop("old_rowboat", "eb_rowboat", (-1180, 120), WHITE, "a stranded rowboat",
         "A rowboat, left on its keel on the ridge by a tide that never came back for it. The paint has gone to chalk. In the bottom, "
         "a good many shells, collected by something that was not you.", solid=True, radius=14),
    prop("far_buoy", "eb_buoy", (-120, -610), WHITE, "a red buoy",
         "A buoy, left high and dry. Whoever it was marking is long gone, but the far bars are out this way. They are only bare at the very lowest water."),
    prop("groyne_a", "eb_groyne", (-560, 380), WHITE, "an old groyne post",
         "One of a row of posts that once held the sand in place. The sand left anyway, and came back, and left.", solid=True, radius=5),
    prop("groyne_b", "eb_groyne", (-480, 400), WHITE, "an old groyne post",
         "Barnacles all the way up to where the highest tide reaches, and none above it.", solid=True, radius=5),
    prop("groyne_c", "eb_groyne", (-400, 424), WHITE, "an old groyne post",
         "The third post, a little shorter, as if the sea had been nibbling at it for years. It has."),
    prop("point_rock", "eb_rock_big", (1310, -100), WHITE, "a barnacled rock",
         "The rock the lighthouse stands on, here at the point's foot. Under the barnacles, a smooth patch where hands have rested.", solid=True, radius=14),
    prop("point_cairn", "eb_cairn", (1500, -80), WHITE, "a cairn on the point",
         "Built by lamplighters, one stone a night. Nobody ever knocks it down. Nobody ever finishes it either.", solid=True, radius=7),
    prop("old_log", "eb_driftwood", (-1500, 380), WHITE, "a bleached log",
         "A log from somewhere much further away than this. You wonder what it saw. It would say 'water', mostly."),
    prop("shell_heap_big", "eb_shellheap", (-1060, 150), WHITE, "a heap of shells",
         "Cockles, whelks and razor shells, heaped by wind and waves along the ridge. A scallop on top is the pink of the inside of a lip."),
    prop("first_wrack", "eb_wrack", (-300, 330), WHITE, "a heap of wrack",
         "Seaweed, left in a line where the last tide turned. It smells exactly like the word 'sea'."),
]

placed = [(p["position"][0], p["position"][1], 26) for p in SPECIAL]
placed += [(x, y, 56) for x, y, _ in SPOT_POS] + [(DOLLAR[0], DOLLAR[1], 80)]
placed.append((GAUGE[0], GAUGE[1], 40))
placed.append((LIGHT_BASE[0], LIGHT_BASE[1], 60))
LANDMARKS = [{"type": "lighthouse", "position": [LIGHT_BASE[0], LIGHT_BASE[1]]}]


def clear(x, y, r, min_e=0.30, max_e=1.0):
    if not (BOUNDS_MIN[0] + 90 <= x <= BOUNDS_MAX[0] - 90 and BOUNDS_MIN[1] + 90 <= y <= BOUNDS_MAX[1] - 90):
        return False
    if math.hypot(x - PLAYER_SPAWN[0], y - PLAYER_SPAWN[1]) < 190:
        return False
    e = field_elev(x, y)
    if not (min_e <= e <= max_e) or is_deep(x, y):
        return False
    if near_posts((x, y), 22 + r):
        return False
    return all(math.hypot(x - px, y - py) >= r + pr for px, py, pr in placed)


def scatter(region_id, n, r, tries=6000, min_e=0.30, max_e=1.0):
    rmin, rmax = next((a, b) for rid, a, b, _ in REGIONS if rid == region_id)
    out = []
    for _ in range(tries):
        if len(out) >= n:
            break
        x = random.uniform(rmin[0], rmax[0])
        y = random.uniform(rmin[1], rmax[1])
        if clear(x, y, r, min_e, max_e):
            placed.append((x, y, r))
            out.append((round(x), round(y)))
    return out


TREES = []
PROPS = []


def trees(region, n, kind, r=24, min_e=0.88):
    for x, y in scatter(region, n, r, min_e=min_e):
        TREES.append([x, y, kind])


def props(region, n, type, label, r=16, solid=None, radius=None, min_e=0.30, max_e=1.0):
    for i, (x, y) in enumerate(scatter(region, n, r, min_e=min_e, max_e=max_e)):
        PROPS.append(prop("%s_%s_%d" % (region, type, i), type, (x, y), WHITE, label, solid=solid, radius=radius))


# the dunes at the back of the beach: wind-bent pines, thorn scrub, tamarisk, marram grass
trees("dune_landing", 14, "dune_pine", 24)
trees("dune_landing", 16, "thorn", 22)
trees("dune_landing", 8, "tamarisk", 22)
trees("wrack_line", 26, "dune_pine", 24)
trees("wrack_line", 34, "thorn", 22)
trees("wrack_line", 16, "tamarisk", 22)
trees("lantern_point", 5, "thorn", 22, min_e=0.9)
props("dune_landing", 26, "eb_marram", "a tuft of marram grass", r=16, min_e=0.88)
props("wrack_line", 50, "eb_marram", "a tuft of marram grass", r=16, min_e=0.88)
props("dune_landing", 6, "eb_driftwood", "a bleached log", r=22, min_e=0.88)
props("wrack_line", 10, "eb_driftwood", "a bleached log", r=22, min_e=0.88)
props("wrack_line", 8, "eb_rock", "a barnacled rock", r=18, solid=True, radius=8, min_e=0.84)
props("wrack_line", 8, "eb_wrack", "a heap of wrack", r=18, min_e=0.80)
# the flats: wrack, shells and rocks the tide leaves, kept off the dig spots
for reg, nw, ns, nr in (("cockle_ridge", 8, 8, 5), ("pool_terrace", 12, 9, 4), ("the_creeks", 10, 6, 5), ("far_bars", 10, 8, 3), ("lantern_point", 4, 3, 6)):
    props(reg, nw, "eb_wrack", "a heap of wrack", r=18, min_e=0.34)
    props(reg, ns, "eb_shellheap", "a heap of shells", r=18, min_e=0.34)
    props(reg, nr, "eb_rock", "a barnacled rock", r=18, solid=True, radius=8, min_e=0.36)
props("cockle_ridge", 5, "eb_driftwood", "a bleached log", r=22, min_e=0.4)
props("far_bars", 3, "eb_buoy", "a stranded buoy", r=16, min_e=0.4)


# ── LIVING ON THE FLATS (docs/worlds/ebbmere.md) ─────────────────────────────────────────────────────
# Everything here grows out of the TIDE: what it covers and uncovers, what it brings and takes, what you leave on its
# sand and what it does with it. All of it is read by the world's own director (scripts/presentation/mechanics/worlds/
# ebbmere.gd) from the `ebbmere` block, over the pure EbbAlmanac, and the shared parts are judged by the world's own
# server hook (server/lib/server/worlds/ebbmere.ex) on the same clock (Server.Tide). Everything is laid AFTER the
# scatter, so no tree or prop elsewhere moves: scattered things standing where these go are dropped (CLEARINGS).
SPR = "res://assets/sprites/"


def creek_dist(p):
    return min(poly_dist(p, c) for c in CREEKS)


def pool_edge(p):
    return min(math.hypot(p[0] - px, p[1] - py) - pr for px, py, pr in POOLS)


# THE LAMPLIGHTERS' BENCH on the point, facing out to sea: sit a while and your own evening comes down.
BENCH = (1310, -238)
BENCH_SEATS = [(BENCH[0] - 9, BENCH[1] - 3), (BENCH[0] + 9, BENCH[1] - 3)]

# THE BUILDING SANDS: firm sand running down the flats from the groynes toward the sea, good for castles. Each spot
# stands a little lower than the last, so where you build is how long it stands: the highest is reached only near the
# top of the tide, the lowest a minute or so after the water turns.
CASTLE_ELEVS = [0.745, 0.725, 0.705, 0.685, 0.665, 0.645, 0.625, 0.605, 0.585, 0.565, 0.545, 0.525]
CASTLE_START = (-470, 470)


def castle_spots():
    """One spot per target height, each the nearest good sand to the last, so they run down the flats in a loose line."""
    out = []
    prev = CASTLE_START
    for target in CASTLE_ELEVS:
        best, best_d = None, 1e9
        for y in range(480, -420, -4):
            for x in range(-760, -260, 4):
                p = (x, y)
                if abs(field_elev(*p) - target) > 0.004:
                    continue
                d = math.hypot(x - prev[0], y - prev[1])
                if d >= best_d or d < 50:
                    continue
                ok = (creek_dist(p) > CREEK_HALF + 40 and pool_edge(p) > 40 and not near_posts(p, 60)
                      and all(math.hypot(x - q["position"][0], y - q["position"][1]) > 70 for q in DIG_SPOTS)
                      and all(math.hypot(x - q["position"][0], y - q["position"][1]) > 34 for q in SPECIAL)
                      and all(math.hypot(x - o[0], y - o[1]) > 50 for o in out))
                if ok:
                    best, best_d = p, d
        assert best, "no building sand at %.3f" % target
        out.append(best)
        prev = best
    return out


CASTLES = castle_spots()
SPADE = (CASTLES[0][0] - 46, CASTLES[0][1] + 18)

# THE OLD SLIPWAY at the head of the west creek: worn steps the high water comes right up to. Whatever you set afloat
# here at high water rides there until the tide turns, then the ebb takes it down the creek and out past the bars.
SLIP_ELEV = 0.70
CREEK_HEAD = CREEKS[0][0]


def slipway():
    x = CREEK_HEAD[0]
    for y in range(int(CREEK_HEAD[1]), int(CREEK_HEAD[1]) + 260, 2):
        if field_elev(x, y) >= SLIP_ELEV:
            return (x, y)
    raise AssertionError("no slipway")


SLIP = slipway()
BOAT_PATH = [list(SLIP), [CREEK_HEAD[0], CREEK_HEAD[1] + 12]] + [list(p) for p in CREEKS[0][1:]] + [[-770, -1010], [-750, -1240]]

# THE TIDE POOLS: what each high water leaves in them. A pool is cut off from the sea while the water is under its
# rim (the lowest point round its edge); the moment the rising tide spills over that, the pool is the sea's again.
POOL_INFO = []
for px, py, pr in POOLS:
    rim = min(field_elev(px + math.cos(a) * pr * 1.55, py + math.sin(a) * pr * 1.55) for a in [math.tau * k / 36 for k in range(36)])
    POOL_INFO.append({"at": [px, py], "r": pr, "rim": round(rim, 4)})
    assert field_elev(px, py) < TIDE["level_low"], "a pool that runs dry: %s" % ((px, py),)

# MESSAGE BOTTLES (the owner's yes, 2026-12-06): spots along the STRANDLINE, the line the high water reaches, where an ebb
# leaves a bottle. Each stands just under the highest water, so the flood covers it at the top of every tide (when the
# tide's cycle number steps on and a fresh few spots are picked: EbbAlmanac.bottle_spots) and the ebb uncovers it soon
# after. They run east from the landing along the wrack line, a good stride apart.
BOTTLE_ELEV = (0.746, 0.762)


def bottle_spots():
    out = []
    for x in range(-1150, 1320, 6):
        if out and x - out[-1][0] < 210:
            continue
        best = None
        for y in range(420, 760, 3):
            e = field_elev(x, y)
            if not (BOTTLE_ELEV[0] <= e <= BOTTLE_ELEV[1]):
                continue
            p = (x, y)
            if (creek_dist(p) > CREEK_HALF + 40 and pool_edge(p) > 40 and not near_posts(p, 60)
                    and all(math.hypot(x - q["position"][0], y - q["position"][1]) > 50 for q in SPECIAL + DIG_SPOTS)
                    and all(math.hypot(x - c[0], y - c[1]) > 60 for c in CASTLES + [SPADE, SLIP])):
                best = p
                break
        if best:
            out.append(best)
    assert len(out) >= 9, "too few strandline spots: %d" % len(out)
    return out[:10]


BOTTLES = bottle_spots()

LIFE_PLACED = [(BENCH[0], BENCH[1], 26), (SLIP[0], SLIP[1], 30), (SPADE[0], SPADE[1], 14)] + [(x, y, 24) for x, y in CASTLES]
CLEARINGS = [(BENCH[0], BENCH[1] - 10, 62), (SLIP[0], SLIP[1], 44), (SPADE[0], SPADE[1], 22)] + [(x, y, 30) for x, y in CASTLES]
CLEARINGS += [(x, y, 22) for x, y in BOTTLES]


def _in_clearing(x, y):
    return any(math.hypot(x - cx, y - cy) < cr for cx, cy, cr in CLEARINGS)


TREES[:] = [t for t in TREES if not _in_clearing(t[0], t[1])]
PROPS[:] = [p for p in PROPS if not _in_clearing(*p["position"])]

LIFE_PROPS = [
    prop("eb_watch_bench", "eb_watch_bench", BENCH, WHITE, "the lamplighters' bench",
         "A bench of old ship's planks, worn smooth, facing out to sea. The lamplighters sat here between lighting the lamp "
         "and putting it out. Sit a while, and the evening comes sooner here.", tags=["quiet", "salt"]),
    prop("eb_spade", "eb_spade", SPADE, WHITE, "a wooden spade",
         "A child's wooden spade, stuck upright in the sand by the groynes, for anyone. The sand from here down is the good "
         "kind: it holds a wall. Build high and the tide is a long time coming for it; build low and you can watch it come.",
         tags=["sand", "together"], solid=True, radius=4),
    prop("eb_slipway", "eb_slipway", SLIP, WHITE, "the old slipway",
         "Worn stone steps going down into the head of the creek. At high water the sea comes right up to them. Whatever "
         "you set afloat here rides at the steps until the tide turns, then the ebb takes it down the creek and out to sea.",
         tags=["salt", "old"]),
]
FENCES = [{"from": [BENCH[0] - 16, BENCH[1] - 2], "to": [BENCH[0] + 16, BENCH[1] - 2], "thickness": 8}]
SEATS = []


def seat(id, at, face, off, pose_lift=None):
    n = math.hypot(face[0], face[1]) or 1.0
    s = {"id": id, "at": [round(at[0]), round(at[1])], "face": [round(face[0] / n, 3), round(face[1] / n, 3)],
         "off": [round(off[0]), round(off[1])]}
    if pose_lift is not None:
        s["pose_lift"] = pose_lift
    SEATS.append(s)


for i, (sx, sy) in enumerate(BENCH_SEATS):
    seat("eb_watch_%s" % "ab"[i], (sx, sy), (0, -1), (sx, BENCH[1] + 12), pose_lift=-2)

ALL_PROPS = SPECIAL + PROPS + LIFE_PROPS + SHORE

# ── the world's own ART OVERRIDE (deep-merged over data/art.json by ArtStyle.load_style) ─────────────
S = "res://assets/sprites/"


def ramp(*rows):
    return [list(r) for r in rows]


def tree_variants(names):
    return [{"trunk": S + "eb_%s_trunk.png" % n, "canopy": S + "eb_%s_canopy.png" % n} for n in names]


PINES = ["dune_pine_a", "dune_pine_b"]
THORNS = ["thorn_a", "thorn_b", "thorn_c"]
TAMS = ["tamarisk_a", "tamarisk_b"]
ART = {
    "palette": {
        "ground_top": [0.86, 0.80, 0.68], "ground_bottom": [0.76, 0.70, 0.58],
        "foliage_dark": [0.26, 0.36, 0.34], "foliage_mid": [0.46, 0.56, 0.48], "foliage_light": [0.72, 0.80, 0.64],
        "bark": [0.52, 0.46, 0.38], "water": [0.30, 0.52, 0.62], "rim": [1.0, 0.96, 0.86],
        "shadow": [0.30, 0.26, 0.22], "grass": [0.86, 0.80, 0.68], "water_rim": [0.96, 0.98, 0.96, 0.7],
    },
    "light": {"shadow_alpha": 0.18, "rim_strength": 0.14},
    "entities": {
        "portal": {"frame_tint": [0.80, 0.92, 0.94]},
        "ground": {
            "render": "pixel", "terrain": S + "eb_terrain.png", "tile": 128,
            "details": S + "eb_details.png", "details_index": "res://data/eb_details.json",
            "shade": 0.1,
            "ramps": {
                "grass": ramp((0.76, 0.69, 0.55), (0.82, 0.75, 0.60), (0.87, 0.80, 0.65), (0.95, 0.91, 0.80)),
                "lush": ramp((0.64, 0.57, 0.46), (0.70, 0.62, 0.50), (0.75, 0.67, 0.55), (0.88, 0.82, 0.70)),
                "meadow": ramp((0.60, 0.60, 0.40), (0.66, 0.66, 0.44), (0.73, 0.73, 0.50), (0.86, 0.86, 0.66)),
                "dirt": ramp((0.50, 0.45, 0.38), (0.56, 0.50, 0.42), (0.62, 0.56, 0.47), (0.76, 0.72, 0.64)),
                "sand": ramp((0.84, 0.80, 0.72), (0.89, 0.85, 0.77), (0.94, 0.91, 0.84), (1.0, 0.98, 0.94)),
                "path": ramp((0.60, 0.54, 0.44), (0.68, 0.62, 0.50), (0.76, 0.70, 0.58), (0.88, 0.84, 0.74)),
                "worn": ramp((0.66, 0.60, 0.48), (0.74, 0.67, 0.54), (0.82, 0.75, 0.62), (0.92, 0.88, 0.78)),
            },
            "accents": [[1.0, 0.92, 0.84]],
            "patches": {"lush": {"scale": 0.0026, "threshold": 0.45}, "meadow": {"scale": 0.004, "threshold": 0.66},
                        "dirt": {"scale": 0.003, "threshold": 0.62}},
            "clump": {"scale": 0.007, "dark": 0.38, "light": 0.62},
            "scatter": {
                "density": 0.55,
                "open": [
                    {"names": ["cockle", "cockle_pink"], "weight": 11, "count": [1, 3]},
                    {"names": ["whelk", "razor"], "weight": 6, "count": [1, 2]},
                    {"names": ["scallop"], "weight": 3},
                    {"names": ["starfish"], "weight": 1},
                    {"names": ["wrack", "wrack_small"], "weight": 9, "count": [1, 2]},
                    {"names": ["pebbles"], "weight": 8, "count": [1, 3]},
                    {"names": ["lugworm", "pinholes"], "weight": 8, "count": [1, 3]},
                    {"names": ["driftchip"], "weight": 4},
                    {"names": ["marram"], "weight": 3, "sway": 0.3},
                    {"names": ["thrift"], "weight": 2, "count": [1, 2]},
                ],
                "under_trees": {"names": ["marram", "driftchip"], "ring": ["thrift"]},
                "path_edge": [],
                "reeds": [],
                "lilies": [],
            },
        },
        "understory": {"render": "sprite", "prefix": S + "eb_understory_", "types": ["bush_a", "bush_b", "stump"], "density": 0.3},
        "ambient_life": {"butterflies": {"count": 0}, "fireflies": {"count": 0}, "clouds": {"count": 3, "alpha": 0.06, "speed": 6},
                         "leaves": {"rate": 0.0, "colors": [[0.9, 0.9, 0.8]]}},
        "tree": {"render": "sprite", "sway": 0.4, "variants": tree_variants(PINES + THORNS + TAMS)},
        "dune_pine": {"render": "sprite", "sway": 0.35, "variants": tree_variants(PINES)},
        "thorn": {"render": "sprite", "sway": 0.3, "variants": tree_variants(THORNS)},
        "tamarisk": {"render": "sprite", "sway": 0.5, "variants": tree_variants(TAMS)},
        "great_tree": {"render": "sprite", "sway": 0.2, "variants": tree_variants(THORNS[:1])},
        "lighthouse": {"render": "sprite", "sway": 0.0, "variants": [{"trunk": S + "eb_lighthouse_trunk.png", "canopy": S + "eb_lighthouse_canopy.png"}]},
        "props": {"unseen": ["eb_shore"], "extra_types": ["eb_rock", "eb_rock_big", "eb_shellheap", "eb_driftwood", "eb_wrack", "eb_rowboat",
                                                           "eb_groyne", "eb_tide_stone", "eb_cairn", "eb_marram", "eb_buoy", "eb_sand_dollar",
                                                           "eb_watch_bench", "eb_spade", "eb_slipway"]}},
    "daycycle": {"enabled": True, "period_sec": 720, "loop": True, "stops": [
        {"t": 0.0, "tint": [1.0, 0.97, 0.92], "vignette": [0.52, 0.46, 0.40], "vstrength": 0.22},
        {"t": 0.5, "tint": [1.0, 0.92, 0.88], "vignette": [0.56, 0.44, 0.40], "vstrength": 0.26},
        {"t": 1.0, "tint": [1.0, 0.97, 0.92], "vignette": [0.52, 0.46, 0.40], "vstrength": 0.22},
    ]},
}

LIGHT_LAMP = [LIGHT_BASE[0], LIGHT_BASE[1] - 121]
TIDE_BLOCK = dict(TIDE)
TIDE_BLOCK.update({
    "deep_elev": DEEP_ELEV,
    "expose_margin": EXPOSE_MARGIN,
    "field": {"origin": list(BOUNDS_MIN), "cell": CELL, "w": GW, "h": GH, "bits": 16,
              "data": base64.b64encode(b"".join(v.to_bytes(2, "big") for v in FIELD)).decode("ascii")},
    # how the water looks (colours 0..1); the shader and TideLayer read these
    "look": {
        "deep": [0.14, 0.30, 0.40], "shallow": [0.52, 0.76, 0.80], "foam": [0.97, 0.99, 0.97], "wet": [0.36, 0.32, 0.27],
        "sheen": [0.88, 0.93, 0.96], "wet_band": 0.10, "foam_band": 0.012, "shallow_alpha": 0.46, "deep_alpha": 0.9,
    },
    "gauge": list(GAUGE),
    "lamp": LIGHT_LAMP,
    # the first-time hints, one for each state of the tide
    "hints": {
        "ebbing": "The tide is going out. The flats are opening up, a little further every minute.",
        "low_soon": "The water is drawing right back from the far bars. Lowest tide is close.",
        "low": "Lowest tide. The far bars are bare, and whatever the sea keeps there is within reach. Be quick: it will not stay.",
        "low_soon_short": "Lowest tide is coming.",
        "low_short": "Lowest tide. The far bars are bare.",
        "flooding": "The tide has turned. The sea is coming back, slowly, over the sand.",
        "high": "High water. Everything on the flats is under a hand's depth of sea. Wait for it to go out again.",
    },
})

DIG = {
    "spots": DIG_SPOTS,
    "dollar_spot": "bar_dollar",
    "active_fraction": 0.62,
    "affordances": {"fox": "dig", "rabbit": "dig", "wolf": "dig", "_default": "dig"},
    "tap_radius": 54.0, "dig_seconds": 1.8, "arrive_distance": 40.0, "sniff_range_low": 240.0, "sniff_range_high": 560.0,
    "sniff_cooldown_low": 9.0, "sniff_cooldown_high": 3.5, "sniff_hold": 2.4, "see_radius": 64.0,
    "outcomes": [
        {"kind": "shell", "weight": 7, "names": ["cockle", "whelk", "razor shell", "scallop", "periwinkle"]},
        {"kind": "crab", "weight": 2},
        {"kind": "glass", "weight": 1},
    ],
    "lines": {
        "sniff": "Your companion stops, nose to the sand. Something is buried there.",
        "sign": "A little ring of bubbles in the wet sand: something is under there. Tap it to send your companion to dig.",
        "cant_dig": "Your companion pats at the sand, but this shape cannot dig. A fox, a rabbit or a wolf could. Tap your companion's picture to change its shape.",
        "dug": "Already dug. The sea will have the hole filled in by the next tide.",
        "dig_shell": "Your companion digs up a %s and drops it at your feet.",
        "dig_crab": "A crab! It had been asleep under there, and is now very much awake. It scuttles for the sea.",
        "dig_glass": "A piece of sea-glass, worn soft as a sweet. Your companion looks very pleased with itself.",
        "dig_dollar": "Under the sand, pale and perfectly round: a sand-dollar, with a flower pressed into its back.",
    },
}

SECRET_COMMENT = ("This world's one SECRET (docs/home-world-and-secrets-design.md, 'Ebbmere'). reveal.type 'tide': at the lowest tide "
                  "the far bar at 'position' is bare; a companion in a form that can dig (dig.affordances) sent to the dig spot "
                  "'bar_dollar' brings up the sand-dollar, but only while the shared tide (TideClock; the same clock Server.Tide checks) "
                  "is in its low window. The server honours the claim only inside that window plus 'grace_s', within 'radius' of 'position'.")
SECRET = {
    "id": "sand_dollar",
    "position": [DOLLAR[0], DOLLAR[1] + 10],
    "radius": 130.0,
    "prop": {"type": "eb_sand_dollar", "color": [1.0, 1.0, 1.0], "label": "a sand-dollar", "tags": ["pale", "round", "salt", "quiet"]},
    "lore": "A sand-dollar, whole and unbroken, pale as the moon, with a five-petalled flower pressed into its back by a sea that was fond of it. It is the weight of nothing at all.",
    "reveal": {
        "type": "tide",
        "tide": dict(TIDE),
        "grace_s": 30.0,
        "spot": "bar_dollar",
        "reveal_line": DIG["lines"]["dig_dollar"],
        "refused_line": "The tide has turned, and the sea has slipped back over the bar. The sand-dollar is still there. It will rise again at the next lowest tide.",
    },
    "found_line": "The sand-dollar was only ever under the lowest water. You and your companion found the one hour of the tide that lets it be seen.",
    "home_line": "Something has changed at home.",
    "qualities": ["quiet", "watery", "old"],
    "keepsake": {
        "id": "dollar_dish", "type": "kept_sand_dollar", "color": [1.0, 1.0, 1.0], "label": "a sand-dollar in a dish of sand",
        "line": "A sand-dollar in a shallow dish of sand. If you hold your ear to it, there is nothing at all, and the nothing is the sea.",
        "temperament": {"curiosity": 0.6, "energy": 0.4, "clinginess": 0.5},
    },
}

# ── LIVING ON THE FLATS: the `ebbmere` block (docs/worlds/ebbmere.md) ────────────────────────────────────
SIT_LINES = [
    "You sit down. The sea is busy going somewhere, and you needn't.",
    "You sit a while and watch the water come and go. Your companion settles beside you.",
    "A good place to sit. The wind does the talking.",
]
POOL_COMMON = ["a shrimp", "a blenny", "a beadlet anemone", "a starfish", "a hermit crab", "a periwinkle", "a goby", "a prawn"]
POOL_RARE = ["a seahorse", "a little octopus", "a moon jelly", "a pipefish"]
# The world's own director (mechanics/worlds/ebbmere.gd) and server hook (Server.Worlds.Ebbmere) read this block.
LIFE = {
    # FOOTPRINTS THE TIDE TAKES: on the tide's sand (under the highest water) a print stays where it was made until the
    # water reaches it; up on the dry dunes the wind fills it in after a little while. Only on your screen.
    "prints": {
        "spacing": 12.0, "max": 520, "dry_life": 16.0, "high": TIDE["level_high"] + 0.01,
        "color": [0.42, 0.36, 0.28], "rim": [0.98, 0.95, 0.88],
        "lines": {"first": "Your footprints stay where you put them on the wet sand. The tide will come for them in its own time."},
    },
    # SEA-SPARKLE: about one day in five, never announced, the wet sand lights where anyone steps on it, then the light
    # goes out of the print and leaves it plain
    "sparkle": {
        "every": 5, "salt": 23, "band": 0.10, "color": [0.46, 1.0, 0.86], "glow_life": 9.0,
        "lines": {"first": "Where you step, the wet sand lights up blue-green, then fades. The flats are full of sea-sparkle today.",
                  "companion": "Your companion pounces on its own glowing pawprints."},
    },
    # THE BUILDING SANDS: build a castle anyone can see; the tide comes for it when the water reaches its sand
    "castles": {
        "spots": [{"at": [x, y], "elev": round(field_elev(x, y), 4)} for x, y in CASTLES],
        "reach": 40, "margin": 0.004, "moat_reach": 150, "slump": 0.035, "mound_s": 24.0,
        "lines": {
            "free_wet": "The sea is over this sand just now. Wait for it to go back out.",
            "standing": "%s, with %s. The tide will have it in about %s.",
            "standing_anon": "A sandcastle, with %s. The tide will have it in about %s.",
            "built": "You heap up the sand, pat it firm and shape the towers.",
            "moat": "Your companion digs a moat all the way round.",
            "first": "A castle on the flats. The sea will come for it in about %s, and everyone here can see it till then.",
            "wet": "The sea is over that sand just now. Wait for it to go back out.",
            "away": "Walk up to the sand to build.",
            "standing_refused": "There's a castle there already. The tide will clear the sand for another.",
            "friend": "%s builds a castle on the flats.",
            "washed": "The sea reaches the castle and takes it, one wall at a time. Your companion watches it go.",
            "mound": "A soft heap of sand where a castle was. The sea had it.",
        },
        "features": ["a shell over the gate", "a feather for a flag", "a ring of pebbles", "a seaweed banner", "a whelk on every tower", "a crooked tower"],
    },
    # THE TIDE POOLS: each high water leaves something new in every pool, the same for everyone (EbbAlmanac.pool_life over
    # the tide's cycle); while the water is under a pool's rim you can see in. Once a day, finding something rare pays a
    # few coins (the server checks the same cycle, the pool's rim and where you stand).
    "pools": {
        "list": POOL_INFO, "reach": 40, "margin": 0.006, "rare_chance": 0.2, "coins": 4, "see": 70,
        "common": POOL_COMMON, "rare": POOL_RARE,
        "lines": {
            "look": "In the pool: %s.",
            "empty": "Clear water, and sand ripples on the bottom. Nothing in this one, this tide.",
            "covered": "The sea is over the pool now. Whatever was in it has gone back out; the next tide will leave something else.",
            "rare_first": "Your companion goes very still and looks into the water: %s! %d coins for finding it.",
            "rare_again": "Your companion goes very still and looks into the water: %s.",
            "first": "Each high water leaves something new in the pools. Look in while the tide is out.",
        },
    },
    # THE OLD SLIPWAY: set a little driftwood boat afloat at high water; it rides at the steps until the tide turns, then the
    # ebb carries it down the creek and out past the bars, for everyone to watch
    "boats": {
        "slip": {"at": list(SLIP), "elev": SLIP_ELEV}, "reach": 46, "grace": 0.02, "life_s": 300.0, "path": BOAT_PATH,
        "sails": [[0.96, 0.92, 0.84], [0.92, 0.56, 0.50], [0.50, 0.78, 0.74], [0.96, 0.80, 0.42], [0.62, 0.66, 0.90], [0.88, 0.66, 0.80]],
        "lines": {
            "launched": "You set a little driftwood boat on the water. It will ride here till the tide turns, then the ebb will take it out.",
            "launched_ebb": "You set a little driftwood boat on the water, and the ebb takes it at once.",
            "low": "The water is a long way down from the steps. Come back at high water.",
            "already": "Your boat is already on its way. Launch another next high water.",
            "away": "Walk down to the steps to launch.",
            "friend": "%s sets a little boat on the water.",
            "going": "The tide has turned, and the ebb takes your boat. Your companion watches it all the way down the creek.",
        },
    },
    # THE LAMPLIGHTERS' BENCH: sit on it a few seconds and YOUR evening comes down (only your screen), the view drifts out
    # over the water and the lighthouse beam starts to turn across the flats; get up and it holds a little, then eases back.
    "watch": {
        "seats": ["eb_watch_a", "eb_watch_b"], "sit_seconds": 4.0, "fade_in": 7.0, "linger": 20.0, "fade_out": 12.0,
        "look": [-150, -40], "zoom": 0.84, "ease": 1.2,
        "tint": [0.70, 0.72, 0.98], "vignette": [0.10, 0.10, 0.30], "vstrength": 0.5,
        "lamp_radius": 0.6, "lamp_alpha": 0.25, "fireflies": 0.0,
        "beam": {"from": [LIGHT_BASE[0], LIGHT_BASE[1] - 121], "period": 16.0, "length": 1100.0, "spread": 0.13,
                 "color": [1.0, 0.94, 0.74], "alpha": 0.26},
        "lines": {"evening": "The light goes long and blue over the flats. Up in the lighthouse the lamp wakes, and its beam begins to turn across the sand.",
                  "again": "The evening comes down over the water again, and the beam turns.",
                  "companion": "Your companion leans against you and watches the beam go round."},
    },
    # MESSAGE BOTTLES (the owner's yes, 2026-12-06): bottles the ebb leaves along the strandline, carrying a message from
    # another player, and a way to send your own out. No words are typed: a message is three choices from these lists and
    # a little drawing, signed with your generated name, and the server checks every choice against them. The TIDE does
    # the rest: each tide's ebb leaves a bottle at `per_tide` of the `spots` (EbbAlmanac.bottle_spots over the tide's cycle,
    # the same for everyone), lying on the sand once the water is off it; you send one out only on the EBB, standing at
    # the water's edge, and it is out at sea for at least one high water before it can wash in for someone else. Every
    # bottle you pick up is yours to keep empty (`max_held` at most), so the bottles go round. Server: Server.Worlds.Ebbmere
    # (`bottle_take`, `bottle_send`) over the `eb_bottles` table (Server.Worlds.EbBottles): oldest first, never your own,
    # never from someone either of you has blocked, `cap` kept at most (oldest dropped).
    "bottles": {
        "spots": [{"at": [x, y], "elev": round(field_elev(x, y), 4)} for x, y in BOTTLES],
        "per_tide": 3, "reach": 40, "margin": 0.004, "notice": 220, "ebb": [0.04, 0.46], "edge": {"below": 0.012, "above": 0.04},
        "per_day": 2, "at_sea": 4, "cap": 500, "max_held": 3, "coins": 3, "item": "eb_bottle",
        "slots": [
            {"label": "Hello", "phrases": ["Hello from the flats.", "To whoever finds this:", "Good tide to you.", "Hello, stranger.",
                                           "Dear beachcomber,", "If this reaches you, hello."]},
            {"label": "News", "phrases": ["My companion and I built a castle on the high sand.", "We watched the sea take our footprints.",
                                          "There was a seahorse in one of the pools.", "We sat on the old bench until the evening came.",
                                          "I set a little boat on the ebb today.", "The sand lit up blue-green where we walked.",
                                          "It's very quiet here, and I like it.", "My companion chased the waves and lost.",
                                          "I'm still looking for whatever the lowest tide hides.", "I hope today has been kind to you."]},
            {"label": "A wish", "phrases": ["May your castles last the tide.", "Look in the pools for me.", "Come and walk the flats some day.",
                                            "The sea says hello too.", "Keep the bottle, and send it on.", "Wave at the lighthouse for me.",
                                            "Be gentle with yourself.", "See you at low water."]},
        ],
        "doodles": ["none", "shell", "star", "boat", "wave", "heart"],
        "doodle_names": ["no drawing", "a shell", "a star", "a little boat", "a wave", "a heart"],
        "lines": {
            "label": "a bottle in the wrack",
            "notice": "Your companion has spotted something glinting at the tide line.",
            "message": "A bottle, stoppered with a cork, with a note curled up inside.",
            "empty": "A bottle, washed up and empty: just a cork and a little light inside. Somebody could write in it.",
            "first_empty": "Choose what to say, then send it out from the water's edge while the tide is going out.",
            "full": "You already carry three bottles, so you leave this one for someone else.",
            "had": "You've had this tide's bottle. The sea will leave another next tide.",
            "covered": "The water is over the tide line just now.",
            "away": "Walk up to it.",
            "flood": "The tide is coming in, so a bottle set on it now would only come back. Send it on the ebb.",
            "edge": "Walk down to the water's edge to send it.",
            "none": "You haven't a bottle to send. The tide leaves them along the strandline.",
            "sent": "You push the cork in tight and set the bottle on the ebb. It bobs, turns, and goes.",
            "sent_companion": "Your companion watches it go, all the way out.",
            "today": "You've sent two bottles today. The sea has enough to carry.",
            "at_sea": "Four of your bottles are still out at sea. Wait till someone finds one.",
            "friend": "%s sets a bottle on the ebb.",
            "coins": "The first message you've read today: %d coins.",
            "news_one": "A bottle you sent out has been found, by %s.",
            "news_many": "Bottles you sent out have been found, by %s.",
            "companion": "Your companion sniffs the cork, then sits close while you read.",
        },
    },
}

ITEMS = [
    {"id": 1080, "key": "eb_bottle", "name": "Bottle", "category": "trinket", "color": [0.62, 0.84, 0.76]},
]

HEADER = ("EBBMERE - the tidal flats. A walk-and-wonder world: wet sand that holds the sky, tide pools, creeks, shell ridges and a "
          "lighthouse. The TIDE goes out and comes back on a shared clock (tide: a pure function of UTC time, TideClock / Server.Tide); "
          "tide.field is the baked seabed (one 16-bit value per 16 px cell) the water covers whenever the level is above it; elevation under "
          "tide.deep_elev is open sea, walled with invisible 'eb_shore' posts. Eight regions: Dune Landing (where you arrive), Wrack Line, "
          "Cockle Ridge, Pool Terrace, The Creeks, Far Bars, Lantern Point and Greywater. It RE-SKINS ITSELF through its 'art' block: its own "
          "sand + shore-litter atlas, windswept dune trees, a lighthouse landmark. 'dig' holds the buried spots; its secret is a sand-dollar "
          "that only the lowest tide gives up: see the 'secret' block (reveal type 'tide'). Generated by tools/gen_ebbmere_world.py "
          "(art: gates-of-elyra/tools/gen_ebbmere.py) - edit that and re-run, don't hand-tune positions.")


def line(obj):
    return "\t\t" + json.dumps(obj, separators=(", ", ": "), ensure_ascii=False)


def block(items):
    return ",\n".join(line(x) for x in items)


region_objs = [{"id": r[0], "min": list(r[1]), "max": list(r[2]), "tint": [round(c, 2) for c in r[3]]} for r in REGIONS]
out = ["{"]
out.append('\t"_comment": %s,' % json.dumps(HEADER))
out.append('\t"world_id": "ebbmere",')
out.append('\t"intro": %s,' % json.dumps("The sea has gone out and left its floor lying about. Walk on it while it lasts."))
out.append('\t"regions": [\n%s\n\t],' % block(region_objs))
out.append('\t"bounds": { "min": %s, "max": %s },' % (json.dumps(list(BOUNDS_MIN)), json.dumps(list(BOUNDS_MAX))))
out.append('\t"music": { "track": "res://assets/music/ebbmere.ogg", "volume_db": -22 },')  # tools/music/scores/ebbmere.score
out.append('\t"border": { "ring": false },')
out.append('\t"collision": { "tree_radius": 7, "great_tree_radius": 18, "pond_blocks": false, "body_radius": 6, "margin": 2 },')
out.append('\t"ground_color": [0.84, 0.78, 0.66],')
out.append('\t"art": %s,' % json.dumps(ART, indent="\t").replace("\n", "\n\t"))
out.append('\t"atmosphere": %s,' % json.dumps({
    "day_tint": [1.0, 0.97, 0.92], "vignette": {"strength": 0.22, "color": [0.52, 0.46, 0.40]},
    "wind": {"strength": 0.8, "speed": 0.6}, "pollen": {"amount": 0, "color": [1, 1, 1]}, "region_tint_alpha": 0.04,
    "grass": {"max": 0}, "sparkles": {"count": 160, "colors": [[1.0, 0.98, 0.92], [0.86, 0.94, 1.0]]},
}, separators=(", ", ": ")))
out.append('\t"tide": %s,' % json.dumps(TIDE_BLOCK, separators=(", ", ": "), ensure_ascii=False))
out.append('\t"dig": %s,' % json.dumps(DIG, separators=(", ", ": "), ensure_ascii=False))
out.append('\t"player_spawn": %s,' % json.dumps(PLAYER_SPAWN))
out.append('\t"companion_spawn": %s,' % json.dumps(COMPANION_SPAWN))
out.append('\t"ponds": [],')
out.append('\t"paths": [],')
out.append('\t"landmarks": [\n%s\n\t],' % block(LANDMARKS))
out.append('\t"trees": [\n%s\n\t],' % block(TREES))
out.append('\t"props": [\n%s\n\t],' % block(ALL_PROPS))
out.append('\t"seats": [\n%s\n\t],' % block(SEATS))
out.append('\t"sit_lines": %s,' % json.dumps(SIT_LINES, ensure_ascii=False))
out.append('\t"fences": [\n%s\n\t],' % block(FENCES))
out.append('\t"items": [\n%s\n\t],' % block(ITEMS))
out.append('\t"ebbmere": %s,' % json.dumps(LIFE, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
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
    if not p["id"].startswith("shore_"):
        assert not is_deep(x, y), "prop in the deep sea: %s" % p["id"]
for t in d["trees"]:
    assert field_elev(t[0], t[1]) >= 0.86, "a tree stands where the tide reaches: %s" % t
for s in DIG_SPOTS:
    e = field_elev(*s["position"])
    assert not is_deep(*s["position"]) and e >= 0.33, "dig spot too wet: %s" % s
# the arrival must stay dry at the highest tide
assert field_elev(*PLAYER_SPAWN) > TIDE["level_high"] + 0.05, "the landing floods"
assert field_elev(*GAUGE) > TIDE["level_high"] + 0.05
assert field_elev(*LIGHT_BASE) > TIDE["level_high"] + 0.05
# living on the flats: the bench and the slipway's top stand dry at the highest tide; the building sands run from high
# to low; every pool holds water at the lowest tide; nothing is in the deep sea
for p in [BENCH] + [tuple(s["at"]) for s in SEATS]:
    assert field_elev(*p) > TIDE["level_high"] + 0.05, "floods at high water: %s" % (p,)
elevs = [field_elev(*c) for c in CASTLES]
assert all(TIDE["level_low"] + 0.1 < e < TIDE["level_high"] - 0.02 for e in elevs) and elevs == sorted(elevs, reverse=True)
assert TIDE["level_low"] + 0.2 < SLIP_ELEV < TIDE["level_high"] - 0.04
for p in CASTLES + [SLIP, SPADE]:
    assert not is_deep(*p), "in the deep sea: %s" % (p,)
bys = [field_elev(*b) for b in BOTTLES]
assert all(TIDE["level_high"] - 0.04 < e < TIDE["level_high"] - 0.015 for e in bys), "a strandline spot the flood misses or covers too long"
for p in BOTTLES:
    assert not is_deep(*p)
print("bottles: %d strandline spots (%.3f..%.3f) %s" % (len(BOTTLES), min(bys), max(bys), BOTTLES))
print("living: %d castle spots (%.3f..%.3f), %d pools (rims %.3f..%.3f), slipway %s, %d seats" % (
    len(CASTLES), elevs[-1], elevs[0], len(POOL_INFO), min(q["rim"] for q in POOL_INFO), max(q["rim"] for q in POOL_INFO), SLIP, len(SEATS)))
kinds = {}
for t in d["trees"]:
    kinds[t[2]] = kinds.get(t[2], 0) + 1
print("props:", len(d["props"]) - len(SHORE), "+", len(SHORE), "posts | trees:", kinds, "| spec bytes:", len(text))
for path in ["server/priv/world_seeds/ebbmere.json", "gates-of-elyra/tests/world_fixtures/ebbmere.json"]:
    open(path, "w").write(text)
print("wrote both files")
