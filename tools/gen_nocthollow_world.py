#!/usr/bin/env python3
"""Generate NOCTHOLLOW — the night planet — as a world spec.

A big (4500 x 3500), walk-and-wonder world on another planet: a night that never ends and a land
that glows to fill it. No goal, no puzzle — a place, not a task. Eight regions ring a luminous lake,
each with its own growths, props and native creatures; glowing moss-veins lead out from the landing
to all of them.

Hand-authored: the regions, the veins (paths), the lake, the landmark trees, every lore line, and the
WORLD'S OWN ART OVERRIDE (the "art" block). Procedural (seeded, so re-running reproduces it): the
scatter of trees/growths/props inside each region, placed with spacing and kept clear of the water,
the veins and the landing.

HOW IT LOOKS (docs/world-mediums-design.md, "Nocthollow: always aglow"): moss, plants and creatures that shine by themselves, and go
dark round whoever is walking. The client plants the moss (GlowGround, GlowWood, GlowPlanting); this file says what grows in
each region (REGIONS' "grows") and which picture each prop and growth wears. The pictures are made by gates-of-elyra/tools/nightlight/.

Writes both the server seed and the client test fixture. Run from the repo root:  python3 tools/gen_nocthollow_world.py
"""
import json
import math
import random

random.seed(0x0C7401)

BOUNDS_MIN = (-2250, -1750)
BOUNDS_MAX = (2250, 1750)
PLAYER_SPAWN = [0, 1150]
COMPANION_SPAWN = [-30, 1180]
PORTALS = [
    {"id": "nocthollow_way_home", "type": "portal", "position": [-160, 1150], "color": [0.62, 0.56, 1.0], "label": "the way back to the Vale",
     "target_world": "11111111-1111-1111-1111-111111111111", "target_portal": "vale_gateway"},
]

# ── regions: (id, min, max, tint) — named areas the companion feels it has reached ─────────────────
REGIONS = [
    ("the_landing",      (-520, 560),    (520, 1700),   (0.62, 0.56, 1.00)),
    ("the_lumen_mere",   (-640, -1080),  (640, -160),   (0.30, 0.80, 1.00)),
    ("glowcap_wood",     (-2200, -880),  (-700, 680),   (0.20, 0.90, 0.80)),
    ("elder_hollow",     (-2200, -1700), (-700, -880),  (0.80, 0.40, 1.00)),
    ("breathing_fen",    (-2200, 680),   (-560, 1700),  (0.60, 1.00, 0.50)),
    ("crystal_steppe",   (700, -880),    (2200, 600),   (0.50, 0.90, 1.00)),
    ("skyward_rise",     (700, -1700),   (2200, -880),  (0.40, 0.50, 1.00)),
    ("bellbloom_meadow", (560, 600),     (2200, 1700),  (1.00, 0.50, 0.90)),
]

# What grows in each, between the things placed by hand below (GlowPlanting.set_regions): which small plants and how much of each, in which
# colours (of light, so not as the screen shows them), how much of the ground they take, and how low they keep.
TEAL_, PINK_, BLUE_, GOLD_, VIO_ = (0.10, 1.0, 0.72), (1.0, 0.16, 0.62), (0.18, 0.42, 1.0), (1.0, 0.62, 0.16), (0.52, 0.26, 1.0)


def _mixed(a, ka, b, kb):
    return [round(x * ka + y * kb, 3) for x, y in zip(a, b)]


GROWS = {
    # a gentle bit of everything
    "the_landing": {"mix": {"leafy": 28, "frond": 22, "grass": 28, "cups": 10, "stars": 12},
                    "hues": [_mixed(TEAL_, .5, BLUE_, .5), _mixed(VIO_, .8, BLUE_, .3), list(TEAL_), _mixed(PINK_, .6, VIO_, .5)], "cover": 0.86},
    # grass and ferns down to the water
    "the_lumen_mere": {"mix": {"grass": 38, "frond": 26, "leafy": 22, "cups": 8, "fan": 6},
                       "hues": [_mixed(TEAL_, .55, BLUE_, .45), _mixed(BLUE_, .8, TEAL_, .25), list(TEAL_), _mixed(VIO_, .8, BLUE_, .3)]},
    # deep, leafy and green-blue, the mushrooms standing over it
    "glowcap_wood": {"mix": {"frond": 40, "leafy": 34, "grass": 12, "cups": 14},
                     "hues": [list(TEAL_), _mixed(TEAL_, .7, BLUE_, .3), _mixed(TEAL_, .8, GOLD_, .22), _mixed(BLUE_, .7, VIO_, .3)], "cover": 0.86},
    # old, low and violet: cups and star-flowers under the Elders
    "elder_hollow": {"mix": {"cups": 30, "stars": 26, "leafy": 24, "fan": 20},
                     "hues": [list(VIO_), _mixed(PINK_, .6, VIO_, .5), _mixed(VIO_, .5, BLUE_, .6), list(PINK_)], "cover": 0.8, "small": 0.92},
    # rushes and puffballs, gold-green
    "breathing_fen": {"mix": {"grass": 52, "puff": 12, "cups": 14, "frond": 22},
                      "hues": [_mixed(TEAL_, .55, GOLD_, .5), list(TEAL_), _mixed(GOLD_, .8, TEAL_, .2), _mixed(TEAL_, .8, GOLD_, .3)], "cover": 0.84},
    # bare and cold: little crystals and thin grass
    "crystal_steppe": {"mix": {"shard": 26, "grass": 40, "stars": 20, "fan": 14},
                       "hues": [list(BLUE_), _mixed(BLUE_, .6, TEAL_, .5), _mixed(VIO_, .7, BLUE_, .4)], "cover": 0.56, "small": 0.86},
    # the high ground: like stars lying about
    "skyward_rise": {"mix": {"stars": 46, "fan": 22, "grass": 22, "shard": 10},
                     "hues": [list(BLUE_), list(VIO_), _mixed(BLUE_, .7, VIO_, .4), _mixed(GOLD_, .9, PINK_, .1)], "cover": 0.5, "small": 0.86},
    # flowers, as far as you can see
    "bellbloom_meadow": {"mix": {"bloom": 7, "stars": 28, "leafy": 27, "cups": 20, "grass": 18},
                         "hues": [list(PINK_), _mixed(PINK_, .6, VIO_, .5), list(VIO_), _mixed(GOLD_, .8, PINK_, .2), _mixed(BLUE_, .7, VIO_, .3)], "cover": 0.88},
}

# ── the Lumen Mere: overlapping ponds make one organic lake, plus fen pools ─────────────────────────
LAKE_COLOR = [0.06, 0.12, 0.26]
PONDS = [
    {"center": [0, -560], "radius": 250, "color": LAKE_COLOR},
    {"center": [-250, -460], "radius": 170, "color": LAKE_COLOR},
    {"center": [260, -500], "radius": 180, "color": LAKE_COLOR},
    {"center": [60, -800], "radius": 150, "color": LAKE_COLOR},
    {"center": [-160, -740], "radius": 120, "color": LAKE_COLOR},
    # the Breathing Fen's warm pools
    {"center": [-1500, 1150], "radius": 110, "color": LAKE_COLOR},
    {"center": [-1180, 1360], "radius": 80, "color": LAKE_COLOR},
    {"center": [-1800, 900], "radius": 70, "color": LAKE_COLOR},
]

# ── moss-veins: the glowing trails that lead from the landing out to every region ──────────────────
VEIN = [0.06, 0.17, 0.25]
PATHS = [
    ([0, 1250], [0, 640]),           # landing → the mere's south shore
    ([0, 640], [-520, -120]),        # around the west shore
    ([0, 640], [540, -140]),         # around the east shore
    ([-520, -120], [-1350, -150]),   # into the glowcap wood
    ([-1350, -150], [-1500, -1150]), # up to the elder hollow
    ([540, -140], [1400, -100]),     # into the crystal steppe
    ([1400, -100], [1450, -1200]),   # up to the skyward rise
    ([0, 1000], [-1300, 1150]),      # down into the breathing fen
    ([0, 1000], [1350, 1150]),       # across to the bellbloom meadow
]
PATH_GLOW = True

# ── landmarks: the great Lumen Elders, seen (and walked behind) from afar ───────────────────────────
LANDMARKS = [
    {"type": "great_tree", "position": [-1500, -1290]},
    {"type": "great_tree", "position": [-1150, -1450]},
    {"type": "great_tree", "position": [-1880, -1080]},
    {"type": "great_tree", "position": [-380, -1150]},   # one leaning over the mere's north shore
]

# ── hand-placed props: lore, the landing, the special places ────────────────────────────────────────
SPECIAL = []


def prop(id, type, pos, color, label, lore=None, tags=None, flare=False, solid=None, radius=None):
    p = {"id": id, "type": type, "position": [round(pos[0]), round(pos[1])], "color": [round(c, 2) for c in color], "label": label}
    if tags:
        p["tags"] = tags
    if lore:
        p["interactive"] = True
        p["lore"] = lore
    if flare:
        p["flare"] = True
    if solid is not None:
        p["solid"] = solid
    if radius is not None:
        p["collision_radius"] = radius
    return p


CYAN = (0.50, 1.00, 0.92)
PINK = (1.00, 0.56, 0.92)
VIOLET = (0.70, 0.56, 1.00)
GOLD = (1.00, 0.86, 0.48)
AZURE = (0.56, 0.78, 1.00)
LIME = (0.78, 1.00, 0.56)

# The landing: a ring of rune-stones around where you arrive, and the fallen star you arrive beside.
for i, ang in enumerate(range(0, 360, 60)):
    a = math.radians(ang + 30)
    SPECIAL.append(prop("landing_stone_%d" % i, "moonstone", (math.cos(a) * 150, 1150 + math.sin(a) * 92), CYAN,
                        "a humming rune-stone", solid=True, radius=8,
                        lore=None if i else "The runes on this stone glow a little brighter as you come near, as if it's been expecting visitors. The air hums very softly."))
SPECIAL += [
    # THE STARFALL: the fallen star everything here still glows with. Stars still fall (docs/worlds/nocthollow.md).
    prop("starfall", "star_shard", (0, 900), GOLD, "a fallen star",
         "A piece of fallen star, half-buried in the moss and still warm. The rocks around it have been glowing gold for longer "
         "than anyone remembers. Every few minutes another comes down, somewhere on the planet."),
    prop("landing_bench", "lumen_bench", (120, 990), CYAN, "a bench of pale fungus-wood",
         "A bench grown rather than built, from pale, springy fungus-wood. From here you can see the light of the Mere spilling over the hill."),
    prop("landing_moss", "glow_moss", (-110, 960), CYAN, "a cushion of starmoss",
         "Starmoss: soft as a pillow and faintly warm. It goes dark under your feet as you cross it. Stand still, and it comes back."),
]

# The Lumen Mere's shore and water.
SPECIAL += [
    prop("mere_stone", "moonstone", (330, -230), AZURE, "a shore-stone", solid=True, radius=8,
         lore="The water here never ripples on its own. It glows from somewhere deep down, steady as a held breath."),
    prop("mere_bench", "lumen_bench", (-300, -200), CYAN, "a fungus-wood bench",
         "Someone grew this bench to face the water. Sit long enough and the lights in the Mere seem to drift into slow constellations."),
]
for i, (x, y) in enumerate([(-60, -560), (110, -620), (-220, -480), (240, -470), (40, -790), (-160, -700), (300, -560), (-300, -420), (150, -380), (-40, -420)]):
    lore = None
    if i == 0:
        lore = "A lily-light, floating out on the Mere. Its bud opens and closes slowly, glowing a little brighter each time it opens."
    SPECIAL.append(prop("lily_%d" % i, "lily_light", (x, y), [CYAN, PINK, AZURE][i % 3], "a floating lily-light", lore=lore))

# Elder Hollow: the listening circle.
for i, ang in enumerate(range(0, 360, 45)):
    a = math.radians(ang)
    SPECIAL.append(prop("elder_ring_%d" % i, "moonstone", (-1500 + math.cos(a) * 120, -1080 + math.sin(a) * 70), VIOLET,
                        "a listening-stone", solid=True, radius=8))
SPECIAL += [
    prop("elder_heart", "moonstone", (-1500, -1080), PINK, "the heart-stone", solid=True, radius=9,
         lore="The old stones stand in a ring, all leaning toward the Elders. If you hold still, you can hear the trees creak, slow as breathing."),
    prop("elder_roots", "glow_moss", (-1260, -1360), VIOLET, "moss over the Elder's roots",
         "The Elders' glowing tendrils sway even when there's no wind, as if they're feeling for something."),
]

# Glowcap Wood.
SPECIAL += [
    prop("wood_ring", "glowcaps", (-1400, -300), CYAN, "a fairy-ring of glowcaps",
         "A perfect circle of glowcaps. Touch one and the whole ring brightens, one cap after the next, all the way round.", flare=True),
    prop("wood_fern", "curl_fern", (-1100, 300), LIME, "a curl-fern",
         "Curl-ferns open at night. Here it's always night, so they never quite finish uncurling."),
    prop("wood_snail_trail", "glow_moss", (-1700, 120), CYAN, "a shimmering trail on the moss",
         "A lanternsnail went by here not long ago. Its trail on the moss is still glowing faintly."),
]

# Breathing Fen.
SPECIAL += [
    prop("fen_vent", "vent", (-1350, 980), LIME, "a breathing vent",
         "The ground here breathes. Every so often the vent sighs out a cloud of glowing spores, and they drift up like slow snow falling the wrong way.", flare=True),
    prop("fen_puff", "spore_puff", (-1650, 1300), LIME, "a giant puffball",
         "Touch it and — fwump — it puffs out a little cloud of glowing spores, then puffs itself back up again.", flare=True),
    prop("fen_stone", "moonstone", (-950, 1500), LIME, "a sunken stone", solid=True, radius=8,
         lore="The pools are warm. Lanternsnails come here to rest, and the whole fen dims and brightens with them, like a slow pulse."),
]

# Crystal Steppe.
SPECIAL += [
    prop("steppe_shard", "star_shard", (1200, 200), AZURE, "a singing shard",
         "Brush the crystals and they ring, high and clear. Their notes take a long time to fade out across the steppe."),
    prop("steppe_stone", "moonstone", (1700, -400), AZURE, "a weathered stone", solid=True, radius=8,
         lore="The crystals out here grow so slowly that this cluster has likely been here since before the first moon rose."),
]

# Skyward Rise.
SPECIAL += [
    prop("rise_stone", "moonstone", (1450, -1300), VIOLET, "a sky-stone", solid=True, radius=8,
         lore="The runes are a map of the sky: two moons and a scatter of stars. One of the moons on it is marked with a tiny glowing dot."),
    prop("rise_shard", "star_shard", (1850, -1500), GOLD, "a star-shard",
         "This high up you can see the whole of the Mere glowing below, like a second sky lying on the ground."),
    prop("rise_bench", "lumen_bench", (1150, -1000), AZURE, "a lookout bench",
         "A good place to watch the driftrays. They circle up here in slow rings, their tails trailing light."),
]

# Bellbloom Meadow.
SPECIAL += [
    prop("meadow_bloom", "lumen_bloom", (1300, 1150), PINK, "a lumen-bloom",
         "A lumen-bloom. Touch it and it flares bright. Everyone nearby will see it light up, then fade slowly back to a soft glow.", flare=True),
    prop("meadow_stone", "moonstone", (1800, 900), PINK, "a garden-stone", solid=True, radius=8,
         lore="The bell-flowers here chime when a stiltwhisk brushes past. It sounds like very faraway music."),
]

# ── procedural scatter, per region ──────────────────────────────────────────────────────────────────
placed = []  # (x, y, r) of everything placed so far, for spacing
for p in SPECIAL:
    placed.append((p["position"][0], p["position"][1], 22))
for lm in LANDMARKS:
    placed.append((lm["position"][0], lm["position"][1], 60))


def _seg_dist(p, a, b):
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - ay) * dy) / max(1e-9, dx * dx + dy * dy)))
    return math.hypot(p[0] - (ax + dx * t), p[1] - (ay + dy * t))


def clear(x, y, r, on_water=False):
    if not (BOUNDS_MIN[0] + 140 <= x <= BOUNDS_MAX[0] - 140 and BOUNDS_MIN[1] + 140 <= y <= BOUNDS_MAX[1] - 140):
        return False
    if math.hypot(x - PLAYER_SPAWN[0], y - PLAYER_SPAWN[1]) < 230:
        return False
    in_water = any(math.hypot(x - pd["center"][0], y - pd["center"][1]) < pd["radius"] * 0.85 for pd in PONDS)
    near_water = any(math.hypot(x - pd["center"][0], y - pd["center"][1]) < pd["radius"] * 1.2 + r for pd in PONDS)
    if on_water:
        if not in_water:
            return False
    elif near_water:
        return False
    if any(_seg_dist((x, y), a, b) < 30 + r for a, b in PATHS):
        return False
    return all(math.hypot(x - px, y - py) >= r + pr for px, py, pr in placed)


def scatter(region_id, n, r, tries=4000, on_water=False):
    rmin, rmax = next((a, b) for rid, a, b, _ in REGIONS if rid == region_id)
    out = []
    for _ in range(tries):
        if len(out) >= n:
            break
        x = random.uniform(rmin[0], rmax[0])
        y = random.uniform(rmin[1], rmax[1])
        if clear(x, y, r, on_water):
            placed.append((x, y, r))
            out.append((round(x), round(y)))
    return out


TREES = []   # [x, y] (a glowcap — the "tree" kind) or [x, y, kind]
PROPS = []


def trees(region, n, kind=None, r=26):
    for x, y in scatter(region, n, r):
        TREES.append([x, y] if kind is None else [x, y, kind])


def props(region, n, type, colors, label, r=16):
    for i, (x, y) in enumerate(scatter(region, n, r)):
        PROPS.append(prop("%s_%s_%d" % (region, type, i), type, (x, y), random.choice(colors), label))


# Glowcap Wood: dense mushroom forest, floored with glowcaps, ferns and moss.
trees("glowcap_wood", 230, r=22)
props("glowcap_wood", 90, "glowcaps", [CYAN, AZURE, PINK], "a cluster of glowcaps")
props("glowcap_wood", 60, "curl_fern", [LIME, CYAN], "a curl-fern")
props("glowcap_wood", 70, "glow_moss", [CYAN, AZURE], "a patch of glow-moss")
# Elder Hollow: sparse, old, tall.
trees("elder_hollow", 40)
trees("elder_hollow", 16, "spore_stalk")
props("elder_hollow", 50, "glow_moss", [VIOLET, PINK], "a patch of glow-moss")
props("elder_hollow", 30, "glowcaps", [VIOLET, PINK], "a cluster of glowcaps")
# Breathing Fen: stalks, puffballs and vents among warm pools.
trees("breathing_fen", 50, "spore_stalk")
trees("breathing_fen", 24)
props("breathing_fen", 36, "spore_puff", [LIME, GOLD], "a puffball")
props("breathing_fen", 16, "vent", [LIME, CYAN], "a breathing vent")
props("breathing_fen", 60, "glow_moss", [LIME, CYAN], "a patch of glow-moss")
# Crystal Steppe: spires and shards on open ground.
trees("crystal_steppe", 80, "crystal_spire", r=28)
props("crystal_steppe", 60, "star_shard", [AZURE, CYAN, VIOLET], "a crystal shard")
props("crystal_steppe", 40, "glow_moss", [AZURE, VIOLET], "a patch of glow-moss")
# Skyward Rise: the tallest crystals, high and lonely.
trees("skyward_rise", 56, "crystal_spire", r=30)
trees("skyward_rise", 14)
props("skyward_rise", 40, "star_shard", [GOLD, VIOLET], "a star-shard")
# Bellbloom Meadow: arching bell-flowers and fields of lumen-blooms (every bloom flares).
trees("bellbloom_meadow", 70, "bell_flower")
trees("bellbloom_meadow", 14)
for i, (x, y) in enumerate(scatter("bellbloom_meadow", 90, 14)):
    PROPS.append(prop("meadow_bloom_%d" % i, "lumen_bloom", (x, y), random.choice([PINK, VIOLET, AZURE, GOLD]),
                      "a lumen-bloom", flare=True,
                      lore="The lumen-bloom flares at your touch, and everyone nearby will see it glow." if i % 4 == 0 else
                      ("It flares, bright as a struck match, then slowly settles back down." if i % 4 == 1 else
                       ("The light ripples out from your hand and over the petals." if i % 4 == 2 else
                        "It brightens, and the blooms around it seem to lean in."))))
props("bellbloom_meadow", 40, "glow_moss", [PINK, VIOLET], "a patch of glow-moss")
# The Mere's shore: blooms and moss right by the water, plus a few glowcaps.
props("the_lumen_mere", 40, "glow_moss", [CYAN, AZURE], "a patch of glow-moss", r=14)
props("the_lumen_mere", 24, "glowcaps", [CYAN, AZURE], "a cluster of glowcaps")
trees("the_lumen_mere", 18)
trees("the_lumen_mere", 10, "bell_flower")
# The Landing: a gentle welcome — a few blooms to touch, moss, and growths framing the arrival.
for i, (x, y) in enumerate(scatter("the_landing", 22, 16)):
    PROPS.append(prop("landing_bloom_%d" % i, "lumen_bloom", (x, y), random.choice([CYAN, PINK, AZURE]), "a lumen-bloom", flare=True,
                      lore="It flares at your touch. Everyone nearby will see the light." if i == 0 else "It blazes up at your touch, then settles back into a soft glow."))
props("the_landing", 40, "glow_moss", [CYAN, VIOLET], "a patch of glow-moss")
trees("the_landing", 26)
props("the_landing", 24, "glowcaps", [CYAN, PINK, AZURE], "a cluster of glowcaps")
props("the_landing", 14, "curl_fern", [LIME, CYAN], "a curl-fern")
trees("the_landing", 12, "bell_flower")
trees("the_landing", 6, "crystal_spire")

# ── native creatures: ambient pals, server-simulated, examinable (their lore lives in data/pals.json) ─
CREATURES = []
PACES = {"lumejelly": 13, "glimmerhop": 30, "stiltwhisk": 20, "driftray": 24, "lanternsnail": 7}      # px a second
# They mind people (Server.AmbientPals): somebody walking within `reach` sends them off, and once somebody has long been still they come nearer.
SHY = {"reach": 125, "haste": 2.6, "calm_s": 3.0, "near": 46, "notice": 190}


def creatures(region, species, n, roam, variants=3):
    for i, (x, y) in enumerate(scatter(region, n, 40)):
        CREATURES.append({"id": "%s_%s_%d" % (region, species, i), "home": [x, y], "roam_radius": roam,
                          "region": region, "species": species, "variant": random.randrange(variants), "speed": PACES[species],
                          **({"shy": False} if species == "lanternsnail" else {})})


creatures("the_lumen_mere", "lumejelly", 5, 220)
creatures("the_landing", "lumejelly", 3, 200)
creatures("glowcap_wood", "glimmerhop", 7, 180)
creatures("the_landing", "glimmerhop", 3, 160)
creatures("glowcap_wood", "lanternsnail", 4, 120)
creatures("breathing_fen", "lanternsnail", 6, 140)
creatures("breathing_fen", "lumejelly", 3, 220)
creatures("crystal_steppe", "stiltwhisk", 6, 260)
creatures("bellbloom_meadow", "stiltwhisk", 4, 240)
creatures("bellbloom_meadow", "glimmerhop", 4, 180)
creatures("skyward_rise", "driftray", 6, 280)
creatures("the_lumen_mere", "driftray", 3, 260)
creatures("elder_hollow", "lumejelly", 4, 220)
creatures("elder_hollow", "lanternsnail", 2, 120)

ALL_PROPS = SPECIAL + PROPS

# ══ LIVING ON THE PLANET (docs/worlds/nocthollow.md) ═══════════════════════════════════════════════════════════════
# The idea: light is how everything here talks. A touched bloom is answered by the blooms round it, and where two
# answers meet they turn gold; a light touched far off shows at the edge of your view; stars still fall, for everyone
# at once, and lie glowing where they land; stand still and the way you and your companion came lights up behind you.
# Nearly all of it is the world's own director (gates-of-elyra/scripts/presentation/mechanics/worlds/nocthollow.gd)
# over the touch-flare the blooms already had, plus one small server hook for the fallen stars
# (server/lib/server/worlds/nocthollow.ex). Everything here is placed AFTER the scatter, so not one tree, growth, prop
# or creature laid out above moves; where a place needs room, the scattered things inside its clearing are dropped.


def clearing(center, r):
    """Drop the scattered trees and props within r of center (hand-placed ones stay; the asserts below check them)."""
    global TREES, PROPS
    TREES = [t for t in TREES if math.hypot(t[0] - center[0], t[1] - center[1]) >= r]
    PROPS = [p for p in PROPS if math.hypot(p["position"][0] - center[0], p["position"][1] - center[1]) >= r]


def on_land(x, y, margin=12):
    return all(math.hypot(x - pd["center"][0], y - pd["center"][1]) > pd["radius"] + margin for pd in PONDS)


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


# ── plain places to sit: the benches that were always there (the Mere's is where the secret is waited for)
for bid in ("landing_bench", "mere_bench", "rise_bench"):
    b = next(p for p in SPECIAL if p["id"] == bid)
    x, y = b["position"]
    seat("nh_" + bid, (x, y - 2), (0, 1), (x, y + 16), pose_lift=9)
    b["solid"] = True
    b["collision_rect"] = [x - 26, y - 8, 52, 12]

# ── STARFALL: where a falling star may come down. One falls every few minutes (a pure function of the shared clock:
# NhSky.star_at on the client, Server.Worlds.Nocthollow.star_at on the server), lands on one of these, freshly
# shuffled each fall, and lies glowing there a while for anyone to find. On the Mere's bright nights they all come down
# on its shore instead (MERE_STAR_SPOTS), so a bright night gathers everyone at the water.
STAR_SPOTS = [(-1050, -520), (-1250, -1250), (-950, 1250), (1000, -450), (1750, -1150), (900, 1350), (350, -1000),
              (-380, 720), (1850, 1250), (1850, 100)]
MERE_STAR_SPOTS = [(120, -282), (-436, -566), (436, -646), (-204, -936)]
for m in STAR_SPOTS:
    assert on_land(*m, 30), m
    clearing(m, 30)
for m in MERE_STAR_SPOTS:
    assert on_land(*m, 16), m
    clearing(m, 26)
# about one UTC day in six, never announced, the Mere is bright (every lily-light open wide)
BRIGHT_RULE = {"occasional": {"every": 6, "salt": 17}}

ALL_PROPS = SPECIAL + PROPS

# ── the world's own ART OVERRIDE (deep-merged over data/art.json by ArtStyle.load_style) ─────────────
def pictures(kind, n):
    return [{"picture": "%s_%d" % (kind, i)} for i in range(n)]


ART = {
    "palette": {
        "ground_top": [0.02, 0.03, 0.07], "ground_bottom": [0.02, 0.03, 0.07],
        "foliage_dark": [0.10, 0.08, 0.26], "foliage_mid": [0.16, 0.16, 0.40], "foliage_light": [0.30, 0.56, 0.70],
        "bark": [0.30, 0.26, 0.46], "water": [0.06, 0.12, 0.26], "rim": [0.70, 1.00, 0.95], "shadow": [0.0, 0.0, 0.04],
        "grass": [0.10, 0.28, 0.34], "water_rim": [0.45, 0.95, 1.00, 0.75],
    },
    "light": {"shadow_alpha": 0.32, "rim_strength": 0.3},
    "entities": {
        # The moss that's always aglow (GlowGround), what grows on it (GlowWood), and the one light everything there is seen by.
        "ground": {"render": "glow"},
        # The way home: old roots wound together overhead, always alight (tools/nightlight/portal.py).
        "portal": {"render": "sprite", "frame": "res://assets/sprites/glow/portal_frame@3x.png", "swirl": "res://assets/sprites/glow/portal_swirl@3x.png",
                   "runes": "res://assets/sprites/glow/portal_ring@3x.png", "frames": 8, "fps": 2.4, "anchor_y": 78.7, "opening": [2.3, -24.7, 22.0, 32.7], "motes": 0, "halo": False},
        "understory": {"render": "none", "density": 0},
        "ambient_life": {"butterflies": {"count": 0}, "clouds": {"count": 0}, "leaves": {"rate": 0}, "fireflies": {"count": 0}},
        # The growths, each in one of its pictures (tools/nightlight/), a kind's variants picked by where it stands like any world's.
        "tree": {"render": "sprite", "variants": pictures("shroom", 3)},
        "great_tree": {"render": "sprite", "variants": pictures("elder", 2)},
        "crystal_spire": {"render": "sprite", "variants": pictures("crystal", 3)},
        "bell_flower": {"render": "sprite", "variants": pictures("bell", 2)},
        "spore_stalk": {"render": "sprite", "variants": pictures("stalk", 2)},
        # What each prop is drawn as. WorldArt draws none of them, only knows when they're touched.
        "props": {"unseen": ["glow_moss", "glowcaps", "curl_fern", "lily_light", "lumen_bloom", "spore_puff", "star_shard", "moonstone", "vent", "lumen_bench", "mere_pearl"],
                  "pictures": {"glow_moss": "moss", "glowcaps": "caps", "curl_fern": "fern", "lily_light": "lily", "lumen_bloom": "bloom", "spore_puff": "puff",
                               "star_shard": "shard", "moonstone": "moonstone", "vent": "vent", "lumen_bench": "bench", "mere_pearl": "pearl_0"}},
    },
    "daycycle": {"enabled": False},
    # Everybody's lit by what grows round them (glow_actor.gdshader), never shining themselves.
    "actor_look": {"glow": True},
}

ATMOSPHERE = {
    "day_tint": [1, 1, 1],
    "vignette": {"strength": 0.42, "color": [0.0, 0.0, 0.03]},
    "wind": {"strength": 1.0, "speed": 0.6},
    "pollen": {"amount": 0},
    "region_tint_alpha": 0,
    "grass": {"max": 0},
    "sparkles": {"count": 0},
}

# ── the water's edge: you stop at the water you see. Its outline is worked out by the client from the ponds (GlowPlanting.shore: they run together, a
# little uneven), so a low wall is laid along the same line here.
def shore(x, y):
    e = 1e6
    for pd in PONDS:
        q = math.hypot(x - pd["center"][0], y - pd["center"][1]) - pd["radius"]
        h = min(1.0, max(0.0, 0.5 + 0.5 * (q - e) / 46))
        e = q * (1 - h) + e * h - 46 * h * (1 - h)
    return e + 7 * math.sin(x * .031 + y * .017) + 4 * math.sin(x * .083 - y * .05 + 1.3)


def waterside(edge=5.0, step=16, slack=1.2):
    """[(from, to)] all along the line `edge` px out from the water, as few straight lengths as keep within `slack` px of it."""
    at = lambda x, y: shore(x, y) - edge
    nexts = {}
    cells = set()
    for pd in PONDS:
        (cx, cy), r = pd["center"], pd["radius"] + 50
        cells |= {(i, j) for i in range(math.floor((cx - r) / step), math.ceil((cx + r) / step)) for j in range(math.floor((cy - r) / step), math.ceil((cy + r) / step))}
    for i, j in sorted(cells):
        c = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
        v = [at(p[0] * step, p[1] * step) for p in c]
        cut = {}
        for k in range(4):
            a, b = v[k], v[(k + 1) % 4]
            if (a < 0) != (b < 0):
                t = a / (a - b)
                p, q = c[k], c[(k + 1) % 4]
                cut[a < 0] = cut.get(a < 0, []) + [(round((p[0] + (q[0] - p[0]) * t) * step, 1), round((p[1] + (q[1] - p[1]) * t) * step, 1))]
        for a, b in zip(cut.get(True, []), cut.get(False, [])):
            nexts[a] = b
    out = []
    while nexts:
        a = next(iter(nexts))
        ring = [a]
        while ring[-1] in nexts:
            ring.append(nexts.pop(ring[-1]))
        i = 0
        while i < len(ring) - 1:
            j = i + 1
            while j + 1 < len(ring) and j - i < 8 and all(_seg_dist(p, ring[i], ring[j + 1]) < slack for p in ring[i + 1:j + 1]):
                j += 1
            out.append((ring[i], ring[j]))
            i = j
    return out


WATERSIDE = [{"from": list(a), "to": list(b), "thickness": 4} for a, b in waterside()]

# ══ LIVING ON THE PLANET: the spec blocks (docs/worlds/nocthollow.md) ═══════════════════════════════════════════
# The planet's own small thing (item ids 1260-1279): what a fallen star crumbles into in your hand.
ITEMS = [
    {"id": 1260, "key": "nh_stardust", "name": "Stardust", "category": "trinket", "color": [1.00, 0.86, 0.48], "sell": 2},
]

SIT_LINES = [
    "You sit down. The moss is soft, and faintly warm.",
    "You sit a while. Your companion settles beside you, glowing quietly.",
    "A good place to sit. The light carries on without you.",
]

# The world's own director's block (gates-of-elyra/scripts/presentation/mechanics/worlds/nocthollow.gd), and the
# server hook's (server/lib/server/worlds/nocthollow.ex reads `starfall`).
NH = {
    # THE ANSWERING BLOOMS: a touched bloom is answered by the blooms round it, a ring at a time (`speed` px/s, out to
    # `reach`), worked out on every screen from the flare the server already relays. Where two answers from different
    # places (`apart` px or more) reach a bloom within `window` s of each other, it turns gold for `gold_seconds`.
    # The planet's creatures caught in an answer blink back.
    "answer": {"types": ["lumen_bloom"], "reach": 190, "speed": 120, "window": 0.9, "apart": 80, "gold_seconds": 5.0,
               "creature_reach": 90, "creature_rest": 8.0, "near": 1100,
               "lines": {"first": "The blooms round it answer, one after another, out across the moss.",
                         "meet": "Where the two answers met, the blooms have turned gold."}},
    # your companion (and a friend's) brushes the lumen-blooms as it trots past; they light, and answer a little way
    "brush": {"types": ["lumen_bloom"], "radius": 12.0, "cooldown": 25.0, "reach": 80},
    # FAR LIGHTS: someone touches a light you can't see, and a glint shows at the edge of your view, the way it lies
    "far": {"margin": 30, "inset": 20, "seconds": 3.2, "gap": 1.2, "max": 3000,
            "lines": {"first": "Somebody's light, away to the %s. Touch one back, and they'll see yours."}},
    # STARFALL: a star falls every `period_s` (on the shared clock), lands on one of `spots` (on a bright night, on
    # `mere_spots`), and lies glowing there `lie_s`. Take one a UTC day for `coins` and a pinch of stardust.
    "starfall": {"period_s": 360, "lie_s": 300, "salt": 31, "bright": BRIGHT_RULE,
                 "spots": [list(m) for m in STAR_SPOTS], "mere_spots": [list(m) for m in MERE_STAR_SPOTS],
                 "reach": 56, "notice": 260, "burst": 140, "fall_seconds": 1.4, "coins": 3, "item": "nh_stardust",
                 "picture": "star_0",
                 "label": "a fallen star",
                 "lore": "A star, fallen only a little while ago, still warm in the dimple it pressed into the moss.",
                 "lines": {"fall": "A star falls, away to the %s.",
                           "fall_near": "A star comes down, just there.",
                           "fall_mere": "A star falls toward the Mere.",
                           "given": "You lift the star out of the moss. It crumbles into warm stardust in your hand. %d coins and a pinch of stardust.",
                           "already": "You've had a star today. This one can wait for somebody else.",
                           "gone": "Its light has gone out.",
                           "far": "Walk up to it to take it."}},
    # YOUR WAY, REMEMBERED: stand still `still_seconds` and the prints you and your companion left this visit light up
    # again, running back from your feet along the way you came (yours in the prints' colour, its in `companion`).
    "remember": {"still_seconds": 9.0, "spacing": 22.0, "cap": 520, "speed": 260.0, "life": 5.5, "rearm": 160.0,
                 "color": [0.55, 1.0, 0.9], "companion": [1.0, 0.84, 0.56],
                 "lines": {"first": "You stand still, and the way you came lights up behind you, your companion's beside it."}},
    # the Mere's bright nights (never announced): every lily-light opens wide and blazes
    "bright": {"rule": BRIGHT_RULE, "lilies": "lily_light", "mere": [0, -560], "near": 520,
               "lines": {"seen": "The Mere is brighter tonight than you've seen it. Every lily-light is open wide."}},
    # lanternsnails leave a ribbon of shimmer on the moss, like your own prints but slower to fade
    "snails": {"species": "lanternsnail", "spacing": 6.0, "life": 16.0, "near": 760, "color": [0.62, 1.0, 0.92]},
}

HEADER = ("NOCTHOLLOW - the night planet. A walk-and-wonder world (no goal, no puzzle): a night that never "
          "ends and a land that glows to fill it. Eight regions ring the Lumen Mere (a luminous lake): the "
          "Landing (where you arrive), Glowcap Wood, Elder Hollow, the Breathing Fen, the Crystal Steppe, the "
          "Skyward Rise and the Bellbloom Meadow, linked by glowing moss-veins. Everything SHINES BY "
          "ITSELF, and goes dark round whoever is walking (its 'art' block's ground render 'glow'; docs/world-mediums-design.md): "
          "glowing mushroom-trees / Lumen Elders / crystal spires / bell-flowers / spore-stalks (tree entries [x, y, kind]), "
          "small plants by region ('grows'), and visitors lit by what's round them. Native creatures "
          "(lumejelly, glimmerhop, stiltwhisk, driftray, lanternsnail) are ambient pals; their lore and temperament "
          "live in data/pals.json. Props with 'flare': true blaze up when touched, relayed to everyone in the world. "
          "Generated by tools/gen_nocthollow_world.py (pictures: gates-of-elyra/tools/nightlight/) - edit that and re-run, "
          "don't hand-tune positions.")


def line(obj):
    return "\t\t" + json.dumps(obj, separators=(", ", ": "))


def block(items):
    return ",\n".join(line(x) for x in items)


region_objs = [{"id": r[0], "min": list(r[1]), "max": list(r[2]), "tint": [round(c, 2) for c in r[3]], "grows": GROWS[r[0]]} for r in REGIONS]
path_objs = [{"from": a, "to": b, "color": VEIN, "glow": PATH_GLOW} for a, b in PATHS]

SECRET_COMMENT = "This world's one SECRET (docs/home-world-and-secrets-design.md, W-2). 'reveal' says how it becomes findable (see SecretDirector / Server.SecretReveal); the server honours a claim only here, within 'radius' of 'position', and only once the reveal's condition holds."
SECRET = {
    "id": "mere_pearl",
    "position": [
        -215.0,
        -262.0
    ],
    "radius": 120.0,
    "prop": {
        "type": "mere_pearl",
        "color": [
            0.86,
            0.96,
            1.0
        ],
        "label": "a mere-pearl",
        "tags": [
            "glow",
            "odd"
        ]
    },
    "lore": "A pearl the Mere gave up, pale and faintly warm, still glowing from somewhere deep inside.",
    "reveal": {
        "type": "stillness",
        "center": [
            -270.0,
            -255.0
        ],
        "radius": 170.0,
        "seconds": 20.0,
        "drift_back": 0.5,
        "lights_center": [
            -250.0,
            -365.0
        ],
        "lights_radius": 62.0,
        "reveal_line": "The lily-lights drift together into a slow ring over the water, and something pale rises to the shore at your feet."
    },
    "found_line": "The Mere kept this light longer than anyone remembers. It gave it to you for sitting still.",
    "home_line": "Something has changed at home.",
    "qualities": [
        "glowing",
        "watery",
        "quiet"
    ],
    "keepsake": {
        "id": "mere_jar",
        "type": "mere_jar",
        "color": [
            0.62,
            0.92,
            1.0
        ],
        "label": "a mere-light in a jar",
        "line": "A light from the Mere, drifting in its jar. Your companion watches it turn, very still, for a long time.",
        "temperament": {
            "curiosity": 0.55,
            "energy": 0.15,
            "clinginess": 0.6
        }
    }
}

# nothing small grows where a star lands, round a seat, or where the pearl comes up
CLEAR = [[x, y, 26] for x, y in STAR_SPOTS + MERE_STAR_SPOTS] + [[st["off"][0], st["off"][1], 26] for st in SEATS] + [[SECRET["position"][0], SECRET["position"][1], 22]]

out = ["{"]
out.append('\t"_comment": %s,' % json.dumps(HEADER))
out.append('\t"world_id": "nocthollow",')
out.append('\t"intro": %s,' % json.dumps("The air hums, and everything glows. It hushes and goes dark where you walk. Be still a while, and it all comes back."))
out.append('\t"regions": [\n%s\n\t],' % block(region_objs))
out.append('\t"bounds": { "min": %s, "max": %s },' % (json.dumps(list(BOUNDS_MIN)), json.dumps(list(BOUNDS_MAX))))
out.append('\t"music": { "track": "res://assets/music/nocthollow.ogg", "volume_db": -22 },')  # tools/music/scores/nocthollow.score
out.append('\t"border": { "ring": true, "spacing": 120, "inset": 24, "jitter": 34, "rows": 2, "row_gap": 60 },')
out.append('\t"collision": { "tree_radius": 9, "great_tree_radius": 14, "kind_radius": {"crystal_spire": 10, "bell_flower": 6, "spore_stalk": 5}, "pond_blocks": false, "body_radius": 6, "margin": 2 },')
out.append('\t"camera_zoom": 1.35,')
out.append('\t"crowd": {"crowded": 8},')      # (people are drawn finely here: about 8 MB each, 4 once there are more than this)
out.append('\t"path_meander": 6,')
out.append('\t"shy": %s,' % json.dumps(SHY))
out.append('\t"fences": [\n%s\n\t],' % block(WATERSIDE))
out.append('\t"understory_clear": %s,' % json.dumps(CLEAR))
out.append('\t"ground_color": [0.02, 0.03, 0.07],')
out.append('\t"art": %s,' % json.dumps(ART, indent="\t").replace("\n", "\n\t"))
out.append('\t"atmosphere": %s,' % json.dumps(ATMOSPHERE, separators=(", ", ": ")))
out.append('\t"player_spawn": %s,' % json.dumps(PLAYER_SPAWN))
out.append('\t"companion_spawn": %s,' % json.dumps(COMPANION_SPAWN))
out.append('\t"ponds": [\n%s\n\t],' % block(PONDS))
out.append('\t"paths": [\n%s\n\t],' % block(path_objs))
out.append('\t"landmarks": [\n%s\n\t],' % block(LANDMARKS))
out.append('\t"trees": [\n%s\n\t],' % block(TREES))
out.append('\t"props": [\n%s\n\t],' % block(ALL_PROPS))
# LIVING ON THE PLANET (docs/worlds/nocthollow.md): its one item, its benches, and the world director's own block.
out.append('\t"items": [\n%s\n\t],' % block(ITEMS))
out.append('\t"seats": [\n%s\n\t],' % block(SEATS))
out.append('\t"sit_lines": %s,' % json.dumps(SIT_LINES))
out.append('\t"nh": %s,' % json.dumps(NH, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
# This world's one SECRET (docs/home-world-and-secrets-design.md, W-2): stillness by the Mere.
out.append('\t"_secret_comment": %s,' % json.dumps(SECRET_COMMENT))
out.append('\t"secret": %s,' % json.dumps(SECRET, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
out.append('\t"ambient_pals": [\n%s\n\t],' % block(CREATURES))
# The way home: a small portal inside the landing's ring of rune-stones, just west of where you arrive. Like every way home it
# sets you down at the Vale's Gateway (its id is WorldRouter.HUB_GATEWAY_ID on the client).
out.append('\t"portals": [\n%s\n\t]' % block(PORTALS))
out.append("}")
text = "\n".join(out) + "\n"

# ── validate ─────────────────────────────────────────────────────────────────────────────────────────
d = json.loads(text)
ids = [p["id"] for p in d["props"]] + [c["id"] for c in d["ambient_pals"]]
assert len(ids) == len(set(ids)), "duplicate ids"
for p in d["props"]:
    assert bool(p.get("interactive")) == bool(p.get("lore")), "interactive iff lore: %s" % p["id"]
    if p.get("flare"):
        assert p.get("interactive"), "a flare prop must be touchable: %s" % p["id"]
    x, y = p["position"]
    assert BOUNDS_MIN[0] < x < BOUNDS_MAX[0] and BOUNDS_MIN[1] < y < BOUNDS_MAX[1], p["id"]
# the living pieces stand clear of the water and the growths
for st in d["seats"]:
    assert on_land(st["at"][0], st["at"][1], 10), st["id"]
    for t in d["trees"]:
        assert math.hypot(t[0] - st["at"][0], t[1] - st["at"][1]) > 18, "a growth on seat %s" % st["id"]
for sp in d["nh"]["starfall"]["spots"] + d["nh"]["starfall"]["mere_spots"]:
    for t in d["trees"]:
        assert math.hypot(t[0] - sp[0], t[1] - sp[1]) > 22, "a growth where a star lands %s" % sp
    for p in d["props"]:
        assert math.hypot(p["position"][0] - sp[0], p["position"][1] - sp[1]) > 18, "a prop where a star lands %s" % sp
for i in d["items"]:
    assert 1260 <= i["id"] <= 1279 and i["key"].startswith("nh_"), i
assert len(d["fences"]) < 420, len(d["fences"])
print("the water's edge:", len(d["fences"]), "lengths")
print("living: seats", len(d["seats"]), "| star spots", len(d["nh"]["starfall"]["spots"]), "+",
      len(d["nh"]["starfall"]["mere_spots"]), "| blooms", sum(1 for p in d["props"] if p["type"] == "lumen_bloom"))
kinds = {}
for t in d["trees"]:
    k = t[2] if len(t) > 2 else "tree"
    kinds[k] = kinds.get(k, 0) + 1
print("props:", len(d["props"]), "| interactive:", sum(1 for p in d["props"] if p.get("interactive")),
      "| flare:", sum(1 for p in d["props"] if p.get("flare")), "| trees:", kinds,
      "| creatures:", len(d["ambient_pals"]))
for path in ["server/priv/world_seeds/nocthollow.json", "gates-of-elyra/tests/world_fixtures/nocthollow.json"]:
    open(path, "w").write(text)
print("wrote both files")
