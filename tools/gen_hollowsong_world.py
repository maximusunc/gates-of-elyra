#!/usr/bin/env python3
"""Generate HOLLOWSONG, the echo canyon, as a world spec.

A walk-and-call world (3600 x 2600): banded red cliffs, wind-carved arches and a dry riverbed at sunset.
Every sound comes back, and the echoes show as soft visible ripples. No goal, no puzzle: a warm, wide, golden
place to wander and call out in.

Its one SECRET (docs/home-world-and-secrets-design.md, "Hollowsong"): a hidden cave, the only place in the
canyon that answers WRONG. In wolf form your companion howls on command (the radial's "Howl"); the canyon
howls back, and the ripples are computed from the authored wall geometry below (the pure EchoField on the
client). One answer comes late and violet from a spot with no wall at all: the cave. Howl again from
somewhere else and the two bearings cross near it; walk up and a crack in the cliff opens (reveal type
"echo"), and the answering stone inside is claimed through the usual flow. Every number (speed, reach, error
by bond, cooldown, the notice and reveal radii) lives in this file's data, not in code.

Hand-authored: regions, the cliffs (rect footprints; their edges ARE the echoing walls), the arches, ponds,
the cave's place, every lore line, the art override and the secret. Procedural (seeded, so re-running
reproduces it): the scatter of trees and props, kept clear of cliffs, ponds, the landing, the slot and the
stone. The generator also flood-fills the walkable ground and asserts that the spawn reaches the stone, the
slot and every region.

Art assets come from gates-of-elyra/tools/gen_hollowsong.py. Writes the server seed and the client test fixture.
Run from the repo root:  python3 tools/gen_hollowsong_world.py
"""
import json
import math
import random

random.seed(0x4011A)

BOUNDS_MIN = (-1800, -1300)
BOUNDS_MAX = (1800, 1300)
PLAYER_SPAWN = [-1500, 420]
COMPANION_SPAWN = [-1530, 450]
PORTALS = [
    {"id": "hollowsong_way_home", "type": "portal", "position": [-1572, 420], "color": [1.0, 0.78, 0.54], "label": "the way back to the Vale",
     "target_world": "11111111-1111-1111-1111-111111111111", "target_portal": "vale_gateway"},
]

# ── regions: a 4-column partition (8 regions) ─────────────────────────────────────────────────────────
REGIONS = [
    ("red_stair",        (-1800, -1300), (-1100, -300), (0.98, 0.80, 0.70)),
    ("sundown_landing",  (-1800, -300),  (-1100, 1300), (1.00, 0.88, 0.72)),
    ("whisper_walls",    (-1100, -1300), (-100, -400),  (0.94, 0.78, 0.72)),
    ("dry_run",          (-1100, -400),  (-100, 1300),  (1.00, 0.90, 0.74)),
    ("the_choir",        (-100, -1300),  (900, 500),    (1.00, 0.84, 0.70)),
    ("hoodoo_flats",     (-100, 500),    (900, 1300),   (0.96, 0.80, 0.70)),
    ("the_hush",         (900, -1300),   (1800, -300),  (0.86, 0.78, 0.92)),
    ("cottonwood_bend",  (900, -300),    (1800, 1300),  (1.00, 0.88, 0.66)),
]

POOL = [0.34, 0.46, 0.54]
PONDS = [
    {"center": [-1000, 340], "radius": 46, "color": POOL},     # a seep by the landing
    {"center": [200, 330], "radius": 40, "color": POOL},
    {"center": [-100, -330], "radius": 38, "color": POOL},     # tucked under the Great Arch
    {"center": [1000, 620], "radius": 52, "color": POOL},
    {"center": [1550, 430], "radius": 64, "color": POOL},      # the bend's long pool
    {"center": [1470, 520], "radius": 50, "color": POOL},
    {"center": [-600, 900], "radius": 44, "color": POOL},
]

LANDMARKS = [
    {"type": "great_tree", "position": [1380, 640]},
    {"type": "great_tree", "position": [-1000, 720]},
    {"type": "great_tree", "position": [720, -300]},
]

VEIN = {"rect": [-1700, 20, 3400, 110], "color": [0.92, 0.78, 0.60], "rim": [0.98, 0.90, 0.74]}

# ── the cliffs. Every cliff is a footprint rect [x, y, w, depth] whose SOUTH edge is its foot (the drawn
# face). The edges of the footprints that collide are the canyon's echoing WALLS (see walls_of). ───────────
BANDS_RED = [[0.60, 0.26, 0.20], [0.74, 0.38, 0.26], [0.84, 0.54, 0.38], [0.52, 0.22, 0.20], [0.90, 0.68, 0.48]]
BANDS_ROSE = [[0.66, 0.34, 0.30], [0.78, 0.46, 0.38], [0.86, 0.60, 0.48], [0.58, 0.28, 0.28]]
BANDS_OCHRE = [[0.72, 0.46, 0.24], [0.84, 0.60, 0.32], [0.92, 0.74, 0.46], [0.64, 0.38, 0.22]]
BANDS_VIOLET = [[0.50, 0.28, 0.34], [0.64, 0.38, 0.42], [0.76, 0.52, 0.50], [0.44, 0.24, 0.32]]
TOP = [0.90, 0.74, 0.54]

CLIFFS = []
WALLS = []     # [x1, y1, x2, y2] edges of every colliding footprint


def _edges(rect):
    x, y, w, h = rect
    return [[x, y, x + w, y], [x + w, y, x + w, y + h], [x + w, y + h, x, y + h], [x, y + h, x, y]]


def cliff(cid, x, feet, w, depth, h, tiers=(), bands=None, arch=None, cave=None, solid_rects=None):
    rect = [round(x), round(feet - depth), round(w), round(depth)]
    b = {"id": cid, "view": "cliff", "rect": rect, "h": h, "roof": list(TOP), "bands": bands or BANDS_RED}
    if tiers:
        b["tiers"] = [{"inset": i, "h": th} for i, th in tiers]
    if arch:
        b["arch"] = arch
    if cave:
        b["cave"] = cave
    rects = [rect]
    if solid_rects:
        rects = [[round(a) for a in r] for r in solid_rects]
        b["solid_rects"] = rects
    CLIFFS.append(b)
    for r in rects:
        WALLS.extend([[round(v) for v in e] for e in _edges(r)])
    return b


SLOT_X0, SLOT_X1 = 900, 1500       # the slot's footprint along the north rim
SLOT_MOUTH_Y = -760                # where the flanks end (their feet)
CAVE_FEET = -1080                  # the back wall's foot: the cave is in its face
CAVE_X = 1200

# the north rim: tall faces along the whole top of the canyon (nothing walkable is north of them)
rng = random.Random(77)
x = -1800
k = 0
while x < 1800:
    w = rng.randint(260, 400)
    if x + w > SLOT_X0 and x < SLOT_X1:
        x = SLOT_X1
        continue
    feet = -1010 - rng.randint(0, 40)
    h = rng.randint(130, 190)
    tiers = [(rng.randint(24, 40), rng.randint(40, 70))] + ([(rng.randint(24, 36), rng.randint(30, 50))] if rng.random() < 0.5 else [])
    cliff("rim_n_%d" % k, x, feet, min(w, 1800 - x) + 12, 220, h, tiers, bands=rng.choice([BANDS_RED, BANDS_ROSE, BANDS_OCHRE]))
    x += w
    k += 1

# the slot: two deep flanks and a back wall with the cave in its face
cliff("slot_west", SLOT_X0, SLOT_MOUTH_Y, 200, 470, 150, [(26, 50)], bands=BANDS_VIOLET)
cliff("slot_east", SLOT_X1 - 200, SLOT_MOUTH_Y, 200, 470, 150, [(26, 50)], bands=BANDS_VIOLET)
cliff("slot_back", 1100, CAVE_FEET, 200, 150, 170, [(20, 60)], bands=BANDS_VIOLET, cave={"x": CAVE_X - 1200, "w": 60, "h": 84})

# the south rim: lower, so it never hides the canyon floor
x = -1800
k = 0
while x < 1800:
    w = rng.randint(280, 420)
    cliff("rim_s_%d" % k, x, 1235 + rng.randint(0, 20), min(w, 1800 - x) + 12, 130, rng.randint(60, 100), [(rng.randint(22, 34), rng.randint(24, 40))],
          bands=rng.choice([BANDS_RED, BANDS_ROSE, BANDS_OCHRE]))
    x += w
    k += 1

# buttes and mesas standing in the canyon: (id, centre x, foot y, width, depth, height, tiers, bands)
BUTTES = [
    ("butte_stair",   -1300, -450, 320, 120, 140, [(36, 46)], BANDS_ROSE),
    ("butte_gate",     -800, -150, 260, 110, 110, [(30, 40)], BANDS_RED),
    ("butte_south",    -450,  250, 200,  90,  90, [(26, 40)], BANDS_OCHRE),
    ("butte_whisper",  -350, -700, 280, 120, 150, [(34, 50)], BANDS_RED),
    ("butte_choir",     400, -600, 300, 110, 130, [(36, 44)], BANDS_ROSE),
    ("butte_low",       500,  330, 240, 100, 110, [(30, 40)], BANDS_OCHRE),
    ("butte_hush",      900, -250, 220,  90, 100, [], BANDS_RED),
    ("butte_flats",    -200,  850, 260, 110, 120, [(30, 50)], BANDS_RED),
    ("butte_flats_b",   350,  920, 200,  90,  90, [], BANDS_OCHRE),
    ("butte_bend",     1100,  300, 280, 110, 120, [(34, 44)], BANDS_ROSE),
    ("butte_bend_b",   1300,  980, 320, 120, 140, [(36, 50)], BANDS_RED),
    ("butte_hush_b",   1450, -430, 240, 100, 110, [], BANDS_VIOLET),
]
for cid, cx, feet, w, d, h, tiers, bands in BUTTES:
    cliff(cid, cx - w / 2, feet, w, d, h, tiers, bands)

# arches: the opening is walkable (only the two legs collide)
ARCHES = [
    # (id, centre x, foot y, width, depth, height, gap half-width, gap height, bands)
    ("great_arch",  0,    -80, 380, 90, 170, 70, 92, BANDS_RED),
    ("wren_arch",  -700, -560, 260, 80, 130, 50, 70, BANDS_ROSE),
    ("needle_eye",  700,  640, 240, 80, 120, 46, 66, BANDS_OCHRE),
]
for cid, cx, feet, w, d, h, gh, gv, bands in ARCHES:
    x0 = cx - w / 2
    leg = w / 2 - gh
    cliff(cid, x0, feet, w, d, h, [(30, 36)], bands, arch={"x0": -gh, "x1": gh, "h": gv},
          solid_rects=[[x0, feet - d, leg, d], [cx + gh, feet - d, leg, d]])

# ── the secret's place ───────────────────────────────────────────────────────────────────────────────
STONE = (CAVE_X, CAVE_FEET + 22)         # the answering stone, on the cave's threshold (clear of the face's paint)
CAVE_MOUTH = (CAVE_X, CAVE_FEET + 10)    # what you walk up to
CAVE_ORIGIN = (CAVE_X, CAVE_FEET - 60)   # where the wrong answer truly comes from: inside the rock
SLOT_CLEAR = (SLOT_X0 + 200, SLOT_MOUTH_Y - 360, 200, 520)   # the slot's floor and its mouth, kept bare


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

SPECIAL = [
    prop("landing_ring", "hs_ring", (-1440, 470), WHITE, "an old fire ring",
         "A ring of stones round old ashes, one ember still red. Whoever sat here talked to the canyon for a long while; the ash is all in a neat line, as if it had been listening too."),
    prop("landing_board", "hs_board", (-1540, 380), WHITE, "a notice board",
         "A sun-bleached notice board. 'WELCOME TO HOLLOWSONG. This canyon keeps everything you say to it, and gives it back a little late. Call out and see. A companion in a wolf's shape has the voice for it: tap the little chip at the bottom right, choose Wolf, then Howl.'", solid=True, radius=5),
    prop("choir_board", "hs_board", (-70, 150), WHITE, "the echo-keeper's board",
         "The echo-keeper's notes, in pencil: 'The walls answer from where they stand. Watch the ripples come home. But one voice comes back from where there is NO wall, violet and late, and it has a place of its own. Stand somewhere else and call again; where the two lines cross is where it lives.'", solid=True, radius=5),
    prop("hush_board", "hs_board", (1330, -470), WHITE, "a weathered board",
         "THE HUSH. 'Past here the cliffs lean close. Voices go in. Something answers more slowly than it should, and from the wrong side of the rock.'", solid=True, radius=5),
    prop("landing_cairn", "hs_cairn", (-1380, 330), WHITE, "a little cairn",
         "Seven stones, each smaller than the last. Travellers leave one for every echo they were sure they heard.", solid=True, radius=5),
    prop("stair_cairn", "hs_cairn", (-1250, -250), WHITE, "a cairn",
         "A cairn with a feather pushed in the top. The wind turns the feather, and the feather seems to turn the wind."),
    prop("run_log", "hs_log", (-560, 420), WHITE, "a dry log",
         "A silver-grey log, bleached smooth. It is hollow, and if you put your ear to one end you hear the canyon's own low note, like blowing across a bottle."),
    prop("run_boulder", "hs_boulder", (-300, 120), WHITE, "a round red boulder",
         "A red boulder with a cream stripe through it, warm all the way through. A lizard has been sunning on it, and has left, offended.", solid=True, radius=9),
    prop("whisper_hoodoo", "hs_hoodoo", (-480, -420), WHITE, "a hoodoo",
         "A tall stone column with a cap like a hat. It leans a little toward the wall behind it, the way you lean toward someone telling a secret.", solid=True, radius=9),
    prop("choir_cairn", "hs_cairn", (240, -200), WHITE, "a cairn in the Choir",
         "A cairn at the exact spot where, the keeper's board says, every wall in the Choir answers at once. You say 'hello' very quietly. The canyon says it back, from four sides.", solid=True, radius=5),
    prop("flats_hoodoo_a", "hs_hoodoo", (100, 760), WHITE, "a hoodoo",
         "A banded pillar, red and cream and red again. It is a hundred thousand years of rivers, stacked, and it is currently being used as a perch by a very small bird.", solid=True, radius=9),
    prop("flats_hoodoo_b", "hs_hoodoo", (560, 800), WHITE, "a hoodoo",
         "One of the tall ones. The wind has worn a hole through its middle, and it hums when the breeze is right. Right now it is.", solid=True, radius=9),
    prop("bend_log", "hs_log", (1260, 760), WHITE, "a driftwood log",
         "The river left this here, the last time there was one. It is carried further than any tree grows: stripped, and polished, and entirely at peace with having been so far."),
    prop("bend_yucca", "hs_yucca", (1150, 460), WHITE, "a flowering yucca",
         "A yucca in bloom, a tall white stalk of bells. Moths come for it at night. By day it just stands there looking proud of itself."),
    prop("hush_cairn", "hs_cairn", (1150, -560), WHITE, "a cairn by the slot",
         "A cairn at the slot's mouth. The stones are all slightly warm, and slightly out of tune with each other, and you decide not to ask.", solid=True, radius=5),
]

placed = [(p["position"][0], p["position"][1], 24) for p in SPECIAL]
for lm in LANDMARKS:
    placed.append((lm["position"][0], lm["position"][1], 70))


def _rect_dist(x, y, r):
    rx, ry, rw, rh = r
    dx = max(rx - x, 0, x - (rx + rw))
    dy = max(ry - y, 0, y - (ry + rh))
    return math.hypot(dx, dy)


def clear(x, y, r):
    if not (BOUNDS_MIN[0] + 140 <= x <= BOUNDS_MAX[0] - 140 and BOUNDS_MIN[1] + 140 <= y <= BOUNDS_MAX[1] - 140):
        return False
    if math.hypot(x - PLAYER_SPAWN[0], y - PLAYER_SPAWN[1]) < 190:
        return False
    if any(math.hypot(x - pd["center"][0], y - pd["center"][1]) < pd["radius"] * 1.2 + r + 6 for pd in PONDS):
        return False
    # cliffs: keep their footprints, and the strip they paint over to the north, clear
    for b in CLIFFS:
        rx, ry, rw, rh = b["rect"]
        if _rect_dist(x, y, b["rect"]) < 34 + r:
            return False
        if rx - 16 < x < rx + rw + 16 and ry - 90 < y < ry:
            return False
    if _rect_dist(x, y, SLOT_CLEAR) < 36 + r:
        return False
    vx, vy, vw, vh = VEIN["rect"]
    if _rect_dist(x, y, VEIN["rect"]) < r:
        return False
    if math.hypot(x - STONE[0], y - STONE[1]) < 140 + r:
        return False
    return all(math.hypot(x - px, y - py) >= r + pr for px, py, pr in placed)


def scatter(region_id, n, r, tries=4000):
    rmin, rmax = next((a, b) for rid, a, b, _ in REGIONS if rid == region_id)
    out = []
    for _ in range(tries):
        if len(out) >= n:
            break
        x = random.uniform(rmin[0], rmax[0])
        y = random.uniform(rmin[1], rmax[1])
        if clear(x, y, r):
            placed.append((x, y, r))
            out.append((round(x), round(y)))
    return out


TREES = []
PROPS = []


def trees(region, n, kind, r=24):
    for x, y in scatter(region, n, r):
        TREES.append([x, y, kind])


def props(region, n, type, label, r=16, solid=None, radius=None):
    for i, (x, y) in enumerate(scatter(region, n, r)):
        PROPS.append(prop("%s_%s_%d" % (region, type, i), type, (x, y), WHITE, label, solid=solid, radius=radius))


for region, jun, sage, cot, boul, hood, agave in [
    ("red_stair", 26, 14, 0, 8, 2, 8),
    ("sundown_landing", 12, 16, 6, 6, 1, 8),
    ("whisper_walls", 22, 14, 2, 8, 3, 6),
    ("dry_run", 8, 16, 10, 10, 2, 8),
    ("the_choir", 10, 12, 2, 8, 2, 6),
    ("hoodoo_flats", 14, 14, 0, 12, 6, 10),
    ("the_hush", 16, 10, 0, 6, 3, 4),
    ("cottonwood_bend", 6, 8, 34, 6, 1, 8),
]:
    trees(region, jun, "juniper")
    trees(region, sage, "sage", 20)
    trees(region, cot, "cottonwood", 28)
    props(region, boul, "hs_boulder", "a red boulder", r=20, solid=True, radius=9)
    props(region, hood, "hs_hoodoo", "a hoodoo", r=22, solid=True, radius=9)
    props(region, agave, "hs_agave", "an agave", r=12)
trees("dry_run", 8, "dryw", 28)
trees("cottonwood_bend", 8, "dryw", 28)
props("dry_run", 4, "hs_log", "a dry log", r=18)
props("sundown_landing", 3, "hs_yucca", "a yucca", r=14)
props("cottonwood_bend", 3, "hs_yucca", "a yucca", r=14)

ALL_PROPS = SPECIAL + PROPS

# ══ LIVING IN THE CANYON (docs/worlds/hollowsong.md) ════════════════════════════════════════════════════════════════
# One idea runs through all of it: in Hollowsong every sound comes back. Everything below is placed AFTER the scatter,
# with its own random stream, so nothing laid out above moves; where a new place needs room, the scattered trees and
# props inside its clearing are dropped instead. The pieces: the Choir's ledges round the Sounding Stone (sit, hum,
# and the walls hum back), seven wind-harps strung across the canyon (the kit's lamps: a touch sets one singing for
# everyone a while; all seven at once and the canyon sings), the cairn field (the kit's shared bed: stack a cairn from
# two things gathered in the canyon), what the canyon kept today (a daily find that answers your call), the Long Echo
# (an unannounced day when everything comes back twice) and the sunset slabs (lie back and the canyon gives you back
# your day). The world's own director is gates-of-elyra/scripts/presentation/mechanics/worlds/hollowsong.gd.
living_rng = random.Random(0x4011B)


def clearing(center, r):
    """Drop the scattered trees and props within r of center (hand-placed ones stay; the asserts below check them)."""
    global TREES, PROPS
    TREES = [t for t in TREES if math.hypot(t[0] - center[0], t[1] - center[1]) >= r]
    PROPS = [p for p in PROPS if math.hypot(p["position"][0] - center[0], p["position"][1] - center[1]) >= r]


def open_ground(x, y, margin=30):
    """Not in a cliff (or the strip it paints to the north), a pond or the slot."""
    for b in CLIFFS:
        rx, ry, rw, rh = b["rect"]
        if _rect_dist(x, y, b["rect"]) < margin or (rx - 10 < x < rx + rw + 10 and ry - 80 < y < ry):
            return False
    if any(math.hypot(x - pd["center"][0], y - pd["center"][1]) < pd["radius"] + margin for pd in PONDS):
        return False
    return _rect_dist(x, y, SLOT_CLEAR) > margin and math.hypot(x - STONE[0], y - STONE[1]) > 160


LIVING_PROPS = []
SEATS = []


def seat(id, at, face, off, pose=None, pose_lift=None):
    n = math.hypot(face[0], face[1]) or 1.0
    st = {"id": id, "at": [round(at[0]), round(at[1])], "face": [round(face[0] / n, 3), round(face[1] / n, 3)],
          "off": [round(off[0]), round(off[1])]}
    if pose is not None:
        st["pose"] = pose
    if pose_lift is not None:
        st["pose_lift"] = pose_lift
    SEATS.append(st)


# ── THE CHOIR'S LEDGES: six flat sandstone ledges in a ring round the Sounding Stone, near the cairn where every wall in
# the Choir answers at once. The stone is a gathering FIRE re-skinned (no flames, no smoke): the last of the day's light
# held in its bowl, warmer the more people sit round it. Sat here you can wave, yawn or hum, and the walls hum back.
CHOIR = (360, -330)                 # the stone's bowl (the glow's middle)
STONE_PROP = (CHOIR[0], CHOIR[1] + 6)   # its sprite's foot: the bowl is 6 px above it (tools/pixelart/hollowsong.py)
assert open_ground(*CHOIR, 90), "the Choir's circle is on rock or water"
clearing(CHOIR, 110)
LIVING_PROPS.append(prop("hs_sounding_stone", "hs_sounding_stone", STONE_PROP, WHITE, "the Sounding Stone",
                         "A broad drum of banded rock, worn into a bowl on top that holds the last of the light. Hum near it and the "
                         "whole Choir hums back. It glows a little warmer for every person sitting round it.",
                         tags=["warm", "together", "stone", "music"], solid=True, radius=14))
for i, ang in enumerate([0, 50, 130, 180, 230, 310]):
    a = math.radians(ang)
    x, y = CHOIR[0] + math.cos(a) * 64, CHOIR[1] + 6 + math.sin(a) * 40
    LIVING_PROPS.append(prop("hs_choir_ledge_%d" % i, "hs_ledge", (x, y), WHITE, "a sandstone ledge"))
    out = (x - CHOIR[0], y - CHOIR[1])
    n = math.hypot(*out)
    seat("hs_choir_ledge_%d" % i, (x, y - 1), (CHOIR[0] - x, CHOIR[1] - y), (x + out[0] / n * 16, y + out[1] / n * 12), pose_lift=3)

# ── THE WIND-HARPS: seven harps strung across the canyon, one note each, low in the west to high in the east (E minor
# pentatonic, in the music's key). The kit's lamps: a touch sets one singing for everyone for a while (Server.Lamps),
# then the wind lets it go. When all seven are singing at once, the canyon sings (the world's director).
HARPS = [(-1290, 600), (-1430, -190), (-700, -480), (260, -110), (700, 720), (1000, -560), (1620, 760)]
for i, (x, y) in enumerate(HARPS):
    assert open_ground(x, y, 34), "harp %d is on rock or water" % i
    assert math.hypot(x - PLAYER_SPAWN[0], y - PLAYER_SPAWN[1]) > 180, "harp %d is on the landing" % i
    clearing((x, y), 36)
    LIVING_PROPS.append(prop("hs_harp_%d" % i, "hs_harp", (x, y), WHITE, "a wind-harp", solid=True, radius=7))

# ── THE CAIRN FIELD: a flat terrace of slickrock just north-east of the landing, nine smoothed places for cairns. The
# kit's shared bed: two things gathered in the canyon make one; it rises a stone at a time over an hour, stands a day
# with your name on its foot-stone, then the wind takes it down and the place is free.
FIELD = (-1290, 176)
FIELD_SPOTS = [[FIELD[0] + dx, FIELD[1] + dy] for dx, dy in
               [(-40, -6), (-20, -6), (0, -6), (20, -6), (40, -6), (-30, 7), (-10, 7), (10, 7), (30, 7)]]
# the terrace's middle row is 12 px above its sprite's foot (FIELD_H 38, FIELD_CY 18, feet at the image's bottom - 8)
assert open_ground(*FIELD, 70)
clearing(FIELD, 86)
LIVING_PROPS.append(prop("hs_cairn_field", "hs_cairn_field", (FIELD[0], FIELD[1] + 12), WHITE, "the cairn field"))
CAIRN_KINDS = {   # key -> (its name, a line about it when finished)
    "feather": ("feather cairn", "A wren's feather stands in its top stone, turning in the wind."),
    "ochre": ("painted cairn", "Every other stone banded with ochre and white, the old way."),
    "balanced": ("balancing cairn", "A big stone on a small one, leaning, and not falling. Nobody quite knows how."),
    "bell": ("bell cairn", "A little copper bell hangs off its top on a twist of juniper, and rings when the wind is right."),
    "sage": ("sage cairn", "A sprig of sage tucked into its crown. It smells of rain that hasn't come yet."),
}

# ── THE SUNSET SLABS: three long slabs of slickrock high on the Red Stair, tilted to the west. Lie back on one and YOUR
# canyon goes to dusk (Deep Night's timing, on your own screen), and the canyon gives you back your day, voice by voice.
SLABS = [(-1440, -900), (-1350, -924), (-1260, -900)]
for i, (x, y) in enumerate(SLABS):
    assert open_ground(x, y, 30), "slab %d" % i
    clearing((x, y), 76)
    LIVING_PROPS.append(prop("hs_sunset_slab_%d" % i, "hs_slab", (x, y), WHITE, "a slab of warm slickrock"))
    seat("hs_sunset_slab_%d" % i, (x + 1, y - 1), (-1, 0), (x, y + 16), pose="lie", pose_lift=2)
SLAB_LOOK = (-1350, -760)   # where the evening view drifts to (the canyon, from up on the stair)

# the old fire ring at the landing is a place to sit too
for i, (dx, dy) in enumerate([(-22, 6), (22, 6)]):
    x, y = -1440 + dx, 470 + dy
    seat("hs_ring_seat_%d" % i, (x, y), (-dx, -6), (x + dx * 0.6, y + 14))

# ── THINGS TO GATHER: flat stones along the dry riverbed, wren feathers under the junipers, sprigs of sage. Each is gone
# for everyone when taken and back in a few minutes (the kit's pickups). Any two stack a cairn; the fishmonger buys them.
PICKUPS = []
GATHER = [("hs_flat_stone", "vein", 12, 300), ("hs_wren_feather", "red_stair", 3, 360), ("hs_wren_feather", "whisper_walls", 3, 360),
          ("hs_wren_feather", "the_hush", 3, 360), ("hs_sage", "sundown_landing", 3, 240), ("hs_sage", "dry_run", 3, 240),
          ("hs_sage", "hoodoo_flats", 3, 240)]
taken_spots = []
for kind, region, n, regrow in GATHER:
    if region == "vein":
        vx, vy, vw, vh = VEIN["rect"]
        rmin, rmax = (vx + 40, vy + 14), (vx + vw - 40, vy + vh - 14)
    else:
        rmin, rmax = next((a, b) for rid, a, b, _ in REGIONS if rid == region)
        rmin, rmax = (rmin[0] + 80, rmin[1] + 80), (rmax[0] - 80, rmax[1] - 80)
    got = 0
    for _ in range(6000):
        if got >= n:
            break
        x = living_rng.uniform(rmin[0], rmax[0])
        y = living_rng.uniform(rmin[1], rmax[1])
        if not open_ground(x, y, 26) or math.hypot(x - PLAYER_SPAWN[0], y - PLAYER_SPAWN[1]) < 120:
            continue
        if any(math.hypot(x - q[0], y - q[1]) < (200 if region == "vein" else 110) for q in taken_spots):
            continue
        if math.hypot(x - FIELD[0], y - FIELD[1]) < 90 or math.hypot(x - CHOIR[0], y - CHOIR[1]) < 110:
            continue
        if any(math.hypot(x - h[0], y - h[1]) < 50 for h in HARPS) or any(math.hypot(x - p["position"][0], y - p["position"][1]) < 30 for p in SPECIAL):
            continue
        if kind == "hs_wren_feather" and not any(t[2] == "juniper" and 14 < math.hypot(x - t[0], y - t[1]) < 60 for t in TREES):
            continue   # under a juniper, where the wrens are
        taken_spots.append((x, y))
        got += 1
        PICKUPS.append({"id": "%s_%d" % (kind, sum(1 for q in PICKUPS if q["kind"] == kind)), "kind": kind,
                        "position": [round(x), round(y)], "regrow_seconds": regrow})
    assert got == n, "no room for %s in %s" % (kind, region)
for q in PICKUPS:
    TREES = [t for t in TREES if math.hypot(t[0] - q["position"][0], t[1] - q["position"][1]) >= 14]
    PROPS = [p for p in PROPS if math.hypot(p["position"][0] - q["position"][0], p["position"][1] - q["position"][1]) >= 20]

# ── WHAT THE CANYON KEPT: every UTC day the canyon keeps one small thing (a song-pebble, worn through by the wind) at
# one of eight places, the same for everyone (DayClock). Call out near it (a wolf's howl, a hum, a harp) and a small
# bright answer comes back from the ground where it lies; walk there and it shows. 3 coins and the pebble, once a day.
KEPT_SPOTS = [(-1640, -620), (-960, -930), (-260, -500), (620, -880), (1700, -700), (1250, 60), (420, 985), (-420, 980)]
KEPT_RULE = {"mode": "shuffle", "per_day": 1, "salt": 23}
for m in KEPT_SPOTS:
    assert open_ground(*m, 30), m
    clearing(m, 26)
# THE LONG ECHO: about one UTC day in five, never announced, everything comes back twice.
LONG_ECHO_RULE = {"every": 5, "salt": 41}

# ── SWIFTS: a few small flocks wheel over the canyon at sunset, where the cliffs are tallest (pure HsCanyon.swift_at
# over the shared clock, so everyone sees the same birds in the same places).
SWIFT_FLOCKS = [{"center": [320, -690], "radius": [180, 60], "count": 7, "period": 23.0},
                {"center": [1200, -420], "radius": [150, 60], "count": 5, "period": 19.0},
                {"center": [-1300, -560], "radius": [160, 60], "count": 6, "period": 27.0}]

ALL_PROPS = SPECIAL + PROPS + LIVING_PROPS

# ── walkability: flood-fill the ground from the spawn and prove it reaches everything that matters ───
CELL = 12
BODY = 15


def _blocked_fn():
    circles = [(t[0], t[1], 7 + BODY) for t in TREES]
    for lm in LANDMARKS:
        circles.append((lm["position"][0], lm["position"][1], 16 + BODY))
    for p in ALL_PROPS:
        if p.get("solid"):
            circles.append((p["position"][0], p["position"][1], p.get("collision_radius", 8) + BODY))
    for pd in PONDS:
        circles.append((pd["center"][0], pd["center"][1], pd["radius"] + 6))
    rects = []
    for b in CLIFFS:
        rects.extend(b.get("solid_rects") or [b["rect"]])

    def blocked(x, y):
        if not (BOUNDS_MIN[0] + 60 < x < BOUNDS_MAX[0] - 60 and BOUNDS_MIN[1] + 60 < y < BOUNDS_MAX[1] - 60):
            return True
        for cx, cy, r in circles:
            if abs(x - cx) < r and abs(y - cy) < r and math.hypot(x - cx, y - cy) < r:
                return True
        return any(_rect_dist(x, y, rc) < 8 + 4 for rc in rects)
    return blocked


def reachable_from_spawn():
    blocked = _blocked_fn()
    sx, sy = PLAYER_SPAWN
    seen = {(round(sx / CELL), round(sy / CELL))}
    stack = list(seen)
    while stack:
        i, j = stack.pop()
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (i + di, j + dj)
            if n in seen:
                continue
            if blocked(n[0] * CELL, n[1] * CELL):
                continue
            seen.add(n)
            stack.append(n)
    return seen


def can_reach(seen, x, y, slack=1):
    i, j = round(x / CELL), round(y / CELL)
    return any((i + a, j + b) in seen for a in range(-slack, slack + 1) for b in range(-slack, slack + 1))


# ── the world's own ART OVERRIDE (deep-merged over data/art.json by ArtStyle.load_style) ─────────────
S = "res://assets/sprites/"


def ramp(*rows):
    return [list(r) for r in rows]


def tree_variants(names):
    return [{"trunk": S + "hs_%s_trunk.png" % n, "canopy": S + "hs_%s_canopy.png" % n} for n in names]


JUNIPERS = ["juniper_a", "juniper_b", "juniper_c", "juniper_d"]
SAGES = ["sage_a", "sage_b"]
COTTONS = ["cotton_a", "cotton_b", "cotton_c"]
DRYWS = ["dryw_a", "dryw_b"]
ART = {
    # sun-baked ground under a long gold evening
    "palette": {
        "ground_top": [0.80, 0.64, 0.46], "ground_bottom": [0.70, 0.54, 0.38],
        "foliage_dark": [0.18, 0.28, 0.22], "foliage_mid": [0.36, 0.46, 0.34], "foliage_light": [0.66, 0.74, 0.52],
        "bark": [0.40, 0.26, 0.20], "water": [0.34, 0.46, 0.54], "rim": [1.0, 0.82, 0.58],
        "shadow": [0.22, 0.08, 0.10], "grass": [0.78, 0.62, 0.42], "water_rim": [1.0, 0.86, 0.62, 0.7],
    },
    "light": {"shadow_alpha": 0.26, "rim_strength": 0.22},
    "entities": {
        "portal": {"frame_tint": [0.96, 0.78, 0.62]},
        "ground": {
            "render": "pixel", "terrain": S + "hs_terrain.png", "tile": 128,
            "details": S + "hs_details.png", "details_index": "res://data/hs_details.json",
            "shade": 0.22,
            "ramps": {
                "grass": ramp((0.58, 0.44, 0.30), (0.66, 0.52, 0.35), (0.73, 0.59, 0.40), (0.84, 0.71, 0.50)),
                "lush": ramp((0.46, 0.42, 0.28), (0.53, 0.50, 0.32), (0.60, 0.57, 0.36), (0.72, 0.70, 0.46)),
                "meadow": ramp((0.70, 0.58, 0.38), (0.78, 0.67, 0.44), (0.85, 0.75, 0.50), (0.94, 0.86, 0.62)),
                "dirt": ramp((0.50, 0.25, 0.18), (0.60, 0.32, 0.22), (0.69, 0.38, 0.26), (0.82, 0.52, 0.36)),
                "sand": ramp((0.80, 0.64, 0.50), (0.88, 0.73, 0.57), (0.94, 0.82, 0.65), (0.99, 0.92, 0.78)),
                "path": ramp((0.62, 0.42, 0.30), (0.70, 0.50, 0.36), (0.78, 0.58, 0.42), (0.88, 0.70, 0.52)),
                "worn": ramp((0.64, 0.50, 0.34), (0.72, 0.58, 0.40), (0.80, 0.66, 0.46), (0.90, 0.78, 0.56)),
            },
            "accents": [[1.0, 0.84, 0.58], [0.96, 0.56, 0.42]],
            "patches": {"lush": {"scale": 0.004, "threshold": 0.60}, "meadow": {"scale": 0.0045, "threshold": 0.50},
                        "dirt": {"scale": 0.0055, "threshold": 0.70}},
            "clump": {"scale": 0.008, "dark": 0.34, "light": 0.66},
            "scatter": {
                "density": 0.8,
                "open": [
                    {"names": ["strawtuft_a", "strawtuft_b"], "weight": 24, "count": [1, 4], "sway": 0.25},
                    {"names": ["sagebrush"], "weight": 10, "count": [1, 2], "sway": 0.1},
                    {"names": ["pebbles"], "weight": 10, "count": [1, 3]},
                    {"names": ["redstone", "palestone"], "weight": 6},
                    {"names": ["ripple"], "weight": 8},
                    {"names": ["yucca_spike", "pricklypear"], "weight": 4},
                    {"names": ["bone"], "weight": 1},
                    {"names": ["desertbloom"], "weight": 3},
                    {"names": ["twig"], "weight": 3},
                ],
                "under_trees": {"names": ["twig", "goldleaf"], "ring": ["strawtuft_a"]},
                "path_edge": [],
                "reeds": [],
                "lilies": [],
            },
        },
        "understory": {"render": "sprite", "prefix": S + "hs_understory_", "types": ["bush_a", "bush_b", "stump"], "density": 0.5},
        "ambient_life": {"butterflies": {"count": 0}, "fireflies": {"count": 0},
                         "clouds": {"count": 3, "alpha": 0.07, "speed": 7},
                         "leaves": {"rate": 0.4, "colors": [[0.90, 0.68, 0.22], [0.82, 0.50, 0.18], [0.96, 0.82, 0.40]]}},
        "tree": {"render": "sprite", "sway": 0.4, "variants": tree_variants(JUNIPERS * 2 + SAGES)},
        "juniper": {"render": "sprite", "sway": 0.25, "variants": tree_variants(JUNIPERS)},
        "sage": {"render": "sprite", "sway": 0.35, "variants": tree_variants(SAGES)},
        "cottonwood": {"render": "sprite", "sway": 0.5, "variants": tree_variants(COTTONS)},
        "dryw": {"render": "sprite", "sway": 0.5, "variants": tree_variants(DRYWS)},
        "great_tree": {"render": "sprite", "sway": 0.2, "variants": tree_variants(["great_cotton", "great_dryw"])},
        "water": {"render": "sprite", "tile": S + "hs_pool.png", "world_tile": 64},
        "pool": {"render": "sprite", "tile": S + "hs_pool.png", "world_tile": 64},
        "river": {"render": "sprite", "tile": S + "hs_pool.png", "world_tile": 64},
        # a cliff is a CliffView: rock grain tinted in strata bands, a sandy top
        "building": {"render": "sprite", "wall": S + "hs_rock.png", "roof": S + "hs_top.png", "slope": S + "hs_top.png"},
        "props": {"extra_types": ["hs_boulder", "hs_cairn", "hs_hoodoo", "hs_log", "hs_agave", "hs_yucca", "hs_ring", "hs_board",
                                  "hs_sounding_stone", "hs_ledge", "hs_harp", "hs_cairn_field", "hs_slab"]},
        "prop_lights": {
            "hs_ring": {"radius": 34, "y": -5, "alpha": 0.34},
            "hs_sounding_stone": {"radius": 30, "y": -14, "alpha": 0.22},
            # a wind-harp rests with a faint gleam on its strings, and glows gold while it sings (the kit's lamps)
            "hs_harp": {"radius": 14, "y": -16, "alpha": 0.12,
                        "warm": {"radius": 54, "alpha": 0.46, "color": [1.0, 0.82, 0.50], "flicker": 0.03,
                                 "core": [0, -18], "core_radius": 6}},
        },
    },
    # held at a long gold sunset
    "daycycle": {"enabled": True, "period_sec": 600, "loop": True, "hold": 0.7, "stops": [
        {"t": 0.0, "tint": [1.0, 0.95, 0.86], "vignette": [0.30, 0.12, 0.12], "vstrength": 0.26},
        {"t": 1.0, "tint": [1.0, 0.78, 0.60], "vignette": [0.30, 0.10, 0.16], "vstrength": 0.38}]},
}

ATMOSPHERE = {
    "day_tint": [1.0, 0.88, 0.72],
    "vignette": {"strength": 0.30, "color": [0.30, 0.12, 0.12]},
    "wind": {"strength": 0.6, "speed": 0.6},
    "pollen": {"amount": 18, "color": [1.0, 0.84, 0.56]},
    "region_tint_alpha": 0.06,
    "grass": {"max": 0},
}

# ══ LIVING IN THE CANYON: the spec blocks (docs/world-kit.md; docs/worlds/hollowsong.md) ═══════════════════════════
AUDIO = "res://assets/audio/"
# The canyon's own small things (item ids 1160-1179). Gathered ones sell for a coin; the kept pebble for two.
ITEMS = [
    {"id": 1160, "key": "hs_flat_stone", "name": "Flat Stone", "category": "material", "color": [0.78, 0.42, 0.30], "sell": 1,
     "pickup": "a flat red stone"},
    {"id": 1161, "key": "hs_wren_feather", "name": "Wren Feather", "category": "material", "color": [0.62, 0.48, 0.36], "sell": 1,
     "pickup": "a canyon wren's feather"},
    {"id": 1162, "key": "hs_sage", "name": "Sprig of Sage", "category": "material", "color": [0.62, 0.74, 0.64], "sell": 1,
     "pickup": "a sprig of sage"},
    {"id": 1163, "key": "hs_song_pebble", "name": "Song-pebble", "category": "trinket", "color": [0.94, 0.84, 0.68], "sell": 2},
]
SEED_ITEMS = ["hs_flat_stone", "hs_wren_feather", "hs_sage"]

SIT_LINES = [
    "You sit down. The rock is still warm from the day.",
    "You sit a while and listen. The canyon is listening back.",
    "A good place to sit. Somewhere a wren is singing, and somewhere else it sings again.",
]

HANGOUT = {
    # THE SOUNDING STONE: a gathering fire with no fire. The light held in its bowl warms (a golden glow and a few motes
    # of dust rising in it) the more people sit on the ledges round it (FireCircle, nothing sent).
    "fire": {
        "id": "hs_sounding_stone", "center": [CHOIR[0], CHOIR[1] - 2], "seat_prefix": "hs_choir_ledge_",
        "embers": 0.22, "per_sitter": 0.26, "rise_seconds": 6.0, "fall_seconds": 50.0, "node_name": "HsSoundingStone",
        "look": {
            "colors": {"core": [1.0, 0.96, 0.84], "mid": [1.0, 0.84, 0.52], "outer": [0.96, 0.66, 0.40],
                       "tip": [0.90, 0.56, 0.42], "glow": [1.0, 0.80, 0.50]},
            "flames": False, "sparks": True, "smoke": False, "scale": 0.6, "glow_scale": 2.0,
        },
        "lines": {"sit": "You sit on a ledge in the Choir. Every wall here is listening, and the stone in the middle holds the last of the light."},
    },
    "gestures": ["wave", "yawn", "hum"],
    # the hum gesture's soft note, E minor pentatonic like the music (gates-of-elyra/tools/gen_hollowsong_sounds.py)
    "hum": {"sounds": [AUDIO + "hs_hum_%d.ogg" % i for i in range(3)], "volume_db": -15},
    # THE WIND-HARPS: the kit's lamps. A touch sets one singing, for everyone, for 8 minutes.
    "lamps": {
        "type": "hs_harp", "reach": 44, "notice": 170, "warm_seconds": 480, "label": "a wind-harp", "verb": "Pluck", "icon": "hs_wren_feather",
        "lines": {
            "first": "You pluck the harp and the wind takes the note and keeps it. It will sing a while now, for anyone in the canyon.",
            "lit": ["The harp takes up its note.", "The wind leans on the strings, and the note keeps going.",
                    "It sings, and the nearest wall sings it back.", "One more voice in the canyon."],
            "warm": "It's singing already. Your touch gives it a little longer.",
            "far": "Walk up to the harp to pluck it.",
        },
    },
    # THE CAIRN FIELD: the kit's shared bed. Two things gathered in the canyon stack a cairn.
    "garden": {
        "id": "hs_cairn_field", "center": list(FIELD), "spots": FIELD_SPOTS, "herbs": 2, "reach": 30, "notice": 160,
        "seed_items": SEED_ITEMS, "label": "the cairn field", "verb": "Stack", "icon": "hs_flat_stone",
        "kinds": list(CAIRN_KINDS), "atlas": S + "hs_cairns.png", "frame": [16, 24], "foot": [8, 21],
        "names": {k: v[0] for k, v in CAIRN_KINDS.items()},
        "lore": {k: v[1] for k, v in CAIRN_KINDS.items()},
        "glows": {k: [1.0, 0.86, 0.6] for k in CAIRN_KINDS},
        "lines": {
            "empty": "A smoothed place in the cairn field. Two things from the canyon (flat stones, wren feathers, sage) start a cairn here, and the echoes stack the rest.",
            "need": "Two things from the canyon start a cairn: flat stones from the riverbed, wren feathers from under the junipers, sprigs of sage. Bring a couple back.",
            "planted": "You set the first stone and scratch your name on it. Every echo that passes will add another.",
            "first_planted": "You set the first stone and scratch your name on it. Travellers say every echo that passes adds a stone; come back in about an hour and see.",
            "today": "You've started a cairn today. Start another tomorrow.",
            "taken": "Somebody has just started one there. Try another place.",
            "away": "Walk up to the cairn field to stack a cairn.",
            "sprout": "One stone, with a name scratched on it: %s. It will stand finished in about %s.",
            "bud": "Three stones high now, and leaning into the wind. The foot-stone says %s. Finished in about %s.",
            "open": "A %s. The foot-stone says %s.",
            "press": "",
            "wilted": "A %s the wind has taken down. Its foot-stone still says %s. Soon the place will be free for another.",
            "friend_planted": "%s sets a stone in the cairn field.",
            "opened": "A cairn in the field has its last stone now.",
        },
    },
    # WHAT THE CANYON KEPT: the kit's daily find (Server.DailyFinds checks the day's rule, that you're standing at it,
    # and pays once a UTC day). It shows when you come near; the world's director makes it answer your call.
    "daily_finds": [
        {"key": "hs_kept", "spots": [list(m) for m in KEPT_SPOTS], "rule": KEPT_RULE, "reach": 60,
         "coins": 3, "item": "hs_song_pebble", "count": 1, "per": "day",
         "label": "a song-pebble", "item_name": "a song-pebble",
         "lore": "A pale pebble with a hole worn through it by the wind. Hold it up and it whistles, very faintly. The canyon keeps one somewhere every day.",
         "look": {"sprite": S + "hs_kept_pebble.png", "foot": [6, 9]}, "show": "near", "show_within": 150,
         "notice": 200, "verb": "Take",
         "lines": {"found": "Something small glints in the dust here.",
                   "given": "You pick up the song-pebble. The wind finds the hole in it and it whistles. %d coins{item}.",
                   "already": "You've had what the canyon kept today. It will keep something else tomorrow.",
                   "not_today": "Only a pebble. Today's is somewhere else.",
                   "away": "Walk up to it to pick it up."}},
    ],
    # THE SUNSET SLABS: Deep Night's timing on the Red Stair's slabs (the only places you lie down here). No
    # moon-flowers: the world's director gives you back your day.
    "deep_night": {
        "lie_seconds": 4.0, "fade_in": 7.0, "linger": 40.0, "fade_out": 18.0,
        "tint": [0.84, 0.70, 0.90], "vignette": [0.22, 0.06, 0.18], "vstrength": 0.62,
        "lamp_radius": 0.4, "lamp_alpha": 0.18, "fireflies": 0.0,
        "lines": {
            "night": "You lie back on the warm rock. The sky over the canyon goes violet, and the first star comes out.",
            "night_again": "The canyon goes to dusk again.",
            "dawn": "The evening lifts, and the canyon is gold again.",
        },
    },
}

# The world's own director's block (gates-of-elyra/scripts/presentation/mechanics/worlds/hollowsong.gd).
HS = {
    # everything that sounds near you comes back off the walls: hums, harps (the howl's own EchoField, shorter reach)
    "echo": {"near": 900.0, "path": 1100.0, "bond": 0.5},
    # the harps' notes, west to east, and what happens when all seven sing at once
    "harps": {"type": "hs_harp", "sounds": [AUDIO + "hs_harp_%d.ogg" % i for i in range(7)], "volume_db": -12.0,
              "max_distance": 1100.0,
              "lines": {"sing": "Every harp in the canyon is singing at once. The walls take it up, and for a moment the whole canyon is one long chord.",
                        "companion": "Your companion lifts its head and sings along."}},
    # the Long Echo: about one day in five, never announced, everything comes back twice
    "long_echo": {"rule": LONG_ECHO_RULE, "delay": 1.6, "lines": {"first": "The canyon is slow today. Everything comes back twice."}},
    # what the canyon kept answers a call made near it, from the ground where it lies
    "kept": {"find": "hs_kept", "hear": 750.0, "speed": 600.0,
             "lines": {"answer": "Something small answers from the ground, away to the %s."}},
    # lying on the sunset slabs, the canyon gives you back the voices it heard while you were here
    "recall": {"at_level": 0.85, "first_after": 3.0, "every": [6.0, 10.0], "keep": 12,
               "old_voices": [[-900, -620], [-300, -880], [520, -760], [-1600, -240], [-700, -300]],
               "lines": {"first": "The canyon starts giving back your day, quietly, one voice at a time.",
                         "old": "Older voices now, from before you came. The canyon keeps everyone's."}},
    "swifts": SWIFT_FLOCKS,
}

REVEAL = {
    "type": "echo",
    # the canyon's echoing WALLS: the edges of every colliding cliff footprint, [x1, y1, x2, y2]
    "walls": WALLS,
    "cave": {"origin": list(CAVE_ORIGIN), "mouth": list(CAVE_MOUTH)},
    # the howl (EchoField / EchoGuide). speed: px/s the sound travels. Reach is the longest there-and-back path
    # still heard; a bonded companion's voice carries further, answers the cave from further off, shows its
    # wrong answer more clearly and points it out with less error, and howls again sooner.
    "speed": 600.0, "path_low": 1500.0, "path_high": 2300.0, "min_strength": 0.10, "falloff": 1.1,
    "max_candidates": 28, "min_gap": 8.0, "hollow": 0.35,
    "wrong_range_low": 1250.0, "wrong_range_high": 1900.0,
    "wrong_noise_low": 0.36, "wrong_noise_high": 0.09, "wrong_noise_floor": 0.2,
    "wrong_strength_low": 0.72, "wrong_strength_high": 1.0,
    "cooldown_low": 4.0, "cooldown_high": 2.4,
    # walking up to the cave opens it, in any form; the companion notices it as you come near (by bond)
    "reveal_radius": 210.0,
    "notice_range_low": 300.0, "notice_range_high": 640.0, "notice_cooldown_low": 16.0, "notice_cooldown_high": 6.0, "notice_hold": 2.5,
    # the ripples: how long the wrong answer's bearing line lingers, and how long friends' ripples show
    "streak_life": 16.0, "streak_length": 900.0,
    "lines": {
        "arrive": "Warm stone, long shadows, and a wind that remembers. This canyon gives back everything you say to it. A wolf's voice carries furthest.",
        "not_wolf": "Your companion tries, but only a thin little sound comes out. A wolf's voice would carry down this canyon.",
        "first_echo": "The canyon takes the call and gives it back, wall by wall. Watch the ripples come home.",
        "silence": "Nothing comes back. There is too much open air here. Try nearer the cliffs.",
        "wrong": "One of those came back violet, and late, from where there is no wall at all. Stand somewhere else and call again: where the two lines cross is where it lives.",
        "notice": "Your companion has stopped, staring at a shadow in the cliff.",
        "reveal": "The cliff has a crack in it, wider than you thought. A cool breath comes out, and something in there is answering your footsteps.",
        "cooldown": "The canyon is still giving the last one back.",
    },
    "reveal_line": "The cliff has a crack in it, wider than you thought. A cool breath comes out, and something in there is answering your footsteps.",
}

SECRET = {
    "id": "answering_stone",
    "position": [STONE[0], STONE[1]],
    "radius": 130.0,
    "prop": {"type": "echo_stone", "color": [0.66, 0.56, 1.0], "label": "a smooth stone bowl", "tags": ["old", "hollow", "stone", "quiet"]},
    "lore": "A bowl of smooth red stone, cool as a spring. When you lean close it says your own breath back to you a beat late, as though it were learning how. Your companion's ears go up.",
    "reveal": REVEAL,
    "found_line": "It had been answering you all along, a little late and from the wrong side of the rock. The canyon was never empty; it was only listening.",
    "home_line": "Something has changed at home.",
    "qualities": ["old", "glowing", "wild"],
    "keepsake": {
        "id": "answering_stone_kept", "type": "kept_echo_stone", "color": [0.66, 0.56, 1.0], "label": "a stone bowl that answers",
        "line": "A small red bowl. Speak into it and it answers a beat late, in a voice a little like yours. Your companion puts its head on one side.",
        "temperament": {"curiosity": 0.7, "energy": 0.5, "clinginess": 0.7},
    },
}

HEADER = ("HOLLOWSONG - an echo canyon. A walk-and-call world (no goal, no puzzle): banded red cliffs, wind-carved arches and a "
          "dry riverbed at sunset, where every sound comes back and the echoes show as soft ripples (HowlDirector / EchoRipples). "
          "Eight regions: Sundown Landing (where you arrive), Red Stair, Dry Run, Whisper Walls, the Choir, Hoodoo Flats, the Hush "
          "and Cottonwood Bend. It RE-SKINS ITSELF through its 'art' block (deep-merged over data/art.json): its own sun-baked "
          "ground + litter atlas, junipers/sage/cottonwoods, cliffs (buildings with view 'cliff': CliffView) and arches (a cliff "
          "with an 'arch' opening and 'solid_rects' for its legs). Its secret is a hidden cave that answers wrong: see the "
          "'secret' block (reveal type 'echo'). Generated by tools/gen_hollowsong_world.py (art: gates-of-elyra/tools/gen_hollowsong.py) "
          "- edit that and re-run, don't hand-tune positions.")

SECRET_COMMENT = ("This world's one SECRET (docs/home-world-and-secrets-design.md, 'Hollowsong'). reveal.type 'echo': in wolf form "
                  "the companion howls on command; EchoField bounces the howl off the authored 'walls' and draws the returning "
                  "ripples. One answer comes late and violet from reveal.cave.origin, where there is no wall. Walking within "
                  "reveal_radius of cave.mouth opens the crack in the cliff and shows the answering stone. The server honours a "
                  "claim only here, within 'radius' of 'position'.")


def line(obj):
    return "\t\t" + json.dumps(obj, separators=(", ", ": "), ensure_ascii=False)


def block(items):
    return ",\n".join(line(x) for x in items)


region_objs = [{"id": r[0], "min": list(r[1]), "max": list(r[2]), "tint": [round(c, 2) for c in r[3]]} for r in REGIONS]
out = ["{"]
out.append('\t"_comment": %s,' % json.dumps(HEADER))
out.append('\t"world_id": "hollowsong",')
out.append('\t"intro": %s,' % json.dumps(REVEAL["lines"]["arrive"]))
out.append('\t"regions": [\n%s\n\t],' % block(region_objs))
out.append('\t"bounds": { "min": %s, "max": %s },' % (json.dumps(list(BOUNDS_MIN)), json.dumps(list(BOUNDS_MAX))))
out.append('\t"music": { "track": "res://assets/music/hollowsong.ogg", "volume_db": -22 },')  # tools/music/scores/hollowsong.score
out.append('\t"border": { "ring": true, "spacing": 120, "inset": 24, "jitter": 34, "rows": 2, "row_gap": 60 },')
out.append('\t"collision": { "tree_radius": 7, "great_tree_radius": 16, "pond_blocks": true, "body_radius": 6, "margin": 2 },')
out.append('\t"ground_color": [0.76, 0.60, 0.42],')
out.append('\t"art": %s,' % json.dumps(ART, indent="\t").replace("\n", "\n\t"))
out.append('\t"atmosphere": %s,' % json.dumps(ATMOSPHERE, separators=(", ", ": ")))
out.append('\t"player_spawn": %s,' % json.dumps(PLAYER_SPAWN))
out.append('\t"companion_spawn": %s,' % json.dumps(COMPANION_SPAWN))
out.append('\t"vein": %s,' % json.dumps(VEIN))
out.append('\t"ponds": [\n%s\n\t],' % block(PONDS))
out.append('\t"paths": [],')
out.append('\t"buildings": [\n%s\n\t],' % block(CLIFFS))
out.append('\t"landmarks": [\n%s\n\t],' % block(LANDMARKS))
out.append('\t"trees": [\n%s\n\t],' % block(TREES))
out.append('\t"props": [\n%s\n\t],' % block(ALL_PROPS))
# LIVING IN THE CANYON (docs/worlds/hollowsong.md): the world kit's blocks, and the world director's own.
out.append('\t"items": [\n%s\n\t],' % block(ITEMS))
out.append('\t"pickups": [\n%s\n\t],' % block(PICKUPS))
out.append('\t"seats": [\n%s\n\t],' % block(SEATS))
out.append('\t"sit_lines": %s,' % json.dumps(SIT_LINES))
out.append('\t"hangout": %s,' % json.dumps(HANGOUT, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
out.append('\t"hs": %s,' % json.dumps(HS, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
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
seen = reachable_from_spawn()
TARGETS = [("the answering stone", STONE), ("the slot's mouth", (CAVE_X, SLOT_MOUTH_Y + 30)), ("the cave mouth's approach", (CAVE_X, CAVE_FEET + 120)),
           ("the great arch's far side", (0, -150)), ("the wren arch's far side", (-700, -640)), ("the needle's eye far side", (700, 560)),
           ("red stair", (-1400, -250)), ("whisper walls", (-600, -500)), ("the choir", (300, -200)), ("hoodoo flats", (300, 700)),
           ("the hush", (1250, -450)), ("cottonwood bend", (1450, 700)), ("the landing", tuple(PLAYER_SPAWN))]
for label, (x, y) in TARGETS:
    assert can_reach(seen, x, y, slack=6), "%s is not reachable from the spawn" % label
for p in d["props"]:
    if p.get("interactive"):
        assert can_reach(seen, p["position"][0], p["position"][1], slack=8), "unreachable lore prop " + p["id"]
# the cave's mouth must stay out of the reveal radius of the slot's mouth: you walk IN to open it
assert math.hypot(CAVE_MOUTH[0] - CAVE_X, CAVE_MOUTH[1] - (SLOT_MOUTH_Y + 30)) > REVEAL["reveal_radius"] + 20
# the living pieces stand clear of each other and the trees, and you can walk to every one
for sp in d["hangout"]["garden"]["spots"]:
    for t in d["trees"]:
        assert math.hypot(t[0] - sp[0], t[1] - sp[1]) > 30, "a tree in the cairn field"
for st in d["seats"]:
    assert open_ground(st["at"][0], st["at"][1], 10), st["id"]
    for t in d["trees"]:
        assert math.hypot(t[0] - st["at"][0], t[1] - st["at"][1]) > 18, "a tree on seat %s" % st["id"]
    assert can_reach(seen, st["off"][0], st["off"][1], slack=3), "can't step off seat %s" % st["id"]
for q in d["pickups"]:
    assert q["kind"] in {i["key"] for i in d["items"]}, q["id"]
    assert can_reach(seen, *q["position"], slack=3), "unreachable pickup %s" % q["id"]
for f in d["hangout"]["daily_finds"]:
    for sp in f["spots"]:
        assert can_reach(seen, *sp, slack=3), "unreachable find %s" % sp
        for t in d["trees"]:
            assert math.hypot(t[0] - sp[0], t[1] - sp[1]) > 20, "a tree on a %s" % f["key"]
for h in HARPS:
    assert can_reach(seen, h[0], h[1] + 24, slack=3), "unreachable harp %s" % (h,)
for sp in FIELD_SPOTS + [list(CHOIR)]:
    assert can_reach(seen, sp[0], sp[1] + 20, slack=4), "unreachable %s" % sp
for i in d["items"]:
    assert 1160 <= i["id"] <= 1179 and i["key"].startswith("hs_"), i
print("living: harps", len(HARPS), "| pickups", len(d["pickups"]), "| seats", len(d["seats"]))
kinds = {}
for t in d["trees"]:
    kinds[t[2]] = kinds.get(t[2], 0) + 1
print("props:", len(d["props"]), "| trees:", kinds, "| cliffs:", len(CLIFFS), "| walls:", len(WALLS), "| walkable cells:", len(seen))
for path in ["server/priv/world_seeds/hollowsong.json", "gates-of-elyra/tests/world_fixtures/hollowsong.json"]:
    open(path, "w").write(text)
print("wrote both files")
