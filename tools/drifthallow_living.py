"""LIVING IN DRIFTHALLOW (docs/worlds/drifthallow.md): the data tools/gen_drifthallow_world.py writes into the spec.

One idea runs through all of it: the snow keeps a record of who passed, for a little while, then fills it back in.
  * LAST NIGHT'S TRACKS: five creatures crossed the snow; one line is fresh each UTC day. A fox reads it and leads you
    along it to what the creature left (the spec's `dh_life.tracks`; the find is paid by the server hook);
  * THE LYING FIELD: lie back in the deep snow and make an angel; it stays pressed there, filling in (`seats`,
    `dh_life.angels`);
  * SHAPES IN THE SNOW: what each of your companion's shapes does in deep snow, and the marks it leaves (`dh_life.play`);
  * GLASSWATER SINGS: the ice's falling whistle, at times the shared clock decides, and clear-ice days (`dh_life.ice`);
  * LOOKING BACK: stop after a long walk and see your two lines of prints behind you (`dh_life.look_back`).

Read by the world's own director (gates-of-elyra/scripts/presentation/mechanics/worlds/drifthallow.gd, pure rules in
scripts/world/dh_snow.gd) and, for the tracks' finds, its server hook (server/lib/server/worlds/drifthallow.ex).
Every number and line is here. It has its own random stream, so the hare's trail never moves.
"""
import math
import random

LRNG = random.Random(0xD41F8)
S = "res://assets/sprites/"
WOOD = S + "wood/"

ITEMS = [
    {"id": 1060, "key": "dh_owl_feather", "name": "Owl's Feather", "category": "trinket", "color": [0.78, 0.70, 0.58], "sell": 2},
    {"id": 1061, "key": "dh_pinecone", "name": "Pine Cone", "category": "material", "color": [0.50, 0.36, 0.26], "sell": 1},
    {"id": 1062, "key": "dh_hare_tuft", "name": "Tuft of Hare Fur", "category": "material", "color": [0.94, 0.95, 0.98], "sell": 1},
    {"id": 1063, "key": "dh_birch_curl", "name": "Curl of Birch Bark", "category": "material", "color": [0.90, 0.86, 0.82], "sell": 1},
    {"id": 1064, "key": "dh_rosehips", "name": "Frozen Rosehips", "category": "food", "color": [0.82, 0.22, 0.20], "sell": 1},
    # ice fishing's own catches (the spec's `fishing.catches`): a common fish the fishmonger buys, a rare one for the tank
    {"id": 1065, "key": "dh_glass_char", "name": "Glass Char", "category": "fish", "color": [0.70, 0.80, 0.90], "sell": 4},
    {"id": 1066, "key": "dh_starfin", "name": "Starfin", "category": "rare_fish", "color": [0.22, 0.30, 0.58]},
]

# ── last night's tracks ─────────────────────────────────────────────────────────────────────────────────
TRACK_DEFS = [
    {"key": "hare", "who": "a hare", "item": "dh_hare_tuft", "item_name": "a tuft of white fur",
     "start": (640, 880), "coarse": [(780, 820), (900, 900), (1060, 840), (1180, 930)], "end": (1300, 860),
     "tint": [0.07, 0.4, 0.68], "sprite": "end_hare", "foot": [11, 7],
     "sign": "Prints in the snow, in fours: two long, two small, then a gap. Something went bounding east in the night.",
     "label": "a hare's form",
     "lore": "The oval a hare lay in all night, pressed smooth. A tuft of white fur is caught at its rim.",
     "took": "You pick the tuft of fur off the rim of the form. Softer than snow."},
    {"key": "squirrel", "who": "a red squirrel", "item": "dh_pinecone", "item_name": "a pine cone",
     "start": (-640, 860), "coarse": [(-760, 760), (-900, 820), (-1020, 720)], "end": (-1150, 780),
     "tint": [0.82, 0.4, 0.12], "sprite": "end_squirrel", "foot": [9, 7],
     "sign": "Small paired prints, hop, hop, from tree to tree, as if the ground were the hard part.",
     "label": "a squirrel's table",
     "lore": "A stripped cone core under the pines, and its scales scattered all round: somebody's breakfast. One cone is still whole.",
     "took": "You take the one cone nobody finished. It smells of resin and cold."},
    {"key": "owl", "who": "an owl", "item": "dh_owl_feather", "item_name": "an owl's feather",
     "start": (220, -740), "coarse": [(150, -830), (190, -940), (90, -1010)], "end": (20, -1060),
     "tint": [0.42, 0.29, 0.68], "sprite": "end_owl", "foot": [17, 8],
     "sign": "Tiny mouse prints, and a thin line where a tail dragged. They wander off north, in no hurry.",
     "label": "a wing-print",
     "lore": "The mouse prints end where two great wings touched the snow, every feather pressed in. Then the mouse prints go on again, quicker, into a tuft. Everybody got away. A feather is lying in the print.",
     "took": "You lift the feather out of the wing-print. It weighs nothing at all."},
    {"key": "deer", "who": "a deer", "item": "dh_birch_curl", "item_name": "a curl of birch bark",
     "start": (1000, 560), "coarse": [(1110, 430), (1260, 360), (1330, 200)], "end": (1400, 60),
     "tint": [0.12, 0.48, 0.31], "sprite": "end_deer", "foot": [15, 8],
     "sign": "Slots in the snow, sharp and paired, a long stride apart. Something tall and careful walked here.",
     "label": "a deer's bed",
     "lore": "A long hollow melted into the snow where a deer lay down for the night, out of the wind. A curl of birch bark it was nibbling lies by its head.",
     "took": "You take the curl of birch bark. It's papery, and pink on the inside."},
    {"key": "stoat", "who": "a stoat", "item": "dh_rosehips", "item_name": "a few rosehips",
     "start": (690, -520), "coarse": [(800, -700), (760, -860), (840, -980)], "end": (920, -1040),
     "tint": [0.78, 0.2, 0.22], "sprite": "end_stoat", "foot": [9, 7],
     "sign": "A quick, looping line of little prints that dives under the snow and comes up again further on.",
     "label": "a stoat's door",
     "lore": "A small dark hole going down under the snow: a stoat's way in. Three rosehips are laid by the door, very neatly.",
     "took": "You take the rosehips. They're frozen hard and very red."},
]


def _meander(points, step=120.0, wobble=26.0):
    out = []
    for a, b in zip(points[:-1], points[1:]):
        d = math.hypot(b[0] - a[0], b[1] - a[1])
        n = max(1, round(d / step))
        nx, ny = -(b[1] - a[1]) / d, (b[0] - a[0]) / d
        for i in range(1, n):
            t = i / n
            w = LRNG.uniform(-wobble, wobble)
            out.append((a[0] + (b[0] - a[0]) * t + nx * w, a[1] + (b[1] - a[1]) * t + ny * w))
        out.append(b)
    return out


TRACKS = []
for _t in TRACK_DEFS:
    _pts = [(round(x), round(y)) for x, y in _meander([_t["start"]] + _t["coarse"] + [_t["end"]])]
    TRACKS.append(dict(_t, trail=_pts, line=[_t["start"]] + _pts))

# ── the Lying Field ─────────────────────────────────────────────────────────────────────────────────────
ANGEL_CENTER = (330, 1000)
ANGEL_SEATS = [{"id": "dh_angel_%d" % i, "at": [250 + 40 * i, 1012], "face": [0, -1], "off": [250 + 40 * i, 1040],
                "pose": "lie"} for i in range(5)]
ANGEL_BANKS = [(290, 978), (372, 978)]
SIT_LINES = ["You lie back in the deep snow. It holds you like it was waiting to."]

# ── Glasswater: the lake's three ponds (indices into PONDS), and the cracks its song runs along ─────────
GLASS_PONDS = [0, 1, 2]
CRACKS = [
    [[-330, 40], [-230, 110], [-150, 90], [-60, 170], [40, 200], [130, 270]],
    [[-260, 250], [-180, 190], [-120, 230], [-40, 120], [20, 60]],
    [[-360, 160], [-260, 150], [-160, 230], [-60, 290], [60, 330]],
    [[-120, 0], [-90, 90], [-130, 170], [-90, 260], [-40, 360]],
]

# ── the owner's three yeses (2026-12-06): a snowman to build, skating, ice fishing ─────────────────────
# Snowmen: four authored patches of good snow round where you arrive and on Glasswater's south shore.
SNOWMAN_SPOTS = [(140, 800), (-160, 830), (-130, 530), (320, 760)]
# Skating: a round of Glasswater swept clear every night (every day), and the whole lake on clear-ice days.
RINK = {"center": [-40, 230], "radius": 115}
BROOM = (40, 428)
# Ice fishing: four holes cut through the ice, each with a little stool on its west side (you sit facing it).
HOLES = [(-330, 130), (-220, 20), (-110, 30), (130, 330)]
STOOL_OFF = (-24, 0)
STOOL_SEATS = [{"id": "dh_hole_stool_%d" % i, "at": [x + STOOL_OFF[0], y + STOOL_OFF[1]], "face": [1, 0],
                "off": [x + STOOL_OFF[0] - 14, y + 14], "pose_lift": 3} for i, (x, y) in enumerate(HOLES)]
# `reach`: how far from a hole the server lets a cast land in it; as far as the client's cast reaches (96 + the hole).
FISHING = {
    "holes": [list(h) for h in HOLES], "hole_radius": 12, "reach": 110,
    "keep": ["minnow", "perch", "loach", "old_boot", "driftwood", "sea_glass"],
    "catches": [{"item": "dh_glass_char", "weight": 30, "ring": {"window": 0.13, "speed": 1.1}},
                {"item": "dh_starfin", "weight": 3, "ring": {"window": 0.095, "speed": 1.45}}],
}

LIFE = {
    "tracks": {
        "rule": {"mode": "shuffle", "per_day": 1, "salt": 61},
        "reach": 70, "coins": 3, "count": 1,
        "guide": {"species": "fox", "scent_radius": 130.0, "player_radius": 220.0, "sniff_seconds": 1.6,
                  "waypoint_reach": 24.0, "wait_distance": 180.0, "resume_distance": 100.0, "give_up_distance": 650.0,
                  "print_spacing": 18.0, "waypoint_patience": 12.0,
                  "notice_range_low": 220.0, "notice_range_high": 520.0,
                  "notice_cooldown_low": 20.0, "notice_cooldown_high": 8.0, "notice_hold": 2.2},
        "print_life": 120.0, "print_size": 2.2, "show_within": 60.0, "play_interval": 14.0,
        "trails": [{"key": t["key"], "who": t["who"], "item": t["item"], "item_name": t["item_name"],
                    "start": list(t["start"]), "trail": [list(p) for p in t["trail"]], "tint": t["tint"],
                    "sprite": WOOD + "%s@3x.png" % t["sprite"], "foot": t["foot"],
                    "sign": t["sign"], "label": t["label"], "lore": t["lore"], "took": t["took"]} for t in TRACKS],
        "sign_sprite": WOOD + "track_sign@3x.png",
        "lines": {
            "notice": "Your companion stops and stares at a spot in the snow. Something passed here in the night.",
            "play": "Your companion snuffles along the prints a little way and loses them in a tumble of snow. A fox could read them.",
            "sniff": "Your fox puts its nose to the prints. It knows whose these are.",
            "set_off": "It sets off along the night's line, glancing back to see you're coming.",
            "wait": "It waits for you, one paw lifted, until you catch up.",
            "lost": "The fox loses the line. Wherever it stopped, it could pick it up again.",
            "arrived": "The line ends here. Your fox sits down beside it, very pleased with itself.",
            "given": "%s %d coins.",
            "already": "You've had today's. Tonight something else will cross the snow.",
            "away": "Walk up to it first.",
            "not_today": "That one's from another night. The snow has filled it in.",
        },
    },
    "angels": {
        "seat_prefix": "dh_angel_", "offset": [0, -8], "press_after": 2.0, "sweep": 1.4, "life": 420.0, "companion_life": 300.0,
        "row_gap": 60.0, "row_window": 120.0,
        "lines": {
            "lie": "You lie back and sweep your arms and legs through the snow, slowly, the way you always did.",
            "pressed": "When you get up there's an angel in the snow where you were, and a smaller shape beside it.",
            "row": "A row of angels in the snow, side by side, with smaller shapes between them.",
            "friend": "Someone has made an angel in the Lying Field.",
        },
    },
    "ice": {
        "ponds": GLASS_PONDS,
        "sing": {"every_s": 240, "dur_s": 4.5, "salt": 7, "cracks": CRACKS, "hear": 1300.0, "volume_db": -10.0,
                 "sounds": ["res://assets/audio/dh_ice_sing_%d.ogg" % i for i in range(3)],
                 "lines": {"first": "Out on Glasswater the ice sings: a long falling note, like something very far off answering.",
                           "companion": "Your companion's ears go straight up. It stares out at the ice."}},
        "clear": {"every": 5, "salt": 23, "near": 520.0, "color": [0.075, 0.14, 0.265], "alpha": 0.94,
                  "lines": {"first": "The wind has swept Glasswater clean in the night. The ice is clear and black, and you can see down into it.",
                            "companion": "Your companion stands right at the edge of the ice, peering down, very still."}},
    },
    "play": {
        "gap": [22.0, 46.0], "near_player": 160.0, "mark_life": 90.0, "together": 90.0,
        "lines": {
            "dive": "Your fox stops, head cocked, listening to something under the snow. Then it jumps, and dives in nose first.",
            "wings": "Your bird drops into the snow and flaps, and leaves the print of both its wings.",
            "hops": "Your rabbit goes bounding off in great zigzags, just because it can.",
            "roll": "Your wolf flops down and rolls in the snow, legs in the air.",
            "shake": "Your cat lifts each paw out of the snow and shakes it, very offended.",
            "together": "The two companions go tumbling about together, throwing up snow.",
        },
    },
    "look_back": {
        "window": 150.0, "min_walk": 800.0, "min_far": 260.0, "still": 3.5, "cooldown": 150.0,
        "min_zoom": 0.55, "margin": 70.0, "ease": 1.4, "max_points": 400,
        "lines": ["You stop and look back. Two lines of prints come all the way across the snow to here: yours, fairly straight, and one that wanders off and comes back, and off and back again.",
                  "You look back along the way you came. The snow is already filling it in, from the far end first."],
    },
    # ── A SNOWMAN TO BUILD: five steps at an authored patch, by anyone; it stands a long while, then slumps back into
    # the snow. The server holds each one (Server.Worlds.Drifthallow, `snowman`); the rules are DhSnowman's (twins).
    "snowmen": {
        "spots": [{"id": "dh_snowman_%d" % i, "at": list(p)} for i, p in enumerate(SNOWMAN_SPOTS)],
        "steps": 5, "reach": 44, "idle_s": 600, "stand_s": 1500, "fade_s": 240, "gap_s": 2.5, "coins": 3,
        "roll_s": 1.4, "help_near": 90,
        "sprite": WOOD + "snowman@3x.png", "frame": [32, 48], "foot": [16, 46],
        "topper_sprite": WOOD + "snowman_toppers@3x.png", "topper_frame": [20, 14], "topper_at": [10, 13],
        "verbs": ["Roll a snowball", "Roll it bigger", "Lift the middle on", "Add a head", "Give it a face"],
        "labels": ["a good patch of snow", "a snowball", "a big snowball", "half a snowman", "a snowman with no face", "a snowman"],
        "lore": [
            "Deep, soft, sticky snow, and nobody has touched it. It's the right snow for a snowman.",
            "A snowball, waiting to be rolled bigger.",
            "A big round snowball with a trail behind it where it was rolled. It wants a middle.",
            "Two snowballs, one on the other. It wants a head.",
            "Three snowballs, stacked. It's looking at nothing yet. It wants a face.",
            "A snowman, with stones for eyes, a pine-cone nose and birch-twig arms. It looks very pleased to be here.",
        ],
        "lines": {
            "steps": [
                "You pack a snowball and set it rolling. It picks up snow as it goes.",
                "You roll it round and round until it's as big as it will go. It leaves a bare green-blue stripe behind it.",
                "You roll a middle and heave it up on top. It sits there, wobbling slightly, then settles.",
                "A small round head, set on carefully. It's starting to look like somebody.",
                "Two stones for eyes, a pine cone for a nose, two birch twigs for arms. There. A snowman.",
            ],
            "together": "Two of you at it: it goes up twice as fast, and it's twice as lopsided.",
            "companion": "Your companion pushes at the snowball with its nose, helping, it thinks.",
            "pat": "You pat its sides back into shape. It'll stand a while longer.",
            "standing": "It's finished. It just wants looking at.",
            "slumping": "It's slumping, softly, back into the snow. Pat it back into shape?",
            "away": "Walk up to it first.",
            "paid": "%d coins, for a snowman well made.",
            "friend": "Someone is building a snowman.",
        },
        # what your companion gives the snowman as you finish it, by its shape (and what it does about it)
        "toppers": {"fox": "fox", "rabbit": "rabbit", "cat": "cat", "wolf": "wolf", "bird": "bird"},
        "topper_lines": {
            "fox": "Your fox looks at the snowman, then at you. The snowman has fox ears now. It sits beside it, very proud.",
            "rabbit": "Your rabbit stands up tall beside it. The snowman has two long ears now, for company.",
            "cat": "Your cat sniffs the snowman and decides it may stay. It has two small pointed ears now.",
            "wolf": "Your wolf leans against the snowman. It has a wolf's ears now, and looks a little wilder.",
            "bird": "Your bird flutters up and perches on the snowman's head, and leaves a twig there like a little crest.",
            "sprig": "You give it a sprig of pine for a hat.",
        },
    },
    # ── SKATING: the swept round of Glasswater every day, and the whole lake on clear-ice days. On it you glide (low
    # friction, long slow strides, a coast when you let go); you never fall. Two skaters close together link hands.
    "skate": {
        "rink": RINK, "lake_inset": 14, "rink_alpha": 0.66,
        "glide": {"accel": 1.5, "speed": 150.0, "fps": 3.0},
        "mark_life": 150.0, "mark_step": 7.0,
        "pair": {"near": 36.0, "hold": 1.0, "pull": 1.6},
        "wobble": {"speed": 95.0, "turn": -0.55, "cooldown": 6.0},
        "companion": {"gap": [2.6, 4.4], "ways": {"fox": "skid", "wolf": "skid", "rabbit": "slide", "bird": "skim", "cat": "watch"}},
        "broom": BROOM,
        "lines": {
            "first": "Your boots find the swept ice and slide. You push off, and glide.",
            "clear": "The whole of Glasswater is clear today. You could skate all the way across.",
            "off": "You glide off the swept ice into the snow, and stop.",
            "pair": "You and %s skate hand in hand, round and round.",
            "wobble": ["Your feet go two ways at once. You wobble, arms out, and stay up.",
                       "A wobble, a windmill of arms, and you're still up. Nobody saw. Your companion saw."],
            "stop": "You dig your blades in and stop in a spray of ice.",
            "companion": {
                "skid": "Your companion runs out after you, skids, spins half round, and comes back for more.",
                "slide": "Your rabbit hops onto the ice and slides along on its belly, ears flat, delighted.",
                "skim": "Your bird skims along beside you, a hand's width over the ice.",
                "watch": "Your cat puts one paw on the ice, takes it back, and sits down at the edge to watch you.",
            },
        },
    },
    # ── ICE FISHING: the holes and what comes up through them are the spec's `fishing` block (Server.Fishing); this is
    # what the world says about it, and the stools beside the holes (`seats`).
    "ice_fishing": {
        "seat_prefix": "dh_hole_stool_",
        "lines": {
            "sit": "You sit on the little stool by the hole. The water in it is black and very still, and breathes a thread of steam.",
            "no_rod": "A good place to fish, with a rod. There's one on a post by the little pond in the Vale.",
            "companion": "Your companion settles beside you and stares into the hole, as if something might come up and say hello.",
            "dh_glass_char": "A glass char, pale as the ice it came up through. It's cold enough to hurt your fingers.",
            "dh_starfin": "Up out of the dark comes a starfin, deep blue and freckled with tiny lights. A rare one: it would look lovely in your tank.",
        },
    },
}
