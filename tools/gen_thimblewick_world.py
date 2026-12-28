#!/usr/bin/env python3
"""Generate THIMBLEWICK, the tiny cottage garden, as a world spec.

You are the size of an ant. A clover leaf is an umbrella, a teacup is a pond, the garden fence is a castle
wall of whitewashed pickets, a dropped button is a landmark. 3200 x 2400, warm, buzzing, oversized; no goal.

Its one SECRET (docs/home-world-and-secrets-design.md, "Thimblewick"): a lost silver thimble behind a gap in
the great fence, a gap much too small for you. Fence gaps are simply MISSING PICKETS (the fence is a row of
tree-kind pickets 12 px apart; one missing leaves 10 px between its neighbours, narrower than any body). Only
something small and quick fits: in RABBIT form your companion, sent with "Go look", squeezes through, is gone a
few seconds and comes back carrying a find. WHAT it brings depends on the gap and on the bond: every gap has an
ordered list of finds, each with a `min_bond`. Four gaps hold ordinary small things; the fifth, marked by a trail
of red cotton, holds a pebble for a new companion, a button for a closer one and the THIMBLE for a deeply bonded
one. Each trip also warms the bond a little, so a fresh pair reaches the thimble in one visit. Examining the
dropped thimble claims the secret as usual (reveal type "fetch").

Hand-authored: regions, the teacup pond, the gaps and their finds, every lore line, the art override, the
secret. Procedural (seeded, so re-running reproduces it): the fence's pickets and the scatter of flowers,
clover and grass, kept clear of the gaps, the pond and the landing.

Art assets come from gates-of-elyra/tools/gen_thimblewick.py. Writes the server seed and the client test fixture.
Run from the repo root:  python3 tools/gen_thimblewick_world.py
"""
import json
import math
import random

random.seed(0x7417B1E)

BOUNDS_MIN = (-1600, -1200)
BOUNDS_MAX = (1600, 1200)
PLAYER_SPAWN = [0, 900]
COMPANION_SPAWN = [-30, 930]
PORTALS = [
    {"id": "thimblewick_way_home", "type": "portal", "position": [-160, 900], "color": [0.86, 0.92, 0.62], "label": "the way back to the Vale",
     "target_world": "11111111-1111-1111-1111-111111111111", "target_portal": "vale_gateway"},
]

# ── regions: (id, min, max, tint): a clean partition of the bounds ───────────────────────────────────
FENCE_Y = -700
REGIONS = [
    ("far_side",        (-1600, -1200), (1600, FENCE_Y), (0.78, 0.80, 0.70)),
    ("clover_commons",  (-1600, FENCE_Y), (-550, 200),   (0.70, 0.90, 0.62)),
    ("dew_run",         (-550, FENCE_Y), (550, -100),    (0.86, 0.92, 0.60)),
    ("hose_works",      (550, FENCE_Y), (1600, 200),     (0.96, 0.88, 0.58)),
    ("teacup_green",    (-550, -100), (550, 500),        (0.94, 0.86, 0.66)),
    ("button_meadow",   (-1600, 200), (-550, 1200),      (0.80, 0.90, 0.60)),
    ("doorstep",        (-550, 500), (550, 1200),        (0.90, 0.88, 0.66)),
    ("peg_corner",      (550, 200), (1600, 1200),        (0.96, 0.84, 0.62)),
]

# ── the teacup pond ───────────────────────────────────────────────────────────────────────────────────
TEA = [0.52, 0.32, 0.14]
TEACUP = (0, 150)
PONDS = [{"center": list(TEACUP), "radius": 108, "color": TEA}]

# The cup's china is what stops you, not the tea inside it: a ring of wall as wide as the 3D cup's (AntThings.cup: 125 px at its foot),
# and where the great handle comes down on the saucer in the east. You walk about on the saucer.
CUP_WALL, CUP_THICK, HANDLE_FOOT = 126, 18, (TEACUP[0] + 173, TEACUP[1])
FENCES = []
for k in range(28):
    a0, a1 = (2 * math.pi * (k + j) / 28 for j in (0, 1))
    FENCES.append({"from": [round(TEACUP[0] + math.cos(a0) * (CUP_WALL - CUP_THICK / 2), 1), round(TEACUP[1] + math.sin(a0) * (CUP_WALL - CUP_THICK / 2), 1)],
                   "to": [round(TEACUP[0] + math.cos(a1) * (CUP_WALL - CUP_THICK / 2), 1), round(TEACUP[1] + math.sin(a1) * (CUP_WALL - CUP_THICK / 2), 1)],
                   "thickness": CUP_THICK})
FENCES.append({"from": [HANDLE_FOOT[0], HANDLE_FOOT[1] - 1], "to": [HANDLE_FOOT[0], HANDLE_FOOT[1] + 1], "thickness": 14})

LANDMARKS = [   # great sunflowers (the art block gives them two colours)
    {"type": "great_tree", "position": [-1230, -330]},
    {"type": "great_tree", "position": [1230, -470]},
    {"type": "great_tree", "position": [940, 780]},
    {"type": "great_tree", "position": [-870, 1000]},
]

# ── THE FENCE AND ITS GAPS ───────────────────────────────────────────────────────────────────────────
# Pickets stand 12 px apart (one "tree" each, collision radius 7, so the wall is continuous); a missing picket
# leaves 24 px between neighbours' centres, 10 px clear: no body fits (a body needs 2 x (6 + 2)).
PICKET_X0, PICKET_DX = -1596, 12
GAPS_SPEC = [
    # id, nominal x, cache offset, label for the mouth, the gap's finds (ordered by min_bond)
    ("gap_roots", -1180, -90, [("pebble", 0.0), ("acorn", 0.45)]),
    ("gap_hollow", -560, 70, [("pebble", 0.0), ("feather", 0.40)]),
    ("gap_stoop", 40, -40, [("pebble", 0.0), ("bead", 0.40)]),
    ("gap_thread", 640, 80, [("pebble", 0.0), ("button", 0.22), ("thimble", 0.32)]),   # THE thimble gap (a fresh pair: ~6 trips)
    ("gap_corner", 1200, 60, [("pebble", 0.0), ("feather", 0.35), ("acorn", 0.65)]),
]
THIMBLE_GAP = "gap_thread"


def snap(x):
    k = round((x - PICKET_X0) / PICKET_DX)
    return PICKET_X0 + PICKET_DX * k


GAPS = []
for gid, gx, cdx, finds in GAPS_SPEC:
    x = snap(gx)
    GAPS.append({
        "id": gid,
        "mouth": [x, FENCE_Y + 34],     # on the open side, where the worn earth is
        "inside": [x, FENCE_Y - 36],    # just behind the pickets
        "cache": [x + cdx, -810],      # where the finds lie
        "finds": [{"item": i, "min_bond": b} for i, b in finds],
    })
THIMBLE = next(g for g in GAPS if g["id"] == THIMBLE_GAP)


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

GAP_LORE = {
    "gap_roots": "A gap in the fence where a picket has rotted clean away: ten fingers wide, if you had fingers that size. You couldn't get a shoulder through it. Something smaller and quicker might.",
    "gap_hollow": "A gap between two leaning pickets, worn smooth at the bottom by small feet. You'd stick fast. A rabbit would not.",
    "gap_stoop": "Here a picket has fallen and a bit of the dust has been scooped into a dip. It leads somewhere you cannot follow. Tap Go look beside your companion's picture, and in the right shape it might.",
    "gap_thread": "A thread of red cotton snagged on the picket runs through this gap, as if someone small once dragged something heavy through it. You cannot follow. Your companion, if it were small and quick, could.",
    "gap_corner": "A gap by the corner post, half-hidden in grass. On the far side you can see a little worn path, no wider than a rabbit.",
}

# ── hand-placed props: the landing, the gaps' mouths, things to look at ──────────────────────────────
SPECIAL = []
for g in GAPS:
    SPECIAL.append(prop("worn_" + g["id"], "gap_worn", g["mouth"], WHITE, "a gap in the fence", GAP_LORE[g["id"]], tags=["fence", "small", "odd"]))
# the clue at the thimble gap: red cotton from the mouth, and its reel a little way off
SPECIAL.append(prop("thread_trail", "red_thread", (THIMBLE["mouth"][0] + 4, FENCE_Y + 18), WHITE, "a trail of red cotton",
                    "Red cotton, snagged on a picket and trailing out across the dust. It is not quite the colour of anything else in the garden.", tags=["thread", "made"]))
SPECIAL.append(prop("cotton_reel", "cotton_reel", (THIMBLE["mouth"][0] - 74, FENCE_Y + 84), WHITE, "a cotton reel",
                    "A cotton reel, standing on end like a tower, wound with red. It has been unwinding for a long time, and the loose end leads off to the fence.",
                    tags=["thread", "made", "round"], solid=True, radius=11))
SPECIAL += [
    prop("landing_flag_1", "flagstone", (0, 1030), WHITE, "a flagstone"),
    prop("landing_flag_2", "flagstone", (24, 960), WHITE, "a flagstone"),
    prop("landing_flag_3", "flagstone", (-6, 860), WHITE, "a flagstone"),
    prop("landing_flag_4", "flagstone", (30, 770), WHITE, "a flagstone"),
    prop("landing_peg", "clothes_peg", (-250, 1010), WHITE, "a clothes-peg",
         "A wooden clothes-peg, dropped from a line you can't see for the height of the stalks. It would make a fine bench, if you could climb it.", tags=["made", "wood"]),
    prop("lost_button", "lost_button", (-980, 790), WHITE, "a button as big as a trampoline",
         "A button the size of a trampoline, four holes and a loop of red cotton still through two of them. Somebody's coat has been one button short since spring.",
         tags=["made", "round"]),
    prop("watering_can", "watering_can", (900, -90), WHITE, "a watering can",
         "A copper watering can, green at the seams. Its spout is a tunnel and its rose a cloud of tiny sunken stars. It still smells of rain.", tags=["made", "metal"], solid=True, radius=20),
    prop("coiled_hose", "coiled_hose", (1060, 200), WHITE, "a coiled garden hose",
         "A garden hose, coiled like a sleeping serpent. It is warm from the sun, and full of a faint, patient sound that is only water waiting.", tags=["made", "round"], solid=True, radius=26),
    prop("tipped_pot", "tipped_pot", (1250, 380), WHITE, "a tipped flowerpot",
         "A terracotta pot, lying on its side with its mouth full of shade: a cave, with a floor of spilled earth. Something has been living in it and has just gone out.", tags=["made", "earth"], solid=True, radius=22),
    prop("snail_shell", "snail_shell", (-1150, 120), WHITE, "an empty snail shell",
         "An empty snail shell, banded in tawny stripes and large as a boulder. Its owner has long since moved on to a bigger house.", tags=["round", "old"], solid=True, radius=14),
    prop("seed_packet", "seed_packet", (1180, 850), WHITE, "a seed packet",
         "A seed packet leaning on a stone, its painted flower faded to a rumour. The picture shows something far larger than you've ever seen grow here. Perhaps it is the sunflowers.", tags=["made", "paper"]),
    prop("bottle_cap", "bottle_cap", (-640, 640), WHITE, "a bottle top",
         "A bottle top, upside down and full of rain: a round pool a hundred ants could bathe in. A leaf is going round on it, very slowly.", tags=["made", "watery"]),
    prop("dew_1", "dewdrop", (-720, -110), WHITE, "a bead of dew",
         "A bead of dew, big as a beehive, with the whole garden upside down in it. You are in there too, very small.", tags=["watery", "shiny"]),
    prop("dew_2", "dewdrop", (480, 320), WHITE, "a bead of dew",
         "Dew, held in a hollow of a leaf. It wobbles when you step near and the sky wobbles with it.", tags=["watery", "shiny"]),
    prop("dew_3", "dewdrop", (-300, -430), WHITE, "a bead of dew", "A cold, clear bead. Everything in it is the wrong way up and quite beautiful.", tags=["watery", "shiny"]),
    prop("saucer_dew", "dewdrop", (-150, 252), WHITE, "a drop on the saucer rim",
         "Cold tea, a lake of it, in a cup larger than a barn, and a saucer you could hold a feast on. It smells of bergamot and of someone who sat here once and forgot to finish.", tags=["watery", "made"]),
    prop("teacup", "teacup", TEACUP, WHITE, "a teacup"),
    # LIVING IN THIMBLEWICK: the teaspoon lying across the saucer (the kit's lamp state: a stir is shared, and settles)
    prop("tw_teaspoon", "tw_teaspoon", (TEACUP[0] + 4, TEACUP[1] + 150), WHITE, "a teaspoon",
         "A teaspoon as long as a rowing boat, lying across the saucer where somebody put it down. There is still a "
         "drop of tea in the bowl. Lean on it and it would go round.", tags=["made", "metal", "shiny"]),
]

placed = [(p["position"][0], p["position"][1], 24) for p in SPECIAL if p["type"] != "teacup"]
for lm in LANDMARKS:
    placed.append((lm["position"][0], lm["position"][1], 70))
for g in GAPS:
    placed.append((g["mouth"][0], g["mouth"][1], 70))
PATH_PTS = [(0, 960), (-30, 780), (-110, 560), (-230, 340), (-330, 100), (-380, -150), (-300, -420), (-150, -640)]


def _seg_dist(p, a, b):
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - ay) * dy) / max(1e-9, dx * dx + dy * dy)))
    return math.hypot(p[0] - (ax + dx * t), p[1] - (ay + dy * t))


def clear(x, y, r, strip=False):
    if not (BOUNDS_MIN[0] + 140 <= x <= BOUNDS_MAX[0] - 140 and BOUNDS_MIN[1] + 140 <= y <= BOUNDS_MAX[1] - 140):
        return False
    if abs(y - FENCE_Y) < 60 + r:
        return False                                      # the fence line and a clear lane either side of it
    if math.hypot(x - PLAYER_SPAWN[0], y - PLAYER_SPAWN[1]) < 200:
        return False
    if any(math.hypot(x - pd["center"][0], y - pd["center"][1]) < pd["radius"] * 1.3 + 16 + r for pd in PONDS):
        return False
    if any(_seg_dist((x, y), a, b) < 26 + r for a, b in zip(PATH_PTS[:-1], PATH_PTS[1:])):
        return False                                      # the garden path stays open
    # the strip behind the fence keeps a corridor from each gap's inside to its cache
    if y < FENCE_Y:
        for g in GAPS:
            if _seg_dist((x, y), g["inside"], g["cache"]) < 70 + r:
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


def trees(region, n, kind, r=26):
    for x, y in scatter(region, n, r):
        TREES.append([x, y, kind])


def props(region, n, type, label, r=18, solid=None, radius=None):
    for i, (x, y) in enumerate(scatter(region, n, r)):
        PROPS.append(prop("%s_%s_%d" % (region, type, i), type, (x, y), WHITE, label, solid=solid, radius=radius))


# the fence itself: one picket per 12 px, a few missing (the gaps)
gap_xs = {g["mouth"][0] for g in GAPS}
x = PICKET_X0
FENCE = []
while x <= -PICKET_X0:
    if x not in gap_xs:
        FENCE.append([x, FENCE_Y, "picket"])
    x += PICKET_DX
TREES += FENCE

# Far Side: the lane behind the fence, sealed by it: long grass and a few flowers, a few things lying about
trees("far_side", 70, "grass", 22)
trees("far_side", 14, "daisy", 24)
trees("far_side", 8, "clover", 24)
trees("far_side", 6, "bluebell", 22)
props("far_side", 10, "flagstone", "a flagstone")
props("far_side", 4, "bottle_cap", "a bottle top")
props("far_side", 6, "dewdrop", "a bead of dew")
# Clover Commons: a village of umbrellas
trees("clover_commons", 40, "clover", 30)
trees("clover_commons", 22, "grass", 22)
trees("clover_commons", 9, "daisy", 24)
trees("clover_commons", 8, "bluebell", 22)
trees("clover_commons", 4, "foxglove", 22)
props("clover_commons", 8, "dewdrop", "a bead of dew")
props("clover_commons", 3, "snail_shell", "an empty snail shell", solid=True, radius=14)
# Dew Run: the tall flowers, a long avenue of them
trees("dew_run", 16, "daisy", 24)
trees("dew_run", 14, "poppy", 24)
trees("dew_run", 14, "cosmos", 24)
trees("dew_run", 9, "dandelion", 24)
trees("dew_run", 9, "foxglove", 22)
trees("dew_run", 14, "grass", 22)
trees("dew_run", 8, "clover", 28)
props("dew_run", 5, "dewdrop", "a bead of dew")
# Hose Works: sun on the east side, sunflowers (landmarks), the big made things
trees("hose_works", 14, "poppy", 24)
trees("hose_works", 12, "cosmos", 24)
trees("hose_works", 9, "dandelion", 24)
trees("hose_works", 9, "foxglove", 22)
trees("hose_works", 18, "grass", 22)
trees("hose_works", 8, "daisy", 24)
props("hose_works", 4, "clothes_peg", "a clothes-peg", r=22)
# Teacup Green: open lawn round the cup, with a few flowers and clover umbrellas
trees("teacup_green", 11, "grass", 22)
trees("teacup_green", 10, "clover", 28)
trees("teacup_green", 7, "daisy", 24)
trees("teacup_green", 7, "bluebell", 22)
props("teacup_green", 5, "dewdrop", "a bead of dew")
# Button Meadow, the Doorstep, Peg Corner
trees("button_meadow", 13, "dandelion", 24)
trees("button_meadow", 13, "daisy", 24)
trees("button_meadow", 16, "clover", 28)
trees("button_meadow", 20, "grass", 22)
trees("button_meadow", 8, "poppy", 24)
props("button_meadow", 4, "snail_shell", "an empty snail shell", solid=True, radius=14)
props("button_meadow", 4, "clothes_peg", "a clothes-peg", r=22)
trees("doorstep", 10, "grass", 22)
trees("doorstep", 9, "daisy", 24)
trees("doorstep", 7, "bluebell", 22)
trees("doorstep", 6, "clover", 28)
props("doorstep", 3, "dewdrop", "a bead of dew")
trees("peg_corner", 9, "foxglove", 22)
trees("peg_corner", 11, "bluebell", 22)
trees("peg_corner", 18, "grass", 22)
trees("peg_corner", 11, "cosmos", 24)
trees("peg_corner", 11, "clover", 28)
props("peg_corner", 4, "bottle_cap", "a bottle top")
props("peg_corner", 4, "dewdrop", "a bead of dew")

ALL_PROPS = SPECIAL + PROPS

# ══ THE PICNIC (docs/worlds/thimblewick.md, "The picnic") ════════════════════════════════════════════════════════════
# Somebody's handkerchief has come down flat on Teacup Green, just east of the cup, with a clover leaf standing behind
# it, and somebody has set out a picnic on it at your size: a crumb of cake as big as a hay bale, a green bottle top
# brimming with elderflower cordial, and a doll's teacup for whoever sits down. Four places round the edge (the kit's
# seats); ants carry the crumbs off to a nest in the grass. Laid out AFTER the seeded scatter (so nothing else in the
# garden moves): whatever the scatter put on the cloth, in its way or just south of it (a stalk there would rise
# straight up over it) is cleared.
PICNIC_C = (335, 186)
HANKY_W, HANKY_H = 136, 80                 # the sprite; props sit with their feet 8 px below their point
PICNIC_RECT = (PICNIC_C[0] - 64, PICNIC_C[1] - 36, 128, 72)
PICNIC_CREST = (315, 120)                  # the clover leaf standing behind it, kept
PICNIC_NEST = (432, 236)
PICNIC_CRUMB = (318, 190)


def _in_clear(x, y, grow):
    x0, y0, w, h = PICNIC_RECT
    return x0 - grow <= x <= x0 + w + grow and y0 - grow <= y <= y0 + h + grow


def _over_cloth(x, y):
    """A stalk standing just south of the cloth would rise straight up over it (and whoever sits on its far side)."""
    x0, y0, w, h = PICNIC_RECT
    return x0 - 30 <= x <= x0 + w + 30 and y0 + h <= y <= y0 + h + 150


TREES[:] = [t for t in TREES if (t[0], t[1]) == PICNIC_CREST or not (_in_clear(t[0], t[1], 26) or _over_cloth(t[0], t[1]))]
TREES[:] = [t for t in TREES if math.hypot(t[0] - PICNIC_NEST[0], t[1] - PICNIC_NEST[1]) > 22]
ALL_PROPS[:] = [p for p in ALL_PROPS if not _in_clear(p["position"][0], p["position"][1], 20)]
PICNIC_PROPS = [
    prop("tw_picnic_hanky", "tw_hanky", (PICNIC_C[0], PICNIC_C[1] + HANKY_H // 2 - 8 - 5), WHITE, "a handkerchief",
         "Somebody's handkerchief, come down off the line and lying flat on the lawn like a field of snow, with a blue "
         "border and a forget-me-not stitched in one corner. Somebody small has set out a picnic on it.", tags=["made", "soft"]),
    prop("tw_picnic_crumb", "tw_crumb", (PICNIC_CRUMB[0], PICNIC_CRUMB[1] + 1), WHITE, "a crumb of cake",
         "A crumb of cake as big as a hay bale, golden and full of holes, smelling of butter. Somebody has been at it "
         "already: the ants.", tags=["food", "sweet"]),
    prop("tw_picnic_cordial", "tw_cordial_cap", (356, 185), WHITE, "a bottle top of cordial",
         "A green bottle top filled to the brim with elderflower cordial, gold and still. Enough for everyone, many "
         "times over.", tags=["made", "watery", "sweet"]),
    prop("tw_picnic_nest", "tw_anthill", PICNIC_NEST, WHITE, "an ants' nest",
         "A little mound of fine sifted earth with a doorway in the top. Every ant that goes in is carrying something.",
         tags=["earth", "small"]),
]
ALL_PROPS += PICNIC_PROPS
PICNIC_SEATS = [
    {"id": "tw_picnic_w", "at": [PICNIC_C[0] - 50, PICNIC_C[1] + 2], "face": [1, 0], "off": [PICNIC_C[0] - 76, PICNIC_C[1] + 4]},
    {"id": "tw_picnic_e", "at": [PICNIC_C[0] + 50, PICNIC_C[1] + 2], "face": [-1, 0], "off": [PICNIC_C[0] + 76, PICNIC_C[1] + 4]},
    {"id": "tw_picnic_n", "at": [PICNIC_C[0] + 4, PICNIC_C[1] - 24], "face": [0, 1], "off": [PICNIC_C[0] + 30, PICNIC_C[1] - 46]},
    {"id": "tw_picnic_s", "at": [PICNIC_C[0] - 4, PICNIC_C[1] + 26], "face": [0, -1], "off": [PICNIC_C[0] - 4, PICNIC_C[1] + 50]},
]

# ══ LIVING IN THIMBLEWICK (docs/worlds/thimblewick.md) ═══════════════════════════════════════════════════════
# The garden belongs to a house you never see. Its everyday things are giant to you, and they keep arriving: things
# drop over the fence, the tea in the cup goes on being stirred, the gardener comes round with the watering can, the
# dandelions go to seed. Four pieces, all from what the game already does: the secret's own fetch (FetchTrip), the
# kit's lamp state (for the spoon), pickups, seats, the shared clock (DayClock), the world director
# (mechanics/worlds/thimblewick.gd) over the pure TwGarden, and one server hook (Server.Worlds.Thimblewick).

WORLD_ITEMS = [
    {"id": 1380, "key": "tw_sequin", "name": "Sequin", "category": "trinket", "color": [0.96, 0.78, 0.26], "sell": 2},
    {"id": 1381, "key": "tw_needle", "name": "Sewing Needle", "category": "trinket", "color": [0.80, 0.84, 0.90], "sell": 2},
    {"id": 1382, "key": "tw_safety_pin", "name": "Safety Pin", "category": "trinket", "color": [0.82, 0.84, 0.88], "sell": 2},
    {"id": 1383, "key": "tw_marble", "name": "Glass Marble", "category": "trinket", "color": [0.32, 0.64, 0.72], "sell": 2},
    {"id": 1384, "key": "tw_doll_cup", "name": "Doll's Teacup", "category": "trinket", "color": [0.96, 0.92, 0.94], "sell": 2},
    {"id": 1385, "key": "tw_brass_key", "name": "Little Brass Key", "category": "trinket", "color": [0.86, 0.66, 0.22], "sell": 2},
    {"id": 1386, "key": "tw_ribbon", "name": "Curl of Ribbon", "category": "trinket", "color": [0.96, 0.56, 0.72], "sell": 2},
    {"id": 1387, "key": "tw_clock", "name": "Dandelion Clock", "category": "material", "color": [0.96, 0.97, 1.0], "sell": 1,
     "pickup": "a dandelion clock"},
]


def picture(rows):
    """An ASCII picture (# = a tea leaf) as points in grid cells, centred on (0, 0)."""
    pts = []
    h = len(rows)
    w = max(len(r) for r in rows)
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch == "#":
                pts.append([round(i - (w - 1) / 2, 1), round(j - (h - 1) / 2, 1)])
    return pts


# 1. OVER THE FENCE: each UTC day something from the house comes over the fence by one of the four ordinary gaps (never
# the thimble's). Only a rabbit-shaped companion can fetch it; it brings it back like any find and sets it at your feet.
# Take it: 3 coins and the thing itself, once a day (the server checks the day's gap and thing, and that you are by it).
LOST_GAPS = ["gap_roots", "gap_hollow", "gap_stoop", "gap_corner"]
GAP_NAMES = {
    "gap_roots": "the old gap at the far west end of the fence",
    "gap_hollow": "the gap between the two leaning pickets, west of the middle",
    "gap_stoop": "the gap where a picket fell, north of the garden path",
    "gap_corner": "the corner gap, far to the east",
}
THINGS = [
    {"key": "tw_sequin", "label": "a sequin", "lore": "A sequin as wide as a shield, gold on one side and silver on the other. It came off something that went to a party.",
     "drop": "It comes back through the gap with a gold sequin held up like a shield, and sets it at your feet, very pleased.",
     "picture": ["..###..", ".#...#.", "#..#..#", ".#...#.", "..###.."]},
    {"key": "tw_needle", "label": "a sewing needle", "lore": "A sewing needle, long as a lance. Its eye is big enough to climb through, and a whisker of red cotton is still in it.",
     "drop": "It brings back a needle, carried crossways very carefully, and lays it down point away from you.",
     "picture": ["......##", ".....#.#", "....##..", "...#....", "..#.....", ".#......", "#......."]},
    {"key": "tw_safety_pin", "label": "a safety pin", "lore": "A safety pin, shut tight. Something was pinned with it once, and came loose, and went on without it.",
     "drop": "It trots out with a safety pin, shut, swinging from its mouth, and drops it at your feet with a clink.",
     "picture": ["#########", "#.......#", ".########"]},
    {"key": "tw_marble", "label": "a glass marble", "lore": "A glass marble with an orange twist in it. The whole garden is curved in it, and you, very small.",
     "drop": "It comes back rolling a glass marble in front of it with its nose, all the way to you.",
     "picture": ["..##..", ".#..#.", "#.##.#", "#.##.#", ".#..#.", "..##.."]},
    {"key": "tw_doll_cup", "label": "a doll's teacup", "lore": "A doll's teacup, pink-banded, with a handle. At your size it is simply a teacup, which feels like coming home.",
     "drop": "It brings back a doll's teacup, carried by the handle, and sets it down without spilling a thing.",
     "picture": ["#####..", "#...###", "#...#.#", "#...###", ".###..."]},
    {"key": "tw_brass_key", "label": "a little brass key", "lore": "A little brass key, the sort that winds a clock or opens a diary. Somebody in the house is looking for it.",
     "drop": "It comes back with a little brass key and sits on it until you look.",
     "picture": [".##......", "#..######", ".##...#.#"]},
    {"key": "tw_ribbon", "label": "a curl of ribbon", "lore": "A curl of pink ribbon, untied from a parcel. It is still curly from being wound round something.",
     "drop": "It comes out trailing a pink ribbon behind it like a banner, and lets it fall in loops at your feet.",
     "picture": ["#...#...#", ".#.#.#.#.", "..#...#.."]},
]
assert len(THINGS) == 7
gap_by_id = {g["id"]: g for g in GAPS}
LOST = {
    "gaps": LOST_GAPS, "gap_names": GAP_NAMES, "things": THINGS,
    "salt_gap": 1381, "salt_thing": 1387,
    "coins": 3, "reach": 900.0, "take_reach": 60.0, "notice": 520.0,
    "lines": {
        "near": "Your companion's nose is going. Something has come over the fence near here today, something from the house.",
        "near_far": "Your companion keeps looking along the fence. Something has come over it today, somewhere along there.",
        "given": "You take it. %d coins, and a thing from the house to keep.",
        "already": "You've had today's. Tomorrow something else will come over the fence.",
        "far": "Walk over to it to take it.",
        "lying": "It lies where your companion set it down, waiting for you.",
    },
}

# 2. THE TEASPOON AND THE LEAVES: the spoon on the saucer is the kit's lamp state (one person's stir is everyone's,
# and it settles back). Stirred, the tea goes round, slowing; then the leaves settle into a picture of today's thing,
# lying toward today's gap; then over the last half minute they drift loose again. Sit on the saucer's edge to read them.
TEA_SEATS = []
for k, ang in enumerate([180, 225, 270, 315, 0, 135]):
    a = math.radians(ang)
    r = 142
    at = [round(TEACUP[0] + math.cos(a) * r), round(TEACUP[1] + math.sin(a) * r)]
    off = [round(TEACUP[0] + math.cos(a) * (r + 20)), round(TEACUP[1] + math.sin(a) * (r + 20))]
    if ang == 0:
        off = [TEACUP[0] + 148, TEACUP[1] + 34]      # (under the cup's handle: out from beside its foot)
    face = [round(-math.cos(a), 2), round(-math.sin(a), 2)]
    TEA_SEATS.append({"id": "tw_saucer_%d" % k, "at": at, "face": face, "off": off})
TEA = {
    "spoon": "tw_teaspoon", "center": list(TEACUP), "radius": 86.0, "leaves": 30, "cell": 10.0, "offset": 26.0,
    "warm_seconds": 150, "spin_seconds": 9.0, "spin": 2.6, "settle_from": 11.0, "settle_to": 26.0, "loosen": 30.0,
    "seats": [s["id"] for s in TEA_SEATS], "watch": 240.0,
    "lines": {
        "stir": "You lean on the spoon and walk it round. The tea goes round with it, slow and heavy, and the leaves with it.",
        "settling": "The leaves are settling. Sit on the saucer's edge and you could read them.",
        "read": "The leaves have settled into %s, lying toward the fence: %s.",
        "read_again": "%s, still, lying toward %s.",
        "loose": "The leaves are drifting about. Somebody would have to stir it first.",
        "companion": "Your companion puts its front paws on the rim and peers in.",
    },
}

# 3. THE WATERING: every ten minutes on the shared clock, the gardener nobody sees comes round with the can and waters
# one bed of the garden (which, from the clock: everyone sees the same rain at the same moment). First the can's
# shadow, then great drops for forty seconds, then drips off every leaf. Under a clover leaf you keep dry. (Only beds
# with clover in them get watered: the Hose Works, all metal and sun, has none to shelter under.)
SHOWER_BEDS = [
    {"id": "clover_commons", "name": "Clover Commons", "rect": [-1500, -620, 900, 760]},
    {"id": "dew_run", "name": "the Dew Run", "rect": [-500, -620, 1000, 460]},
    {"id": "button_meadow", "name": "Button Meadow", "rect": [-1500, 260, 900, 840]},
    {"id": "doorstep", "name": "the Doorstep", "rect": [-500, 560, 1000, 560]},
    {"id": "peg_corner", "name": "Peg Corner", "rect": [600, 260, 900, 840]},
]
SHOWER = {
    "period_s": 600, "start_s": 150, "shadow_s": 7.0, "rain_s": 40.0, "drip_s": 30.0, "salt": 1383,
    "beds": SHOWER_BEDS, "shelter": 22.0, "drops": 90, "fall": 0.55,
    "lines": {
        "shadow": "A great shadow slides over the flowers, and the air smells of rain. Somebody is coming round with the can.",
        "rain": "Rain! Drops as big as your head, and every one of them a splash. Under a clover leaf you'd keep dry.",
        "shelter": "You duck under a clover leaf. The rain drums on it.",
        "together": "Someone else is under here with you. The rain drums on the leaf over both of you.",
        "wet": "You're soaked through, and it's warm, and it doesn't matter at all.",
        "after": "It stops as suddenly as it started. Every leaf is dripping and the whole bed glitters.",
        "companion_shake": "Your companion shakes itself off, all over you.",
    },
}

# 4. DANDELION CLOCKS: the dandelions have gone to seed, and clocks lie in the grass under them (pickups, back for
# everyone after ten minutes). With one in your bag, Use says Blow: the server takes it and tells the whole garden, and
# everyone sees your seeds lift and sail away on the breeze. Your companion goes bounding after them.
DANDELIONS = [t for t in TREES if t[2] == "dandelion"]
random.shuffle(DANDELIONS)
PICKUPS = []
for k, t in enumerate(DANDELIONS[:14]):
    PICKUPS.append({"id": "tw_clock_%d" % k, "kind": "tw_clock", "position": [t[0] + 18, t[1] + 8], "regrow_seconds": 600})
WISHES = {
    "item": "tw_clock", "gap_ms": 3000, "seeds": 22, "drift_s": 16.0, "wind": [1.0, -0.3], "speed": 24.0,
    "lines": {
        "first": "You fill your lungs and blow. The seeds go up all at once, every one of them a wish, and the breeze takes them over the flowers.",
        "again": ["Off they go, over the stalks.", "The seeds lift and turn and sail away.", "Whatever you wished, it's on its way."],
        "need": "You'd need a dandelion clock. They lie in the grass under the dandelions that have gone to seed.",
        "friend": "Somebody's wish goes sailing over.",
        "companion": "Your companion watches the seeds go, ears up, leaning after them as if it might jump.",
    },
}

# 5. THE PICNIC: four places on the handkerchief. Sat there, your companion settles beside you, a doll's teacup of
# cordial is in your hands, and the ants carry crumbs off to their nest (one line always; another for each more of
# you, since more of you drop more crumbs). Better together, worked out on every screen from who is drawn sat there,
# so nothing new is sent: when somebody sits down with you, you both lift your cups (a clink); and after a little
# while together the leaves at the bottom of your cups make one picture between you (TwGarden.picnic_reading: the
# day and who's there, so it's the same on both screens). Alone, they make nothing much.
PICNIC = {
    "center": list(PICNIC_C), "seats": [s["id"] for s in PICNIC_SEATS], "crumb": list(PICNIC_CRUMB),
    "nest": list(PICNIC_NEST), "near": 460.0,
    "ants": {"per_line": 9, "speed": 8.0, "lines_max": 3},
    "cup": {"china": [0.97, 0.95, 0.96], "band": [0.94, 0.56, 0.70], "drink": [0.92, 0.84, 0.46]},
    "toast_s": 1.6, "read_after": 7.0, "salt": 1393, "watch_every": 22.0,
    "readings": [
        "a little boat with two in it. Somewhere to go together, then.",
        "two birds on one twig, and neither in a hurry to fly.",
        "a key and a door. Something will open for you both.",
        "a ladder leaning on the fence. A long look over it, one day.",
        "a teapot. There is more where this came from.",
        "two paths meeting at a gate. You'll be glad you came this way.",
        "a sunflower, turned toward you both. A long afternoon.",
        "a snail, taking its time. So should you.",
    ],
    "lines": {
        "sit": "You sit down on the handkerchief. Somebody has set out a picnic: a crumb of cake as big as a hay bale, a bottle top of cordial, and a doll's teacup to drink it from.",
        "alone": "There are a few leaves at the bottom of your cup, but they don't make anything much. Tea leaves like company.",
        "together": "You both look into your cups. The leaves at the bottom have made one picture between them: %s",
        "toast": "Somebody sits down with you. You both lift your cups.",
        "join": "You sit down with them, and you both lift your cups.",
        "ants": "A line of ants has found the crumb. They're carrying it off, a piece at a time, to a nest in the grass.",
        "ants_more": "More of you, more crumbs: another line of ants has started.",
        "companion": "Your companion settles beside you and watches the ants go by, very seriously.",
        "watering": "Over in %s the watering is going by. You can hear it from here, and you're dry.",
    },
}

# 6. SOUNDS FOR THE GARDEN (gates-of-elyra/tools/gen_thimblewick_sounds.py; F major pentatonic, the waltz's key). Each
# plays once, positionally where it happens, at the Sound slider's level, and only on events every screen already
# has: a stir (the lamp state), the watering (the clock), a wish (the server's `blown`), your own companion at the
# fence, a passing bee (yours alone), sitting down together at the picnic (who's drawn sat), and the house's far-off
# everyday sounds (one at most every slot of the shared clock, so everyone in the garden hears the same door). `db` is
# set from each file's measured loudness so they all sit well under the music (-16 LUFS files played at -22 dB).
A = "res://assets/audio/tw_%s_%d.ogg"
SOUNDS = {
    "max_distance": 640.0,
    "spoon": {"files": [A % ("spoon", i) for i in range(3)], "db": -26.0, "again": [1.4, 3.3]},
    "drop": {"files": [A % ("drop", i) for i in range(4)], "db": -32.0, "every": [0.2, 0.55]},
    "leaf": {"files": [A % ("leaf", i) for i in range(3)], "db": -28.0, "every": [0.16, 0.4]},
    "seeds": {"files": [A % ("seeds", i) for i in range(2)], "db": -21.0},
    "rustle": {"files": [A % ("rustle", i) for i in range(2)], "db": -28.0},
    "bee": {"files": [A % ("bee", i) for i in range(2)], "db": -38.0, "every": [45.0, 110.0], "span": 300.0, "seconds": 3.4},
    "clink": {"files": [A % ("clink", i) for i in range(2)], "db": -26.0},
    "house": {"files": [A % ("house", i) for i in range(4)], "db": [-28.0, -33.0, -36.0, -39.0],
              "period_s": 80, "chance": 0.55, "salt": 1391, "kinds": 4},
}

# THE LONG GRASS: the whole Far Side, behind the fence, is long grass, the same grass the rustle shivers when your
# companion is back there (FetchFx): one shader over one quad (assets/tw_long_grass.gdshader), drawn over the flat
# layer, under everything standing. `rect` is where the blades are rooted ([x, y, w, h]: the back row on the north
# edge, the front row just behind the pickets).
LONG_GRASS = {
    "rect": [BOUNDS_MIN[0], BOUNDS_MIN[1], BOUNDS_MAX[0] - BOUNDS_MIN[0], FENCE_Y - 4 - BOUNDS_MIN[1]],
    "light": [0.34, 0.62, 0.22], "dark": [0.20, 0.46, 0.18],
    "spacing": 4.4, "row_step": 5.0, "height": [24.0, 40.0], "sway": 1.6, "wind": 1.2,
}

LIFE = {"lost": LOST, "tea": TEA, "shower": SHOWER, "wishes": WISHES, "picnic": PICNIC, "sounds": SOUNDS,
        "long_grass": LONG_GRASS}
HANGOUT = {
    "lamps": {
        "types": ["tw_teaspoon"], "reach": 46, "notice": 0, "warm_seconds": TEA["warm_seconds"],
        "label": "a teaspoon", "verb": "Stir", "icon": "tw_teaspoon",
        "lines": {"first": TEA["lines"]["stir"], "lit": [TEA["lines"]["stir"]],
                  "warm": "You give it another turn. The tea goes round again.", "far": "Walk up to the spoon to stir."},
    },
}
SIT_LINES = ["You sit on the saucer's edge with your feet over the tea.", "You sit on the rim of the saucer. The china is warm from the sun."]

# ── the world's own ART OVERRIDE (deep-merged over data/art.json by ArtStyle.load_style) ─────────────
S = "res://assets/sprites/"


def ramp(*rows):
    return [list(r) for r in rows]


def tree_variants(names):
    return [{"trunk": S + "tw_%s_trunk.png" % n, "canopy": S + "tw_%s_canopy.png" % n} for n in names]


def sprite_variants(names):
    return [{"sprite": S + "tw_%s.png" % n} for n in names]


PICKET_NAMES = ["picket_plain_0", "picket_plain_1", "picket_plain_0", "picket_plain_1", "picket_chip_2", "picket_knot_3", "picket_lean_4", "picket_moss_5"]
GRASS_NAMES = ["grass0", "grass1", "grass2"]
CLOVER_NAMES = ["clover0", "clover0", "clover1"]
PROP_TYPES = ["gap_worn", "red_thread", "cotton_reel", "flagstone", "clothes_peg", "lost_button", "watering_can", "coiled_hose",
              "tipped_pot", "snail_shell", "seed_packet", "bottle_cap", "dewdrop", "tw_teaspoon",
              "tw_hanky", "tw_crumb", "tw_cordial_cap", "tw_anthill"]


def flower(name, sway=0.3):
    return {"render": "sprite", "sway": sway, "variants": tree_variants([name])}


ART = {
    # a late afternoon: saturated greens, honey light, long soft shadows
    "palette": {
        "ground_top": [0.52, 0.68, 0.30], "ground_bottom": [0.40, 0.56, 0.24],
        "foliage_dark": [0.12, 0.30, 0.14], "foliage_mid": [0.28, 0.56, 0.22], "foliage_light": [0.60, 0.80, 0.34],
        "bark": [0.40, 0.30, 0.20], "water": [0.52, 0.32, 0.14], "rim": [1.0, 0.92, 0.66],
        "shadow": [0.16, 0.10, 0.04], "grass": [0.34, 0.54, 0.20], "water_rim": [0.98, 0.84, 0.54, 0.8],
    },
    "light": {"shadow_alpha": 0.26, "rim_strength": 0.3},
    "entities": {
        "portal": {"frame_tint": [0.86, 0.92, 0.64]},
        "ground": {
            "render": "pixel", "terrain": S + "tw_terrain.png", "tile": 128,
            "details": S + "tw_details.png", "details_index": "res://data/tw_details.json",
            "shade": 0.20,
            "ramps": {
                "grass": ramp((0.22, 0.42, 0.16), (0.30, 0.54, 0.20), (0.38, 0.62, 0.24), (0.66, 0.80, 0.34)),
                "lush": ramp((0.14, 0.34, 0.16), (0.20, 0.46, 0.20), (0.27, 0.54, 0.24), (0.46, 0.74, 0.34)),
                "meadow": ramp((0.28, 0.46, 0.16), (0.38, 0.58, 0.20), (0.46, 0.66, 0.24), (0.74, 0.84, 0.36)),
                "dirt": ramp((0.24, 0.15, 0.09), (0.34, 0.22, 0.13), (0.42, 0.28, 0.17), (0.64, 0.48, 0.30)),
                "sand": ramp((0.52, 0.46, 0.38), (0.64, 0.58, 0.48), (0.72, 0.66, 0.56), (0.88, 0.82, 0.70)),
                "path": ramp((0.44, 0.38, 0.30), (0.56, 0.49, 0.38), (0.62, 0.55, 0.43), (0.78, 0.70, 0.56)),
                "worn": ramp((0.30, 0.42, 0.18), (0.38, 0.50, 0.22), (0.44, 0.56, 0.26), (0.62, 0.72, 0.34)),
            },
            "accents": [[1.0, 0.90, 0.30], [1.0, 1.0, 1.0], [0.96, 0.52, 0.62], [0.62, 0.62, 1.0]],
            "patches": {"lush": {"scale": 0.004, "threshold": 0.54}, "meadow": {"scale": 0.0055, "threshold": 0.60},
                        "dirt": {"scale": 0.006, "threshold": 0.84}},
            "clump": {"scale": 0.010, "dark": 0.34, "light": 0.66},
            "scatter": {
                "density": 0.9,
                "open": [
                    {"names": ["grassblade_a", "grassblade_b"], "weight": 26, "count": [1, 4], "sway": 0.4},
                    {"names": ["cloverleaf"], "weight": 18, "count": [1, 3]},
                    {"names": ["buttercup"], "weight": 8, "count": [1, 3]},
                    {"names": ["petal_white", "petal_pink"], "weight": 9, "count": [1, 3]},
                    {"names": ["seed", "crumb"], "weight": 8, "count": [1, 3]},
                    {"names": ["pebble_a", "acorncap"], "weight": 4},
                    {"names": ["twig"], "weight": 5},
                ],
                "under_trees": {"names": ["twig", "crumb"], "ring": ["petal_white", "petal_pink"]},
                "path_edge": ["pebble_a"],
                "reeds": ["grassblade_b"],
                "lilies": ["tealeaf"],
            },
        },
        "understory": {"render": "sprite", "prefix": S + "tw_understory_", "types": ["bush_a", "bush_b", "stump"], "density": 0.6},
        # a garden that hums: butterflies and petals on the breeze, a little pollen, no fireflies in daylight
        "ambient_life": {
            "butterflies": {"count": 12, "colors": [[1.0, 0.86, 0.3], [1.0, 1.0, 0.9], [0.96, 0.62, 0.3], [0.6, 0.8, 1.0], [0.98, 0.56, 0.70]]},
            "fireflies": {"count": 0}, "clouds": {"count": 4, "alpha": 0.07, "speed": 8},
            "leaves": {"rate": 0.7, "colors": [[1.0, 0.82, 0.88], [1.0, 1.0, 0.9], [1.0, 0.72, 0.5], [0.96, 0.9, 0.5]]},
        },
        # the border ring is long grass and clover; everything standing in the garden is a flower or a blade
        "tree": {"render": "sprite", "sway": 0.55, "variants": sprite_variants(GRASS_NAMES * 2) + tree_variants(CLOVER_NAMES)},
        "great_tree": {"render": "sprite", "sway": 0.2, "variants": tree_variants(["great_gold", "great_ember", "great_gold"])},
        "picket": {"render": "sprite", "sway": 0.0, "variants": sprite_variants(PICKET_NAMES)},
        "grass": {"render": "sprite", "sway": 0.6, "variants": sprite_variants(GRASS_NAMES)},
        "clover": {"render": "sprite", "sway": 0.25, "variants": tree_variants(CLOVER_NAMES)},
        "daisy": flower("daisy"), "poppy": flower("poppy"), "cosmos": flower("cosmos"), "dandelion": flower("dandelion"),
        "foxglove": flower("foxglove", 0.2), "bluebell": flower("bluebell", 0.25),
        "water": {"render": "sprite", "tile": S + "tw_tea.png", "world_tile": 64},
        "pool": {"render": "sprite", "tile": S + "tw_tea.png", "world_tile": 64},
        "river": {"render": "sprite", "tile": S + "tw_tea.png", "world_tile": 64},
        "props": {"extra_types": PROP_TYPES},
    },
    # a slow golden loop, honey to amber and back
    "daycycle": {"enabled": True, "period_sec": 420, "loop": True, "stops": [
        {"t": 0.0, "tint": [1.04, 0.99, 0.88], "vignette": [0.20, 0.10, 0.02], "vstrength": 0.30},
        {"t": 1.0, "tint": [1.07, 0.93, 0.78], "vignette": [0.24, 0.10, 0.02], "vstrength": 0.36},
    ]},
}

ATMOSPHERE = {
    "day_tint": [1.04, 0.99, 0.88],
    "vignette": {"strength": 0.30, "color": [0.20, 0.10, 0.02]},
    "wind": {"strength": 1.6, "speed": 0.8},
    "pollen": {"amount": 70, "color": [1.0, 0.92, 0.55]},
    "region_tint_alpha": 0.07,
    "grass": {"max": 0},
    "sparkles": {"count": 160, "colors": [[1.0, 0.96, 0.7], [1.0, 0.9, 0.55]]},
}

HEADER = ("THIMBLEWICK - a tiny cottage garden, seen at ant size. A walk-and-wonder world: clover leaves for "
          "umbrellas, a teacup for a pond, tall flowers standing like trees, and a long whitewashed picket fence (one "
          "tree-kind picket every 12 px along y=-700) with a lane behind it that only something small can reach. Eight "
          "regions: Far Side (behind the fence), Clover Commons, Dew Run, Hose Works, Teacup Green, Button Meadow, the "
          "Doorstep (where you arrive) and Peg Corner. It RE-SKINS ITSELF through its 'art' block (deep-merged over "
          "data/art.json): its own garden terrain + litter atlas, flower stalks as tree kinds (daisy, poppy, cosmos, "
          "dandelion, foxglove, bluebell, clover, grass, picket), tea for water, a golden afternoon. The fence gaps are "
          "missing pickets; see the 'secret' block (reveal type 'fetch'). Generated by tools/gen_thimblewick_world.py "
          "(art: gates-of-elyra/tools/gen_thimblewick.py) - edit that and re-run, don't hand-tune positions.")

SECRET_COMMENT = ("This world's one SECRET (docs/home-world-and-secrets-design.md, 'Thimblewick'). reveal.type 'fetch': in a "
                  "shape from reveal.species (a rabbit) the companion, sent with Go look, squeezes through the nearest of "
                  "reveal.gaps (mouth: outside the fence; inside: behind it; cache: where the finds lie), is gone a few seconds "
                  "and brings back the best entry of that gap's 'finds' whose min_bond the bond has reached (FetchTrip / "
                  "FetchDirector). The thimble is dropped at the PLAYER's feet wherever they stand, so the server honours a "
                  "claim anywhere in this world (radius covers it); 'position' is only where it comes from.")

ITEMS = {
    "pebble": {
        "type": "find_pebble", "color": [0.66, 0.62, 0.58], "label": "a pebble",
        "lore": "A pebble, round and grey and warm from the sun on the other side of the fence. For you it is a boulder. Your companion is enormously proud of it.",
        "drop": "It sets a pebble at your feet and looks up at you, shining. A good pebble. It would bring something finer, perhaps, if it knew you better.",
    },
    "acorn": {
        "type": "find_acorn", "color": [0.72, 0.50, 0.24], "label": "an acorn cup",
        "lore": "An acorn's little hat, big as a bathtub, with the pattern of the nut still printed in it. Someone's lunch, a season ago.",
        "drop": "It trots out dragging an acorn cup, and lays it down with great ceremony.",
    },
    "feather": {
        "type": "find_feather", "color": [0.84, 0.84, 0.88], "label": "a feather",
        "lore": "A feather as long as a canoe, soft and grey with a pale stripe, from a bird you have never once seen in this garden. It is much too light for something so big.",
        "drop": "It comes back with a long grey feather held high, like a banner.",
    },
    "bead": {
        "type": "find_bead", "color": [0.36, 0.60, 0.92], "label": "a glass bead",
        "lore": "A glass bead, blue as a swimming pool, with a bubble caught in its middle and the whole sky in its curve. It must have rolled off a necklace years ago.",
        "drop": "It rolls a blue glass bead out through the gap and nudges it to you, pleased.",
    },
    "button": {
        "type": "find_button", "color": [0.94, 0.88, 0.82], "label": "a button",
        "lore": "A pearly button, four holes and a few threads of red still in them. It belongs to the same coat as the one in the meadow, you'd bet. Something deeper in there might be worth more.",
        "drop": "It comes back carrying a button, red thread trailing from its holes. Closer. There is something else back there, and it knows it.",
    },
    "thimble": {
        "type": "thimble", "color": [0.84, 0.88, 0.94], "label": "a silver thimble",
        "lore": "A thimble: a little silver cup, dimpled all over, with a rim worn smooth by a lifetime of pushing needles. For you it is a bell tower. Someone has been missing it for a very long time.",
        "drop": "It is carrying something that gleams, held so carefully that it does not blink. Your companion sets down a silver thimble at your feet.",
    },
}

SECRET = {
    "id": "silver_thimble",
    "position": list(THIMBLE["cache"]),
    "radius": 4000.0,
    "prop": {"type": "thimble", "color": [0.84, 0.88, 0.94], "label": "a silver thimble", "tags": ["small", "made", "shiny", "old"]},
    "lore": ITEMS["thimble"]["lore"],
    "reveal": {
        "type": "fetch",
        "species": ["rabbit"],
        "ask_range": 480.0, "mouth_reach": 10.0, "go_speed": 100.0, "go_patience": 10.0, "go_run_distance": 240.0, "poke_seconds": 1.8,
        "squeeze_seconds": 0.8, "away_low": 12.0, "away_high": 8.0, "hurry_seconds": 1.1, "emerge_seconds": 0.6,
        "bring_speed": 128.0, "drop_distance": 30.0, "bring_patience": 45.0, "cooldown": 2.0, "pet_pause": 3.0,
        "warm": 0.06, "warm_decay": 0.8, "warm_min": 0.008,
        "notice_range_low": 240.0, "notice_range_high": 560.0, "notice_cooldown_low": 18.0, "notice_cooldown_high": 7.0,
        "notice_hold": 2.4, "rustle_every": 1.1, "drift_hold": 30.0, "carry_lift": 12.0, "camera_lift": 120.0,
        "gaps": GAPS,
        "items": ITEMS,
        "lines": {
            "notice": "Your companion stops and stares at the fence. There is a gap there, a very small one.",
            "set_off": "Off it trots to the fence, to see what is on the other side.",
            "too_big": "It nudges at the gap and cannot fit. A gap this size wants something small and quick: a rabbit's shape, perhaps. Tap your companion's picture to ask for its Rabbit shape.",
            "gave_up_big": "It gives up with a sigh and a flop. Tap it and pick a smaller shape, then ask again.",
            "lost_way": "It couldn't find a way to the gap from here. Try again from nearer the fence.",
            "called_off": "You whistle, and it turns back from the fence.",
            "gone": "It squeezes through and is gone. The long grass behind the fence rustles.",
            "missing": "The garden is very big, and very quiet, without it.",
            "hurry": "It hears you, and scrabbles back out in a hurry.",
            "carrying": "There it is, slipping out of the gap with something almost as big as it is.",
            "set_down": "It sets its find down where it stands, and sits beside it, waiting.",
            "no_gap": "There's no gap in the fence near enough. Walk along the fence and look for one.",
            "busy": "Your companion is off on an errand. Wait for it, or whistle it back.",
            "more": "There is something more back there, it seems to say. It might fetch it once you know each other better.",
        },
        "reveal_line": "It trots out of the fence with something shining held high, and sets it down in front of you with a small, triumphant sneeze.",
    },
    "found_line": "A thimble, as big as a bell, silver and dented. Somebody sewed through a long winter with it and lost it on the wrong side of the fence. It has come home, carried by the only one who could fit through.",
    "home_line": "Something has changed at home.",
    "qualities": ["crafted", "warm", "old"],
    "keepsake": {
        "id": "silver_thimble_kept", "type": "kept_thimble", "color": [0.84, 0.88, 0.94], "label": "a silver thimble on a spool of red cotton",
        "line": "A thimble on a spool of red cotton. Your companion sits and looks at it sometimes, as if remembering a very tight squeeze.",
        "temperament": {"curiosity": 0.75, "energy": 0.65, "clinginess": 0.55},
    },
}


# The garden is SEEN in real 3D, from an ant's height (AntGarden, scripts/presentation/ant3d/): everything above is still
# where it is and what it is; this is only the camera, the lenses of the eye it's seen with, and more little worn
# trails, so you can find your way through grass taller than you to every corner.
TRAILS = [
    [(-150, -640), (36, -652), (330, -640), (560, -600), (636, -655), (900, -630), (1200, -650)],     # along the fence, east
    [(-150, -640), (-360, -628), (-564, -655), (-860, -620), (-1176, -652)],                          # ...and west
    [(-110, 560), (60, 430), (190, 330), (270, 240)],                                                  # to the picnic, and the cup beside it
    [(270, 240), (420, 270), (640, 170), (780, 20), (840, -60)],                                       # on to the watering can
    [(780, 20), (930, 150), (1000, 290), (1150, 330)],                                                 # the hose, the tipped pot
    [(1150, 330), (1210, 560), (1120, 760), (860, 850), (420, 900), (0, 900)],                         # and home by the seed packet
    [(-30, 780), (-330, 800), (-640, 720), (-900, 760)],                                               # the lost button
    [(-900, 760), (-1080, 430), (-1040, 60), (-1130, -300), (-1176, -652)],                            # Peg Corner, and up the west side
    [(-380, -150), (-700, -110), (-1040, 60)],
    [(560, -600), (575, -480), (612, -350), (560, -190), (470, 60), (420, 270)],                       # from the red cotton down to the lawn
]
VIEW = {
    "projection": "perspective", "solid": True,
    "camera": {"lens": 180, "height": 27, "back": 104, "pitch_deg": 0, "shift": 26, "far": 1000},
    "linger_camera": {"height": 20, "back": 92, "pitch_deg": 0, "shift": 26, "far": 1000},
    "eye": {"round_us": 110, "clear": [185, 330]},
    "trails": TRAILS,
}


def line(obj):
    return "\t\t" + json.dumps(obj, separators=(", ", ": "), ensure_ascii=False)


def block(items):
    return ",\n".join(line(x) for x in items)


region_objs = [{"id": r[0], "min": list(r[1]), "max": list(r[2]), "tint": [round(c, 2) for c in r[3]]} for r in REGIONS]
out = ["{"]
out.append('\t"_comment": %s,' % json.dumps(HEADER))
out.append('\t"world_id": "thimblewick",')
out.append('\t"tapping": false,')  # (flower stalks and fence pickets have no syrup)
# The companion's shape (L-1): what this place adds to a feeling, and the shape a feeling leaves alone here
# (the one the secret needs, so the place never gives it away). See FormFeeling / CompanionForm.
out.append('\t"form_mood": %s,' % json.dumps({"avoid": ["rabbit"]}, separators=(", ", ": ")))
out.append('\t"intro": %s,' % json.dumps("A garden, and you are the size of an ant. Clover is an umbrella, a teacup is a pond, and the fence is a castle wall. Nothing needs doing. Look up."))
out.append('\t"regions": [\n%s\n\t],' % block(region_objs))
out.append('\t"bounds": { "min": %s, "max": %s },' % (json.dumps(list(BOUNDS_MIN)), json.dumps(list(BOUNDS_MAX))))
out.append('\t"music": { "track": "res://assets/music/thimblewick.ogg", "volume_db": -22 },')  # tools/music/scores/thimblewick.score
out.append('\t"border": { "ring": true, "spacing": 120, "inset": 24, "jitter": 34, "rows": 2, "row_gap": 60 },')
out.append('\t"collision": { "tree_radius": 7, "great_tree_radius": 16, "pond_blocks": true, "body_radius": 6, "margin": 2 },')
out.append('\t"ground_color": [0.46, 0.62, 0.28],')
out.append('\t"art": %s,' % json.dumps(ART, indent="\t").replace("\n", "\n\t"))
out.append('\t"atmosphere": %s,' % json.dumps(ATMOSPHERE, separators=(", ", ": ")))
out.append('\t"view": %s,' % json.dumps(VIEW, indent="\t").replace("\n", "\n\t"))
out.append('\t"player_spawn": %s,' % json.dumps(PLAYER_SPAWN))
out.append('\t"companion_spawn": %s,' % json.dumps(COMPANION_SPAWN))
out.append('\t"ponds": [\n%s\n\t],' % block(PONDS))
out.append('\t"fences": [\n%s\n\t],' % block(FENCES))
out.append('\t"paths": [\n%s\n\t],' % block([{"from": list(a), "to": list(b), "color": [0.62, 0.56, 0.42]} for a, b in zip(PATH_PTS[:-1], PATH_PTS[1:])]))
out.append('\t"landmarks": [\n%s\n\t],' % block(LANDMARKS))
out.append('\t"trees": [\n%s\n\t],' % block(TREES))
out.append('\t"props": [\n%s\n\t],' % block(ALL_PROPS))
out.append('\t"items": [\n%s\n\t],' % block(WORLD_ITEMS))
out.append('\t"pickups": [\n%s\n\t],' % block(PICKUPS))
out.append('\t"seats": [\n%s\n\t],' % block(TEA_SEATS + PICNIC_SEATS))
out.append('\t"sit_lines": %s,' % json.dumps(SIT_LINES, ensure_ascii=False))
out.append('\t"hangout": %s,' % json.dumps(HANGOUT, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
out.append('\t"thimblewick": %s,' % json.dumps(LIFE, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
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
# every gap: a missing picket in an otherwise continuous run, mouth in the open, inside/cache behind the fence
pickets = sorted(t[0] for t in d["trees"] if t[2] == "picket")
for g in GAPS:
    gx = g["mouth"][0]
    assert gx not in pickets and (gx - PICKET_DX) in pickets and (gx + PICKET_DX) in pickets, "gap %s is not a single missing picket" % g["id"]
    assert g["mouth"][1] > FENCE_Y and g["inside"][1] < FENCE_Y and g["cache"][1] < FENCE_Y, "gap %s sides" % g["id"]
    assert g["finds"][0]["min_bond"] == 0 and all(a["min_bond"] < b["min_bond"] for a, b in zip(g["finds"][:-1], g["finds"][1:])), "finds ordered"
    for f in g["finds"]:
        assert f["item"] in ITEMS, f
assert len(pickets) == len(set(pickets))
# the fence seals the far side: it runs wall to wall
assert pickets[0] <= BOUNDS_MIN[0] + 14 and pickets[-1] >= BOUNDS_MAX[0] - 14, "the fence does not reach the walls"
# no pond or special prop lies on the fence line; nothing solid stands in a mouth
for t in d["trees"]:
    if t[2] != "picket":
        for g in GAPS:
            assert math.hypot(t[0] - g["mouth"][0], t[1] - g["mouth"][1]) > 50, "a tree stands at gap %s's mouth" % g["id"]
# living in Thimblewick: the lost things' gaps are ordinary ones; the seats sit on the saucer, clear of the tea; the
# clocks lie clear of every stalk and the pond; the items are in Thimblewick's own block
assert all(gid in gap_by_id and gid != THIMBLE_GAP for gid in LOST_GAPS)
for s in TEA_SEATS:
    r = math.hypot(s["at"][0] - TEACUP[0], s["at"][1] - TEACUP[1])
    assert PONDS[0]["radius"] + 14 < r < 160, s
for pk in d["pickups"]:
    x, y = pk["position"]
    assert all(math.hypot(x - t[0], y - t[1]) > 12 for t in d["trees"]), pk
    assert math.hypot(x - TEACUP[0], y - TEACUP[1]) > 170 and y > FENCE_Y + 40, pk
assert all(1380 <= it["id"] <= 1399 and it["key"].startswith("tw_") for it in d["items"])
assert all(len(picture(t["picture"])) <= TEA["leaves"] for t in THINGS)
for b in SHOWER_BEDS:
    x0, y0, w, h = b["rect"]
    assert sum(1 for t in d["trees"] if t[2] == "clover" and x0 <= t[0] < x0 + w and y0 <= t[1] < y0 + h) >= 4, b["id"]
# the picnic: on dry lawn (no watering bed), clear of every stalk and the teacup; seats on the cloth
x0, y0, w, h = PICNIC_RECT
assert not any(b["rect"][0] <= PICNIC_C[0] < b["rect"][0] + b["rect"][2] and b["rect"][1] <= PICNIC_C[1] < b["rect"][1] + b["rect"][3] for b in SHOWER_BEDS)
for s_ in PICNIC_SEATS:
    assert x0 <= s_["at"][0] <= x0 + w and y0 <= s_["at"][1] <= y0 + h, s_
    for pt in (s_["at"], s_["off"]):
        assert all(math.hypot(pt[0] - t[0], pt[1] - t[1]) > 16 for t in d["trees"]), (s_["id"], pt)
assert math.hypot(PICNIC_C[0] - TEACUP[0], PICNIC_C[1] - TEACUP[1]) > 160 + 70
assert all(not _in_clear(p["position"][0], p["position"][1], 0) or p["id"].startswith("tw_picnic") for p in d["props"])
assert len(PICNIC["readings"]) == 8
kinds = {}
for t in d["trees"]:
    kinds[t[2]] = kinds.get(t[2], 0) + 1
print("props:", len(d["props"]), "| trees:", kinds, "| gaps:", len(GAPS))
for path in ["server/priv/world_seeds/thimblewick.json", "gates-of-elyra/tests/world_fixtures/thimblewick.json"]:
    open(path, "w").write(text)
print("wrote both files")
