#!/usr/bin/env python3
"""Generate LINGERLONG, the plaza in the sky, as a world spec.

A marble plaza floating in a pastel sky where it is always the same late afternoon (3200 x 3400). It is the
game's hangout world: the least puzzle and the most "a place to be with friends", so the middle of it is open
floor, kept clear for a crowd. Its story: Lingerlong was built as the place to meet. Everyone said "see you
there", and then everyone was a little late, so the plaza decided to wait, and has kept the same golden
afternoon going ever since so nobody would miss it.

The ground is ONE shader (PlazaGround, the spec's `plaza` block plus the art block's ground entity, render
"plaza"): polished marble checks inside the floors, a still pool, and everywhere else the sky, with clouds
drifting below. You can only stand on a floor or in the pool (PlazaRealm fences the union of them).

Regions, south to north: the Arrival Steps (where you come in), the Fountain Court with the wishing fountain
in its middle, the Palm Court (west) and the Gallery of Nobodies (east), the Pool Deck, and the Pool, whose
far edge is the edge of the world. (Since 2026-12 it is a candlelit lounge with a night terrace out of its back
door; see docs/worlds/lingerlong.md.) Beside the back door hangs a painting of the terrace at midnight, a table
laid for two under the stars: the midnight the lounge has been saving, a little terrace floating on its own far
to the north.

Its one SECRET (reveal type "doorway"): the place card on the table for two, on that terrace. The way there is
the painting (the `doorway` block): only your companion can go into it first.

Everything is hand-authored and symmetric, because it is architecture, not scatter. Standing art's foot lines
come from gates-of-elyra/data/ll_details.json (the art's reflection margin) when it exists.

Art: gates-of-elyra/tools/gen_lingerlong.py. Writes the server seed and the client test fixture.
Run from the repo root:  python3 tools/gen_lingerlong_world.py
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rig_people  # noqa: E402

S = "res://assets/sprites/"
BOUNDS_MIN = (-1600, -2200)
BOUNDS_MAX = (1600, 1200)
PLAYER_SPAWN = [0, 1010]
COMPANION_SPAWN = [-34, 1036]
PORTALS = [
    {"id": "lingerlong_way_home", "type": "portal", "position": [-160, 1010], "color": [0.98, 0.78, 0.86], "label": "the way back to the Vale",
     "target_world": "11111111-1111-1111-1111-111111111111", "target_portal": "vale_gateway"},
]

# ── colours (the contract's palette) ────────────────────────────────────────────────────────────────
def hexc(h, a=None):
    h = h.lstrip("#")
    c = [round(int(h[i:i + 2], 16) / 255.0, 3) for i in (0, 2, 4)]
    return c + [a] if a is not None else c


ROSE, MINT, LILAC, PEACH, DUSK = hexc("#f3c9d3"), hexc("#bfe6d8"), hexc("#d9cdf5"), hexc("#fbd9bf"), hexc("#8f86c9")
MARBLE, BRASS, CUSHION, PEARL = hexc("#f6efe6"), hexc("#e9c46a"), hexc("#f29bb5"), hexc("#fff6e6")
# the lounge's velvets (chair pads, stools, booth benches: the props' tint layer)
VELVETS = [hexc("#7a2f52"), hexc("#2f5f63"), hexc("#8a4a2c"), hexc("#5a3a7a"), hexc("#94304a")]
PLUM_V, TEAL_V, RUST_V, GRAPE_V, ROSE_V = VELVETS
WALNUT_C = hexc("#6a4330")

# ── the floors and the pool (x0, y0, x1, y1) ────────────────────────────────────────────────────────
# South to north: the porch (where you come in), the LOUNGE (a candlelit room on the slab: wood floor, walls all
# round, the bar along its north-west, booths down its east wall, the little fountain in its middle), the night
# TERRACE out of its back door, the pool (whose far edge is the edge of the world), and far off on its own, the
# midnight terrace the painting opens on.
ROOM = (-840, -180, 840, 880)                      # the lounge, walls included
IN = (-820, -160, 820, 860)                        # its floor inside the walls
FLOORS = [
    ("lounge", ROOM, hexc("#5e3a26"), hexc("#8c5b3b"), "wood"),
    ("porch", (-300, 880, 300, 1120), hexc("#6f6383"), hexc("#8a7c9c"), "marble"),
    ("night_terrace", (-1000, -460, 1000, -180), hexc("#c2ae8e"), hexc("#a8937a"), "pavers"),
    ("evening_terrace", (-200, -2000, 200, -1760), hexc("#25233f"), hexc("#363256"), "marble"),
    # stone decks down either side of the pool, so the water has a stone edge all round but its far one
    ("pool_deck_w", (-1000, -1000, -800, -460), hexc("#c2ae8e"), hexc("#a8937a"), "pavers"),
    ("pool_deck_e", (800, -1000, 1000, -460), hexc("#c2ae8e"), hexc("#a8937a"), "pavers"),
]
# The pool: waist deep for a person once you're past the steps (`depth` px of a body under the water, reached
# `ramp` px in from a stone edge). Its north edge is an INFINITY EDGE: the water runs right up to the brim and
# over, and beyond it is only sky.
POOL = (-800, -1000, 800, -460)
POOL_DEPTH = 10
POOL_RAMP = 56
# A low stone PARAPET round the terrace and the decks wherever they meet the sky (not the infinity edge): `PARAPET`
# px of capping stone, with a fence along it so nobody walks on it.
PARAPET = 14
PARAPET_FLOORS = ("night_terrace", "pool_deck_w", "pool_deck_e")
TERRACE = FLOORS[3][1]
EVENING = {"rect": [TERRACE[0] - 360, TERRACE[1] - 200, TERRACE[2] + 360, TERRACE[3] + 260], "from_y": -1500}
RUGS = [
    {"id": "west_rug", "rect": [-700, 190, -400, 750], "field": hexc("#5c2238"), "trim": hexc("#c89a52")},
    {"id": "east_rug", "rect": [390, 190, 690, 750], "field": hexc("#3e3566"), "trim": hexc("#c89a52")},
    {"id": "runner", "rect": [-44, 560, 44, 856], "field": hexc("#6e2a3c"), "trim": hexc("#d6aa5e")},
    {"id": "window_rug", "rect": [110, -150, 720, -40], "field": hexc("#5c2238"), "trim": hexc("#c89a52")},
]
PLAZA = {
    "tile": 40,
    "edge_radius": 4.0,
    "plank_w": 10, "plank_l": 76,
    "floors": [dict({"id": f, "rect": list(r), "tile_b": b, "tile_a": a}, **({"style": st} if st != "marble" else {}),
                    **({"parapet": PARAPET} if f in PARAPET_FLOORS else {}))
               for f, r, b, a, st in FLOORS],
    "pool": {"rect": list(POOL), "depth": POOL_DEPTH, "ramp": POOL_RAMP, "infinity": "north"},
    "evening": EVENING,
    "rugs": [{"rect": r["rect"], "field": r["field"], "trim": r["trim"]} for r in RUGS],
    "light": {"map": "res://assets/sprites/ll_lightmap.png", "rect": [-1100, -1100, 1100, 1200]},
}

REGIONS = [
    ("the_porch", (-300, 880), (300, 1200), PEACH),
    ("the_lounge", (-840, -180), (840, 880), ROSE),
    ("the_bar", (-840, -180), (-240, 60), ROSE),
    ("night_terrace", (-1000, -460), (1000, -180), DUSK),
    ("the_pool", (-1000, -1000), (1000, -460), [0.66, 0.9, 0.94]),
    ("evening_terrace", (-200, -2000), (200, -1760), DUSK),
]

# ── standing art: sizes (world px) and foot lines ───────────────────────────────────────────────────
SIZES = {
    "ll_palm_a_trunk": (64, 112), "ll_palm_b_trunk": (64, 112), "ll_palm_c_trunk": (64, 112),
    "ll_great_palm_trunk": (112, 180), "ll_column": (28, 92), "ll_column_broken": (28, 44),
    "ll_arch": (96, 120), "ll_plinth": (36, 28), "ll_lamp": (20, 72), "ll_lamp_lit": (20, 72),
    "ll_umbrella": (60, 72), "ll_fountain_base": (176, 96), "ll_fountain_top": (176, 150),
    "ll_bench": (56, 28), "ll_lounger": (28, 52), "ll_planter": (36, 36), "ll_fern_pot": (24, 30),
    "ll_plaque": (22, 26), "ll_urn": (22, 30), "ll_pool_rail": (20, 26), "ll_ball": (20, 20),
    "ll_table_set": (48, 40), "ll_chair": (20, 30), "ll_cushion": (22, 12), "ll_place_card": (12, 10), "ll_towel": (22, 14),
}
LOUNGE_TALL = ["ll_wall_panel", "ll_wall_picture", "ll_wall_sconce", "ll_wall_window", "ll_wall_bottles", "ll_wall_door",
               "ll_wall_side", "ll_wall_side_end", "ll_wall_low", "ll_wall_post", "ll_bar_a", "ll_bar_b", "ll_bar_c",
               "ll_bar_end", "ll_bar_return", "ll_round_table_a", "ll_round_table_b", "ll_round_table_c", "ll_booth_table",
               "ll_booth_back", "ll_floor_lamp"]
LOUNGE_PROPS = ["ll_settee_s", "ll_settee_n", "ll_chair_s", "ll_chair_n", "ll_chair_e", "ll_chair_w", "ll_stool", "ll_booth_s", "ll_booth_seat"]
DETAILS_PATH = "gates-of-elyra/data/ll_details.json"
DETAILS = json.load(open(DETAILS_PATH)) if os.path.exists(DETAILS_PATH) else {}
for _s in LOUNGE_TALL + LOUNGE_PROPS:
    if _s in DETAILS:
        SIZES[_s] = (DETAILS[_s]["w"], DETAILS[_s]["h"])
GUESSED = []


def foot(stem):
    if stem in DETAILS and "foot" in DETAILS[stem]:
        return float(DETAILS[stem]["foot"])
    GUESSED.append(stem)
    if stem in ("ll_ball", "ll_place_card"):
        return 0.0
    return float(round(SIZES[stem][1] / 7.0))


def height(stem):
    if stem in DETAILS and "h" in DETAILS[stem]:
        return float(DETAILS[stem]["h"])
    return float(SIZES[stem][1])


# ── the fountain and the doorway ─────────────────────────────────────────────────────────────────────
FOUNTAIN_SCALE = 0.62
FOUNTAIN_C = (0, 400)
FOUNTAIN = {"id": "wishing_fountain", "center": list(FOUNTAIN_C), "radius": round(72 * FOUNTAIN_SCALE)}
FENCES = [{"from": [FOUNTAIN_C[0] - 31, FOUNTAIN_C[1] - 3], "to": [FOUNTAIN_C[0] + 31, FOUNTAIN_C[1] - 3], "thickness": 40}]

PAINTING_X = -160    # the painting hangs in the north wall here, west of the back door (a wall piece of its own)
EASEL_AT = (100, -1812)   # the way back: a painting of the lounge on an easel, east of the table, clear of it
EASEL_HALF = 36           # half its width, legs and all

# Both ends of the doorway are ArchViews (the gate calls them "arches"): the lounge's `painting` art (a gilt frame
# round a see-through canvas, the midnight drawn under it), whose collision is the wall's own fence, and the
# terrace's `easel` art (the same frame on an easel), with small solids for the frame's sides and the legs' feet so
# you go in through the canvas.
_ex, _ey = EASEL_AT
BUILDINGS = [
    {"id": "midnight_painting", "view": "arch", "art": "painting", "picture": "midnight",
     "rect": [PAINTING_X - 40, -172, 80, 12], "h": 120, "solid_rects": []},
    {"id": "lounge_painting", "view": "arch", "art": "easel", "picture": "lounge",
     "rect": [_ex - EASEL_HALF, _ey - 8, 2 * EASEL_HALF, 8], "h": 120,
     "solid_rects": [[_ex - 30, _ey - 6, 6, 6], [_ex + 24, _ey - 6, 6, 6],
                     [_ex - EASEL_HALF - 2, _ey - 6, 6, 6], [_ex + EASEL_HALF - 4, _ey - 6, 6, 6]]},
]
# ── the doorway: the painting's secret way (DoorwayGate / DoorwayDirector) ─────────────────────────────
# A painting on the north wall, beside the back door, shows the terrace at a deep starry midnight, a table laid for
# two. It is full length, standing on the floor like a door. Walk up to it yourself and it is only paint; send your
# companion (tap the painting, or Go look near it) and it trots up to it, sniffs at the canvas, and walks INTO the
# picture, and while it waits in there, small, looking back at you, the painting is open: walk into it and you are
# both on the midnight terrace (`through`). The terrace's
# painting of the lounge at dusk, on an easel (`back_at`), takes you back to the floor in front of the first (`back_to`).
# The crossing line is `line` px SOUTH of the wall's foot (a negative `line`), since you can only walk up to a wall.
DOORWAY = {
    "arch": "midnight_painting", "at": [PAINTING_X, -160], "through": [14, -1834], "back_arch": "lounge_painting",
    "back_at": list(EASEL_AT), "back_to": [PAINTING_X, -118],
    "beside": [-22, 14],
    "middle": -43, "figure_from": [0, 18], "hop": 0, "inside_at": [-4, -24], "inside_scale": 0.55,
    "ask_range": 380, "tap_radius": 40, "threshold": 18, "reach": 10,
    "go_speed": 92, "run_speed": 128, "run_distance": 240, "go_patience": 8, "pet_pause": 2.5,
    "sniff_low": 1.8, "sniff_high": 1.0, "step_seconds": 1.6, "vanish": 0.06,
    "hold_low": 7.0, "hold_high": 16.0, "out_seconds": 1.4, "cooldown": 1.2,
    "door_half_width": 22, "line": -12, "back_line": 4, "step_max": 48,
    "notice_range_low": 260, "notice_range_high": 560, "notice_cooldown_low": 16, "notice_cooldown_high": 7, "notice_hold": 2.4,
    "lines": {
        "notice": "Your companion keeps looking at the painting by the back door. A terrace at midnight, a table laid for two.",
        "set_off": "Your companion sets off for the painting by the back door.",
        "busy": "Your companion is already on its way to the painting.",
        "sniff": "It sniffs at the edge of the canvas, ears up.",
        "inside": "Your companion walks into the painting and turns to look back at you. It's waiting.",
        "came_out": "Your companion trots back out of the painting and finds you. Ask again whenever you like.",
        "called_out": "Your companion trots out of the painting and comes to you.",
        "called_off": "Your companion leaves the painting for now and comes to you.",
        "lost_way": "Your companion can't find its way to the painting from here.",
        "plain_through": "Your nose nearly touches the canvas. It's only paint, for now. Your companion looks up at it.",
        "through": "You step into the painting after it, into the middle of the night.",
        "back": "You step into the painting of the lounge, and you're back in its evening, by the back door. It waited for you too.",
    },
}

# ── trees: [x, y, kind] (walls, the bar, tables, lamps, palms) ───────────────────────────────────────
TREES = []
LANDMARKS = []
LIGHTS = []      # [x, y, radius, strength, colour]: baked into the floor's light map (bake_light_map)
GLOWS = []       # [x, y, radius, alpha, colour]: soft halos the director draws over everything (candles, lamps)
CANDLE = [1.0, 0.70, 0.42]
SCONCE = [1.0, 0.78, 0.52]
DUSKLIGHT = [0.62, 0.52, 0.86]


def tree(x, y, kind):
    TREES.append([x, y, kind])


# THE WALLS. The north wall, in 80-wide pieces standing on y = -160: shelves of bottles behind the bar, then panels,
# sconces and a picture, the back door in the middle, tall windows onto the dusk down the east half.
NORTH = {}
for k in range(21):
    x = -800 + 80 * k
    if x <= -320:
        kind = "bottles"
    elif x == 0:
        kind = "door"
    elif x < 0:
        kind = {-240: "panel", -160: "picture", -80: "sconce"}[x]
    else:
        kind = {80: "sconce", 160: "window", 240: "sconce", 320: "window", 400: "sconce", 480: "window", 560: "sconce",
                640: "window", 720: "picture", 800: "panel"}[x]
    if x == PAINTING_X:
        kind = "painting"    # not a tree: the doorway's own wall piece (BUILDINGS)
    NORTH[x] = kind
    if kind != "painting":
        tree(x, IN[1], "ll_wall_" + kind)
    if kind == "sconce":
        LIGHTS.append([x + 3, IN[1] + 26, 120, 0.55, SCONCE])
        GLOWS.append([x + 3, IN[1] - 72, 22, 0.35, SCONCE])
    elif kind == "window":
        LIGHTS.append([x, IN[1] + 30, 90, 0.22, DUSKLIGHT])
    elif kind == "bottles":
        LIGHTS.append([x, IN[1] + 40, 100, 0.30, [1.0, 0.66, 0.46]])
# the side walls (only their tops show) and the low south wall (a cutaway), with the front doors in it
for y in range(IN[1] + 80, ROOM[3] + 1, 80):
    end = y == ROOM[3]
    for x in (ROOM[0] + 10, ROOM[2] - 10):
        tree(x, y, "ll_wall_side_end" if end else "ll_wall_side")
DOOR_HALF = 80
for s in (-1, 1):
    for k in range(9):
        tree(s * (780 - 80 * k), ROOM[3], "ll_wall_low")
    tree(s * (DOOR_HALF + 10), ROOM[3], "ll_wall_post")
FENCES += [
    {"from": [ROOM[0], -170], "to": [-36, -170], "thickness": 20},
    {"from": [36, -170], "to": [ROOM[2], -170], "thickness": 20},
    {"from": [ROOM[0] + 10, -170], "to": [ROOM[0] + 10, ROOM[3]], "thickness": 20},
    {"from": [ROOM[2] - 10, -170], "to": [ROOM[2] - 10, ROOM[3]], "thickness": 20},
    {"from": [ROOM[0], 870], "to": [-DOOR_HALF, 870], "thickness": 20},
    {"from": [DOOR_HALF, 870], "to": [ROOM[2], 870], "thickness": 20},
]

# THE BAR, along the north-west: a counter on y = -40 from the west wall to -260, its return running up to the wall
# (the bartender's side is closed), stools along its front, the cordial urn in the middle.
BAR_KINDS = {-780: "a", -700: "c", -620: "a", -540: "b", -460: "a", -380: "c", -300: "end"}
BAR_Y = -40
for x, k in BAR_KINDS.items():
    tree(x, BAR_Y, "ll_bar_" + k)
    LIGHTS.append([x, BAR_Y + 14, 80, 0.32, CANDLE])
tree(-270, -60, "ll_bar_return")
FENCES += [{"from": [ROOM[0], BAR_Y - 10], "to": [-262, BAR_Y - 10], "thickness": 22},
           {"from": [-270, -170], "to": [-270, BAR_Y - 10], "thickness": 22}]
GLOWS += [[-540 + dx, BAR_Y - 76, 12, 0.45, c] for dx, c in ((-7, [0.96, 0.62, 0.24]), (0, [0.62, 0.48, 0.92]), (7, [0.40, 0.78, 0.52]))]
BARTENDERS = [("bartender", -540, rig_people.BARTENDER), ("bartender_2", -720, rig_people.BARTENDER_2),
              ("bartender_3", -380, rig_people.BARTENDER_3)]
BARTENDER_Y = -104

# THE BAR (Server.Worlds.Lingerlong; docs/worlds/lingerlong.md, "Drinks"): the bartender pours the lounge's own
# drinks, a coin or two each, one of them today's special (a coin less; DayClock.shuffle, the same on both sides).
# Nobody is turned away: whatever you can't pay is on the house. Sit anywhere and sip (Server.Tea.sip/2). Their looks
# (glass, colour, hot or cold) and what a sip of each says are the client's data/drinks.json, since a drink can be sipped
# in any world; their names, prices and the bar's words are here.
DRINKS = [
    {"id": 1203, "key": "ll_moonfruit_spritz", "name": "Moonfruit Spritz", "color": [0.98, 0.88, 0.58], "price": 2,
     "blurb": "pale gold and fizzing, a slice of moonfruit on the rim"},
    {"id": 1204, "key": "ll_dusk_cordial", "name": "Dusk Cordial", "color": [0.86, 0.40, 0.52], "price": 2,
     "blurb": "rose-dark, poured from the big urn, sweet and slow"},
    {"id": 1205, "key": "ll_starfizz", "name": "Starfizz", "color": [0.56, 0.58, 0.98], "price": 2,
     "blurb": "violet-blue, and the bubbles glint like tiny stars"},
    {"id": 1206, "key": "ll_velvet_cocoa", "name": "Velvet Cocoa", "color": [0.52, 0.32, 0.24], "price": 2,
     "blurb": "hot, thick and dark, in a mug you hold with both hands"},
    {"id": 1207, "key": "ll_lilac_tonic", "name": "Lilac Tonic", "color": [0.80, 0.68, 0.96], "price": 1,
     "blurb": "cool and bitter-sweet, with a sprig of lilac"},
    {"id": 1208, "key": "ll_ember_cider", "name": "Ember Cider", "color": [0.96, 0.58, 0.26], "price": 2,
     "blurb": "warm amber cider, spiced, steaming gently"},
]
BAR = {
    "at": [-540, -30], "reach": 270, "counter": [-780, -300, -30], "salt": 731, "bartender": "bartender", "bartenders": [b[0] for b in BARTENDERS],
    "drinks": [{"key": d["key"], "price": d["price"], "name": d["name"], "blurb": d["blurb"]} for d in DRINKS],
    "lines": {
        "hello": "The bartender looks up and smiles. \"Sit anywhere you like. What'll it be?\"",
        "special": "Today's special",
        "poured": "The bartender pours you a %s. It's in your hand: sit anywhere and sip it.",
        "on_house": "The bartender pours you a %s and waves your coins away. \"On the house.\"",
        "away": "Come up to the bar to order.",
        "sit_first": "Find a seat first. Drinks are for sitting down with.",
        "ordered_friend": "%s orders something at the bar.",
        "sipped_friend": "%s sips their drink.",
        "companion": "Your companion gets a little dish of its own, and laps at it, very pleased.",
    },
}

# ── props ───────────────────────────────────────────────────────────────────────────────────────────
PROPS = []
SEATS = []


def prop(id, type, pos, color, label, lore=None, tags=None, solid=None, radius=None):
    p = {"id": id, "type": type, "position": [round(pos[0]), round(pos[1])], "color": [round(c, 3) for c in color], "label": label}
    if tags:
        p["tags"] = tags
    if lore:
        p["interactive"] = True
        p["lore"] = lore
    if solid is not None:
        p["solid"] = solid
    if radius is not None:
        p["collision_radius"] = radius
    PROPS.append(p)
    return p


def seat(id, at, face, off=None, pose=None, pose_lift=None, table=None):
    """A seat: `at` is where a sitter stands (its anchor, inside the furniture's collision), `face` the way they look,
    `off` where they step off to when they get up (clear of the furniture; a step south of the anchor if not given).
    `pose` "lie" lies you down (head the way it faces); `pose_lift` raises the sitting or lying figure (SeatLogic)."""
    fx, fy = face
    n = math.hypot(fx, fy) or 1.0
    if off is None:
        off = (at[0], at[1] + 22)
    st = {"id": id, "at": [round(at[0]), round(at[1])], "face": [round(fx / n, 3), round(fy / n, 3)],
          "off": [round(off[0]), round(off[1])]}
    if pose is not None:
        st["pose"] = pose
    if pose_lift is not None:
        st["pose_lift"] = pose_lift
    if table is not None:
        # a seat at a table: where it stands and how high its top is, and how high a chair's seat is, so your
        # companion can sit up with you by its shape (TablePerch: on the table, a free chair, under the table)
        st["table"] = {"at": [round(table[0]), round(table[1])], "lift": table[2], "seat_lift": table[3]}
    SEATS.append(st)


# the stools along the bar: you sit facing it (and the bartender)
for i, x in enumerate(range(-760, -300, 72)):
    prop("bar_stool_%d" % (i + 1), "ll_stool", (x, -14), RUST_V if i % 2 else PLUM_V, "a bar stool", solid=False)
    seat("bar_stool_%d" % (i + 1), (x, -20), (0, -1), (x, 6))

# the bartender, behind the bar (drawn as a real person, a PlayerView in the Soft style, from tools/rig_people.py;
# its sheet is baked by tests/bake_npc_sheets.gd). Examine her (or Use at the bar) for the drinks.
# Three of them along it: whoever's nearest serves you.
for _id, _x, _look in BARTENDERS:
    _bt = prop(_id, "unseen", (_x, BARTENDER_Y), PLUM_V, "the bartender", tags=["person", "warm", "made"], solid=False,
               lore="\"Sit anywhere you like. What'll it be?\"")
    _bt["person"] = {"look": _look}
    _bt["facing"] = [0, 1]

TABLES = []      # (id, x, y): the round tables and the booths' tables (where a saved seat's card can sit)
TABLE_LORE = [
    "A little round table with a candle in amber glass. The candle never seems to burn down. Nobody minds.",
    "A table for four. Somebody has left a ring from a glass, exactly the size of a ring from a glass.",
    "The candle on this table leans a little toward whoever sits nearest. It has favourites.",
]


TABLE_LIFT = 22      # how high a round table's top stands (px): a cat or a bird sits up there
CHAIR_LIFT = 10      # ...and a chair's seat
BOOTH_LIFT = 17      # a booth's table


def table_set(id, x, y, kind, velvet, sides=("n", "s", "e", "w"), lore=None):
    """A round table (y-sorted, a candle on it) and chairs round it: north of it a chair facing us, south one facing
    away, a chair either side in profile. Every chair is a seat facing the table."""
    tree(x, y, "ll_round_table_" + kind)
    TABLES.append((id, x, y))
    LIGHTS.append([x, y - 4, 96, 0.95, CANDLE])
    GLOWS.append([x, y - 30, 24, 0.42, CANDLE])
    if lore:
        prop(id, "ll_table_lore", (x, y + 1), WALNUT_C, "a little round table", lore, tags=["table", "candle"], solid=False)
    tb = (x, y, TABLE_LIFT, CHAIR_LIFT)
    for s in sides:
        if s == "n":
            prop(id + "_n", "ll_chair_s", (x, y - 22), velvet, "a chair", solid=False)
            seat(id + "_n", (x, y - 26), (0, 1), (x, y - 46), pose_lift=4, table=tb)
        elif s == "s":
            prop(id + "_s", "ll_chair_n", (x, y + 28), velvet, "a chair", solid=False)
            seat(id + "_s", (x, y + 22), (0, -1), (x, y + 46), table=tb)
        elif s == "e":
            prop(id + "_e", "ll_chair_w", (x + 32, y + 4), velvet, "a chair", solid=False)
            seat(id + "_e", (x + 32, y), (-1, 0), (x + 54, y + 4), table=tb)
        elif s == "w":
            prop(id + "_w", "ll_chair_e", (x - 32, y + 4), velvet, "a chair", solid=False)
            seat(id + "_w", (x - 32, y), (1, 0), (x - 54, y + 4), table=tb)


# the floor either side of the fountain: tables in staggered rows, close enough to talk across, a candle on every one
WEST = [(-230, 130), (-230, 360), (-250, 600), (-230, 800), (-450, 240), (-450, 470), (-450, 700), (-650, 130), (-650, 360),
        (-650, 590), (-650, 800)]
for i, (x, y) in enumerate(WEST):
    table_set("west_table_%d" % (i + 1), x, y, "abc"[i % 3], VELVETS[i % len(VELVETS)], lore=TABLE_LORE[i % 3] if i in (1, 4, 8) else None)
EAST = [(230, 130), (230, 360), (250, 600), (230, 800), (440, 240), (440, 470), (440, 700), (620, 130), (620, 360),
        (620, 590), (620, 800)]
for i, (x, y) in enumerate(EAST):
    table_set("east_table_%d" % (i + 1), x, y, "bca"[i % 3], VELVETS[(i + 2) % len(VELVETS)], lore=TABLE_LORE[2] if i == 5 else None)
# tables for two under the windows
for i, x in enumerate([200, 440, 680]):
    table_set("window_table_%d" % (i + 1), x, -96, "abc"[i], TEAL_V if i % 2 else GRAPE_V, sides=("e", "w"))

# THE BOOTHS, down the east wall: a bench either side of a long table, its back to the room's middle open
BOOTH_X = 750
BOOTH_LORE = "A booth. Very private, very velvet. You could stay in here for a long time. People do."
for i, y in enumerate([60, 200, 340, 480, 620, 760]):
    bid = "booth_%d" % (i + 1)
    tree(BOOTH_X, y, "ll_booth_table")
    TABLES.append((bid, BOOTH_X, y))
    LIGHTS.append([BOOTH_X, y - 4, 90, 0.9, CANDLE])
    GLOWS.append([BOOTH_X, y - 26, 22, 0.42, CANDLE])
    FENCES.append({"from": [BOOTH_X - 20, y - 8], "to": [BOOTH_X + 20, y - 8], "thickness": 18})
    prop(bid + "_n", "ll_booth_s", (BOOTH_X, y - 30), PLUM_V, "a booth bench", BOOTH_LORE if i == 2 else None, solid=False)
    prop(bid + "_s", "ll_booth_seat", (BOOTH_X, y + 28), PLUM_V, "a booth bench", solid=False)
    tree(BOOTH_X, y + 40, "ll_booth_back")
    FENCES.append({"from": [BOOTH_X - 24, y - 46], "to": [BOOTH_X + 24, y - 46], "thickness": 10})
    FENCES.append({"from": [BOOTH_X - 24, y + 40], "to": [BOOTH_X + 24, y + 40], "thickness": 8})
    bt = (BOOTH_X, y, BOOTH_LIFT, CHAIR_LIFT)
    for k, dx in (("a", -13), ("b", 13)):
        seat("%s_n%s" % (bid, k), (BOOTH_X + dx, y - 34), (0, 1), (BOOTH_X + dx - 50 if dx < 0 else BOOTH_X - 50, y - 26), pose_lift=4, table=bt)
        seat("%s_s%s" % (bid, k), (BOOTH_X + dx, y + 22), (0, -1), (BOOTH_X - 50, y + 20), table=bt)

# THE FOUNTAIN, small, in the middle of the room, ringed by velvet benches (all but straight south, where you walk up)
BENCH_LORE = [
    "A settee by the little fountain. The velvet is warm, as if someone has only just got up. Nobody has.",
    "A good settee for waiting. It knows. It has done a great deal of waiting with people.",
]


def bench(id, x, y, lore=None):
    """A bench: drawn low, blocks as a short capsule (so its ends don't stop you dead), two seats facing the fountain."""
    fx, fy = FOUNTAIN_C[0] - x, FOUNTAIN_C[1] - y
    face = (fx, fy)
    away = fy < -0.3 * math.hypot(fx, fy)        # south of the fountain, facing it: we see the settee's back
    prop(id, "ll_settee_n" if away else "ll_settee_s", (x, y), VELVETS[len(PROPS) % len(VELVETS)], "a settee", lore, solid=False)
    FENCES.append({"from": [x - 16, y - 7], "to": [x + 16, y - 7], "thickness": 14})
    for k, dx in (("a", -12), ("b", 12)):
        off_y = y - 24 if face[1] < -0.3 * math.hypot(*face) else y + 10
        seat("%s_%s" % (id, k), (x + dx, y - 6), face, (x + dx, off_y),
             pose_lift=4 if face[1] > 0.5 * math.hypot(*face) else None)


LOUNGER_LIFT = 4   # a lier's lift onto a lounger's cushion (tuned by eye)


def lounger(id, x, y, face, lore=None):
    prop(id, "ll_lounger", (x, y), PLUM_V, "a lounger", lore, solid=False)
    FENCES.append({"from": [x, y - 36], "to": [x, y - 10], "thickness": 18})
    # lying on it, head at the top end (a lounger runs up the screen: the upright lying figure, eyes shut)
    seat(id, (x, y - 20), (0, -1), (x, y + 10) if face[1] >= 0 else (x, y - 56), pose="lie", pose_lift=LOUNGER_LIFT)


RING_R = 118
for i, deg in enumerate([0, 45, 135, 180, 225, 270, 315]):
    a = math.radians(deg)
    bx = FOUNTAIN_C[0] + math.cos(a) * RING_R
    by = FOUNTAIN_C[1] + math.sin(a) * RING_R * 0.86 + 10
    bench("fountain_bench_%d" % (i + 1), round(bx), round(by), BENCH_LORE[i % 2] if i in (1, 4) else None)
prop("brass_plaque", "ll_plaque", (0, FOUNTAIN_C[1] + 128), BRASS, "a brass plaque",
     "A brass plaque, polished by a great many thumbs. It says: 'LINGERLONG. Built as the place to meet. Everyone was "
     "late, so it waited, and got cosy while it did. Come in. Sit anywhere.'", tags=["brass", "words"], solid=True, radius=6)
prop("wishing_fountain", "ll_fountain", FOUNTAIN_C, MARBLE, "the wishing fountain",
     "The little wishing fountain. The water is warm and very clear, and the bottom of the basin glitters with coins from "
     "everywhere. It remembers every wish. It has never told anyone a single one.", tags=["water", "old", "wishes"], solid=False)
LIGHTS.append([FOUNTAIN_C[0], FOUNTAIN_C[1], 170, 0.42, [0.86, 0.78, 0.92]])

# THE NOBODIES: the four busts float over their plinths down the west wall
BUSTS = [("ll_bust_a", (-786, 150)), ("ll_bust_b", (-786, 350)), ("ll_bust_c", (-786, 550)), ("ll_bust_d", (-786, 750))]
for kind, (x, y) in BUSTS:
    tree(x, y, kind)
BUST_LORE = {
    "ll_bust_a": ("The First to Arrive",
                  "THE FIRST TO ARRIVE, says the plinth. A calm face with a laurel. Early, and not the least bit smug about it. "
                  "It has been keeping an eye on the door for everyone else."),
    "ll_bust_b": ("Whoever Waved Back",
                  "WHOEVER WAVED BACK. A face under a sun hat, eyes closed, mid-smile. You waved at someone across a room once, "
                  "and they waved back, and neither of you ever found out who the other was. This is them. Or it's you."),
    "ll_bust_c": ("Someone's Friend",
                  "SOMEONE'S FRIEND. A scarf, a kind face. Not anybody's friend in particular. Everybody has one of these, and "
                  "the lounge thought they deserved a statue."),
    "ll_bust_d": ("The One Who Saved a Seat",
                  "THE ONE WHO SAVED A SEAT. A small fox-like creature, ears up, eyes closed, perfectly patient. Your companion "
                  "looks at it for a long moment, then sits down very straight beside the plinth."),
}
for kind, (x, y) in BUSTS:
    title, lore = BUST_LORE[kind]
    prop("bust_" + kind[-1], "ll_bust_lore", (x, y + 2), MARBLE, "a bust: %s" % title, lore, tags=["statue", "old"], solid=False)
    LIGHTS.append([x + 30, y, 70, 0.22, SCONCE])

# lamps and palms: floor lamps in the corners and by the bar's end, palms in pots by the doors
for x, y in [(-790, 840), (790, 845), (-236, -120), (790, -110), (-786, 40), (90, -120)]:
    tree(x, y, "ll_floor_lamp")
    LIGHTS.append([x, y, 150, 0.75, SCONCE])
    GLOWS.append([x, y - 80, 30, 0.30, SCONCE])
# (no palms indoors: they stand out on the decks either side of the pool)
for x, y, k in [(-912, -560, "ll_palm_a"), (-912, -880, "ll_palm_b"), (912, -560, "ll_palm_b"), (912, -880, "ll_palm_c")]:
    tree(x, y, k)
# the doorway's warm spill onto the porch, and the dusk through the back door
LIGHTS += [[0, 880, 120, 0.45, SCONCE], [0, -150, 70, 0.25, DUSKLIGHT]]

# THE PORCH: lamps lit either side of the doors, palms, the way home
for x in (-230, 230):
    tree(x, 960, "ll_lamp_lit")
    LIGHTS.append([x, 960, 130, 0.55, [1.0, 0.86, 0.6]])
    GLOWS.append([x, 960 - 64, 20, 0.35, [1.0, 0.86, 0.6]])
for x in (-250, 250):
    tree(x, 1090, "ll_palm_b")
prop("porch_sign", "ll_plaque", (110, 960), BRASS, "a little brass sign",
     "LINGERLONG, says the sign by the door, and under it, smaller: 'Come in. You're not late. Nobody's ever late here.'",
     solid=True, radius=6)

# THE NIGHT TERRACE, out of the back door: loungers along the pool's edge, a few little tables, palms in the corners,
# string lights strung from the wall out to posts at the water's edge, lamp posts.
DECK_PAIRS = [-820, -560, 560, 820]
for x in DECK_PAIRS:
    for side, dx in (("w", -22), ("e", 22)):
        lounger("deck_lounger_%d%s" % (DECK_PAIRS.index(x) + 1, side), x + dx, -322, (0, -1),
                "A lounger facing the water. From here the pool runs all the way to the stars and stops."
                if (x, side) == (560, "e") else None)
for i, (x, y) in enumerate([(-300, -300), (300, -300)]):
    table_set("terrace_table_%d" % (i + 1), x, y, "ab"[i], GRAPE_V, sides=("e", "w", "n"))
for x, y in [(-960, -220), (960, -220)]:
    tree(x, y, "ll_palm_c")
for x in (-220, 220):
    prop("pool_rail_%s" % ("w" if x < 0 else "e"), "ll_pool_rail", (x, -466), [0.86, 0.9, 0.96], "a chrome rail",
         "A shiny ladder rail into the pool. The steps down are shallow, and past them the pool is only waist deep. The rail is here for the look of the thing." if x < 0 else None,
         solid=False)
STRING_POSTS = [-900, -450, 0, 450, 900]
STRINGS = []
for x in STRING_POSTS:
    tree(x, -444, "ll_lamp")
for i in range(len(STRING_POSTS) - 1):
    STRINGS.append([[STRING_POSTS[i], -444, 64], [STRING_POSTS[i + 1], -444, 64]])
for x in (-700, -300, 300, 700):
    STRINGS.append([[x, -176, 92], [x + (-150 if x < 0 else 150), -444, 64]])
for a, b in STRINGS:
    for t in (0.2, 0.5, 0.8):
        LIGHTS.append([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t + 20, 80, 0.28, [1.0, 0.82, 0.55]])
TOWELS = [[0.55, 0.74, 0.80], [0.93, 0.66, 0.60], [0.95, 0.92, 0.86], [0.66, 0.78, 0.62], [0.82, 0.70, 0.88], [0.95, 0.80, 0.55]]
for i, x in enumerate([-720, -560, -120, 120, 560, 720]):   # along the south rim, over the water (it ends at +-800)
    seat("pool_edge_%d" % (i + 1), (x, -456), (0, -1))
    # a folded towel set down on the coping beside each place, so the rim reads as somewhere to sit
    prop("pool_towel_%d" % (i + 1), "ll_towel", (x + (22 if i % 2 == 0 else -22), -450), TOWELS[i], "a folded towel",
         "A towel, folded in three and left on the warm stone. It is always dry, and always just where you'd want it."
         if i == 0 else None, tags=["soft", "made"], solid=False)

# The Pool: a paper boat adrift, its candle lit
prop("beach_ball", "ll_ball", (-300, -720), [0.98, 0.62, 0.74], "a beach ball",
     "A beach ball, drifting on the dark water under the stars. Nobody remembers bringing it. It has never once drifted off "
     "the edge.", tags=["toy", "round"], solid=False)

# The midnight terrace: the table for two, a chair, a floor cushion for whoever doesn't want a chair, fern pots.
TABLE = (-56, -1890)
prop("terrace_table", "ll_table_set", TABLE, MARBLE, "a table for two",
     "A small round table laid for two under more stars than you knew there were, with a candle already lit. One place has a "
     "chair. The other has a cushion on the floor, just the right height for someone with four legs.", tags=["table", "evening"], solid=False)
FENCES.append({"from": [TABLE[0] - 10, TABLE[1] - 12], "to": [TABLE[0] + 10, TABLE[1] - 12], "thickness": 22})
# The parapet round the terrace and the decks: a fence along its capping stone, so you stand at it, not on it
# (the plaza's own fence is at the slab's very edge, outside the parapet). The decks' north ends are taller
# (their inner face shows), so their fence is a little deeper.
_PH = PARAPET / 2
_TER = FLOORS[2][1]
FENCES += [
    {"from": [-1000 + _PH, -1000], "to": [-1000 + _PH, _TER[3]], "thickness": PARAPET},
    {"from": [1000 - _PH, -1000], "to": [1000 - _PH, _TER[3]], "thickness": PARAPET},
    {"from": [-1000, -1000 + PARAPET * 0.7], "to": [POOL[0], -1000 + PARAPET * 0.7], "thickness": PARAPET * 1.4},
    {"from": [POOL[2], -1000 + PARAPET * 0.7], "to": [1000, -1000 + PARAPET * 0.7], "thickness": PARAPET * 1.4},
    {"from": [-1000, _TER[3] - _PH], "to": [ROOM[0], _TER[3] - _PH], "thickness": PARAPET},
    {"from": [ROOM[2], _TER[3] - _PH], "to": [1000, _TER[3] - _PH], "thickness": PARAPET},
]
prop("terrace_chair", "ll_chair", (TABLE[0] - 40, TABLE[1] + 2), MARBLE, "a chair", solid=False)
prop("terrace_cushion", "ll_cushion", (TABLE[0] + 40, TABLE[1] + 6), CUSHION, "a floor cushion", solid=False)
seat("terrace_chair", (TABLE[0] - 40, TABLE[1] - 2), (1, 0))
seat("terrace_cushion", (TABLE[0] + 40, TABLE[1] + 2), (-1, 0))
for x in (-150, 150):
    prop("terrace_fern_%s" % ("w" if x < 0 else "e"), "ll_fern_pot", (x, -1940), MARBLE, "a fern in a pot", solid=True, radius=8)
for x, y in [(-176, -1980), (176, -1980), (-176, -1776), (176, -1776)]:
    tree(x, y, "ll_lamp_lit")
# ── LIVING THERE (docs/worlds/lingerlong.md) ────────────────────────────────────────────────────────────
# The place to meet, lived in: the place that waited for everyone who ran late. Mostly Lingerlong's own, in the
# `lingerlong` block its director reads (mechanics/worlds/lingerlong.gd); the one kit piece is the daily finds:
#   * the fountain rises for company (the jets stand taller the more people sit round it together);
#   * waving across the plaza (the gestures; "somebody waved back");
#   * the saved seat (a daily find your companion finds with you): every day the plaza saves somebody a seat;
#   * somebody's birthday (an occasional daily find + decorations): never announced, about one day in eight;
#   * letting the afternoon go (your own evening, at the pool's edge).

ITEMS = [   # the world's own small things (ids 1200-1219)
    {"id": 1202, "key": "ll_cake_slice", "name": "Slice of Birthday Cake", "category": "food", "color": [1.0, 0.76, 0.84],
     "sell": 1},
] + [{"id": d["id"], "key": d["key"], "name": d["name"], "category": "drink", "color": d["color"]} for d in DRINKS]

# THE SAVED SEAT: every day the lounge saves somebody a table: a little RESERVED card on it. It shows
# when you come by with your companion (it hops up and noses it).
SAVED_SPOTS = []
for _tid, _x, _y in TABLES:
    if not _tid.startswith("terrace_"):
        SAVED_SPOTS.append([_x, _y + 2])
SAVED_SPOTS.sort(key=lambda q: (q[1], q[0]))

# SOMEBODY'S BIRTHDAY: about one UTC day in eight, never announced. A cake on a little table by the fountain, balloons
# tied at the fountain benches, bunting strung across the room. Nobody knows whose birthday it is.
CAKE_TABLE = (110, 690)
CAKE_SPOT = [CAKE_TABLE[0] + 4, CAKE_TABLE[1] + 2]
BIRTHDAY_RULE = {"occasional": {"every": 8, "salt": 120}}
BALLOON_TINTS = [[1.0, 0.62, 0.74], [0.62, 0.86, 1.0], [1.0, 0.86, 0.48], [0.66, 0.92, 0.78], [0.80, 0.70, 1.0]]
BALLOONS = []
for i, p in enumerate(sorted((q for q in PROPS if q["id"].startswith("fountain_bench_")), key=lambda q: q["id"])):
    bx, by = p["position"]
    BALLOONS.append([bx + (30 if bx >= 0 else -30), by - 2, i % len(BALLOON_TINTS)])
for k, dx in enumerate((-12, 10, 18)):
    BALLOONS.append([CAKE_TABLE[0] + dx, CAKE_TABLE[1] - 10 + k * 2, (k + 2) % len(BALLOON_TINTS)])
BUNTING = [[[-800, y], [800, y]] for y in (40, 280, 520, 740)]

HANGOUT = {
    # the gestures, offered while you sit anywhere: a wave across the plaza is how you say "I'm here, over here"
    "gestures": ["wave", "yawn"],
    "daily_finds": [
        {"key": "ll_saved_seat", "spots": SAVED_SPOTS, "rule": {"mode": "shuffle", "per_day": 1, "salt": 31},
         "reach": 56, "coins": 3, "per": "day", "show": "together", "show_within": 120, "companion_within": 150, "notice": 170,
         "label": "a little reserved card", "verb": "Take", "icon": "ll_reserved",
         "lore": "A little folded card on the table. RESERVED, it says, in very neat handwriting, and under it, smaller: "
                 "'for whoever gets here next. Take all the time you like.'",
         "look": {"sprite": S + "ll_reserved.png", "foot": [8, 25]},
         "lines": {"found": "Your companion hops up and noses at something on a table: a little card. Somebody saved you a seat.",
                   "given": "You take the card. Tucked inside: %d coins, and 'Saved you a seat.'",
                   "already": "You've had today's saved seat. The lounge will save another tomorrow.",
                   "away": "Walk up to the table to take the card."}},
        {"key": "ll_birthday_cake", "spots": [CAKE_SPOT], "rule": BIRTHDAY_RULE,
         "reach": 60, "coins": 4, "item": "ll_cake_slice", "count": 1, "per": "day", "show": "always", "notice": 0,
         "label": "a slice of birthday cake", "item_name": "a slice of cake", "verb": "Take", "icon": "ll_cake_slice",
         "lore": "A cake with pink icing and one candle, and a card: 'HAPPY BIRTHDAY, WHOEVER YOU ARE.' A slice has been cut "
                 "and set on a plate, as if somebody knew you'd come.",
         "look": {"sprite": S + "ll_cake_slice.png", "foot": [9, 30]},
         "lines": {"given": "You take the slice. Under the plate, %d coins{item}, and a note: 'Many happy returns.'",
                   "already": "You've had your slice. The lounge saved one for everybody.",
                   "not_today": "The party's over. The lounge says thank you for coming.",
                   "away": "Walk up to the table to take the slice."}},
    ],
}

LIFE = {
    # the fountain rises for company: who is drawn seated on the bench ring (us, and friends by their seats), each
    # adding `per_sitter` of "company", eased up over `rise` s and back down over `fall` s; the jets stand
    # `swell` x company taller (FountainView.swell). Nothing is sent.
    "fountain": {"seat_prefix": "fountain_bench_", "per_sitter": 0.25, "rise": 5.0, "fall": 50.0, "swell": 1.3,
                 "lines": {"sit": "You sit by the little fountain. When people sit round it together, the jets stand taller.",
                           "company": "Somebody's sitting with you. The fountain stands up a little taller for it."}},
    # waving: anyone's wave within `window` s of yours (either way round) is waving back
    "wave": {"window": 8.0, "gap": 20.0,
             "lines": {"back": "Somebody waved back.", "you_back": "You wave back. Whoever it was, they saw."}},
    # somebody's birthday: the find's rule decides the day (so the server agrees); these are the decorations
    "birthday": {"find": "ll_birthday_cake", "table": list(CAKE_TABLE), "balloons": BALLOONS, "tints": BALLOON_TINTS,
                 "bunting": BUNTING, "bunting_height": 64, "sag": 16, "flag_spacing": 14,
                 "flags": [[1.0, 0.62, 0.74], [0.62, 0.86, 1.0], [1.0, 0.88, 0.50], [0.66, 0.92, 0.78], [0.82, 0.72, 1.0]],
                 "near": [0, 360], "near_radius": 760,
                 "lines": {"first": "Bunting, balloons, a cake with one candle. It must be somebody's birthday. Nobody knows whose. "
                                    "The lounge celebrates anyway, in case it's yours.",
                           "companion": "Your companion is beside itself. It has decided the party is for it."}},
    # the bar: the bartender's drinks, today's special, the words (Server.Worlds.Lingerlong)
    "bar": BAR,
    # the lounge's light: soft halos over every candle and lamp, and the string lights over the terrace (the director)
    "glows": GLOWS,
    "strings": {"lines": STRINGS, "sag": 18, "spacing": 22, "colors": [[1.0, 0.84, 0.56], [1.0, 0.72, 0.5], [1.0, 0.9, 0.7]]},
    # letting the night deepen: sit at the pool's edge a while and, on your screen only, the stars come out
    "sunset": {"seats": ["pool_edge_%d" % i for i in range(1, 7)], "sit_seconds": 5.0, "fade_in": 9.0, "linger": 25.0,
               "fade_out": 14.0, "look": [0, -130], "zoom": 0.72, "ease": 1.4,
               "lines": {"evening": "You sit with your feet in the water. Just for you, the night deepens and the stars come out.",
                         "again": "The night deepens again, just for you.",
                         "companion": "Your companion leans against you and watches the stars come out over the edge of everything.",
                         "back": "The dusk comes back. It waited for you."}},
}

PROPS.sort(key=lambda p: (p["position"][1], p["position"][0]))   # WorldArt draws props in order: far ones first

# ── the secret: the place card on the table for two ────────────────────────────────────────────────
SECRET_COMMENT = ("This world's one SECRET (docs/home-world-and-secrets-design.md, 'Lingerlong'). reveal.type 'doorway': the "
                  "painting by the back door (the 'doorway' block) shows the terrace at midnight, and once your companion has "
                  "hopped into it, walking up into it after it sets you on the midnight terrace, where the place card waits on the "
                  "table for two. The painting, the midnight and the crossing all happen on the player's own screen, so the "
                  "server only checks 'this world, standing at it'.")
SECRET = {
    "id": "lingerlong_place_card",
    "position": [-48, -1888],
    "radius": 120.0,
    "prop": {"type": "ll_place_card", "color": [1.0, 0.97, 0.9], "label": "a place card", "tags": ["small", "made", "kind", "evening"]},
    "lore": "A little folded card on the table, propped against the candle. In neat handwriting it says: 'Saved for you. "
            "Sorry we're late.' There is a second name under yours, smaller, and your companion seems to know it is theirs.",
    "reveal": {
        "type": "doorway",
        "arch": "midnight_painting",
        "reveal_line": "The table is laid, the candle is lit, and there is a card with your name on it.",
    },
    "found_line": "You tuck the place card away. The plaza saved you an evening, and now you have the proof.",
    "home_line": "Something has changed at home.",
    "qualities": ["warm", "quiet", "crafted"],   # three of the home's eight core qualities
    "keepsake": {
        "id": "lingerlong_place_card_kept", "type": "kept_place_card", "color": [1.0, 0.97, 0.9], "label": "a place card on a little stand",
        "line": "The place card from the terrace, on a little brass stand. Your companion likes to sit beside it, as if it is still being saved a seat.",
        "temperament": {"curiosity": 0.4, "energy": 0.3, "clinginess": 0.8},
    },
}

# ── the look ────────────────────────────────────────────────────────────────────────────────────────
F = {stem: foot(stem) for stem in SIZES}


def palm_kind(v):
    return {"render": "sprite", "sway": 0.25, "foot": F["ll_palm_%s_trunk" % v],
            "trunk": S + "ll_palm_%s_trunk@2x.png" % v, "canopy": S + "ll_palm_%s_canopy@2x.png" % v}


def bust_kind(v):
    # a bust floats over its plinth: the plinth is the "trunk" (standing, reflected), the bust the "canopy", lifted
    # `height` over the plinth's top and bobbing `bob` px every `period` seconds (TreeView's float)
    return {"render": "sprite", "sway": 0.0, "foot": F["ll_plinth"], "trunk": S + "ll_plinth@2x.png", "canopy": S + "ll_bust_%s@2x.png" % v,
            "float": {"rest": height("ll_plinth") - F["ll_plinth"], "height": 14, "bob": 3, "period": 5.0, "shadow": 13}}


def still(stem, see_through=False):
    k = {"render": "sprite", "sway": 0.0, "foot": F[stem], "sprite": S + stem + "@2x.png"}
    if see_through:
        k["see_through"] = True
    return k


ENTITIES = {
    "ground": {
        "render": "plaza",
        "marble": S + "ll_marble.png", "caustics": S + "ll_caustics.png", "clouds": S + "ll_clouds.png", "wood": S + "ll_wood.png",
        "tile_a": hexc("#4a4560"), "vein": hexc("#3a3550"), "grout": hexc("#2a2638"),
        "rim_lit": hexc("#8a7a96"), "rim_shade": hexc("#2c2440"), "thickness": 14.0,
        # dusk going to night: the first stars out over the edge, a rose glow low on the horizon
        "sky": [hexc("#0f1030"), hexc("#1d1a48"), hexc("#3d2c66"), hexc("#8a4f78"), hexc("#d98a74")],
        # the midnight the painting opens on (and the pool's edge lets come): deep, and full of stars
        "evening_sky": [hexc("#04050f"), hexc("#070a1f"), hexc("#0d1233"), hexc("#1d1c4a"), hexc("#35295c")],
        "stars": 0.55,
        "sun": hexc("#eef0ff"), "sun_evening": hexc("#f4f2ff"), "sun_at": [320, -1300], "sun_radius": 22.0, "sun_strength": 0.85,
        "water_deep": hexc("#152447"), "water_shallow": hexc("#24365e"), "cloud": hexc("#4a3a6a"),
        "horizon_fade": 220.0, "ripple_spacing": 22.0,
    },
    "understory": {"density": 0},
    "ambient_life": {"butterflies": {"count": 0}, "fireflies": {"count": 0}, "leaves": {"rate": 0},
                     "clouds": {"count": 0, "alpha": 0.0, "speed": 0}},
    "tree": palm_kind("a"),
    "ll_palm_a": palm_kind("a"), "ll_palm_b": palm_kind("b"), "ll_palm_c": palm_kind("c"),
    "ll_lamp": still("ll_lamp"),
    "ll_lamp_lit": {"render": "sprite", "sway": 0.0, "foot": F["ll_lamp_lit"], "sprite": S + "ll_lamp_lit@2x.png",
                    "glow": [1.0, 0.886, 0.627, 0.9], "glow_radius": 22.0, "glow_y": -56.0},
    "ll_bust_a": bust_kind("a"), "ll_bust_b": bust_kind("b"), "ll_bust_c": bust_kind("c"), "ll_bust_d": bust_kind("d"),
    # the doorway's two paintings (ArchView) and the fountain (FountainView): their art and foot lines
    # the painting by the back door (an ArchView too): its frame is a wall piece, its doorway the canvas
    "painting": {"frame": S + "ll_wall_painting@2x.png", "foot": foot("ll_wall_painting"),
                 "door": [DETAILS["ll_wall_painting"]["canvas"][k] for k in ("x", "y", "w", "h")],
                 "pictures": {"midnight": S + "ll_painting_midnight@2x.png"}},
    # the way back, on the midnight terrace: a painting of the lounge on an easel (the same canvas, so the same door)
    "easel": {"frame": S + "ll_easel@2x.png", "foot": foot("ll_easel"),
              "door": [DETAILS["ll_wall_painting"]["canvas"][k] for k in ("x", "y", "w", "h")],
              "pictures": {"lounge": S + "ll_painting_lounge@2x.png"}},
    "fountain": {"base": S + "ll_fountain_base@2x.png", "top": S + "ll_fountain_top@2x.png",
                 "foot": F["ll_fountain_base"], "top_foot": F["ll_fountain_top"], "scale": FOUNTAIN_SCALE,
                 "water": [0.78, 0.94, 0.98], "jet_height": 46.0, "spout_y": -112.0},
    "props": {
        "extra_types": ["ll_bench", "ll_lounger", "ll_planter", "ll_fern_pot", "ll_plaque", "ll_urn", "ll_pool_rail", "ll_ball",
                        "ll_table_set", "ll_chair", "ll_cushion", "ll_place_card", "ll_towel"] + LOUNGE_PROPS,
        # drawn by something else: the fountain by FountainView, a bust or a table by its tree (these are only its words)
        "unseen": ["ll_fountain", "ll_bust_lore", "ll_table_lore"],
        "foot": {t: F[t] for t in ["ll_bench", "ll_lounger", "ll_planter", "ll_fern_pot", "ll_plaque", "ll_urn", "ll_pool_rail",
                                   "ll_ball", "ll_table_set", "ll_chair", "ll_cushion", "ll_place_card", "ll_towel"] + LOUNGE_PROPS},
        "float": {"ll_ball": {"height": 0, "bob": 1.5, "period": 3.6},
                  "ll_place_card": {"height": 21, "bob": 0, "period": 1.0}},
    },
    "prop_lights": {"ll_table_set": {"radius": 30, "y": -24, "alpha": 0.30}},
}
for _stem in LOUNGE_TALL:
    ENTITIES[_stem] = still(_stem, see_through=_stem.startswith("ll_wall_") and _stem not in ("ll_wall_side", "ll_wall_side_end",
                                                                                                "ll_wall_low", "ll_wall_post"))
ART = {
    "palette": {
        "ground_top": hexc("#4a3a40"), "ground_bottom": hexc("#3a2a34"),
        "foliage_dark": hexc("#2f7a6c"), "foliage_mid": [0.30, 0.58, 0.50], "foliage_light": hexc("#5fa88e"),
        "bark": hexc("#8a5f50"), "water": hexc("#24365e"), "rim": [1.0, 0.9, 0.8],
        "shadow": hexc("#1a1018"), "grass": hexc("#3a4a44"), "water_rim": [0.8, 0.8, 0.95, 0.6],
    },
    "light": {"shadow_alpha": 0.24, "rim_strength": 0.2},
    "entities": ENTITIES,
    # one long dusk, held, and dim: the candles and lamps are the light in here
    "daycycle": {"enabled": True, "hold": 0.0, "stops": [
        {"t": 0.0, "tint": [0.84, 0.76, 0.80], "vignette": [0.18, 0.08, 0.16], "vstrength": 0.42},
        {"t": 1.0, "tint": [0.84, 0.76, 0.80], "vignette": [0.18, 0.08, 0.16], "vstrength": 0.42},
    ]},
    # Visitors keep their own pixel look, warmed by candlelight: a little amber cast, the dark outline softened to plum.
    "actor_look": {
        "shadow_mult": [0.78, 0.66, 0.78], "shadow_boost": 1.05,
        "light_mult": [1.04, 0.95, 0.86], "light_boost": 1.0,
        "cast": [1.0, 0.70, 0.50], "cast_amount": 0.12,
        "saturation": 0.94,
        "line_glow": [0.40, 0.24, 0.34], "line_amount": 0.45, "line_cut": 0.16, "pulse_speed": 0.0,
        # a little candlelight round each visitor (warm, like the lounge's candles; no motes here)
        "aura": [1.0, 0.76, 0.46], "aura_radius": 22,
    },
}

ATMOSPHERE = {
    "day_tint": [0.84, 0.76, 0.80],
    "vignette": {"strength": 0.42, "color": [0.18, 0.08, 0.16]},
    "wind": {"strength": 0.4, "speed": 0.3},
    "pollen": {"amount": 10, "color": [1.0, 0.82, 0.6]},
    "region_tint_alpha": 0.0,
    "grass": {"max": 0},
}

CROWD = {"cell": 480, "full": 40, "lite": 80}

HEADER = ("LINGERLONG - a candlelit lounge on a slab of marble floating in the dusk, with a night terrace and a pool behind it: "
          "the hangout world. 'plaza' is its ground (PlazaGround, one shader: wood planks, rugs and marble, a baked light map, "
          "the sky; PlazaRealm fences it: you can stand only on a floor or in the pool). The walls are the 'fences'. 'fountain', "
          "'seats', 'doorway' and 'crowd' are read by the fountain view, sitting, the painting and the crowd rules. Generated by "
          "tools/gen_lingerlong_world.py (art: gates-of-elyra/tools/gen_lingerlong.py) - edit that and re-run, don't hand-tune positions.")


def bake_light_map(path, rect, cell=8):
    """The floor's light, baked once: a dim ambient per floor, darker near the lounge's walls, plus a warm pool round
    every candle, lamp and sconce (LIGHTS). Stored at half strength (the shader doubles it). Pillow + numpy."""
    import numpy as np
    from PIL import Image
    x0, y0, x1, y1 = rect
    W, H = (x1 - x0) // cell, (y1 - y0) // cell
    ys, xs = np.mgrid[0:H, 0:W].astype(float)
    X = x0 + (xs + 0.5) * cell
    Y = y0 + (ys + 0.5) * cell
    amb = np.full((H, W, 3), 1.0)

    def inside(r):
        return (X >= r[0]) & (X <= r[2]) & (Y >= r[1]) & (Y <= r[3])
    amb[inside(FLOORS[1][1])] = [0.62, 0.56, 0.66]                    # the porch, in the dusk
    amb[inside(FLOORS[2][1])] = [0.60, 0.55, 0.62]                    # the night terrace
    amb[inside(FLOORS[4][1]) | inside(FLOORS[5][1])] = [0.60, 0.55, 0.62]  # and the decks by the pool
    amb[inside(POOL)] = [0.78, 0.78, 0.92]
    room = inside(ROOM)
    # the lounge: dim, and dimmer still toward its walls
    d = np.minimum(np.minimum(X - IN[0], IN[2] - X), np.minimum(Y - IN[1], IN[3] - Y))
    near = np.clip(d / 70.0, 0, 1)
    k = 0.40 + 0.10 * near
    amb[room] = np.stack([k * 1.0, k * 0.9, k * 0.92], -1)[room]
    light = amb.copy()
    for lx, ly, r, s, c in LIGHTS:
        dd = np.hypot(X - lx, (Y - ly) * 1.15) / r
        f = np.clip(1 - dd, 0, 1) ** 1.8 * s
        light += f[..., None] * np.array(c)[None, None, :]
    out = np.clip(light / 2.0, 0, 1)
    img = Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGB")
    img.save(path)
def line(obj):
    return "\t\t" + json.dumps(obj, separators=(", ", ": "), ensure_ascii=False)


def block(items):
    return ",\n".join(line(x) for x in items)


def pretty(obj):
    return json.dumps(obj, indent="\t", ensure_ascii=False).replace("\n", "\n\t")


region_objs = [{"id": r[0], "min": list(r[1]), "max": list(r[2]), "tint": r[3]} for r in REGIONS]
out = ["{"]
out.append('\t"_comment": %s,' % json.dumps(HEADER))
out.append('\t"world_id": "lingerlong",')
out.append('\t"intro": %s,' % json.dumps("A marble plaza in the sky, where it is always the same late afternoon. Everyone's a little late here. The plaza doesn't mind."))
out.append('\t"chopping": false,')
out.append('\t"shaking": false,')
out.append('\t"tapping": false,')
out.append('\t"fishing": false,')
out.append('\t"regions": [\n%s\n\t],' % block(region_objs))
out.append('\t"bounds": { "min": %s, "max": %s },' % (json.dumps(list(BOUNDS_MIN)), json.dumps(list(BOUNDS_MAX))))
out.append('\t"music": { "track": "res://assets/music/lingerlong.ogg", "volume_db": -22 },')  # tools/music/scores/lingerlong.score
out.append('\t"border": { "ring": false },')
out.append('\t"collision": %s,' % json.dumps({
    "tree_radius": 12, "great_tree_radius": 20, "pond_blocks": False, "body_radius": 6, "margin": 2,
    "kind_radius": {"ll_lamp": 4, "ll_lamp_lit": 4, "ll_column": 9, "ll_column_broken": 9, "ll_umbrella": 3,
                    "ll_bust_a": 13, "ll_bust_b": 13, "ll_bust_c": 13, "ll_bust_d": 13, "ll_floor_lamp": 5,
                    # the walls, the bar and the booths block with their fences, not a circle each
                    **{k: 0 for k in ("ll_wall_side", "ll_wall_side_end", "ll_wall_low", "ll_wall_post", "ll_wall_bottles",
                                      "ll_wall_sconce", "ll_wall_window", "ll_wall_panel", "ll_wall_picture", "ll_wall_door",
                                      "ll_bar_a", "ll_bar_b", "ll_bar_c", "ll_bar_end", "ll_bar_return",
                                      "ll_booth_table", "ll_booth_back")}}}, separators=(", ", ": ")))
out.append('\t"ground_color": %s,' % json.dumps(hexc("#fff0c9")))
out.append('\t"art": %s,' % pretty(ART))
out.append('\t"atmosphere": %s,' % json.dumps(ATMOSPHERE, separators=(", ", ": ")))
out.append('\t"player_spawn": %s,' % json.dumps(PLAYER_SPAWN))
out.append('\t"companion_spawn": %s,' % json.dumps(COMPANION_SPAWN))
out.append('\t"plaza": %s,' % pretty(PLAZA))
out.append('\t"fountain": %s,' % json.dumps(FOUNTAIN))
out.append('\t"doorway": %s,' % json.dumps(DOORWAY))
out.append('\t"crowd": %s,' % json.dumps(CROWD))
out.append('\t"seats": [\n%s\n\t],' % block(SEATS))
out.append('\t"items": [\n%s\n\t],' % block(ITEMS))
out.append('\t"hangout": %s,' % pretty(HANGOUT))
out.append('\t"lingerlong": %s,' % pretty(LIFE))
out.append('\t"ponds": [],')
out.append('\t"paths": [],')
out.append('\t"fences": [\n%s\n\t],' % block(FENCES))
out.append('\t"buildings": [\n%s\n\t],' % block(BUILDINGS))
out.append('\t"landmarks": [\n%s\n\t],' % block(LANDMARKS))
out.append('\t"trees": [\n%s\n\t],' % block(TREES))
out.append('\t"props": [\n%s\n\t],' % block(PROPS))
out.append('\t"_secret_comment": %s,' % json.dumps(SECRET_COMMENT))
out.append('\t"secret": %s,' % pretty(SECRET))
out.append('\t"portals": [\n%s\n\t]' % block(PORTALS))
out.append("}")
text = "\n".join(out) + "\n"

# ── validate ─────────────────────────────────────────────────────────────────────────────────────────
d = json.loads(text)
GROUND = [r for _, r, _, _, _ in FLOORS] + [POOL]


def on_ground(x, y, rects=GROUND):
    return any(x0 <= x <= x1 and y0 <= y <= y1 for x0, y0, x1, y1 in rects)


def on_floor(x, y):
    return on_ground(x, y, [r for _, r, _, _, _ in FLOORS])


ids = [p["id"] for p in d["props"]]
assert len(ids) == len(set(ids)), "duplicate ids"
assert len({s["id"] for s in d["seats"]}) == len(d["seats"]), "duplicate seat ids"
for p in d["props"]:
    assert bool(p.get("interactive")) == bool(p.get("lore")), "interactive iff lore: %s" % p["id"]
    x, y = p["position"]
    assert on_ground(x, y), "every prop stands on the plaza: %s" % p["id"]
for t in d["trees"] + [lm["position"] for lm in d["landmarks"]]:
    assert on_floor(t[0], t[1]), "every tree stands on a floor: %s" % t
for s in d["seats"]:
    assert on_ground(*s["at"]), "every seat is on the plaza: %s" % s["id"]
    assert on_ground(*s["off"]), "and you get up onto the plaza: %s" % s["id"]
for b in d["buildings"]:
    x, y, w, h = b["rect"]
    assert on_ground(x + w / 2, y + h), "every arch stands on the plaza: %s" % b["id"]
assert on_floor(*PLAYER_SPAWN) and on_floor(*COMPANION_SPAWN), "you arrive on the floor"
assert on_floor(*DOORWAY["through"]) and on_ground(*DOORWAY["back_to"], [ROOM]), \
    "the doorway sets you down on the terrace, and back in the lounge"
assert NORTH[DOORWAY["at"][0]] == "painting" and DOORWAY["at"][1] == IN[1], "the painting hangs in the north wall"
assert abs(DOORWAY["at"][0]) - 40 >= 36 and DOORWAY["at"][0] - 40 > -270, "the painting hangs between the bar and the back door"
_px, _py = DOORWAY["at"]
for t in d["trees"] + [p["position"] for p in d["props"]]:
    if abs(t[0] - _px) < 60 and _py < t[1] < _py + 70:
        raise AssertionError("something stands in front of the painting: %s" % (t,))
assert on_floor(*SECRET["position"]) and abs(SECRET["position"][1] - TERRACE[1]) < 200, "the place card is on the terrace"
_arch_at = {b["id"]: (b["rect"][0] + b["rect"][2] / 2, b["rect"][1] + b["rect"][3]) for b in d["buildings"]}
assert tuple(DOORWAY["at"]) == _arch_at[DOORWAY["arch"]] and tuple(DOORWAY["back_at"]) == _arch_at[DOORWAY["back_arch"]], \
    "the doorway's arches stand where it says"
bx, by = DOORWAY["back_at"]
for p in d["props"]:
    if p["id"] in ("terrace_table", "terrace_chair", "terrace_cushion"):
        x, y = p["position"]
        w = SIZES[p["type"]][0] / 2
        assert x + w < bx - EASEL_HALF - 4 or y > by, "the easel stands clear of %s" % p["id"]
sx, sy = SECRET["position"]
assert sx + 6 < bx - EASEL_HALF - 4, "the easel stands clear of the place card"
tx, ty = DOORWAY["through"]
assert on_floor(tx, ty) and on_floor(tx + DOORWAY["beside"][0], ty + DOORWAY["beside"][1]), "you both land on the terrace"
assert abs(tx - bx) > DOORWAY["door_half_width"] + 10 or ty > by + 20, "you don't land in the way back"
assert on_ground(DOORWAY["back_to"][0] + DOORWAY["beside"][0], DOORWAY["back_to"][1] + DOORWAY["beside"][1], [ROOM]), "you both land in the lounge"
assert by + 30 <= TERRACE[3], "there's room to walk into the easel's painting from the front"
# the ways through stay open: the front doors to the fountain, the fountain to the back door
OPEN = [(-60, 560, 60, 860), (-40, -150, 40, 250)]
for t in d["trees"] + [p["position"] for p in d["props"]]:
    assert not on_ground(t[0], t[1], OPEN), "something stands in the way through: %s" % (t,)
# nothing in the lounge stands inside a wall, or on top of something else
for t in d["trees"]:
    if t[2].startswith(("ll_wall_", "ll_bar_")):
        continue
    if on_ground(t[0], t[1], [ROOM]):
        assert on_ground(t[0], t[1], [IN]), "inside the walls: %s" % (t,)
_solid = [(t[0], t[1]) for t in d["trees"] if t[2].startswith(("ll_round_table", "ll_booth_table", "ll_floor_lamp", "ll_palm", "ll_bust"))]
for i, a in enumerate(_solid):
    for b in _solid[i + 1:]:
        assert math.hypot(a[0] - b[0], a[1] - b[1]) > 60, "too close: %s %s" % (a, b)
for s in d["seats"]:
    for a in _solid:
        if not s["id"].startswith(("booth_", "west_table", "east_table", "window_table", "terrace_table")):
            assert math.hypot(s["at"][0] - a[0], s["at"][1] - a[1]) > 24, "a seat inside something: %s" % s["id"]
# living there
assert all(1200 <= it["id"] <= 1219 and it["key"].startswith("ll_") for it in d["items"]), "the world's own item block"
_seat_ids = {st["id"] for st in d["seats"]}
assert all(sid in _seat_ids for sid in LIFE["sunset"]["seats"]), "the sunset's seats exist"
assert sum(1 for sid in _seat_ids if sid.startswith(LIFE["fountain"]["seat_prefix"])) >= 10, "the fountain's bench ring"
assert all(on_ground(*q) for q in SAVED_SPOTS) and len(SAVED_SPOTS) >= 12, "the saved seats are tables on the plaza"
assert on_floor(*CAKE_TABLE) and on_floor(*CAKE_SPOT), "the cake stands on the floor"
for a in _solid:
    assert math.hypot(CAKE_TABLE[0] - a[0], CAKE_TABLE[1] - a[1]) > 60, "the cake table is clear of %s" % (a,)
assert all(on_floor(b[0], b[1]) for b in BALLOONS), "every balloon is tied on the floor"
print("props:", len(d["props"]), "| trees:", len(d["trees"]), "| seats:", len(d["seats"]), "| fences:", len(d["fences"]),
      "| lights:", len(LIGHTS), "| glows:", len(GLOWS))
print("living there: %d saved seats, %d balloons" % (len(SAVED_SPOTS), len(BALLOONS)))
if GUESSED:
    print("NOTE: no %s yet, foot lines guessed for %d sprites; re-run once the art lands" % (DETAILS_PATH, len(set(GUESSED))))
for path in ["server/priv/world_seeds/lingerlong.json", "gates-of-elyra/tests/world_fixtures/lingerlong.json"]:
    open(path, "w").write(text)
bake_light_map("gates-of-elyra/assets/sprites/ll_lightmap.png", PLAZA["light"]["rect"])
print("wrote both files and the light map")
