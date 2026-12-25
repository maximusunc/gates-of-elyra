#!/usr/bin/env python3
"""The HOUSE in a player's home (home building; docs/usable-items-design.md "Home building").

Writes the `house` block of the home template (server/priv/home/home.json), and marks the home as a place
where no axe works (`base.chopping: false`). Server.HomeWorld places the house once the carpenter has been
paid: it stands the house centred on x = 0 (in line with the way in), its front door `door_from_pond` north of the
glade's pond's top edge, wherever the glade has grown to; the glade's north edge reaches at least `from_north` past the
house's back, for its treeline. It translates everything here (all LOCAL: x, y from the footprint's top-left
corner) into world coordinates. The client draws it (HouseView, HouseFurniture; WorldArt draws the floors and display shelves as
plates) and walls it in (the building's `solid_rects`).

A cosy cottage, three rooms side by side so every wall between them runs north-south (so a cutaway view reads
cleanly: you see the back wall of every room, and the rest are low walls):

    +---------------- north (back) wall: windows, shelves, the fireplace's chimney breast ----------------+
    | KITCHEN            | LIVING ROOM                      | BEDROOM                                    |
    | counter, sink,     | fireplace, bookshelf, armchairs, | bed, nightstands, wardrobe, a chest        |
    | stove, table and   | a rug, a couch facing the fire   | at the bed's foot                          |
    | chairs             |                                  |                                            |
    +--------------------+------------ front door ----------+--------------------------------------------+

Your finds move in with you once it's built: the companion's chosen keepsakes stand on the seven
`display_spots` (plinths by the fire, a side table, the chest...), and every other find you've made sits on the
`curio_spots` (low shelves along the walls). Only the fixtures (the kitchen counter and stove, the fireplace, the cabinet) and what holds your finds come with
the house. The rest is yours to furnish, one spot at a time (`spots`; Server.Furnish).

Re-run after editing: python3 tools/gen_home_house.py
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEMPLATE = os.path.join(ROOT, "server/priv/home/home.json")

W, D, T = 560, 220, 8          # footprint width, depth, wall thickness
WALL_H = 64                    # how tall the walls stand (px, in the oblique view)
DOOR = (256, 304)              # the front door's gap in the south wall
ROOMS = [
    {"id": "kitchen", "x0": 8, "x1": 186},
    {"id": "living", "x0": 194, "x1": 366},
    {"id": "bedroom", "x0": 374, "x1": 552},
]
GAP = (130, 178)               # the doorway in each partition (y range)

# The carpenter's look: the same one she wears in the bazaar (tools/gen_bazaar.py, CARPENTER_LOOK).
import os as _os, sys as _sys  # noqa: E402
_sys.path.insert(0, _os.path.dirname(_os.path.abspath(__file__)))
import rig_people  # noqa: E402
CARPENTER_LOOK = rig_people.CARPENTER

WOOD = [0.60, 0.42, 0.26]
WOOD_LIGHT = [0.72, 0.54, 0.34]


def rect(x, y, w, h):
    return [x, y, w, h]


# ── walls (solid) ────────────────────────────────────────────────────────────────────────────────────────
walls = [
    rect(0, 0, W, T),                                  # north (its face is drawn by the back wall)
    rect(0, 0, T, D), rect(W - T, 0, T, D),            # west, east
    rect(0, D - T, DOOR[0], T), rect(DOOR[1], D - T, W - DOOR[1], T),   # south, either side of the door
]
for x in (186, 366):                                   # the two partitions, each with a doorway
    walls.append(rect(x, T, T, GAP[0] - T))
    walls.append(rect(x, GAP[1], T, D - T - GAP[1]))

# ── floors (always: the boards go down first) and the low walls as seen from inside ─────────────────────────
floors = [
    {"rect": rect(8, 8, 178, 204), "kind": "tiles", "color": [0.86, 0.80, 0.68]},
    {"rect": rect(194, 8, 172, 204), "kind": "planks", "color": [0.66, 0.48, 0.30]},
    {"rect": rect(374, 8, 178, 204), "kind": "planks", "color": [0.72, 0.56, 0.38]},
    {"rect": rect(186, GAP[0], T, GAP[1] - GAP[0]), "kind": "planks", "color": [0.66, 0.48, 0.30]},
    {"rect": rect(366, GAP[0], T, GAP[1] - GAP[0]), "kind": "planks", "color": [0.66, 0.48, 0.30]},
    {"rect": rect(DOOR[0], D - T, DOOR[1] - DOOR[0], T), "kind": "planks", "color": [0.58, 0.42, 0.26]},
    # under the back wall's foot, or the grass shows through there
    {"rect": rect(T, 0, W - 2 * T, T), "kind": "planks", "color": [0.34, 0.22, 0.14]},
]
for w in walls[1:]:
    if w[1] == D - T and w[3] == T:
        continue  # the south wall is drawn by the house itself (a low strip in front of you)
    floors.append({"rect": w, "kind": "wall", "color": [0.90, 0.84, 0.72]})

# ── display: plinths for the keepsakes, low shelves for every other find ──────────────────────────────────────
display_plinths = [
    rect(312, 10, 22, 16),    # living room, right of the fire (the favourite)
    rect(338, 54, 24, 16),    # living room, by the armchair, under the bookshelf
    rect(164, 10, 20, 16),    # kitchen, by the stove
    rect(378, 10, 22, 16),    # bedroom, by the door
    rect(198, 188, 18, 14),   # a side table in the living room's front corner
    rect(344, 188, 18, 14),   # and its pair (both well clear of the front door)
]
CHEST = rect(440, 100, 40, 16)   # the chest at the bed's foot
TANK = (224, 30)                 # the fish tank's spot (its feet): in the living room, left of the fireplace
TANK_SIZE = (46, 30)             # most of the space between the wall and the fireplace, with a little air either side (the glade's is 34 x 24)
TANK_RECT = rect(199, 10, 50, 20)  # its stand's footprint, walled in like furniture


def top_spot(r):
    """Where a prop stands so its feet land in the middle of a plinth's top face (props draw feet at +8)."""
    x, y, w, h = r
    feet = y + (h - 5) / 2.0 + 1.0
    return [x + w / 2.0, round(feet - 8.0, 1)]


display_spots = [top_spot(r) for r in display_plinths] + [top_spot(CHEST)]

shelves = [
    {"rect": rect(8, 62, 18, 140), "spots": [[17, f] for f in (72, 94, 116, 138, 160, 182)]},     # kitchen, west wall
    {"rect": rect(534, 40, 18, 150), "spots": [[543, f] for f in (52, 76, 100, 124, 148, 172)]},  # bedroom, east wall
    {"rect": rect(110, 196, 48, 12), "spots": [[122, 201], [146, 201]]},                           # kitchen, front
    {"rect": rect(400, 196, 48, 12), "spots": [[412, 201], [436, 201]]},                           # bedroom, front
]
# Spread the finds round the house: one from each shelf in turn (so the first few land in different rooms),
# and along each shelf every other spot first (so a few finds don't crowd together).
def spread(spots):
    return spots[0::2] + spots[1::2]


queues = [spread(sh["spots"]) for sh in shelves]
curio_spots = []
while any(queues):
    for q in queues:
        if q:
            fx, fy = q.pop(0)
            curio_spots.append([fx, fy - 8.0])

built_plates = []   # (rugs are yours to lay: their spots)
for r in display_plinths:
    built_plates.append({"rect": r, "kind": "plinth", "color": WOOD_LIGHT})
built_plates.append({"rect": CHEST, "kind": "chest", "color": [0.56, 0.36, 0.22]})
for sh in shelves:
    built_plates.append({"rect": sh["rect"], "kind": "shelf", "color": WOOD})

# ── fixtures: what every house has, whatever you furnish it with (y-sorted, feet at `at`) ─────────────────────
def piece(kind, at, w, solid=None, **extra):
    p = {"kind": kind, "at": at, "w": w}
    if solid:
        p["solid"] = solid
    p.update(extra)
    return p


furniture = [
    piece("counter", [68, 30], 108, rect(14, 8, 108, 22)),
    piece("stove", [143, 32], 34, rect(126, 8, 34, 24)),
    piece("fireplace", [280, 28], 52, rect(254, 8, 52, 20)),
    # the curio cabinet: glass doors, and every find you've ever made inside (examine it; HouseDirector)
    piece("cabinet", [205, 78], 18, rect(196, 60, 18, 18)),
]
# the chest and the shelves block too (they're plates, drawn on the floor, but you don't walk through them)
furniture_solids = [p["solid"] for p in furniture if "solid" in p] + [CHEST, TANK_RECT] + [sh["rect"] for sh in shelves] \
    + [r for r in display_plinths]


# ── SPOTS: the places you furnish (Server.Furnish). Each takes one piece whose `fits` matches, or nothing. ────
# `look` is where its "Arrange" bubble is (a place you can walk to); `pieces` are what's drawn there (a pair or a
# set is one spot); `solid` walls it in only while something stands there; `seats` can be sat or lain on then.
# `plain` is how the carpenter's plain piece looks in that place; `legacy` what a house from before stood there.
def spot(sid, fits, room, label, look, legacy="", **extra):
    out = {"id": sid, "fits": fits, "room": room, "label": label, "look": look}
    if legacy:
        out["legacy"] = legacy
    out.update(extra)
    return out


def at(x, y, w, **extra):
    p = {"at": [x, y], "w": w}
    p.update(extra)
    return p


def seat(x, y, face, off, pose="sit", lift=0):
    return {"at": [x, y], "face": face, "off": off, "pose": pose, "pose_lift": lift}


def floor_spot(sid, fits, room, label, look, legacy, pieces, solid=(), seats=(), area=None, **extra):
    xs = [p["at"][0] - p["w"] / 2 for p in pieces] + [p["at"][0] + p["w"] / 2 for p in pieces]
    ys = [p["at"][1] for p in pieces]
    area = area or rect(min(xs), min(ys) - 14, max(xs) - min(xs), max(ys) - min(ys) + 14)
    return spot(sid, fits, room, label, look, legacy, pieces=pieces, solid=list(solid), seats=list(seats),
                area=area, **extra)


spots = [
    # kitchen
    floor_spot("kitchen_table", "table", "kitchen", "The kitchen table", [92, 146], "home_table",
               [at(92, 140, 56)], [rect(64, 120, 56, 18)], area=rect(64, 116, 56, 24)),
    floor_spot("kitchen_chairs", "chairs", "kitchen", "Round the table", [44, 160], "home_chairs",
               [at(56, 138, 14, face="e"), at(92, 114, 14, face="s"), at(128, 138, 14, face="w"), at(92, 154, 14, face="n")],
               seats=[seat(56, 139, [1, 0], [40, 148], lift=4), seat(92, 115, [0, 1], [92, 102], lift=4),
                      seat(128, 139, [-1, 0], [146, 148], lift=4), seat(92, 153, [0, -1], [92, 170], lift=4)],
               area=rect(48, 100, 88, 58)),
    spot("kitchen_rug", "rug", "kitchen", "The kitchen floor", [150, 108], "home_rug",
         rug=rect(44, 100, 96, 56), color=[0.52, 0.60, 0.40], area=rect(44, 100, 96, 56)),
    floor_spot("kitchen_plant", "plant", "kitchen", "The kitchen corner", [170, 200], "home_plant", [at(176, 204, 14)]),
    floor_spot("kitchen_lamp", "lamp", "kitchen", "By the stove", [170, 82], "", [at(172, 74, 14)]),
    spot("kitchen_counter", "counter", "kitchen", "On the counter", [96, 40], "", pieces=[at(92, 31, 22, lift=22)],
         solid=[], seats=[], area=rect(80, 4, 24, 14)),
    spot("kitchen_window", "window", "kitchen", "The kitchen window", [40, 40], "home_curtains",
         wall={"x0": 28, "x1": 62}, area=rect(22, -46, 46, 36)),
    # living room
    floor_spot("living_couch", "couch", "living", "Facing the fire", [280, 160], "home_couch",
               [at(280, 152, 60)], [rect(250, 136, 60, 16)],
               [seat(266, 147, [0, -1], [262, 168], lift=8), seat(294, 147, [0, -1], [298, 168], lift=8)],
               area=rect(250, 132, 60, 22)),
    floor_spot("living_armchairs", "armchairs", "living", "Either side of the fire", [214, 116], "home_armchairs",
               [at(214, 106, 24, face="e"), at(346, 106, 24, face="w")],
               [rect(203, 92, 22, 14), rect(335, 92, 22, 14)],
               [seat(214, 107, [1, 0], [214, 124], lift=6), seat(346, 107, [-1, 0], [346, 124], lift=6)]),
    floor_spot("living_coffee_table", "coffee_table", "living", "Before the fire", [280, 112], "home_coffee_table",
               [at(280, 104, 34)], [rect(264, 94, 32, 10)]),
    floor_spot("living_bookshelf", "bookshelf", "living", "By the fireplace", [350, 32], "home_bookshelf",
               [at(351, 22, 26)], [rect(338, 8, 26, 14)]),
    spot("living_rug", "rug", "living", "The living room floor", [240, 76], "home_rug",
         rug=rect(226, 64, 108, 56), color=[0.66, 0.24, 0.20], area=rect(226, 64, 108, 56)),
    floor_spot("living_lamp", "lamp", "living", "By the couch", [232, 150], "home_lamp", [at(236, 142, 14)]),
    floor_spot("living_plant", "plant", "living", "The living room corner", [352, 160], "home_plant", [at(358, 150, 14)]),
    spot("living_wall_left", "wall", "living", "The wall by the tank", [200, 44], "home_painting",
         wall={"x0": 214, "x1": 238}, plain="painting", area=rect(210, -46, 32, 28)),
    spot("living_wall_right", "wall", "living", "The wall by the hearth", [322, 40], "home_painting",
         wall={"x0": 312, "x1": 334}, plain="small_painting", area=rect(309, -46, 28, 26)),
    # bedroom
    floor_spot("bed", "bed", "bedroom", "The bed", [420, 92], "home_bed", [at(456, 86, 64)],
               [rect(424, 8, 64, 76)], [seat(456, 87, [0, -1], [412, 80], "lie", 30)], area=rect(424, 10, 64, 76)),
    floor_spot("bedroom_nightstands", "nightstands", "bedroom", "Beside the bed", [413, 36], "home_nightstands",
               [at(413, 26, 18), at(499, 26, 18)], [rect(404, 10, 18, 16), rect(490, 10, 18, 16)]),
    floor_spot("bedroom_wardrobe", "wardrobe", "bedroom", "The bedroom corner", [526, 34], "home_wardrobe",
               [at(530, 24, 36)], [rect(512, 8, 36, 16)]),
    spot("bedroom_rug", "rug", "bedroom", "The bedroom floor", [426, 140], "home_rug",
         rug=rect(432, 112, 76, 54), color=[0.30, 0.42, 0.62], area=rect(432, 112, 76, 54)),
    floor_spot("bedroom_plant", "plant", "bedroom", "The far corner", [514, 196], "home_plant", [at(510, 204, 14)]),
    floor_spot("bedroom_plant_door", "plant", "bedroom", "The front corner", [386, 196], "", [at(386, 204, 14)]),
    floor_spot("bedroom_lamp", "lamp", "bedroom", "By the bedroom door", [390, 80], "", [at(390, 70, 14)]),
    spot("bedroom_wall", "wall", "bedroom", "The bedroom wall", [390, 40], "home_painting",
         wall={"x0": 380, "x1": 400}, plain="picture", area=rect(376, -46, 28, 26)),
    spot("bedroom_window", "window", "bedroom", "The bedroom window", [412, 58], "home_curtains",
         wall={"x0": 436, "x1": 476}, area=rect(430, -46, 52, 36)),
    floor_spot("glass_garden", "glass_garden", "bedroom", "A quiet place", [496, 170], "", [at(505, 160, 34)],
               [rect(490, 146, 30, 14)]),
    # the tank's own place (the plain little tank stands there until a great one does)
    spot("tank", "tank", "living", "The fish tank", [224, 40], "", pieces=[], solid=[], seats=[],
         area=rect(199, 10, 50, 20)),
]
# the garden, outside by the door
for n, (gx, gy) in enumerate([(150, 248), (214, 252), (346, 252), (410, 248)]):
    spots.append(floor_spot("garden_%d" % (n + 1), "garden", "garden",
                            ["West of the door, far", "West of the door", "East of the door", "East of the door, far"][n],
                            [gx, gy + 10], "", [at(gx, gy, 22)], [rect(gx - 9, gy - 8, 18, 9)]))

# What's always on the back (north) wall (the kitchen's fittings and the clock), seen from inside: x ranges,
# local. The windows are drawn here too; what dresses them, and the pictures, are spots.
decor = [
    {"kind": "window", "x0": 28, "x1": 62},
    {"kind": "jar_shelf", "x0": 70, "x1": 120},
    {"kind": "pots", "x0": 128, "x1": 158},
    {"kind": "window", "x0": 436, "x1": 476},
    {"kind": "clock", "x0": 504, "x1": 512},
]
# The front of the house, seen from outside: windows on the south face (x ranges, local).
front_windows = [[52, 96], [118, 160], [204, 240], [320, 356], [400, 440], [480, 524]]

house = {
    "_comment": "The HOUSE (home building; tools/gen_home_house.py writes this, re-run it after editing). Placed by "
                "Server.HomeWorld once the carpenter in the bazaar has been paid (Server.House): the glade widens to "
                "the north only as far as it must: the house stands centred on x = 0 (in line with the way in), its front door "
                "'door_from_pond' px north of the pond's top edge, with 'from_north' px behind it for the treeline. "
                "Everything below is LOCAL (from the footprint's top-left). While it's being built you see a timber "
                "frame on its floor, and the carpenter at work; once built, the fixtures and display shelves "
                "go in and your finds move inside: keepsakes on 'display_spots', every other find on 'curio_spots'. "
                "The rest is yours to furnish: 'spots' (Server.Furnish).",
    # 140 px is about 10 yards (a person is about 26 px tall)
    "door_from_pond": 140,
    "from_north": 150,
    "size": [W, D],
    "wall_h": WALL_H,
    "wall_t": T,
    "door": list(DOOR),
    "rooms": ROOMS,
    "walls": walls,
    "floors": floors,
    "built_plates": built_plates,
    "furniture": furniture,
    "furniture_solids": furniture_solids,
    "spots": spots,
    "display_spots": display_spots,
    "curio_spots": curio_spots,
    # How many finds stand on the shelves (besides the keepsakes): the newest ones not already chosen as keepsakes,
    # so new finds rotate in. Every find is in the curio cabinet, whatever is on show.
    "curio_shown": 8,
    "cabinet": [205, 78],
    # where the fish tank moves to once the house is built (from beside the journal in the glade): the living room,
    # against the back wall left of the fireplace, and bigger. Its footprint walls in with the furniture.
    "tank": list(TANK),
    "tank_size": list(TANK_SIZE),
    "decor": decor,
    "front_windows": front_windows,
    "chimney_x": 280,
    "colors": {"plaster": [0.93, 0.88, 0.78], "timber": [0.42, 0.28, 0.18], "roof": [0.58, 0.30, 0.22],
               "stone": [0.62, 0.60, 0.56], "door": [0.44, 0.58, 0.40], "inside": [0.96, 0.90, 0.80]},
    "carpenter": {"look": CARPENTER_LOOK,
                  # where she works, in order: round the outside by the front (so she never walks through a wall)
                  # and in through the door
                  "work_spots": [[120, 246], [280, 238], [280, 120], [280, 238], [440, 246], [586, 246], [586, 110],
                                 [586, 246], [280, 250], [-26, 246], [-26, 110], [-26, 246]]},
}

# ── check: from outside the front door you can walk into every room and up to every place a find stands ──────
# (a body needs ~8 px clear all round: Solids' body radius 6 plus its margin 2). A flood fill over a 4 px grid.
CLEAR = 9.0
STEP = 4
blockers = walls + furniture_solids + [r for sp in spots for r in sp.get("solid", [])]


def blocked(x, y):
    for bx, by, bw, bh in blockers:
        nx = min(max(x, bx), bx + bw)
        ny = min(max(y, by), by + bh)
        if (x - nx) ** 2 + (y - ny) ** 2 < CLEAR * CLEAR:
            return True
    return False


cells = {(gx, gy) for gx in range(-40, W + 41, STEP) for gy in range(-40, D + 41, STEP) if not blocked(gx, gy)}
start = (280, D + 32)
assert start in cells, "the doorstep is blocked"
seen = {start}
todo = [start]
while todo:
    cx, cy = todo.pop()
    for n in ((cx + STEP, cy), (cx - STEP, cy), (cx, cy + STEP), (cx, cy - STEP)):
        if n in cells and n not in seen:
            seen.add(n)
            todo.append(n)
for room in ROOMS:
    inside = [c for c in seen if room["x0"] < c[0] < room["x1"] and 8 < c[1] < D - 8]
    assert len(inside) > 200, "room %s can't be walked into (%d cells)" % (room["id"], len(inside))
for sx, sy in display_spots + curio_spots + [[205, 70]]:
    fx, fy = sx, sy + 8.0
    assert any((c[0] - fx) ** 2 + (c[1] - fy) ** 2 <= 26 * 26 for c in seen), "can't reach the find at %s" % [fx, fy]
# with every spot filled you can still walk up to each one's "Arrange", and to each seat (SeatDirector.REACH)
for sp in spots:
    lx, ly = sp["look"]
    assert any((c[0] - lx) ** 2 + (c[1] - ly) ** 2 <= 20 * 20 for c in seen), "can't reach the spot %s" % sp["id"]
    for st in sp.get("seats", []):
        sx, sy = st["at"]
        assert any((c[0] - sx) ** 2 + (c[1] - sy) ** 2 <= 30 * 30 for c in seen), "can't sit at %s %s" % (sp["id"], st["at"])
        assert not blocked(*st["off"]), "nowhere to get up to from %s %s" % (sp["id"], st["at"])
# the tank is bigger (and is examined from further off), so reaching its side is enough
assert any((c[0] - TANK[0]) ** 2 + (c[1] - TANK[1]) ** 2 <= 34 * 34 for c in seen), "can't reach the fish tank"

with open(TEMPLATE) as f:
    tpl = json.load(f)
tpl["base"]["chopping"] = False
tpl["house"] = house
with open(TEMPLATE, "w") as f:
    f.write(json.dumps(tpl, indent=1, ensure_ascii=False))
print("wrote the house into %s: %d display spots, %d curio spots, %d fixtures, %d places to furnish"
      % (TEMPLATE, len(display_spots), len(curio_spots), len(furniture), len(spots)))
