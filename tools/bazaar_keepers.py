"""THE BAZAAR's keepers and its visiting pedlar (docs/worlds/bazaar.md, "The keepers and the pedlar"): data that
tools/bazaar_living.py puts into the spec's `bazaar` block (`names`, `keepers`, `pedlar`) and the world's own items.

  * NAMED STALLHOLDERS (`names`): every keeper in the lane has a name and a trade that matches what their stall sells
    ("Hessa the spice-seller"), shown when you look at them.
  * ROUTINES (`keepers`): twelve of them (the fishmonger, the tinker, the carpenter, the colour merchant, and eight
    others along the way in and round the square) have a round of their own on the shared clock: a walk to the fountain,
    a word with a neighbour, sweeping the lane, beating a rug, crying their wares from the lane. Every round is the
    same `cycle_s` long, so where a keeper is at any moment is a pure function of the server's clock (BzKeepers): the
    same for everyone. Each walk is a route planned here through the lane (A* over the walkable grid, kept off the
    walls and the stalls, then pulled tight), so nobody walks through a wall. On market day nobody leaves their stall.
    The trade keepers' stalls serve whether they're there or not (the stall is where the trade happens); while they're
    off, the one you're waiting for comes back when you walk up to the stall.
  * THE PEDLAR (`pedlar`): one day in every four (DayClock.occasional, the same for everyone) Nim comes up the far road
    with a barrow and sets up in the square, by the fountain. Which road she came by (salt, snow, sea) is that day's
    kind, and decides the three curios on the barrow: small things from beyond every map, sold for coins (8 to 18), one
    each (the server won't sell you one you already have). They're trinkets: the fishmonger won't buy them back, but
    you can trade them, and set them out on a traveller's pitch ("from the far road"). The day before she comes the
    lane says so.
"""
import heapq
import math

# ── names: everyone who minds a stall ───────────────────────────────────────────────────────────────────
TRADE_NAMES = {
    "fish_buyer": ("Oren", "fishmonger"),
    "crafter": ("Tamsin", "tinker"),
    "carpenter": ("Bryony", "carpenter"),
    "shopkeeper": ("Ilse", "colour merchant"),
}
ROLE_OF_GOODS = {"spice": "spice-seller", "pepper": "pepper-seller", "saffron": "saffron-seller", "tea": "tea-seller",
                 "figs": "fruit-seller", "sweets": "sweet-seller", "lanterns": "lantern-maker", "rugs": "rug-seller",
                 "brass": "brass-seller", "perfume": "perfumer", "silk": "silk-seller", "glass": "glass-blower",
                 "pots": "potter"}
NAME_POOL = ["Anwen", "Joss", "Ruthie", "Fennick", "Nell", "Idris", "Cobb", "Elsabet", "Rafe", "Dilys",
             "Tobiah", "Hanne", "Garrick", "Mirela", "Sol", "Bettany", "Petra", "Ambrose", "Wren", "Lukas",
             "Agathe", "Emrys", "Clem", "Vesna", "Hob", "Ines", "Osric", "Tilde", "Barnaby", "Noor", "Edda", "Silas",
             "Greta", "Ivo", "Perrin", "Odile", "Bram", "Sunniva", "Teague", "Mabli"]
# Neighbours the cast's visits name, so they're named the same here.
FIXED_NAMES = {"holder_7": "Marta", "holder_29": "Yusuf"}

# ── the twelve with a round of their own ───────────────────────────────────────────────────────────────────
# id: the stallholder prop. `beats`: (what, where, stay seconds). where: "fountain" (a spot at the fountain's edge),
# "visit:<holder>" (in front of a neighbour), "sweep"/"cry"/"beat"/"measure" (a few steps out into the lane).
CAST = {
    "holder_9": {"name": "Oren", "beats": [("fountain", "fountain", 70)], "lines": {
        "home": ["“Fresh from the water? Let's have a look.”", "“I know everybody's fish. Not everybody, mind. Their fish.”"],
        "fountain": ["“Ice for the barrel. Well, cold water. Well, it's the thought.”", "“Just wetting the cloths. Fish like a damp cloth.”"],
        "back": "“Coming, coming! Never leave fish alone, my mother said, and here I am.”"}},
    "holder_10": {"name": "Tamsin", "beats": [("visit", "visit:holder_8", 80)], "lines": {
        "home": ["“Bring me the makings and I'll make you something.”", "“A tinker's bench is never tidy. It's resting.”"],
        "visit": ["“Can I borrow your little plane, Bryony? Mine's gone blunt.”", "“Have you a nail the length of my thumb? No, the other thumb.”"],
        "back": "“Sorry, sorry, borrowing. What can I make you?”"}},
    "holder_8": {"name": "Bryony", "beats": [("measure", "measure", 60)], "lines": {
        "home": ["“A house of your own? Bring me the wood and we'll talk.”", "“Measure twice, cut once, sweep up three times.”"],
        "measure": ["“Forty hands, near enough. Somebody's going to want a house this wide.”", "“Hold still, lane. I'm measuring you.”"],
        "visited": ["“Again, Tamsin? Bring it back sharper than you took it.”", "“Top drawer, left. Mind the saw.”"],
        "back": "“Right here! What are we building?”"}},
    "color_merchant": {"name": "Ilse", "beats": [("swatch", "fountain", 60)], "lines": {
        "home": ["“Every colour the evening's got, and a few it hasn't.”", "“Try it on. Colour's for wearing, not for keeping in a jar.”"],
        "swatch": ["“Look, in the fountain light it's quite another blue.”", "“Hold it to the water. See? It changes its mind.”"],
        "back": "“I'm here, I'm here. Something bright?”"}},
    "holder_13": {"name": "Auntie Sefa", "beats": [("sweep", "sweep", 50), ("visit", "visit:holder_14", 70)], "lines": {
        "home": ["“Honey cakes, love. Warm from the stones.”", "“You look like you need a sweet. Everyone does, about now.”"],
        "sweep": ["“The whole lane comes past my stall, and every one of them brings sand.”", "“Sweep, sweep. The lane's never clean, but it's cleaner.”"],
        "visit": ["“Lio, what's that smell? No, the other one.”", "“I brought you a cake, Lio. Half a cake. It was a long walk.”"]}},
    "holder_14": {"name": "Lio", "beats": [("fountain", "fountain", 80)], "lines": {
        "home": ["“Rose water, orange flower. A drop for the wrist?”", "“Scent is just a memory you can carry about.”"],
        "fountain": ["“A drop of fountain water in the rose water. That's the secret. Don't tell.”", "“The fountain smells of every lantern in the lane. Can't bottle that. I've tried.”"],
        "visited": ["“Sefa! It's jasmine. It's always jasmine.”", "“Half a cake is a whole kindness, Sefa.”"]}},
    "holder_5": {"name": "Hessa", "beats": [("cry", "cry", 45), ("visit", "visit:holder_7", 60)], "lines": {
        "home": ["“Smell before you buy. That's the rule here.”", "“My cumin's from the far side of the far hills.”"],
        "visit": ["“Marta, hold a bowl up to your lantern for me. I want to see the colour.”", "“Your glass is too pretty. It's distracting my customers.”"]}},
    "holder_2": {"name": "Old Benedek", "beats": [("fountain", "fountain", 110)], "lines": {
        "home": ["“Figs. Sweet figs. I've been selling figs since figs were invented.”", "“Sit down a minute, if you like. Nobody hurries at my stall.”"],
        "fountain": ["“Just resting my feet. They've walked this lane sixty years.”", "“My stall can mind itself a while. Figs don't run off.”"]}},
    "holder_23": {"name": "Pim", "beats": [("fountain", "fountain", 60), ("sweep", "sweep", 40)], "lines": {
        "home": ["“Tea from the hill farms. A brick lasts a whole winter.”", "“Green, black or smoky? Smoky. Trust me.”"],
        "fountain": ["“Water for the kettle. Fountain water makes the best tea. Don't ask me why.”"],
        "sweep": ["“Tea leaves everywhere. Every day. Where do they come from?”"]}},
    "holder_30": {"name": "Zahra", "beats": [("visit", "visit:holder_29", 60), ("fountain", "fountain", 60)], "lines": {
        "home": ["“Saffron. A thread of gold for every pot.”", "“This season's, just in. A little goes a long way.”"],
        "visit": ["“Yusuf, have you change for a big coin? A very big coin?”", "“Your pepper's making my saffron sneeze, Yusuf.”"],
        "fountain": ["“I like to watch the lanterns in the water. Everyone needs a minute.”"]}},
    "holder_37": {"name": "Grandmother Ottoline", "beats": [("fountain", "fountain", 120)], "lines": {
        "home": ["“Sit, sit. Have you eaten? Have some tea.”", "“I've seen this market every evening for longer than the arch has stood.”"],
        "fountain": ["“When I was a girl this fountain was a puddle. A very nice puddle.”", "“The children used to throw coins in. Now they throw them at the sweet stall.”"]}},
    "holder_41": {"name": "Kasimir", "beats": [("beat", "beat", 60)], "lines": {
        "home": ["“Knotted by hand. Walk on it a lifetime.”", "“A good rug forgives everything. Mud, tea, cats.”"],
        "beat": ["“Thwack. A hundred years of dust, and more every day.”", "“Stand back, friend. This one's got a whole desert in it.”"]}},
}
TRADE_IDS = {"holder_8", "holder_9", "holder_10", "color_merchant"}
FOUNTAIN_ANGLES = [-90, -125, -55, -155, -25, 35, 62, 155]   # degrees; the rim seats are at 0, 90, 136 and 180
FOUNTAIN_R = 56.0
CYCLE_S = 1200
SPEED = 34.0
RECALL_NEAR = 90.0

# ── the pedlar ─────────────────────────────────────────────────────────────────────────────────────────────
# Her curios (the world's own items, ids 1440-1459). `road`: which road brings it. Trinkets, so the fishmonger won't
# buy them back; prices are the colour merchant's scale (a dye is 30 to 45), so a curio is a treat, not a fortune.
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
PEDLAR_LOOK = {"equipped": {"body": "base:body", "legwear": "base:pants", "outfit": "base:tee", "footwear": "base:shoes",
                            "hair": "base:hair_long", "headwear": "base:headband"},
               "colors": {"skin_tone": "golden", "hair_color": "slate", "top_color": "violet",
                          "legwear_color": "clay", "footwear_color": "stone", "headwear_color": "gold"}}


def _dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


class Router:
    """Routes through the lane: A* over a 10 px grid of places a body fits (well inside the walls, clear of every
    solid prop by `pad`), then pulled tight (a straight run wherever the whole run is clear)."""

    def __init__(self, walkable, solids, pad=12.0, cell=10.0):
        self.walkable = walkable
        self.solids = solids  # [(x, y, r)]
        self.pad = pad
        self.cell = cell

    def clear(self, x, y, ends=()):
        if not all(self.walkable(x + dx, y + dy) for dx in (-16, 0, 16) for dy in (-16, 0, 16)):
            return False
        near_end = any(_dist((x, y), e) < 30 for e in ends)
        for sx, sy, r in self.solids:
            if math.hypot(x - sx, y - sy) < r + (4 if near_end else self.pad):
                return False
        return True

    def route(self, a, b):
        c = self.cell
        ends = (a, b)
        start = (round(a[0] / c), round(a[1] / c))
        goal = (round(b[0] / c), round(b[1] / c))
        openq = [(0.0, start)]
        came = {start: None}
        cost = {start: 0.0}
        while openq:
            _, cur = heapq.heappop(openq)
            if cur == goal:
                break
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                nb = (cur[0] + dx, cur[1] + dy)
                if nb in cost and cost[nb] <= cost[cur] + math.hypot(dx, dy):
                    continue
                if nb != goal and not self.clear(nb[0] * c, nb[1] * c, ends):
                    continue
                cost[nb] = cost[cur] + math.hypot(dx, dy)
                came[nb] = cur
                heapq.heappush(openq, (cost[nb] + math.hypot(goal[0] - nb[0], goal[1] - nb[1]), nb))
        assert goal in came, "no route from %s to %s" % (a, b)
        cells = []
        n = goal
        while n is not None:
            cells.append((n[0] * c, n[1] * c))
            n = came[n]
        cells.reverse()
        pts = [tuple(a)] + cells[1:-1] + [tuple(b)]
        # pull tight
        out = [pts[0]]
        i = 0
        while i < len(pts) - 1:
            j = len(pts) - 1
            while j > i + 1 and not self.line_clear(pts[i], pts[j], ends):
                j -= 1
            out.append(pts[j])
            i = j
        return [[round(p[0]), round(p[1])] for p in out]

    def line_clear(self, p, q, ends):
        n = max(1, int(_dist(p, q) / 4))
        for k in range(n + 1):
            t = k / n
            x, y = p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t
            if _dist((x, y), p) < 6 or _dist((x, y), q) < 6:
                continue
            if not self.clear(x, y, ends):
                return False
        return True


def _length(path):
    return sum(_dist(path[i], path[i + 1]) for i in range(len(path) - 1))


def build(stalls, holders, special, minded, goods, sq_center, walkable, rng, pedlar_spot):
    """`names`, `keepers` and `pedlar` for the `bazaar` block, and the world's `items`. `minded` is the minded stalls
    (bazaar_living's list), `goods` its GOODS."""
    by_id = {h["id"]: h for h in holders + special}
    goods_of = {m["holder"]: m["goods"] for m in minded}
    stall_of = {m["holder"]: m["at"] for m in minded}
    for h in holders:
        if h["id"] not in stall_of:
            near = [s for s in stalls if _dist(s["position"], h["position"]) <= 31]
            if near:
                stall_of[h["id"]] = near[0]["position"]
    shop = next(p for p in special if p["id"] == "shop_stall")
    stall_of["color_merchant"] = shop["position"]

    # names: the cast's own, the trade keepers', then the pool in lane order
    names = {}
    pool = list(NAME_POOL)
    for h in holders + [by_id["color_merchant"]]:
        hid = h["id"]
        if h["type"] in TRADE_NAMES:
            nm, role = TRADE_NAMES[h["type"]]
        else:
            role = ROLE_OF_GOODS.get(goods_of.get(hid, ""), "stallholder")
            nm = CAST[hid]["name"] if hid in CAST else (FIXED_NAMES.get(hid) or pool.pop(0))
        names[hid] = {"name": nm, "role": role}
    taken = {c["name"] for c in CAST.values()} | set(FIXED_NAMES.values()) | {n for n, _r in TRADE_NAMES.values()}
    assert not (taken & set(NAME_POOL)), "a cast name is in the pool"
    used = [v["name"] for v in names.values()]
    assert len(used) == len(set(used)), "two keepers share a name"

    solids = [(s["position"][0], s["position"][1], s.get("collision_radius", 8)) for s in stalls + special if s.get("solid")]
    solids.append((pedlar_spot["barrow"][0], pedlar_spot["barrow"][1] + 4, 22))
    router = Router(walkable, solids)
    cx, cy = sq_center
    fountain_spots = []
    for ang in FOUNTAIN_ANGLES:
        a = math.radians(ang)
        p = [round(cx + math.cos(a) * FOUNTAIN_R), round(cy + math.sin(a) * FOUNTAIN_R)]
        assert router.clear(*p), "fountain spot %s isn't clear" % p
        fountain_spots.append((p, [round(-math.cos(a), 2), round(-math.sin(a), 2)]))

    keepers = []
    next_fountain = 0
    for k, (hid, c) in enumerate(CAST.items()):
        h = by_id[hid]
        home = h["position"]
        face = h.get("facing", [0, 1])
        out = [face[0], face[1]]
        side = [-out[1], out[0]]
        beats = []
        # spread the rounds out over the cycle: keeper k starts its first beat a fraction of the way round
        t = (k * 389 + 40) % CYCLE_S
        for what, where, stay in c["beats"]:
            beat = {"do": what, "stay": stay}
            if where == "fountain":
                spot, fface = fountain_spots[next_fountain % len(fountain_spots)]
                next_fountain += 1
                beat["path"] = router.route(home, spot)
                beat["face"] = fface
            elif where.startswith("visit:"):
                other = by_id[where[6:]]
                oface = other.get("facing", [0, 1])
                spot = [round(other["position"][0] + oface[0] * 20 + (oface[1] * 10)),
                        round(other["position"][1] + oface[1] * 20 - (oface[0] * 10))]
                beat["path"] = router.route(home, spot)
                beat["face"] = [round(other["position"][0] - spot[0]), round(other["position"][1] - spot[1])]
                beat["with"] = other["id"]
            else:
                # a few steps out into the lane, then pacing to and fro there (sweeping, beating a rug, measuring)
                outd = {"sweep": 16, "cry": 22, "beat": 26, "measure": 30}[what]
                spread = {"sweep": 14, "cry": 0, "beat": 6, "measure": 40}[what]
                spot = [round(home[0] + out[0] * outd), round(home[1] + out[1] * outd)]
                assert router.clear(*spot, ends=(home, spot)), "%s's %s spot isn't clear" % (hid, what)
                beat["path"] = [list(home), spot]
                beat["face"] = out if what in ("cry",) else ([side[0], side[1]] if what == "measure" else [-out[0], -out[1]])
                if spread:
                    a = [round(spot[0] - side[0] * spread), round(spot[1] - side[1] * spread)]
                    b = [round(spot[0] + side[0] * spread), round(spot[1] + side[1] * spread)]
                    assert router.clear(*a, ends=(spot,)) and router.clear(*b, ends=(spot,)), "%s's %s room" % (hid, what)
                    beat["pace"] = [a, b]
                    beat["pace_s"] = {"sweep": 2.5, "beat": 1.25, "measure": 7.5}[what]
                    # a whole number of turns, so the pacing ends where it began (in the middle)
                    turn = beat["pace_s"] * 2
                    beat["stay"] = stay = round(stay / turn) * turn
                if what == "beat":
                    beat["face"] = out
            dur = _length(beat["path"]) / SPEED * 2 + stay
            start = t % CYCLE_S
            if start + dur >= CYCLE_S - 10:
                start = CYCLE_S - 20 - dur
            beat["at"] = round(start)
            t = start + CYCLE_S // 2
            beats.append(beat)
        beats.sort(key=lambda b: b["at"])
        for i in range(len(beats) - 1):
            d0 = _length(beats[i]["path"]) / SPEED * 2 + beats[i]["stay"]
            assert beats[i]["at"] + d0 + 60 < beats[i + 1]["at"], "%s's beats overlap" % hid
        keepers.append({"id": hid, "home": list(home), "face": face, "trade": hid in TRADE_IDS,
                        "stall_at": list(stall_of.get(hid, home)), "beats": beats, "lines": c["lines"]})

    pedlar = {
        "name": "Nim", "role": "the far-road pedlar",
        "every": 4, "salt": 1447,
        "at": pedlar_spot["at"], "face": [0, 1], "barrow": pedlar_spot["barrow"], "reach": 56.0, "notice": 220.0,
        "look": PEDLAR_LOOK,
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
    }
    items = [{k: v for k, v in it.items() if k not in ("road", "price", "line")} for it in ITEMS]
    return {"names": names, "keepers": keepers, "speed": SPEED, "cycle_s": CYCLE_S, "recall_near": RECALL_NEAR}, pedlar, items
