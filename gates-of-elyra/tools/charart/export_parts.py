"""Write the rig's static shapes and its styles as data for the game.

    python export_parts.py            # writes data/rig/parts.json and data/rig/styles.json

The game's rig (scripts/presentation/rig/) draws from these. Shapes are SVG path text in
"head space" (the head's centre at 0,0, radius 100); the game parses each once at load.
"""
import json, math, os
import rig, rig_side

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "..", "data", "rig")

HAIR_SHADE_BACK = "M30,-200 L200,-200 L200,260 L60,260 Z"
SHINE = "M-70,-86 C-40,-112 20,-118 50,-104 C10,-100 -40,-88 -60,-62 Z"
COVER = "M-102,40 C-108,-80 -54,-114 0,-114 C54,-114 108,-80 102,40 Q60,74 0,68 Q-60,74 -102,40 Z"

parts = {
    "_comment": "Head-space shapes for the character rig (head centre 0,0, radius 100), as SVG path text. "
                "Written by tools/charart/export_parts.py; scripts/presentation/rig/rig_person.gd draws them.",
    "head_widths": {"round": 1.0, "wide": 1.12, "oval": 0.9, "square": 1.04},
    "sit_drop": rig.SIT_DROP,   # sitting lowers the upper body by this much of the leg
    "front": {
        "face": {
            "person": "M-100,0 C-100,-62 -54,-100 0,-100 C54,-100 100,-62 100,0 C100,58 58,96 0,96 C-58,96 -100,58 -100,0 Z",
            "critter": "M-100,4 C-100,-62 -54,-100 0,-100 C54,-100 100,-62 100,4 C100,60 58,94 0,94 C-58,94 -100,60 -100,4 Z",
            "alien": "M-104,-10 C-104,-80 -52,-110 0,-110 C52,-110 104,-80 104,-10 C104,50 50,92 0,96 C-50,92 -104,50 -104,-10 Z",
            "dino": "M-96,-20 C-96,-80 -50,-104 0,-104 C50,-104 96,-80 96,-20 C110,30 104,90 0,94 C-104,90 -110,30 -96,-20 Z",
            "robot": "M-92,-80 Q-92,-96 -76,-96 L76,-96 Q92,-96 92,-80 L92,70 Q92,90 72,90 L-72,90 Q-92,90 -92,70 Z",
        },
        "face_shade": "M40,-120 C110,-60 110,60 50,120 L160,120 L160,-120 Z",
        "robot_screen": "M-70,-60 L70,-60 Q80,-60 80,-50 L80,62 Q80,72 70,72 L-70,72 Q-80,72 -80,62 L-80,-50 Q-80,-60 -70,-60 Z",
        "hair_back": {k: v for k, v in rig.HAIR_BACK.items() if v},
        "hair_back_shade": HAIR_SHADE_BACK,
        "hair_front": {k: v for k, v in rig.HAIR_FRONT.items() if v},
        "hair_front_shade": "M40,-180 C110,-120 120,-40 110,40 L200,40 L200,-180 Z",
        "hair_shine": SHINE,
        "hair_cover": {
            "short": COVER, "bun": COVER, "braids": COVER,
            "bob": rig.HAIR_BACK["bob"], "long": rig.HAIR_BACK["long"], "curly": rig.HAIR_BACK["curly"],
            "mohawk": "M-22,-150 C-10,-160 10,-160 22,-150 L20,60 Q0,70 -20,60 Z",
        },
        "beard": "M-92,10 C-90,70 -50,112 0,114 C50,112 90,70 92,10 C80,40 60,56 36,50 Q0,40 -36,50 C-60,56 -80,40 -92,10 Z",
        "beard_shade": "M30,0 L140,0 L140,140 L20,140 Z",
        "horn": "M40,-84 C50,-130 80,-150 96,-150 C84,-130 76,-110 72,-74 Z",
    },
    "side": {
        "face": dict(rig_side.FACE),
        "face_shade": "M-120,40 C-80,100 40,110 140,80 L140,140 L-140,140 Z",
        "hair": {k: v for k, v in rig_side.HAIR_SIDE.items() if v},
        "hair_behind": {"curly": rig_side._curly_side()},
        "hair_shade": "M-200,20 C-60,60 40,80 200,60 L200,260 L-200,260 Z",
        "hair_behind_shade": HAIR_SHADE_BACK,
        "hair_shine": "M-40,-96 C0,-114 50,-110 70,-96 C30,-96 -10,-88 -30,-70 Z",
        "horn_far": "M-30,-84 C-40,-130 -80,-150 -100,-150 C-84,-130 -76,-110 -62,-74 Z",
        "horn_near": "M-10,-90 C-14,-136 -50,-160 -74,-160 C-58,-140 -46,-116 -40,-80 Z",
        "beard": "M-24,16 C-10,70 30,106 70,98 C98,92 106,62 102,40 C88,52 72,56 58,50 Q20,42 -24,16 Z",
    },
}

styles = {"_comment": "Drawing styles for the character rig: how the same parts are drawn. "
                      "Written by tools/charart/export_parts.py from rig.STYLES.",
          "starters": ["soft", "pixel", "button"]}
for name, st in rig.STYLES.items():
    styles[name] = st

if __name__ == "__main__":
    os.makedirs(DATA, exist_ok=True)
    with open(os.path.join(DATA, "parts.json"), "w") as f:
        json.dump(parts, f, indent=1)
        f.write("\n")
    with open(os.path.join(DATA, "styles.json"), "w") as f:
        json.dump(styles, f, indent=1)
        f.write("\n")
    print("wrote", DATA)
