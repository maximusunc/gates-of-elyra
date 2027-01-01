#!/usr/bin/env python3
"""Generate LOFTREACH, the sky-island world, as a world spec.

Grassy islets float in open sky (3400 x 2600), joined by rope bridges, with windmills, kites and a sea of cloud
drifting below. Breezy, bright and high; no goal, no puzzle, only a secret for a companion with wings.

Its one SECRET (docs/home-world-and-secrets-design.md, "Loftreach"): a nest on an islet you cannot reach on
foot. Shift your companion into a bird and send it up (the radial's "Go up"); the camera rises with it, and from
high above the high clouds make a picture, a great arrow, and the islands all lean the same way: toward the nest.
Once the bird has looked at the nest and the head of the way there, a rope bridge appears (fades in) and can be
walked. Reveal type "skyview" (SkyView / SkyDirector). All the numbers live in this file's data, not in code.

Hand-authored: island centres and sizes, the bridges, the picture, every lore line, the art override.
Procedural (seeded): the island outlines (egg shapes leaning toward the nest), the scatter of trees and props.
The island polygons ARE the world: the walkable ground, the collision fence (SkyRealm.solids) and the drawn
turf. A hidden bridge has no gap in the fence until revealed.

It's an oil painting (gates-of-elyra/tools/oilpaint/, which paints the islands below: bake them again after moving anything). Writes the server seed and the client test fixture.
Run from the repo root:  python3 tools/gen_loftreach_world.py
"""
import json
import math
import os
import random

random.seed(0x10F7)
OIL = json.load(open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "gates-of-elyra", "data", "lr_oil.json")))


def look(n):
    """A find, as one of the painted pictures."""
    return {"sprite": "res://assets/sprites/oil/%s@3x.png" % n, "foot": [round(v / 3, 1) for v in OIL["feet"][n]]}


BOUNDS_MIN = (-1700, -1300)
BOUNDS_MAX = (1700, 1300)
PLAYER_SPAWN = [-1290, 800]
COMPANION_SPAWN = [-1250, 830]
PORTALS = [
    {"id": "loftreach_way_home", "type": "portal", "position": [-1450, 780], "color": [0.80, 0.92, 1.0], "label": "the way back to the Vale",
     "target_world": "11111111-1111-1111-1111-111111111111", "target_portal": "vale_gateway"},
]

NEST_ISLE = "rookery"
NEST_C = (1400, -700)

# id, name, centre, radius, tint
ISLANDS = [
    ("landing",   "Anchor Landing",    (-1300, 760),  230, (0.86, 0.96, 0.92)),
    ("millstone", "Millstone Lea",     (-560, 560),   320, (0.98, 0.96, 0.84)),
    ("kite",      "Kite Green",        (240, 780),    280, (0.90, 0.96, 1.00)),
    ("orchard",   "Cloud Orchard",     (-1250, 80),   280, (1.00, 0.90, 0.94)),
    ("vane",      "Vane Hill",         (-250, -260),  300, (0.92, 0.98, 0.92)),
    ("pennant",   "Pennant Crag",      (560, -380),   300, (1.00, 0.94, 0.86)),
    ("pasture",   "Lantern Pasture",   (980, 360),    270, (1.00, 0.97, 0.86)),
    ("perch",     "High Perch",        (-480, -960),  260, (0.90, 0.94, 1.00)),
    (NEST_ISLE,   "The Rookery",       NEST_C,        170, (1.00, 0.98, 0.90)),
]
BRIDGES = [
    ("landing", "millstone"), ("millstone", "kite"), ("landing", "orchard"), ("orchard", "millstone"),
    ("millstone", "vane"), ("vane", "pennant"), ("kite", "pasture"), ("pasture", "pennant"), ("vane", "perch"),
]
HIDDEN_BRIDGE = ("pennant", NEST_ISLE)
BRIDGE_W = 80.0
ICENTER = {i[0]: i[2] for i in ISLANDS}
IRADIUS = {i[0]: i[3] for i in ISLANDS}

# every island leans toward the nest: egg shapes whose blunt point faces the way the hidden bridge goes
_pc = ICENTER["pennant"]
LEAN = math.atan2(NEST_C[1] - _pc[1], NEST_C[0] - _pc[0])


def island_poly(cid, c, r, n=34):
    s = (c[0] * 0.013 + c[1] * 0.021) % math.tau
    pts = []
    for i in range(n):
        a = math.tau * i / n
        k = r * (1.0 + 0.20 * math.cos(a - LEAN)) * (1.0 + 0.06 * math.sin(3 * a + s) + 0.045 * math.sin(5 * a - s * 1.7))
        pts.append((c[0] + math.cos(a) * k, c[1] + math.sin(a) * k))
    return pts


POLYS = {i[0]: island_poly(i[0], i[2], i[3]) for i in ISLANDS}


def in_poly(p, poly):
    x, y = p
    inside = False
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if (a[1] > y) != (b[1] > y) and x < a[0] + (y - a[1]) / (b[1] - a[1]) * (b[0] - a[0]):
            inside = not inside
    return inside


def seg_dist(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / max(1e-9, dx * dx + dy * dy)))
    return math.hypot(p[0] - (a[0] + dx * t), p[1] - (a[1] + dy * t))


def edge_dist(p, cid):
    poly = POLYS[cid]
    return min(seg_dist(p, poly[i], poly[(i + 1) % len(poly)]) for i in range(len(poly)))


def ray_exit(c, toward, cid):
    """Where the ray from centre `c` toward `toward` leaves island `cid`'s outline."""
    dx, dy = toward[0] - c[0], toward[1] - c[1]
    d = math.hypot(dx, dy)
    ux, uy = dx / d, dy / d
    lo, hi = 0.0, IRADIUS[cid] * 1.6
    for _ in range(40):
        mid = (lo + hi) / 2
        if in_poly((c[0] + ux * mid, c[1] + uy * mid), POLYS[cid]):
            lo = mid
        else:
            hi = mid
    return (round(c[0] + ux * lo, 1), round(c[1] + uy * lo, 1))


def bridge(a, b, hidden=False):
    ma = ray_exit(ICENTER[a], ICENTER[b], a)
    mb = ray_exit(ICENTER[b], ICENTER[a], b)
    out = {"id": "%s_%s" % (a, b), "from": a, "to": b, "a": list(ma), "b": list(mb), "width": BRIDGE_W}
    if hidden:
        out["hidden"] = True
    return out


BRIDGE_OBJS = [bridge(a, b) for a, b in BRIDGES]
HID = bridge(*HIDDEN_BRIDGE, hidden=True)
HID["id"] = "sky_bridge"
BRIDGE_OBJS.append(HID)

# ── validate the sky: the islands stand apart, and no bridge crosses a third island ───────────────────
ids = [i[0] for i in ISLANDS]
for i, a in enumerate(ids):
    for b in ids[i + 1:]:
        # closest approach of the two outlines
        best = min(math.hypot(p[0] - q[0], p[1] - q[1]) for p in POLYS[a] for q in POLYS[b])
        assert best > 110, "islands %s and %s are too close (%.0f)" % (a, b, best)
for br in BRIDGE_OBJS:
    a, b = br["a"], br["b"]
    ln = math.hypot(b[0] - a[0], b[1] - a[1])
    assert 120 < ln < 620, "bridge %s is %.0f long" % (br["id"], ln)
    ux, uy = (b[0] - a[0]) / ln, (b[1] - a[1]) / ln
    nx, ny = -uy, ux
    for k in range(1, 40):
        t = k / 40.0
        if t * ln < 60 or (1 - t) * ln < 60:
            continue   # the strip's corners may dip into an island at a slanted mouth
        for off in (-BRIDGE_W / 2, 0, BRIDGE_W / 2):
            p = (a[0] + (b[0] - a[0]) * t + nx * off, a[1] + (b[1] - a[1]) * t + ny * off)
            for cid in ids:
                assert not in_poly(p, POLYS[cid]), "bridge %s runs over island %s" % (br["id"], cid)
print("bridges:", [(b["id"], round(math.hypot(b["b"][0] - b["a"][0], b["b"][1] - b["a"][1]))) for b in BRIDGE_OBJS])

HEAD = tuple(HID["a"])    # the head of the hidden way, on Pennant Crag
FAR = tuple(HID["b"])     # where it lands on the Rookery
NEST = (round(NEST_C[0] + 8), round(NEST_C[1] + 6))   # the nest sits near the Rookery's middle

# ── the picture in the high clouds: a great arrow from over Vane Hill to the Rookery, its head over the nest ─
TAIL = (-120, -300)
TIP = (NEST_C[0] - 70, NEST_C[1] + 10)
ang = math.atan2(TIP[1] - TAIL[1], TIP[0] - TAIL[0])
PUFFS = []   # [x, y, variant, scale]


def puff(x, y, s):
    PUFFS.append([round(x), round(y), len(PUFFS) % 2, round(s, 2)])


L = math.hypot(TIP[0] - TAIL[0], TIP[1] - TAIL[1])
k = 0
while k * 78.0 < L - 70:
    t = k * 78.0
    puff(TAIL[0] + math.cos(ang) * t + random.uniform(-6, 6), TAIL[1] + math.sin(ang) * t + random.uniform(-6, 6), 1.0 + 0.25 * math.sin(k * 1.3))
    k += 1
for side in (-1, 1):
    ba = ang + math.pi + side * math.radians(30)
    for j in range(1, 5):
        puff(TIP[0] + math.cos(ba) * j * 66, TIP[1] + math.sin(ba) * j * 66, 0.95)
puff(TIP[0], TIP[1], 1.3)
# fletching: two short feathers at the tail
for side in (-1, 1):
    fa = ang + side * math.radians(35)
    for j in range(1, 3):
        puff(TAIL[0] - math.cos(ang) * 30 + math.cos(fa) * j * 60 * -1, TAIL[1] - math.sin(ang) * 30 + math.sin(fa) * j * 60 * -1, 0.8)
VANTAGE = (round((TAIL[0] + TIP[0]) / 2 + 150), round((TAIL[1] + TIP[1]) / 2 - 70))
print("picture: %d puffs, arrow %d px long, vantage %s, head %s, nest %s" % (len(PUFFS), L, VANTAGE, HEAD, NEST))


def prop(id, type, pos, label, lore=None, solid=None, radius=None, tags=None):
    p = {"id": id, "type": type, "position": [round(pos[0]), round(pos[1])], "color": [1.0, 1.0, 1.0], "label": label}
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


def at(cid, dx, dy):
    c = ICENTER[cid]
    return (c[0] + dx, c[1] + dy)


# ── hand-placed props ───────────────────────────────────────────────────────────────────────────────
WIND_POS = at("millstone", 40, -20)
SPECIAL = [
    prop("landing_sign", "lr_sign", at("landing", 40, 70), "a signpost",
         "Carved on a signpost, in a hurry: 'Mind the edge. The sky has no handrail. Everything up here leans one way, toward the same far thing. '"
         "Watch the vanes.'", solid=True, radius=6),
    prop("landing_bench", "lr_bench", at("landing", -30, -90), "a bench", "A bench facing nothing but sky. It is the best view on the island, and somebody has worn the paint off the middle.", solid=True, radius=10),
    prop("landing_planter", "lr_planter", at("landing", 90, -40), "a planter", "Windflowers, in a box, on a rock, in the sky. They are doing very well."),
    prop("landing_lamp", "lr_lamp", at("landing", 110, 40), "a lamp", "A lamp on a post. By dusk it is the only thing for a mile that is not either a cloud or a hill.", solid=True, radius=5),
    prop("landing_barrel", "lr_barrel", at("landing", -110, 70), "a barrel", "Empty, and it rings when you tap it, which carries a long way up here.", solid=True, radius=7),
    prop("mill", "lr_windmill", WIND_POS, "the windmill",
         "The sails turn without any hurry. The miller is not in; the grain is, in the form of sacks, and every one is labelled 'for the clouds'.", solid=True, radius=22),
    prop("mill_hay_a", "lr_haystack", at("millstone", -150, 60), "a haystack", "Warm, and it smells of a summer that is on some other island.", solid=True, radius=11),
    prop("mill_hay_b", "lr_haystack", at("millstone", -140, 130), "another haystack", "A haystack. A very good one to lie against and look up."),
    prop("mill_bench", "lr_bench", at("millstone", 130, 90), "a bench", "A bench set so that you face the sails. Watching them turn is what it is for.", solid=True, radius=10),
    prop("mill_sign", "lr_sign", at("millstone", -70, 130), "a signpost", "'Millstone Lea. Flour by wind. The wind is the only thing here that works for free, and it knows.'", solid=True, radius=6),
    prop("mill_barrel", "lr_barrel", at("millstone", 90, -80), "a barrel", "Full. Of what, nobody has ever asked.", solid=True, radius=7),
    prop("kite_stake_a", "lr_kite_stake", at("kite", -90, -30), "a kite stake", "A stake with a spool of line. The line goes up and does not come back down for a good long while."),
    prop("kite_stake_b", "lr_kite_stake", at("kite", 30, -110), "a kite stake", "The line from this one is tied in a knot that says someone meant it."),
    prop("kite_stake_c", "lr_kite_stake", at("kite", 100, 20), "a kite stake", "The line is taut, and sings."),
    prop("kite_stake_d", "lr_kite_stake", at("kite", -20, 90), "a kite stake", "A little kite on a short string, for beginners, who are also kites."),
    prop("kite_hammock", "lr_hammock", at("kite", -140, 110), "a hammock", "Slung between two posts, over the long drop. People sleep here. It is, they say, better than the ground."),
    prop("kite_pennant", "lr_pennant", at("kite", 140, -80), "a string of pennants", "Bunting, snapping in the wind like a lot of small, bright applause."),
    prop("kite_sign", "lr_sign", at("kite", 10, 30), "a signpost", "'Kite Green. All kites are welcome. Kites are tied to the ground, mostly for their own good.'", solid=True, radius=6),
    prop("orchard_bench", "lr_bench", at("orchard", -20, 80), "a bench", "A bench under blossom. Petals fall on it, and nobody sweeps them off, for good reason.", solid=True, radius=10),
    prop("orchard_planter", "lr_planter", at("orchard", 80, -20), "a planter", "Poppies, windflowers, buttercups. It is the sky's own idea of a bouquet."),
    prop("orchard_sign", "lr_sign", at("orchard", 20, 160), "a signpost", "'Cloud Orchard. Pick what you like. The apples taste of rain; that is the cloud in them.'", solid=True, radius=6),
    prop("vane_a", "lr_vane", at("vane", 0, 0), "a weathervane",
         "A weathervane. Wind from the south, the west, the south again; it does not matter. The arrow points, firmly, up and to the right.", solid=True, radius=5),
    prop("vane_b", "lr_vane", at("vane", -130, 100), "another weathervane", "This vane points up and to the right as well. Whatever it is pointing at, it has been pointing at it for a long time.", solid=True, radius=5),
    prop("vane_c", "lr_vane", at("vane", 120, 90), "a third weathervane", "A third vane, in complete agreement with the other two. Somebody has painted 'FAR' on its post, and underlined it.", solid=True, radius=5),
    prop("vane_stone", "lr_standing_stone", at("vane", 40, 180), "a standing stone",
         "A bird, scratched into the stone, wings up, looking out over the edge. Under it, smaller: 'what the clouds draw, only a bird can read'.", solid=True, radius=8),
    prop("pennant_stone", "lr_standing_stone", at("pennant", -60, 100), "a standing stone",
         "Another bird scratched into a stone, and this time a line, from its beak out across the sky. It stops at the edge of the stone, but not of the idea.", solid=True, radius=8),
    prop("pennant_flag_a", "lr_pennant", at("pennant", -120, -60), "a flag pole", "Bunting. It all streams one way, and it is the same way as the vanes."),
    prop("pennant_boulder_a", "lr_boulder", at("pennant", -140, 40), "a mossy boulder", "A boulder with moss on the side the wind does not reach."),
    prop("pasture_perch", "lr_perch", at("pasture", -60, -40), "a dovecote", "A dovecote on a post. The doves are out. They come and go over the edge, which no one can quite see the point of, and then they are back."),
    prop("pasture_hay", "lr_haystack", at("pasture", 80, 60), "a haystack", "A haystack the size of a small hill, with a small hill's confidence.", solid=True, radius=11),
    prop("pasture_bench", "lr_bench", at("pasture", -20, 110), "a bench", "A bench for lantern-watching.", solid=True, radius=10),
    prop("perch_dove_a", "lr_perch", at("perch", -80, 20), "a dovecote", "Empty. The doves say the view from here is no good, and they have somewhere better to be.", solid=True, radius=6),
    prop("perch_dove_b", "lr_perch", at("perch", 70, 50), "a dovecote", "A dovecote with feathers all round the door. They are not discarded. They have been arranged.", solid=True, radius=6),
    prop("perch_stone", "lr_standing_stone", at("perch", 0, -80), "a standing stone",
         "A bird again, and this one has something under its wings: a line of tiny clouds, all pointing the same way. 'Ask the one who flies. Shift it to a bird, and tell it to go up.'", solid=True, radius=8),
    prop("perch_vane", "lr_vane", at("perch", 110, -30), "a weathervane", "Up and to the right. Always.", solid=True, radius=5),
    prop("rookery_boulder", "lr_boulder", at("rookery", -60, 40), "a boulder", "A boulder, a good long way from anywhere you could have walked to.", solid=True, radius=8),
]
# lamps in the pasture
for i, (dx, dy) in enumerate([(-130, 10), (-10, 60), (110, -10), (0, -110), (120, 100)]):
    SPECIAL.append(prop("pasture_lamp_%d" % i, "lr_lamp", at("pasture", dx, dy), "a lamp", "A lamp on a post, lit even in daylight, for the thought.", solid=True, radius=5))

# the nest and everything else about the Rookery lives in the secret; the spot is the nest's
placed = [(p["position"][0], p["position"][1], 30) for p in SPECIAL]
placed.append((WIND_POS[0], WIND_POS[1], 50))
placed.append((NEST[0], NEST[1], 80))
LANDMARKS = [
    {"type": "great_apple", "position": list(at("orchard", -120, -80))},
    {"type": "great_oak", "position": list(at("millstone", -190, -150))},
]
for lm in LANDMARKS:
    placed.append((lm["position"][0], lm["position"][1], 70))

MOUTHS = []
for b in BRIDGE_OBJS:
    MOUTHS.append(tuple(b["a"]))
    MOUTHS.append(tuple(b["b"]))
SPAWNS = [tuple(PLAYER_SPAWN), tuple(COMPANION_SPAWN), (PORTALS[0]["position"][0], PORTALS[0]["position"][1])]


def clear_ok(cid, x, y, r, edge_margin):
    if not in_poly((x, y), POLYS[cid]):
        return False
    if edge_dist((x, y), cid) < edge_margin + r:
        return False
    if any(math.hypot(x - m[0], y - m[1]) < 130 + r for m in MOUTHS):
        return False
    if any(math.hypot(x - s[0], y - s[1]) < 120 + r for s in SPAWNS):
        return False
    return all(math.hypot(x - px, y - py) >= r + pr for px, py, pr in placed)


def scatter(cid, n, r, tries=4000, edge_margin=34):
    c = ICENTER[cid]
    R = IRADIUS[cid] * 1.3
    out = []
    for _ in range(tries):
        if len(out) >= n:
            break
        x = c[0] + random.uniform(-R, R)
        y = c[1] + random.uniform(-R, R)
        if clear_ok(cid, x, y, r, edge_margin):
            placed.append((x, y, r))
            out.append((round(x), round(y)))
    return out


TREES = []
PROPS = []


def trees(cid, n, kind, r=26):
    for x, y in scatter(cid, n, r, edge_margin=44):
        TREES.append([x, y, kind])


def props(cid, n, type, label, r=16, solid=None, radius=None):
    for i, (x, y) in enumerate(scatter(cid, n, r)):
        PROPS.append(prop("%s_%s_%d" % (cid, type, i), type, (x, y), label, solid=solid, radius=radius))


trees("landing", 5, "round")
trees("landing", 3, "birch")
trees("millstone", 8, "oak")
trees("millstone", 5, "round")
trees("kite", 5, "round")
trees("kite", 3, "birch")
trees("orchard", 12, "blossom")
trees("orchard", 8, "fruit")
trees("orchard", 4, "round")
trees("vane", 10, "pine")
trees("vane", 6, "birch")
trees("pennant", 8, "pine")
trees("pennant", 4, "gold")
trees("pasture", 7, "gold")
trees("pasture", 5, "round")
trees("perch", 8, "pine")
trees("perch", 5, "birch")
trees(NEST_ISLE, 3, "pine", 24)
props("millstone", 4, "lr_boulder", "a boulder", r=18, solid=True, radius=8)
props("vane", 4, "lr_boulder", "a boulder", r=18, solid=True, radius=8)
props("pennant", 3, "lr_boulder", "a boulder", r=18, solid=True, radius=8)
props("perch", 3, "lr_boulder", "a boulder", r=18, solid=True, radius=8)
props("orchard", 3, "lr_planter", "a planter", r=18)
props("kite", 2, "lr_barrel", "a barrel", r=14, solid=True, radius=7)
ALL_PROPS = SPECIAL + PROPS

# ══ LIVING IN LOFTREACH (docs/worlds/loftreach.md) ═══════════════════════════════════════════════════════════
# Everything below is placed AFTER the scatter, with its own random stream, so not one tree or prop above moves.
# The idea that holds it together: up here everything is the WIND's and the SKY's. The kites go where the wind
# goes; the vanes point where it points (and one day in six it turns); the high clouds draw a new picture every
# day that only a bird can read; the bridges give under every foot; and under the hammock, far below, there is
# a whole world nobody up here ever talks about.
LR = random.Random(0x1220)
ISLAND_NAME = {i[0]: i[1] for i in ISLANDS}
WALKABLE = [i[0] for i in ISLANDS if i[0] != NEST_ISLE]


def clear_soft(cid, x, y, r, edge_margin):
    """Like clear_ok, but a small thing may lie nearer a bridge's mouth or the arrival spot (not ON them)."""
    if not in_poly((x, y), POLYS[cid]) or edge_dist((x, y), cid) < edge_margin + r:
        return False
    if any(math.hypot(x - m[0], y - m[1]) < 70 + r for m in MOUTHS):
        return False
    if any(math.hypot(x - s[0], y - s[1]) < 60 + r for s in SPAWNS):
        return False
    return all(math.hypot(x - px, y - py) >= r + pr for px, py, pr in placed)


def free_spot(cid, near, r, edge_margin=40, tries=600, spread=90.0, ok=None):
    """A clear spot on island `cid`, as near `near` as it can find (its own random stream)."""
    ok = ok or clear_ok
    best = None
    for k in range(tries):
        s = spread * (0.2 + k / tries * 1.6)
        x = near[0] + LR.uniform(-s, s)
        y = near[1] + LR.uniform(-s, s)
        if ok(cid, x, y, r, edge_margin):
            d = math.hypot(x - near[0], y - near[1])
            if best is None or d < best[0]:
                best = (d, x, y)
            if d < s * 0.3:
                break
    assert best is not None, "no room on %s near %s" % (cid, near)
    placed.append((best[1], best[2], r))
    return (round(best[1]), round(best[2]))


def edge_point(cid, ang_deg, inset):
    """The point `inset` px in from island `cid`'s edge along the ray from its centre at `ang_deg` (0 east, 90 south)."""
    c = ICENTER[cid]
    a = math.radians(ang_deg)
    e = ray_exit(c, (c[0] + math.cos(a) * 1000, c[1] + math.sin(a) * 1000), cid)
    d = math.hypot(e[0] - c[0], e[1] - c[1])
    return (c[0] + math.cos(a) * (d - inset), c[1] + math.sin(a) * (d - inset))


ITEMS = [
    {"id": 1220, "key": "lr_cloudwool", "name": "Cloudwool", "category": "material", "color": [0.95, 0.97, 1.0], "sell": 1},
    {"id": 1221, "key": "lr_lost_kite", "name": "Lost Kite", "category": "trinket", "color": [0.98, 0.56, 0.42], "sell": 2},
    # the owner's yes of 2026-12-06: your own kite (kept, its look on the item) and a paper bird (made, let go, gone).
    # Neither sells: the kite is yours, and a paper bird is for the wind.
    {"id": 1222, "key": "lr_kite", "name": "Your Kite", "category": "trinket", "color": [0.96, 0.36, 0.30]},
    {"id": 1223, "key": "lr_paper_bird", "name": "Paper Bird", "category": "trinket", "color": [0.97, 0.95, 0.90]},
]

# ── 1. KITES ON KITE GREEN: every stake is a kite anyone can let out (the kit's lamps as plumbing: one touch flies
# it for everyone for a while, then it comes gently down). Two more stakes, so a few friends can fly together.
for sid, (dx, dy), lore in [
        ("kite_stake_e", (150, 120), "A stake on its own at the Green's south end, where the wind comes clean off the edge."),
        ("kite_stake_f", (-150, -10), "A stake with two spools: one for the kite, one, it says on a tag, 'for the next person'.")]:
    p = free_spot("kite", at("kite", dx, dy), 18)
    ALL_PROPS.append(prop(sid, "lr_kite_stake", p, "a kite stake", lore))
STAKES = ["kite_stake_%s" % s for s in "abcdef"]

# ── 2. WHAT THE CLOUDS DREW: each UTC day the high clouds draw one picture over one island (the same for everyone),
# readable only from far up (a bird, Go up). Under it, a tuft of cloud has drifted down into the grass.
CLOUD_SCALE = 300.0      # px per unit of a shape


def _stroke_pts(pts, step):
    out = []
    for (a, b) in zip(pts, pts[1:]):
        ln = math.hypot(b[0] - a[0], b[1] - a[1])
        n = max(1, int(round(ln / step)))
        for i in range(n):
            t = i / n
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    out.append(pts[-1])
    return out


def _arc(cx, cy, rx, ry, a0, a1, n=24):
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


SHAPES = {
    "whale": ("a whale", [
        _arc(0.0, 0.08, 0.85, 0.42, 180, 360), _arc(0.0, 0.08, 0.85, 0.26, 0, 180),
        [(-0.85, 0.08), (-1.15, -0.22)], [(-0.85, 0.08), (-1.15, 0.36)],
        [(0.42, -0.30), (0.42, -0.62)], [(0.42, -0.58), (0.26, -0.74)], [(0.42, -0.58), (0.58, -0.74)],
        [(0.52, 0.0), (0.54, 0.0)]]),
    "teapot": ("a teapot", [
        _arc(0.0, 0.12, 0.48, 0.42, 0, 360, 28), [(-0.22, -0.30), (0.22, -0.30)], [(0.0, -0.32), (0.0, -0.46)],
        [(0.44, 0.16), (0.70, -0.02), (0.86, -0.28)], _arc(-0.56, 0.10, 0.20, 0.22, 90, 270, 10)]),
    "flower": ("a flower", [_arc(0.0, -0.30, 0.13, 0.13, 0, 360, 8)]
               + [_arc(0.30 * math.cos(math.radians(a)), -0.30 + 0.30 * math.sin(math.radians(a)), 0.15, 0.15, 0, 360, 9)
                  for a in range(0, 360, 60)]
               + [[(0.0, 0.02), (0.04, 0.40), (0.0, 0.80)], _arc(0.20, 0.50, 0.18, 0.08, 150, 390, 10)]),
    "boat": ("a sailing boat", [
        [(-0.80, 0.36), (0.80, 0.36), (0.56, 0.60), (-0.56, 0.60), (-0.80, 0.36)], [(0.0, 0.36), (0.0, -0.76)],
        [(0.04, -0.66), (0.62, 0.24), (0.04, 0.24)], [(-0.04, -0.52), (-0.50, 0.24), (-0.04, 0.24)], [(0.0, -0.76), (0.22, -0.70)]]),
    "snail": ("a snail", [
        [(0.06 + 0.46 * (1 - i / 40.0) * math.cos(i * 0.32), -0.02 + 0.40 * (1 - i / 40.0) * math.sin(i * 0.32)) for i in range(41)],
        [(-0.80, 0.44), (0.66, 0.44), (0.86, 0.10)], [(0.80, 0.10), (0.74, -0.18)], [(0.88, 0.10), (0.98, -0.16)]]),
    "kite": ("a kite", [
        [(0.0, -0.76), (0.42, -0.18), (0.0, 0.30), (-0.42, -0.18), (0.0, -0.76)], [(0.0, -0.76), (0.0, 0.30)],
        [(-0.42, -0.18), (0.42, -0.18)],
        [(0.0, 0.30), (0.18, 0.44), (0.10, 0.58), (0.30, 0.70), (0.24, 0.84)]]),
    "key": ("a key", [
        _arc(-0.62, 0.0, 0.26, 0.26, 0, 360, 16), [(-0.36, 0.0), (0.82, 0.0)], [(0.50, 0.0), (0.50, 0.24)],
        [(0.70, 0.0), (0.70, 0.30)]]),
    "fish": ("a fish", [
        _arc(0.10, 0.0, 0.62, 0.36, 0, 360, 26), [(-0.50, 0.0), (-0.92, -0.34), (-0.92, 0.34), (-0.50, 0.0)],
        [(0.42, -0.08), (0.44, -0.08)], _arc(0.30, 0.0, 0.10, 0.30, 270, 450, 8)]),
}
SHAPE_ORDER = list(SHAPES)


def shape_puffs(strokes):
    """A picture's puffs, relative to its centre: [dx, dy, variant, scale]. Dense enough to read as a line."""
    out = []
    for s in strokes:
        pts = [(x * CLOUD_SCALE, y * CLOUD_SCALE) for (x, y) in s]
        for k, (x, y) in enumerate(_stroke_pts(pts, 24.0)):
            if any(math.hypot(x - q[0], y - q[1]) < 15 for q in out):
                continue
            out.append([round(x), round(y), 0, round(0.95 + 0.12 * math.sin(len(out) * 2.1), 2)])
    return out


PICTURES = [{"key": k, "name": SHAPES[k][0], "puffs": shape_puffs(SHAPES[k][1])} for k in SHAPE_ORDER]
CLOUD_SPOTS = []
CLOUD_CENTERS = []
for cid in WALKABLE:
    c = ICENTER[cid]
    CLOUD_SPOTS.append(list(free_spot(cid, (c[0] + 30, c[1] + 40), 14, spread=150.0, ok=clear_soft)))
    CLOUD_CENTERS.append([round(c[0]), round(c[1] - 30)])
CLOUDS = {
    "_comment": "What the clouds drew (docs/worlds/loftreach.md): each UTC day `find.rule` picks one island (the same for "
                "everyone, and the server's), and `pictures[DayClock.shuffle(day, n, 1, shape_salt)]` hangs over it in the high "
                "clouds, at `centers[i]`. Once the hidden bridge is down (the arrow has done its work), Go up flies the bird to "
                "it; when it has held the picture in view (`see_alt`, `see_secs`, `margin`) the tuft at `find.spots[i]` shows, on "
                "your screen only. The server pays it once a UTC day (hook `cloud_gift`, judged like a daily find).",
    "find": {"key": "lr_cloudwool", "spots": CLOUD_SPOTS, "rule": {"mode": "shuffle", "per_day": 1, "salt": 1220},
             "reach": 60, "coins": 3, "item": "lr_cloudwool", "count": 1},
    "islands": [ISLAND_NAME[c] for c in WALKABLE],
    "centers": CLOUD_CENTERS,
    "pictures": PICTURES,
    "shape_salt": 1221,
    "see_alt": 0.72, "see_secs": 1.2, "margin": 40.0,
    "label": "a tuft of cloudwool",
    "lore": "A wisp of cloud, caught in the grass and not yet melted. It is cool to the touch and weighs nothing at all.",
    "look": look("tuft"),
    "notice": 170.0,
    "lines": {
        "waiting": "Your companion keeps glancing up at the high clouds.",
        "seen": "From up here, the high clouds over %s have drawn %s.",
        "landed": "Your companion comes down and keeps looking toward %s. Something drifted down there.",
        "found": "A tuft of cloud has come down into the grass, just under where the picture was.",
        "given": "You gather up the cloudwool. %d coins, and a tuft of cloudwool.",
        "already": "You've had today's. The clouds will draw something else tomorrow.",
        "away": "Walk up to it to take it.",
    },
}

# ── 3. THE WIND TURNS: about one UTC day in six, never announced, the wind comes round. Every vane swings to point at
# the same new far thing, the kites stream that way and the cloud sea drifts with it: a kite somebody lost, blown
# down at the edge of one island. (The kit's daily finds pay for it; the director turns the vanes from the same rule.)
LOST = [("kite", 10), ("orchard", 200), ("perch", 250), ("pasture", 20), ("vane", 300), ("landing", 120)]
LOST_SPOTS = []
for cid, ang in LOST:
    p = edge_point(cid, ang, 62)
    LOST_SPOTS.append(list(free_spot(cid, p, 16, edge_margin=36, spread=60.0, ok=clear_soft)))
LOST_RULE = {"mode": "shuffle", "per_day": 1, "salt": 1222, "occasional": {"every": 6, "salt": 1223}}
WIND = {
    "_comment": "The wind turns (docs/worlds/loftreach.md): on the days `hangout.daily_finds` `lr_lost_kite`'s rule is live "
                "(DayClock.pick), every vane points at the live spot, the kites and the cloud sea lean that way. `normal` is "
                "the usual wind (up and to the right, toward the Rookery). Force it with `-- --lr-wind=turned|still`.",
    "find": "lr_lost_kite",
    "normal": [round(math.cos(LEAN), 3), round(math.sin(LEAN), 3)],
    "swing": 0.10, "settle": 0.6, "notice": 160.0,
    "lines": {
        "first": "The vanes have all swung round today. Whatever they're pointing at, it isn't the usual thing.",
        "companion": "Your companion lifts its nose into the wind, the new way.",
    },
}
LOST_FIND = {
    "key": "lr_lost_kite", "spots": LOST_SPOTS, "rule": LOST_RULE, "reach": 60, "coins": 4, "item": "lr_lost_kite", "count": 1,
    "per": "day", "label": "a kite, come down", "item_name": "the lost kite",
    "lore": "A kite somebody lost, blown all the way here on the turned wind and caught in the grass. Its string is tied to nothing.",
    "look": look("lost_kite"), "show": "always", "notice": 220,
    "verb": "Take", "icon": "lr_lost_kite",
    "lines": {"given": "You wind up the lost kite's string. %d coins{item}.",
              "already": "You've had today's. The wind will turn again some other day.",
              "not_today": "The wind has gone back round.", "away": "Walk up to it to take it."},
}

# ── 4. OVER THE DROP: lie in a hammock a while and, on your screen only, the clouds below part, and far, far down
# there are fields, a river and a little town. Get up and they close over.
SEATS = []


def seat(id, at_, face, off, pose=None, pose_lift=None):
    st = {"id": id, "at": [round(at_[0]), round(at_[1])], "face": list(face), "off": [round(off[0]), round(off[1])]}
    if pose:
        st["pose"] = pose
    if pose_lift is not None:
        st["pose_lift"] = pose_lift
    SEATS.append(st)


HAMMOCKS = []
for p in ALL_PROPS:
    if p["type"] == "lr_hammock":
        HAMMOCKS.append(p)
hp = edge_point("pasture", 96, 46)
hp = free_spot("pasture", hp, 20, edge_margin=24, spread=40.0, ok=clear_soft)
ALL_PROPS.append(prop("pasture_hammock", "lr_hammock", hp, "a hammock",
                      "A hammock slung right at the edge, so that lying in it you are over nothing at all. Somebody has tied a "
                      "ribbon to one post. It points the way the wind goes."))
HAMMOCKS.append(ALL_PROPS[-1])
for h in HAMMOCKS:
    x, y = h["position"]
    seat("lr_" + h["id"], (x, y - 2), [-1, 0], (x, y + 14), pose="lie", pose_lift=-4)
SIT_LINES = ["You lie back. The hammock sways over the drop, and the wind does the rest.",
             "The ropes creak. Below you there is nothing but cloud."]
DROP = {
    "_comment": "Over the drop (docs/worlds/loftreach.md): lie in one of `seats` for `sit_seconds` and the view drifts out "
                "`look` px past the hammock (zoom `zoom`), the cloud sea parts round it (`part_radius`) and `below` shows "
                "through, far down (`parallax`). DeepNight's timing (`fade_in`, `linger`, `fade_out`). Only your screen.",
    "seats": ["lr_" + h["id"] for h in HAMMOCKS],
    "sit_seconds": 3.5, "fade_in": 6.0, "linger": 8.0, "fade_out": 6.0,
    "look": [0, 230], "zoom": 0.82, "ease": 0.9,
    "below": {"texture": "res://assets/sprites/oil/below@2x.png", "parallax": 0.30, "scale": 1.0, "part_radius": 330.0, "alpha": 0.92},
    "lines": {
        "lie": "You lie back in the hammock, over the long drop. The clouds below are thinning.",
        "open": "Far down, through a gap in the cloud: fields, a river, a little town. A whole world, the size of your hand.",
        "companion": "Your companion curls up against you and looks down too.",
        "again": "The clouds part for you again.",
        "close": "The clouds close over, softly.",
    },
}

# ── 5. BRIDGES THAT GIVE: every rope bridge dips under each foot on it (yours, your companion's, a friend's across
# the gap), the planks and rails sagging most in the middle. Display only.
BRIDGE_GIVE = {"depth": 6.0, "sigma": 46.0, "reach": 18.0}

# ── 6. YOUR OWN KITE and 7. A PAPER BIRD (the owner's yes of 2026-12-06): a kite-maker's table on Kite Green, with paper,
# spars, reels of ribbon and an honesty tin. Make a kite there (a few coins in the tin, once), choosing its shape, colour
# and tail from short authored lists; restyle it there any time, free. It's an item: in hand (the hotbar), Use flies it
# on a line from your hand, downwind (the shared wind, turned days too), highest when you let it out over the drop.
# Everyone sees it, in its own look. The same table's paper folds into a paper bird (free, one simple step, today's paper
# colour for everyone): in hand, Use lets it go and the wind carries it off for everyone to watch, over the edge and
# down into the cloud sea, or up into the high clouds. Gone. Placed last, with the living stream, so nothing above moves.
TABLE_POS = free_spot("kite", at("kite", 70, 60), 18)
ALL_PROPS.append(prop("lr_kite_table", "lr_kite_table", TABLE_POS, "the kite-maker's table",
                      "A trestle table weighted with stones: paper in every colour the sky has, spars, reels of ribbon, and a tin "
                      "with a note on it. 'Kites, 5 coins in the tin. Paper birds, free. Mind the wind, it has opinions.'",
                      solid=True, radius=11))
OWN_KITE = {
    "_comment": "Your own kite (docs/worlds/loftreach.md): make it at `table` (`cost` coins in the tin, once; restyling free), "
                "its look one of each of `shapes`, `colors`, `tails` (indices, kept on the item as 's.c.t'). In hand, Use flies it "
                "from your hand on a line `line.short` long, `line.long` when the ground `line.probe` px downwind is open sky. "
                "Server: kite_make / kite_fly; everyone is told who is flying what (Server.Lamps 'lr_fly:<id>:<look>').",
    "table": "lr_kite_table", "reach": 52, "cost": 5,
    "shapes": [{"key": "diamond", "name": "Diamond"}, {"key": "delta", "name": "Delta"},
               {"key": "swallow", "name": "Swallow"}, {"key": "moon", "name": "Moon"}],
    "colors": [{"key": "poppy", "name": "Poppy", "main": [0.94, 0.36, 0.30], "accent": [1.0, 0.86, 0.52]},
               {"key": "sunflower", "name": "Sunflower", "main": [0.98, 0.78, 0.22], "accent": [0.92, 0.46, 0.20]},
               {"key": "sky", "name": "Sky", "main": [0.30, 0.62, 0.96], "accent": [0.98, 0.98, 1.0]},
               {"key": "plum", "name": "Plum", "main": [0.58, 0.38, 0.84], "accent": [1.0, 0.80, 0.42]},
               {"key": "meadow", "name": "Meadow", "main": [0.34, 0.76, 0.48], "accent": [1.0, 0.96, 0.70]},
               {"key": "rose", "name": "Rose", "main": [0.98, 0.56, 0.72], "accent": [0.52, 0.30, 0.62]}],
    "tails": [{"key": "bows", "name": "Bows"}, {"key": "ribbon", "name": "A long ribbon"},
              {"key": "streamers", "name": "Twin streamers"}, {"key": "tassel", "name": "A tassel"}],
    "line": {"short": 150, "long": 230, "probe": 130, "climb": 3.0, "fall": 1.6, "size": 13},
    "companion": {"bird_after": 3.0, "bird_low": 10.0, "bird_high": 22.0, "circle": 26.0,
                  "chase_every": 2.6, "chase_secs": 1.8, "chase_reach": 220.0, "chase_speed": 118.0},
    "lines": {
        "table": "The kite-maker's table. Paper, spars, ribbon, and a tin for coins.",
        "made": "You fold the paper over the spars and tie on the tail. Your own kite. %d coins in the tin.",
        "restyled": "You re-dress your kite. It looks pleased with itself.",
        "coins": "A kite is %d coins in the tin. You haven't quite got them.",
        "away": "Walk up to the table to make your kite.",
        "fly": "You let the line run out and your kite climbs into the wind.",
        "over_drop": "Out over the drop, the wind takes it higher than anywhere.",
        "reel": "You reel your kite in and tuck it under your arm.",
        "bridge": "Not on a bridge: your line would be all over the ropes. Step onto the grass.",
        "no_kite": "You'll need a kite first. There's a table on Kite Green.",
        "friend": "%s's kite goes up over the island.",
        "bird_up": "Your companion lifts off and flies up beside your kite, wing to wing with it.",
        "bird_down": "Your companion glides back down to you, windswept.",
        "chase": "Your companion races about under the kite, snapping at the shadow of its tail.",
        "in_bag": "Your item bar is full, so your kite is in your bag.",
    },
}
PAPER_BIRD = {
    "_comment": "A paper bird (docs/worlds/loftreach.md): fold one at `table` (free, up to `max_held` in hand), in today's paper "
                "(`papers`, DayClock.shuffle with `salt`: the same colour for everyone). In hand, Use lets it go: the wind carries "
                "it off (LrKite.bird_at, the same on every screen from where it was let go, the wind and the server's `seed`), over "
                "the edge and down into the cloud sea, or up into the high clouds after `life` s. Server: bird_fold / bird_release.",
    "table": "lr_kite_table", "reach": 52, "max_held": 3, "salt": 1223,
    "papers": [{"key": "cream", "name": "cream", "color": [0.97, 0.95, 0.88]}, {"key": "sky", "name": "sky blue", "color": [0.72, 0.86, 1.0]},
               {"key": "rose", "name": "rose", "color": [1.0, 0.78, 0.84]}, {"key": "lemon", "name": "lemon", "color": [1.0, 0.94, 0.62]},
               {"key": "mint", "name": "mint", "color": [0.76, 0.96, 0.82]}],
    "flight": {"life": 22.0, "speed": 34.0, "rise": 46.0, "sway": 18.0, "sink": 34.0, "step": 0.25},
    "lines": {
        "folded": "You fold a paper bird from today's %s paper. (%d in hand.)",
        "full": "Three paper birds is plenty to carry. Let one go first.",
        "away": "Walk up to the table to fold one.",
        "release": "You hold it up, and the wind takes it.",
        "over_drop": "It slips out over the edge and goes gliding down toward the clouds.",
        "high": "It climbs and climbs, into the high clouds, and is gone.",
        "friend": "A paper bird goes by on the wind: %s let it go.",
        "companion": "Your companion watches it all the way.",
        "chase": "Your companion bounds after it, but it's already too high.",
        "bird": "Your companion flies alongside it a little way, then lets it go on alone.",
    },
}

LIFE = {"clouds": CLOUDS, "wind": WIND, "drop": DROP, "bridges": BRIDGE_GIVE,
        "kites": {"stakes": STAKES, "lines": {"up": "Your companion watches the kite climb, its head going back and back."}},
        "own_kite": OWN_KITE, "paper_bird": PAPER_BIRD}
HANGOUT = {
    "lamps": {
        "type": "lr_kite_stake", "reach": 40, "notice": 170, "warm_seconds": 480,
        "label": "a kite stake", "verb": "Let out", "icon": "lr_lost_kite",
        "lines": {
            "first": "You let the line out and the kite climbs, the way the wind goes. It will fly a while, for anyone on the Green.",
            "lit": ["Up it goes.", "The kite climbs, and the line sings.", "Out it goes, and up."],
            "warm": "It's flying already. You let out a little more line, so it stays up longer.",
            "far": "Walk up to the stake to let the kite out.",
        },
    },
    "daily_finds": [LOST_FIND],
}

# ── the kites: bright diamonds on long lines, flying up and to the right (the way everything leans) ──
KITE_COLORS = [[0.96, 0.36, 0.30], [0.98, 0.78, 0.22], [0.30, 0.62, 0.96], [0.62, 0.40, 0.86], [0.34, 0.80, 0.52], [0.98, 0.56, 0.74]]
KITES = []
for i, pid in enumerate(STAKES):
    pp = next(p for p in ALL_PROPS if p["id"] == pid)
    # a stake's kite flies only while someone has let it out (the kit's lamps: `stake` names the prop)
    KITES.append({"anchor": [pp["position"][0], pp["position"][1] - 6], "len": [190, 240, 150, 110, 210, 170][i], "color": KITE_COLORS[[0, 1, 2, 3, 5, 4][i]],
                  "phase": i * 1.7, "size": [14, 16, 13, 10, 14, 12][i], "stake": pid})
for i, (cid, dx, dy, ln) in enumerate([("pasture", 40, -20, 200), ("pennant", 90, 40, 170), ("orchard", 100, 40, 140)]):
    cc = at(cid, dx, dy)
    KITES.append({"anchor": [round(cc[0]), round(cc[1])], "len": ln, "color": KITE_COLORS[(i + 4) % 6], "phase": 3 + i * 2.1, "size": 12, "free": True})

SKY = {
    "colors": {"top": [0.46, 0.70, 0.96], "mid": [0.66, 0.84, 0.99], "bottom": [0.90, 0.95, 1.0]},
    "clouds": {"drift": [9.0, -3.0]},                     # the way the wind usually takes them, px a second
    "edge_radius": 5.0, "rail_radius": 3.0,
    "islands": [{"id": i[0], "name": i[1], "poly": [[round(p[0], 1), round(p[1], 1)] for p in POLYS[i[0]]]} for i in ISLANDS],
    "bridges": BRIDGE_OBJS,
    "windmills": [{"pos": [WIND_POS[0], WIND_POS[1]], "hub": [WIND_POS[0], WIND_POS[1] - 72], "blade": 54.0, "speed": 0.5}],
    "kites": KITES,
    "picture": {"puffs": PUFFS, "alpha": 0.95},
}

# ── the world's own ART OVERRIDE (deep-merged over data/art.json by ArtStyle.load_style) ─────────────
S = "res://assets/sprites/"


PROP_PICTURES = {"lr_windmill": ["mill"], "lr_kite_stake": ["stake"], "lr_vane": ["vane"], "lr_sign": ["sign"], "lr_boulder": ["boulder_0", "boulder_1", "boulder_2"],
                 "lr_barrel": ["barrel"], "lr_haystack": ["haystack"], "lr_planter": ["planter"], "lr_lamp": ["lamp"], "lr_bench": ["bench"],
                 "lr_pennant": ["pennant"], "lr_perch": ["perch"], "lr_standing_stone": ["stone"], "lr_hammock": ["hammock"],
                 "lr_kite_table": ["table"], "lr_nest": ["nest"]}
O = S + "oil/"                   # everything here is painted in oils (gates-of-elyra/tools/oilpaint/)
GATE = OIL["gate"]


def pictures(*names):
    """A tree kind drawn as one of these (OilLoft dresses it)."""
    return {"render": "sprite", "variants": [{"picture": n} for n in names]}


ART = {
    "palette": {
        "ground_top": [0.46, 0.70, 0.96], "ground_bottom": [0.90, 0.95, 1.0],
        "foliage_dark": [0.18, 0.42, 0.28], "foliage_mid": [0.36, 0.66, 0.34], "foliage_light": [0.68, 0.88, 0.46],
        "bark": [0.49, 0.37, 0.27], "water": [0.62, 0.80, 0.92], "rim": [1.0, 0.98, 0.9],
        "shadow": [0.20, 0.30, 0.50], "grass": [0.41, 0.69, 0.35],
    },
    "light": {"shadow_alpha": 0.20, "rim_strength": 0.22},
    # whoever comes here is painted too (assets/oil_actor)
    "actor_look": {"oil": True},
    "entities": {
        "ground": {"render": "oil", "tiles": O, "index": "res://data/lr_oil.json"},
        "portal": {"render": "sprite", "frame": O + "gate@3x.png", "swirl": O + "gate_swirl@3x.png", "frames": 8, "fps": 6.0,
                   "anchor_y": GATE["anchor"], "opening": GATE["opening"], "motes": 0, "halo": False},
        "understory": {"render": "sprite", "prefix": O + "understory_", "types": ["bush_a", "bush_b", "bush_bloom"], "density": 0.35, "tufts": O + "tuft_%s%s@3x.png"},
        "ambient_life": {"butterflies": {"count": 10, "colors": [[1.0, 0.86, 0.3], [1.0, 0.7, 0.85], [0.7, 0.85, 1.0]], "picture": O + "butterfly@3x.png"},
                         "fireflies": {"count": 0}, "clouds": {"count": 0},
                         "leaves": {"rate": 0.5, "dabs": True, "colors": [[1.0, 0.72, 0.82], [0.80, 0.92, 0.36], [1.0, 0.90, 0.56]]}},
        "tree": pictures("round_0", "round_1", "round_2", "oak_0"),
        "round": pictures("round_0", "round_1", "round_2"),
        "oak": pictures("oak_0", "oak_1"),
        "birch": pictures("birch_0", "birch_1"),
        "pine": pictures("pine_0", "pine_1"),
        "blossom": pictures("blossom_0", "blossom_1"),
        "fruit": pictures("fruit_0"),
        "gold": pictures("gold_0", "gold_1"),
        "great_tree": pictures("great_oak"),
        "great_apple": pictures("great_apple"),
        "great_oak": pictures("great_oak"),
        # What each thing is drawn as, one of them by where it stands. WorldArt draws none of them, only knows when they're touched.
        "props": {"unseen": list(PROP_PICTURES), "extra_types": list(PROP_PICTURES), "pictures": PROP_PICTURES},
    },
    "daycycle": {"enabled": True, "period_sec": 600, "loop": True, "stops": [
        {"t": 0.0, "tint": [1.0, 1.0, 1.0], "vignette": [0.34, 0.50, 0.84], "vstrength": 0.07},
        {"t": 1.0, "tint": [1.0, 0.96, 0.92], "vignette": [0.44, 0.46, 0.80], "vstrength": 0.10},
    ]},
}

ATMOSPHERE = {
    "day_tint": [1.0, 1.0, 1.0],
    "vignette": {"strength": 0.07, "color": [0.34, 0.50, 0.84]},
    "wind": {"strength": 3.4, "speed": 1.3},
    "pollen": {"amount": 0},
    "region_tint_alpha": 0.0,
    "grass": {"max": 0},
    "sparkles": {"count": 0},
}

# regions: each island's box (the companion's sense of "a new place")
REGIONS = []
for cid, name, c, r, tint in ISLANDS:
    xs = [p[0] for p in POLYS[cid]]
    ys = [p[1] for p in POLYS[cid]]
    REGIONS.append({"id": cid, "min": [round(min(xs)), round(min(ys))], "max": [round(max(xs)), round(max(ys))], "tint": list(tint)})

HEADER = ("LOFTREACH - sky islands. Grassy islets float in open sky (3400 x 2600), joined by rope bridges, with windmills, kites and a sea "
          "of cloud drifting below. The 'sky' block IS the world: islands (closed outlines: the turf, and the fence you cannot walk past, "
          "see SkyRealm), bridges (walkable strips; one is hidden until your companion has seen it from above), the windmill and kites, "
          "and 'picture' (the high clouds that make an arrow, seen only from far up). Eight islands (Anchor Landing where you arrive, Millstone Lea, "
          "Kite Green, Cloud Orchard, Vane Hill, Pennant Crag, Lantern Pasture, High Perch) and an islet you cannot walk to (The Rookery). It "
          "RE-SKINS ITSELF through its 'art' block (deep-merged over data/art.json): painted in oils (OilGround, OilSky, OilLoft; tree entries [x, y, kind]: "
          "round/oak/birch/pine/blossom/fruit/gold). Its secret is a nest: see the 'secret' block (reveal type 'skyview'). Generated by "
          "tools/gen_loftreach_world.py (art: gates-of-elyra/tools/oilpaint/) - edit that and re-run, don't hand-tune positions.")

SECRET_COMMENT = ("This world's one SECRET (docs/home-world-and-secrets-design.md, 'Loftreach'). reveal.type 'skyview': shift the companion into "
                  "a bird (reveal.species) and tell it to Go up; the camera rises with it and, from the 'vantage', the high clouds ('sky.picture') "
                  "show an arrow toward the nest. When the bird has looked at every one of 'targets' from high enough for 'see_secs' (SkyView), the "
                  "hidden bridge 'bridge' (sky.bridges) appears and can be walked to the nest, which is the secret's prop. The server honours a "
                  "claim only here, within 'radius' of 'position'.")
SECRET = {
    "id": "sky_nest",
    "position": list(NEST),
    "radius": 130.0,
    "prop": {"type": "lr_nest", "color": [0.86, 0.72, 0.46], "label": "a nest", "tags": ["woven", "high", "warm", "quiet"]},
    "lore": "A nest, woven from rope-ends, wind-flowers and feathers, and warm as if someone has only just left it. In it, one pale egg, with a faint blue light in the shell, and a single feather laid across it like a letter.",
    "reveal": {
        "type": "skyview",
        "species": "bird",
        "bridge": HID["id"],
        "vantage": list(VANTAGE),
        "targets": [list(NEST), [round(HEAD[0]), round(HEAD[1])]],
        "head": [round(HEAD[0]), round(HEAD[1])],
        "rise_secs": 1.6, "fly_speed": 1100.0, "travel_min": 0.9, "travel_max": 3.0,
        "stay_low": 5.0, "stay_high": 10.0, "hold_add": 3.0, "stay_cap": 20.0, "descend_secs": 1.5, "min_flight": 0.7,
        "zoom_low": 0.38, "zoom_high": 0.30, "bird_lift": 220.0,
        "see_alt": 0.72, "see_secs": 1.2, "view_margin": 30.0, "picture_from": 0.35, "picture_to": 0.8,
        "reveal_secs": 3.0, "after_reveal_stay": 2.2,
        "notice_range_low": 780.0, "notice_range_high": 1250.0, "notice_cooldown_low": 18.0, "notice_cooldown_high": 8.0, "notice_hold": 2.5,
        "look_back_secs": 3.0,
        "lines": {
            "notice": "Your companion stops at the edge and stares out across the sky at something you cannot see.",
            "not_bird": "Only a bird can climb that high. Shift your companion into its Bird shape, then tell it to Go up.",
            "launch": "Your companion's wings open, and it lifts off, and the whole sky tips up to meet you.",
            "picture": "From up here the clouds are not scattered. They lie in a line, and they have a point.",
            "seen": "It has seen it: the arrow, the far islet, and the edge of Pennant Crag where it would begin. A rope bridge unspools out of the haze.",
            "hold": "Your companion hangs on the wind a little longer.",
            "landed": "Your companion comes down beside you, windblown and pleased. Follow the arrow, to the edge of Pennant Crag.",
            "ended": "Your companion banks, and glides home.",
            "bridge": "A rope bridge, where nothing was. It runs out from the edge of Pennant Crag, toward the far islet.",
        },
        "reveal_line": "The nest is just as you saw it from above: woven, warm, and still. One pale egg lies in it, with a feather across it.",
    },
    "found_line": "A nest at the end of a path in the sky. The egg was not yours to take; the feather was. Your companion looked down on it, and now so can you.",
    "home_line": "Something has changed at home.",
    "qualities": ["high", "old", "warm"],
    "keepsake": {
        "id": "nest_feather", "type": "kept_nest", "color": [0.86, 0.72, 0.46], "label": "a little nest with a feather across it",
        "line": "A small woven nest, one pale egg, one long feather. The feather lifts, a little, when no one is moving.",
        "temperament": {"curiosity": 0.8, "energy": 0.6, "clinginess": 0.3},
    },
}


def line(obj):
    return "\t\t" + json.dumps(obj, separators=(", ", ": "), ensure_ascii=False)


def tidy(v, depth):
    """A block two levels deep, one key (or one list entry) per line, the rest compact: readable, not 2000 lines."""
    pad = "\t" * (depth + 1)
    if depth <= 2 and isinstance(v, dict):
        return "{\n" + ",\n".join(pad + json.dumps(k) + ": " + tidy(x, depth + 1) for k, x in v.items()) + "\n" + "\t" * depth + "}"
    if depth <= 3 and isinstance(v, list) and v and isinstance(v[0], dict):
        return "[\n" + ",\n".join(pad + json.dumps(x, separators=(", ", ": "), ensure_ascii=False) for x in v) + "\n" + "\t" * depth + "]"
    return json.dumps(v, separators=(", ", ": "), ensure_ascii=False)


def block(items):
    return ",\n".join(line(x) for x in items)


out = ["{"]
out.append('\t"_comment": %s,' % json.dumps(HEADER))
out.append('\t"world_id": "loftreach",')
# The companion's shape (L-1): what this place adds to a feeling, and the shape a feeling leaves alone here
# (the one the secret needs, so the place never gives it away). See FormFeeling / CompanionForm.
out.append('\t"form_mood": %s,' % json.dumps({"avoid": ["bird"]}, separators=(", ", ": ")))
out.append('\t"intro": %s,' % json.dumps("Islands in open sky, joined by ropes, with the wind going one way. Everything here leans toward something far off. Mind the edge."))
out.append('\t"regions": [\n%s\n\t],' % block(REGIONS))
out.append('\t"bounds": { "min": %s, "max": %s },' % (json.dumps(list(BOUNDS_MIN)), json.dumps(list(BOUNDS_MAX))))
out.append('\t"music": { "track": "res://assets/music/loftreach.ogg", "volume_db": -22 },')  # tools/music/scores/loftreach.score
out.append('\t"collision": { "tree_radius": 7, "great_tree_radius": 16, "pond_blocks": false, "body_radius": 6, "margin": 2 },')
out.append('\t"ground_color": [0.56, 0.78, 0.96],')
out.append('\t"art": %s,' % json.dumps(ART, indent="\t").replace("\n", "\n\t"))
out.append('\t"atmosphere": %s,' % json.dumps(ATMOSPHERE, separators=(", ", ": ")))
out.append('\t"player_spawn": %s,' % json.dumps(PLAYER_SPAWN))
out.append('\t"companion_spawn": %s,' % json.dumps(COMPANION_SPAWN))
out.append('\t"ponds": [],')
out.append('\t"paths": [],')
out.append('\t"sky": %s,' % json.dumps(SKY, indent="\t", ensure_ascii=False, separators=(",", ": ")).replace("\n", "\n\t"))
out.append('\t"landmarks": [\n%s\n\t],' % block(LANDMARKS))
out.append('\t"trees": [\n%s\n\t],' % block(TREES))
out.append('\t"props": [\n%s\n\t],' % block(ALL_PROPS))
out.append('\t"items": [\n%s\n\t],' % block(ITEMS))
out.append('\t"seats": [\n%s\n\t],' % block(SEATS))
out.append('\t"sit_lines": %s,' % json.dumps(SIT_LINES, ensure_ascii=False))
out.append('\t"hangout": %s,' % json.dumps(HANGOUT, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
out.append('\t"loftreach": %s,' % tidy(LIFE, 1))
out.append('\t"_secret_comment": %s,' % json.dumps(SECRET_COMMENT))
out.append('\t"secret": %s,' % json.dumps(SECRET, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
out.append('\t"portals": [\n%s\n\t]' % block(PORTALS))
out.append("}")
text = "\n".join(out) + "\n"

# ── validate ─────────────────────────────────────────────────────────────────────────────────────────
d = json.loads(text)
BAD = []
pids = [p["id"] for p in d["props"]]
assert len(pids) == len(set(pids)), "duplicate ids"
for p in d["props"]:
    assert bool(p.get("interactive")) == bool(p.get("lore")), "interactive iff lore: %s" % p["id"]
    x, y = p["position"]
    home = next((c for c in ids if in_poly((x, y), POLYS[c])), None)
    assert home is not None, "prop off the islands: %s" % p["id"]
    if edge_dist((x, y), home) <= 40:
        BAD.append((p["id"], round(edge_dist((x, y), home))))
assert not BAD, "props too near an island's edge (move them in): %s" % BAD
for t in d["trees"]:
    assert any(in_poly((t[0], t[1]), POLYS[c]) for c in ids), "tree in the sky: %s" % t
for lm in d["landmarks"]:
    assert any(in_poly(tuple(lm["position"]), POLYS[c]) for c in ids), "landmark in the sky"
assert in_poly(tuple(PLAYER_SPAWN), POLYS["landing"]) and in_poly(tuple(COMPANION_SPAWN), POLYS["landing"])
assert in_poly(tuple(PORTALS[0]["position"]), POLYS["landing"]), "the portal home is on the landing"
assert in_poly(NEST, POLYS[NEST_ISLE]), "the nest is on the Rookery"
assert edge_dist(NEST, NEST_ISLE) > 60
for tgt in d["secret"]["reveal"]["targets"]:
    assert abs(tgt[0] - VANTAGE[0]) < 760 and abs(tgt[1] - VANTAGE[1]) < 420, "a target is out of the bond-0 view: %s" % tgt
# living in Loftreach: everything on solid ground, clear of the edge, and nothing of Dozewood's set-up
for sp in CLOUD_SPOTS + LOST_SPOTS:
    home = next((c for c in ids if in_poly(tuple(sp), POLYS[c])), None)
    assert home is not None and edge_dist(tuple(sp), home) > 30, "a find off its island: %s" % sp
for st in d["seats"]:
    assert any(in_poly(tuple(st["at"]), POLYS[c]) for c in ids), "a seat in the sky: %s" % st["id"]
assert "fire" not in d["hangout"] and "garden" not in d["hangout"] and "chimes" not in d["hangout"]
assert len(CLOUD_SPOTS) == len(CLOUD_CENTERS) == len(d["loftreach"]["clouds"]["islands"]) == 8
for i in d["items"]:
    assert 1220 <= i["id"] <= 1239 and i["key"].startswith("lr_")
print("living: stakes", len(STAKES), "| cloud spots", len(CLOUD_SPOTS), "| lost-kite spots", len(LOST_SPOTS),
      "| hammocks", len(SEATS), "| pictures", [(p["key"], len(p["puffs"])) for p in PICTURES])
kinds = {}
for t in d["trees"]:
    kinds[t[2]] = kinds.get(t[2], 0) + 1
print("props:", len(d["props"]), "| trees:", kinds)
for path in ["server/priv/world_seeds/loftreach.json", "gates-of-elyra/tests/world_fixtures/loftreach.json"]:
    open(path, "w").write(text)
print("wrote both files")
