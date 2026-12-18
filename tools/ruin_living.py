"""KEEPING THE SANCTUARY (docs/worlds/the-ruin.md): the words and the timings of the Ruin's living pieces.

Data only. tools/gen_ruin_world.py writes the whole Ruin (its seed and the test fixture) and decides where everything
is; it imports this module for what the pieces SAY and how long they take, so the words can be edited here without
touching the layout. After editing, re-run `python3 tools/gen_ruin_world.py`.

Finding the Ruin is the start; coming back is becoming its Wardens. You keep the place the last Warden could not keep
alone, and it remembers being kept:
  * KEEPING THE LAMPS (`ru_life.sconces`, `fire`): cold sconces on the walls; your companion carries them a flame from
    the nearest fire. Lit for everyone for three hours (Server.Worlds.Ruin over Server.Lamps).
  * RUBBINGS (`ru_life.carvings`, `rubbing`; charcoal `pickups`): a lit carving, a stick of charcoal, and a closer line.
  * THE PROCESSION (`ru_life.procession`): two lanes of flagstones down the Gallery of Two, walked abreast.
  * THE LIGHT IN THE GROVE (`ru_life.grove`): the shaft of daylight moves round the pool; lilies open under it.
  * THE WARDEN'S POST AND THE TALLY (`ru_life.lantern`, `tally`): lilies at the lantern; the door's count on a stone.
Read by gates-of-elyra/scripts/presentation/mechanics/worlds/the-ruin.gd and server/lib/server/worlds/ruin.ex.
"""

ITEMS = [
    {"id": 1360, "key": "ru_charcoal", "name": "Stick of Charcoal", "category": "material",
     "color": [0.22, 0.2, 0.22], "pickup": "a stick of charcoal"},
    {"id": 1361, "key": "ru_rubbing", "name": "Carving Rubbing", "category": "trinket",
     "color": [0.9, 0.86, 0.76], "sell": 1},
    {"id": 1362, "key": "ru_grove_lily", "name": "Grove-Lily", "category": "trinket",
     "color": [0.95, 0.95, 0.86]},
]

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

# ── the procession, the grove, the lantern, the tally: their timings (gen_ruin_world adds where they are) ──
PROCESSION = {"step": 40, "abreast": 44, "gap": [22, 96], "speed": 14,
              "carving": "gal_carving_rite", "rite_s": 60, "glow_s": 7.0, "behind": 30}
GROVE = {"period_s": 1440, "rest_s": 180, "salt_s": 0, "lily_off": [0, 10], "reach": 46, "patch": 34, "grace_s": 6}
LANTERN = {"max": 9, "fade_s": 86400, "reach": 80}
TALLY = {"reach": 70, "old": 48}

SIT_LINES = [
    "You sit on the fallen stone. The light comes down through the broken roof onto the water.",
    "You sit a while. Somewhere above, the wood is in full sun.",
    "You sit and look at the tally. Two by two, all the way along.",
]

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

HEADER = ("KEEPING THE SANCTUARY (docs/worlds/the-ruin.md): the Warden's round of sconces your companion carries a flame "
          "to, rubbings of the lit carvings, the Procession down the Gallery of Two, the moving light in the Grove, "
          "lilies at the Warden's lantern and the Tally. Written by tools/gen_ruin_world.py, its words from "
          "tools/ruin_living.py (re-run it; don't hand-edit); read by mechanics/worlds/the-ruin.gd and "
          "Server.Worlds.Ruin. `art` turns the shared day cycle off here, so the descent's gloom (RuinController) is "
          "what lights the Ruin.")
