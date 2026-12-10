#!/usr/bin/env python3
"""Generate GLYPHFALL, the world made of text characters, as a world spec (issue #159).

One of the "completely different skin" worlds. The story: somebody once described a valley so carefully that
the description became the place. So the valley IS its description: the grass is quote marks, the water is
tildes, the trees are clubs and spades, and the paths are the writer's own sentences, which you can read as
you walk along them. A modest (3200 x 2400) walk-and-wonder world, no goal and no puzzle.

How it looks: the page is drawn from this spec's own data, not from a picture (GlyphMap works out each
character cell once; GlyphPage draws it; assets/glyph_page.gdshader). The ground comes from `ponds` and `paths`;
every tree, prop and the portal is a "stamp", a small picture made of characters, authored below in STAMPS
and carried in `atmosphere.glyphs`, with the sentences the paths are written in. Visitors are written as fine
print by their own shader (the art block's actor_look.glyph). The spec is still an ordinary meadow world
underneath, which is what shows if the page is turned off.

Its one SECRET (docs/home-world-and-secrets-design.md, "Glyphfall"): one character in the world is the wrong
glyph. Out in the Unwritten, where the description trails off, an ampersand stands among the quote marks of
the grass, the same colour as everything round it. You could walk past it all day. Your companion notices: it
stops and looks (reveal type "misprint"; the pure GlyphNotice, driven by MisprintDirector). Walk to where it is
looking and the ampersand catches the light; examining it claims the secret as usual, and the page is
corrected. Every number lives in this file's data, not in code.

Hand-authored: regions, ponds, paths, the paragraphs of trees, every lore line, the sentences, the secret.
Procedural (seeded, so re-running reproduces it): the loose scatter of trees and props.

Art: the shared meadow art, re-coloured through the `art` block; the glyph atlas comes from
gates-of-elyra/tools/gen_glyphfall.py. Writes the server seed and the client test fixture. Run from the repo root:
  python3 tools/gen_glyphfall_world.py
"""
import json
import math
import random

random.seed(0x61F4)

BOUNDS_MIN = (-1600, -1200)
BOUNDS_MAX = (1600, 1200)
PLAYER_SPAWN = [0, 930]
COMPANION_SPAWN = [-30, 955]
PORTALS = [
    {"id": "glyphfall_way_home", "type": "portal", "position": [-160, 930], "color": [0.80, 0.86, 0.70], "label": "the way back to the Vale",
     "target_world": "11111111-1111-1111-1111-111111111111", "target_portal": "vale_gateway"},
]

# ── regions: (id, min, max, tint): a clean partition of the bounds ───────────────────────────────────
REGIONS = [
    ("the_margin",     (-500, 640),    (500, 1200),  (0.90, 0.92, 0.78)),
    ("footnotes",      (500, 640),     (1600, 1200), (0.80, 0.90, 0.92)),
    ("the_inkwell",    (-1600, 200),   (-500, 1200), (0.74, 0.84, 0.96)),
    ("first_lines",    (-500, -150),   (1600, 640),  (0.94, 0.90, 0.74)),
    ("paragraph_wood", (-1600, -1200), (-500, 200),  (0.72, 0.90, 0.76)),
    ("the_heading",    (-500, -1200),  (500, -150),  (0.96, 0.82, 0.90)),
    ("the_unwritten",  (500, -1200),   (1600, -150), (0.88, 0.90, 0.80)),
]

# ── water: the Inkwell (two overlapping ponds), and three small footnotes ────────────────────────────
WATER = [0.24, 0.42, 0.62]
PONDS = [
    {"center": [-1060, 700], "radius": 210, "color": WATER},
    {"center": [-900, 800], "radius": 140, "color": WATER},
    {"center": [900, 900], "radius": 64, "color": WATER},
    {"center": [1190, 830], "radius": 52, "color": WATER},
    {"center": [1330, 1020], "radius": 58, "color": WATER},
]

# ── paths: the writer's sentences. The Long Sentence runs straight across the middle (so it reads); one
# path leaves it for the Unwritten and simply stops, part-way through a thought. ──────────────────────
PATH_COLOR = [0.72, 0.60, 0.40]
LONG_Y = 126   # the middle of a row of the page (rows are 12 px), so the sentence sits on its line


def run(points):
    return [(a, b) for a, b in zip(points[:-1], points[1:])]


LINES = [
    [(x, LONG_Y) for x in range(-1350, 1351, 270)],                    # the Long Sentence...
    [(x, LONG_Y + 12) for x in range(-1350, 1351, 270)],               # ...which runs to a second line
    [(0, 900), (0, 640), (0, 380), (0, LONG_Y)],                       # up from the margin
    [(0, LONG_Y), (0, -160), (0, -430), (0, -700)],                    # on to the Heading
    [(-810, LONG_Y), (-880, 300), (-960, 430)],                        # down to the Inkwell
    [(810, LONG_Y), (860, 400), (880, 640), (900, 790)],               # down to the footnotes
    [(540, LONG_Y), (640, -80), (760, -260), (860, -400)],             # into the Unwritten... and it stops
]
PATH_END = (860, -400)
PATH_SEGS = [seg for ln in LINES for seg in run(ln)]

LANDMARKS = [
    {"type": "great_tree", "position": [-220, -820]},
    {"type": "great_tree", "position": [230, -860]},
    {"type": "great_tree", "position": [-1320, 330]},
]

# ── THE WRONG GLYPH ──────────────────────────────────────────────────────────────────────────────────
# An ampersand in the grass of the Unwritten, a way past where the path gives out. It sits in the middle of
# its character cell (cells are 8 x 12 world px, pinned to the world).
CELL = (8, 12)


def cell_centre(x, y):
    return (math.floor(x / CELL[0]) * CELL[0] + CELL[0] / 2.0, math.floor(y / CELL[1]) * CELL[1] + CELL[1] / 2.0)


GLYPH = cell_centre(1068, -640)


def _seg_dist(p, a, b):
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - ay) * dy) / max(1e-9, dx * dx + dy * dy)))
    return math.hypot(p[0] - (ax + dx * t), p[1] - (ay + dy * t))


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
PINK = (0.96, 0.52, 0.72)
GOLD = (0.98, 0.84, 0.36)
VIOLET = (0.74, 0.60, 0.96)

# ── hand-placed props: things the writer took the trouble to describe ────────────────────────────────
SPECIAL = [
    prop("margin_sign", "signpost", (70, 880), WHITE, "a signpost",
         "It says: GLYPHFALL. Under that, smaller: \"written down so that it would keep.\" Under that, smaller still, something crossed out.", solid=True, radius=5),
    prop("margin_bench", "bench", (-150, 800), WHITE, "a bench",
         "The word for a bench, and so, a bench. It holds your weight, which seems generous of a word."),
    prop("margin_flowers", "wildflowers", (150, 760), PINK, "some flowers",
         "Asterisks, mostly. Whoever wrote this place down could not draw a flower and did not let that stop them."),
    prop("sentence_stone", "chime_stone", (-300, 70), VIOLET, "a ringing stone",
         "Touch it and it sounds one clear note, the way a full stop sounds if you read aloud."),
    prop("sentence_lamp", "lantern", (300, 80), GOLD, "a lamp",
         "A lamp left by the path, so the sentence can be read after dark. It is never dark here. The lamp was left anyway.", solid=True, radius=5),
    prop("sentence_board", "notice_board", (-560, 60), WHITE, "a board of notes",
         "Notes to self, pinned up. \"More birds.\" \"Is the water too blue?\" \"Leave room at the end.\"", solid=True, radius=8),
    prop("inkwell_basin", "basin", (-760, 560), WHITE, "a stone bowl",
         "A bowl to wash a pen in. The water in it is the same water as the Inkwell, which is to say it is mostly the word 'water', and very clear."),
    prop("inkwell_log", "log", (-1300, 960), WHITE, "a fallen log",
         "\"A log lay by the water.\" That is all it says about it, and the log has been lying by the water ever since."),
    prop("wood_pillar", "broken_pillar", (-1080, -520), WHITE, "a broken column",
         "The only thing here that was crossed out and then let stay. You can still see the line through it.", solid=True, radius=7),
    prop("wood_mushrooms", "mushrooms", (-820, -300), WHITE, "mushrooms",
         "They grow in the gaps between paragraphs, where nobody was looking when they wrote."),
    prop("heading_carving", "carving", (0, -760), WHITE, "a carved stone",
         "The title, cut into stone at the top of everything. The letters are worn too soft to read. You can tell it was short, and that somebody liked it.", solid=True, radius=8),
    prop("heading_crystal", "crystal", (-120, -420), VIOLET, "a clear crystal",
         "Hold it up and everything behind it turns into small neat letters. Put it down and everything stays that way."),
    prop("footnote_berries", "berry_bush", (1060, 940), (0.86, 0.30, 0.40), "a berry bush",
         "A footnote says the berries are sweet. A footnote to the footnote says: in summer. It is always summer."),
    prop("footnote_crate", "crate", (760, 1040), WHITE, "a crate",
         "A crate of spare punctuation. Mostly commas. A world like this gets through a great many commas.", solid=True, radius=7),
    prop("unwritten_end", "rubble_pile", (PATH_END[0] + 26, PATH_END[1] - 18), WHITE, "the end of the path",
         "The path stops here, in the middle of a thought. Beyond it there is only grass, and whatever the writer meant to say next."),
    prop("unwritten_column", "column", (1360, -980), WHITE, "a lone column",
         "One column, holding up nothing yet. There was going to be more here. There is room for it.", solid=True, radius=7),
]

placed = [(p["position"][0], p["position"][1], 24) for p in SPECIAL]
for lm in LANDMARKS:
    placed.append((lm["position"][0], lm["position"][1], 70))


def clear(x, y, r, path_gap=34):
    if not (BOUNDS_MIN[0] + 140 <= x <= BOUNDS_MAX[0] - 140 and BOUNDS_MIN[1] + 140 <= y <= BOUNDS_MAX[1] - 140):
        return False
    if math.hypot(x - PLAYER_SPAWN[0], y - PLAYER_SPAWN[1]) < 170:
        return False
    if any(math.hypot(x - pd["center"][0], y - pd["center"][1]) < pd["radius"] * 1.15 + r for pd in PONDS):
        return False
    if any(_seg_dist((x, y), a, b) < path_gap + r for a, b in PATH_SEGS):
        return False
    # nothing stands near the wrong glyph: it is alone in open grass
    if math.hypot(x - GLYPH[0], y - GLYPH[1]) < 150 + r:
        return False
    return all(math.hypot(x - px, y - py) >= r + pr for px, py, pr in placed)


TREES = []
PROPS = []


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


def trees(region, n, kind="tree", r=26):
    for x, y in scatter(region, n, r):
        TREES.append([x, y, kind])


def props(region, n, type, label, r=16, solid=None, radius=None, color=WHITE):
    for x, y in scatter(region, n, r):
        PROPS.append(prop("%s_%s_%d" % (region, type, len(PROPS)), type, (x, y), color, label, solid=solid, radius=radius))


# PARAGRAPH WOOD: the trees stand in paragraphs. Each is a block of rows; the first row is indented and the
# last one stops short, the way a paragraph does. You walk the white space between the lines.
def paragraph(x0, y0, rows, cols, kind="tree", gap_x=48, gap_y=72, indent=2):
    # set on the page's own grid (a tree is 5 characters wide: 6 cells apart leaves one clear between crowns)
    x0, y0 = cell_centre(x0, y0)
    last = random.randint(max(2, cols // 3), cols - 2)
    for r in range(rows):
        start = indent if r == 0 else 0
        end = last if r == rows - 1 else cols
        for c in range(start, end):
            x = x0 + c * gap_x
            y = y0 + r * gap_y
            if clear(x, y, 10, path_gap=30):
                placed.append((x, y, 20))
                TREES.append([round(x), round(y), kind])


paragraph(-1440, -1030, 4, 11)
paragraph(-1440, -700, 3, 9, kind="pine")
paragraph(-1000, -1000, 5, 8)
paragraph(-1400, -440, 4, 12)
paragraph(-1380, -110, 3, 10, kind="pine")
paragraph(-820, -620, 3, 6)
trees("paragraph_wood", 14)
props("paragraph_wood", 8, "mushrooms", "mushrooms")
props("paragraph_wood", 4, "log", "a fallen log")

# THE HEADING: blossom trees round the title stone, like an illuminated capital.
for i in range(12):
    a = i / 12.0 * math.tau
    x, y = 0 + math.cos(a) * 190, -760 + math.sin(a) * 130
    if clear(x, y, 12):
        placed.append((x, y, 22))
        TREES.append([round(x), round(y), "blossom"])
trees("the_heading", 26, "blossom", 30)
trees("the_heading", 12)
props("the_heading", 10, "wildflowers", "some flowers", color=PINK)
props("the_heading", 4, "wildflowers", "some flowers", color=GOLD)

# The rest: loose trees, and small things in the grass.
trees("the_margin", 16)
props("the_margin", 6, "wildflowers", "some flowers", color=GOLD)
props("the_margin", 3, "berry_bush", "a berry bush", color=(0.86, 0.30, 0.40))
trees("the_inkwell", 30)
trees("the_inkwell", 8, "pine")
props("the_inkwell", 5, "wildflowers", "some flowers", color=VIOLET)
props("the_inkwell", 4, "log", "a fallen log")
trees("first_lines", 46)
props("first_lines", 10, "wildflowers", "some flowers", color=PINK)
props("first_lines", 6, "wildflowers", "some flowers", color=GOLD)
props("first_lines", 5, "berry_bush", "a berry bush", color=(0.86, 0.30, 0.40))
props("first_lines", 4, "mushrooms", "mushrooms")
trees("footnotes", 22)
props("footnotes", 8, "wildflowers", "some flowers", color=VIOLET)
props("footnotes", 5, "mushrooms", "mushrooms")
# THE UNWRITTEN: almost nothing. A few trees at its edges, a few flowers, and a great deal of grass.
trees("the_unwritten", 9)
props("the_unwritten", 4, "wildflowers", "some flowers", color=GOLD)

ALL_PROPS = SPECIAL + PROPS

AMBIENT_PALS = []
for i, (species, home, r) in enumerate([("rabbit", (-260, 760), 120), ("bird", (240, 420), 150), ("cat", (-620, 250), 100),
                                        ("rabbit", (700, 380), 140), ("fox", (-1180, -260), 170), ("bird", (-80, -560), 150),
                                        ("rabbit", (1120, 700), 110), ("bird", (-760, 980), 140)]):
    AMBIENT_PALS.append({"id": "pal_gf_%d" % i, "home": list(home), "roam_radius": r, "region": "gf", "species": species,
                         "variant": i % 3, "look": {"ear_rest": 2.0, "bounce_base": 2.6, "wag_life": 2.2, "body_scale": 0.86}})

# ── the world's own ART OVERRIDE (deep-merged over data/art.json by ArtStyle.load_style) ─────────────
# The shared meadow art, tuned so each material's colour falls cleanly into one of the glyph shader's
# families: the grass is olive (yellow-green: quote marks), the trees are the green ones only (clubs and
# spades), blossom trees are pink (flowers), the paths are pale and sandy (the sentences).
S = "res://assets/sprites/"


def ramp(*rows):
    return [list(r) for r in rows]


def tree_variants(names):
    return [{"trunk": S + "grove_%s_trunk.png" % n, "canopy": S + "grove_%s_canopy.png" % n} for n in names]


ART = {
    "palette": {"water": WATER},
    "entities": {
        "portal": {"frame_tint": [0.86, 0.90, 0.78]},
        "ground": {
            "ramps": {
                "grass": ramp((0.36, 0.41, 0.17), (0.44, 0.50, 0.21), (0.50, 0.56, 0.24), (0.64, 0.70, 0.33)),
                "lush": ramp((0.27, 0.32, 0.13), (0.33, 0.39, 0.16), (0.39, 0.45, 0.19), (0.50, 0.57, 0.26)),
                "meadow": ramp((0.43, 0.47, 0.19), (0.51, 0.56, 0.23), (0.58, 0.63, 0.26), (0.72, 0.76, 0.36)),
                "dirt": ramp((0.50, 0.40, 0.27), (0.60, 0.49, 0.33), (0.67, 0.56, 0.38), (0.80, 0.70, 0.50)),
                "sand": ramp((0.58, 0.50, 0.34), (0.68, 0.59, 0.41), (0.75, 0.66, 0.46), (0.86, 0.78, 0.58)),
                "path": ramp((0.56, 0.46, 0.30), (0.66, 0.55, 0.37), (0.73, 0.62, 0.42), (0.85, 0.75, 0.54)),
                "worn": ramp((0.42, 0.45, 0.20), (0.50, 0.53, 0.24), (0.56, 0.59, 0.27), (0.69, 0.72, 0.36)),
            },
            "patches": {"lush": {"scale": 0.0034, "threshold": 0.56}, "meadow": {"scale": 0.0048, "threshold": 0.62},
                        "dirt": {"scale": 0.006, "threshold": 0.9}},
            # the page is drawn from the world's data, not from the picture: litter underneath would only cost
            "scatter": {"density": 0.0},
        },
        "understory": {"density": 0.0},
        "ambient_life": {"butterflies": {"count": 0}, "fireflies": {"count": 0}, "leaves": {"rate": 0.0},
                         "clouds": {"count": 0}},
        "tree": {"render": "sprite", "sway": 0.0, "variants": tree_variants(["round_a", "oak_a", "round_b", "pine_a", "round_c", "oak_b", "fruit_a"])},
        "pine": {"render": "sprite", "sway": 0.0, "variants": tree_variants(["pine_a", "pine_b"])},
        "great_tree": {"sway": 0.0},
        "blossom": {"render": "sprite", "sway": 0.0, "variants": tree_variants(["blossom_a"])},
        # the secret's prop is a character on the page (GlyphPage draws it), so WorldArt never paints it
        "props": {"unseen": ["unseen"]},
    },
    # every visitor is drawn as they are, but marked in the picture, so the page writes them in fine print
    "actor_look": {"glyph": {"mark": 0.5, "lift": 0.12}},
    "daycycle": {"enabled": False},
}

# The sentences the paths are written in (GlyphPage: every cell of earth takes its letter from these, a line
# to each row of the page, so a path running east to west reads). Lower case, and only , . ' - ? besides.
SENTENCES = [
    "there is a valley and a path goes through it. ",
    "the grass is the long kind that leans when the wind comes. ",
    "the water is still enough to hold the whole sky. ",
    "the trees were here first and will tell you so. ",
    "it is always about four in the afternoon. ",
    "somebody small lives under the hedge and is not to be bothered. ",
    "nothing here needs doing. you are welcome to stay. ",
    "i wrote it down so that it would keep. ",
    "if you are reading this then it kept. ",
    "and the path goes on, and ",
]

# ── THE PAGE (GlyphPage / GlyphMap): how the world is written ────────────────────────────────────────
def hx(h):
    h = h.lstrip("#")
    return [round(int(h[i:i + 2], 16) / 255.0, 3) for i in (0, 2, 4)]


LEAF, PINE_INK, BARK, TAN, STONE, GOLD_INK = hx("63d391"), hx("58c7b0"), hx("c98f5c"), hx("e2b07a"), hx("d5d8de"), hx("ffd86a")
F_LEAF, F_PINE, F_BARK, F_WOOD, F_STONE, F_BLOOM = hx("113620"), hx("0e2c2a"), hx("2b1c10"), hx("3a2616"), hx("2a2c31"), hx("3a1a30")
TRUNK = {"║": BARK}
F_TRUNK = {"║": F_BARK}
# Every THING is a small picture made of characters (a "stamp"): rows of text set with the bottom row on the
# thing's own cell, centred. A space is a gap. `fg` is its ink, `map` other inks for particular characters,
# `fill` the tint behind each character (`fillmap` per character). "use_color": the prop's own colour is its ink.
STAMPS = {
    "tree": {"rows": [" ♣♣♣ ", "♣♣♣♣♣", " ♣♣♣ ", "  ║  "], "fg": LEAF, "map": TRUNK, "fill": F_LEAF, "fillmap": F_TRUNK},
    "pine": {"rows": ["  ▲  ", " ▲▲▲ ", "▲▲▲▲▲", "  ║  "], "fg": PINE_INK, "map": TRUNK, "fill": F_PINE, "fillmap": F_TRUNK},
    "blossom": {"rows": [" ✿✿✿ ", "✿✿✿✿✿", " ✿✿✿ ", "  ║  "], "fg": hx("ff9dc8"), "map": TRUNK, "fill": F_BLOOM, "fillmap": F_TRUNK},
    "great_tree": {"rows": ["  ♣♣♣  ", " ♣♣♣♣♣ ", "♣♣♣♣♣♣♣", "♣♣♣♣♣♣♣", " ♣♣♣♣♣ ", "  ║║║  ", "  ║║║  "],
                   "fg": hx("7fe0a4"), "map": TRUNK, "fill": hx("0f3a22"), "fillmap": F_TRUNK},
    "stump": {"rows": ["╨"], "fg": BARK, "fill": F_BARK},
    "portal": {"rows": ["╔═══╗", "║ ≈ ║", "║ ≈ ║"], "fg": hx("cdb8ff"), "map": {"≈": hx("9fd0ff")}, "fill": hx("201a3a")},
    "signpost": {"rows": ["[→]", " │ "], "fg": TAN, "map": {"│": BARK}, "fill": F_WOOD},
    "bench": {"rows": ["┌──┐", "╵  ╵"], "fg": TAN, "fill": F_WOOD},
    "wildflowers": {"rows": ["✿ ❀", " ✿ "], "fg": hx("ff9dc8"), "use_color": True, "map": {"❀": GOLD_INK}, "fill": F_BLOOM},
    "chime_stone": {"rows": ["(◊)"], "fg": hx("c8b4ff"), "map": {"(": STONE, ")": STONE}, "fill": F_STONE},
    "lantern": {"rows": ["☼", "│"], "fg": GOLD_INK, "map": {"│": hx("9a9aa4")}, "fill": hx("3a2f10")},
    "notice_board": {"rows": ["╔══╗", "║==║", "╵  ╵"], "fg": TAN, "fill": F_WOOD},
    "basin": {"rows": ["\\~~/"], "fg": STONE, "map": {"~": hx("79b8f5")}, "fill": F_STONE},
    "log": {"rows": ["(===)"], "fg": BARK, "fill": F_BARK},
    "broken_pillar": {"rows": ["┐ ", "║║", "║║"], "fg": STONE, "fill": F_STONE},
    "column": {"rows": ["╔╗", "║║", "║║", "╚╝"], "fg": STONE, "fill": F_STONE},
    "mushrooms": {"rows": ["Ω Ω"], "fg": hx("efe8da"), "fill": hx("2e2a25")},
    "carving": {"rows": ["╔═══╗", "║ G ║", "╚═══╝"], "fg": STONE, "map": {"G": GOLD_INK}, "fill": F_STONE},
    "crystal": {"rows": ["/◊\\"], "fg": hx("c8b4ff"), "fill": hx("241a3a")},
    "berry_bush": {"rows": ["(♣•♣)"], "fg": LEAF, "map": {"•": hx("ff6b81")}, "fill": F_LEAF},
    "crate": {"rows": ["┌──┐", "└──┘"], "fg": TAN, "fill": F_WOOD},
    "rubble_pile": {"rows": [".:°:."], "fg": STONE},
}
GLYPHS = {
    "cell": list(CELL), "page": [0.035, 0.040, 0.060], "type_in": 1.6,
    "shore": 14.0, "path_half": 9.0,
    # the ground: sparse dim grass so things stand out from it, water in bands on blue, a sandy shore, warm paths
    "grass": {"chars": ".,'`\";", "inks": [hx("4a5424"), hx("59652a"), hx("687530")], "gap": 0.62, "sway": 0.025},
    "water": {"chars": "~≈", "ink": hx("79b8f5"), "bg": hx("0f2b4d"), "rate": 0.06},
    "shore_look": {"chars": ".:", "ink": hx("c9ab6b"), "bg": hx("2b2415")},
    "path": {"ink": hx("f6d898"), "bg": hx("2c2113")},
    # visitors (players, companions, wild animals): small dense letters on solid blocks of their own colours
    "print": {"chars": "%&#@", "dark": 0.32, "light": 0.72},
    "mark_under": 0.8,
    "stamps": STAMPS,
    # a line of the page is two sentences end to end, so a path does not say the same thing twice in one view
    "sentences": [SENTENCES[i] + SENTENCES[(i + 4) % len(SENTENCES)] for i in range(len(SENTENCES))],
}

ATMOSPHERE = {
    "day_tint": [1.0, 1.0, 1.0],
    "vignette": {"strength": 0.30, "color": [0.02, 0.03, 0.05]},
    # No wind: a tree or a tuft that sways underneath makes the characters at its edge flip back and forth.
    "wind": {"strength": 0.0, "speed": 0.0},
    "pollen": {"amount": 0},
    "region_tint_alpha": 0.0,
    "grass": {"max": 0},
    # THE PAGE: the whole picture written again as monospace characters (GlyphPage). Full colour on a dark page.
    "glyphs": GLYPHS,
}

HEADER = ("GLYPHFALL - a world made of text characters (issue #159). Somebody described a valley so carefully that the "
          "description became the place: the grass is quote marks, the water is tildes, the trees are clubs and spades, "
          "and the paths are the writer's sentences, readable as you walk. A walk-and-wonder world (no goal, no puzzle). "
          "Seven regions: the Margin (where you arrive), the Footnotes, the Inkwell, First Lines (the Long Sentence runs "
          "across it), Paragraph Wood (trees set in paragraphs), the Heading and the Unwritten. It is an ordinary meadow "
          "world underneath; 'atmosphere.glyphs' is the page drawn over its ground (GlyphPage / GlyphMap): how grass, "
          "water, shores and paths are written, and a 'stamp' (a small picture made of characters) for every tree kind "
          "and prop type. Its secret is one wrong glyph: see the 'secret' block (reveal type 'misprint'). "
          "Generated by tools/gen_glyphfall_world.py (atlas: gates-of-elyra/tools/gen_glyphfall.py) - edit that and re-run, "
          "don't hand-tune positions.")

SECRET_COMMENT = ("This world's one SECRET (docs/home-world-and-secrets-design.md, 'Glyphfall'). reveal.type 'misprint': the "
                  "character cell holding 'position' shows reveal.glyph (an ampersand) in place of grass, in the grass's own "
                  "colour. As the player passes within the notice range (wider with bond) the companion stops and looks at "
                  "it for 'notice_hold' seconds, again after a cooldown (shorter with bond, and nearer). Once it has noticed "
                  "and the player comes within 'find_radius', the glyph catches the light and can be examined (GlyphNotice / "
                  "MisprintDirector). The prop's type is 'unseen': the page draws it, not WorldArt. The server honours a "
                  "claim only here, within 'radius' of 'position'.")
SECRET = {
    "id": "stray_ampersand",
    "position": [GLYPH[0], GLYPH[1]],
    "radius": 120.0,
    "prop": {"type": "unseen", "color": [1.0, 0.86, 0.42], "label": "an ampersand", "tags": ["small", "odd", "made", "bright"]},
    "lore": "An ampersand, standing in the grass where a blade of grass should be. It is warm, like something just set down. It means: and.",
    "reveal": {
        "type": "misprint",
        "glyph": "&",
        "notice_range_low": 150.0, "notice_range_high": 380.0,
        "notice_cooldown_low": 11.0, "notice_cooldown_high": 4.0, "notice_hold": 2.6,
        "near_radius": 110.0, "near_cooldown_factor": 0.4,
        "companion_radius": 150.0,
        "find_radius": 30.0, "glow_radius": 90.0,
        "lines": {
            "notice": "Your companion has stopped. It is looking hard at something in the grass, a way off.",
            "again": "It has stopped again, looking at the same place.",
            "near": "It is very close now. Your companion won't look at anything else.",
        },
        "reveal_line": "There. One of these is not grass. It is an ampersand, and now that you have seen it, it shines.",
    },
    "found_line": "The writer stopped here, on the word 'and'. You lift it out, and a blade of grass grows where it stood. The page is right now. The 'and' is yours.",
    "home_line": "Something has changed at home.",
    "qualities": ["quiet", "small", "made"],
    "keepsake": {
        "id": "kept_ampersand", "type": "kept_ampersand", "color": [1.0, 0.86, 0.42], "label": "an ampersand on a little stand",
        "line": "An 'and', kept on a stand. Your companion sits beside it now and then, as if waiting to hear the rest.",
        "temperament": {"curiosity": 0.85, "energy": 0.35, "clinginess": 0.5},
    },
}


# ── LIVING IN THE PAGE (docs/worlds/glyphfall.md) ────────────────────────────────────────────────────────────────────
# The valley is a description that is still being written. Four pieces, all of them the page's own: the writer at work
# (a caret that wanders the valley on the shared clock, crossing things out, and readers who say "stet"), today's
# line (one new sentence a day in the Long Sentence), written in (stand still and the page writes a sentence about
# you), and words into things (loose words that slipped off the sentences, written into the Unwritten, where they
# become what they name). Drawn by GlyphPage's overlay; rules in the pure GfWriter; the director is
# scripts/presentation/mechanics/worlds/glyphfall.gd and the server hook server/lib/server/worlds/glyphfall.ex.
# Its own seeded random, so the rest of the layout above is unchanged.
LIV = random.Random(0x6F11)
RED_PENCIL = hx("ff7a6b")
PENCIL = hx("e8dfc8")
PAST = hx("a99f8c")
WORD_INK = hx("fff0c2")

# The words that have slipped off the sentences: each one an item, its icon the word on a slip of paper
# (gates-of-elyra/tools/gen_glyphfall.py WORDS), and the stamp it becomes when written into the Unwritten.
WORDS = [
    # word, item id, stamp it becomes, what the thing is called, its lore once written
    ("tree", 1140, "tree", "a tree", "A tree, because somebody wrote 'tree' here."),
    ("pine", 1141, "pine", "a pine", "A pine, because somebody wrote 'pine' here."),
    ("blossom", 1142, "blossom", "a blossom tree", "A tree in blossom, because somebody wrote 'blossom' here."),
    ("flowers", 1143, "wildflowers", "some flowers", "Flowers, because somebody wrote 'flowers' here."),
    ("bench", 1144, "bench", "a bench", "A bench, because somebody wrote 'bench' here."),
    ("lamp", 1145, "lantern", "a lamp", "A lamp, because somebody wrote 'lamp' here."),
]
ITEMS = [{"id": iid, "key": "gf_word_%s" % w, "name": "Loose word: %s" % w, "category": "material",
          "color": [0.93, 0.88, 0.76], "sell": 1, "pickup": "a loose word, '%s'" % w} for w, iid, _s, _l, _o in WORDS]


def _near_path_point(seg_index, t, side, off):
    (ax, ay), (bx, by) = PATH_SEGS[seg_index]
    dx, dy = bx - ax, by - ay
    ln = max(1e-6, math.hypot(dx, dy))
    nx, ny = -dy / ln * side, dx / ln * side
    return ax + dx * t + nx * off, ay + dy * t + ny * off


PICKUPS = []
_word_spots = []
for _i in range(600):
    if len(PICKUPS) >= 30:
        break
    _seg = LIV.randrange(len(PATH_SEGS))
    x, y = _near_path_point(_seg, LIV.uniform(0.15, 0.85), LIV.choice([-1, 1]), LIV.uniform(34, 46))
    if not (BOUNDS_MIN[0] + 160 < x < BOUNDS_MAX[0] - 160 and BOUNDS_MIN[1] + 160 < y < BOUNDS_MAX[1] - 160):
        continue
    if any(math.hypot(x - px, y - py) < pr + 10 for px, py, pr in placed):
        continue
    if any(math.hypot(x - pd["center"][0], y - pd["center"][1]) < pd["radius"] + 24 for pd in PONDS):
        continue
    if any(math.hypot(x - wx, y - wy) < 140 for wx, wy in _word_spots):
        continue
    if any(_seg_dist((x, y), a, b) < 30 for a, b in PATH_SEGS):
        continue
    if math.hypot(x - GLYPH[0], y - GLYPH[1]) < 200:
        continue
    _word_spots.append((x, y))
    _w = WORDS[len(PICKUPS) % len(WORDS)][0]
    PICKUPS.append({"id": "gf_word_%d" % len(PICKUPS), "kind": "gf_word_%s" % _w, "position": [round(x), round(y)],
                    "regrow_seconds": 300})

# THE WRITER AT WORK: the things the writer may revise (ones you'd pass), and their second thoughts.
ALT = {"tree": ["pine", "blossom"], "pine": ["tree"], "blossom": ["tree"], "wildflowers": ["mushrooms"],
       "mushrooms": ["wildflowers"], "bench": ["log"]}
NAMES = {"tree": "a tree", "pine": "a pine", "blossom": "a blossom tree", "wildflowers": "some flowers", "mushrooms": "some mushrooms",
         "bench": "a bench", "log": "a log"}
NOTES = {"pine": "a pine?", "tree": "an oak, perhaps?", "blossom": "in flower?", "mushrooms": "mushrooms here?",
         "wildflowers": "flowers instead?", "log": "a log?"}


def _revisable():
    cands = [(t[0], t[1], t[2]) for t in TREES]
    for p in ALL_PROPS:
        if p["type"] in ("wildflowers", "mushrooms", "bench"):
            cands.append((p["position"][0], p["position"][1], p["type"]))
    out = []
    for x, y, kind in cands:
        if kind not in ALT:
            continue
        d = min(_seg_dist((x, y), a, b) for a, b in PATH_SEGS)
        if d > 150 or math.hypot(x - GLYPH[0], y - GLYPH[1]) < 160:
            continue
        out.append((x, y, kind))
    LIV.shuffle(out)
    chosen = []
    for x, y, kind in out:
        if all(math.hypot(x - cx, y - cy) > 90 for cx, cy, _k, _a in chosen):
            chosen.append((x, y, kind, LIV.choice(ALT[kind])))
        if len(chosen) >= 64:
            break
    chosen.sort(key=lambda c: (c[1], c[0]))
    return [[round(x), round(y), k, a] for x, y, k, a in chosen]


REVISE = {
    "period_s": 360, "travel_s": 75, "live_cycles": 2, "hold_cycles": 5, "salt": 19,
    "reach": 56, "notice": 170, "coins": 3,
    "things": _revisable(),
    "names": NAMES, "notes": NOTES,
    "ink": RED_PENCIL, "caret": hx("fff6d8"), "caret_glow": hx("3a3320"), "beside": [28, -30],
    "lines": {
        "label": "%s, crossed out",
        "lore": "The writer has drawn a line through it. In the margin, in pencil: '%s'",
        "kept_lore": "It was crossed out, and somebody said stet. It stands.",
        "revised_label": "%s (for now)",
        "revised_lore": "The writer's second thought. The first one is still there underneath, if you look.",
        "stet": "Stet. You let it stand. The line through it turns to dots.",
        "stet_friend": "%s said stet. It stands.",
        "paid": "Stet. You let it stand. The writer leaves %d coins in the margin for you.",
        "kept": "Somebody has already said stet. It stands.",
        "late": "The writer has already made up their mind about that one.",
        "away": "Walk up to it to say stet.",
        "first": "Something moves across the page: a cursor. The writer is still at work.",
    },
}

LINGER = {
    "still_s": 5.0, "type_rate": 18.0, "width": 30, "together": 80.0, "fade_s": 28.0, "water_near": 44.0,
    "ink": PENCIL, "past_ink": PAST, "fill": hx("12141c"), "max": 6,
    "places": {"path": "on the path", "water": "by the water", "the_margin": "in the margin",
               "footnotes": "among the footnotes", "the_inkwell": "by the inkwell",
               "first_lines": "in the first lines", "paragraph_wood": "between the paragraphs",
               "the_heading": "under the heading", "the_unwritten": "out where nothing is written yet"},
    "lines": {"first": "The page has noticed you. It is writing you in."},
}

_ur = next((a, b) for rid, a, b, _ in REGIONS if rid == "the_unwritten")
WRITE = {
    "rect": [[_ur[0][0] + 60, _ur[0][1] + 80], [_ur[1][0] - 60, _ur[1][1] - 40]],
    "keep": [[GLYPH[0], GLYPH[1], 130], [PATH_END[0], PATH_END[1], 50], [1360, -980, 40]],
    "spacing": 26, "max": 60, "life_s": 2700, "type_s": 1.2, "become_s": 2.4, "fade_s": 60.0, "coins": 3,
    "reach": 36,
    "words": {"gf_word_%s" % w: {"word": w, "stamp": st, "label": lb, "lore": lo} for w, _i, st, lb, lo in WORDS},
    "ink": WORD_INK,
    "lines": {
        "written": "You write '%s' in the empty grass. The page takes it.",
        "paid": "You write '%s' in the empty grass. The page takes it, and %d coins turn up in the margin.",
        "friend": "%s wrote something out in the Unwritten.",
        "first_word": "A word that slipped off a sentence. Out in the Unwritten, there is room to write it.",
        "outside": "There's no room to write here. Out in the Unwritten there is.",
        "kept": "Not here. This bit is being kept.",
        "crowded": "Something is already written just here. Step along a little.",
        "full": "The Unwritten is full of words just now. Some will fade soon.",
        "need": "You have no words to write.",
        "lore_by": "It was %s.",
    },
}

TODAY = {
    "row": 1,
    "after": SENTENCES[(1 + 4) % len(SENTENCES)],
    "lines": [
        "today the wind came from the inkwell side. ",
        "a bird sat on the signpost and read it twice. ",
        "the water was very slightly too blue again. ",
        "someone left a bench warm. ",
        "the heading is still too short. i like it. ",
        "there were more commas than usual today. ",
        "a rabbit went into the wood and did not explain. ",
        "the grass leaned the other way, for a change. ",
        "i crossed out three trees and put two back. ",
        "it rained for one line only. ",
        "the footnotes were busy. ",
        "a fox looked at me as if it knew. ",
        "nothing happened, beautifully. ",
        "the path was walked on and liked it. ",
        "i almost wrote a mountain. not yet. ",
        "the lamp was lit, though it was not dark. ",
        "the long sentence got a little longer. ",
        "two people stood still and i wrote them down. ",
        "a word went missing and turned up later. ",
        "the blossom held on another day. ",
        "i left room at the end, as promised. ",
    ],
}

LIVING = {"revise": REVISE, "linger": LINGER, "write": WRITE, "today": TODAY}


def line(obj):
    return "\t\t" + json.dumps(obj, separators=(", ", ": "), ensure_ascii=False)


def block(items):
    return ",\n".join(line(x) for x in items)


paths = [{"from": list(a), "to": list(b), "color": PATH_COLOR} for a, b in PATH_SEGS]
region_objs = [{"id": r[0], "min": list(r[1]), "max": list(r[2]), "tint": [round(c, 2) for c in r[3]]} for r in REGIONS]
out = ["{"]
out.append('\t"_comment": %s,' % json.dumps(HEADER))
out.append('\t"world_id": "glyphfall",')
out.append('\t"intro": %s,' % json.dumps("Somebody wrote this valley down, and it kept. Nothing here needs doing. Walk, and read."))
out.append('\t"regions": [\n%s\n\t],' % block(region_objs))
out.append('\t"bounds": { "min": %s, "max": %s },' % (json.dumps(list(BOUNDS_MIN)), json.dumps(list(BOUNDS_MAX))))
out.append('\t"music": { "track": "res://assets/music/glyphfall.ogg", "volume_db": -22 },')  # tools/music/scores/glyphfall.score
out.append('\t"border": { "ring": true, "spacing": 96, "inset": 24, "jitter": 20, "rows": 2, "row_gap": 60 },')
out.append('\t"collision": { "tree_radius": 7, "great_tree_radius": 16, "pond_blocks": true, "body_radius": 6, "margin": 2 },')
out.append('\t"ground_color": [0.44, 0.50, 0.21],')
out.append('\t"path_meander": 0.0,')  # the paths are ruled lines of writing: they do not wander
out.append('\t"art": %s,' % json.dumps(ART, indent="\t").replace("\n", "\n\t"))
out.append('\t"atmosphere": %s,' % json.dumps(ATMOSPHERE, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
out.append('\t"player_spawn": %s,' % json.dumps(PLAYER_SPAWN))
out.append('\t"companion_spawn": %s,' % json.dumps(COMPANION_SPAWN))
out.append('\t"ponds": [\n%s\n\t],' % block(PONDS))
out.append('\t"paths": [\n%s\n\t],' % block(paths))
out.append('\t"landmarks": [\n%s\n\t],' % block(LANDMARKS))
out.append('\t"trees": [\n%s\n\t],' % block(TREES))
out.append('\t"props": [\n%s\n\t],' % block(ALL_PROPS))
out.append('\t"ambient_pals": [\n%s\n\t],' % block(AMBIENT_PALS))
out.append('\t"items": [\n%s\n\t],' % block(ITEMS))
out.append('\t"pickups": [\n%s\n\t],' % block(PICKUPS))
out.append('\t"glyphfall": %s,' % json.dumps(LIVING, indent="\t", ensure_ascii=False).replace("\n", "\n\t"))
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
atlas = set(json.load(open("gates-of-elyra/data/gf_glyphs.json"))["chars"])
for name, look in STAMPS.items():
    used = set("".join(look["rows"])) | set(look.get("map", {})) | set(look.get("fillmap", {}))
    assert used <= atlas, "stamp %r uses a character the atlas does not have: %r" % (name, used - atlas)
for t in set(p["type"] for p in d["props"]):
    assert t in STAMPS, "no stamp for prop type %r: it would not show on the page" % t
for k in set(t[2] for t in d["trees"]):
    assert k in STAMPS, "no stamp for tree kind %r" % k
allowed = set("abcdefghijklmnopqrstuvwxyz ,.'-?")
for s in SENTENCES:
    assert set(s) <= allowed, "a sentence uses a character the atlas has no letter for: %r" % s
    assert len(s) <= 64, "a sentence is too long for its line: %r" % s
gx, gy = GLYPH
assert all(math.hypot(gx - t[0], gy - t[1]) > 120 for t in d["trees"]), "a tree stands over the wrong glyph"
assert all(_seg_dist(GLYPH, a, b) > 150 for a, b in PATH_SEGS), "the wrong glyph is on a path"
rmin, rmax = next((a, b) for rid, a, b, _ in REGIONS if rid == "the_unwritten")
assert rmin[0] < gx < rmax[0] and rmin[1] < gy < rmax[1]
for k in list(ALT) + [a for v in ALT.values() for a in v] + [st for _w, _i, st, _l, _o in WORDS]:
    assert k in STAMPS, "no stamp for %r" % k
for txt in TODAY["lines"] + [TODAY["after"]]:
    assert set(txt) <= allowed and len(txt + TODAY["after"]) <= 128, txt
for v in NOTES.values():
    assert set(v) <= atlas, v
assert len(REVISE["things"]) >= 40, len(REVISE["things"])
assert all(1140 <= it["id"] <= 1159 for it in ITEMS)
print("words:", len(PICKUPS), "| revisable:", len(REVISE["things"]))
kinds = {}
for t in d["trees"]:
    kinds[t[2]] = kinds.get(t[2], 0) + 1
print("props:", len(d["props"]), "| trees:", kinds, "| pals:", len(d["ambient_pals"]), "| glyph at", GLYPH)
for path in ["server/priv/world_seeds/glyphfall.json", "gates-of-elyra/tests/world_fixtures/glyphfall.json"]:
    open(path, "w").write(text)
print("wrote both files")
