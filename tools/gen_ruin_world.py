#!/usr/bin/env python3
"""Lay out the Ruin: buried halls under a wooded hill, the companion-as-actor puzzle world.

Writes server/priv/world_seeds/the-ruin.json and its byte-identical test fixture gates-of-elyra/tests/world_fixtures/ruin.json.
The art it names is baked by gates-of-elyra/tools/gen_the_ruin.py (tools/pixelart/ruin_halls.py, ruin.py).

The story and the beats are docs/the-ruin-narrative-and-world.md; the living pieces (keeping the lamps, rubbings,
the Procession, the grove's light, the Warden's post, the Tally) are docs/worlds/the-ruin.md, whose words live in
tools/ruin_living.py (imported here). This script decides where everything is.

THE SHAPE. You arrive in a wood at the foot of a hill. A broken arch in the hill's face opens on a short way down
into an antechamber, and from there the halls run on under the hill. They are big rooms on a rough grid, walled in
thick masonry, with dark earth and roots where there are no rooms. The true path still turns at every junction:

    wood -> approach -> entrance (N) -> THRESHOLD -[slab]-> GALLERY (E) -> WARREN (N) -[the true gap]-> ROCKFALL (W)
    -> CISTERN (N) -[light]-> GROVE (W) -> PAIRED HALL (S) -[the great door]-> SANCTUM (W)

with the decoy spurs off the tempting wrong turns (sp_thr, sp_gal, sp_warn, sp_cis, sp_grv). Daylight only in the
wood, the Grove (its roof fell in) and the Sanctum beyond the great door.

HOW IT'S DRAWN. The whole layout is one grid of 16 px cells: each is a floor material or rock. StoneGround's shader
draws floors, the walls' south faces and their tops from it (the `stone` block, with a signed distance to the rock's
edge so edges are smooth). The strip of a wall's top that hangs over the floor north of it is written as
`buildings` (view "ruin_lip", no collision), so you can stand behind a wall and it fades. The rock's edges are written
as `fences` (invisible capsules: the collision, and the companion's routing). Everything upright (pillars, statues,
urns, heaps of fallen ceiling, the trees and ferns) is a tree kind or an upright prop; the ward doors fill their
passages and block with `collision_rect`.

Every prop keeps its id, label and lore; every ward its relationships. Deterministic (seeded). Run from the repo root:
    python3 tools/gen_ruin_world.py
"""
import base64
import json
import math
import os
import random
import re
import sys
import zlib

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ruin_living as living  # noqa: E402  (the words of the living pieces)

SEED_PATH = os.path.join(ROOT, "server", "priv", "world_seeds", "the-ruin.json")
FIXTURE_PATH = os.path.join(ROOT, "gates-of-elyra", "tests", "world_fixtures", "ruin.json")
WOOD_PATH = os.path.join(ROOT, "tools", "ruin_wood.json")

C = 16          # grid cell
H = 48          # a wall's height (its face band)
BODY = 8        # body radius + margin: how near a wall's edge a walker's centre can come
BOUNDS = ((-2400, -1568), (1952, 1824))
ORIGIN = (BOUNDS[0][0] - 64, BOUNDS[0][1] - 64)
GW = (BOUNDS[1][0] - BOUNDS[0][0] + 128) // C
GH = (BOUNDS[1][1] - BOUNDS[0][1] + 128) // C

# materials (StoneGround): rock kinds, then the floors in the atlas's order
MASONRY, HILL, FALLEN = 1, 2, 3   # rock: dressed walls, the hill's earth, a mound where the roof came down
FLAG, WORN, MOSSY, RUBBLE, GRASS, FOREST, PATH, HALL, SANCT = range(10, 19)

# Every prop the Ruin had before the redraw, by id: its words and what it is (positions are set by the layout).
PROP_TEXT = {
    'warren_decoy_2': {"type": "nook", "color": [0.46, 0.46, 0.44], "label": "a collapsed gap in the rubble", "tags": ["stone", "made"], "interactive": True},
    'warren_decoy_3': {"type": "nook", "color": [0.46, 0.46, 0.44], "label": "a collapsed gap in the rubble", "tags": ["stone", "made"], "interactive": True},
    'warren_nook_c': {"type": "nook", "color": [0.46, 0.46, 0.44], "label": "a collapsed gap in the rubble", "tags": ["stone", "made"], "interactive": True},
    'warren_decoy_5': {"type": "nook", "color": [0.46, 0.46, 0.44], "label": "a collapsed gap in the rubble", "tags": ["stone", "made"], "interactive": True},
    'threshold_slab': {"type": "slab", "color": [0.46, 0.48, 0.46], "label": "a heavy stone slab", "tags": ["stone", "made", "barrier"], "interactive": True},
    'cistern_gate': {"type": "slab", "color": [0.42, 0.44, 0.46], "label": "a sealed stone door", "tags": ["stone", "made", "barrier"], "interactive": True},
    'hall_door': {"type": "slab", "color": [0.46, 0.42, 0.5], "label": "the great door, built for two", "tags": ["stone", "made", "barrier"], "interactive": True},
    'thr_basin': {"type": "basin", "color": [0.58, 0.64, 0.62], "label": "a cracked stone basin", "tags": ["water", "still"]},
    'thr_log': {"type": "log", "color": [0.4, 0.38, 0.3], "label": "a moss-furred fallen beam", "tags": ["wood", "rest"]},
    'thr_flowers': {"type": "wildflowers", "color": [0.78, 0.62, 0.74], "label": "flowers in a cracked flagstone", "tags": ["flower", "fragrant"]},
    'thr_mushrooms': {"type": "mushrooms", "color": [0.74, 0.66, 0.4], "label": "pale mushrooms in the damp", "tags": ["fungus", "odd"]},
    'ruin_facade': {"type": "facade", "color": [0.46, 0.45, 0.48], "label": "a broken arch, half-swallowed by the wood", "tags": ["made", "stone"]},
    'descent_steps': {"type": "stairs", "color": [0.42, 0.42, 0.4], "label": "worn steps going down into the dark", "tags": ["made", "stone"]},
    'entrance_torch_l': {"type": "torch", "color": [1.0, 0.66, 0.3], "label": "a guttering torch", "tags": ["light", "made"]},
    'entrance_torch_r': {"type": "torch", "color": [1.0, 0.66, 0.3], "label": "a guttering torch", "tags": ["light", "made"]},
    'carving_1': {"type": "carving", "color": [0.58, 0.58, 0.56], "label": "a carving worn smooth: people and their companions, walking in side by side - and beneath, the words 'None pass alone.'", "tags": ["made", "story"]},
    'approach_pillar_a': {"type": "broken_pillar", "color": [0.52, 0.52, 0.48], "label": "a toppled pillar", "tags": ["made", "stone"]},
    'approach_pillar_b': {"type": "broken_pillar", "color": [0.52, 0.52, 0.48], "label": "a toppled pillar", "tags": ["made", "stone"]},
    'approach_roots_a': {"type": "roots", "color": [0.34, 0.4, 0.26], "label": "roots prying up the old flagstones", "tags": ["plant"]},
    'approach_rubble': {"type": "rubble_pile", "color": [0.5, 0.5, 0.46], "label": "a heap of fallen stone", "tags": ["stone", "made"]},
    'approach_carving': {"type": "carving", "color": [0.56, 0.56, 0.54], "label": "a fallen lintel, the carving almost gone: two figures, and between them a small shape - a companion at their heels.", "tags": ["made", "story"]},
    'approach_flowers': {"type": "wildflowers", "color": [0.78, 0.7, 0.86], "label": "wildflowers in the cracks", "tags": ["flower", "fragrant"]},
    'wood_log': {"type": "log", "color": [0.4, 0.36, 0.28], "label": "a mossy fallen log", "tags": ["wood", "rest"]},
    'wood_flowers_a': {"type": "wildflowers", "color": [0.92, 0.62, 0.4], "label": "a patch of wildflowers", "tags": ["flower", "fragrant"]},
    'wood_flowers_b': {"type": "wildflowers", "color": [0.7, 0.55, 0.85], "label": "a patch of wildflowers", "tags": ["flower", "fragrant"]},
    'wood_mushrooms': {"type": "mushrooms", "color": [0.86, 0.42, 0.34], "label": "a ring of mushrooms", "tags": ["fungus", "odd"]},
    'gal_carving_rite': {"type": "carving", "color": [0.58, 0.58, 0.56], "label": "a long relief: pairs and their companions walking this hall in procession, two by two - the Rite of Two.", "tags": ["made", "story"]},
    'gal_carving_hands': {"type": "carving", "color": [0.56, 0.56, 0.54], "label": "rows of carved companions, and worn-smooth places where a hundred hands once touched the stone.", "tags": ["made", "story"]},
    'gal_torch_a': {"type": "torch", "color": [1.0, 0.66, 0.3], "label": "a guttering torch", "tags": ["light", "made"]},
    'gal_torch_b': {"type": "torch", "color": [1.0, 0.66, 0.3], "label": "a guttering torch", "tags": ["light", "made"]},
    'gal_roots': {"type": "roots", "color": [0.34, 0.4, 0.26], "label": "roots breaking through the floor", "tags": ["plant"]},
    'warren_rubble': {"type": "rubble_pile", "color": [0.48, 0.48, 0.44], "label": "a heap of fallen ceiling", "tags": ["stone", "made"]},
    'rf_pile_0': {"type": "rubble_pile", "color": [0.48, 0.48, 0.44], "label": "a great heap of fallen ceiling", "tags": ["stone", "made"]},
    'rf_pile_1': {"type": "rubble_pile", "color": [0.48, 0.48, 0.44], "label": "a great heap of fallen ceiling", "tags": ["stone", "made"]},
    'rf_pile_2': {"type": "rubble_pile", "color": [0.48, 0.48, 0.44], "label": "a great heap of fallen ceiling", "tags": ["stone", "made"]},
    'rf_pile_3': {"type": "rubble_pile", "color": [0.48, 0.48, 0.44], "label": "a great heap of fallen ceiling", "tags": ["stone", "made"]},
    'rf_pile_4': {"type": "rubble_pile", "color": [0.48, 0.48, 0.44], "label": "a great heap of fallen ceiling", "tags": ["stone", "made"]},
    'rf_carving': {"type": "carving", "color": [0.54, 0.54, 0.5], "label": "a crude, late carving: fewer figures than before, and the lamps between them going dark, one by one.", "tags": ["made", "story"]},
    'rf_roots': {"type": "roots", "color": [0.34, 0.4, 0.26], "label": "roots groping down through the rubble", "tags": ["plant"]},
    'cistern_ember': {"type": "ember", "color": [0.95, 0.62, 0.3], "label": "a dead ember in a cracked bowl", "tags": ["light", "made"], "interactive": True},
    'cistern_brazier': {"type": "brazier", "color": [0.6, 0.58, 0.52], "label": "a cold, dark brazier", "tags": ["light", "made"], "interactive": True},
    'mural_l': {"type": "mural", "color": [0.56, 0.58, 0.6], "label": "a worn carving, lost in the dark", "tags": ["made", "story"], "interactive": True},
    'mural_r': {"type": "mural", "color": [0.56, 0.58, 0.6], "label": "a worn carving, lost in the dark", "tags": ["made", "story"], "interactive": True},
    'mural_gate': {"type": "mural", "color": [0.56, 0.58, 0.6], "label": "a worn carving above the door", "tags": ["made", "story"], "interactive": True},
    'grv_pool': {"type": "pool", "color": [0.2, 0.28, 0.3], "label": "a still, dark pool where the rain has gathered", "tags": ["water", "still"]},
    'grv_shaft': {"type": "light_shaft", "color": [0.86, 0.92, 0.78], "label": "a shaft of daylight, falling through the broken ceiling", "tags": ["light"]},
    'grv_roots_a': {"type": "roots", "color": [0.34, 0.4, 0.26], "label": "roots breaking through the floor", "tags": ["plant"]},
    'grv_flowers': {"type": "wildflowers", "color": [0.8, 0.84, 0.6], "label": "pale flowers, turned up to the fallen light", "tags": ["flower", "fragrant"]},
    'grv_mushrooms': {"type": "mushrooms", "color": [0.7, 0.6, 0.4], "label": "mushrooms in the damp", "tags": ["fungus", "odd"]},
    'grv_carving': {"type": "carving", "color": [0.5, 0.5, 0.48], "label": "the last carving: a single figure and one companion, small before a great door - and no one at their side.", "tags": ["made", "story"]},
    'hall_plate_a': {"type": "plate", "color": [0.6, 0.62, 0.64], "label": "a worn companion-plate", "tags": ["made", "stone"], "interactive": True},
    'hall_plate_b': {"type": "plate", "color": [0.6, 0.62, 0.64], "label": "a worn companion-plate", "tags": ["made", "stone"], "interactive": True},
    'hall_wedge': {"type": "wedge", "color": [0.54, 0.52, 0.48], "label": "a loose wedge of stone", "tags": ["made", "stone"], "interactive": True},
    'inner_glimmer': {"type": "crystal", "color": [0.62, 0.8, 0.82], "label": "a faint glimmer returning to the dark", "tags": ["shiny", "light"]},
    'sanctum_flowers': {"type": "wildflowers", "color": [0.74, 0.7, 0.86], "label": "flowers blooming where the light fell", "tags": ["flower", "fragrant"]},
    'sp_thr_rubble': {"type": "rubble_pile", "color": [0.48, 0.48, 0.44], "label": "a cell, its roof come down", "tags": ["stone", "made"]},
    'sp_thr_carving': {"type": "carving", "color": [0.5, 0.5, 0.5], "label": "scratched tally-marks, a long row of them - someone counted out their days here.", "tags": ["made", "story"]},
    'sp_thr_mush': {"type": "mushrooms", "color": [0.74, 0.66, 0.4], "label": "pale mushrooms in the dark", "tags": ["fungus", "odd"]},
    'sp_gal_carving': {"type": "carving", "color": [0.58, 0.56, 0.5], "label": "a shrine niche: a pair and their companions, hands raised - and a worn place where offerings were set.", "tags": ["made", "story"]},
    'sp_gal_basin': {"type": "basin", "color": [0.58, 0.64, 0.62], "label": "a dry offering bowl", "tags": ["water", "still"]},
    'sp_gal_flowers': {"type": "wildflowers", "color": [0.86, 0.7, 0.5], "label": "a few flowers, dried to paper, left here once", "tags": ["flower", "fragrant"]},
    'sp_warn_nook': {"type": "nook", "color": [0.46, 0.46, 0.44], "label": "a gap that only LOOKS like a way - packed solid behind", "tags": ["stone", "made"], "interactive": True},
    'sp_warn_rubble': {"type": "rubble_pile", "color": [0.48, 0.48, 0.44], "label": "rubble, packed tight", "tags": ["stone", "made"]},
    'sp_warn_roots': {"type": "roots", "color": [0.34, 0.4, 0.26], "label": "roots, filling what was once a passage", "tags": ["plant"]},
    'sp_cis_mural': {"type": "mural", "color": [0.56, 0.58, 0.6], "label": "a niche sealed with a single stone, a name worn off the lintel", "tags": ["made", "story"], "interactive": True},
    'sp_cis_torch': {"type": "torch", "color": [0.6, 0.5, 0.4], "label": "a sconce, long cold", "tags": ["made"]},
    'sp_cis_mush': {"type": "mushrooms", "color": [0.7, 0.6, 0.4], "label": "mushrooms in the damp", "tags": ["fungus", "odd"]},
    'sp_grv_pool': {"type": "pool", "color": [0.18, 0.24, 0.28], "label": "black water, going nowhere", "tags": ["water", "still"]},
    'sp_grv_carving': {"type": "carving", "color": [0.46, 0.5, 0.5], "label": "a carving gone half under the water: figures walking on, into the dark.", "tags": ["made", "story"]},
    'sp_grv_roots': {"type": "roots", "color": [0.34, 0.4, 0.26], "label": "roots trailing into the flood", "tags": ["plant"]},
}
COMMENT = "THE RUIN - a companion-as-actor puzzle world, built as a 2D MAZE. The true path turns every junction (N,E,N,W,N,W,S,W - it descends SOUTH onto the Hall of Two) and 'north' dead-ends at the Threshold and Warren, so you can't beeline; the breadth is in decoy spurs off the tempting wrong turns. Four pair-operated WARDS (server-authoritative, shared): THRESHOLD slab (a buried plate the search uncovers), WARREN nook (the true gap among four the nose finds), CISTERN light (kindle the ember, carry the mote to the brazier), HALL OF TWO (two plates at once). See docs/the-ruin-narrative-and-world.md."
REGIONS_COMMENT = "Named AREAS for discovery + the per-region descent GLOOM. Gloom rises by PROGRESSION (not by y, since the path turns): wood->approach->entrance->threshold->gallery->warren->rockfall->cistern, then the GROVE lifts it (a daylight shaft) before paired_hall darkens for the climax; sanctum brightens (the waking). The cistern darkens further while its light-ward is unlit."
BORDER_COMMENT = "A dense jittered ring of old trees crowding the whole bounds, so the ruin sits in a wood and the open ground around it is sealed."
RUIN_COMMENT = "The pair-operated WARDS, server-authoritative. A ward links found+occupied -> open (latched). Coordinates re-placed for the maze; ids/relationships unchanged."
PORTALS_COMMENT = "ruin_entry stands beside where you arrive (south, in the wood) and is the way back to the Vale's Gateway; ruin_exit, in the sanctum beyond the great door, leads there too."
SECRET_COMMENT = "This world's one SECRET (docs/home-world-and-secrets-design.md, W-1). 'reveal' says how it becomes findable (see SecretDirector / Server.SecretReveal); the server honours a claim only here, within 'radius' of 'position', and only once the reveal's condition holds."
WARDS = [{"id": "threshold_gate", "slab_id": "threshold_slab", "plate": [180, 300], "uncover_radius": 130, "occupy_radius": 34, "latch": True, "hint": "The slab won't budge. Maybe your companion can find what works it - try sending it to look."}, {"id": "warren_passage", "slab_id": "warren_nook_c", "plate": [340, -56], "uncover_radius": 44, "occupy_radius": 40, "latch": True, "decoys": [[340, -168], [340, -112], [340, 0]], "hint": "Four gaps in the rubble, all alike - you can't tell which goes through. Your companion's nose can. Send it to look, and trust where it leads."}, {"id": "cistern_light", "slab_id": "cistern_gate", "plate": [0, -440], "occupy_radius": 40, "latch": True, "source": [-180, -560], "source_id": "cistern_ember", "brazier_id": "cistern_brazier", "region": "cistern", "murals": ["mural_l", "mural_r", "mural_gate"], "hint": "Pitch dark, and the door is sealed. Nothing here moves - but the brazier is cold and the ember is dead. This place needs LIGHT. Wake the ember, then send your companion to carry it."}, {"id": "paired_hall", "slab_id": "hall_door", "plates": ["a", "b"], "latch": True, "occupy_radius": 44, "region": "paired_hall", "plate_a": [-780, -40], "plate_b": [-580, -40], "plate_a_id": "hall_plate_a", "plate_b_id": "hall_plate_b", "wedge_id": "hall_wedge", "wedge_forms": ["wolf"], "hint": "This hall was built for TWO - two plates, and the great door yields only while BOTH bear weight at once. With a friend, a companion to each. Alone, jam the loose wedge onto one plate (examine it beside that plate) to hold it, then send your companion to stand the other."}]
SECRET = {"id": "warden_lantern", "position": [-955.0, -150.0], "radius": 120.0, "prop": {"type": "warden_lantern", "color": [0.42, 0.38, 0.34], "label": "the last Warden's lantern", "tags": ["light", "made", "old"]}, "lore": "The last Warden's lantern, lit again, warm in front of the open door.", "reveal": {"type": "ward_open", "ward": "paired_hall", "locked_lore": "An old iron lantern on a stone post, facing the great door. It's dark, and long cold. Someone kept it lit here for a very long time, waiting for a door that never opened for them.", "lit_line": "You cup your hands around the old wick and it catches. The lantern glows again, warm, in front of the open door."}, "found_line": "The last Warden kept this lantern lit, alone, before a door they could never pass. Now it's lit again, and the door stands open.", "home_line": "Something has changed at home.", "qualities": ["old", "warm"], "keepsake": {"id": "kept_lantern", "type": "kept_lantern", "color": [0.42, 0.38, 0.34], "label": "the last Warden's lantern", "line": "The Warden's lantern, still lit. Your companion settles beside it in the evenings, as if keeping it company.", "temperament": {"curiosity": 0.45, "energy": 0.3, "clinginess": 0.8}}}
PORTALS = [{"id": "ruin_entry", "type": "portal", "position": [140, 1060], "color": [0.66, 0.72, 0.62], "label": "the way back out", "target_world": "11111111-1111-1111-1111-111111111111", "target_portal": "vale_gateway", "arrival_offset": [0, -60]}, {"id": "ruin_exit", "type": "portal", "position": [-1360, -40], "color": [0.74, 0.66, 0.96], "label": "a shimmering portal", "target_world": "11111111-1111-1111-1111-111111111111", "target_portal": "vale_gateway"}]
ATMOSPHERE = {"day_tint": [1.0, 0.98, 0.86], "vignette": {"strength": 0.52, "color": [0.04, 0.06, 0.05]}, "wind": {"strength": 1.4, "speed": 0.8}, "ground_noise": {"contrast": 0.18, "tint": [0.24, 0.34, 0.24]}, "pollen": {"amount": 18, "color": [0.8, 0.92, 0.8]}, "glow": {"pulse_speed": 1.0}}
MUSIC = {"track": "res://assets/music/the-ruin.ogg", "volume_db": -22}
WORLD_ID = "the-ruin"



# ============================================================================================== the grid
grid = [[MASONRY] * GW for _ in range(GH)]
outdoor = [[False] * GW for _ in range(GH)]


def cell_of(x, y):
    return int((x - ORIGIN[0]) // C), int((y - ORIGIN[1]) // C)


def centre(i, j):
    return ORIGIN[0] + i * C + C / 2, ORIGIN[1] + j * C + C / 2


def _hash(ix, iy, s):
    h = (ix * 374761393 + iy * 668265263 + s * 2147483647) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return (h ^ (h >> 16)) / 0xFFFFFFFF


def vnoise(x, y, scale, s=0):
    fx, fy = x / scale, y / scale
    ix, iy = math.floor(fx), math.floor(fy)
    tx, ty = fx - ix, fy - iy
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    a, b = _hash(ix, iy, s), _hash(ix + 1, iy, s)
    c, d = _hash(ix, iy + 1, s), _hash(ix + 1, iy + 1, s)
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


def smooth(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def carve(rect, mat, rough=0.0, seed=0, keep=()):
    """Floor every cell whose centre is inside `rect` (x0, y0, x1, y1). `rough` > 0 eats the rect's edges back by up
    to that many px with noise (a natural, fallen edge), except within `keep` rects (passages stay true)."""
    x0, y0, x1, y1 = rect
    for j in range(GH):
        for i in range(GW):
            x, y = centre(i, j)
            if not (x0 < x < x1 and y0 < y < y1):
                continue
            if rough > 0 and not any(k[0] - 24 < x < k[2] + 24 and k[1] - 24 < y < k[3] + 24 for k in keep):
                inset = min(x - x0, x1 - x, y - y0, y1 - y)
                if inset < rough * vnoise(x, y, 44, seed) + 2:
                    continue
            grid[j][i] = mat


def paint(rect, mat, fn=None):
    """Re-floor cells already floor inside `rect` (a material patch), where fn(x, y) says so."""
    x0, y0, x1, y1 = rect
    for j in range(GH):
        for i in range(GW):
            x, y = centre(i, j)
            if x0 < x < x1 and y0 < y < y1 and grid[j][i] >= 10 and (fn is None or fn(x, y)):
                grid[j][i] = mat


def fill_rock(rect):
    x0, y0, x1, y1 = rect
    for j in range(GH):
        for i in range(GW):
            x, y = centre(i, j)
            if x0 < x < x1 and y0 < y < y1:
                grid[j][i] = MASONRY


def blob(cx, cy, r, mat=FALLEN, seed=0):
    """A mound of fallen roof (or a floor patch, if mat is a floor)."""
    for j in range(GH):
        for i in range(GW):
            x, y = centre(i, j)
            rr = r * (0.75 + 0.5 * vnoise(x, y, 30, seed))
            if (x - cx) ** 2 + (y - cy) ** 2 < rr * rr:
                if mat < 10 or grid[j][i] >= 10:
                    grid[j][i] = mat


def is_floor(x, y):
    i, j = cell_of(x, y)
    return 0 <= i < GW and 0 <= j < GH and grid[j][i] >= 10


# ============================================================================================== the rooms
ROOMS = {
    "threshold":   (-448, 192, 448, 768),
    "gallery":     (512, 192, 1440, 768),
    "warren":      (512, -432, 1440, 128),
    "rockfall":    (-448, -432, 448, 128),
    "cistern":     (-448, -1088, 448, -496),
    "grove":       (-1440, -1088, -512, -496),
    "paired_hall": (-1440, -432, -512, 128),
    "sanctum":     (-2272, -432, -1504, 128),
    "sp_thr":      (-896, 352, -512, 656),
    "sp_gal":      (1504, 336, 1856, 624),
    "sp_warn":     (768, -800, 1184, -496),
    "sp_cis":      (-224, -1440, 224, -1152),
    "sp_grv":      (-1856, -960, -1504, -640),
    "entrance":    (-256, 848, 256, 1088),
}
# passages through the walls: (x0, y0, x1, y1)
DOOR_THRESHOLD = (448, 416, 512, 512)          # threshold -> gallery: the slab
NOOKS = [(448, -384, 512, -304), (448, -240, 512, -160), (448, -96, 512, -16), (448, 48, 512, 128)]
TRUE_NOOK = 2                                  # the third gap from the north is the one that goes through
DOOR_CISTERN = (-512, -768, -448, -672)        # cistern -> grove: the sealed door
DOOR_HALL = (-1504, -224, -1440, -128)         # paired hall -> sanctum: the great door
OPEN = [
    (-80, 768, 80, 848),          # antechamber -> threshold
    (-96, 1088, 96, 1180),        # the way in, under the arch
    (1136, 128, 1264, 192),       # gallery -> warren
    (-128, -496, 16, -432),       # rockfall -> cistern
    (-1120, -496, -992, -432),    # grove -> paired hall
    (-512, 448, -448, 544),       # threshold -> sp_thr
    (1440, 416, 1504, 512),       # gallery -> sp_gal
    (912, -496, 1024, -432),      # warren -> sp_warn
    (-64, -1152, 64, -1088),      # cistern -> sp_cis
    (-1504, -848, -1440, -752),   # grove -> sp_grv
]
DOORS = [DOOR_THRESHOLD, DOOR_CISTERN, DOOR_HALL] + NOOKS
ALL_PASSAGES = OPEN + DOORS


def front_y(x):
    """The hill's front, where the halls' earth meets the wood: deep in front of the way in, rising either side."""
    return 1168 - 260 * smooth(360, 1150, abs(x)) + (vnoise(x, 0, 90, 7) - 0.5) * 40


# the wood and the approach: everything south of the hill's front
for j in range(GH):
    for i in range(GW):
        x, y = centre(i, j)
        if y > front_y(x):
            grid[j][i] = FOREST
            outdoor[j][i] = True

for name, r in ROOMS.items():
    if name == "rockfall":
        carve(r, RUBBLE, rough=40, seed=3, keep=NOOKS + [OPEN[3], (100, r[1], 300, r[1] + 40)])
    elif name in ("grove",):
        carve(r, GRASS, rough=34, seed=5, keep=[DOOR_CISTERN, OPEN[4], OPEN[9], (-960, r[1], -500, r[1] + 40)])
    elif name in ("sp_warn", "sp_thr"):
        carve(r, RUBBLE, rough=30, seed=9 + len(name), keep=[OPEN[7], OPEN[5], (r[0], r[1], r[2], r[1] + 40)])
    elif name == "sp_grv":
        carve(r, MOSSY, rough=26, seed=11, keep=[OPEN[9], (r[0], r[1], r[2], r[1] + 40)])
    else:
        carve(r, FLAG)
for p in ALL_PASSAGES:
    carve(p, WORN)

# the approach: a clearing in the wood in front of the arch, and the path up to it
for j in range(GH):
    for i in range(GW):
        x, y = centre(i, j)
        if outdoor[j][i]:
            d = math.hypot(x / 1.5, (y - 1300) * 1.0)
            if d < 300 + 60 * vnoise(x, y, 60, 2):
                grid[j][i] = GRASS
            if abs(x - 14 * math.sin(y / 70.0)) < 30 + 10 * vnoise(x, y, 30, 4) and y > 1150:
                grid[j][i] = PATH

# ---- each room's floor
paint(ROOMS["entrance"], WORN)
paint(ROOMS["entrance"], RUBBLE, lambda x, y: vnoise(x, y, 60, 21) > 0.62)
paint(ROOMS["entrance"], MOSSY, lambda x, y: y > 1020 and vnoise(x, y, 40, 22) > 0.4)
paint(OPEN[1], MOSSY)
paint(ROOMS["threshold"], WORN, lambda x, y: vnoise(x, y, 120, 23) > 0.45)
paint(ROOMS["threshold"], MOSSY, lambda x, y: vnoise(x, y, 90, 24) > 0.66 or (y > 680 and vnoise(x, y, 50, 25) > 0.45))
paint(ROOMS["gallery"], WORN, lambda x, y: vnoise(x, y, 140, 26) > 0.6 and not (380 < y < 580))
paint(ROOMS["gallery"], MOSSY, lambda x, y: vnoise(x, y, 70, 27) > 0.74)
paint(ROOMS["warren"], WORN)
paint(ROOMS["warren"], RUBBLE, lambda x, y: vnoise(x, y, 70, 28) > 0.45)
paint(ROOMS["rockfall"], WORN, lambda x, y: vnoise(x, y, 90, 29) > 0.6)
paint(ROOMS["cistern"], WORN, lambda x, y: vnoise(x, y, 100, 30) > 0.62)
paint(ROOMS["grove"], MOSSY, lambda x, y: vnoise(x, y, 110, 31) > 0.5)
paint(ROOMS["grove"], FOREST, lambda x, y: vnoise(x, y, 80, 32) > 0.7)
paint(ROOMS["paired_hall"], HALL, lambda x, y: -1392 < x < -560 and -384 < y < 80)
paint(ROOMS["paired_hall"], RUBBLE, lambda x, y: vnoise(x, y, 44, 33) > 0.8)
paint(ROOMS["sanctum"], SANCT)
paint(ROOMS["sanctum"], GRASS, lambda x, y: vnoise(x, y, 70, 34) > 0.64)
paint(ROOMS["sanctum"], MOSSY, lambda x, y: 0.56 < vnoise(x, y, 70, 34) <= 0.64)
paint(ROOMS["sp_gal"], WORN)
paint(ROOMS["sp_cis"], WORN)
paint(ROOMS["sp_cis"], MOSSY, lambda x, y: vnoise(x, y, 50, 35) > 0.6)

# ---- shaping: pilasters along the north walls of the built halls, outcrops where the roof came down
PILASTERS = {
    "threshold": [-352, -112, 112, 352],
    "gallery": [608, 896, 1104, 1360],
    "cistern": [-352, -128, 128, 352],
    "paired_hall": [-1376, -1184, -912, -704],
    "sanctum": [-2176, -2048, -1920, -1792],
}
for room, xs in PILASTERS.items():
    top = ROOMS[room][1]
    for x in xs:
        fill_rock((x - 16, top - 8, x + 16, top + 16))
blob(820, -190, 64, seed=41)
blob(1250, -250, 54, seed=42)
blob(-1380, -1030, 70, seed=43)      # the grove's fallen corner
blob(-560, -1050, 50, seed=44)


# ============================================================================================== the props
props = []


def prop(pid, pos, **kw):
    base = dict(PROP_TEXT[pid]) if pid in PROP_TEXT else {}
    lore = base.pop("lore", None)
    p = {"id": pid}
    p.update(base)
    p["position"] = [pos[0], pos[1]]
    p.update(kw)
    if lore is not None:
        p["lore"] = lore
    props.append(p)
    return p


def wall_y(room):
    """The floor line at the foot of a room's north wall."""
    return ROOMS[room][1]


def on_wall(room, x, dy=12):
    """A point just in front of a room's north wall (where a carving, a torch or a mural is examined from)."""
    return (x, wall_y(room) + dy)


def rect_of(r):
    return [r[0], r[1], r[2] - r[0], r[3] - r[1]]


# -- the wood and the approach
prop("wood_log", (196, 1560), upright=True)
prop("wood_flowers_a", (-150, 1500), upright=True)
prop("wood_flowers_b", (124, 1618), upright=True)
prop("wood_mushrooms", (-236, 1584), upright=True)
prop("approach_pillar_a", (168, 1300), upright=True, solid=True, collision_radius=16)
prop("approach_pillar_b", (-196, 1352), upright=True, solid=True, collision_radius=16)
prop("approach_roots_a", (-118, 1236))
prop("approach_rubble", (236, 1352), upright=True, solid=True, collision_radius=20)
prop("approach_carving", (-232, 1262), upright=True)
prop("approach_flowers", (64, 1324), upright=True)
prop("ruin_facade", (0, 1184), upright=True)
prop("descent_steps", (0, 1124))
# -- the antechamber
prop("entrance_torch_l", on_wall("entrance", -124))
prop("entrance_torch_r", on_wall("entrance", 124))
prop("carving_1", on_wall("entrance", 200))
# -- the Threshold
PLATE_THRESHOLD = (224, 352)
prop("thr_log", (318, 318), upright=True)
prop("thr_basin", (-300, 640), upright=True)
prop("thr_flowers", (176, 656), upright=True)
prop("thr_mushrooms", (-392, 290), upright=True)
prop("threshold_slab", ((DOOR_THRESHOLD[0] + DOOR_THRESHOLD[2]) / 2, (DOOR_THRESHOLD[1] + DOOR_THRESHOLD[3]) / 2),
     solid=True, wall="v", collision_rect=rect_of(DOOR_THRESHOLD), look="threshold")
# -- the Gallery of Two
prop("gal_carving_hands", on_wall("gallery", 560))
prop("gal_torch_a", on_wall("gallery", 800))
prop("gal_torch_b", on_wall("gallery", 1056))
prop("gal_carving_rite", on_wall("gallery", 1400))
prop("gal_roots", (1352, 712))
# -- the Warren: four gaps alike in its west wall
NOOK_IDS = ["warren_decoy_2", "warren_decoy_3", "warren_nook_c", "warren_decoy_5"]   # north to south
for pid, r in zip(NOOK_IDS, NOOKS):
    prop(pid, ((r[0] + r[2]) / 2, (r[1] + r[3]) / 2), solid=True, wall="v", collision_rect=rect_of(r), interactive=True)
prop("warren_rubble", (1104, -64), upright=True, solid=True, collision_radius=26)
# -- the Rockfall
RF = [((-236, -118), 60), ((214, -262), 62), ((-64, 36), 50), ((214, -24), 46), ((-300, -316), 42)]
for k, (pos, r) in enumerate(RF):
    prop("rf_pile_%d" % k, pos, type="rubble_heap", upright=True, solid=True, collision_radius=r)
prop("rf_carving", on_wall("rockfall", 256))
prop("rf_roots", (-388, 44))
# -- the Cistern
BRAZIER = (0, -768)
EMBER = (-256, -928)
prop("cistern_ember", EMBER)
prop("cistern_brazier", BRAZIER)
prop("mural_l", on_wall("cistern", -224))
prop("mural_r", on_wall("cistern", 224))
prop("mural_gate", on_wall("cistern", -400))
prop("cistern_gate", ((DOOR_CISTERN[0] + DOOR_CISTERN[2]) / 2, (DOOR_CISTERN[1] + DOOR_CISTERN[3]) / 2),
     solid=True, wall="v", collision_rect=rect_of(DOOR_CISTERN), look="cistern")
# -- the Sunken Grove
POOL = (-976, -800)
prop("grv_pool", POOL, collision_radius=84)
prop("grv_shaft", POOL)
prop("grv_roots_a", (-664, -652))
prop("grv_flowers", (-704, -572), upright=True)
prop("grv_mushrooms", (-1262, -566), upright=True)
prop("grv_carving", on_wall("grove", -616))
# -- the Paired Hall
PLATE_A, PLATE_B, WEDGE = (-1120, -128), (-832, -128), (-1120, -16)
prop("hall_plate_a", PLATE_A)
prop("hall_plate_b", PLATE_B)
prop("hall_wedge", WEDGE)
prop("hall_door", ((DOOR_HALL[0] + DOOR_HALL[2]) / 2, (DOOR_HALL[1] + DOOR_HALL[3]) / 2),
     solid=True, wall="v", collision_rect=rect_of(DOOR_HALL), look="hall")
# -- the Sanctum
prop("inner_glimmer", (-1760, -96), upright=True)
prop("sanctum_flowers", (-2112, -40), upright=True)
# -- the spurs
prop("sp_thr_rubble", (-760, 560), upright=True)
prop("sp_thr_carving", on_wall("sp_thr", -800))
prop("sp_thr_mush", (-640, 608), upright=True)
prop("sp_gal_carving", on_wall("sp_gal", 1680))
prop("sp_gal_basin", (1680, 486), upright=True)
prop("sp_gal_flowers", (1584, 440), upright=True)
prop("sp_warn_nook", on_wall("sp_warn", 976, 4), wall="h")
prop("sp_warn_rubble", (856, -700), upright=True)
prop("sp_warn_roots", (1104, -596))
prop("sp_cis_mural", on_wall("sp_cis", 0))
prop("sp_cis_torch", on_wall("sp_cis", -124), cold=True)
prop("sp_cis_mush", (124, -1200), upright=True)
prop("sp_grv_pool", (-1688, -786))
prop("sp_grv_carving", on_wall("sp_grv", -1696))
prop("sp_grv_roots", (-1566, -700))
# a still pool's collision is its own (sp_grv's black water was never a wall)
for p in props:
    if p["id"] == "grv_pool":
        p["solid"] = True

# ============================================================================================== the living pieces
STAND = 40
SC_DY = -28     # a sconce's anchor above the floor line: its sprite (drawn 10 below) sits on the wall's face


def sconce(sid, room, x, glint=None):
    return {"id": sid, "at": [x, wall_y(room) + SC_DY], "face": [0, 1], "region": room,
            **({"glint": list(glint)} if glint else {})}


SCONCES = [
    sconce("ru_sc_thr", "threshold", -224),
    sconce("ru_sc_sp_thr", "sp_thr", -672),
    sconce("ru_sc_gal_sw", "gallery", 688),
    sconce("ru_sc_gal_ne", "gallery", 1312),
    sconce("ru_sc_gal_n", "gallery", 960),
    sconce("ru_sc_sp_gal", "sp_gal", 1584),
    sconce("ru_sc_warren", "warren", 1232),
    sconce("ru_sc_sp_warn", "sp_warn", 1104),
    sconce("ru_sc_rock", "rockfall", 176),
    sconce("ru_sc_cis_w", "cistern", -304),
    sconce("ru_sc_cis_e", "cistern", 304),
    sconce("ru_sc_sp_cis", "sp_cis", 128),
    sconce("ru_sc_grove", "grove", -864, (-930, -760)),
    sconce("ru_sc_sp_grv", "sp_grv", -1600, (-1670, -772)),
    sconce("ru_sc_hall", "paired_hall", -1296),
    sconce("ru_sc_hall_n", "paired_hall", -736),
    sconce("ru_sc_sanctum", "sanctum", -1856),
]
TORCH_STAND = 44
FIRE = {
    "range": 820, "route_max": 2600, "arrive": 22,
    "torches": [{"id": t, "stand": [x, y + TORCH_STAND - 12]} for t, (x, y) in
                [("entrance_torch_l", on_wall("entrance", -124)), ("entrance_torch_r", on_wall("entrance", 124)),
                 ("gal_torch_a", on_wall("gallery", 800)), ("gal_torch_b", on_wall("gallery", 1056))]],
    "brazier": {"id": "cistern_brazier", "ward": "cistern_light", "stand": [BRAZIER[0], BRAZIER[1] + 30]},
}

CHARCOAL = [(-30, -748), (30, -746), (-86, 904), (86, 906), (840, 250), (1016, 252), (-716, 590), (-84, -1380)]
PICKUPS = [{"id": "ru_charcoal_%d" % i, "kind": "ru_charcoal", "position": [x, y], "regrow_seconds": 300}
           for i, (x, y) in enumerate(CHARCOAL)]

LANES = (456, 504)
COLS = [[x, y] for y in (380, 590) for x in (656, 816, 976, 1136, 1296)]
PROCESSION = dict(living.PROCESSION, rect=[576, 392, 1392, 568], lanes=list(LANES), from_x=592, to_x=1352,
                  end_x=1324, columns=COLS)

GROVE = dict(living.GROVE, center=list(POOL),
             places=[[-610, -1030], [-760, -640], [-976, -600], [-1180, -650], [-1210, -900], [-850, -1010]])
SEATS = [
    {"id": "ru_grove_seat_a", "at": [-842, -724], "face": [-0.9, -0.44], "off": [-826, -712]},
    {"id": "ru_grove_seat_b", "at": [-1110, -706], "face": [0.76, -0.65], "off": [-1126, -694]},
    {"id": "ru_tally_bench", "at": [-1984, -302], "face": [0, -1], "off": [-1984, -282]},
]
WARDEN = (-1384, -176)
LANTERN = dict(living.LANTERN, foot=[WARDEN[0], WARDEN[1] + 26])
TALLY = dict(living.TALLY, at=[-1984, -360])

RU_LIFE = {
    "sconces": SCONCES, "stand": STAND, "fire": FIRE, "burn_s": 10800, "low_s": 600, "reach": 64,
    "server_reach": 360, "coins": 4,
    "gloom": {"per": 0.035, "cap": 0.14},
    "notice": {"every_s": 7.0, "near": 150, "fire_near": 360, "chance": [0.2, 0.6], "again_s": 90},
    "carvings": living.CARVINGS, "rubbing": {"seconds": 3.2, "reach": 60, "light_r": 160},
    "procession": PROCESSION, "grove": GROVE, "lantern": LANTERN, "tally": TALLY, "lines": living.LINES,
}

# ============================================================================================== the wards
wards = json.loads(json.dumps(WARDS))
for w in wards:
    if w["id"] == "threshold_gate":
        w["plate"] = list(PLATE_THRESHOLD)
    elif w["id"] == "warren_passage":
        r = NOOKS[TRUE_NOOK]
        w["plate"] = [(r[0] + r[2]) / 2, (r[1] + r[3]) / 2]
        w["decoys"] = [[(n[0] + n[2]) / 2, (n[1] + n[3]) / 2] for k, n in enumerate(NOOKS) if k != TRUE_NOOK]
        w["uncover_radius"] = 58
        w["occupy_radius"] = 54
    elif w["id"] == "cistern_light":
        w["plate"] = list(BRAZIER)
        w["source"] = list(EMBER)
    elif w["id"] == "paired_hall":
        w["plate_a"], w["plate_b"] = list(PLATE_A), list(PLATE_B)

secret = json.loads(json.dumps(SECRET))
secret["position"] = [float(WARDEN[0]), float(WARDEN[1])]

portals = json.loads(json.dumps(PORTALS))
portals[0]["position"] = [140, 1460]
portals[1]["position"] = [-1984, -112]

# regions: each room's floor (walls and passages count toward the room they lead into), for the gloom and the names
GLOOM = {"wood": 0.0, "approach": 0.12, "entrance": 0.45, "threshold": 0.42, "gallery": 0.46, "warren": 0.5,
         "rockfall": 0.55, "cistern": 0.55, "grove": 0.3, "paired_hall": 0.6, "sanctum": 0.2, "sp_thr": 0.42,
         "sp_gal": 0.46, "sp_warn": 0.52, "sp_cis": 0.6, "sp_grv": 0.35}
regions = [
    {"id": "wood", "min": [-1200, 1400], "max": [1200, 1824], "gloom": 0.0},
    {"id": "approach", "min": [-700, 1150], "max": [700, 1400], "gloom": 0.12},
]
for name, r in ROOMS.items():
    g = 32
    regions.append({"id": name, "min": [r[0] - g, r[1] - g], "max": [r[2] + g, r[3] + g], "gloom": GLOOM[name]})
regions[2:] = sorted(regions[2:], key=lambda rg: list(ROOMS).index(rg["id"]))

# ============================================================================================== upright things
WOOD = json.load(open(WOOD_PATH))      # the trees and undergrowth it shares with the old pixel-art Vale
vart = WOOD["entities"]
vrad = WOOD["kind_radius"]
trees = []
kind_r = {}


def kept_clear():
    pts = [(x, y, 46) for (x, y) in [PLATE_THRESHOLD, BRAZIER, EMBER, PLATE_A, PLATE_B, WEDGE, WARDEN,
                                      tuple(TALLY["at"]), tuple(portals[0]["position"]), tuple(portals[1]["position"])]]
    for s in SCONCES:
        pts.append((s["at"][0], s["at"][1] + STAND, 34))
    for p in props:
        pts.append((p["position"][0], p["position"][1], 30 + p.get("collision_radius", 0)))
    for s in SEATS:
        pts.append((s["at"][0], s["at"][1], 30))
    for pl in GROVE["places"]:
        pts.append((pl[0], pl[1], 40))
    for c in CHARCOAL:
        pts.append((c[0], c[1], 20))
    return pts


CLEAR = None


def free(x, y, r):
    for (px, py, pr) in CLEAR:
        if (x - px) ** 2 + (y - py) ** 2 < (r + pr) ** 2:
            return False
    for p in ALL_PASSAGES:
        if p[0] - 40 - r < x < p[2] + 40 + r and p[1] - 40 - r < y < p[3] + 40 + r:
            return False
    if PROCESSION["rect"][0] - 10 < x < PROCESSION["rect"][2] + 10 and PROCESSION["rect"][1] < y < PROCESSION["rect"][3]:
        return False
    for t in trees:
        if (x - t[0]) ** 2 + (y - t[1]) ** 2 < (r + kind_r.get(t[2], 6) + 6) ** 2:
            return False
    return True


def room_clear(x, y, r):
    """Inside floor, at least r from any rock (sampled)."""
    for a in range(8):
        ang = a / 8 * math.tau
        if not is_floor(x + math.cos(ang) * r, y + math.sin(ang) * r):
            return False
    return is_floor(x, y)


def place(kind, x, y, r=0):
    trees.append([round(x), round(y), kind])
    kind_r.setdefault(kind, r)


rng = random.Random(1717)
# the gallery's colonnade
for (x, y) in COLS:
    place("ru_pillar", x, y, 13)
# the paired hall: a statue of a pair and their companion either side of the way in from the grove, broken pillars
place("ru_statue", -1196, -380, 16)
place("ru_statue", -916, -380, 16)
for (x, y) in [(-1380, 80), (-580, 80), (-1380, -360), (-580, -360)]:
    place("ru_pillar_broken", x, y, 13)
# the threshold: broken pillars in its corners, the sanctum whole ones round the portal
for (x, y) in [(-392, 712), (392, 712), (-392, 250)]:
    place("ru_pillar_broken", x, y, 13)
for (x, y) in [(-2136, -248), (-1832, -248), (-2136, 40), (-1832, 40)]:
    place("ru_pillar", x, y, 13)
# urns along the cistern and the sanctum
for (x, y) in [(-400, -540), (400, -540), (-400, -1040), (400, -1040), (-2228, -380), (-1548, -380)]:
    place("ru_urn", x, y, 8)

CLEAR = kept_clear()

# heaps of fallen ceiling along the walls of the broken rooms
for room, n in [("rockfall", 10), ("warren", 9), ("entrance", 3), ("sp_warn", 4), ("sp_thr", 3), ("threshold", 3),
                ("grove", 4), ("sp_cis", 2), ("gallery", 3)]:
    r = ROOMS[room]
    tries = 0
    while n > 0 and tries < 600:
        tries += 1
        x, y = rng.uniform(r[0] + 20, r[2] - 20), rng.uniform(r[1] + 20, r[3] - 20)
        near_wall = not room_clear(x, y, 40) and room_clear(x, y, 14)
        if near_wall and free(x, y, 16):
            place("ru_rubble", x, y, 14)
            n -= 1

# the great falls: whole blocks of the vault, heaps where a stretch of it came in, a ceiling slab face up, a column
# fallen into its drums, a length of wall on its back. The big heaps keep to the walls; blocks, drums and slabs lie
# out on the floor too. Each sits in a spill of grit (the floor turns to rubble round it) with a few loose stones.
# Nothing between the wedge and its plate (the drag's line) and nothing in the way of a puzzle or a living piece.
CLEAR.append(((WEDGE[0] + PLATE_A[0]) / 2, (WEDGE[1] + PLATE_A[1]) / 2, 40))
BIG = {"ru_heap": 50, "ru_wallfall": 44, "ru_slab": 42, "ru_drums": 34, "ru_block": 22}
FALLS = [("rockfall", ["ru_heap", "ru_block", "ru_block", "ru_drums", "ru_slab", "ru_heap", "ru_block", "ru_heap", "ru_drums"]),
         ("warren", ["ru_heap", "ru_heap", "ru_block", "ru_slab", "ru_block", "ru_wallfall", "ru_block", "ru_wallfall", "ru_heap"]),
         ("threshold", ["ru_heap", "ru_wallfall", "ru_block", "ru_drums", "ru_heap", "ru_block", "ru_slab", "ru_block"]),
         ("gallery", ["ru_heap", "ru_drums", "ru_block", "ru_slab", "ru_heap", "ru_block", "ru_wallfall", "ru_block", "ru_heap"]),
         ("entrance", ["ru_heap", "ru_block"]),
         ("cistern", ["ru_heap", "ru_wallfall", "ru_block", "ru_block", "ru_heap"]),
         ("grove", ["ru_heap", "ru_slab", "ru_wallfall", "ru_block", "ru_drums", "ru_block"]),
         ("paired_hall", ["ru_heap", "ru_wallfall", "ru_block", "ru_heap", "ru_block"]),
         ("sp_thr", ["ru_heap", "ru_block"]), ("sp_gal", ["ru_block", "ru_heap"]), ("sp_warn", ["ru_heap", "ru_block"]),
         ("sp_cis", ["ru_block", "ru_heap"]), ("sp_grv", ["ru_drums", "ru_block"])]
falls = []
for room, kinds in FALLS:
    r = ROOMS[room]
    for kind in kinds:
        rr = BIG[kind]
        wall = kind in ("ru_heap", "ru_wallfall")
        for tries in range(800):
            x, y = rng.uniform(r[0] + rr, r[2] - rr), rng.uniform(r[1] + rr, r[3] - rr)
            if not room_clear(x, y, rr + 6):
                continue
            if wall and room_clear(x, y, rr + 40):
                continue      # a heap lies against a wall, where the vault came down
            if not free(x, y, rr + 10) or any(math.hypot(x - fx, y - fy) < rr + fr + 30 for (fx, fy, fr) in falls):
                continue
            place(kind, x, y, rr)
            falls.append((x, y, rr))
            for k in range(rng.randint(2, 4)):     # loose stones that came down with it
                a_ = rng.uniform(0, math.tau)
                d_ = rr + rng.uniform(14, 30)
                sx, sy = x + math.cos(a_) * d_, y + math.sin(a_) * d_ * 0.7
                if room_clear(sx, sy, 16) and free(sx, sy, 16):
                    place("ru_rubble", sx, sy, 14)
            break
# the floor round each fall is grit and broken paving (only plain flagstone turns; the halls' own floors stay)
for (fx, fy, fr) in falls:
    for j in range(GH):
        for i in range(GW):
            cx_, cy_ = centre(i, j)
            d = math.hypot(cx_ - fx, (cy_ - fy) * 1.3)
            if d < fr + 26 + vnoise(cx_, cy_, 30, 61) * 24 and grid[j][i] in (FLAG, WORN, MOSSY):
                grid[j][i] = RUBBLE

# overgrowth: ferns, grass and mushrooms in the damp corners and where the light comes in
GREEN = {"threshold": 10, "entrance": 6, "gallery": 6, "warren": 5, "rockfall": 8, "cistern": 4, "grove": 40,
         "paired_hall": 3, "sanctum": 22, "sp_thr": 4, "sp_gal": 3, "sp_warn": 4, "sp_cis": 3, "sp_grv": 10}
for room, n in GREEN.items():
    r = ROOMS[room]
    tries = 0
    while n > 0 and tries < 1500:
        tries += 1
        x, y = rng.uniform(r[0] + 10, r[2] - 10), rng.uniform(r[1] + 10, r[3] - 10)
        if not room_clear(x, y, 10):
            continue
        sunny = room in ("grove", "sanctum")
        if not sunny and room_clear(x, y, 36):
            continue     # in the dark halls, only where the walls keep it damp
        kind = rng.choice(["vale_fern_a", "vale_fern_b", "vale_fern_c", "vale_grass_a", "vale_grass_b"] +
                          (["vale_grass_c", "vale_bluebells", "vale_foxglove", "vale_bush_a"] if sunny else
                           ["vale_mushrooms_tan"]))
        rr = vrad.get(kind, 0)
        if free(x, y, max(8, rr)):
            place(kind, x, y, rr)
            n -= 1

# the grove's trees, standing where the roof fell
for (x, y, k) in [(-1330, -980, "vale_oak"), (-620, -980, "vale_birch"), (-1350, -560, "vale_beech"),
                  (-600, -560, "vale_hawthorn"), (-1180, -1020, "vale_birch")]:
    if free(x, y, 14):
        place(k, x, y, vrad.get(k, 9))

# the wood: big trees outside the clearing and off the path (none over the halls: that's the dark earth they're cut in)
def in_clearing(x, y):
    return math.hypot(x / 1.5, y - 1300) < 330 or (abs(x) < 70 and y > 1140)


def outdoor_at(x, y):
    i, j = cell_of(x, y)
    return 0 <= i < GW and 0 <= j < GH and outdoor[j][i]


SPECIES = ["vale_oak", "vale_oak", "vale_beech", "vale_beech", "vale_birch", "vale_fir", "vale_hawthorn"]
pts = []
for k in range(9000):
    x, y = rng.uniform(BOUNDS[0][0], BOUNDS[1][0]), rng.uniform(600, BOUNDS[1][1] + 40)
    fy = front_y(x)
    if y > fy + 20:
        if in_clearing(x, y) or abs(x - 140) < 60 and abs(y - 1460) < 60:
            continue
        sp = 74 if vnoise(x, y, 260, 51) > 0.45 else 110
    else:
        continue
    if all((x - a) ** 2 + (y - b) ** 2 > sp * sp for (a, b) in pts):
        pts.append((x, y))
for (x, y) in pts:
    kind = SPECIES[int(_hash(int(x), int(y), 3) * len(SPECIES))]
    if _hash(int(x), int(y), 9) < 0.06:
        kind = "great_oak"
    place(kind, x, y, vrad.get(kind, 9))
# the wood's floor: bushes, ferns, stones and flowers between the trees, thinner in the clearing
for k in range(2600):
    x, y = rng.uniform(BOUNDS[0][0], BOUNDS[1][0]), rng.uniform(800, BOUNDS[1][1])
    if not outdoor_at(x, y) or (abs(x) < 70 and y > 1140):
        continue
    if in_clearing(x, y) and rng.random() < 0.75:
        continue
    kind = rng.choice(["vale_fern_a", "vale_fern_b", "vale_fern_c", "vale_grass_a", "vale_grass_b", "vale_grass_c",
                       "vale_bush_a", "vale_bush_b", "vale_bluebells", "vale_foxglove", "vale_rock_a",
                       "vale_mushrooms_red", "vale_daisies"])
    rr = vrad.get(kind, 0)
    if free(x, y, max(10, rr)):
        place(kind, x, y, rr)

# ============================================================================================== walls: lips + fences
def rock(i, j):
    return not (0 <= i < GW and 0 <= j < GH) or grid[j][i] < 10


# rock kind: the hill's earth where the nearest floor is outdoors or the hill's top lies over it, masonry elsewhere
HILL_TOP = 150
from collections import deque
lab = [[0] * GW for _ in range(GH)]
q = deque()
for j in range(GH):
    for i in range(GW):
        if grid[j][i] >= 10:
            lab[j][i] = 2 if outdoor[j][i] else 1
            q.append((i, j))
while q:
    i, j = q.popleft()
    for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        a, b = i + di, j + dj
        if 0 <= a < GW and 0 <= b < GH and lab[b][a] == 0:
            lab[b][a] = lab[j][i]
            q.append((a, b))
for j in range(GH):
    for i in range(GW):
        if grid[j][i] < 10 and grid[j][i] != FALLEN:
            # the hill's grassy top runs back over the front halls, so the wood on it has earth to stand in
            x, y = centre(i, j)
            over = y > front_y(x) - HILL_TOP + (vnoise(x, y, 70, 61) - 0.5) * 80
            grid[j][i] = HILL if (lab[j][i] == 2 or over) else MASONRY

# fences: one capsule along every straight run of rock edge, 8 px inside the rock with radius 8
fences = []


def run_segments(cells, fixed, horizontal, inset):
    """cells: sorted indices along a line; emit merged runs."""
    if not cells:
        return
    start = prev = cells[0]
    for c in cells[1:] + [None]:
        if c is not None and c == prev + 1:
            prev = c
            continue
        a, b = ORIGIN[0 if horizontal else 1] + start * C + 8, ORIGIN[0 if horizontal else 1] + (prev + 1) * C - 8
        if horizontal:
            fences.append({"from": [a, fixed + inset], "to": [b, fixed + inset], "thickness": 16})
        else:
            fences.append({"from": [fixed + inset, a], "to": [fixed + inset, b], "thickness": 16})
        if c is not None:
            start = prev = c


for j in range(GH - 1):
    y = ORIGIN[1] + (j + 1) * C
    run_segments([i for i in range(GW) if grid[j][i] >= 10 and rock(i, j + 1)], y, True, 8)
    run_segments([i for i in range(GW) if rock(i, j) and grid[j + 1][i] >= 10], y, True, -8)
for i in range(GW - 1):
    x = ORIGIN[0] + (i + 1) * C
    run_segments([j for j in range(GH) if grid[j][i] >= 10 and rock(i + 1, j)], x, False, 8)
    run_segments([j for j in range(GH) if rock(i, j) and grid[j][i + 1] >= 10], x, False, -8)

# lips: the floor within a wall's height north of a rock edge, grouped by that edge's row, in pieces up to 192 px
lips = []
for j in range(1, GH):
    edge_y = ORIGIN[1] + j * C
    cols = [i for i in range(GW) if rock(i, j) and not rock(i, j - 1)]
    if not cols:
        continue
    start = prev = cols[0]
    for c in cols[1:] + [None]:
        if c is not None and c == prev + 1 and (c - start) < 12:
            prev = c
            continue
        x0 = ORIGIN[0] + start * C - 4
        x1 = ORIGIN[0] + (prev + 1) * C + 4
        lips.append({"id": "lip_%d_%d" % (start, j), "view": "ruin_lip", "rect": [x0, edge_y - H - 2, x1 - x0, H + 2],
                     "solid_rects": []})
        if c is not None:
            start = prev = c

# the stone block: materials and the signed distance to the rock's edge
INF = 10 ** 9
dist_in = [[0.0 if grid[j][i] >= 10 else INF for i in range(GW)] for j in range(GH)]
dist_out = [[0.0 if grid[j][i] < 10 else INF for i in range(GW)] for j in range(GH)]


def chamfer(d):
    s2 = math.sqrt(2)
    for j in range(GH):
        row = d[j]
        up = d[j - 1] if j else None
        for i in range(GW):
            v = row[i]
            if v == 0:
                continue
            if i:
                v = min(v, row[i - 1] + 1)
            if up:
                v = min(v, up[i] + 1)
                if i:
                    v = min(v, up[i - 1] + s2)
                if i < GW - 1:
                    v = min(v, up[i + 1] + s2)
            row[i] = v
    for j in range(GH - 1, -1, -1):
        row = d[j]
        dn = d[j + 1] if j < GH - 1 else None
        for i in range(GW - 1, -1, -1):
            v = row[i]
            if v == 0:
                continue
            if i < GW - 1:
                v = min(v, row[i + 1] + 1)
            if dn:
                v = min(v, dn[i] + 1)
                if i < GW - 1:
                    v = min(v, dn[i + 1] + s2)
                if i:
                    v = min(v, dn[i - 1] + s2)
            row[i] = v


chamfer(dist_in)
chamfer(dist_out)
SDF_UNIT = 2
mats = bytearray()
sdf = bytearray()
for j in range(GH):
    for i in range(GW):
        mats.append(grid[j][i])
        d = (dist_in[j][i] - 0.5) * C if grid[j][i] < 10 else -(dist_out[j][i] - 0.5) * C
        sdf.append(max(0, min(255, int(round(128 + d / SDF_UNIT)))))
STONE = {"cell": C, "origin": list(ORIGIN), "w": GW, "h": GH, "sdf_unit": SDF_UNIT, "wall_h": H,
         "mats": base64.b64encode(zlib.compress(bytes(mats), 9)).decode(),
         "sdf": base64.b64encode(zlib.compress(bytes(sdf), 9)).decode()}

# ============================================================================================== art
RU_KINDS = {
    "ru_pillar": {"render": "sprite", "foot": 4, "sprite": "res://assets/sprites/ru_pillar.png", "shadow": 13, "sway": 0, "ground_shade": 0},
    "ru_pillar_broken": {"render": "sprite", "foot": 4, "sprite": "res://assets/sprites/ru_pillar_broken.png", "shadow": 13, "sway": 0, "ground_shade": 0},
    "ru_statue": {"render": "sprite", "foot": 4, "sprite": "res://assets/sprites/ru_statue.png", "shadow": 15, "sway": 0, "ground_shade": 0},
    "ru_urn": {"render": "sprite", "foot": 4, "sprite": "res://assets/sprites/ru_urn.png", "shadow": 8, "sway": 0, "ground_shade": 0},
    "ru_rubble": {"variants": [{"sprite": "res://assets/sprites/ru_rubble_a.png"},
                               {"sprite": "res://assets/sprites/ru_rubble_b.png"},
                               {"sprite": "res://assets/sprites/ru_rubble_c.png"}],
                  "render": "sprite", "foot": 4, "shadow": 14, "sway": 0, "ground_shade": 0},
    "ru_block": {"variants": [{"sprite": "res://assets/sprites/ru_block_a.png"},
                              {"sprite": "res://assets/sprites/ru_block_b.png"}],
                 "render": "sprite", "foot": 4, "shadow": 26, "sway": 0, "ground_shade": 0},
    "ru_heap": {"variants": [{"sprite": "res://assets/sprites/ru_heap_a.png"},
                             {"sprite": "res://assets/sprites/ru_heap_b.png"}],
                "render": "sprite", "foot": 4, "shadow": 58, "sway": 0, "ground_shade": 0},
    "ru_slab": {"render": "sprite", "foot": 4, "sprite": "res://assets/sprites/ru_slab.png", "shadow": 52, "sway": 0, "ground_shade": 0},
    "ru_drums": {"render": "sprite", "foot": 4, "sprite": "res://assets/sprites/ru_drums.png", "shadow": 42, "sway": 0, "ground_shade": 0},
    "ru_wallfall": {"render": "sprite", "foot": 4, "sprite": "res://assets/sprites/ru_wallfall.png", "shadow": 54, "sway": 0, "ground_shade": 0},
}
used = sorted({t[2] for t in trees})
entities = {
    "ground": {"render": "stone", "atlas": "res://assets/sprites/ru_halls.png", "tile": 128},
    "props": {"render": "sprite", "prefix": "res://assets/sprites/ru_prop_", "unseen": ["light_shaft"],
              "types": ["roots", "stairs", "mushrooms", "wildflowers", "basin", "log", "rubble_pile", "rubble_heap",
                        "broken_pillar", "crystal", "facade", "carving"]},
    "ruin_art": {"pieces": "res://assets/sprites/ru_pieces.png", "index": "res://data/ru_pieces.json"},
}
for k in used:
    if k in RU_KINDS:
        entities[k] = RU_KINDS[k]
    else:
        e = dict(vart[k])
        entities[k] = e
ART = {"daycycle": {"enabled": False}, "entities": entities}
for k in used:
    kind_r[k] = kind_r.get(k, 0)

def check(spec):
    """Everything a player or a companion must stand by can be reached from where you arrive, every ward open."""
    import numpy as np
    cell = 8
    (x0, y0), (x1, y1) = BOUNDS
    w, h = (x1 - x0) // cell + 1, (y1 - y0) // cell + 1
    ys, xs = np.mgrid[0:h, 0:w]
    px, py = x0 + xs * cell + 0.0, y0 + ys * cell + 0.0
    blocked = np.zeros((h, w), dtype=bool)

    def seg(ax, ay, bx, by, r):
        i0, i1 = max(0, int((min(ax, bx) - r - x0) // cell)), min(w, int((max(ax, bx) + r - x0) // cell) + 2)
        j0, j1 = max(0, int((min(ay, by) - r - y0) // cell)), min(h, int((max(ay, by) + r - y0) // cell) + 2)
        if i0 >= i1 or j0 >= j1:
            return
        sx, sy = px[j0:j1, i0:i1], py[j0:j1, i0:i1]
        dx, dy = bx - ax, by - ay
        L = dx * dx + dy * dy
        t = np.clip(((sx - ax) * dx + (sy - ay) * dy) / L, 0, 1) if L > 0 else 0
        d2 = (sx - ax - t * dx) ** 2 + (sy - ay - t * dy) ** 2
        blocked[j0:j1, i0:i1] |= d2 < r * r

    for f in spec["fences"]:
        seg(f["from"][0], f["from"][1], f["to"][0], f["to"][1], f["thickness"] / 2 + BODY - 1)
    ward_slabs = {wd["slab_id"] for wd in spec["ruin"]["wards"]}
    for p in spec["props"]:
        if not p.get("solid") or p["id"] in ward_slabs:
            continue
        if "collision_rect" in p:
            rx, ry, rw, rh = p["collision_rect"]
            seg(rx + 10, ry + 10, rx + rw - 10, ry + 10, 10 + BODY)
            seg(rx + 10, ry + rh - 10, rx + rw - 10, ry + rh - 10, 10 + BODY)
            seg(rx + 10, ry + 10, rx + 10, ry + rh - 10, 10 + BODY)
            continue
        r = p.get("collision_radius", 12) + BODY
        seg(p["position"][0], p["position"][1], p["position"][0], p["position"][1], r)
    radii = spec["collision"]["kind_radius"]
    for t in spec["trees"]:
        r = radii.get(t[2], spec["collision"]["tree_radius"])
        if r > 0:
            seg(t[0], t[1], t[0], t[1], r + BODY)
    sx, sy = spec["player_spawn"]
    si, sj = (sx - x0) // cell, (sy - y0) // cell
    assert not blocked[sj, si], "you arrive inside something"
    seen = np.zeros((h, w), dtype=bool)
    seen[sj, si] = True
    stack = [(si, sj)]
    while stack:
        i, j = stack.pop()
        for a, b in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
            if 0 <= a < w and 0 <= b < h and not seen[b, a] and not blocked[b, a]:
                seen[b, a] = True
                stack.append((a, b))

    def reach(x, y, r=10):
        for j in range(int((y - r - y0) // cell), int((y + r - y0) // cell) + 1):
            for i in range(int((x - r - x0) // cell), int((x + r - x0) // cell) + 1):
                if 0 <= i < w and 0 <= j < h and seen[j, i]:
                    return True
        return False

    bad = []
    life = spec["ru_life"]
    for s in life["sconces"]:
        if not reach(s["at"][0] + s["face"][0] * STAND, s["at"][1] + s["face"][1] * STAND, 12):
            bad.append("sconce " + s["id"])
    for t in life["fire"]["torches"]:
        if not reach(*t["stand"]):
            bad.append("torch " + t["id"])
    if not reach(*life["fire"]["brazier"]["stand"]):
        bad.append("brazier")
    for p in spec["pickups"]:
        if not reach(*p["position"]):
            bad.append("pickup " + p["id"])
    for s in spec["seats"]:
        if not reach(*s["at"], r=8) or not reach(*s["off"], r=8):
            bad.append("seat " + s["id"])
    g = life["grove"]
    for i, p in enumerate(g["places"]):
        if not reach(p[0] + g["lily_off"][0], p[1] + g["lily_off"][1], r=14):
            bad.append("grove place %d" % i)
    byid = {p["id"]: p for p in spec["props"]}
    for c in life["carvings"]:
        x, y = byid[c["id"]]["position"]
        if not reach(x, y, r=life["rubbing"]["reach"] - 8):
            bad.append("carving " + c["id"])
    pr = life["procession"]
    for lane in pr["lanes"]:
        for x in range(pr["from_x"], pr["to_x"] + 1, pr["step"]):
            if not reach(x, lane, r=8):
                bad.append("flagstone %d,%d" % (x, lane))
    if not reach(*life["lantern"]["foot"], r=24):
        bad.append("lantern")
    if not reach(*life["tally"]["at"], r=life["tally"]["reach"] - 10):
        bad.append("tally")
    for wd in spec["ruin"]["wards"]:
        for key in ("plate", "source", "plate_a", "plate_b"):
            if key in wd and not reach(*wd[key], r=wd.get("occupy_radius", 34) - 4):
                bad.append("ward %s %s" % (wd["id"], key))
        for dcy in wd.get("decoys", []):
            if not reach(*dcy, r=wd["occupy_radius"] - 4):
                bad.append("decoy %s" % dcy)
    if not reach(*byid["hall_wedge"]["position"], r=30):
        bad.append("wedge")
    for p in spec["portals"]:
        if not reach(*p["position"], r=30):
            bad.append("portal " + p["id"])
    for p in spec["props"]:
        if p.get("interactive") or p["type"] in ("carving", "mural", "torch"):
            if not reach(*p["position"], r=56):
                bad.append("prop " + p["id"])
    if not reach(*spec["secret"]["position"], r=60):
        bad.append("secret")
    assert not bad, "out of reach: %s" % bad
    ids = {s["id"] for s in life["sconces"]}
    for c in life["carvings"]:
        for rule in c["lit_by"]:
            if rule.startswith("sconce:"):
                assert rule[7:] in ids, rule
    print("reach: everything can be got to (%d cells walkable)" % int(seen.sum()))


spec = {
    "_comment": COMMENT,
    "world_id": WORLD_ID,
    "_regions_comment": REGIONS_COMMENT,
    "regions": regions,
    "bounds": {"min": list(BOUNDS[0]), "max": list(BOUNDS[1])},
    "music": MUSIC,
    "_chopping_comment": "The Ruin's trees stand in its painted picture (LitHalls), which can't lose one or shake one, so none of the three works here (Server.Harvest, Server.Plants).",
    "chopping": False,
    "shaking": False,
    "tapping": False,
    "collision": {"tree_radius": 9, "great_tree_radius": 16, "pond_blocks": True, "body_radius": 6, "margin": 2,
                  "kind_radius": {k: kind_r[k] for k in used}},
    "ground_color": [0.16, 0.15, 0.14],
    "atmosphere": ATMOSPHERE,
    "player_spawn": [0, 1520],
    "companion_spawn": [44, 1540],
    "_stone_comment": "The halls as a grid (StoneGround, assets/ru_stone.gdshader): materials and the signed distance to "
                      "the rock's edge, zlib'd. Written by tools/gen_ruin_world.py; don't hand-edit.",
    "stone": STONE,
    "_walls_comment": "The rock's edges as invisible capsules (collision and routing), and the strips of wall-top that "
                      "hang over the floor north of each wall (RuinLipView, sorted with whoever stands behind them).",
    "fences": fences,
    "buildings": lips,
    "trees": sorted(trees, key=lambda t: (t[1], t[0])),
    "props": props,
    "_ruin_comment": RUIN_COMMENT,
    "ruin": {"wards": wards},
    "_portals_comment": PORTALS_COMMENT,
    "portals": portals,
    "_secret_comment": SECRET_COMMENT,
    "secret": secret,
    "_ru_living_comment": living.HEADER,
    "items": living.ITEMS,
    "pickups": PICKUPS,
    "seats": SEATS,
    "sit_lines": living.SIT_LINES,
    "art": ART,
    "ru_life": RU_LIFE,
}


def compact_json(obj):
    text = json.dumps(obj, indent=1, ensure_ascii=False)
    flat = re.compile(r"\[\s*((?:-?[\d.eE+-]+|\"[^\"\n]*\")(?:,\s*(?:-?[\d.eE+-]+|\"[^\"\n]*\"))*)\s*\]")
    text = flat.sub(lambda m: "[" + ", ".join(x.strip() for x in m.group(1).split(",")) + "]", text)
    return text + "\n"


if __name__ == "__main__":
    check(spec)
    text = compact_json(spec)
    for path in (SEED_PATH, FIXTURE_PATH):
        with open(path, "w") as f:
            f.write(text)
        print("wrote", os.path.relpath(path, ROOT), len(text), "bytes")
    print("grid %dx%d, fences %d, lips %d, trees %d, props %d" % (GW, GH, len(fences), len(lips), len(trees), len(props)))
