#!/usr/bin/env python3
"""Living by the river: write the Riverbank's additions into its seed and its test fixture.

The Riverbank's seed (server/priv/world_seeds/riverbank.json) was authored by hand long before the world kit, and
everything it already had (the salamander hunt's rocks and goal, the stones and driftwood to pick up, the elder's
secret, the companion's tuning, the portal) is kept exactly as it is. This script owns what LIVING BY THE RIVER
adds (docs/worlds/riverbank.md): the river's own items, the sunning stones (props and seats), and the `riverbank` block the world director (scripts/presentation/mechanics/worlds/riverbank.gd) and
server hook (server/lib/server/worlds/riverbank.ex) read. It reads the seed, replaces those keys, and writes the seed
and the fixture (gates-of-elyra/tests/world_fixtures/riverbank.json) identically. Run it again any time: the result is
the same. It also owns HOW IT LOOKS: modelling clay (the art block, the light, what's solid and how near the camera is).

The clay's pictures are made from the seed this writes: tools/riverbank_look/ in the Godot project (plan.py, bake.py,
pack.py). Move a tree, a rock, the brook or the path and they must be baked again.

Run from anywhere:  python3 tools/gen_riverbank_world.py
"""
import json
import math
import os

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SEED = os.path.join(ROOT, "server", "priv", "world_seeds", "riverbank.json")
FIXTURE = os.path.join(ROOT, "gates-of-elyra", "tests", "world_fixtures", "riverbank.json")
SPRITES = "res://assets/sprites/"

# The river band's top bank, the same wobble world_art draws (WorldArt.river_bank_offset, seeded by _phase_for of the
# river rect's top-left corner, [-200, 30]).
RIVER_TOP = 30.0
BANK_SEED = math.fmod(-200 * 0.013 + 30 * 0.021, 2 * math.pi) % (2 * math.pi)


def waterline(x):
    return RIVER_TOP + 7.0 * math.sin(x * 0.017 + BANK_SEED) + 3.5 * math.sin(x * 0.011 - BANK_SEED * 1.6)


with open(SEED) as f:
    seed = json.load(f)

OWNED = ["_living_comment", "items", "props", "seats", "sit_lines", "art", "riverbank", "_look_comment", "camera_zoom",
         "atmosphere", "fences", "collision",
         "no_tufts"]
for k in OWNED:
    seed.pop(k, None)

# ── the river's own things (item ids 1300-1319) ──────────────────────────────────────────────────────────────────────
ITEMS = [
    {"id": 1300, "key": "rb_windfall_apple", "name": "Windfall Apple", "category": "food",
     "color": [0.86, 0.34, 0.26], "sell": 1},
    {"id": 1301, "key": "rb_heron_feather", "name": "Heron's Feather", "category": "material",
     "color": [0.72, 0.76, 0.80], "sell": 1},
    {"id": 1302, "key": "rb_red_float", "name": "Lost Red Float", "category": "trinket",
     "color": [0.90, 0.24, 0.20], "sell": 2},
]

# ── THE CURRENT: what the river brings down, and the Wash where it comes ashore ──────────────────────────────────────
# The river runs WEST (its drawn ripples drift that way): things come down from past the far east end and come ashore
# at the Wash, the gravel below the landing where you arrive. Ten places on the gravel, one per thing in turn, and
# ten periods are longer than a thing lies there, so two never share a place.
WASH = []
for i in range(10):
    x = -128 + i * 21
    WASH.append([x, round(waterline(x) - 7)])

KINDS = [
    {"key": "foam", "weight": 14, "label": "a raft of foam",
     "lore": "A raft of foam from the weir upstream, turning slowly as it goes."},
    {"key": "leaf", "weight": 14, "label": "a yellow leaf",
     "lore": "One leaf from a long way up the river, riding the current like a little boat."},
    {"key": "ducks", "weight": 8, "label": "a duck and her ducklings", "watch": True,
     "lore": "A brown duck letting the current do the work, her ducklings strung out behind her in a line."},
    {"key": "dragonfly", "weight": 8, "label": "a twig with a dragonfly on it",
     "lore": "A blue dragonfly riding a twig down the river, as if it had paid for the trip."},
    {"key": "lily", "weight": 6, "label": "a lily pad with a frog on it", "watch": True,
     "lore": "A frog sitting on a lily pad that has come loose, going wherever the river goes."},
    {"key": "branch", "weight": 18, "label": "a branch, bobbing", "item": "driftwood",
     "item_name": "a piece of driftwood",
     "lore": "A branch the river has been carrying a while, smooth and pale already. Good driftwood."},
    {"key": "apple", "weight": 12, "label": "a windfall apple", "item": "rb_windfall_apple",
     "item_name": "a windfall apple",
     "lore": "An apple from an orchard somewhere upstream, bobbing red in the water."},
    {"key": "feather", "weight": 10, "label": "a heron's grey feather",
     "item": "rb_heron_feather", "item_name": "a heron's feather",
     "lore": "A long grey feather, so light it barely touches the water."},
    {"key": "float", "weight": 10, "label": "a lost red float", "item": "rb_red_float",
     "item_name": "a red float",
     "lore": "An angler's red-topped float, its line long gone. Somebody upstream lost this."},
]

CURRENT = {
    "period_s": 40, "salt": 31, "from_x": 2720, "to_x": -60, "lanes": [44, 104], "speed": [10.0, 14.0],
    "reach": 28, "slack": 24, "sway": 3.0, "notice": [170, 380], "visit_bond": 0.45,
    "kinds": KINDS,
    "wash": {"spots": WASH, "life_s": 360, "reach": 30},
    "gift": {"coins": 3},
    # WINDFALL DAYS: about one UTC day in six, never announced, an orchard somewhere upstream lets go of its apples and
    # the river is full of them for the day.
    "windfall": {"every": 6, "salt": 23, "weights": {"apple": 90, "leaf": 24}},
    "lines": {
        "windfall": "Apples, all the way down the river. An orchard somewhere upstream must have let them go.",
        "notice": "Your companion has seen something coming down the river.",
        "ducks": "A duck and her ducklings ride the current past. Your companion can hardly keep still.",
        "caught": "You scoop %s out of the current.",
        "caught_coins": "You scoop %s out of the current. The river's been kind today: %d coins.",
        "washed": "You pick up %s from the Wash.",
        "far": "Wade out and meet it as it comes past.",
        "gone": "The river has it now.",
        "taken": "Somebody got to it first.",
        "first_wash": "Whatever nobody catches, the river leaves here at the Wash for a while.",
        "washed_label": "%s, washed up",
    },
}

# ── STICK RACES at the Brook Bridge ─────────────────────────────────────────────────────────────────────────────────
# A brook comes down out of the woods and runs into the river; the path crosses it on a plank bridge.
BRIDGE = [790, -48]
BROOK = [[796, -232], [790, -198], [798, -166], [791, -132], [786, -100], [792, -74], [791, -58], [790, -40],
         [788, -20], [784, 2], [786, round(waterline(786)) + 10]]
DROP = [791, -61]          # off the upstream rail
MOUTH_I = len(BROOK) - 1


def plen(pts):
    return sum(math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]) for i in range(1, len(pts)))


RACE_PATH = [DROP] + [p for p in BROOK if p[1] > DROP[1]]
TAIL = [RACE_PATH[-1], [770, 60], [600, 66], [420, 70]]
BROOK_SPEC = {
    "path": BROOK, "race": RACE_PATH, "length": round(plen(RACE_PATH), 1), "tail": TAIL, "tail_speed": 12.0,
    "bridge": BRIDGE, "reach": 22, "speed": 20.0, "window_s": 6.0,
    "watch": [800, 14],
    "label": "the Brook Bridge",
    "lore": "A plank bridge over the brook, its rails worn smooth by elbows. Drop a stick off the upstream side and look over "
            "the other.",
    "lines": {
        "verb": "Drop a stick",
        "first": "You drop a stick off the upstream side. Now look over the other.",
        "solo_out": "Out it comes from under the bridge, and the river takes it.",
        "won_me": "Your stick came out first!",
        "won_other": "%s's stick came out first.",
        "companion": "Your companion runs to the other side to watch for it.",
        "far": "Stand on the bridge to drop one.",
    },
}

# ── THE WARM STONE: the sun walks down the river, stone to stone ───────────────────────────────────────────────────
# Long flat stones on the dry bank, listed upstream (east) first: the sun walks downstream with the water.
STONES = [[2380, -14], [1900, -16], [1480, -12], [1000, -14], [430, -12]]
SUN = {
    "stones": STONES, "stone_s": 180, "offset_s": 0, "salt": 7, "count": [2, 4],
    "shy": 44, "return_s": 10.0, "every_s": 2.5, "glow": [1.0, 0.86, 0.52],
    "lines": {
        "first": "Salamanders, sunning themselves on the warm stone.",
        "flee": "They slip into the water. Sit still nearby and they'll come back.",
        "back": "One by one, they come back up into the sun.",
        "companion": "Your companion lies down beside you and watches them, very still.",
        "cold_lore": "A long flat stone, cool now. The sun warms the stones along the bank one after another, walking "
                     "down the river with the water.",
        "warm_lore": "A long flat stone, warm from the sun. The salamanders that aren't hiding today like it here.",
    },
}

PROPS = []
SEATS = []
for i, (x, y) in enumerate(STONES):
    PROPS.append({"id": "rb_sun_stone_%d" % i, "type": "rb_sun_stone", "position": [x, y], "color": [1.0, 1.0, 1.0],
                  "label": "a sunning stone", "tags": ["stone", "warm"], "interactive": True,
                  "lore": SUN["lines"]["cold_lore"], "solid": True, "collision_rect": [x - 29, y - 7, 58, 12]})
    SEATS.append({"id": "rb_sun_seat_%d" % i, "at": [x - 12, y - 1], "face": [0, 1], "off": [x - 12, y - 14],
                  "pose_lift": -3})
SUN["seats"] = [s["id"] for s in SEATS]

SIT_LINES = ["You sit on the warm stone and watch the river go by.",
             "You sit a while. The river doesn't stop for anyone, and that's restful."]

# ── HOW IT LOOKS: modelling clay, photographed a picture at a time ─────────────────────────────────────────────────
CLAY = SPRITES + "clay/"
GATE = json.load(open(os.path.join(ROOT, "gates-of-elyra", "data", "rb_clay.json")))["gate"]      # (its picture's own foot)
UNSEEN = ["rock", "rb_sun_stone", "elder_salamander", "portal"]      # ClayThings stands these up (and a gate has its own shadow)
ART = {
    "actor_look": {"clay": True},
    "daycycle": {"enabled": False},
    "entities": {
        "ground": {"render": "clay", "tiles": CLAY, "index": "res://data/rb_clay.json"},
        "portal": {"render": "sprite", "frame": CLAY + "gate@3x.png", "swirl": CLAY + "gate_swirl@3x.png", "frames": 8,
                   "fps": 6.0, "anchor_y": GATE["anchor"], "opening": [0, -30, 16, 22], "motes": 0, "halo": False, "glide": False, "runes": ""},
        "understory": {"render": "sprite", "types": [], "density": 0, "tufts": CLAY + "tuft_%s%s@3x.png"},
        "ambient_life": {
            "butterflies": {"count": 7, "picture": CLAY + "butterfly@3x.png",
                            "colors": [[1.0, 0.80, 0.26], [0.96, 0.56, 0.66], [0.56, 0.74, 1.0], [1.0, 0.62, 0.34]]},
            "fireflies": {"count": 0}, "clouds": {"count": 0}, "leaves": {"rate": 0}},
        "tree": {"render": "sprite", "variants": [{"picture": p} for p in
                                                  ("round_0", "pine_0", "round_1", "round_3", "round_2", "pine_1")]},
        "props": {"extra_types": ["rb_sun_stone"], "unseen": UNSEEN},
    },
}
ATMOSPHERE = {"day_tint": [1.0, 1.0, 1.0], "vignette": {"strength": 0.0, "color": [0.05, 0.06, 0.1]},
              "wind": {"strength": 1.2, "speed": 0.7}, "pollen": {"amount": 0}, "region_tint_alpha": 0.0,
              "grass": {"max": 0}, "sparkles": {"count": 0}}
COLLISION = {"tree_radius": 7, "great_tree_radius": 16, "rock_radius": 11, "pond_blocks": False, "body_radius": 6, "margin": 2}
# the bridge's rails
FENCES = [{"from": [BRIDGE[0] - 30, BRIDGE[1] + dy], "to": [BRIDGE[0] + 30, BRIDGE[1] + dy], "thickness": 4} for dy in (-20, 20)]

seed["_living_comment"] = (
    "LIVING BY THE RIVER (docs/worlds/riverbank.md; written by tools/gen_riverbank_world.py, which keeps everything "
    "above as it was). The current is a pure function of the shared clock: what it carries, where, and what washes up "
    "at the Wash (riverbank.current). Stick races off the Brook Bridge (riverbank.brook). The sun walks down the river "
    "from one sunning stone to the next, and salamanders bask on the warm one (riverbank.sun).")
seed["items"] = ITEMS
seed["props"] = PROPS
seed["seats"] = SEATS
seed["sit_lines"] = SIT_LINES
seed["art"] = ART
seed["_look_comment"] = (
    "HOW IT LOOKS: modelling clay, stop-motion (docs/world-mediums-design.md; written by tools/gen_riverbank_world.py, baked "
    "by gates-of-elyra/tools/riverbank_look). The camera is a little nearer than elsewhere.")
seed["camera_zoom"] = 1.4
seed["atmosphere"] = ATMOSPHERE
seed["collision"] = COLLISION
seed["fences"] = FENCES
seed["no_tufts"] = [[round(x), round(y)] for x, y in BROOK]      # nothing for the shears grows in the brook
seed["riverbank"] = {"current": CURRENT, "brook": BROOK_SPEC, "sun": SUN}

text = json.dumps(seed, indent="\t", ensure_ascii=False) + "\n"
for path in (SEED, FIXTURE):
    with open(path, "w") as f:
        f.write(text)
    print("wrote", os.path.relpath(path, ROOT))
