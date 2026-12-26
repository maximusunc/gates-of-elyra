"""Looks for the game's people who aren't players (the carpenter at home, Lingerlong's bartenders): rig looks
(docs/player-appearance-design.md, "Player revamp"), the same flat map a player's look is, cleaned by
data/rig/options.json. They're always drawn in the Soft style, from sheets baked ahead (tests/bake_npc_sheets.gd writes
assets/sprites/rig_baked/). The Bazaar's people are drawn by the Bazaar's own tools (gates-of-elyra/tools/bazaar_lane/people.py).
"""

# Fixed looks for the people you meet again and again.
CARPENTER = {
    "kind": "person", "style": "soft", "height": 1.04, "build": 1.12, "head": 1.0, "belly": 0.0, "legs_len": 1.0,
    "skin": "#8a5a3c", "head_shape": "round", "eyes_style": "calm", "mouth_style": "smile", "nose": True,
    "blush": False, "freckles": False, "ear": "round", "hair": "bun", "hair_color": "#4a3020", "beard": "",
    "glasses": "", "horns": "", "antennae": "", "tail": "", "spots": "", "top": "overalls", "top_color": "#c9603d",
    "bottom": "trousers", "bottom_color": "#8a8278", "shoes": "#6b4630", "accent": "#f0d8a0", "scarf": "#d0a33a",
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
