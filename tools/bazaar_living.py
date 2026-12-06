"""LIVING IN THE BAZAAR (docs/worlds/bazaar.md): the data tools/gen_bazaar.py writes into the spec's `bazaar` block.

One idea runs through all of it: the Bazaar is where every world's road ends up, so it is where things and news from
everywhere are seen, cried, smelled and talked over. Nothing here touches the market's trade: no price, recipe, stall
keeper or stall that players rely on changes.
  * MARKET TALK (`talk`): the people in the lane talk as you pass, and what they say is the news from every other world,
    worked out from those worlds' own shared clocks (their rules are read from their seeds here, so the gossip is true);
  * FRESH IN (`fresh`, `goods`): every UTC day a few stalls have something fresh in (more on market day, Saturday); your
    companion catches the smell, goes to look, and the stallholder lets it have a taste or a sniff;
  * CRYING THE WARES (`cry`): Use by a minded stall and you call out for it; a little crowd drifts over for everyone,
    bigger when friends call too, and thins away; the stallholder's thanks once a UTC day (the server hook pays);
  * THE TRAVELLERS' PITCHES (`pitches`): four empty stalls where you set out what you have brought from other worlds,
    held a while under your name; the neighbours recognise where things came from;
  * THE FOUNTAIN'S RIM (`rim`, the spec's `seats`): sit and let the market come past; you hear more from there.
Read by the world's director (gates-of-elyra/scripts/presentation/mechanics/worlds/bazaar.gd, pure rules in
scripts/world/bz_almanac.gd) and its server hook (server/lib/server/worlds/bazaar.ex). It has its own random stream,
so nothing in the lane moves.
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bazaar_keepers as BK  # noqa: E402

LRNG = random.Random(0xB1440)
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

# ── what each kind of stall sells, how it's laid out, what's cried, what the companion makes of it ─────────────
# `from`: the stall label it comes from. `look`: how the director draws the goods on a plain counter ("shape" and its
# colours); spice-type stalls draw their own bowls already, so they have none. `nose`: the companion at a fresh stall;
# `taste`: the same, for something it can eat.
GOODS = {
    "spice": {"from": "a spice stall", "name": "spices", "fresh": "a sack of cumin, fresh in",
              "cries": ["Cumin! Coriander! Smell before you buy!", "Fresh-ground this morning! Smell it from here!"],
              "nose": "Your companion sniffs at the spice bowls and sneezes, twice. The spice-seller laughs."},
    "pepper": {"from": "a pepper stall", "name": "pepper", "fresh": "green peppercorns, fresh in",
               "cries": ["Pepper, black and green! Mind your nose!", "Peppercorns from the coast! Hot as a summer road!"],
               "nose": "Your companion breathes in the pepper and sneezes so hard it has to sit down."},
    "saffron": {"from": "a saffron stall", "name": "saffron", "fresh": "this season's saffron, just in",
                "cries": ["Saffron! A thread of gold for every pot!", "Saffron, new in! A little goes a long way!"],
                "nose": "Your companion breathes in the saffron and goes very still, as if it's remembering something."},
    "tea": {"from": "a tea stall", "name": "tea", "fresh": "smoky tea from the hill farms, fresh in",
            "cries": ["Tea from the hill farms! Green, black and smoky!", "A brick of tea lasts a whole winter!"],
            "nose": "Your companion noses at a brick of tea and decides it smells like a long nap."},
    "figs": {"from": "a dried-fruit stall", "name": "figs and apricots", "fresh": "figs, fresh in this morning",
             "cries": ["Figs! Sweet figs, fresh in!", "Apricots like little suns!"],
             "taste": "The fruit-seller holds out a fig. Your companion takes it very gently, then looks at you as if you might have mentioned figs before."},
    "sweets": {"from": "a sweets stall", "name": "sweets", "fresh": "honey cakes, warm from the stones",
               "cries": ["Honey cakes, warm from the stones!", "Sesame sweets! One for you, one for your friend!"],
               "taste": "The sweet-seller breaks off a corner of honey cake. Your companion eats it in one go and sits, hopefully, for the rest."},
    "lanterns": {"from": "a lantern-maker's stall", "name": "lanterns", "fresh": "a new string of lanterns, just hung",
                 "cries": ["Lanterns! One for every window you want to come home to!", "Brass and coloured glass! Lanterns!"],
                 "nose": "Your companion watches the new lanterns turn, its eyes full of little lights.",
                 "look": {"shape": "lanterns", "colors": [[0.98, 0.70, 0.30], [0.86, 0.36, 0.30], [0.42, 0.72, 0.66], [0.96, 0.86, 0.48]]}},
    "rugs": {"from": "a rug stall", "name": "rugs", "fresh": "a bale of rugs from the far hills",
             "cries": ["Rugs! A hundred years of walking in every one!", "Knotted by hand! Walk on it a lifetime!"],
             "nose": "Your companion turns round three times on the rug-seller's best rug and lies down. Nobody minds.",
             "look": {"shape": "rolls", "colors": [[0.62, 0.18, 0.16], [0.24, 0.30, 0.50], [0.56, 0.34, 0.16], [0.40, 0.20, 0.34]]}},
    "brass": {"from": "a brass stall", "name": "brass", "fresh": "brass trays, polished this morning",
              "cries": ["Brass! Polished till it shows your face!", "Trays and teapots! Brass that sings when you tap it!"],
              "nose": "Your companion meets its own face in a brass tray and is very surprised by it.",
              "look": {"shape": "pots", "colors": [[0.86, 0.66, 0.30], [0.74, 0.54, 0.24], [0.94, 0.78, 0.42]]}},
    "perfume": {"from": "a perfumer's stall", "name": "perfumes", "fresh": "rose water, new-made",
                "cries": ["Rose water! Orange flower! A drop for the wrist!", "Attar of roses! One drop lasts all evening!"],
                "nose": "One dab of rose water from the perfumer, and your companion smells very grand for the rest of the evening.",
                "look": {"shape": "bottles", "colors": [[0.92, 0.56, 0.66], [0.66, 0.50, 0.86], [0.96, 0.78, 0.42], [0.48, 0.76, 0.70]]}},
    "silk": {"from": "a silk stall", "name": "silk", "fresh": "silk from beyond the far hills",
             "cries": ["Silk! Feel how it pours!", "Silk, any colour you dream of!"],
             "nose": "Your companion rubs its cheek along a bolt of silk, slowly, eyes half shut.",
             "look": {"shape": "bolts", "colors": [[0.86, 0.30, 0.40], [0.30, 0.56, 0.72], [0.94, 0.80, 0.36], [0.50, 0.72, 0.42], [0.66, 0.40, 0.76]]}},
    "glass": {"from": "a glass stall", "name": "glass", "fresh": "blown glass, still a little warm",
              "cries": ["Glass! Hold it up to a lantern!", "Coloured glass! Every colour the evening's got!"],
              "nose": "Your companion sits under the glass stall where the colours fall on it, and won't come out for a while.",
              "look": {"shape": "bottles", "colors": [[0.40, 0.72, 0.86], [0.42, 0.80, 0.60], [0.86, 0.52, 0.30], [0.70, 0.58, 0.90]]}},
    "pots": {"from": "a potter's stall", "name": "pots", "fresh": "bowls and jugs, out of the kiln today",
             "cries": ["Bowls and jugs! Fired in the old kiln!", "Pots! Big enough for soup, small enough for salt!"],
             "nose": "Your companion puts its head in a big jug, then takes it out again, satisfied.",
             "look": {"shape": "pots", "colors": [[0.72, 0.42, 0.28], [0.62, 0.50, 0.36], [0.36, 0.52, 0.58]]}},
}
GOODS_OF_LABEL = {g["from"]: k for k, g in GOODS.items()}
# What a fresh-in basket is heaped with (the director draws it by the stall).
HEAPS = {"spice": [[0.86, 0.40, 0.18], [0.94, 0.70, 0.20], [0.62, 0.30, 0.16]],
         "pepper": [[0.24, 0.20, 0.18], [0.44, 0.58, 0.24], [0.70, 0.18, 0.14]],
         "saffron": [[0.92, 0.38, 0.10], [0.98, 0.56, 0.16]],
         "tea": [[0.34, 0.40, 0.20], [0.44, 0.30, 0.18], [0.28, 0.32, 0.16]],
         "figs": [[0.46, 0.24, 0.34], [0.96, 0.62, 0.24], [0.56, 0.30, 0.40]],
         "sweets": [[0.92, 0.72, 0.36], [0.98, 0.86, 0.60], [0.80, 0.52, 0.24]]}
for _k, _g in GOODS.items():
    _g["heap"] = HEAPS.get(_k) or _g["look"]["colors"]

# ── market talk: what the lane is saying about everywhere else ───────────────────────────────────────────────
ALWAYS = [
    "...and the fish come right up to the bank there, if you sit still long enough. The Riverbank, I mean.",
    "Snow so deep at Drifthallow your companion goes in nose and all.",
    "They say the lake at Stillglass shows things that aren't there. Trees, mostly.",
    "My aunt sat by the Hollow Fire in Dozewood a whole evening and came back yawning.",
    "A whole city made of bricks. Clickton. Even the people who go there come out bricks.",
    "In Bobbledown nothing has a corner. Nothing! I looked.",
    "Underroot's dark, but it's a kind dark. Take a light anyway.",
    "They put on shadow plays at Lanternfold, with the whole cliff for a screen.",
    "There's a canyon that sings back at you. Hollowsong. Shout your name and see.",
    "The fog at Steamhollow is so thick you could lose your own feet.",
    "Loftreach? Islands in the sky. Don't look down. No, do, it's lovely.",
    "The whole of Glyphfall is written down. You can read the paths as you walk them.",
    "Ohmstead hums. Like a pot on the boil, my brother says, but everywhere.",
    "At Lingerlong it's always the same afternoon. People go there to wait for each other.",
    "In Thimblewick you're the size of a beetle. The beetles are very polite about it.",
    "Nocthollow glows, all of it. You'll want to stay up.",
    "Farmeadow's one long road, and a castle at the end you can see the whole way.",
    "Glintwold was cut, not grown. Every hill has an edge to it.",
    "The tide at Ebbmere goes out and comes back in the time it takes to drink a tea.",
]
BAZAAR_TALK = [
    "Saturday's market day. Everything's fresher on a Saturday. Even the gossip.",
    "The fountain's never quite dark. It catches every lantern in the lane.",
    "My grandmother had this stall, and her grandmother before her.",
    "Call out for a stall when it's quiet. People come to see what the noise is.",
    "If you've been somewhere, set your things out on an empty pitch. People like to look.",
    "The fishmonger knows everybody. Everybody's fish, anyway.",
    "That alley off the west lane? Nobody goes down it. Nobody I know.",
    "Every road ends up here, sooner or later. Every road and everybody on it.",
    "Oren goes to the fountain for water now and then. Wait at his stall: he always comes running.",
    "Grandmother Ottoline sits by the fountain every so often and tells anyone who'll listen how it used to be a puddle.",
    "Tamsin's always borrowing Bryony's tools. Bryony pretends to mind.",
    "Nim the pedlar comes up the far road every few days. Never the same road twice running, some say.",
]
REMARKS = {
    "bd": "Something from Bobbledown! Not a corner on it, look.",
    "ck": "That's a Clickton brick, that is. Clicks if you look at it.",
    "dz": "From Dozewood? Careful, those make you sleepy just holding them.",
    "dh": "From Drifthallow! It's still cold, feel.",
    "eb": "Off the flats at Ebbmere. Smell that? That's the sea.",
    "hz": "Farmeadow! My mother kept hens like those.",
    "gw": "A glint from Glintwold. Turn it in the light, go on.",
    "gf": "A loose word from Glyphfall! Somebody's missing that.",
    "hs": "From Hollowsong. Hold it to your ear.",
    "lf": "Paper from Lanternfold! They cut those by lantern light.",
    "ll": "From Lingerlong? Somebody waited a long time for that.",
    "lr": "From Loftreach! It came a long way down.",
    "mz": "From the Maze? You found your way out, then.",
    "nh": "That's Nocthollow, that is. It'll glow when the lanterns go out.",
    "oh": "From Ohmstead! It's humming, listen.",
    "rb": "The Riverbank! Still damp, look.",
    "sh": "From Steamhollow. It's warm. Everything from there is warm.",
    "sg": "From Stillglass. Look how still it is.",
    "ru": "That's from the Ruin. Old as the arch, that is.",
    "tw": "From Thimblewick! Look how small. Look how small!",
    "ur": "From Underroot, under the great tree. Mind, it's not used to light.",
    "va": "From the Vale! Home, that is.",
    "bz": "Something off Nim's barrow! From the far road, that is. Beyond every map.",
    "fish": "A rare one! That deserves a tank, not my barrel. Don't tell the fishmonger.",
}
WORLDS = {"bd": "Bobbledown", "ck": "Clickton", "dz": "Dozewood", "dh": "Drifthallow", "eb": "Ebbmere",
          "hz": "Farmeadow", "gw": "Glintwold", "gf": "Glyphfall", "hs": "Hollowsong", "lf": "Lanternfold",
          "ll": "Lingerlong", "lr": "Loftreach", "mz": "the Maze", "nh": "Nocthollow", "oh": "Ohmstead",
          "rb": "the Riverbank", "sh": "Steamhollow", "sg": "Stillglass", "ru": "the Ruin", "tw": "Thimblewick",
          "ur": "Underroot", "va": "the Vale", "bz": "the far road"}
# built-in items that belong to one world (no prefix of their own)
KEYS = {"drowsy_blossom": "dz", "moss_mint": "dz", "sleepbud": "dz", "drowse_tea": "dz", "spark": "oh"}


def _seed(world):
    path = os.path.join(ROOT, "server", "priv", "world_seeds", world + ".json")
    try:
        return json.load(open(path))
    except (OSError, ValueError):
        return {}


def _get(d, *path):
    for p in path:
        if isinstance(d, dict):
            d = d.get(p)
        elif isinstance(d, list) and isinstance(p, int) and 0 <= p < len(d):
            d = d[p]
        else:
            return None
    return d


def _occ(world, path, fallback, lines, kinds=1, by_kind=None):
    """A rumour that's true on one UTC day in `every` (DayClock.occasional), with the numbers read from that world's
    own seed (so the gossip is about the same day that world has), else `fallback`."""
    rule = _get(_seed(world), *path) if path else None
    every, salt = fallback
    if isinstance(rule, dict) and isinstance(rule.get("every"), int):
        every, salt = rule["every"], int(rule.get("salt", 0))
    e = {"world": world, "kind": "occasional", "every": every, "salt": salt, "kinds": kinds}
    if by_kind:
        e["lines_by_kind"] = by_kind
    else:
        e["lines"] = lines
    return e


def rumours():
    out = [
        _occ("riverbank", ["riverbank", "current", "windfall"], (6, 23),
             ["Apples coming down the river at the Riverbank today, I'm told. Barrels of them, loose."]),
        _occ("drifthallow", ["dh_life", "ice", "clear"], (5, 23),
             ["The ice on Glasswater's clear as a window today, at Drifthallow. You can see the fish asleep under it."]),
        _occ("ebbmere", ["ebbmere", "sparkle"], (5, 23),
             ["The sand's sparkling at Ebbmere today, every footprint. Go before it stops."]),
        _occ("hollowsong", ["hs", "long_echo", "rule"], (5, 41),
             ["The canyon's slow today, at Hollowsong. Everything comes back twice, they say."]),
        _occ("nocthollow", ["nh", "bright", "rule", "occasional"], (6, 17),
             ["The Mere's bright tonight at Nocthollow. Every lily-light wide open."]),
        _occ("stillglass", ["stillglass", "kept_night"], (5, 23),
             ["Stillglass kept last night's stars in the water. In the daytime! My cousin saw it."]),
        _occ("underroot", ["ur_life", "lamplight"], (7, 61),
             ["Every window's lit under the great tree today. Everyone's home in Underroot."]),
        _occ("steamhollow", ["sh_life", "odd_days"], (6, 23), None, kinds=2, by_kind=[
            ["The mist's thin at Steamhollow today. You can see your own hand for once."],
            ["Paper lanterns floating on the Grand Soak at Steamhollow today. Nine of them, they say."]]),
        # Dozewood's Odd Nights: DayClock.occasional(day, 6, 2 kinds, salt 0), as OddNights.kind.
        {"world": "dozewood", "kind": "occasional", "every": 6, "salt": 0, "kinds": 2, "lines_by_kind": [
            ["Something enormous walked through Dozewood last night. In a nightcap, my neighbour swears."],
            ["The lamps are hanging from the ground in Dozewood tonight, so I'm told. Don't ask me how."]]},
        _occ("bobbledown", ["hangout", "daily_finds", 0, "rule", "occasional"], (9, 61),
             ["It's raining sugar in Bobbledown. Somebody bring a bag."]),
        _occ("lingerlong", ["hangout", "daily_finds", 1, "rule", "occasional"], (8, 120),
             ["There's bunting up at Lingerlong. It's somebody's birthday. Nobody knows whose."]),
        _occ("loftreach", ["hangout", "daily_finds", 0, "rule", "occasional"], (6, 1223),
             ["The wind's turned at Loftreach. There's a kite come down somewhere, blown all the way in."]),
    ]
    plays = _get(_seed("lanternfold"), "lanternfold", "bill", "plays") or []
    titles = [p["title"] for p in plays if isinstance(p, dict) and p.get("title")]
    if titles:
        # Tonight's bill at Lanternfold: LfStage.play_of(day, n) is DayClock.rotate(day, n, 1)
        out.append({"world": "lanternfold", "kind": "rotate", "names": titles,
                    "lines": ["They're doing “%s” at Lanternfold tonight. Get there early for a good rock to sit on.",
                              "“%s” is on at Lanternfold tonight, with the whole cliff for a screen."]})
    tide = _get(_seed("ebbmere"), "tide") or {}
    if tide:
        out.append({"world": "ebbmere", "kind": "tide",
                    "tide": {k: tide[k] for k in ("period_s", "epoch_s", "level_low", "level_high", "yield_level") if k in tide},
                    "lines_by_state": {
                        "low": ["The tide's right out at Ebbmere just now. You could walk to the far bar."],
                        "ebbing": ["Tide's going out at Ebbmere, I heard. Not long till it's right out."]}})
    return out


def person(r):
    hair = ["base:hair_short", "base:hair_long", "base:hair_spiky"]
    tops = ["base:tee", "base:tank"]
    skin = ["golden", "umber", "rose", "fair"]
    hair_c = ["bark", "chestnut", "wheat", "slate", "ember"]
    cloth = ["river", "clay", "moss", "violet", "stone", "gold"]
    eq = {"body": "base:body", "legwear": "base:pants", "outfit": r.choice(tops), "footwear": "base:shoes", "hair": r.choice(hair)}
    if r.random() < 0.3:
        eq["headwear"] = "base:headband"
    return {"equipped": eq, "colors": {"skin_tone": r.choice(skin), "hair_color": r.choice(hair_c), "top_color": r.choice(cloth),
                                       "legwear_color": r.choice(cloth), "footwear_color": r.choice(cloth), "headwear_color": r.choice(cloth)}}


def build(stalls, holders, special, sq_center, walkable):
    """See build_all: kept for callers that want only the market's own block and seats."""
    block, seats, _items = build_all(stalls, holders, special, sq_center, walkable)
    return block, seats


def build_all(stalls, holders, special, sq_center, walkable):
    """The `bazaar` block, the fountain-rim `seats`, and the four empty stalls turned into travellers' pitches (their
    type and label only: they stay exactly where they were). `stalls`/`holders` are the generator's prop dicts."""
    def dist(a, b):
        return math.hypot(a[0] - b[0], a[1] - b[1])

    trade = {"fish_stall", "tinker_stall", "carpenter_stall"}
    minded, pitches = [], []
    for st in stalls:
        pos = st["position"]
        near = [h for h in holders if dist(h["position"], pos) <= 31]
        if st["type"] in trade:
            continue
        if not near:
            pitches.append(st)
            continue
        h = near[0]
        if h["type"] != "stallholder":
            continue
        goods = GOODS_OF_LABEL.get(st["label"])
        if goods is None:
            continue
        face = h.get("facing", [0, 1])
        minded.append({"id": st["id"], "at": pos, "goods": goods, "holder": h["id"], "holder_at": h["position"],
                       "face": face, "plain": st["type"] == "stall"})

    # The empty stalls (no one has minded them for a while) become the travellers' pitches: a plain counter, a faded
    # linen awning, nothing else moved.
    pitch_list = []
    for st in pitches:
        st.update({"type": "stall", "label": "an empty pitch", "color": [0.80, 0.74, 0.62]})
        pitch_list.append({"id": st["id"], "at": st["position"]})
    assert len(pitch_list) == 4, "expected the souk's four empty stalls (got %d)" % len(pitch_list)

    # The fountain's rim: four places to sit, on the compass points but north (behind the basin, out of sight).
    seats = []
    cx, cy = sq_center
    r = 42.0
    for sid, (dx, dy), face in [("bz_rim_s", (0, 1), [0, 1]), ("bz_rim_sw", (-0.72, 0.70), [-1, 0]),
                                ("bz_rim_w", (-1, 0), [-1, 0]), ("bz_rim_e", (1, 0), [1, 0])]:
        at = [round(cx + dx * r), round(cy + dy * r)]
        off = [round(cx + dx * (r + 14)), round(cy + dy * (r + 14))]
        assert walkable(*at) and walkable(*off), sid
        seats.append({"id": sid, "at": at, "face": face, "off": off})

    shop_rng = random.Random(0xB1441)
    shoppers = [person(shop_rng) for _ in range(12)]

    block = {
        "stalls": minded,
        "goods": {k: {kk: vv for kk, vv in g.items() if kk != "from"} for k, g in GOODS.items()},
        "fresh": {
            "per_day": 3, "market_per_day": 6, "salt": 1441,
            # UTC day 0 (1 Jan 1970) was a Thursday; posmod(day, 7) == 2 is a Saturday.
            "market_day": {"weekday": 2},
            "notice": 230.0, "taste_reach": 60.0, "gap_s": 22.0,
            "lines": {
                "market_day": "It's market day. Every stall's out and the lane is full.",
                "noticed": "Your companion has caught a smell: %s.",
                "fresh_holder": "“%s. Have a look, there's plenty.”",
                "board": "A little chalk board: %s.",
            },
        },
        "talk": {
            "near": 70.0, "near_seated": 150.0, "holder_near": 64.0,
            "gap": [7.0, 15.0], "gap_seated": [3.5, 7.0], "show_s": 5.0,
            "today_share": 0.5,
            "always": ALWAYS, "bazaar": BAZAAR_TALK, "rumours": rumours(),
        },
        "cry": {
            "reach": 62.0, "warm_seconds": 120, "coins": 4, "base": 2, "per_crier": 2, "max_crowd": 7,
            "lines": {
                "first": "You call out for the stall. Heads turn, and people drift over to see.",
                "again": "You call out again.",
                "friend": "%s is calling out for %s.",
                "together": "Two voices carry further. The crowd at %s grows.",
                "paid": "The stallholder presses %d coins into your hand. “For your voice.”",
                "far": "Walk up to a stall to call out for it.",
                "thinned": "The crowd at the stall thins away.",
            },
        },
        "pitches": {
            "stalls": pitch_list, "reach": 52.0, "hold_seconds": 900, "max_items": 4,
            "worlds": WORLDS, "keys": KEYS, "remarks": REMARKS,
            "lines": {
                "free": "An empty pitch. Anyone who's been somewhere can set out what they've brought.",
                "set": "You lay out what you've brought from your travels. People slow down to look.",
                "mine": "Your pitch: %s.",
                "theirs": "%s's pitch: %s.",
                "packed": "You pack your things away again.",
                "nothing": "You've nothing from far off to set out. Bring something back from your travels.",
                "taken": "Somebody's set out here already.",
                "far": "Walk up to the pitch to set out your things.",
                "moved": "You move your things to this pitch.",
            },
        },
        "rim": {
            "seat_prefix": "bz_rim_",
            "lines": {"sit": "You sit on the fountain's rim and let the market go by. From here you hear everything."},
        },
        "turn": {"near": 46.0, "far": 64.0},
        "shoppers": shoppers,
    }
    # The keepers (names and rounds) and the visiting pedlar: tools/bazaar_keepers.py.
    spot = {"at": [round(sq_center[0] - 150), round(sq_center[1] - 10)],
            "barrow": [round(sq_center[0] - 150), round(sq_center[1] - 38)]}
    keepers, pedlar, items = BK.build(stalls, holders, special, minded, GOODS, sq_center, walkable, LRNG, spot)
    block["keepers"] = keepers
    block["pedlar"] = pedlar
    return block, seats, items
