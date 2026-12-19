"""Looks for the game's people who aren't players (the Bazaar's walkers, stallholders and shoppers, the pedlar,
the carpenter): rig looks (docs/player-appearance-design.md, "Player revamp"), the same flat map a player's look
is, cleaned by data/rig/options.json. They're always drawn in the Soft style, from sheets baked ahead
(tests/bake_npc_sheets.gd writes assets/sprites/rig_baked/).

`person(r)` draws exactly as many values from `r` as the old paper-doll picker did, so a generator that switches
to it moves nothing else it lays out; the rest of the look comes from a stream seeded by those values.
"""
import random

SKIN = ["#f6d8bf", "#eec3a1", "#e0a66f", "#c98a5c", "#a86b45", "#8a5a3c", "#6a4330", "#f0bfa4"]
HAIR_COLOURS = ["#2b211c", "#4a3020", "#7a4a2e", "#a0623a", "#c8a064", "#e3cf9a", "#8c8c8c", "#b5442e"]
CLOTH = ["#4f6a8a", "#c9603d", "#6f8a4a", "#7a5a96", "#8a8278", "#d0a33a", "#3d7a78", "#a84858",
         "#5a5470", "#c98a4a", "#e0d0b0", "#365a46"]
SHOES = ["#6b4630", "#3a2c24", "#5a5a5a", "#8a5a3c", "#2e3440"]
ACCENT = ["#f4e6cc", "#f0d8a0", "#e8e0f0", "#d8ecd8"]
HAIRS = {"short": ["short", "curly", "none", "short"], "long": ["long", "braids", "bun", "bob"],
         "spiky": ["mohawk", "curly", "bob", "short"]}
TOPS = ["sweater", "tee", "coat", "dress", "overalls"]


def person(r):
    # The old picker's draws, in its order (top, hair, headband, then six colours): kept so nothing else moves.
    r.choice(["tee", "tank"])
    hair = r.choice(["short", "long", "spiky"])
    band = r.random() < 0.3
    draws = [r.choice(range(4)), r.choice(range(5))] + [r.choice(range(6)) for _ in range(4)]
    s = random.Random("%s|%s|%s" % (hair, band, draws))
    return _look(s, hair, band)


def _look(s, hair, band):
    beardy = s.random() < 0.15
    look = {
        "kind": "person", "style": "soft",
        "height": round(s.uniform(0.86, 1.18), 2), "build": round(s.uniform(0.88, 1.2), 2),
        "head": round(s.uniform(0.94, 1.06), 2), "belly": round(s.choice([0.0, 0.0, 0.0, 0.3, 0.6]), 2),
        "legs_len": round(s.uniform(0.92, 1.1), 2),
        "skin": s.choice(SKIN), "head_shape": s.choice(["round", "round", "oval", "wide", "square"]),
        "eyes_style": s.choice(["round", "dot", "calm", "happy"]), "mouth_style": s.choice(["smile", "smile", "flat", "open"]),
        "nose": s.random() < 0.4, "blush": s.random() < 0.6, "freckles": s.random() < 0.2,
        "ear": "round", "hair": s.choice(HAIRS[hair]), "hair_color": s.choice(HAIR_COLOURS),
        "beard": "", "glasses": "", "horns": "", "antennae": "", "tail": "", "spots": "",
        "top": s.choice(TOPS), "top_color": s.choice(CLOTH), "bottom": s.choice(["trousers", "trousers", "shorts"]),
        "bottom_color": s.choice(CLOTH), "shoes": s.choice(SHOES), "accent": s.choice(ACCENT),
        "scarf": s.choice(CLOTH) if band else "", "belly_color": "",
    }
    if beardy:
        look["beard"] = look["hair_color"]
    if s.random() < 0.15:
        look["glasses"] = s.choice(["#2b211c", "#8a6a3a", "#4a4a5a"])
    return look


# Fixed looks for the people you meet again and again.
CARPENTER = {
    "kind": "person", "style": "soft", "height": 1.04, "build": 1.12, "head": 1.0, "belly": 0.0, "legs_len": 1.0,
    "skin": "#8a5a3c", "head_shape": "round", "eyes_style": "calm", "mouth_style": "smile", "nose": True,
    "blush": False, "freckles": False, "ear": "round", "hair": "bun", "hair_color": "#4a3020", "beard": "",
    "glasses": "", "horns": "", "antennae": "", "tail": "", "spots": "", "top": "overalls", "top_color": "#c9603d",
    "bottom": "trousers", "bottom_color": "#8a8278", "shoes": "#6b4630", "accent": "#f0d8a0", "scarf": "#d0a33a",
    "belly_color": "",
}
PEDLAR = {
    "kind": "person", "style": "soft", "height": 0.94, "build": 0.96, "head": 1.02, "belly": 0.0, "legs_len": 0.96,
    "skin": "#e0a66f", "head_shape": "oval", "eyes_style": "happy", "mouth_style": "smile", "nose": False,
    "blush": True, "freckles": True, "ear": "round", "hair": "braids", "hair_color": "#8c8c8c", "beard": "",
    "glasses": "#8a6a3a", "horns": "", "antennae": "", "tail": "", "spots": "", "top": "coat", "top_color": "#7a5a96",
    "bottom": "trousers", "bottom_color": "#c9603d", "shoes": "#5a5a5a", "accent": "#f4e6cc", "scarf": "#d0a33a",
    "belly_color": "",
}
# Lingerlong's bartender, behind the long bar (tools/gen_lingerlong_world.py): a plum coat over a cream shirt, a
# neat bob, a gold bow at the throat. Always there, always unhurried.
BARTENDER = {
    "kind": "person", "style": "soft", "height": 1.06, "build": 1.0, "head": 1.0, "belly": 0.0, "legs_len": 1.02,
    "skin": "#c98a5c", "head_shape": "oval", "eyes_style": "calm", "mouth_style": "smile", "nose": True,
    "blush": True, "freckles": False, "ear": "round", "hair": "bob", "hair_color": "#2b211c", "beard": "",
    "glasses": "", "horns": "", "antennae": "", "tail": "", "spots": "", "top": "coat", "top_color": "#5a2848",
    "bottom": "trousers", "bottom_color": "#2e2a3a", "shoes": "#3a2c24", "accent": "#f4e6cc", "scarf": "#d0a33a",
    "belly_color": "",
}

# two more behind the bar (Lingerlong), so it reads as a real bar with its own staff
BARTENDER_2 = dict(BARTENDER, **{
    "height": 0.98, "build": 1.08, "skin": "#f0c8a8", "head_shape": "round", "eyes_style": "happy", "mouth_style": "open",
    "freckles": True, "hair": "curly", "hair_color": "#a8562e", "top": "sweater", "top_color": "#2f4a46",
    "bottom_color": "#2a2630", "accent": "#e8d8b8", "scarf": "",
})
BARTENDER_3 = dict(BARTENDER, **{
    "height": 1.12, "build": 0.94, "skin": "#7a4a30", "head_shape": "square", "eyes_style": "calm", "mouth_style": "flat",
    "blush": False, "hair": "short", "hair_color": "#1a1614", "beard": "#1a1614", "top": "coat", "top_color": "#3a3060",
    "bottom_color": "#262234", "accent": "#d8c8a8", "scarf": "#8a4060",
})
