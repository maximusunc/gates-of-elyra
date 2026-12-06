"""KEEPING THE SANCTUARY (docs/worlds/the-ruin.md): the blocks this script writes into the Ruin's hand-written seed.

The Ruin has no generator: server/priv/world_seeds/the-ruin.json is hand-authored, with a byte-identical test fixture at
gates-of-elyra/tests/world_fixtures/ruin.json. This script leaves every byte of both alone except a run of top-level keys
appended after `secret`, starting at `_ru_living_comment`: `items`, `pickups`, `seats`,
    `sit_lines`, `art` and `ru_life`. Re-running cuts that run out and writes it again, so it is idempotent.

Finding the Ruin is the start; coming back is becoming its Wardens. You keep the place the last Warden could not keep
alone, and it remembers being kept:
  * KEEPING THE LAMPS (`ru_life.sconces`, `fire`): cold sconces on the walls; your companion carries them a flame from
    the nearest fire. Lit for everyone for three hours (Server.Worlds.Ruin over Server.Lamps).
  * RUBBINGS (`ru_life.carvings`, `rubbing`; charcoal `pickups`): a lit carving, a stick of charcoal, and a closer line.
  * THE PROCESSION (`ru_life.procession`): two lanes of flagstones down the Gallery of Two, walked abreast.
  * THE LIGHT IN THE GROVE (`ru_life.grove`): the shaft of daylight moves round the pool; lilies open under it.
  * THE WARDEN'S POST AND THE TALLY (`ru_life.lantern`, `tally`): lilies at the lantern; the door's count on a stone.
Read by gates-of-elyra/scripts/presentation/mechanics/worlds/the-ruin.gd and server/lib/server/worlds/ruin.ex.

Also checks, by flood fill over the seed's own solids (every ward open), that everything a player or a companion must
stand by can be reached from where you arrive.

Run from anywhere:  python3 tools/ruin_living.py
"""
import json
import math
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SEED = os.path.join(ROOT, "server", "priv", "world_seeds", "the-ruin.json")
FIXTURE = os.path.join(ROOT, "gates-of-elyra", "tests", "world_fixtures", "ruin.json")
MARK = '\t"_ru_living_comment"'

ITEMS = [
    {"id": 1360, "key": "ru_charcoal", "name": "Stick of Charcoal", "category": "material",
     "color": [0.22, 0.2, 0.22], "pickup": "a stick of charcoal"},
    {"id": 1361, "key": "ru_rubbing", "name": "Carving Rubbing", "category": "trinket",
     "color": [0.9, 0.86, 0.76], "sell": 1},
    {"id": 1362, "key": "ru_grove_lily", "name": "Grove-Lily", "category": "trinket",
     "color": [0.95, 0.95, 0.86]},
]

# Charcoal lies by the old fire places: the cold brazier's corners, the torches' ends, the collapsed cell, the cold sconce.
CHARCOAL = [(-26, -420), (26, -418), (-58, 738), (56, 740), (536, 490), (716, 318), (-452, 436), (-78, -768)]
PICKUPS = [{"id": "ru_charcoal_%d" % i, "kind": "ru_charcoal", "position": [x, y], "regrow_seconds": 300}
           for i, (x, y) in enumerate(CHARCOAL)]

# ── keeping the lamps ────────────────────────────────────────────────────────────────────────────────────
# Each sconce stands in a wall, in the gap between two of its stones; `face` points into the room it lights (the
# companion delivers the flame from there), `region` is the room whose gloom it eases, `glint` a point on still water
# that catches its flame.
SCONCES = [
    ("ru_sc_thr", (-200, 600), (0, -1), "threshold", None),
    ("ru_sc_sp_thr", (-572, 280), (0, 1), "sp_thr", None),
    ("ru_sc_gal_sw", (416, 600), (0, -1), "gallery", None),
    ("ru_sc_gal_ne", (1020, 252), (-1, 0), "gallery", None),
    ("ru_sc_gal_n", (864, 160), (0, 1), "gallery", None),
    ("ru_sc_sp_gal", (1216, 280), (0, 1), "sp_gal", None),
    ("ru_sc_warren", (912, -280), (0, 1), "warren", None),
    ("ru_sc_sp_warn", (820, -436), (-1, 0), "sp_warn", None),
    ("ru_sc_rock", (304, 160), (0, -1), "rockfall", None),
    ("ru_sc_cis_w", (-208, -720), (0, 1), "cistern", None),
    ("ru_sc_cis_e", (340, -524), (-1, 0), "cistern", None),
    ("ru_sc_sp_cis", (-140, -876), (1, 0), "sp_cis", None),
    ("ru_sc_grove", (-712, -720), (0, 1), "grove", (-737, -640)),
    ("ru_sc_sp_grv", (-1252, -600), (0, 1), "sp_grv", (-1222, -578)),
    ("ru_sc_hall", (-824, 160), (0, -1), "paired_hall", None),
    ("ru_sc_hall_n", (-544, -280), (0, 1), "paired_hall", None),
    ("ru_sc_sanctum", (-1168, 160), (0, -1), "sanctum", None),
]
STAND = 30   # how far in front of a sconce the companion stands to hand it the flame

FIRE = {
    "range": 640, "route_max": 1900, "arrive": 22,
    # the fires that always burn (their props), and where the companion stands to take a mote from each
    "torches": [{"id": "entrance_torch_l", "stand": [-60, 742]}, {"id": "entrance_torch_r", "stand": [60, 742]},
                {"id": "gal_torch_a", "stand": [700, 326]}, {"id": "gal_torch_b", "stand": [520, 496]}],
    # the Cistern's brazier burns once its ward is open
    "brazier": {"id": "cistern_brazier", "ward": "cistern_light", "stand": [0, -412]},
}

# ── rubbings ─────────────────────────────────────────────────────────────────────────────────────────────
# `lit_by`: any of "torch" (a torch always burns by it), "day" (out in the wood's daylight), "sconce:<id>",
# "ward:<ward id>" (the Cistern's brazier), "grove:<n>" (the moving light resting at place n), "rite" (the
# Procession's bloom, for a minute). `read`: what it shows when lit (default: its label). `close`: the line your
# fingers find, once you have its rubbing.
CARVINGS = [
    {"id": "carving_1", "lit_by": ["torch"],
     "close": "Under the paper the words are deeper than they look, cut and cut again, as if someone kept them sharp long after the others stopped coming."},
    {"id": "approach_carving", "lit_by": ["day"],
     "close": "The paper finds what your eyes missed: the companion's tail is curled round one figure's ankle, and the other figure's hand rests on its head."},
    {"id": "gal_carving_rite", "lit_by": ["sconce:ru_sc_gal_ne", "rite"],
     "close": "Rubbed, the procession runs on past the edge of the stone: two small figures hurrying to catch up, and the last pair turned round to wait for them."},
    {"id": "gal_carving_hands", "lit_by": ["torch"],
     "close": "The worn places are all on the carved companions' heads. People touched them as they passed, the way you touch your own companion's head without thinking."},
    {"id": "rf_carving", "lit_by": ["sconce:ru_sc_rock"],
     "close": "One hand cut this, slowly, with a blunt tool. The last lamp in the row isn't dark yet. Whoever carved it stopped before it went out."},
    {"id": "grv_carving", "lit_by": ["grove:0"],
     "close": "In the daylight the paper finds a lantern at the figure's feet, and the companion's head turned up toward it. They were keeping it lit."},
    {"id": "sp_thr_carving", "lit_by": ["sconce:ru_sc_sp_thr"],
     "close": "The marks go in twos, not ones. Two for every day: one for the person, one for the companion, waiting together."},
    {"id": "sp_gal_carving", "lit_by": ["sconce:ru_sc_sp_gal"],
     "close": "In the worn place, fainter than the rest, someone has scratched a flower. Then another beside it. Then a third, and the scratches stop."},
    {"id": "sp_grv_carving", "lit_by": ["sconce:ru_sc_sp_grv"],
     "close": "Under the waterline the figures are still walking. The bottom of your paper comes away wet, but you have them: they're carrying lights."},
    {"id": "mural_l", "lit_by": ["ward:cistern_light"],
     "read": "Two figures and their companions, standing before a great door, side by side.",
     "close": "Each figure has a hand on the door, and each companion a paw on a stone at its foot. Four of them, and only then does it open."},
    {"id": "mural_r", "lit_by": ["ward:cistern_light"],
     "read": "The same door, open, light pouring out of it, and the two pairs walking in together.",
     "close": "Inside the open door, cut very small, a row of lamps, and every one of them lit."},
    {"id": "mural_gate", "lit_by": ["ward:cistern_light"],
     "read": "Over the door, a lamp held up between two hands.",
     "close": "The two hands holding up the lamp aren't the same. One of them is a paw."},
    {"id": "sp_cis_mural", "lit_by": ["sconce:ru_sc_sp_cis"],
     "read": "A niche sealed with a single stone. A name was cut on the lintel once, and has worn away.",
     "close": "The name is gone, but the paper finds what was cut beneath it: a small lantern, and one word. Kept."},
]

# ── the procession ───────────────────────────────────────────────────────────────────────────────────────
PROCESSION = {
    "rect": [400, 330, 980, 470],        # the colonnade's floor, west to east
    "lanes": [376, 424], "from_x": 404, "to_x": 964, "step": 40,
    "abreast": 44, "gap": [22, 96], "speed": 14, "end_x": 936,
    "columns": [[470, 300], [470, 500], [560, 540], [860, 300], [860, 500], [760, 540]],
    "carving": "gal_carving_rite", "rite_s": 60, "glow_s": 7.0, "behind": 30,
}

# ── the grove ────────────────────────────────────────────────────────────────────────────────────────────
GROVE = {
    "center": [-760, -560], "period_s": 1440, "rest_s": 180, "salt_s": 0,
    # place 0 is the last Warden's carving; the light goes round the pool from there
    "places": [[-430, -626], [-620, -450], [-760, -420], [-900, -470], [-910, -620], [-640, -660]],
    "lily_off": [0, 10], "reach": 46, "patch": 34, "grace_s": 6,
}
SEATS = [
    {"id": "ru_grove_seat_a", "at": [-666, -508], "face": [-0.9, -0.44], "off": [-650, -496]},
    {"id": "ru_grove_seat_b", "at": [-842, -486], "face": [0.76, -0.65], "off": [-858, -474]},
    {"id": "ru_tally_bench", "at": [-1360, -196], "face": [0, -1], "off": [-1360, -176]},
]
SIT_LINES = [
    "You sit on the fallen stone. The light comes down through the broken roof onto the water.",
    "You sit a while. Somewhere above, the wood is in full sun.",
    "You sit and look at the tally. Two by two, all the way along.",
]

LANTERN = {"max": 9, "fade_s": 86400, "reach": 80, "foot": [-955, -124]}
TALLY = {"at": [-1360, -250], "reach": 70, "old": 48}

LINES = {
    "sconce": "a cold sconce", "sconce_lit": "a sconce, burning", "send": "Send the flame",
    "far": "Walk up to the sconce to ask for the flame.",
    "none": "No flame burns near enough to carry from. Light the way from a torch, one sconce at a time.",
    "busy": "Your companion is already carrying a flame.",
    "go": "Your companion pads off to fetch a flame from %s.",
    "took": "It takes up a mote of flame and carries it back, very carefully.",
    "lit": "The sconce catches. It will burn a long while, for anyone who comes after.",
    "topped": "It burns up bright again. You've kept it a while longer.",
    "called": "Your companion lets the mote go. It winks out, harmless.",
    "lost": "Your companion can't find a way through with the flame. It lets it go.",
    "refused": "The flame went out on the way. Try again from nearer a fire.",
    "burning": "A sconce, burning steady. Someone has been keeping it.",
    "low": "It's burning low. Another flame would keep it.",
    "kept": "Someone has been here. The sconces are lit.",
    "notice": "Your companion looks from the cold sconce to the flame beside it, and back to you.",
    "paid": "The first flame you've carried today. %d coins.",
    "dark": "Too dark to make out the lines. A flame on the wall nearby would show them.",
    "dark_grove": "The daylight isn't on it just now. It moves round the pool: wait for it.",
    "dark_mural": "Lost in the dark. If the brazier were lit, you could see it.",
    "rub": "Take a rubbing",
    "rub_start": "You lay a sheet against the stone and work the charcoal over it. Your companion sits to watch.",
    "rub_done": "The rubbing comes away clean.",
    "rub_moved": "You lift the paper away. The lines will keep.",
    "rub_need": "A stick of charcoal would take a rubbing of this. There's some lying by the old fires.",
    "rub_far": "Go up close to the stone to take a rubbing.",
    "stone": "a worn flagstone, one of a pair", "stand": "Stand your companion here",
    "solo_ready": "Your companion stands on the far stone and waits, the way a partner would. Walk on together.",
    "solo_far": "Stand on the first stone of the other lane, and your companion will take this one.",
    "full_start": "You fall into step together, and the old stones under you begin to glow.",
    "full_end": "At the end of the colonnade the old carving lights up, as it did for every pair that walked it.",
    "solo_end": "You walk it with your companion beside you. The stones glow, faintly, as they would for one pair.",
    "solo_off": "Your companion steps off the stones.",
    "lily": "a grove-lily", "lily_closed": "A grove-lily, closed tight. It opens when the light comes round to it.",
    "lily_open": "A grove-lily, open in the light.", "pick": "Pick it",
    "picked": "You pick the lily. It smells of rain.",
    "lily_again": "You've picked here already. Leave the rest for the light.",
    "lily_gone": "The light has moved on, and the lily has closed.",
    "sun": "Your companion stretches out in the patch of sun.",
    "sun_moved": "The light moves on round the pool, and your companion gets up and follows it.",
    "grove_first": "The light comes down through the broken roof. It doesn't stay in one place.",
    "lay": "Lay it here", "laid": "You lay the lily at the foot of the lantern.",
    "lay_shut": "The great door is shut. Open it, and you can lay a lily by the lantern.",
    "lay_need": "A lily from the grove would lie well here.",
    "lilies": "%d grove-lilies lie at the foot of the lantern. The last left by %s.",
    "lilies_one": "A grove-lily lies at the foot of the lantern, left by %s.",
    "lilies_label": "lilies at the lantern",
    "bow": "Your companion stands a moment by the old post, head low.",
    "tally": "a long stone, scored in twos",
    "tally_read": "The Wardens cut two marks here for every pair that passed. Since the lamps went out, the door has been opened %d times, %d of them by two pairs.",
    "tally_none": "The Wardens cut two marks here for every pair that passed. The newest are very old.",
    "tally_yours": " Your two marks are the newest, scored fresh and bright.",
}

RU_LIFE = {
    "sconces": [{"id": i, "at": list(p), "face": list(f), "region": r, **({"glint": list(g)} if g else {})}
                for i, p, f, r, g in SCONCES],
    "stand": STAND, "fire": FIRE, "burn_s": 10800, "low_s": 600, "reach": 64, "server_reach": 320, "coins": 4,
    "gloom": {"per": 0.035, "cap": 0.14},
    "notice": {"every_s": 7.0, "near": 150, "fire_near": 320, "chance": [0.2, 0.6], "again_s": 90},
    "carvings": CARVINGS, "rubbing": {"seconds": 3.2, "reach": 60, "light_r": 150},
    "procession": PROCESSION, "grove": GROVE, "lantern": LANTERN, "tally": TALLY, "lines": LINES,
}

# The shared day cycle off, so the descent's gloom (RuinController) lights the Ruin again; the grove's static shaft of
# light left undrawn, because the director draws the moving one.
ART = {"daycycle": {"enabled": False}, "entities": {"props": {"unseen": ["light_shaft"]}}}

HEADER = ("KEEPING THE SANCTUARY (docs/worlds/the-ruin.md): the Warden's round of sconces your companion carries a flame "
          "to, rubbings of the lit carvings, the Procession down the Gallery of Two, the moving light in the Grove, "
          "lilies at the Warden's lantern and the Tally. Written by tools/ruin_living.py (re-run it; don't hand-edit); "
          "read by mechanics/worlds/the-ruin.gd and Server.Worlds.Ruin. `art` turns the shared day cycle off here, so "
          "the descent's gloom (RuinController) is what lights the Ruin.")


def _dump(v):
    return json.dumps(v, separators=(", ", ": "), ensure_ascii=False)


def _block():
    keys = [("_ru_living_comment", HEADER), ("items", ITEMS), ("pickups", PICKUPS), ("seats", SEATS),
            ("sit_lines", SIT_LINES), ("art", ART), ("ru_life", RU_LIFE)]
    return ",\n".join('\t"%s": %s' % (k, _dump(v)) for k, v in keys)


def render(text):
    """The seed's text with this script's blocks (re)written and nothing else changed."""
    cut = text.find(",\n" + MARK)
    if cut >= 0:
        text = text[:cut] + "\n}\n"
    # (an earlier version retyped the grove's light_shaft; the art block's `unseen` list does it without a seed edit)
    text = text.replace('"id": "grv_shaft", "type": "unseen"', '"id": "grv_shaft", "type": "light_shaft"')
    assert text.endswith("\t}\n}\n"), "the seed no longer ends with its secret block"
    return text[:-3] + ",\n" + _block() + "\n}\n"


# ── checking it all can be reached ───────────────────────────────────────────────────────────────────────

def _check(spec):
    cell = 4
    col = spec["collision"]
    body = col["body_radius"] + col["margin"]
    circles = []
    ward_slabs = {w["slab_id"] for w in spec["ruin"]["wards"]}
    for p in spec["props"]:
        if p.get("solid") and p["id"] not in ward_slabs:
            circles.append((p["position"][0], p["position"][1], p.get("collision_radius", 12) + body))
    for t in spec["trees"]:
        circles.append((t[0], t[1], col["tree_radius"] + body))
    (x0, y0), (x1, y1) = spec["bounds"]["min"], spec["bounds"]["max"]
    w, h = int((x1 - x0) / cell) + 1, int((y1 - y0) / cell) + 1
    blocked = bytearray(w * h)
    for cx, cy, r in circles:
        for gy in range(max(0, int((cy - r - y0) / cell)), min(h, int((cy + r - y0) / cell) + 2)):
            for gx in range(max(0, int((cx - r - x0) / cell)), min(w, int((cx + r - x0) / cell) + 2)):
                if (x0 + gx * cell - cx) ** 2 + (y0 + gy * cell - cy) ** 2 < r * r:
                    blocked[gy * w + gx] = 1
    sx, sy = spec["player_spawn"]
    start = int((sy - y0) / cell) * w + int((sx - x0) / cell)
    seen = bytearray(w * h)
    seen[start] = 1
    stack = [start]
    while stack:
        i = stack.pop()
        gx, gy = i % w, i // w
        for nx, ny in ((gx + 1, gy), (gx - 1, gy), (gx, gy + 1), (gx, gy - 1)):
            if 0 <= nx < w and 0 <= ny < h:
                j = ny * w + nx
                if not seen[j] and not blocked[j]:
                    seen[j] = 1
                    stack.append(j)

    def reach(x, y, r=10):
        for gy in range(int((y - r - y0) / cell), int((y + r - y0) / cell) + 1):
            for gx in range(int((x - r - x0) / cell), int((x + r - x0) / cell) + 1):
                if 0 <= gx < w and 0 <= gy < h and seen[gy * w + gx]:
                    return True
        return False

    bad = []
    for s in RU_LIFE["sconces"]:
        x, y = s["at"][0] + s["face"][0] * STAND, s["at"][1] + s["face"][1] * STAND
        if not reach(x, y):
            bad.append("sconce " + s["id"])
    for t in FIRE["torches"]:
        if not reach(*t["stand"]):
            bad.append("torch " + t["id"])
    if not reach(*FIRE["brazier"]["stand"]):
        bad.append("brazier")
    for p in PICKUPS:
        if not reach(*p["position"]):
            bad.append("pickup " + p["id"])
    for s in SEATS:
        if not reach(*s["at"], r=6) or not reach(*s["off"], r=6):
            bad.append("seat " + s["id"])
    for i, p in enumerate(GROVE["places"]):
        if not reach(p[0] + GROVE["lily_off"][0], p[1] + GROVE["lily_off"][1], r=14):
            bad.append("grove place %d" % i)
    props = {p["id"]: p for p in spec["props"]}
    for c in CARVINGS:
        x, y = props[c["id"]]["position"]
        if not reach(x, y, r=RU_LIFE["rubbing"]["reach"] - 8):
            bad.append("carving " + c["id"])
    for lane in PROCESSION["lanes"]:
        for x in range(PROCESSION["from_x"], PROCESSION["to_x"] + 1, PROCESSION["step"]):
            if not reach(x, lane, r=8):
                bad.append("flagstone %d,%d" % (x, lane))
    if not reach(*LANTERN["foot"], r=24):
        bad.append("lantern")
    if not reach(*TALLY["at"], r=TALLY["reach"] - 10):
        bad.append("tally")
    assert not bad, "out of reach: %s" % bad
    # every sconce in a gap of its wall (no two-stone overlap), and its lit_by sconces exist
    ids = {s["id"] for s in RU_LIFE["sconces"]}
    for c in CARVINGS:
        for rule in c["lit_by"]:
            if rule.startswith("sconce:"):
                assert rule[7:] in ids, rule
        assert c["id"] in props, c["id"]
    for t in FIRE["torches"]:
        assert t["id"] in props, t["id"]
    for s in RU_LIFE["sconces"]:
        for p in spec["props"]:
            if p.get("solid") and math.hypot(p["position"][0] - s["at"][0], p["position"][1] - s["at"][1]) < 20:
                raise AssertionError("sconce %s sits on %s" % (s["id"], p["id"]))


def main():
    with open(SEED) as f:
        text = render(f.read())
    _check(json.loads(text))
    for path in (SEED, FIXTURE):
        with open(path, "w") as f:
            f.write(text)
        print("wrote", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
