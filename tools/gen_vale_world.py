#!/usr/bin/env python3
"""Write the Vale's world: the hub, a homely forest valley drawn as a detailed painting.

Writes server/priv/world_seeds/vale.json and its test fixture gates-of-elyra/tests/world_fixtures/vale.json from the plan in
gates-of-elyra/tools/vale_wood/layout.py (where everything stands; run that first) and the sizes of the pictures baked by
gates-of-elyra/tools/vale_wood/bake.sh. This file holds what the plan doesn't: the props' words, what blocks you, the creatures,
the light and the crowd. What was decided, and why: docs/world-mediums-design.md; how it works: docs/worlds/vale.md.

Every id, label and form effect of the Vale before it is kept (the companion's memory keys off them). Same input, same world:
    python3 tools/gen_vale_world.py
"""

import json
import math
import os
import random
import re

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SEED_PATH = os.path.join(ROOT, "server/priv/world_seeds/vale.json")
FIXTURE_PATH = os.path.join(ROOT, "gates-of-elyra/tests/world_fixtures/vale.json")
WOOD = os.path.join(ROOT, "gates-of-elyra/tools/vale_wood")
ART = "res://assets/sprites/vale/"

L = json.load(open(os.path.join(WOOD, "layout.json")))
SIZES = json.load(open(os.path.join(ROOT, "gates-of-elyra/assets/sprites/vale/sizes.json")))
AT = L["at"]
W, H = L["size"]
rng = random.Random(0x7A1E)

# How wide each thing is where you walk into it, px. Whatever isn't here blocks nothing (a fern, a flower, a seat).
SOLID = {"oak_a": 9, "oak_b": 9, "oak_c": 9, "oak_d": 9, "beech_a": 8, "beech_b": 8, "gold": 8, "willow": 9, "blossom": 5,
         "birch_a": 4, "birch_b": 4, "birch_c": 4, "fir_a": 6, "fir_b": 6, "great_oak": 20, "great_beech": 18, "home_oak": 21,
         "rock_b": 5, "rock_c": 8, "rocks": 9, "standing_a": 7, "standing_b": 7, "standing_c": 7, "stump": 6,
         "bush_a": 6, "bush_b": 6, "bush_c": 6}
SWAY = {"fern": 0.25, "tuft": 0.35, "daisies": 0.3, "pinks": 0.3, "violets": 0.2, "buttercups": 0.3, "bluebells": 0.3, "corals": 0.3,
        "foxglove": 0.3, "bush": 0.12, "reeds": 0.3, "oak": 0.35, "beech": 0.4, "gold": 0.4, "willow": 0.6, "blossom": 0.5,
        "birch": 0.6, "fir": 0.25, "great": 0.2, "home": 0.15}

# ---------------------------------------------------------------- what can be looked at
PROPS = [
    {"id": "signpost", "type": "signpost", "position": AT["signpost"], "color": [0.58, 0.43, 0.3], "label": "a leaning signpost",
     "tags": ["made"], "upright": True},
    {"id": "dig_mound", "type": "dig_mound", "position": AT["dig_mound"], "color": [0.45, 0.34, 0.24], "label": "a mound of loose earth",
     "tags": ["earth", "odd"], "interactive": True,
     "lore": "The soil here is freshly turned and soft — something might be buried just under it. A digging shape could help.",
     "affordances": {"fox": "unearth"},
     "form_effects": {"unearth": {
         "hint": "Your fox-formed companion digs at the loose earth — and noses up a smooth, cool stone.",
         "spent_hint": "The earth here is already turned over.",
         "reveal": {"id": "unearthed_curio", "label": "a smooth, cool stone", "type": "chime_stone", "upright": True, "color": [0.66, 0.7, 0.78],
                    "tags": ["shiny", "stone"], "lore": "A river-worn stone, still cool from the earth — your companion nosed it up with pride.",
                    "offset": [22, -6]}}}, "upright": True},
    {"id": "berry_bush", "type": "berry_bush", "position": AT["berry_bush"], "color": [0.3, 0.46, 0.3], "label": "a bush heavy with berries",
     "tags": ["food", "plant"], "interactive": True,
     "lore": "The branches are alive with small movement, and it all goes still when you step close.",
     "affordances": {"cat": "coax"},
     "form_effects": {"coax": {
         "hint": "Your cat-formed companion folds its paws and goes statue-still beneath the branches — until the bush forgets it's there and fills, all at once, with birdsong.",
         "spent_hint": "The birds know that shape now. They keep their song to themselves."}}, "upright": True},
    {"id": "chime_stone", "type": "chime_stone", "position": AT["chime_stone"], "color": [0.66, 0.7, 0.78], "label": "a humming stone",
     "tags": ["sound", "stone"], "upright": True},
    {"id": "mushrooms", "type": "mushrooms", "position": AT["mushrooms"], "color": [0.86, 0.34, 0.32], "label": "a ring of red mushrooms",
     "tags": ["fungus", "odd"], "upright": True, "solid": False},
    {"id": "crystal", "type": "crystal", "position": AT["crystal"], "color": [0.62, 0.86, 0.8], "label": "a strange, warm light",
     "tags": ["shiny", "light"], "upright": True},
    {"id": "lantern", "type": "lantern", "position": AT["hearth"], "color": [0.95, 0.78, 0.42], "label": "the common fire",
     "tags": ["light", "made", "warm"], "upright": True},
    {"id": "bench", "type": "bench", "position": AT["bench"], "color": [0.55, 0.4, 0.28], "label": "a weathered bench",
     "tags": ["made", "rest"], "upright": True},
    {"id": "log", "type": "log", "position": AT["log"], "color": [0.46, 0.34, 0.26], "label": "a mossy fallen log",
     "tags": ["wood", "rest"], "interactive": True,
     "lore": "The trunk is hollow all the way through, and something pale is growing deep in the dark of it. Too narrow for a hand.",
     "affordances": {"rabbit": "wriggle"},
     "form_effects": {"wriggle": {
         "hint": "Your rabbit-formed companion folds itself into the hollow, wriggles, and backs out nosing a cluster of pale mushrooms into the light.",
         "spent_hint": "The hollow is empty now — just cool wood and the smell of moss.",
         "reveal": {"id": "hollow_mushrooms", "label": "a cluster of pale mushrooms", "type": "pale_mushrooms", "upright": True, "color": [0.86, 0.84, 0.76],
                    "tags": ["fungus", "odd"], "lore": "Pale as candle wax, and cold to the touch. They grew their whole lives in the dark of the log.",
                    "offset": [-6, 20]}}}, "upright": True},
    {"id": "wildflowers", "type": "wildflowers", "position": AT["wildflowers"], "color": [0.88, 0.46, 0.58], "label": "a patch of wildflowers",
     "tags": ["flower", "fragrant"], "upright": True},
    {"id": "basin", "type": "basin", "position": AT["basin"], "color": [0.7, 0.74, 0.8], "label": "a quiet stone basin",
     "tags": ["water", "still"], "upright": True},
    {"id": "fallen_stone", "type": "rubble_pile", "position": AT["fallen_stone"], "color": [0.56, 0.56, 0.58], "label": "a fallen stone, half-sunk in moss",
     "tags": ["stone", "old"], "interactive": True,
     "lore": "It has lain here long enough for the moss to close over its edges. There's a seam of dry earth beneath the lip — it hasn't always lain face-down.",
     "affordances": {"wolf": "heave"},
     "form_effects": {"heave": {
         "hint": "Your wolf-formed companion sets its shoulder to the stone and heaves — and the underside comes up carved.",
         "spent_hint": "The stone lies where your companion rolled it, carved face to the sky.",
         "reveal": {"id": "uncovered_carving", "label": "a weathered carving", "type": "carving", "upright": True, "color": [0.6, 0.58, 0.54],
                    "tags": ["made", "old", "odd"],
                    "lore": "Two shapes walking, cut deep enough to outlast the weather — a tall one, and a low one at its heel. Whoever cut it knew the feeling.",
                    "offset": [30, 10]}}}, "upright": True},
    {"id": "leaning_pillar", "type": "broken_pillar", "position": AT["leaning_pillar"], "color": [0.68, 0.66, 0.62], "label": "a leaning pillar, broken off short",
     "tags": ["made", "old", "high"], "interactive": True,
     "lore": "Whatever it held up is long gone. It stands a little taller than you can reach — from the top of it you could see the whole overlook.",
     "affordances": {"bird": "survey"},
     "form_effects": {"survey": {
         "hint": "Your bird-formed companion drops onto the pillar top, turns once against the sky, and comes back low and insistent — there's something out in the far grass.",
         "spent_hint": "Your companion has already shown you what it saw from up there.",
         "reveal": {"id": "spotted_blooms", "label": "a hidden flush of late blooms", "type": "late_blooms", "upright": True, "color": [0.92, 0.72, 0.84],
                    "tags": ["flower", "fragrant", "hidden"],
                    "lore": "Deep in the grass where nothing walks, a whole drift of them, opened for no one. You'd never have found this from the ground.",
                    "position": [AT["leaning_pillar"][0] + 74, AT["leaning_pillar"][1] - 66]}}}, "upright": True},
    {"id": "rod_post", "type": "rod_post", "position": AT["rod_post"], "color": [0.52, 0.4, 0.28], "label": "a fishing rod resting on a post",
     "tags": ["made"], "interactive": True, "gives": "rod",
     "lore": "A weathered post at the pond's edge, with a hook worn smooth where a rod has rested.", "upright": True},
]

# ---------------------------------------------------------------- the seats: round the hearth, and the bench at the Overlook
SEAT_ANGLES = (0.3, 1.35, 2.4, 3.5, 4.6, 5.5)      # (tools/vale_wood/things.py draws each seat turned to the fire)
hx, hy = AT["hearth"]
seats, seat_trees = [], []
for i, a in enumerate(SEAT_ANGLES):
    x, y = hx + 37 * math.cos(a), hy - 26 * math.sin(a)
    f = (hx - x, hy - y)
    n = math.hypot(*f)
    seat_trees.append([round(x), round(y), "vale_seat_%d" % i])
    # you sit ON it: drawn just in front of it, lifted onto the cushion, and stood up on the side away from the fire
    seats.append({"id": "hearth_%d" % i, "at": [round(x), round(y) + 1], "face": [round(f[0] / n, 3), round(f[1] / n, 3)],
                  "off": [round(x - f[0] / n * 15), round(y - f[1] / n * 12)], "pose_lift": -3})
bx, by = AT["bench"]
for i, dx in enumerate((-9, 9)):
    seats.append({"id": "overlook_%d" % i, "at": [bx + dx, by + 2], "face": [0, 1], "off": [bx + dx, by + 16], "pose_lift": -3})

# ---------------------------------------------------------------- everything that stands
trees = [[x, y, "vale_" + k] for k, x, y in L["trees"] + L["small"]] + seat_trees
trees.sort(key=lambda t: (t[1], t[0]))


def in_water(x, y, pad):
    return any(math.hypot(x - a, y - b) < r + pad for a, b, r in L["ponds"])


def on_land(p, pad):
    return not in_water(p[0], p[1], pad) and all(math.hypot(p[0] - t[0], p[1] - t[1]) > pad + SOLID.get(t[2][5:], 0) for t in trees)


entities = {
    "ground": {"render": "paint", "tiles": ART, "scale": 3},
    "understory": {"render": "sprite", "prefix": ART, "types": [], "density": 0.0},
    # (its stones are the director's, so they take the light; the sparks in it are PortalView's)
    "gateway": {"render": "sprite", "bare": True, "motes": 14, "opening": [0, -27, 13, 20]},
    "ambient_life": {
        "butterflies": {"count": 7, "colors": [[0.98, 0.9, 0.5], [0.98, 0.98, 0.94], [0.96, 0.66, 0.34], [0.72, 0.8, 1.0], [0.92, 0.7, 0.86]]},
        "fireflies": {"count": 26, "color": [0.98, 0.95, 0.6]},
        "clouds": {"count": 0},
        "leaves": {"rate": 0.3, "colors": [[0.62, 0.72, 0.32], [0.82, 0.68, 0.3], [0.96, 0.74, 0.8]]},
    },
    "props": {"render": "sprite", "prefix": ART + "p_", "types": [], "unseen": ["vale_door", "vale_bridge"],
              "feet": {k[2:]: v["foot"] for k, v in SIZES.items() if k.startswith("p_")}},
}
for k in sorted({t[2][5:] for t in trees}):
    e = {"render": "sprite", "sway": SWAY.get(k.split("_")[0], 0.0), "foot": SIZES[k]["foot"], "shadow": 0}
    if os.path.exists(os.path.join(ROOT, "gates-of-elyra/assets/sprites/vale/%s_canopy@3x.png" % k)):
        e.update(trunk=ART + k + "_trunk@3x.png", canopy=ART + k + "_canopy@3x.png", see_through=True)
    else:
        e.update(sprite=ART + k + "@3x.png", small=True)
    entities["vale_" + k] = e
entities["tree"] = dict(entities["vale_oak_a"])      # (any kind this file doesn't know)

art = {
    "palette": {
        "ground_top": [0.36, 0.53, 0.25], "ground_bottom": [0.29, 0.46, 0.21],
        "foliage_dark": [0.17, 0.34, 0.24], "foliage_mid": [0.30, 0.50, 0.28], "foliage_light": [0.48, 0.64, 0.30],
        "bark": [0.37, 0.27, 0.21], "water": [0.22, 0.4, 0.42], "rim": [1.0, 0.96, 0.82],
        "shadow": [0.06, 0.12, 0.1], "water_rim": [0.72, 0.84, 0.76, 0.42],
    },
    "light": {"shadow_alpha": 0.22, "rim_strength": 0.2},
    "entities": entities,
    # the light turns on the shared clock instead (the `wood` block's hours; worlds/vale.gd)
    "daycycle": {"enabled": False},
}


# ---------------------------------------------------------------- regions (for the companion's discovery bond)
def rect(c, rx, ry):
    return {"min": [round(c[0] - rx), round(c[1] - ry)], "max": [round(c[0] + rx), round(c[1] + ry)]}


GL = L["glades"]
regions = [dict({"id": rid}, **rect(c, rx, ry)) for rid, c, rx, ry in (
    ("finding", AT["crystal"], 60, 44), ("grove", AT["wake"], 150, 90), ("commons", AT["hearth"], 70, 50),
    ("pals", AT["glade"], 105, 70), ("threshold", (0, -20), 260, 130), ("overlook", GL[4][:2], 170, 100), ("hollow", GL[7][:2], 160, 95),
    ("meadow", GL[6][:2], 260, 130), ("birchwood", GL[2][:2], 170, 105), ("spring", GL[3][:2], 120, 65), ("lakeshore", GL[5][:2], 260, 190),
    ("pines", (300, -770), 760, 90))]

# ---------------------------------------------------------------- the creatures: the ones who always lived here, at home in the new glades
old = json.load(open(SEED_PATH))
pals = old["ambient_pals"]
HOMES = [(AT["glade"], 90, 50), ((60, 60), 120, 55), (GL[2][:2], 130, 75), (GL[7][:2], 120, 65), (GL[6][:2], 190, 90),
         (GL[4][:2], 130, 70), ((420, 330), 90, 80), (AT["spring"], 90, 60), ((-430, 200), 100, 80), (AT["wake"], 110, 60)]
for i, pal in enumerate(pals):
    c, rx, ry = HOMES[i % len(HOMES)]
    for _ in range(400):
        p = (c[0] + rng.uniform(-rx, rx), c[1] + rng.uniform(-ry, ry))
        if on_land(p, 15) and math.dist(p, AT["hearth"]) > 60:
            break
    pal["home"] = [round(p[0]), round(p[1])]
    pal["roam_radius"] = round(min(110, (rx + ry) * 0.6))

# ---------------------------------------------------------------- the spec
wx, wy = AT["wake"]
gx, gy = AT["gate"]
PARTS = sorted({d[0] for d in L["decals"]} | {"footbridge", "lantern", "string", "gate", "gate_asleep", "door_ivy", "flame_0"})
spec = {
    "_comment": "The Vale: the hub world, a homely forest valley drawn as a detailed painting, with the Gateway on a broad green at its "
                "heart. A newcomer wakes in a secluded glade up in the north-west; everyone else arrives on the green. GENERATED by "
                "tools/gen_vale_world.py from gates-of-elyra/tools/vale_wood/: edit those, not this file.",
    "world_id": "vale",
    "_chopping_comment": "The Vale is the companion's place: its trees are for keeping, so no axe works here (home building; Server.Harvest).",
    "chopping": False,
    "_regions_comment": "Named AREAS for new-area discovery (a bond source): the companion's bond deepens the first time it reaches each. "
                        "Rectangles in world space, first match wins; no tints (the ground carries the mood).",
    "regions": regions,
    "bounds": {"min": [-W // 2, -H // 2], "max": [W // 2, H // 2]},
    "_border_comment": "No treeline ring: the world's edge is the deep wood the plan grows there.",
    "border": {"ring": False},
    "collision": {"tree_radius": 7, "great_tree_radius": 18, "pond_blocks": True, "body_radius": 6, "margin": 2,
                  "kind_radius": {k: SOLID.get(k[5:], 0) for k in sorted({t[2] for t in trees})}},
    "landmarks": [],
    "camera_zoom": 1.7,
    "crowd": {"cell": 480, "full": 40, "lite": 80},
    "ground_color": [0.33, 0.49, 0.24],
    "music": old.get("music", {"track": "res://assets/music/vale.ogg", "volume_db": -22}),
    "art": art,
    "atmosphere": {
        "day_tint": [1.0, 1.0, 1.0],
        "vignette": {"strength": 0.2, "color": [0.05, 0.07, 0.04]},
        "wind": {"strength": 2.0, "speed": 1.0},
        "pollen": {"amount": 20, "color": [1.0, 0.96, 0.78]},
        "glow": {"pulse_speed": 1.3},
    },
    "player_spawn": [wx, wy],
    "companion_spawn": [wx - 26, wy + 14],
    "ponds": [{"center": [x, y], "radius": r, "color": [0.24, 0.42, 0.44]} for x, y, r in L["ponds"]],
    "path_meander": 0,
    "paths": [],
    "trees": trees,
    "_props_comment": "Each has a stable 'id' (the companion's memory keys off it). 'upright' props stand in the depth-sorted layer as "
                      "their own sprites (Scenery._add_upright_props), so you walk behind them.",
    "props": PROPS,
    "seats": seats,
    "sit_lines": ["You sit down by the fire. Nobody here is in a hurry.", "The kettle ticks. Your companion settles beside you."],
    "_gateway_comment": old.get("_gateway_comment", ""),
    "gateway": dict(old["gateway"], position=[gx, gy], arrival_offset=[-14, 94], arrival_spread=[150, 42]),
    "_arrivals_comment": "Places you can come back to that aren't portals (WorldRouter.arrival_portal_id): the round door, from home.",
    "arrivals": [{"id": "home_door", "position": AT["door"], "arrival_offset": [4, 26]}],
    "_wood_comment": "What the Vale's own director (scripts/presentation/mechanics/worlds/vale.gd) stands up: what lies flat on the ground "
                     "(picture, x, y), the lanterns in the boughs (x, y, how high, px), the string of lights, the bridge, the hearth, the "
                     "round door that leads to your own home, and the hours of the light.",
    "wood": {
        "hours": {"day_s": 240, "evening_s": 240, "turn_s": 120},
        "flat": [["bridge_deck", *AT["bridge"]], ["footbridge", *AT["footbridge"]]] + L["decals"],
        "sizes": {n: [*SIZES[k]["size"], SIZES[k]["foot"]] for n, k in {**{k: k for k in PARTS}, "bridge_deck": "bridge", "bridge_rail": "bridge"}.items()},
        "hang": [[x, y, round(z * 14.24, 1)] for x, y, z in L["hang"]],
        "oak": AT["oak"], "bridge": AT["bridge"], "hearth": AT["hearth"], "door": AT["door"],
    },
    "_ambient_pals_comment": old.get("_ambient_pals_comment", ""),
    "ambient_pals": pals,
}


def compact_json(obj):
    """Indented JSON, but any list of plain numbers/strings (a point, a colour, a tree) kept on one line, and lists of those packed."""
    text = json.dumps(obj, indent=1, ensure_ascii=False)
    flat = re.compile(r"\[\s*((?:-?[\d.eE+-]+|\"[^\"\n]*\")(?:,\s*(?:-?[\d.eE+-]+|\"[^\"\n]*\"))*)\s*\]")
    return flat.sub(lambda m: "[" + ", ".join(x.strip() for x in m.group(1).split(",")) + "]", text) + "\n"


for path in (SEED_PATH, FIXTURE_PATH):
    with open(path, "w") as f:
        f.write(compact_json(spec))
print("%d standing, %d ponds, %d flat, %d KB" % (len(trees), len(L["ponds"]), len(L["decals"]), os.path.getsize(SEED_PATH) // 1024))
