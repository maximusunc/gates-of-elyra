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
    {"id": "ebbmere_way_home", "type": "portal", "position": [-1322, 860], "color": [0.80, 0.90, 0.92], "label": "the way back to the Vale",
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
# Everything below is laid AFTER the scatter, so no tree or prop elsewhere moves: what stands where these go is
# dropped instead (CLEARINGS). All of it is the world kit (docs/world-kit.md) plus the world's own director
# (scripts/presentation/mechanics/worlds/ebbmere.gd), which reads the `ebbmere` block.
AUDIO = "res://assets/audio/"
SPR = "res://assets/sprites/"
LAMPLIGHT = (1.0, 0.86, 0.6)
ITEMS = [   # the world's own small things (ids 1080-1099)
    {"id": 1080, "key": "eb_cockle", "name": "Cockle Shell", "category": "material", "color": [0.94, 0.86, 0.76], "sell": 1,
     "pickup": "a cockle shell"},
    {"id": 1081, "key": "eb_sea_pink", "name": "Sea Pinks", "category": "material", "color": [0.95, 0.60, 0.74], "sell": 1,
     "pickup": "a tuft of sea pinks"},
    {"id": 1082, "key": "eb_samphire", "name": "Samphire", "category": "material", "color": [0.52, 0.72, 0.40], "sell": 1,
     "pickup": "a sprig of samphire"},
    {"id": 1083, "key": "eb_sea_glass", "name": "Sea-Glass", "category": "trinket", "color": [0.56, 0.86, 0.80], "sell": 2},
]

# THE DRIFTWOOD FIRE, at the top of the beach above the highest tide, a short walk from where you arrive.
FIRE = (-1060, 930)          # the ring's ground point; the flames stand FIRE_LIFT above it
FIRE_LIFT = 8
FIRE_FLAME = (FIRE[0], FIRE[1] - FIRE_LIFT)
FIRE_LOGS = [                # (id, centre, which way its sitters face, their lift onto it)
    ("eb_fire_log_n", (FIRE[0], FIRE[1] - 44), "south", -4),
    ("eb_fire_log_sw", (FIRE[0] - 48, FIRE[1] + 30), "north", -1),
    ("eb_fire_log_se", (FIRE[0] + 48, FIRE[1] + 30), "north", -1),
]
CHIMES_AT = (-1160, 922)     # the shell chime's frame, west of the fire
GARDEN = (-916, 912)         # THE DUNE BED, east of the fire
GARDEN_SPOTS = [[GARDEN[0] + dx, GARDEN[1] + dy + 2] for dx, dy in
                [(-32, -7), (-16, -7), (0, -7), (16, -7), (32, -7), (-24, 6), (-8, 6), (8, 6), (24, 6)]]
GARDEN_KINDS = {   # key -> (its name, what Examine says when it's open, its soft light)
    "thrift": ("sea thrift", "Pink pompoms on wiry stems, nodding at the sea as if they'd been told a joke.", [1.0, 0.84, 0.90]),
    "sea_holly": ("sea holly", "Blue-grey and prickly, and very sure of itself. Bees love it anyway.", [0.82, 0.90, 1.0]),
    "horned_poppy": ("horned poppy", "A yellow poppy with petals like tissue paper. It looks surprised to be growing in sand.", [1.0, 0.94, 0.66]),
    "sea_kale": ("sea kale", "Big frilled leaves and a cloud of small white flowers that smell of honey.", [0.96, 0.98, 0.94]),
    "bindweed": ("sea bindweed", "Pink-and-white trumpets lying flat on the sand, all turned toward the light.", [1.0, 0.88, 0.94]),
}

# THE LAMPLIGHTERS' WAY: a line of old lantern posts across the flats from the landing to the lighthouse point. Anyone
# can light one; it burns a whole tide for everyone, then gutters back down (kit lamps).
WAY = [(-1150, 650), (-720, 470), (-260, 300), (180, 170), (640, 40), (1000, -60), (1230, -150)]
WAY_STEP = 205.0
# THE LAMPLIGHTERS' BENCH on the point, facing out to sea: sit a while and your own evening comes down.
BENCH = (1310, -238)
BENCH_SEATS = [(BENCH[0] - 9, BENCH[1] - 3), (BENCH[0] + 9, BENCH[1] - 3)]

LIFE_PLACED = [(FIRE[0], FIRE[1], 30), (CHIMES_AT[0], CHIMES_AT[1], 14), (GARDEN[0], GARDEN[1], 50),
               (BENCH[0], BENCH[1], 26)] + [(lx, ly, 22) for _, (lx, ly), _, _ in FIRE_LOGS]
CLEARINGS = [(FIRE[0], FIRE[1], 96), (CHIMES_AT[0], CHIMES_AT[1], 34), (GARDEN[0], GARDEN[1], 66), (BENCH[0], BENCH[1] - 10, 62)]


def creek_dist(p):
    return min(poly_dist(p, c) for c in CREEKS)


def pool_edge(p):
    return min(math.hypot(p[0] - px, p[1] - py) - pr for px, py, pr in POOLS)


def free_of(p, r, extra=()):
    """No scattered tree, prop, dig spot or thing of ours within r (each thing's own size added)."""
    for t in TREES:
        if math.hypot(p[0] - t[0], p[1] - t[1]) < r + 12:
            return False
    for q in SPECIAL + PROPS:
        if math.hypot(p[0] - q["position"][0], p[1] - q["position"][1]) < r + 12:
            return False
    for s in DIG_SPOTS:
        if math.hypot(p[0] - s["position"][0], p[1] - s["position"][1]) < r + 40:
            return False
    for x, y, pr in LIFE_PLACED + list(extra):
        if math.hypot(p[0] - x, p[1] - y) < r + pr:
            return False
    return True


def find_near(target, ok, rng, reach=70.0, tries=400):
    """The nearest acceptable point to `target` (a seeded spiral search), or None."""
    best = None
    for k in range(tries):
        a = rng.uniform(0, math.tau)
        d = reach * math.sqrt(k / tries)
        p = (round(target[0] + math.cos(a) * d), round(target[1] + math.sin(a) * d))
        if ok(p):
            if best is None or math.hypot(p[0] - target[0], p[1] - target[1]) < math.hypot(best[0] - target[0], best[1] - target[1]):
                best = p
    return best


# drop what stands in the clearings (scattered trees and props only: the authored ones stay where they are)
def _in_clearing(x, y):
    return any(math.hypot(x - cx, y - cy) < cr for cx, cy, cr in CLEARINGS)


TREES[:] = [t for t in TREES if not _in_clearing(t[0], t[1])]
PROPS[:] = [p for p in PROPS if not _in_clearing(*p["position"])]

rng_life = random.Random(0xEBB1)
WAYMARKS = []
_way_len = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(WAY[:-1], WAY[1:]))
_n_marks = int(_way_len // WAY_STEP) + 1
for k in range(_n_marks):
    d = k * _way_len / max(1, _n_marks - 1)
    for a, b in zip(WAY[:-1], WAY[1:]):
        seg = math.hypot(b[0] - a[0], b[1] - a[1])
        if d <= seg + 1e-6:
            target = (a[0] + (b[0] - a[0]) * d / seg, a[1] + (b[1] - a[1]) * d / seg)
            break
        d -= seg

    def _ok_mark(p):
        e = field_elev(*p)
        return (0.44 <= e <= 0.86 and not is_deep(*p) and creek_dist(p) > CREEK_HALF + 26 and pool_edge(p) > 28
                and not near_posts(p, 40) and free_of(p, 22, [(x, y, 60) for x, y in WAYMARKS]))
    p = find_near(target, _ok_mark, rng_life)
    if p is not None:
        WAYMARKS.append(p)
assert len(WAYMARKS) >= 10, "too few waymarks: %d" % len(WAYMARKS)
LIFE_PLACED += [(x, y, 20) for x, y in WAYMARKS]

LIFE_PROPS = [prop("eb_fire", "eb_fire_ring", FIRE, LAMPLIGHT, "the driftwood fire",
                   "A ring of beach stones round a fire of driftwood. There is salt in the wood, so the flames go blue and green "
                   "at the tips. Somebody keeps it banked; nobody remembers who. It burns brighter the more people sit round it.",
                   tags=["warm", "together", "salt"], solid=True, radius=13)]
FENCES = []
SEATS = []


def seat(id, at, face, off, pose_lift=None):
    n = math.hypot(face[0], face[1]) or 1.0
    s = {"id": id, "at": [round(at[0]), round(at[1])], "face": [round(face[0] / n, 3), round(face[1] / n, 3)],
         "off": [round(off[0]), round(off[1])]}
    if pose_lift is not None:
        s["pose_lift"] = pose_lift
    SEATS.append(s)


for log_id, (lx, ly), facing, lift in FIRE_LOGS:
    LIFE_PROPS.append(prop(log_id, "eb_fire_log", (lx, ly), WHITE, "a driftwood log by the fire", solid=False))
    # the log blocks as a short capsule, so only sitting puts you on it
    FENCES.append({"from": [lx - 19, ly - 4], "to": [lx + 19, ly - 4], "thickness": 10})
    for k, dx in (("a", -11), ("b", 11)):
        at = (lx + dx, ly - 5)
        off = (at[0], ly - 18) if facing == "south" else (at[0], ly + 9)
        seat("%s_%s" % (log_id, k), at, (FIRE_FLAME[0] - at[0], FIRE_FLAME[1] - at[1]), off, pose_lift=lift)

LIFE_PROPS.append(prop("eb_dune_bed", "eb_dune_bed", GARDEN, WHITE, "the dune bed",
                       "A bed of damp sand in a ring of driftwood and shells, above the reach of the tide. Things the flats give up "
                       "grow here, if somebody plants them: two of them make a seed.", tags=["green", "together"]))
LIFE_PROPS.append(prop("eb_watch_bench", "eb_watch_bench", BENCH, WHITE, "the lamplighters' bench",
                       "A bench of old ship's planks, worn smooth, facing out to sea. The lamplighters sat here between lighting the lamp "
                       "and putting it out. Sit a while, and the evening comes sooner here.", tags=["quiet", "salt"]))
FENCES.append({"from": [BENCH[0] - 16, BENCH[1] - 2], "to": [BENCH[0] + 16, BENCH[1] - 2], "thickness": 8})
for i, (sx, sy) in enumerate(BENCH_SEATS):
    seat("eb_watch_%s" % "ab"[i], (sx, sy), (0, -1), (sx, BENCH[1] + 12), pose_lift=-2)
for i, (x, y) in enumerate(WAYMARKS):
    LIFE_PROPS.append(prop("eb_waymark_%02d" % i, "eb_waymark", (x, y), LAMPLIGHT, "a waymark lantern", solid=True, radius=4))
LIFE_PROPS[-len(WAYMARKS)]["interactive"] = True
LIFE_PROPS[-len(WAYMARKS)]["lore"] = (
    "The first of the waymarks: lantern posts the lamplighters set out across the flats, so whoever walked to the lighthouse "
    "at low water could find the way back. Light one and it burns a whole tide, for anyone out on the sand.")


# BEACHCOMBING: things lying about that anyone can pick up; the tide brings more (kit pickups)
def pickups(kind, n, region_test, ok, regrow, salt):
    rng = random.Random(salt)
    out, tries = [], 0
    while len(out) < n and tries < 20000:
        tries += 1
        p = (round(rng.uniform(-1700, 1700)), round(rng.uniform(-700, 1100)))
        if not region_test(p) or not ok(p) or not free_of(p, 14, [(x, y, 46) for x, y in out]):
            continue
        out.append(p)
    assert len(out) == n, "too few %s pickups: %d" % (kind, len(out))
    LIFE_PLACED.extend((x, y, 10) for x, y in out)
    return [{"id": "%s_%d" % (kind, i + 1), "kind": kind, "position": [x, y], "regrow_seconds": regrow} for i, (x, y) in enumerate(out)]


PICKUPS = []
# sea pinks on the dunes round the landing and the fire
PICKUPS += pickups("eb_sea_pink", 10, lambda p: -1600 <= p[0] <= -700 and 700 <= p[1] <= 1060,
                   lambda p: field_elev(*p) >= 0.86, 600, 0x51)
# cockles out on the ridge and the terrace: the tide brings more each time it goes out
PICKUPS += pickups("eb_cockle", 12, lambda p: -1500 <= p[0] <= 700 and -420 <= p[1] <= 520,
                   lambda p: 0.44 <= field_elev(*p) <= 0.74 and creek_dist(p) > 60 and pool_edge(p) > 24, 360, 0x52)
# samphire at the edges of the creeks and pools
PICKUPS += pickups("eb_samphire", 9, lambda p: -1600 <= p[0] <= 1500 and -560 <= p[1] <= 480,
                   lambda p: field_elev(*p) >= 0.38 and (CREEK_HALF + 16 <= creek_dist(p) <= CREEK_HALF + 50 or 10 <= pool_edge(p) <= 34),
                   480, 0x53)


# THE STRAND BOTTLE: one bottle a day, washed up on the high-water line (somewhere along it); a note inside.
def strand_spot(x):
    for y in range(300, 900, 4):
        if field_elev(x, y) >= 0.80:
            return (x, y + 6)
    return None


BOTTLE_SPOTS = []
for x in (-1520, -1180, -820, -420, 0, 380, 760, 1180, 1560):
    def _ok_bottle(p):
        return field_elev(*p) >= 0.78 and free_of(p, 16)
    t = strand_spot(x)
    p = find_near(t, _ok_bottle, rng_life, reach=60) if t else None
    if p is not None:
        BOTTLE_SPOTS.append(p)
assert len(BOTTLE_SPOTS) >= 7, "too few bottle spots: %d" % len(BOTTLE_SPOTS)
LIFE_PLACED += [(x, y, 14) for x, y in BOTTLE_SPOTS]

# SEA-GLASS: one piece a day, at the edge of a pool, found only when you and your companion come by together.
GLASS_SPOTS = []
for px, py, pr in sorted(POOLS, key=lambda q: q[0]):
    if len(GLASS_SPOTS) >= 8 or not (-1300 <= px <= 1300 and -420 <= py <= 380):
        continue

    def _ok_glass(p):
        return field_elev(*p) >= 0.42 and 6 <= pool_edge(p) <= 26 and free_of(p, 14)
    p = find_near((px, py + pr + 14), _ok_glass, rng_life, reach=50)
    if p is not None:
        GLASS_SPOTS.append(p)
assert len(GLASS_SPOTS) >= 5, "too few sea-glass spots: %d" % len(GLASS_SPOTS)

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
                                                           "eb_fire_ring", "eb_fire_log", "eb_dune_bed", "eb_watch_bench", "eb_waymark"]},
        # the waymark lanterns rest dim (a faint glow, so you can see the way) and burn warm once someone lights one
        "prop_lights": {"eb_waymark": {"radius": 22, "y": -16, "alpha": 0.16,
                                       "warm": {"radius": 62, "alpha": 0.56, "color": [1.0, 0.74, 0.42],
                                                "flicker": 0.06, "core": [4, -16], "core_radius": 5}},
                        "eb_fire_ring": {"radius": 30, "y": -6, "alpha": 0.26}},
    },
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
        "cant_dig": "Your companion pats at the sand, but this shape cannot dig. A fox, a rabbit or a wolf could.",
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

# ── LIVING ON THE FLATS: the kit's blocks (docs/world-kit.md) ─────────────────────────────────────────
SIT_LINES = [
    "You sit down. The sea is busy going somewhere, and you needn't.",
    "You sit a while and watch the water come and go. Your companion settles beside you.",
    "A good place to sit. The wind does the talking.",
]
BOTTLE_NOTES = [   # the note in today's bottle: one a day, in turn (EbbAlmanac.note_index), the same for everyone
    "If you are reading this, the tide brought it to you, and I am glad it did.",
    "I came here every day one summer. The sea never once told me to hurry.",
    "Look down. The sky is in the sand again.",
    "My companion found a starfish here and was very proud of it. I thought you should know.",
    "Whoever lit the lanterns last night: thank you. I found my way back.",
    "It goes out, it comes back. So will whatever you're missing.",
    "I buried a cockle shell for luck and then forgot where. Keep it, if you find it.",
    "Today I walked to the lighthouse and back before the sea did. I won.",
    "Nothing to say. I just wanted to send something out and see where it went. Here, it seems.",
    "Sit by the fire a while. Somebody always comes.",
    "The best shells are the ones with a little hole in them. You can wear those.",
    "Dear finder: the sea is very big and you are doing fine.",
    "I left a lantern lit at the end of the way. If it's gone out, would you light it for me?",
    "Low tide, early. A pink sky in every puddle. I wish you'd been here. Maybe you were.",
]
HANGOUT = {
    "fire": {
        "id": "eb_fire", "center": list(FIRE_FLAME), "seat_prefix": "eb_fire_log_",
        "embers": 0.24, "per_sitter": 0.26, "rise_seconds": 6.0, "fall_seconds": 45.0, "node_name": "DriftwoodFire",
        # salt in the driftwood: the flames go blue and green at the tips
        "look": {"colors": {"core": [1.0, 0.96, 0.84], "mid": [1.0, 0.74, 0.40], "outer": [0.96, 0.50, 0.30],
                            "tip": [0.40, 0.84, 0.76], "glow": [1.0, 0.76, 0.50], "smoke": [0.80, 0.82, 0.86]},
                 "flames": True, "sparks": True, "smoke": True, "scale": 1.05, "glow_scale": 1.1},
        "lines": {"sit": "You sit down by the driftwood fire. The salt in the wood turns the flames blue at the tips."},
    },
    "gestures": ["wave", "yawn", "hum"],
    # the hum's note: A major pentatonic, the key of Ebbmere's music (gates-of-elyra/tools/gen_chimes.py --prefix eb)
    "hum": {"sounds": [AUDIO + "eb_hum_%d.ogg" % i for i in range(3)], "volume_db": -16},
    # THE SHELL CHIME by the fire: razor shells and whelks on fishing line, hung from a driftwood frame
    "chimes": {"id": "eb_shell_chime", "at": list(CHIMES_AT), "count": 5, "spacing": 7, "reach": 40, "label": "a shell chime",
               "sounds": [AUDIO + "eb_chime_%d.ogg" % i for i in range(5)], "volume_db": -15,
               "look": {"wood": [0.62, 0.56, 0.48], "wood_lit": [0.86, 0.80, 0.70], "metal": [0.96, 0.92, 0.86],
                        "metal_dark": [0.78, 0.66, 0.62], "gleam": [1.0, 0.94, 0.92], "thread": [0.86, 0.86, 0.80, 0.8]}},
    # THE LAMPLIGHTERS' WAY: a touch lights a waymark, and it burns a whole tide for everyone on the flats
    "lamps": {
        "types": ["eb_waymark"], "reach": 44, "notice": 150, "warm_seconds": int(TIDE["period_s"]),
        "label": "a waymark lantern", "verb": "Light", "icon": "paper_lamp",
        "lines": {"first": "The lantern catches. It will burn a whole tide, for anyone out on the sand.",
                  "lit": ["The lantern catches and burns warm.", "It glows. Someone out on the flats will be glad of it.",
                          "A small warm light on the way to the lighthouse.", "The lantern wakes, and the wet sand round it holds the light."],
                  "warm": "It's burning already. Your touch keeps it going a while longer.",
                  "far": "Walk up to the lantern to light it."},
    },
    # THE DUNE BED: plant two things from the flats, and in an hour something opens for everyone
    "garden": {
        "id": "eb_dune_bed", "center": list(GARDEN), "label": "the dune bed", "spots": GARDEN_SPOTS, "herbs": 2,
        "seed_items": ["eb_sea_pink", "eb_samphire", "eb_cockle"], "reach": 30, "notice": 160,
        "kinds": list(GARDEN_KINDS), "atlas": SPR + "eb_garden.png", "frame": [16, 24], "foot": [9, 21],
        "names": {k: v[0] for k, v in GARDEN_KINDS.items()},
        "lore": {k: v[1] for k, v in GARDEN_KINDS.items()},
        "glows": {k: v[2] for k, v in GARDEN_KINDS.items()},
        "lines": {
            "empty": "An empty spot in the dune bed, the sand dug over and damp. Two things from the flats make a seed; plant one, and in an hour or so it opens, for anyone passing.",
            "need": "Two things from the flats make a seed (sea pinks, samphire, cockle shells). Bring a couple back and plant one here.",
            "planted": "You press the seed into the damp sand and push a little driftwood tag in beside it, with your name on. It will open in about an hour.",
            "first_planted": "You press the seed into the damp sand and push a little driftwood tag in beside it, with your name on. Come back in about an hour and it will be open, for whoever is passing.",
            "today": "You've planted one today. The bed will keep it; plant another tomorrow.",
            "taken": "Somebody has just planted there. Try another spot.",
            "away": "Walk up to the bed to plant.",
            "sprout": "A sprout, with a little driftwood tag beside it: %s. It will open in about %s.",
            "bud": "A bud, nearly ready, with a little driftwood tag: %s. It will open in about %s.",
            "open": "A %s, open in the sea wind. The little driftwood tag beside it says %s.",
            "press": "",
            "wilted": "A %s, gone over now. Its tag says %s. Soon the spot will be free for another seed.",
            "friend_planted": "%s plants a seed in the dune bed.",
            "opened": "Something has opened in the dune bed.",
        },
    },
    "daily_finds": [
        # THE STRAND BOTTLE: one washes up each day, somewhere along the high-water line, with a note in it (the director
        # reads it out: the `ebbmere.notes` block)
        {"key": "eb_bottle", "spots": [list(p) for p in BOTTLE_SPOTS], "rule": {"mode": "shuffle", "per_day": 1, "salt": 41},
         "reach": 60, "coins": 3, "per": "day", "show": "near", "show_within": 220, "notice": 200,
         "label": "a bottle in the wrack", "verb": "Open", "icon": "coin",
         "lore": "A green glass bottle, corked, lying in the wrack where the last high water left it. There's a rolled-up note inside.",
         "look": {"sprite": SPR + "eb_bottle.png", "foot": [8, 9]},
         "lines": {"given": "You work the cork out and shake the note loose. Tucked in with it: %d coins.",
                   "already": "You've had today's bottle. The sea will bring another tomorrow, somewhere along the strand.",
                   "away": "Walk up to the bottle to open it."}},
        # SEA-GLASS: one piece a day by the edge of a pool, found when you and your companion come by together
        {"key": "eb_glass", "spots": [list(p) for p in GLASS_SPOTS], "rule": {"mode": "shuffle", "per_day": 1, "salt": 42},
         "reach": 60, "coins": 2, "item": "eb_sea_glass", "count": 1, "per": "day",
         "show": "together", "show_within": 130, "companion_within": 150, "notice": 170,
         "label": "a glint of sea-glass", "item_name": "a piece of sea-glass", "verb": "Take",
         "lore": "A piece of sea-glass, worn soft as a sweet by the tide, at the edge of the pool.",
         "look": {"icon": "eb_sea_glass", "size": 12, "glow": [0.7, 1.0, 0.92]},
         "lines": {"found": "Your companion noses at something by the pool's edge: a glint of sea-glass.",
                   "given": "You pocket the sea-glass, still wet. %d coins{item}.",
                   "already": "You've had today's sea-glass. The tide will leave another tomorrow, by some other pool.",
                   "away": "Walk up to it to take it."}},
    ],
}
# The world's own director (mechanics/worlds/ebbmere.gd) reads this block.
LIFE = {
    # THE LAMPLIGHTERS' BENCH: sit on it a few seconds and YOUR evening comes down (only your screen), the view drifts out
    # over the water, and every lit lantern on the flats shines back; get up and it holds a little, then eases back.
    "watch": {
        "seats": ["eb_watch_a", "eb_watch_b"], "sit_seconds": 4.0, "fade_in": 7.0, "linger": 20.0, "fade_out": 12.0,
        "look": [-150, -40], "zoom": 0.84, "ease": 1.2,
        "tint": [0.70, 0.72, 0.98], "vignette": [0.10, 0.10, 0.30], "vstrength": 0.5,
        "lamp_radius": 0.6, "lamp_alpha": 0.25, "fireflies": 0.0,
        "lines": {"evening": "The light goes long and blue over the flats. Out on the sand, every lantern somebody lit shines back at you.",
                  "again": "The evening comes down over the water again.",
                  "companion": "Your companion leans against you and watches the lighthouse lamp."},
    },
    # SEA-SPARKLE: about one day in five, never announced, the wet sand lights where anyone steps on it
    "sparkle": {
        "every": 5, "salt": 23, "band": 0.10,
        "footprints": {"style": "glow", "color": [0.46, 1.0, 0.86], "life": 6.0, "spacing": 12.0, "max_prints": 260},
        "lines": {"first": "Where you step, the wet sand lights up blue-green, then fades. The flats are full of sea-sparkle today.",
                  "companion": "Your companion pounces on its own glowing pawprints."},
    },
    # THE NOTE IN TODAY'S BOTTLE
    "notes": {"find": "eb_bottle", "salt": 5, "delay": 3.5, "lines": BOTTLE_NOTES},
}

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
out.append('\t"items": [\n%s\n\t],' % block(ITEMS))
out.append('\t"pickups": [\n%s\n\t],' % block(PICKUPS))
out.append('\t"seats": [\n%s\n\t],' % block(SEATS))
out.append('\t"sit_lines": %s,' % json.dumps(SIT_LINES, ensure_ascii=False))
out.append('\t"fences": [\n%s\n\t],' % block(FENCES))
out.append('\t"hangout": %s,' % json.dumps(HANGOUT, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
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
# living on the flats: the fire, the bed and the bench stand dry at the highest tide; nothing is in the deep sea
for p in [FIRE, GARDEN, BENCH, CHIMES_AT] + [tuple(s["at"]) for s in SEATS]:
    assert field_elev(*p) > TIDE["level_high"] + 0.05, "floods at high water: %s" % (p,)
for p in WAYMARKS + BOTTLE_SPOTS + GLASS_SPOTS + [tuple(q["position"]) for q in PICKUPS]:
    assert not is_deep(*p), "in the deep sea: %s" % (p,)
assert len({i["id"] for i in ITEMS}) == len(ITEMS) and all(1080 <= i["id"] <= 1099 and i["key"].startswith("eb_") for i in ITEMS)
assert len({q["id"] for q in PICKUPS}) == len(PICKUPS)
print("living: %d waymarks, %d pickups, %d bottle spots, %d glass spots, %d seats" % (
    len(WAYMARKS), len(PICKUPS), len(BOTTLE_SPOTS), len(GLASS_SPOTS), len(SEATS)))
kinds = {}
for t in d["trees"]:
    kinds[t[2]] = kinds.get(t[2], 0) + 1
print("props:", len(d["props"]) - len(SHORE), "+", len(SHORE), "posts | trees:", kinds, "| spec bytes:", len(text))
for path in ["server/priv/world_seeds/ebbmere.json", "gates-of-elyra/tests/world_fixtures/ebbmere.json"]:
    open(path, "w").write(text)
print("wrote both files")
