"""LIVING IN THE BAZAAR (docs/worlds/bazaar.md): the data tools/gen_bazaar_world.py writes into the spec's `bazaar` block, and the
world's own items. One idea runs through all of it: the Bazaar is where every world's road ends up, so it is where things and
news from everywhere are seen, cried, smelled and talked over.
  * MARKET TALK (`talk`): people talk as you pass, and what they say is the news from every other world, worked out from those
    worlds' own shared clocks (their rules are read from their seeds here, so the gossip is true). You hear more sitting down.
  * WHO'S WHO (`people`): each keeper's own words, in the shop, out and about, and coming back; and three who keep no shop,
    Old Benedek with the orange barrow, Grandmother Ottoline on the High Terrace, and Nim.
  * FRESH IN (`fresh`, `goods`): every UTC day a few shops have something fresh in (more on market day, Saturday); your companion
    catches the smell, goes to look, and gets a taste or a sniff.
  * CRYING THE WARES (`cry`): Use a few steps back from a shop and you call out for it; a little crowd drifts over for everyone,
    bigger when friends call too, and thins away; the keeper's thanks once a UTC day (the server hook pays).
  * THE TRAVELLERS' PITCHES (`pitches`): four rugs where you set out what you have brought from other worlds, held a while under
    your name. To look at, never to sell.
  * THE PEDLAR (`pedlar`): one day in every four (DayClock.occasional, the same for everyone) Nim comes up the far road with a
    barrow and sets up in the square. Which road she came by is that day's kind, and decides the three curios on the barrow:
    trinkets, one each, for coins. The day before she comes the Bazaar says so.
Read by the world's director (gates-of-elyra/scripts/presentation/mechanics/worlds/bazaar.gd, over the pure
scripts/world/bz_almanac.gd) and its server hook (server/lib/server/worlds/bazaar.ex).
"""
import json
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

# ── what each shop calls out, what comes in fresh, and what the companion makes of it. `heap`: what the fresh-in basket holds. ──
GOODS = {
    "tea": {"name": "tea", "fresh": "smoky tea from the hill farms, fresh in", "heap": ["566b32", "704c2e", "9a4a2a"],
            "cries": ["Tea from the hill farms! Green, black and smoky!", "Smell before you buy! That's the rule here!"],
            "nose": "Your companion noses at a brick of tea and decides it smells like a long nap."},
    "baker": {"name": "bread and cakes", "fresh": "honey cakes, warm from the stones", "heap": ["ebb85c", "f6d998", "cc853d"],
              "cries": ["Honey cakes, warm from the stones!", "Sesame sweets! One for you, one for your friend!"],
              "taste": "Auntie Sefa breaks off a corner of honey cake. Your companion eats it in one go and sits, hopefully, for the rest."},
    "fishmonger": {"name": "fish", "fresh": "silver sprats, straight off the boat", "heap": ["a9c6cf", "7fa3b5", "dfe9e6"],
                   "cries": ["Fish! So fresh it's still surprised!", "Sprats! Silver sprats! A handful for the pot!"],
                   "taste": "Oren tosses a sprat. Your companion catches it without appearing to move."},
    "rods": {"name": "rods and bait", "fresh": "a box of floats, painted this morning", "heap": ["d8452a", "f3e6c4", "2f9a98"],
             "cries": ["Rods! Every one of them has caught something!", "Bait! Alive, mostly! Mind the lid!"],
             "nose": "Your companion puts a paw in the bait box. The bait box is not pleased. Hob is."},
    "tinker": {"name": "tools", "fresh": "a tray of odd brass, just sorted", "heap": ["dba84c", "bd8a3d", "f0c76b"],
               "cries": ["Mended while you wait! Or while you don't!", "Tools! They tell you when to stop!"],
               "nose": "Your companion meets its own face in a brass tray and is very surprised by it."},
    "carpenter": {"name": "furniture", "fresh": "a stool with all its legs, newly made", "heap": ["b57a45", "d9a86c", "8a5630"],
                  "cries": ["Chairs! Sit on them before you say anything!", "Tables! Beds! A house, if you've the wood!"],
                  "nose": "Your companion sniffs the shavings, sneezes, and is wearing one for the rest of the visit."},
    "potter": {"name": "pots", "fresh": "bowls and jugs, out of the kiln today", "heap": ["b86b47", "9e805c", "5c8594"],
               "cries": ["Bowls and jugs! Fired in the old kiln!", "Pots! Big enough for soup, small enough for salt!"],
               "nose": "Your companion puts its head in a big jug, then takes it out again, satisfied."},
    "glass": {"name": "glass", "fresh": "blown glass, still a little warm", "heap": ["66b8db", "6bcc99", "db854d", "b394e6"],
              "cries": ["Glass! Hold it up to a lantern!", "Coloured glass! Every colour the evening's got!"],
              "nose": "Your companion sits where the colours fall through the glass, and won't come out for a while."},
    "lamps": {"name": "lamps", "fresh": "a new string of lanterns, just hung", "heap": ["fab34c", "db5c4c", "6bb8a8"],
              "cries": ["Lanterns! One for every window you want to come home to!", "Brass and coloured glass! Lanterns!"],
              "nose": "Your companion watches the new lanterns turn, its eyes full of little lights."},
    "weaver": {"name": "rugs", "fresh": "a bale of rugs from the far hills", "heap": ["9e2e29", "3d4d80", "8f5729", "663357"],
               "cries": ["Rugs! A hundred years of walking in every one!", "Knotted by hand! Walk on it a lifetime!"],
               "nose": "Your companion turns round three times on Kasimir's best rug and lies down. Nobody minds."},
    "tailor": {"name": "clothes", "fresh": "silk from beyond the far hills", "heap": ["db4c66", "4c8fb8", "f0cc5c", "80b86b"],
               "cries": ["Silk! Feel how it pours!", "Coats! Capes! Turn round, that's you now!"],
               "nose": "Your companion rubs its cheek along a bolt of silk, slowly, eyes half shut."},
    "hatter": {"name": "hats", "fresh": "a stack of felt, still smelling of steam", "heap": ["b8352a", "5a3f7a", "e8a62e"],
               "cries": ["Hats! Your head's been waiting!", "A hat for every weather and two for none!"],
               "nose": "Zahra sets a hat on your companion. It sits perfectly still until somebody takes it off again."},
    "music": {"name": "instruments", "fresh": "new strings, wound last night", "heap": ["d9a86c", "f3e6c4", "8a5630"],
              "cries": ["Listen! No, listen! That's a drum, that is!", "Flutes! Pipes! Something to hum along to!"],
              "nose": "Your companion taps a drum, jumps, and taps it again to be sure."},
    "toys": {"name": "toys", "fresh": "spinning tops, still wet with paint", "heap": ["d8452a", "f0c94a", "1f5f9a", "6bcc99"],
             "cries": ["Tops! Kites! Things that go round!", "Toys! For anybody under a hundred!"],
             "nose": "A top spins past. Your companion goes after it, all the way under the counter."},
    "odd": {"name": "odd things", "fresh": "a crate nobody has opened yet", "heap": ["5a3f7a", "e8b23a", "2f7f86"],
            "cries": ["Oddments! I couldn't tell you what they're for!", "Things! Come and be puzzled!"],
            "nose": "Your companion sniffs at the unopened crate for a long time. The crate, it seems, sniffs back."},
    "gardener": {"name": "seeds and flowers", "fresh": "seedlings, up overnight", "heap": ["6f9a4a", "a8cf6a", "f3b0c0"],
                 "cries": ["Seeds! They know what to do!", "Seedlings! Take one home, it's asked for you!"],
                 "nose": "Your companion breathes on a seedling, very gently, and looks at you as if it had made it."},
}

# ── who's who: what each says at home, out and about (`out`), and coming back (`back`) ──────────────────────────────────
PEOPLE = {
    "tea": {"home": ["“Green, black or smoky? Smoky. Trust me.”", "“Smell before you buy. That's the rule here.”"],
            "out": ["“Fountain water makes the best tea. Don't ask me why.”"], "back": "“Here I am. The kettle never noticed.”"},
    "baker": {"home": ["“Honey cakes, love. Warm from the stones.”", "“You look like you need a sweet. Everyone does, about now.”"],
              "out": ["“I brought you a cake. Half a cake. It was a long walk.”"], "back": "“There. Now, who's hungry?”"},
    "fishmonger": {"home": ["“Fresh from the water? Let's have a look.”", "“I know everybody's fish. Not everybody, mind. Their fish.”"],
                   "out": ["“Just wetting the cloths. Fish like a damp cloth.”"],
                   "back": "“Coming, coming! Never leave fish alone, my mother said, and here I am.”"},
    "rods": {"home": ["“It's not the rod. It's a bit the rod.”", "“Sit still, look bored. They can't bear it.”"],
             "out": ["“Nothing in the fountain. I check most days.”"], "back": "“Any bites?”"},
    "tinker": {"home": ["“Bring me the makings and I'll make you something.”", "“A tinker's bench is never tidy. It's resting.”"],
               "out": ["“Something's rattling. It's round here somewhere.”"], "back": "“Sorry, sorry, borrowing. What can I make you?”"},
    "carpenter": {"home": ["“A house of your own? Bring me the wood and we'll talk.”", "“Measure twice, cut once, sweep up three times.”"],
                  "out": ["“That plank's been waiting for me all morning.”"], "back": "“Right here! What are we building?”"},
    "potter": {"home": ["“They all wobble a little. So do I.”", "“Mind that one, it's thinking of falling.”"],
               "out": ["“Good mud by the well. Very good mud.”"], "back": "“Don't shake hands with me.”"},
    "glass": {"home": ["“Hold it up. No, higher. There.”", "“You breathe out, and there's a bottle. I've never got used to it.”"],
              "out": ["“I only came out for the breeze.”"], "back": "“Back to the fire, then.”"},
    "lamps": {"home": ["“It's always a little bit evening in here.”", "“That one's been lit since my mother's time. I daren't blow it out.”"],
              "out": ["“That lamp wants trimming. So does that one.”"], "back": "“All lit. Come in, come in.”"},
    "weaver": {"home": ["“Knotted by hand. Walk on it a lifetime.”", "“A good rug forgives everything. Mud, tea, cats.”"],
               "out": ["“It should be bluer. Ilse says it is bluer. It is not bluer.”"], "back": "“A hundred years of dust, and more every day.”"},
    "tailor": {"home": ["“Every colour the evening's got, and a few it hasn't.”", "“Try it on. Clothes are for wearing, not for folding.”"],
               "out": ["“Look, in this light it's quite another blue.”"], "back": "“I'm here, I'm here. Something bright?”"},
    "hatter": {"home": ["“You've a very good head for it.”", "“It isn't too big. It's confident.”"],
               "out": ["“I like to see who's wearing what. It's work, really.”"], "back": "“Nobody touched the tall one? Good.”"},
    "music": {"home": ["“They're all in tune with each other. It took years.”", "“Go on, tap it. Everyone wants to.”"],
              "out": ["“Shh. Hear that? No, it's gone.”"], "back": "“It was a cart. Lovely cart, though.”"},
    "toys": {"home": ["“I test every one. Thoroughly. For days.”", "“If it doesn't go round, it goes up.”"],
             "out": ["“I'm not playing. I'm working. This is what it looks like.”"], "back": "“I won. What can I get you?”"},
    "odd": {"home": ["“I couldn't tell you what it's for. That's the price, though.”", "“It was here when I opened. So was I, I think.”"],
            "out": ["“Did I shut the shop, or is it still tomorrow?”"], "back": "“Ah. Was I gone long, or are you early?”"},
    "gardener": {"home": ["“They like you. They don't lean for everybody.”", "“Water it, and then leave it alone. That's the hard part.”"],
                 "out": ["“That orange tree's had a word with me. It wants more sun.”"], "back": "“They missed me. You can tell by the leaves.”"},
    "benedek": {"home": ["“I've been selling oranges since oranges were invented.”", "“Rest your feet a minute. Nobody hurries at my barrow.”",
                         "“The bottom one? You'd have to be braver than me.”"]},
    "ottoline": {"home": ["“When I was a girl the fountain was a puddle. A very nice puddle.”", "“I've seen this market every evening for longer than the arch has stood.”",
                          "“Sit, sit. Have you eaten?”"]},
}

# ── market talk: what the Bazaar is saying about everywhere else ─────────────────────────────────────────────────────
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
    "At Lingerlong it's always the same evening. People go there to wait for each other.",
    "In Thimblewick you're the size of an ant. The ants are very polite about it.",
    "Nocthollow glows, all of it. You'll want to stay up.",
    "Farmeadow's one long road, and a castle at the end you can see the whole way.",
    "Glintwold was cut, not grown. Every hill has an edge to it.",
    "The tide at Ebbmere goes out and comes back in the time it takes to drink a tea.",
]
BAZAAR_TALK = [
    "Saturday's market day. Everything's fresher on a Saturday. Even the gossip.",
    "The fountain's never quite dark. It catches every lamp in the square.",
    "My grandmother shopped here, and her grandmother before her.",
    "Call out for a shop when it's quiet. People come to see what the noise is.",
    "If you've been somewhere, set your things out on an empty rug. People like to look.",
    "The fishmonger knows everybody. Everybody's fish, anyway.",
    "That alley past Bryony's wood yard? Nobody goes down it. Nobody I know.",
    "Every road ends up here, sooner or later. Every road and everybody on it.",
    "If there's a board on the counter, they've only stepped out. Nobody here can stay away long.",
    "Grandmother Ottoline sits up on the High Terrace and tells anyone who'll listen how the fountain used to be a puddle.",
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


# ── the pedlar's curios (the world's own items, ids 1440-1448) ───────────────────────────────────────────────────────
# `road`: which road brings it. Trinkets: nobody buys them back, but you can trade them, and set them out on a pitch.
ITEMS = [
    {"id": 1440, "key": "bz_brass_compass", "name": "Brass Compass", "category": "trinket", "color": [0.86, 0.66, 0.30],
     "road": 0, "price": 14, "line": "It doesn't point north. It points the way you came."},
    {"id": 1441, "key": "bz_painted_fan", "name": "Painted Fan", "category": "trinket", "color": [0.86, 0.40, 0.42],
     "road": 0, "price": 10, "line": "Painted with a city nobody here has heard of. Open it slowly."},
    {"id": 1442, "key": "bz_salt_star", "name": "Salt Star", "category": "trinket", "color": [0.94, 0.90, 0.84],
     "road": 0, "price": 8, "line": "Grown in a salt pan, all by itself. Lick it if you must."},
    {"id": 1443, "key": "bz_felt_mouse", "name": "Felt Mouse", "category": "trinket", "color": [0.64, 0.58, 0.54],
     "road": 1, "price": 8, "line": "Made by a shepherd's grandmother, in the long snows. It has a very kind face."},
    {"id": 1444, "key": "bz_snow_globe", "name": "Snow Globe", "category": "trinket", "color": [0.62, 0.80, 0.94],
     "road": 1, "price": 16, "line": "A village in the passes, and it's always just begun to snow."},
    {"id": 1445, "key": "bz_horn_whistle", "name": "Carved Whistle", "category": "trinket", "color": [0.84, 0.74, 0.56],
     "road": 1, "price": 10, "line": "The goatherds call to each other with these, valley to valley."},
    {"id": 1446, "key": "bz_bottled_ship", "name": "Ship in a Bottle", "category": "trinket", "color": [0.50, 0.70, 0.62],
     "road": 2, "price": 18, "line": "Nobody knows how it got in. The ship doesn't either."},
    {"id": 1447, "key": "bz_pink_conch", "name": "Pink Conch", "category": "trinket", "color": [0.96, 0.70, 0.66],
     "road": 2, "price": 10, "line": "Hold it to your ear. That's a sea you've never been to."},
    {"id": 1448, "key": "bz_woven_star", "name": "Woven Star", "category": "trinket", "color": [0.84, 0.76, 0.42],
     "road": 2, "price": 8, "line": "Island children weave these from beach grass, for luck on a long trip."},
]
ROADS = [
    {"name": "the salt road", "tag": "up the salt road, from the deserts in the east",
     "tales": ["“Salt flats so white you walk on your own shadow. I've brought a bit of it back.”",
               "“There's a city out east where every roof's a garden. They gave me the fan for a song. A real song: I had to sing it.”"]},
    {"name": "the snow road", "tag": "down the snow road, over the passes in the north",
     "tales": ["“Snow up to the barrow's axles in the passes. The goats were very patient with me.”",
               "“There's a village up there where it starts to snow the moment you arrive. They're used to it.”"]},
    {"name": "the sea road", "tag": "along the sea road, from the islands in the south",
     "tales": ["“Three islands, two boats and one very seasick pedlar. Worth it.”",
               "“On the islands the children weave you a star when you leave, so you'll find your way back.”"]},
]


def build(shops, pitches, pedlar_at, barrow_at):
    """The `bazaar` block and the world's `items`. `shops`: the spec's (id, at); `pitches`: [{id, at}]."""
    rgb = lambda h: [round(int(h[i:i + 2], 16) / 255, 2) for i in (0, 2, 4)]
    block = {
        # (a shop is called out for from in front of it: `holder_at` is where its crowd gathers)
        "stalls": [{"id": s["id"], "at": [s["at"][0], s["at"][1] - 16], "holder_at": s["at"], "goods": s["id"]} for s in shops],
        "goods": {k: dict(g, heap=[rgb(h) for h in g["heap"]]) for k, g in GOODS.items()},
        "people": PEOPLE,
        "fresh": {
            "per_day": 3, "market_per_day": 6, "salt": 1441,
            # UTC day 0 (1 Jan 1970) was a Thursday; posmod(day, 7) == 2 is a Saturday.
            "market_day": {"weekday": 2},
            "notice": 230.0, "taste_reach": 60.0, "gap_s": 22.0,
            "lines": {"market_day": "It's market day. Nobody's stepping out, and everything's fresh in.",
                      "noticed": "Your companion has caught a smell: %s."},
        },
        "talk": {
            "near": 90.0, "near_seated": 170.0, "gap": [7.0, 15.0], "gap_seated": [3.5, 7.0], "show_s": 5.0,
            "today_share": 0.5, "always": ALWAYS, "bazaar": BAZAAR_TALK, "rumours": rumours(),
        },
        "cry": {
            "reach": 112.0, "warm_seconds": 120, "coins": 4, "base": 2, "per_crier": 2, "max_crowd": 7,
            "lines": {
                "first": "You call out for the shop. Heads turn, and people drift over to see.",
                "again": "You call out again.",
                "friend": "%s is calling out for the %s.",
                "together": "Two voices carry further. The crowd grows.",
                "paid": "The keeper presses %d coins into your hand. “For your voice.”",
                "far": "Walk up to a shop to call out for it.",
                "out": "There's nobody minding it just now.",
                "thinned": "The crowd at the shop thins away.",
            },
        },
        "pitches": {
            "stalls": pitches, "reach": 56.0, "hold_seconds": 900, "max_items": 4,
            "worlds": WORLDS, "keys": KEYS, "remarks": REMARKS,
            "lines": {
                "set": "You lay out what you've brought from your travels. People slow down to look.",
                "theirs": "%s's pitch: %s.",
                "packed": "You pack your things away again.",
                "nothing": "You've nothing from far off to set out. Bring something back from your travels.",
                "taken": "Somebody's set out here already.",
                "far": "Walk up to the rug to set out your things.",
            },
        },
        "pedlar": {
            "name": "Nim", "every": 4, "salt": 1447,
            "at": pedlar_at, "barrow": barrow_at, "reach": 60.0, "notice": 220.0,
            "roads": [dict(r, stock=[it["key"] for it in ITEMS if it["road"] == i]) for i, r in enumerate(ROADS)],
            "prices": {it["key"]: it["price"] for it in ITEMS},
            "lines": {it["key"]: it["line"] for it in ITEMS},
            "words": {
            "label": "Nim the pedlar",
            "arrive": "There's a barrow by the fountain today: Nim the pedlar has come %s.",
            "greet": ["“Come and look! Nothing here is from anywhere you've been.”",
                      "“Things from the far road, friend. Every one of them came a long way to meet you.”"],
            "smell": "Your companion sniffs at the pedlar's barrow for a long time. It smells of a hundred roads.",
            "bought": "Nim wraps the %s in a scrap of cloth and hands it over. %d coins.",
            "bought_friend": "%s buys a %s from the pedlar.",
            "have": "“You've one of those already, love. Leave one for the next traveller.”",
            "coins": "“A few coins short. I'll be back, and so will you.”",
            "gone": "The pedlar's packed up and gone on. She'll be back.",
            "far": "Walk up to the pedlar's barrow.",
            "due": ["The pedlar's due tomorrow, they say. Comes up the far road with a barrow full of wonders.",
                    "Nim the pedlar's coming tomorrow. Save a few coins."],
            "here": ["The pedlar's in! By the fountain. Go and look before she's gone.",
                     "Nim's set up her barrow by the fountain. Things from beyond the map, she says."],
        },
        },
    }
    return block, [{k: v for k, v in it.items() if k not in ("road", "price", "line")} for it in ITEMS]
