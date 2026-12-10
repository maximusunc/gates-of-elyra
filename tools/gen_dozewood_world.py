#!/usr/bin/env python3
"""Generate DOZEWOOD, the drowsy forest, as a world spec.

A modest (3200 x 2400), walk-and-nap world: mossy hollows, hammocks strung between posts, hanging lamps of
slow pale light, round heavy trees and willows trailing their vines, held at a long lilac dusk. Everything
here moves at half speed (slow wind, slow motes, a slow day cycle). No goal, no puzzle: a place to nap.

Its one SECRET (docs/home-world-and-secrets-design.md, "Dozewood"): a place your companion dreams of.
Reveal type "dream". Your companion only dozes off somewhere it feels safe: in one of four authored NAP
SPOTS (cushioned hollows), after a pet it welcomed, with you beside it and still, and calm (DreamGate, the
numbers are the `reveal` block below). Asleep, it dreams: a thought bubble shows a small picture of a
landmark, the Crooked Arch (always that one, a fixed authored choice). Walk there together, awake, and a
dream-lantern is waiting under it; examining it claims the secret as usual. Four other distinctive
landmarks stand elsewhere (a pond with three stones, a lantern log, a ring of toadstools, a sleeping
boulder), so the picture is something to recognise, not just to follow.

THE HOLLOW FIRE (docs/dozewood-replay-design.md, "Third pass", A): a fire ringed by logs near the landing, the
world's place to sit and be together. The spec's `seats` (SeatLogic) are its logs, every toadstool seat and both
hammocks; its `hangout` block holds the fire (FireCircle: it burns brighter the more people sit round it, and the
dreams of the sitters' companions drift up in its smoke) and the gestures offered while you sit (wave, yawn, hum).

Hand-authored: regions, ponds, the nap spots, the landmarks, every lore line, the art override, the
secret. Procedural (seeded, so re-running reproduces it): the scatter of trees and props, kept clear of
the landmarks, nap spots, ponds and the landing.

Art assets come from gates-of-elyra/tools/gen_dozewood.py. Writes the server seed and the client test fixture.
Run from the repo root:  python3 tools/gen_dozewood_world.py
"""
import json
import math
import random

random.seed(0xD07E0)

BOUNDS_MIN = (-1600, -1200)
BOUNDS_MAX = (1600, 1200)
PLAYER_SPAWN = [0, 900]
COMPANION_SPAWN = [-30, 930]
PORTALS = [
    {"id": "dozewood_way_home", "type": "portal", "position": [-160, 900], "color": [0.78, 0.74, 1.0], "label": "the way back to the Vale",
     "target_world": "11111111-1111-1111-1111-111111111111", "target_portal": "vale_gateway"},
]

REGIONS = [
    ("drowse_landing",  (-500, 640),   (500, 1200),   (0.80, 0.80, 0.98)),
    ("burrow_banks",    (500, 640),    (1600, 1200),  (0.84, 0.80, 0.94)),
    ("moss_hollows",    (-1600, -100), (-500, 1200),  (0.74, 0.86, 0.86)),
    ("lullaby_water",   (-500, -250),  (350, 640),    (0.74, 0.84, 0.96)),
    ("hammock_wood",    (350, -350),   (1600, 640),   (0.86, 0.82, 0.94)),
    ("yawning_rise",    (350, -1200),  (1600, -350),  (0.78, 0.78, 0.96)),
    ("lampwick_reach",  (-1600, -1200), (-500, -100), (0.90, 0.84, 0.88)),
    ("quiet_end",       (-500, -1200), (350, -250),   (0.80, 0.84, 0.94)),
]

WATER = [0.17, 0.30, 0.34]
PONDS = [
    {"center": [-60, 200], "radius": 190, "color": WATER},
    {"center": [-230, 130], "radius": 120, "color": WATER},
    {"center": [110, 280], "radius": 110, "color": WATER},
    {"center": [1010, -780], "radius": 85, "color": WATER},     # the pond of three stones
    {"center": [-700, -120], "radius": 70, "color": WATER},
]

LANDMARKS = [   # great trees, for finding your way by
    {"type": "great_tree", "position": [-1300, 700]},
    {"type": "great_tree", "position": [1250, 100]},
    {"type": "great_tree", "position": [350, -1000]},
]

# ── the nap spots: cushioned hollows ─────────────────────────────────────────────────────────────────
NAP_SPOTS = [(-380, 770), (-1050, 420), (820, 280), (-780, -560)]
# ── the landmarks (the arch is the one it dreams of) ─────────────────────────────────────────────────
ARCH = (-60, -960)
SECRET_POS = (-58, -954)
POND_STONES_CENTER = (1010, -780)
LANTERN_LOG = (-1180, -760)
TOAD_RING = (-1290, 160)
SLEEPER = (1250, 560)
STONES = [(POND_STONES_CENTER[0] + 124 * math.cos(math.radians(a)), POND_STONES_CENTER[1] + 124 * math.sin(math.radians(a)))
          for a in (-150, -30, 90)]

# ── the Hollow Fire: a place to sit together, near where you arrive ───────────────────────────────────
FIRE = (250, 790)          # the pit's ground point; its flames stand FIRE_LIFT px above it
FIRE_LIFT = 8
FIRE_CLEAR = 92            # trees and scattered props are kept this far off (a clearing round the fire)
FIRE_LOGS = [              # (id, centre, which way the sitters face, their lift onto it: tuned by eye)
    ("fire_log_n", (FIRE[0], FIRE[1] - 44), "south", -4),   # facing you: the log is behind the hips
    ("fire_log_sw", (FIRE[0] - 48, FIRE[1] + 30), "north", -1),   # your back to the camera, on the log
    ("fire_log_se", (FIRE[0] + 48, FIRE[1] + 30), "north", -1),
]

# THE NIGHT GARDEN's bed (issue #184): just east of the fire's clearing, so it's in view of the logs. The spots match
# the bed sprite's soil dimples (tools/pixelart/dozewood.py, GARDEN_SPOTS, relative to its centre); the bed prop
# stands at the bed's centre + (0, half its height - 8), since a prop's sprite bottom sits 8 px below its point.
GARDEN = (366, 776)
GARDEN_HALF_H = 18
GARDEN_CLEAR = 72          # trees and props this near the bed's centre are dropped (after everything else is placed)
GARDEN_SPOTS = [[GARDEN[0] + dx, GARDEN[1] + dy + 2] for dx, dy in
                [(-32, -7), (-16, -7), (0, -7), (16, -7), (32, -7), (-24, 6), (-8, 6), (8, 6), (24, 6)]]
GARDEN_KINDS = {   # key -> (its name, a line about it when open, the colour of its soft light)
    "moonbell": ("moonbell", "Its pale bells hang down, as if it were listening for something.", [0.80, 0.88, 1.0]),
    "starcup": ("lilac starcup", "Five lilac points, and a little light pooled in the middle like a drop of dew.", [0.86, 0.74, 1.0]),
    "lampflower": ("lampflower", "It glows from inside, like a lamp somebody left on for you.", [1.0, 0.80, 0.50]),
    "hushrose": ("hushrose", "Its petals are curled in on each other, the way a sleeper curls.", [1.0, 0.76, 0.84]),
    "sleepwort": ("sleepwort", "A spray of tiny florets, each with a speck of light. It smells faintly of clean sheets.", [0.76, 1.0, 0.88]),
}


# What the other three hollows dream of, by turns (the Nightly Dream). `position` is the landmark (where you
# and your companion stand together); `gift` where its small lantern waits (clear of the thing itself).
DAILY_DREAMS = [
    {"key": "three_stones", "position": [1010, -630], "gift": [1045, -645],
     "picture": "res://assets/sprites/dz_dream_three_stones.png",
     "line": "Soft bubbles rise from it. In the biggest, a place: a still pond, and three smooth stones round it."},
    {"key": "lantern_log", "position": [-1180, -720], "gift": [-1150, -728],
     "picture": "res://assets/sprites/dz_dream_lantern_log.png",
     "line": "Soft bubbles rise from it. In the biggest, a place: a hollow log with a lamp glowing inside."},
    {"key": "toadstool_ring", "position": [-1290, 160], "gift": [-1290, 162],
     "picture": "res://assets/sprites/dz_dream_toadstool_ring.png",
     "line": "Soft bubbles rise from it. In the biggest, a place: a ring of small pale toadstools."},
    {"key": "sleeper_stone", "position": [1250, 600], "gift": [1226, 598],
     "picture": "res://assets/sprites/dz_dream_sleeper_stone.png",
     "line": "Soft bubbles rise from it. In the biggest, a place: a great mossy boulder with one eye shut."},
]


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
LAMP = (1.0, 0.90, 0.62)

NAP_LORE = [
    "A hollow in the moss, just the size of two, with a cushion someone left. It feels like a place where it's safe to close your eyes. Your companion might think so too, with a gentle pet and some quiet.",
    "A round dip in the moss, warm as a bed that's just been left. Whatever sleeps here sleeps well.",
    "A hollow between two roots, lined with soft lilac cloth. The moss around it has grown in a ring, to keep the draughts out.",
    "A hollow at the foot of a lamp, where the light is slow and low. Even you feel a little drowsy, standing next to it.",
]
SPECIAL = []
for i, (pos, lore) in enumerate(zip(NAP_SPOTS, NAP_LORE)):
    SPECIAL.append(prop("nap_%d" % (i + 1), "dz_nap_hollow", pos, WHITE, "a cushioned hollow", lore))
SPECIAL += [
    # the landmarks
    prop("lm_arch", "dz_crooked_arch", ARCH, WHITE, "a crooked arch",
         "An arch of old grey roots, grown crooked: one leg leans out, the top has slumped to the right. It frames nothing in particular, but the moss beneath it is a little brighter, as if something slept there."),
    prop("lm_lantern_log", "dz_lantern_log", LANTERN_LOG, LAMP, "a log with a lamp inside",
         "A hollow log, and a lamp glowing inside it, slow and pale. Somebody left it lit for whoever is sleeping in there. Nobody is.", solid=True, radius=12),
    prop("lm_toadstools", "dz_toadstool_ring", TOAD_RING, WHITE, "a ring of toadstools",
         "Seven small toadstools, standing in a ring round a dip in the moss. Nothing is inside the ring but the quiet."),
    prop("lm_sleeper", "dz_sleeper_stone", SLEEPER, WHITE, "a sleeping boulder",
         "A boulder with a blanket of moss pulled up to its brow, and one eye shut. You would swear it was breathing. You decide not to wake it.", solid=True, radius=14),
]
for i, (x, y) in enumerate(STONES):
    SPECIAL.append(prop("lm_stone_%d" % (i + 1), "dz_still_stone", (x, y), WHITE, "a smooth stone",
                        "One of three smooth stones set round the pond. They are warm, which a stone shouldn't be." if i == 0 else None,
                        solid=True, radius=6))
SPECIAL += [
    prop("landing_seat", "dz_cap_seat", (130, 940), WHITE, "a toadstool seat",
         "A flat-topped toadstool, exactly the right height for sitting. You sit. It is exactly right."),
    prop("landing_lamp", "dz_hanging_lamp", (-150, 880), LAMP, "a hanging lamp",
         "A paper lamp on a crook of wood. Its light comes and goes about once a breath, if you breathe slowly."),
    prop("hammock_1", "dz_hammock", (560, 560), WHITE, "a hammock",
         "A hammock slung between two posts. It sways a little when you look at it, as if it knew. There's just room for you, if you sit very still."),
    prop("hammock_2", "dz_hammock", (-1000, 800), WHITE, "a hammock",
         "A lilac hammock with a pillow already in it. The pillow has a dent in it, and the dent is still warm."),
    prop("sleepy_log", "dz_sleepy_log", (450, 300), WHITE, "a mossy log",
         "A log so mossy it has become a sofa. Something small has been sleeping on it for a hundred years, on and off.", solid=True, radius=10),
    prop("old_stone", "dz_moss_stone", (-1350, -350), WHITE, "a stone with a name worn off",
         "Letters were cut here once. Moss has gently put them to bed.", solid=True, radius=6),
]
# The fire's props join the list AFTER the scatter (FIRE_PROPS), so they don't move a single tree elsewhere.
FIRE_PROPS = [prop("hollow_fire", "dz_fire_pit", FIRE, LAMP, "the Hollow Fire",
                    "The Hollow Fire. It has been burning low for as long as anyone has been coming here, and nobody remembers "
                    "lighting it. It burns brighter the more people sit round it. Sit down; it's better company that way. A kettle "
                    "hangs over it on a crook of iron, humming to itself: bring it two herbs from the wood and it will brew you a cup.",
                    tags=["warm", "together"], solid=True, radius=14)]
FENCES = []
SEATS = []


def seat(id, at, face, off, pose=None, pose_lift=None):
    """A seat (SeatLogic). `pose` "lie" lies you down, head the way it faces; `pose_lift` raises the sitting or
    lying figure onto the seat (px)."""
    n = math.hypot(face[0], face[1]) or 1.0
    s = {"id": id, "at": [round(at[0]), round(at[1])], "face": [round(face[0] / n, 3), round(face[1] / n, 3)],
         "off": [round(off[0]), round(off[1])]}
    if pose is not None:
        s["pose"] = pose
    if pose_lift is not None:
        s["pose_lift"] = pose_lift
    SEATS.append(s)


FIRE_FLAME = (FIRE[0], FIRE[1] - FIRE_LIFT)
CAP_LIFT = 5          # ...onto a toadstool
HAMMOCK_LIFT = -3      # a lier's lift into a hammock's sling
for log_id, (lx, ly), facing, lift in FIRE_LOGS:
    FIRE_PROPS.append(prop(log_id, "dz_fire_log", (lx, ly), WHITE, "a log by the fire", solid=False))
    # The log blocks as a short capsule, so its seats can't be stood on by walking past: only sitting puts you there.
    FENCES.append({"from": [lx - 19, ly - 4], "to": [lx + 19, ly - 4], "thickness": 10})
    for k, dx in (("a", -11), ("b", 11)):
        at = (lx + dx, ly - 5)
        face = (FIRE_FLAME[0] - at[0], FIRE_FLAME[1] - at[1])
        # you get up off the back of the log, away from the fire
        off = (at[0], ly - 18) if facing == "south" else (at[0], ly + 9)
        seat("%s_%s" % (log_id, k), at, face, off, pose_lift=lift)

placed = [(p["position"][0], p["position"][1], 30) for p in SPECIAL]
for lm in LANDMARKS:
    placed.append((lm["position"][0], lm["position"][1], 70))
KEEP_CLEAR = [(ARCH[0], ARCH[1], 130), (SECRET_POS[0], SECRET_POS[1], 130), (LANTERN_LOG[0], LANTERN_LOG[1], 110),
              (TOAD_RING[0], TOAD_RING[1], 110), (SLEEPER[0], SLEEPER[1], 110), (POND_STONES_CENTER[0], POND_STONES_CENTER[1], 220)]
KEEP_CLEAR += [(x, y, 110) for x, y in NAP_SPOTS]


def clear(x, y, r):
    if not (BOUNDS_MIN[0] + 140 <= x <= BOUNDS_MAX[0] - 140 and BOUNDS_MIN[1] + 140 <= y <= BOUNDS_MAX[1] - 140):
        return False
    if math.hypot(x - PLAYER_SPAWN[0], y - PLAYER_SPAWN[1]) < 200:
        return False
    if any(math.hypot(x - pd["center"][0], y - pd["center"][1]) < pd["radius"] * 1.2 + r for pd in PONDS):
        return False
    if any(math.hypot(x - kx, y - ky) < kr + r for kx, ky, kr in KEEP_CLEAR):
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


def trees(region, n, kind, r=28):
    for x, y in scatter(region, n, r):
        TREES.append([x, y, kind])


def props(region, n, type, label, r=16, solid=None, radius=None, color=WHITE):
    for i, (x, y) in enumerate(scatter(region, n, r)):
        PROPS.append(prop("%s_%s_%d" % (region, type, i), type, (x, y), color, label, solid=solid, radius=radius))


def lamps(region, n):
    props(region, n, "dz_hanging_lamp", "a hanging lamp", r=20, color=LAMP)


for reg, rounds, oaks, willows, ferns, mounds in [
    ("moss_hollows", 38, 14, 34, 26, 14), ("lampwick_reach", 30, 12, 28, 18, 10), ("hammock_wood", 44, 16, 22, 20, 12),
    ("yawning_rise", 28, 10, 18, 14, 10), ("quiet_end", 22, 8, 18, 18, 8), ("lullaby_water", 10, 4, 14, 14, 6),
    ("drowse_landing", 12, 4, 10, 14, 6), ("burrow_banks", 24, 8, 16, 14, 10),
]:
    trees(reg, rounds, "round")
    trees(reg, oaks, "oak", 30)
    trees(reg, willows, "willow", 30)
    props(reg, ferns, "dz_fern_clump", "a fern")
    props(reg, mounds, "dz_moss_mound", "a mound of moss", r=18, solid=True, radius=8)
for reg, n in [("drowse_landing", 5), ("moss_hollows", 8), ("lampwick_reach", 9), ("hammock_wood", 8), ("yawning_rise", 5),
               ("quiet_end", 5), ("lullaby_water", 6), ("burrow_banks", 5)]:
    lamps(reg, n)
for reg, n in [("moss_hollows", 4), ("hammock_wood", 4), ("quiet_end", 2), ("burrow_banks", 3)]:
    props(reg, n, "dz_cap_seat", "a toadstool seat", r=18)
for reg, n in [("lampwick_reach", 3), ("yawning_rise", 3), ("moss_hollows", 3)]:
    props(reg, n, "dz_sleepy_log", "a mossy log", r=22, solid=True, radius=8)
props("yawning_rise", 4, "dz_moss_stone", "a mossy stone", r=18, solid=True, radius=6)

S = "res://assets/sprites/"

# The fire's clearing: drop any scattered tree or prop that fell in it (filtered after the scatter, so the rest of
# the forest is exactly as it was before the fire was added).
TREES = [t for t in TREES if math.hypot(t[0] - FIRE[0], t[1] - FIRE[1]) >= FIRE_CLEAR]
PROPS = [p for p in PROPS if math.hypot(p["position"][0] - FIRE[0], p["position"][1] - FIRE[1]) >= FIRE_CLEAR - 16]

ALL_PROPS = SPECIAL + FIRE_PROPS + PROPS

# ── DROWSE-TEA (issue #182): herbs growing wild, to brew at the kettle over the Hollow Fire ─────────────────────────
# Little pickups (Server.Harvest's `pickups`, like the Riverbank's stones): examine one and it's yours; it grows back a
# few minutes later for everyone. Placed AFTER the scatter with their own random stream, so not one tree moves. Each
# region grows the herb that suits it; a few grow by the landing so a newcomer finds some on the way to the fire.
HERB_KINDS = {"drowsy_blossom": "by the water and the landing", "moss_mint": "in the mossy hollows",
              "sleepbud": "under the lamps, at the quiet edges"}
HERB_REGIONS = [   # (region, kind, how many)
    ("drowse_landing", "drowsy_blossom", 2), ("drowse_landing", "moss_mint", 1), ("drowse_landing", "sleepbud", 1),
    ("lullaby_water", "drowsy_blossom", 4), ("burrow_banks", "drowsy_blossom", 2),
    ("moss_hollows", "moss_mint", 5), ("hammock_wood", "moss_mint", 4),
    ("lampwick_reach", "sleepbud", 4), ("quiet_end", "sleepbud", 3), ("yawning_rise", "sleepbud", 3),
]
HERB_CLEAR = 22    # px off any tree, prop, seat or other herb
herb_rng = random.Random(0x7EA)
solid_pts = [(t[0], t[1]) for t in TREES] + [tuple(p["position"]) for p in ALL_PROPS] + \
            [tuple(lm["position"]) for lm in LANDMARKS] + [tuple(st["at"]) for st in SEATS]


def herb_clear(x, y):
    if not (BOUNDS_MIN[0] + 180 <= x <= BOUNDS_MAX[0] - 180 and BOUNDS_MIN[1] + 180 <= y <= BOUNDS_MAX[1] - 180):
        return False
    if any(math.hypot(x - pd["center"][0], y - pd["center"][1]) < pd["radius"] * 1.1 + 18 for pd in PONDS):
        return False
    if math.hypot(x - FIRE[0], y - FIRE[1]) < FIRE_CLEAR - 10:
        return False
    if math.hypot(x - PLAYER_SPAWN[0], y - PLAYER_SPAWN[1]) < 60:
        return False
    for f in FENCES:
        if math.hypot(x - (f["from"][0] + f["to"][0]) / 2, y - (f["from"][1] + f["to"][1]) / 2) < 30:
            return False
    return all(math.hypot(x - px, y - py) >= HERB_CLEAR for px, py in solid_pts) and \
        all(math.hypot(x - h["position"][0], y - h["position"][1]) >= 60 for h in PICKUPS)


PICKUPS = []
herb_count = {}
for reg, kind, n in HERB_REGIONS:
    rmin, rmax = next((a, b) for rid, a, b, _ in REGIONS if rid == reg)
    if reg == "drowse_landing":   # the landing's grow between where you arrive and the fire
        rmin, rmax = (-120, 700), (420, 1000)
    got = 0
    for _ in range(4000):
        if got >= n:
            break
        x, y = round(herb_rng.uniform(rmin[0], rmax[0])), round(herb_rng.uniform(rmin[1], rmax[1]))
        if herb_clear(x, y):
            got += 1
            herb_count[reg] = herb_count.get(reg, 0) + 1
            PICKUPS.append({"id": "herb_%s_%d" % (reg, herb_count[reg]), "kind": kind, "position": [x, y]})
    assert got == n, "not enough room for herbs in %s" % reg

# Every toadstool seat is a real seat now ("exactly the right height for sitting"), and so is each hammock. They
# don't collide, so stopping right on one sits you down, the way Lingerlong's pool edge does.
# ── THE NIGHT GARDEN (issue #184): the bed beside the fire. Its clearing is cut AFTER the herbs are placed (they
# were laid out among the trees as they stood), so not one herb or other tree moves. ─────────────────────────────────
for h in PICKUPS:
    assert math.hypot(h["position"][0] - GARDEN[0], h["position"][1] - GARDEN[1]) >= GARDEN_CLEAR, "a herb in the bed"
TREES = [t for t in TREES if math.hypot(t[0] - GARDEN[0], t[1] - GARDEN[1]) >= GARDEN_CLEAR]
ALL_PROPS = [p for p in ALL_PROPS if math.hypot(p["position"][0] - GARDEN[0], p["position"][1] - GARDEN[1]) >= GARDEN_CLEAR - 16]
ALL_PROPS.append(prop("night_garden", "dz_garden_bed", (GARDEN[0], GARDEN[1] + GARDEN_HALF_H - 8), WHITE, "the Night Garden"))

for p in ALL_PROPS:
    x, y = p["position"]
    if p["type"] == "dz_cap_seat":
        seat(p["id"], (x, y - 1), (0, 1), (x, y + 14), pose_lift=CAP_LIFT)
    elif p["type"] == "dz_hammock":
        # lying in the sling, head on the pillow (at its west end)
        seat(p["id"], (x, y + 1), (-1, 0), (x, y + 16), pose="lie", pose_lift=HAMMOCK_LIFT)

# ── DEEP NIGHT's MOON-FLOWERS (issue #189): twelve kinds, each at its own fixed spot round the wood; four are open on
# any UTC day (MoonAlmanac / Server.MoonFlowers), and they only show at deep night on your own screen (lie a while in
# a hammock). Placed LAST, with their own random stream (not one tree, prop, herb or seat moves), clear of all of
# them, of the ponds, the fire, the garden and the landmarks, and well apart from each other. The art's frames are
# in this order (tools/pixelart/dozewood.py, MOON_KINDS). ────────────────────────────────────────────────────────────
MOON_FLOWERS = [   # key, name, region, the line it says when you find it open
    ("moonpenny", "moonpenny", "drowse_landing", "A round pale face, flat as a coin, held up to where the moon would be."),
    ("owl_lantern", "owl's lantern", "burrow_banks", "It hangs from its crook like a little lantern some owl forgot to take home."),
    ("hushbell", "hushbell", "lullaby_water", "A row of tiny blue bells. When the air moves they ring, too softly to hear."),
    ("silver_yawn", "silver yawn", "moss_hollows", "It opens upward, wide, exactly the way you do just before sleep."),
    ("starmoss", "starmoss", "moss_hollows", "A cushion of moss with tiny lights in it. One or two have drifted up into the air."),
    ("dreamthistle", "dreamthistle", "lampwick_reach", "A thistle gone soft with sleep. Its spines are only pretending now."),
    ("lullaby_lily", "lullaby lily", "quiet_end", "Three pale petals curled back, a little light in its throat, like a held note."),
    ("night_candle", "night-candle", "lampwick_reach", "A tall spike of florets, lit from the tip down, burning nothing at all."),
    ("mothwing", "mothwing", "hammock_wood", "Two dusty petals, folded like the wings of a moth come to rest."),
    ("sleepy_eye", "sleepy-eye", "yawning_rise", "A daisy with its eye half shut. It looks at you, then decides not to bother."),
    ("drift_poppy", "drift poppy", "burrow_banks", "A soft cupped poppy, its petals thin as the paper of an old letter."),
    ("pillowcap", "pillowcap", "yawning_rise", "A round puffy bloom, plump as a pillow somebody has just plumped."),
]
MOON_GLOWS = {   # the soft light under each (the art's glow colours, tools/pixelart/dozewood.py MOON_KINDS)
    "moonpenny": [0.90, 0.94, 1.0], "owl_lantern": [1.0, 0.86, 0.56], "hushbell": [0.66, 0.80, 1.0],
    "silver_yawn": [0.84, 0.80, 1.0], "starmoss": [0.66, 1.0, 0.84], "dreamthistle": [0.80, 0.64, 1.0],
    "lullaby_lily": [0.86, 0.94, 1.0], "night_candle": [1.0, 0.94, 0.66], "mothwing": [1.0, 0.78, 0.86],
    "sleepy_eye": [1.0, 0.96, 0.66], "drift_poppy": [1.0, 0.70, 0.66], "pillowcap": [0.90, 0.88, 1.0],
}
MOON_CLEAR = 24      # px off any tree, prop, seat, herb or landmark
MOON_APART = 260     # px between two moon-flowers
moon_rng = random.Random(0x400F)
moon_solids = [(t[0], t[1]) for t in TREES] + [tuple(p["position"]) for p in ALL_PROPS] + \
              [tuple(lm["position"]) for lm in LANDMARKS] + [tuple(st["at"]) for st in SEATS] + \
              [tuple(h["position"]) for h in PICKUPS] + [tuple(g) for g in GARDEN_SPOTS]
MOON_SPOTS = []


def moon_clear(x, y):
    if not (BOUNDS_MIN[0] + 200 <= x <= BOUNDS_MAX[0] - 200 and BOUNDS_MIN[1] + 200 <= y <= BOUNDS_MAX[1] - 200):
        return False
    if any(math.hypot(x - pd["center"][0], y - pd["center"][1]) < pd["radius"] * 1.1 + 24 for pd in PONDS):
        return False
    if math.hypot(x - FIRE[0], y - FIRE[1]) < FIRE_CLEAR + 20 or math.hypot(x - GARDEN[0], y - GARDEN[1]) < GARDEN_CLEAR + 20:
        return False
    if math.hypot(x - PLAYER_SPAWN[0], y - PLAYER_SPAWN[1]) < 120:
        return False
    if any(math.hypot(x - kx, y - ky) < kr * 0.6 for kx, ky, kr in KEEP_CLEAR):
        return False
    for f in FENCES:
        if math.hypot(x - (f["from"][0] + f["to"][0]) / 2, y - (f["from"][1] + f["to"][1]) / 2) < 40:
            return False
    return all(math.hypot(x - px, y - py) >= MOON_CLEAR for px, py in moon_solids) and \
        all(math.hypot(x - m[0], y - m[1]) >= MOON_APART for m in MOON_SPOTS)


for key, _name, reg, _line in MOON_FLOWERS:
    rmin, rmax = next((a, b) for rid, a, b, _ in REGIONS if rid == reg)
    for _ in range(6000):
        x, y = round(moon_rng.uniform(rmin[0], rmax[0])), round(moon_rng.uniform(rmin[1], rmax[1]))
        if moon_clear(x, y):
            MOON_SPOTS.append((x, y))
            break
    else:
        raise AssertionError("no room for the %s" % key)

# ── SHARED DREAMS and THE MOON-HOLLOW (issue #188): when two companions sleep in the same hollow they dream one dream,
# of a glade that is really there: tucked away in the far north-east corner of Yawning Rise, behind the trees. On an
# ordinary night it is just a shallow dip in the moss with seven pale stones in its rim; after a shared dream it lights
# up for you, and walking there with your companion leaves a gift. Placed LAST: the trees and props in its clearing are
# dropped (not one other thing moves). `MOON_HOLLOW` is the dip's centre; the prop's point is 3 px below it (a prop's
# sprite stands 8 px below its point, and the dip's sprite is 22 px tall). ─────────────────────────────────────────────
MOON_HOLLOW = (1300, -1000)
MOON_HOLLOW_CLEAR = 70
TREES = [t for t in TREES if math.hypot(t[0] - MOON_HOLLOW[0], t[1] - MOON_HOLLOW[1]) >= MOON_HOLLOW_CLEAR]
ALL_PROPS = [p for p in ALL_PROPS if math.hypot(p["position"][0] - MOON_HOLLOW[0], p["position"][1] - MOON_HOLLOW[1]) >= MOON_HOLLOW_CLEAR - 10]
ALL_PROPS.append(prop("moon_hollow", "dz_moon_hollow", (MOON_HOLLOW[0], MOON_HOLLOW[1] + 3), WHITE, "a dip in the moss",
                      "A wide dip in the moss, round as a bowl, with seven pale stones set in its rim. It is very quiet here. "
                      "Something about it makes you look up, though there's no moon in Dozewood."))

# ── ODD NIGHTS (issue #190): about one UTC day in six is odd (OddNights / Server.OddNights). On a SLEEPWALKER night a vast,
# gentle creature crosses the wood along this loop, its place a pure function of the shared clock (SleepwalkerPath), so
# everyone sees it in the same spot. It walks through the trees (it doesn't collide), never across water, and rests at
# four places in open moss, where it leaves a small gift when it moves on. The resting places are found AFTER everything
# else is placed (the nearest open spot to where it would like to rest): not one tree, prop, herb or flower moves. ─────────
SLEEPER_ROUTE = [   # (x, y, rests here?)
    (1150, 300, True), (760, -140, False), (640, -760, True), (120, -680, False), (-430, -840, False),
    (-930, -950, True), (-1260, -360, False), (-980, 120, True), (-860, 780, False), (-220, 1010, False),
    (520, 1000, False), (1060, 860, False),
]
SLEEPER_REST_CLEAR = 46     # px off any tree (its gift lies in open moss)
walker_solids = [(t[0], t[1]) for t in TREES] + [tuple(p["position"]) for p in ALL_PROPS] + \
                [tuple(lm["position"]) for lm in LANDMARKS] + [tuple(st["at"]) for st in SEATS] + \
                [tuple(h["position"]) for h in PICKUPS] + [tuple(m) for m in MOON_SPOTS]


def walker_rest_clear(x, y):
    if any(math.hypot(x - pd["center"][0], y - pd["center"][1]) < pd["radius"] + 60 for pd in PONDS):
        return False
    if math.hypot(x - FIRE[0], y - FIRE[1]) < FIRE_CLEAR + 60 or math.hypot(x - GARDEN[0], y - GARDEN[1]) < GARDEN_CLEAR + 60:
        return False
    return all(math.hypot(x - px, y - py) >= SLEEPER_REST_CLEAR for px, py in walker_solids)


SLEEPER_PTS = []
SLEEPER_RESTS = []
for i, (x, y, rests) in enumerate(SLEEPER_ROUTE):
    if rests:
        best = None
        for rr in range(0, 260, 6):   # rings outward from where it would like to rest
            for k in range(max(1, rr // 4)):
                a = k / max(1, rr // 4) * math.tau
                cx, cy = round(x + rr * math.cos(a)), round(y + rr * math.sin(a))
                if walker_rest_clear(cx, cy):
                    best = (cx, cy)
                    break
            if best:
                break
        assert best, "no open moss for the Sleepwalker to rest near (%d, %d)" % (x, y)
        x, y = best
        SLEEPER_RESTS.append(i)
    SLEEPER_PTS.append([x, y])
for i in range(len(SLEEPER_PTS)):   # never across water
    (ax, ay), (bx, by) = SLEEPER_PTS[i], SLEEPER_PTS[(i + 1) % len(SLEEPER_PTS)]
    for pd in PONDS:
        cx, cy = pd["center"]
        L2 = (bx - ax) ** 2 + (by - ay) ** 2
        t = max(0.0, min(1.0, ((cx - ax) * (bx - ax) + (cy - ay) * (by - ay)) / L2))
        assert math.hypot(ax + t * (bx - ax) - cx, ay + t * (by - ay) - cy) > pd["radius"] + 40, "the Sleepwalker would wade a pond"

# ── YOUR NOOK (issue #186): fourteen TREE-HOLLOW COTTAGES on the edge of the wood, each a great old tree with a round
# doorway, two small windows and one cosy room inside, which a player can make theirs (one each) and furnish from a short
# authored list (all free). Placed LAST: each cottage starts from a hand-picked spot round the edge of the wood and moves
# to the nearest place where its whole footprint (the trunk, the doorstep, the hammock and its tree, the stones by the
# door) is clear of every landmark, nap spot, pond, seat, lamp, herb, moon-flower, the Moon-Hollow and the Sleepwalker's
# route and resting places; then the trees, ferns and moss mounds in that footprint are dropped (not one other thing
# moves). `NOOKS` are the rooms' middles (the nook's point). Everything below is relative to that point.
#
# The trunk's WALLS are fences (invisible segment solids) round an ellipse COT_RX x COT_RY (the wall's middle line,
# COT_WALL thick: the art's inner wall is 4 px in, its bark 4 px out), with a gap COT_DOOR_GAP each side of the
# doorway. The point is snapped to the companion's 24 px route grid (a cell's middle on the doorway's line and on the
# room's middle row; the grid starts at the world's corner), so its routing always sees a way in through the door.
NOOK_PREFER = [
    (-1330, -960), (-760, -1000), (-330, -1000), (620, -1000), (1360, -640), (1370, -160), (1370, 330),
    (1320, 840), (880, 1010), (-560, 1010), (-1020, 1010), (-1380, 560), (-1380, -60), (-1380, -560),
]
COT_RX, COT_RY = 60, 36       # the wall's middle line
COT_WALL = 8
COT_DOOR_GAP = 19             # the walls stop this far each side of the doorway's middle
COT_TREE = (122, 16)          # the neighbouring tree the hammock is slung to
NAV_CELL = 24
# The footprint: circles (dx, dy, r) round the point that must be clear of everything else, and that the trees, ferns
# and moss mounds inside are dropped from: the trunk and its crown, the stones by the door, the doorstep and the way up
# to it, the hammock and its tree.
COT_ZONE = [(0, 0, 80), (-44, 36, 42), (44, 34, 40), (0, 66, 30), (100, 20, 44)]
NOOK_APART = 340
NOOK_DROP_TYPES = {"dz_fern_clump", "dz_moss_mound"}
nook_fixed = [tuple(p["position"]) for p in ALL_PROPS if p["type"] not in NOOK_DROP_TYPES] + \
             [tuple(lm["position"]) for lm in LANDMARKS] + [tuple(st["at"]) for st in SEATS] + \
             [tuple(pt["position"]) for pt in PORTALS]
nook_soft = [tuple(h["position"]) for h in PICKUPS] + [tuple(m) for m in MOON_SPOTS] + \
            [tuple(SLEEPER_PTS[i]) for i in SLEEPER_RESTS]


def _seg_dist(px, py, a, b):
    (ax, ay), (bx, by) = a, b
    L2 = (bx - ax) ** 2 + (by - ay) ** 2 or 1.0
    t = max(0.0, min(1.0, ((px - ax) * (bx - ax) + (py - ay) * (by - ay)) / L2))
    return math.hypot(ax + t * (bx - ax) - px, ay + t * (by - ay) - py)


def nook_clear(x, y, placed_nooks):
    if not (BOUNDS_MIN[0] + 110 <= x <= BOUNDS_MAX[0] - 190 and BOUNDS_MIN[1] + 170 <= y <= BOUNDS_MAX[1] - 110):
        return False
    if math.hypot(x - MOON_HOLLOW[0], y - MOON_HOLLOW[1]) < 260 or math.hypot(x - PLAYER_SPAWN[0], y - PLAYER_SPAWN[1]) < 300:
        return False
    if math.hypot(x - FIRE[0], y - FIRE[1]) < 300 or math.hypot(x - GARDEN[0], y - GARDEN[1]) < 260:
        return False
    for dx, dy, r in COT_ZONE:
        zx, zy = x + dx, y + dy
        if any(math.hypot(zx - pd["center"][0], zy - pd["center"][1]) < pd["radius"] * 1.1 + r + 10 for pd in PONDS):
            return False
        if any(math.hypot(zx - kx, zy - ky) < kr + r for kx, ky, kr in KEEP_CLEAR):
            return False
        if any(math.hypot(zx - px, zy - py) < r + 22 for px, py in nook_fixed):
            return False
        if any(math.hypot(zx - px, zy - py) < r + 10 for px, py in nook_soft):
            return False
        if any(_seg_dist(zx, zy, SLEEPER_PTS[i], SLEEPER_PTS[(i + 1) % len(SLEEPER_PTS)]) < r + 40 for i in range(len(SLEEPER_PTS))):
            return False
    return all(math.hypot(x - nx, y - ny) >= NOOK_APART for nx, ny in placed_nooks)


def _snap(v, origin):
    """The nearest route-grid cell middle to v (the grid starts at `origin`, NAV_CELL px cells)."""
    return origin + NAV_CELL // 2 + NAV_CELL * round((v - origin - NAV_CELL // 2) / NAV_CELL)


NOOKS = []
for px_, py_ in NOOK_PREFER:
    sx, sy = _snap(px_, BOUNDS_MIN[0]), _snap(py_, BOUNDS_MIN[1])
    cands = [(sx + i * NAV_CELL, sy + j * NAV_CELL) for i in range(-18, 19) for j in range(-18, 19)]
    cands.sort(key=lambda p: (math.hypot(p[0] - px_, p[1] - py_), p))
    best = next((p for p in cands if math.hypot(p[0] - px_, p[1] - py_) <= 430 and nook_clear(p[0], p[1], NOOKS)), None)
    assert best, "no room for a cottage near (%d, %d)" % (px_, py_)
    NOOKS.append(best)


def in_zone(x, y, nx, ny, grow=0):
    return any(math.hypot(x - (nx + dx), y - (ny + dy)) < r + grow for dx, dy, r in COT_ZONE)


TREES = [t for t in TREES if not any(in_zone(t[0], t[1], nx, ny) for nx, ny in NOOKS)]
ALL_PROPS = [p for p in ALL_PROPS if p["type"] not in NOOK_DROP_TYPES or
             not any(in_zone(p["position"][0], p["position"][1], nx, ny, 6) for nx, ny in NOOKS)]
for nx, ny in NOOKS:
    # the neighbouring tree, for the hammock
    TREES.append([nx + COT_TREE[0], ny + COT_TREE[1], "oak"])
    # the walls: the ellipse's middle line from one side of the doorway round the back to the other
    a0 = math.acos(COT_DOOR_GAP / COT_RX)            # the doorway's right edge (y south)
    a_from, a_to = math.pi - a0, 2 * math.pi + a0     # left edge, round through the back, to the right edge
    n = 14
    pts = [(nx + COT_RX * math.cos(a_from + (a_to - a_from) * k / n), ny + COT_RY * math.sin(a_from + (a_to - a_from) * k / n))
           for k in range(n + 1)]
    for (ax, ay), (bx, by) in zip(pts[:-1], pts[1:]):
        FENCES.append({"from": [round(ax, 1), round(ay, 1)], "to": [round(bx, 1), round(by, 1)], "thickness": COT_WALL})
# the floor: a flat prop (its sprite is centred on the room; a prop's sprite bottom sits 8 px below its point)
COT_FLOOR_H = 2 * 40 + 2
for i, (nx, ny) in enumerate(NOOKS):
    ALL_PROPS.append(prop("nook_%d" % (i + 1), "dz_cottage_floor", (nx, ny + COT_FLOOR_H // 2 - 8), WHITE, "a cottage floor"))
# THE FIRE PIT (second pass, 2026-11-30): a small ring of stones in front of each cottage, south-east of the door: clear
# of the doorstep and the way up to it, of the hammock's spot, and inside the footprint (so nothing else was there). Cold
# ash while the cottage is free; lit while someone has made it theirs (NookView draws the fire over it). It blocks like a
# small prop. The few trees just outside the footprint that would stand in it are dropped (not one other thing moves).
COT_PIT = (44, 66)
COT_PIT_CLEAR = 24
TREES = [t for t in TREES if not any(math.hypot(t[0] - nx - COT_PIT[0], t[1] - ny - COT_PIT[1]) < COT_PIT_CLEAR for nx, ny in NOOKS)]
for i, (nx, ny) in enumerate(NOOKS):
    ALL_PROPS.append(prop("nook_pit_%d" % (i + 1), "dz_nook_pit", (nx + COT_PIT[0], ny + COT_PIT[1]), WHITE, "a little fire pit",
                          solid=True, radius=9))

# The cottage and what goes where, relative to the room's middle. Each thing to do is a thing to tap, its examine bubble
# naming the action (third pass, 2026-12-01): a free cottage's door ("Make it yours"), the little plan pinned to your own
# one's back wall ("Arrange"), its chair and its hammock ("Settle in" in your own, else "Sit" / "Lie down").
NOOK_COTTAGE = {
    "atlas": S + "dz_cottage.png", "frame": [176, 204], "foot": [88, 150],
    "frames": {"trunk": 0, "canopy_a": 1, "canopy_b": 2, "canopy_c": 3, "lit": 4, "tag": 5, "back": 6, "strip": 7},
    "front": 40,                   # the trunk's front edge (its sort line; the cutaway strip's too)
    "back": -30,                   # where the back wall meets the floor (the cutaway's back, and what hangs on it)
    "inside": [56, 33],            # the room, for the cutaway: an ellipse round the middle (the doorway counts)
    "behind": [88, 150],           # walking behind the crown (this far each side, this far up) fades it
}
NOOK_LAYOUT = {"seat": [-30, -12], "lamp": [26, -29], "shelf": [-24, -29], "pot": [40, -6], "rest": [87, 24],
               "pit": list(COT_PIT), "plan": [42, -27]}
NOOK_SEATS = {
    # the armchair (the "cushion" slot, so arrangements kept from the nooks still read) and the log bench, inside on the
    # same place; the hammock outside, slung to the next tree. `offer: false`: each is sat on through its own bubble, not
    # the use button's ordinary "Sit".
    "cushion": {"at": [-30, -12], "face": [0, 1], "off": [-30, 5], "offer": False, "pose_lift": 4},
    "bench": {"at": [-30, -12], "face": [0, 1], "off": [-30, 5], "offer": False, "pose_lift": 2},
    "hammock": {"at": [87, 24], "face": [-1, 0], "off": [87, 40], "offer": False, "pose": "lie", "pose_lift": HAMMOCK_LIFT},
}
NOOK_SLOTS = [   # each slot's authored choices (all free); the first listed of the `default`
    {"key": "cushion", "name": "A seat", "default": "moss", "choices": [
        {"key": "lilac", "name": "Lilac armchair"}, {"key": "moss", "name": "Moss armchair"},
        {"key": "amber", "name": "Amber armchair"}, {"key": "bench", "name": "Log bench"}, {"key": "none", "name": "None"}]},
    {"key": "lamp", "name": "A light", "default": "none", "choices": [
        {"key": "paper", "name": "Paper lamp"}, {"key": "jar", "name": "Lantern in a jar"}, {"key": "none", "name": "None"}]},
    {"key": "rest", "name": "Outside", "default": "hammock", "choices": [
        {"key": "hammock", "name": "Hammock"}, {"key": "none", "name": "None"}]},
    {"key": "shelf", "name": "Shelf", "default": "none", "choices": [
        {"key": "shelf", "name": "A shelf for a find"}, {"key": "none", "name": "None"}]},
    {"key": "pot", "name": "A plant", "default": "none", "choices": [
        {"key": "moss", "name": "Moss"}, {"key": "sleepbud", "name": "Sleepbuds"}, {"key": "fern", "name": "Fern"},
        {"key": "none", "name": "None"}]},
]

# NOOK ACTIVITIES (Dozewood, "Nook activities, as built"): tapping your OWN chair or hammock ("Settle in") sits you down and offers these
# (`seats`: the nook seats each can be done on). Reading opens one of the storybooks in data/nook_books.json.
NOOK_ACTIVITIES = {
    "kinds": [
        {"key": "read", "name": "Read", "blurb": "A storybook from the little shelf, about the wood.",
         "seats": ["cushion", "bench", "hammock"]},
        {"key": "knit", "name": "Knit", "blurb": "Something soft, a row at a time. A few minutes' knitting.",
         "seats": ["cushion", "bench"]},
        {"key": "whittle", "name": "Whittle", "blurb": "A little figure out of a bit of wood. A few minutes' carving.",
         "seats": ["cushion", "bench"]},
        {"key": "watch", "name": "Watch the night", "blurb": "Lie back in the hammock and look up at the sky for a while.",
         "seats": ["hammock"]},
    ],
    # WATCHING THE NIGHT (from the hammock): your view (only yours) goes first person, by your EYES (NookWatch): they
    # close on the wood over `close` s, stay shut `dark` s while the sky takes over, then open by the `blink` keys ([s,
    # how shut]: a slow first blink half-open and shut again, then fully open), the sky a little out of focus for `focus`
    # s. You're looking up from the start: the eye `eye` units over the hammock, `pitch_to` degrees up through a `lens`; a
    # few trees within `reach` frame the edges (the nearest in each of `max_trees` directions, crowns out past `edge_min`
    # of the way to the edge). Stop or get up: they close over the sky (`close_out`), the wood is back while they're shut
    # (`dark_out`) and they open on it (`open_out`). Now and then a SHOOTING STAR: the first `star_first` s after your eyes
    # open, then every `star_every` s, each crossing the WHOLE view (off one side to off the other, `star_slant` degrees
    # below level, a tail `star_tail` of the view's height long) in `star_dur` s. `sky`: the night's colours and what's in it
    # (NightWatchView, assets/dz_night_sky.gdshader).
    "watch": {"close": 0.7, "dark": 0.45, "blink": [[0.9, 0.55], [0.35, 0.55], [0.5, 1.0], [0.25, 1.0], [1.5, 0.0]],
              "close_out": 0.8, "dark_out": 0.3, "open_out": 1.0, "focus": 4.5,
              "star_first": [2.5, 6.0], "star_every": [15.0, 40.0], "star_dur": [1.0, 1.4], "star_tail": 0.32,
              "star_slant": [6.0, 15.0],
              "eye": 11, "pitch_to": -84, "lens": 118, "reach": 320, "max_trees": 5, "edge_min": 0.6, "glance_every": 6.0,
              "sky": {"top": [0.05, 0.06, 0.16], "edge": [0.20, 0.16, 0.34], "band": [0.62, 0.58, 0.86],
                      "moon": [0.98, 0.95, 0.86], "moon_at": [0.24, -0.22], "cloud": [0.16, 0.13, 0.26],
                      "leaf": [0.03, 0.04, 0.08], "rim": [0.22, 0.20, 0.38], "fireflies": 14}},
    # KNITTING: a piece takes `seconds` of sitting at it (kept if you stop; Server.NookActivities). The yarn's colours
    # are the wardrobe's own dye names and swatches (data/cosmetics.json, top_color).
    "knit": {
        "seconds": 180,
        "pieces": [
            {"key": "scarf", "name": "Scarf", "label": "a %s scarf"},
            {"key": "beanie", "name": "Beanie", "label": "a %s beanie"},
            {"key": "mittens", "name": "Mittens", "label": "a pair of %s mittens"},
            {"key": "throw", "name": "Little throw", "label": "a little %s throw"},
        ],
        "colors": [
            {"key": "river", "name": "river", "rgb": [0.196, 0.373, 0.627]},
            {"key": "clay", "name": "clay", "rgb": [0.647, 0.216, 0.216]},
            {"key": "moss", "name": "moss", "rgb": [0.216, 0.51, 0.294]},
            {"key": "violet", "name": "violet", "rgb": [0.49, 0.314, 0.627]},
            {"key": "gold", "name": "gold", "rgb": [0.784, 0.608, 0.196]},
        ],
    },
    # WHITTLING: a little figure, `seconds` of sitting at it (like knitting). `companion: true` subjects are the animals
    # your companion can wear: the sheet offers whichever it is wearing right now ("Your companion: a fox").
    "whittle": {
        "seconds": 180,
        "subjects": [
            {"key": "fox", "name": "Fox", "label": "a little carved fox", "companion": True},
            {"key": "cat", "name": "Cat", "label": "a little carved cat", "companion": True},
            {"key": "rabbit", "name": "Rabbit", "label": "a little carved rabbit", "companion": True},
            {"key": "bird", "name": "Bird", "label": "a little carved bird", "companion": True},
            {"key": "wolf", "name": "Wolf", "label": "a little carved wolf", "companion": True},
            {"key": "owl", "name": "Owl", "label": "a little carved owl"},
            {"key": "mushroom", "name": "Mushroom", "label": "a carved toadstool"},
            {"key": "sleepwalker", "name": "The Sleepwalker", "label": "a little carved Sleepwalker, nightcap and all"},
        ],
    },
    # ON SHOW: up to `spots` things you've made, each on a small flat stone outside by the door, for passers-by (`at`,
    # from the room's middle), from the made-things atlas (one frame each; knitted pieces tinted with their yarn).
    "show": {
        "spots": 3, "at": [[-60, 42], [-45, 51], [-29, 56]],
        "atlas": "res://assets/sprites/dz_nook_made.png", "frame": [22, 22], "foot": [11, 20],
        "frames": {"stand": 0, "scarf": 1, "beanie": 2, "mittens": 3, "throw": 4, "carve_fox": 5, "carve_cat": 6,
                   "carve_rabbit": 7, "carve_bird": 8, "carve_wolf": 9, "carve_owl": 10, "carve_mushroom": 11,
                   "carve_sleepwalker": 12},
    },
    "lines": {
        "settle_hint": "Your own nook. Settle in, if you'd like to stay a while.",
        "shelf": "A little shelf of storybooks, a bit dog-eared. Somebody loved these.",
        "read": "You open %s. Your companion curls up against your side to listen.",
        "read_again": "You find your place in %s. Your companion settles against your side.",
        "read_close": "You close the book on your finger, keeping your place.",
        "read_end": "The end. You close the book softly. Your companion sighs, content.",
        "knit": "You cast on %s. The needles click softly; your companion watches the yarn, very interested.",
        "knit_again": "You pick up %s where you left off. Click, click.",
        "knit_stop": "You tuck the needles into the yarn. It'll keep till you're back.",
        "knit_done": "You cast off: %s, soft as moss. You could put it on show in your nook (Arrange).",
        "whittle": "You start on %s. Curls of wood drop into your lap; your companion sniffs one.",
        "whittle_again": "You pick up %s again and find where the knife left off.",
        "whittle_stop": "You fold the knife away and pocket the carving. It'll keep.",
        "whittle_done": "There: %s. You blow the last shavings off it. You could put it on show in your nook (Arrange).",
        "watch": "Lie back and close your eyes a moment. When you open them, the sky is full of stars. Your companion curls up under the hammock.",
        "watch_stop": "You close your eyes for a moment, and open them on the wood again.",
        "watch_star": "A shooting star.",
        "watch_sleepwalker": "Far off between the trees, something very big is walking in its sleep.",
        "watch_upside_down": "The lamps hang from the moss tonight, and the ponds are full of stars.",
        "watch_whale": "High over the wood, a whale of paper lanterns swims slowly by.",
        "made_away": "Sit in your own nook to work at it.",
        "left_min": "about %d min to go",
        "left_one": "about a minute to go",
        "left_soon": "nearly done",
        "left_done": "finishing off",
        "on_show": "On show",
        "on_show_none": "Things you knit or whittle can go on show here.",
    },
}

# What sitting down says the first couple of times (SeatDirector; the fire's logs say the fire's own words).
SIT_LINES = [
    "You sit down. Nobody here is in a hurry, least of all the moss.",
    "You sit for a while. Your companion settles beside you.",
    "A good place to sit. The dusk carries on without you.",
]
GESTURES = ["wave", "yawn", "hum"]
AUDIO = "res://assets/audio/"
CHIMES_AT = (172, 762)   # west of the fire, in its clearing (the posts' feet)
HANGOUT = {
    "fire": {
        "id": "hollow_fire", "center": list(FIRE_FLAME), "seat_prefix": "fire_log_",
        "embers": 0.22, "per_sitter": 0.26, "rise_seconds": 6.0, "fall_seconds": 45.0,
        "tell_every": 7.0, "tell_first": 2.5,
        # what a companion may have dreamed of, and its picture (DozeDirector's dream; all five are baked)
        "dreams": {lm: S + "dz_dream_%s.png" % lm for lm in ["crooked_arch", "three_stones", "lantern_log", "toadstool_ring", "sleeper_stone",
                                                             "moon_hollow"]},
        "lines": {
            "sit": "You sit down by the fire. It's warm, and nobody here is in a hurry.",
            "dream": "Your companion watches the smoke. Something it dreamed drifts up in it.",
            "friend_dream": "A picture drifts up in the smoke: somebody's companion has been dreaming.",
            "no_dream": "Your companion curls up by the fire and watches the smoke. If it had napped somewhere safe and dreamed, you might see the dream drift up in it.",
        },
    },
    "gestures": GESTURES,
    # the hum gesture's soft note (Ab major pentatonic, like the chimes: gates-of-elyra/tools/gen_chimes.py)
    "hum": {"sounds": [AUDIO + "dz_hum_%d.ogg" % i for i in range(3)], "volume_db": -16},
    # the hanging chimes beside the fire (issue #185): tap one, examine it, or Use near them ("Ring")
    "chimes": {"id": "fire_chimes", "at": list(CHIMES_AT), "count": 6, "spacing": 7, "reach": 40,
               "sounds": [AUDIO + "dz_chime_%d.ogg" % i for i in range(6)], "volume_db": -14},
    # DROWSE-TEA (issue #182): the kettle hangs over the fire (FireView draws it). Near it (or sat round the fire) Use
    # says "Brew" with `herbs` herbs in your bag (Server.Tea picks them from your biggest stacks): one cup of drowse-tea,
    # a real item. Sip it while seated, anywhere (data/tea.json has the day's flavour, what it does and the words).
    "tea": {
        "kettle": [FIRE_FLAME[0], FIRE_FLAME[1] - 22], "reach": 72, "herbs": 2,
        "lines": {
            "brewed": "The kettle hums, then sings. You pour a cup of %s. It's on your hotbar.",
            "need": "The kettle hums to itself. Bring it two herbs from the wood (blossoms, moss-mint, sleepbuds) and it will brew you a cup.",
            "first_herb": "A herb for the kettle. Two of them make a cup of drowse-tea, over by the fire.",
        },
    },
    # THE NIGHT GARDEN (issue #184): a shared bed beside the fire. Standing by an empty spot with `herbs` herbs, Use says
    # "Plant" (or tap / examine the spot): the server takes the herbs (the seed) and the sprout shows for everyone at
    # once, with a little mossy tag naming who planted it. It opens after Server.Garden's grow_ms (an hour), stays
    # open most of a day, wilts, and the spot is free again. One seed each a UTC day. `kinds` are what a seed may
    # become (the atlas's rows, in order); the client works out each planting's stage from when it was planted.
    "garden": {
        "id": "night_garden", "center": list(GARDEN), "spots": GARDEN_SPOTS, "herbs": 2, "reach": 30, "notice": 160,
        "kinds": list(GARDEN_KINDS), "atlas": S + "dz_garden.png", "frame": [16, 24], "foot": [9, 21],
        "names": {k: v[0] for k, v in GARDEN_KINDS.items()},
        "lore": {k: v[1] for k, v in GARDEN_KINDS.items()},
        "glows": {k: v[2] for k, v in GARDEN_KINDS.items()},
        "lines": {
            "empty": "An empty spot in the Night Garden, the soil turned and waiting. Two herbs from the wood make a seed; plant one, and in an hour or so it opens into a night-flower, for anyone passing.",
            "need": "Two herbs from the wood make a seed (blossoms, moss-mint, sleepbuds). Bring a couple back and plant one here.",
            "planted": "You press the seed into the soil and push a little tag in beside it, with your name on. It will open in about an hour.",
            "first_planted": "You press the seed into the soil and push a little tag in beside it, with your name on. Come back in about an hour and it will be open, for whoever is passing.",
            "today": "You've planted one today. The bed will keep it; plant another tomorrow.",
            "taken": "Somebody has just planted there. Try another spot.",
            "away": "Walk up to the bed to plant.",
            "sprout": "A sprout, with a little mossy tag beside it: %s. It will open in about %s.",
            "bud": "A bud, nearly ready, with a little mossy tag: %s. It will open in about %s.",
            "open": "A %s, open in the dusk. The little mossy tag beside it says %s.",
            "press": "It would press beautifully into a dream-book, if you had one.",
            "wilted": "A %s, wilted now. Its tag says %s. Soon the spot will be free for another seed.",
            "friend_planted": "%s plants a seed in the Night Garden.",
            "opened": "A flower has opened in the Night Garden.",
        },
    },
    # YOUR NOOK (issue #186): fourteen tree-hollow cottages on the edge of the wood (`nooks`, the rooms' middles; `cottage`
    # says how one is drawn). A free one's door says "Make it yours" (its examine bubble; Use offers the same): the server
    # gives it to you (one each; claiming another lets the old one go), Server.NookWood. Inside your own, the little plan
    # on the back wall says "Arrange": a sheet of fixed `slots`, each a few authored choices, all free. Everyone sees
    # every claimed cottage furnished, its windows lit and its owner's tag by the door, and anyone may walk in and sit
    # (`seats`, relative to the middle: tap the chair, "Sit"; in your own, "Settle in"). It's yours while you're
    # in the wood, plus 3 minutes after you leave, or until you let it go (the sheet's "Let it go"); how you arranged it
    # is remembered for next time. The furnishings are frames of `atlas` (`frames`, `frame` size, standing on `foot`);
    # `layout` is where each stands.
    "nooks": {
        "nooks": [{"at": list(n)} for n in NOOKS], "cottage": NOOK_COTTAGE,
        "atlas": S + "dz_nook.png", "frame": [64, 52], "foot": [32, 48],
        "frames": {"armchair_lilac": 0, "armchair_moss": 1, "armchair_amber": 2, "bench": 3, "lamp_paper": 4, "lamp_jar": 5,
                   "shelf": 6, "curio": 7, "pot_moss": 8, "pot_sleepbud": 9, "pot_fern": 10, "hammock": 11,
                   "hammock_front": 12, "plan": 13},
        "layout": NOOK_LAYOUT, "seats": NOOK_SEATS, "slots": NOOK_SLOTS,
        "activities": NOOK_ACTIVITIES,
        "lamp_glow": {"paper": [1.0, 0.86, 0.58], "jar": [0.80, 1.0, 0.58]},
        "lines": {
            "free": "An old tree with a round door, and nobody home: an empty peg by the door, the windows dark. Nobody's for now. Come up to the door to make it yours.",
            "move": "You've a nook already. Make this one yours instead, and let the other go? Ask again to move.",
            "claimed": "You hang your tag by the door, and the windows warm. This little house is yours: its plan is pinned up inside, to arrange it.",
            "claimed_back": "You hang your tag by the door and set it out just the way you had it.",
            "courtesy": "It's yours while you're here. Let it go when you leave, so someone else can make it home.",
            "moved": "You take your tag from the old door and hang it here, everything set out as you had it.",
            "released": "You take your tag from the peg. The little house is free for someone else to make home.",
            "theirs": "%s's nook, for now. Anyone may come in and sit a while.",
            "shelf": "On its shelf, under a little bell-jar: %s.",
            "shelf_plain": "On its shelf, under a little bell-jar: a pale pebble, kept for later.",
            "on_show": "Set out on little stones by the door: %s.",
            "home": "Your companion trots in through the round door, has a good sniff round, and settles, pleased to be home.",
            "taken": "Somebody has just made that one theirs.",
            "away": "Come up to the door to make it yours.",
            "plan_theirs": "%s's plan for the little house, pinned up neatly. Somebody likes things just so.",
            "plan_far": "The little plan is pinned up inside. Step in to arrange things.",
            "closer": "Come a little closer to sit.",
            "seat_taken": "Somebody's sitting there already.",
            "bad": "That doesn't quite fit.",
            "friend": "%s has hung their tag on a door in the wood.",
            "far": "It's yours while you're in the wood, and a little after. The plan pinned up inside changes what's in it; or let it go, so someone else can make it home.",
        },
    },
    # DEEP NIGHT (issue #189): lie in a hammock for `lie_seconds` and YOUR sky (only yours: nothing is sent) eases to a
    # deep-blue night over `fade_in` s: the wash and the vignette deepen, lamps glow stronger, more motes come out, and
    # the moon-flowers open. Get up and it holds `linger` s (time to walk to one), then eases back to dusk over
    # `fade_out` s. DeepNight (pure) keeps the time; DeepNightDirector draws it.
    "deep_night": {
        "lie_seconds": 4.0, "fade_in": 6.0, "linger": 90.0, "fade_out": 20.0,
        "tint": [0.50, 0.55, 0.86], "vignette": [0.02, 0.03, 0.14], "vstrength": 0.66,
        "lamp_radius": 0.45, "lamp_alpha": 0.2, "fireflies": 3.0,
        "lines": {
            "night": "The dusk deepens into night, just for you. Somewhere in the wood, moon-flowers are opening.",
            "night_again": "Night comes down again over the hammock.",
            "dawn": "The night thins back into dusk. The moon-flowers close.",
        },
    },
    # THE MOON-FLOWERS (issue #189): twelve kinds, each at its own spot (`at`); `per_day` of them open each UTC day (the
    # same for everyone, MoonAlmanac / Server.MoonFlowers), shown only at deep night. Examine an open one (within
    # `reach`) and it's pressed into your Dream-book, a page of your journal (data/dream_book.json names them there).
    "moon_flowers": {
        "per_day": 4, "reach": 60, "atlas": S + "dz_moon_flowers.png", "frame": [18, 26], "foot": [9, 23],
        "notice": 220, "glows": MOON_GLOWS,
        "kinds": [{"key": k, "name": n, "at": list(MOON_SPOTS[i]), "line": ln} for i, (k, n, _r, ln) in enumerate(MOON_FLOWERS)],
        "lines": {
            "pressed": "You press the %s between two pages of your Dream-book. It keeps its light, a little.",
            "first_pressed": "You press the %s between two pages of your Dream-book (it's in your journal now). It keeps its light, a little.",
            "already": "The %s is in your Dream-book already. It's lovely all the same.",
            "count": "%d of the twelve.",
            "complete": "That's all twelve. Your Dream-book is full of the wood's night, pressed and quietly glowing.",
            "garden_pressed": "You press the %s into your Dream-book, on the Night Garden's page. Its tag stays with the bed.",
            "away": "Walk up to it to press it.",
            "closed": "It has closed for tonight.",
        },
    },
    # SHARED DREAMS (issue #188): your companion asleep in a hollow with a friend's companion asleep in the SAME one (their
    # identity says where theirs sleeps, `rest`) dreams one dream with it: after `hold` s together the bubble grows and
    # shows the Moon-Hollow (`picture`), on both screens, and stays `linger` s after the other wakes. From then on (this
    # visit) the glade at `at` is lit for you; walk there with your companion (you within `reach`, it within
    # `companion_reach`) and a small moon-lantern is waiting: examine it and the server gives `coins`, once a UTC day
    # (Server.MoonHollow). The dream goes into each dreamer's Dream-book ("Dreamed together with ...").
    "moon_hollow": {
        "at": list(MOON_HOLLOW), "reach": 70, "companion_reach": 110, "coins": 5, "hold": 2.0, "linger": 6.0,
        "picture": S + "dz_dream_moon_hollow.png", "notice": 320,
        "gift": {"type": "dream_lantern", "color": [0.80, 0.88, 1.0], "label": "a moon-lantern",
                 "lore": "A small paper lantern with moonlight in it instead of a flame. It was left for two."},
        "lines": {
            "shared": "The two companions breathe in time, and the bubble swells: they are dreaming the same dream. A round glade, under a moon, somewhere quiet where the wood rises.",
            "shared_with": "Your companion and %s's are dreaming the same dream: a round glade under a moon, somewhere quiet where the wood rises, far to the north-east.",
            "joined": "Another companion has joined the dream.",
            "ended": "The shared dream thins and drifts apart. Somewhere in the wood, a glade is still glowing.",
            "noted": "Your Dream-book has a new line in it: dreamed together with %s.",
            "near": "Your companion lifts its head and looks through the trees, the way it looked in the dream.",
            "arrive": "It's the glade from the dream, lit by a moon that isn't in the sky. A small lantern is waiting in the moss.",
            "given": "The moon-lantern's light goes into your hands and leaves %d coins behind. There's one for whoever dreamed it with you, too.",
            "already": "You've had the Moon-Hollow's lantern today. The glade is glad of you all the same.",
            "faded": "The lantern dims and goes out, as dreams do.",
            "away": "Walk down into the glade to take it.",
        },
    },
    # ODD NIGHTS (issue #190): about one UTC day in six (OddNights / Server.OddNights, the same pure date function), never
    # announced. A SLEEPWALKER night: the creature walks `route` at `speed` px/s, resting `rest_seconds` at each of `rests`
    # (route indices); where it rested, a gift lies once it has moved on, until it leaves the next resting place (examine
    # it within `gift.reach`: `gift.coins`, once a UTC day). An UPSIDE-DOWN night: the lamps (`lamps`: prop types) hang
    # from the ground, the sky pools in the ponds, every dream picture is the wrong way up. Noticing either (the creature
    # within `notice`, a lamp within `upside_down.notice`) writes the next of twelve lines in your Dream-book, one an odd
    # night (Server.DreamBook). And whenever a SHARED dream finishes, a whale of paper lanterns swims over the wood for
    # everyone for ten minutes (`whale`; Server.DreamStays).
    "odd_nights": {
        "sleepwalker": {
            "route": SLEEPER_PTS, "rests": SLEEPER_RESTS, "speed": 15.0, "rest_seconds": 150.0,
            "sheet": S + "dz_sleepwalker.png", "frame": [184, 124], "foot": [92, 120], "walk_frames": 4, "rest_frame": 4,
            "fps": 1.5, "notice": 360, "companion_notice": 320,
            "gift": {"type": "dz_sleeper_gift", "color": [1.0, 1.0, 1.0], "label": "something left in the moss", "reach": 90, "coins": 4,
                     "lore": "A curl of moss from the Sleepwalker's back, still warm, with a tuft of its soft fur caught in it and one small flower glowing."},
            "lines": {
                "seen": "Something vast is walking through the trees, slowly, with its eyes shut. It is fast asleep.",
                "resting": "It has stopped to rest. It settles into the moss with a sigh you can feel through your feet.",
                "companion": "Your companion watches it, ears up, and trots a few steps alongside.",
                "left": "It gets up and wanders on. Where it lay, something has been left in the moss.",
                "given": "A curl of warm moss from its back. Tucked inside it: %d coins.",
                "already": "You've had a gift from the Sleepwalker tonight. It wouldn't mind you looking, though.",
                "faded": "It sinks back into the moss, as dreams do.",
                "away": "Walk up to it to take it.",
            },
        },
        "upside_down": {
            "lamps": ["dz_hanging_lamp"], "notice": 70,
            "sky": {"deep": [0.10, 0.10, 0.30], "pale": [0.46, 0.44, 0.78], "stars": [0.95, 0.94, 1.0], "alpha": 0.62},
            "lines": {"seen": "The lamp is hanging from the ground. You look up. The sky is where it should be. Mostly."},
        },
        "whale": {
            "cross": 90.0,
            "lines": {"appear": "High over the wood, something made of lanterns is swimming slowly through the air. A dream, staying a while."},
        },
        "lines": {"noted": "A line writes itself in your Dream-book: \u201c%s\u201d"},
    },
    # THE LAMP ROUND (issue #183): every hanging lamp rests dim; a touch (tap, Examine, or Use: "Light") lights it,
    # warm for everyone in the world for Server.Lamps.warm_ms (10 min), then it dims again. Your companion, out
    # walking with you, notices a dim one now and then (within `notice` px) and goes to look at it.
    "lamps": {
        "type": "dz_hanging_lamp", "reach": 44, "notice": 150,
        "lines": {
            "first": "You touch the lamp and it wakes up, warm. It will stay that way a while, for anyone passing.",
            "lit": ["The lamp wakes up warm under your hand.", "It glows warmer. Someone will be glad of it.",
                    "A small warm light, where there was a sleepy one.", "The lamp brightens, and the moss round it too."],
            "warm": "It's warm already. Your touch keeps it so a while longer.",
            "far": "Walk up to the lamp to light it.",
        },
    },
}



def ramp(*rows):
    return [list(r) for r in rows]


def tree_variants(names):
    return [{"trunk": S + "dz_%s_trunk.png" % n, "canopy": S + "dz_%s_canopy.png" % n} for n in names]


ROUNDS = ["round_a", "round_b", "round_c"]
OAKS = ["oak_a", "oak_b"]
WILLOWS = ["willow_a", "willow_b", "willow_c"]
PROP_TYPES = ["dz_hanging_lamp", "dz_hammock", "dz_nap_hollow", "dz_moss_mound", "dz_sleepy_log", "dz_fern_clump",
              "dz_toadstool_ring", "dz_crooked_arch", "dz_still_stone", "dz_lantern_log", "dz_sleeper_stone", "dz_moss_stone", "dz_cap_seat",
              "dz_fire_pit", "dz_fire_log", "dz_garden_bed", "dz_moon_hollow", "dz_sleeper_gift", "dz_cottage_floor",
              "dz_nook_pit"]
ART = {
    # a long lilac dusk: moss in a lavender shade, the lamps the only warm thing
    "palette": {
        "ground_top": [0.34, 0.50, 0.40], "ground_bottom": [0.26, 0.40, 0.34],
        "foliage_dark": [0.14, 0.24, 0.24], "foliage_mid": [0.30, 0.44, 0.36], "foliage_light": [0.55, 0.70, 0.50],
        "bark": [0.34, 0.28, 0.30], "water": [0.17, 0.30, 0.34], "rim": [1.0, 0.92, 0.74],
        "shadow": [0.10, 0.08, 0.22], "grass": [0.34, 0.50, 0.40], "water_rim": [0.78, 0.84, 0.66, 0.6],
    },
    "light": {"shadow_alpha": 0.20, "rim_strength": 0.14},
    "entities": {
        "portal": {"frame_tint": [0.80, 0.76, 1.0]},
        "ground": {
            "render": "pixel", "terrain": S + "dz_terrain.png", "tile": 128,
            "details": S + "dz_details.png", "details_index": "res://data/dz_details.json",
            "shade": 0.20,
            "ramps": {
                "grass": ramp((0.20, 0.34, 0.30), (0.27, 0.43, 0.35), (0.35, 0.53, 0.41), (0.56, 0.72, 0.50)),
                "lush": ramp((0.15, 0.28, 0.27), (0.21, 0.36, 0.32), (0.28, 0.45, 0.37), (0.44, 0.62, 0.46)),
                "meadow": ramp((0.28, 0.42, 0.38), (0.36, 0.52, 0.44), (0.45, 0.62, 0.50), (0.66, 0.78, 0.60)),
                "dirt": ramp((0.22, 0.20, 0.26), (0.30, 0.27, 0.33), (0.38, 0.34, 0.40), (0.52, 0.48, 0.52)),
                "sand": ramp((0.34, 0.32, 0.30), (0.44, 0.40, 0.34), (0.54, 0.49, 0.40), (0.70, 0.64, 0.50)),
                "path": ramp((0.26, 0.30, 0.30), (0.33, 0.37, 0.36), (0.40, 0.44, 0.42), (0.54, 0.58, 0.52)),
                "worn": ramp((0.24, 0.32, 0.32), (0.31, 0.40, 0.38), (0.38, 0.47, 0.43), (0.52, 0.62, 0.54)),
            },
            "accents": [[0.96, 0.90, 0.62], [0.78, 0.70, 0.94]],
            "patches": {"lush": {"scale": 0.0034, "threshold": 0.46}, "meadow": {"scale": 0.005, "threshold": 0.62},
                        "dirt": {"scale": 0.006, "threshold": 1.6}},
            "clump": {"scale": 0.008, "dark": 0.32, "light": 0.68},
            "scatter": {
                "density": 0.6,
                "open": [
                    {"names": ["mosstuft_a", "mosstuft_b"], "weight": 26, "count": [1, 4], "sway": 0.15},
                    {"names": ["fernlet", "fernlet_b"], "weight": 16, "count": [1, 3], "sway": 0.2},
                    {"names": ["fallenleaf", "leafpair"], "weight": 12, "count": [1, 3]},
                    {"names": ["mosspebble"], "weight": 6, "count": [1, 2]},
                    {"names": ["toadlet"], "weight": 5},
                    {"names": ["sleepbud"], "weight": 7, "count": [1, 2]},
                    {"names": ["drowsetwig"], "weight": 5},
                ],
                "under_trees": {"names": ["drowsetwig", "fallenleaf"], "ring": ["mosstuft_b"]},
                "path_edge": [],
                "reeds": ["reedlet"],
                "lilies": [],
            },
        },
        "understory": {"render": "sprite", "prefix": S + "dz_understory_", "types": ["bush_a", "bush_b", "stump"], "density": 0.7},
        # slow motes of lamp-coloured light always drift about; a few leaves let go, now and then
        "ambient_life": {"butterflies": {"count": 0}, "fireflies": {"count": 20, "always": True, "color": [1.0, 0.92, 0.62]},
                         "clouds": {"count": 4, "alpha": 0.07, "speed": 3},
                         "leaves": {"rate": 0.3, "colors": [[0.62, 0.74, 0.48], [0.82, 0.70, 0.46]]}},
        "tree": {"render": "sprite", "sway": 0.12, "variants": tree_variants(ROUNDS + OAKS + WILLOWS * 2)},
        "round": {"render": "sprite", "sway": 0.12, "variants": tree_variants(ROUNDS)},
        "oak": {"render": "sprite", "sway": 0.1, "variants": tree_variants(OAKS)},
        "willow": {"render": "sprite", "sway": 0.2, "variants": tree_variants(WILLOWS)},
        "great_tree": {"render": "sprite", "sway": 0.08, "variants": tree_variants(["great_oak", "great_willow"])},
        "water": {"render": "sprite", "tile": S + "dz_pond.png", "world_tile": 64},
        "pool": {"render": "sprite", "tile": S + "dz_pond.png", "world_tile": 64},
        "river": {"render": "sprite", "tile": S + "dz_pond.png", "world_tile": 64},
        # the hammock's front lip (prop_dz_hammock_front.png) stands in the depth-sorted layer just in front of
        # whoever lies in it (the seat's anchor is the prop's point + 1), so they lie IN the sling
        "props": {"extra_types": PROP_TYPES, "front": {"dz_hammock": 2}},
        # the lamps' slow pale light: a soft halo that breathes
        # the lamps rest dim (still a faint glow, so the wood isn't dark) and burn warm once someone lights one
        # (the Lamp Round): a bigger, warmer pool that flickers a little, and a bright core in the paper
        "prop_lights": {"dz_hanging_lamp": {"radius": 28, "y": -16, "alpha": 0.20,
                                            "warm": {"radius": 66, "alpha": 0.62, "color": [1.0, 0.70, 0.38],
                                                     "flicker": 0.07, "core": [3, -12], "core_radius": 8}},
                        "dz_lantern_log": {"radius": 34, "y": -10, "alpha": 0.36},
                        "dz_fire_pit": {"radius": 30, "y": -8, "alpha": 0.30}},
    },
    "daycycle": {"enabled": True, "period_sec": 700, "loop": True, "stops": [
        {"t": 0.0, "tint": [0.92, 0.90, 1.0], "vignette": [0.08, 0.06, 0.18], "vstrength": 0.40},
        {"t": 1.0, "tint": [0.86, 0.86, 1.0], "vignette": [0.10, 0.07, 0.22], "vstrength": 0.48},
    ]},
}

ATMOSPHERE = {
    "day_tint": [0.92, 0.90, 1.0],
    "vignette": {"strength": 0.40, "color": [0.08, 0.06, 0.18]},
    "wind": {"strength": 0.35, "speed": 0.25},
    "pollen": {"amount": 55, "color": [1.0, 0.94, 0.72]},
    "glow": {"pulse_speed": 0.45},
    "region_tint_alpha": 0.06,
    "grass": {"max": 0},
    "sparkles": {"count": 260, "colors": [[1.0, 0.94, 0.72], [0.82, 0.78, 1.0]]},
}

HEADER = ("DOZEWOOD - a drowsy forest held at a long lilac dusk. A walk-and-nap world (no goal, no puzzle): mossy hollows, "
          "hammocks, hanging lamps of slow pale light, round trees and willows trailing their vines. Everything moves at half "
          "speed. Eight regions: Drowse Landing (where you arrive), Burrow Banks, Moss Hollows, Lullaby Water, Hammock Wood, "
          "Yawning Rise, Lampwick Reach and the Quiet End. It RE-SKINS ITSELF through its 'art' block (deep-merged over "
          "data/art.json): its own moss terrain + litter atlas, dusky trees (tree entries [x, y, kind]: round/oak/willow), a "
          "still dark pond, breathing lamp lights, a slow day cycle. Its secret is a place your companion dreams of: see the "
          "'secret' block (reveal type 'dream'). Generated by tools/gen_dozewood_world.py (art: gates-of-elyra/tools/gen_dozewood.py) - "
          "edit that and re-run, don't hand-tune positions.")

SECRET_COMMENT = ("This world's one SECRET (docs/home-world-and-secrets-design.md, 'Dozewood'). reveal.type 'dream': the companion "
                  "only dozes off in one of reveal.spots (nap spots) when it feels safe (a welcomed pet, you still and close, a calm "
                  "mood; DreamGate), dreams of the landmark at reveal.landmark_position (picture: reveal.picture), and when you and "
                  "it walk there together the prop rises (DozeDirector / SecretDirector). The server honours a claim only here, "
                  "within 'radius' of 'position'.")
SECRET = {
    "id": "dream_lantern",
    "position": list(SECRET_POS),
    "radius": 120.0,
    "prop": {"type": "dream_lantern", "color": [1.0, 0.90, 0.62], "label": "a dream-lantern", "tags": ["warm", "small", "odd", "soft"]},
    "lore": "A paper lantern, no bigger than a loaf, and its light comes and goes like a sleeper's breath. It isn't hot. It's the warmth of a bed that has just been left.",
    "reveal": {
        "type": "dream",
        "landmark": "crooked_arch",
        "landmark_position": list(ARCH),
        "picture": S + "dz_dream_crooked_arch.png",
        "spots": [list(p) for p in NAP_SPOTS],
        "spot_radius": 120.0, "player_radius": 150.0, "together_distance": 100.0, "still_speed": 12.0,
        "pet_window": 40.0, "calm_arousal": 0.40, "calm_valence": -0.05,
        "fill_seconds_fresh": 16.0, "fill_seconds_bonded": 5.0, "drain_rate": 0.12,
        "settle_at": 0.30, "yawn_at": 0.55, "stir_below": 0.12, "dream_delay": 2.5,
        "wake_distance": 170.0, "wake_cooldown": 6.0,
        "arrive_radius": 150.0, "companion_radius": 190.0,
        "yawn_after": 45.0, "yawn_every": 150.0,
        "lines": {
            "hollow": "Your companion sniffs the cushioned hollow and looks up at you. It would settle here, if it felt safe: a gentle pet, and a little quiet.",
            "calm": "It's too wound up to settle. Stay still beside it a moment, and let it come down.",
            "settle": "It turns round once, twice, and lies down, nose tucked in.",
            "yawn": "It yawns, wide and slow. You feel it catch.",
            "asleep": "Its breathing slows. It is asleep.",
            "dream": "Soft bubbles rise from it. In the biggest, a place: a crooked arch of old roots, and a little brightness beneath it.",
            "wake_poked": "It stirs at your call and blinks up at you. The dream drifts off, but not all the way.",
            "pet_asleep": "It sighs in its sleep and tucks in closer under your hand. It sleeps on.",
            "wake_left": "It wakes as you go, and gets up to follow, still half in the dream.",
            "yawn_ambient": "Your companion yawns, huge and slow. You find you're yawning too.",
        },
        "reveal_line": "Your companion stops short under the arch and looks about, as if it has been here before. A paper lantern is glowing on the moss.",
        # THE NIGHTLY DREAM (issue #187, DreamAlmanac): the hollow by the landing (spot 0) always dreams of the arch,
        # the secret's place; the other three hollows dream of these, one each, shifting by one every UTC day. Walk
        # to one with your companion and a small lantern is waiting (its `gift` spot, beside the landmark): a few
        # coins, once per landmark per day (Server.DreamAlmanac).
        "daily": {
            "rotating": DAILY_DREAMS,
            "reward": {"coins": 3},
            "claim_radius": 150.0,
            "gift": {"type": "dream_lantern", "color": [1.0, 0.90, 0.62], "label": "a small dream-lantern",
                     "lore": "A little paper lantern, lit by nothing but a dream. It is warm the way a pillow is warm."},
            "lines": {
                "found": "Your companion stops and looks about, as if it has been here before. A small lantern is glowing on the moss.",
                "given": "The lantern's light goes out in your hands and leaves %d coins behind. It will be lit again tomorrow.",
                "already": "This dream's lantern has already been yours today. It will be lit again tomorrow.",
                "faded": "The lantern flickers and goes out, as dreams do.",
            },
        },
    },
    "found_line": "It dreamed of this place, and you walked there together. The lantern is lit by nothing but the dream, and it goes home with you.",
    "home_line": "Something has changed at home.",
    "qualities": ["quiet", "warm", "glowing"],
    "keepsake": {
        "id": "dream_lamp", "type": "kept_dream_lantern", "color": [1.0, 0.90, 0.62], "label": "a dream-lantern on a cushion of moss",
        "line": "A lantern that glows when it is dreamed of. Your companion curls up beside it, now and then, and goes to sleep.",
        "temperament": {"curiosity": 0.4, "energy": 0.25, "clinginess": 0.7},
    },
}


def line(obj):
    return "\t\t" + json.dumps(obj, separators=(", ", ": "), ensure_ascii=False)


def block(items):
    return ",\n".join(line(x) for x in items)


region_objs = [{"id": r[0], "min": list(r[1]), "max": list(r[2]), "tint": [round(c, 2) for c in r[3]]} for r in REGIONS]
out = ["{"]
out.append('\t"_comment": %s,' % json.dumps(HEADER))
out.append('\t"world_id": "dozewood",')
out.append('\t"intro": %s,' % json.dumps("Moss, and a lamp, and the light that never quite goes. Nothing here needs doing. Sit down; everything will wait."))
out.append('\t"regions": [\n%s\n\t],' % block(region_objs))
out.append('\t"bounds": { "min": %s, "max": %s },' % (json.dumps(list(BOUNDS_MIN)), json.dumps(list(BOUNDS_MAX))))
out.append('\t"music": { "track": "res://assets/music/dozewood.ogg", "volume_db": -22 },')  # tools/music/scores/dozewood.score
out.append('\t"border": { "ring": true, "spacing": 120, "inset": 24, "jitter": 34, "rows": 2, "row_gap": 60 },')
out.append('\t"collision": { "tree_radius": 7, "great_tree_radius": 16, "pond_blocks": true, "body_radius": 6, "margin": 2 },')
out.append('\t"ground_color": [0.34, 0.50, 0.40],')
out.append('\t"art": %s,' % json.dumps(ART, indent="\t").replace("\n", "\n\t"))
out.append('\t"atmosphere": %s,' % json.dumps(ATMOSPHERE, separators=(", ", ": ")))
out.append('\t"player_spawn": %s,' % json.dumps(PLAYER_SPAWN))
out.append('\t"companion_spawn": %s,' % json.dumps(COMPANION_SPAWN))
out.append('\t"ponds": [\n%s\n\t],' % block(PONDS))
out.append('\t"paths": [],')
out.append('\t"landmarks": [\n%s\n\t],' % block(LANDMARKS))
out.append('\t"trees": [\n%s\n\t],' % block(TREES))
out.append('\t"props": [\n%s\n\t],' % block(ALL_PROPS))
out.append('\t"fences": [\n%s\n\t],' % block(FENCES))
out.append('\t"seats": [\n%s\n\t],' % block(SEATS))
out.append('\t"_pickups_comment": %s,' % json.dumps("Herbs growing wild (drowse-tea, Server.Tea): examine one and it's yours, gone for everyone until it grows back a few minutes later (Server.Harvest's pickups). Two brew a cup at the kettle over the Hollow Fire."))
out.append('\t"pickups": [\n%s\n\t],' % block(PICKUPS))
out.append('\t"sit_lines": %s,' % json.dumps(SIT_LINES, ensure_ascii=False))
# no bushes or stumps in the Moon-Hollow, where the Sleepwalker rests or in a nook (the client's understory is scattered at load; this
# keeps it out of the glade and the resting places)
out.append('\t"understory_clear": %s,' % json.dumps([[MOON_HOLLOW[0], MOON_HOLLOW[1], MOON_HOLLOW_CLEAR]] +
                                                    [[SLEEPER_PTS[i][0], SLEEPER_PTS[i][1], 40] for i in SLEEPER_RESTS] +
                                                    [[nx + dx, ny + dy, r] for nx, ny in NOOKS for dx, dy, r in COT_ZONE] +
                                                    [[nx + COT_PIT[0], ny + COT_PIT[1], COT_PIT_CLEAR] for nx, ny in NOOKS]))
out.append('\t"hangout": %s,' % json.dumps(HANGOUT, indent="\t").replace("\n", "\n\t"))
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
for t in d["trees"]:
    for kx, ky, kr in KEEP_CLEAR:
        assert math.hypot(t[0] - kx, t[1] - ky) >= kr - 1, "a tree stands in a landmark's clearing"
for pd in PONDS:
    for sp in NAP_SPOTS + [ARCH, SECRET_POS, LANTERN_LOG, TOAD_RING, SLEEPER]:
        assert math.hypot(sp[0] - pd["center"][0], sp[1] - pd["center"][1]) > pd["radius"] + 40, "a landmark/nap spot sits in a pond"
assert math.hypot(SECRET_POS[0] - ARCH[0], SECRET_POS[1] - ARCH[1]) < 20
for dd in DAILY_DREAMS:
    for pt in (dd["position"], dd["gift"]):
        for pd in PONDS:
            assert math.hypot(pt[0] - pd["center"][0], pt[1] - pd["center"][1]) > pd["radius"] + 10, "%s is in a pond" % dd["key"]
    assert math.hypot(dd["gift"][0] - dd["position"][0], dd["gift"][1] - dd["position"][1]) < 60
for t in d["trees"]:
    assert math.hypot(t[0] - FIRE[0], t[1] - FIRE[1]) >= FIRE_CLEAR, "a tree stands in the fire's clearing"
seat_ids = [st["id"] for st in d["seats"]]
assert len(seat_ids) == len(set(seat_ids)), "duplicate seat ids"
assert sum(1 for i in seat_ids if i.startswith("fire_log_")) == 6, "six seats round the fire"
for st in d["seats"]:
    # nobody steps off a seat into the fire
    assert math.hypot(st["off"][0] - FIRE[0], st["off"][1] - FIRE[1]) > 14 + 8, st["id"]
assert len(d["pickups"]) == sum(n for _, _, n in HERB_REGIONS)
assert len({h["id"] for h in d["pickups"]}) == len(d["pickups"]), "duplicate herb ids"
for h in d["pickups"]:
    assert h["kind"] in HERB_KINDS
    for pd in PONDS:
        assert math.hypot(h["position"][0] - pd["center"][0], h["position"][1] - pd["center"][1]) > pd["radius"] + 10, h["id"]
for x, y in GARDEN_SPOTS:
    for t in d["trees"]:
        assert math.hypot(t[0] - x, t[1] - y) > 40, "a tree in the Night Garden"
    for st in d["seats"]:
        assert math.hypot(st["at"][0] - x, st["at"][1] - y) > 40, "a seat in the Night Garden"
    assert math.hypot(x - FIRE[0], y - FIRE[1]) > 80, "the Night Garden crowds the fire"
for t in d["trees"]:
    assert math.hypot(t[0] - MOON_HOLLOW[0], t[1] - MOON_HOLLOW[1]) >= MOON_HOLLOW_CLEAR, "a tree in the Moon-Hollow"
for k, (x, y) in zip([m[0] for m in MOON_FLOWERS], MOON_SPOTS):
    assert math.hypot(x - MOON_HOLLOW[0], y - MOON_HOLLOW[1]) > 150, "a moon-flower in the Moon-Hollow: %s" % k
for h in d["pickups"]:
    assert math.hypot(h["position"][0] - MOON_HOLLOW[0], h["position"][1] - MOON_HOLLOW[1]) > MOON_HOLLOW_CLEAR, "a herb in the Moon-Hollow"
for pd in PONDS:
    assert math.hypot(MOON_HOLLOW[0] - pd["center"][0], MOON_HOLLOW[1] - pd["center"][1]) > pd["radius"] + 150
assert len(NOOKS) == len(NOOK_PREFER) == 14
for nx, ny in NOOKS:
    for t in d["trees"]:
        assert not in_zone(t[0], t[1], nx, ny) or [t[0] - nx, t[1] - ny] == list(COT_TREE), "a tree in a cottage"
    for st in d["seats"]:
        assert not in_zone(st["at"][0], st["at"][1], nx, ny), "a seat in a cottage"
    px_, py_ = nx + COT_PIT[0], ny + COT_PIT[1]
    for t in d["trees"]:
        assert math.hypot(t[0] - px_, t[1] - py_) >= COT_PIT_CLEAR, "a tree in a cottage's fire pit"
    for p in d["props"]:
        if p["id"] != "nook_pit_%d" % (NOOKS.index((nx, ny)) + 1) and p["type"] not in ("dz_cottage_floor",):
            assert math.hypot(p["position"][0] - px_, p["position"][1] - py_) >= 24, "something in a cottage's fire pit: %s" % p["id"]
    for st in d["seats"]:
        assert math.hypot(st["at"][0] - px_, st["at"][1] - py_) >= 30, "a seat by a cottage's fire pit"
    assert (nx - BOUNDS_MIN[0] - NAV_CELL // 2) % NAV_CELL == 0 and (ny - BOUNDS_MIN[1] - NAV_CELL // 2) % NAV_CELL == 0, "off the route grid"
    for pd in PONDS:
        assert math.hypot(nx - pd["center"][0], ny - pd["center"][1]) > pd["radius"] + 100, "a cottage in a pond"
    for x, y in NAP_SPOTS + [MOON_HOLLOW, ARCH, SECRET_POS]:
        assert math.hypot(nx - x, ny - y) > 150, "a nook crowds a landmark"
print("nooks:", NOOKS)
kinds = {}
for t in d["trees"]:
    kinds[t[2]] = kinds.get(t[2], 0) + 1
print("props:", len(d["props"]), "| trees:", kinds, "| seats:", len(d["seats"]), "| herbs:", len(d["pickups"]))
for k, (x, y) in zip([m[0] for m in MOON_FLOWERS], MOON_SPOTS):
    for pd in PONDS:
        assert math.hypot(x - pd["center"][0], y - pd["center"][1]) > pd["radius"] + 20, "a moon-flower in a pond: %s" % k
    for t in d["trees"]:
        assert math.hypot(t[0] - x, t[1] - y) >= MOON_CLEAR, "a tree on the %s" % k
assert len(MOON_SPOTS) == 12
# THE DREAM-BOOK (the journal's page, shown in any world): the moon-flowers and the Night Garden's flowers by name, in
# the order of the pictures in assets/sprites/dream_book.png (tools/pixelart/dozewood.py, dream_book_atlas).
DREAM_BOOK = {
    "_comment": "Written by tools/gen_dozewood_world.py. The Dream-book page of the journal (DreamBookPage).",
    "atlas": "res://assets/sprites/dream_book.png", "cell": [18, 26],
    "moon": [{"key": k, "name": n} for k, n, _r, _l in MOON_FLOWERS],
    "garden": [{"key": k, "name": v[0]} for k, v in GARDEN_KINDS.items()],
    "thread_lines": 12,   # the quiet thread's length (Server.OddNights.thread/0 holds the lines)
    "words": {
        "title": "Dream-book",
        "intro": "Flowers pressed in Dozewood. The moon-flowers only open at deep night: lie a while in a hammock, and four of the twelve come out somewhere in the wood.",
        "moon": "Moon-flowers",
        "garden": "From the Night Garden",
        "thread": "Odd nights",
        "thread_intro": "Lines that wrote themselves in the book, one on each odd night you were there for. About whose dream the wood is.",
        "together": "Dreamed together",
        "together_line": "Dreamed together with %s.",
        "hollow": "You found the Moon-Hollow, the glade from the dream, and it was really there.",
        "complete": "All twelve moon-flowers, pressed. The wood's night is in here now.",
        "empty_other": "Nothing pressed yet.",
    },
}
open("gates-of-elyra/data/dream_book.json", "w").write(json.dumps(DREAM_BOOK, indent="\t", ensure_ascii=False) + "\n")
for path in ["server/priv/world_seeds/dozewood.json", "gates-of-elyra/tests/world_fixtures/dozewood.json"]:
    open(path, "w").write(text)
print("sleepwalker:", SLEEPER_PTS, "rests", SLEEPER_RESTS)
print("wrote both files")
