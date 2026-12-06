"""
Pixel art for THE BAZAAR's visiting pedlar (docs/worlds/bazaar.md, "The keepers and the pedlar").

  * barrow(): Nim's barrow, which stands in the square on the days she comes: a two-wheeled wooden cart under a striped
    canopy on two poles, bundles and a rolled rug in it, a little lantern hung from the canopy's corner. Its foot (where
    the wheels meet the ground) is at BARROW_FOOT.
  * the curios (items, 16 x 16): a brass compass, a painted fan, a salt star (the salt road); a felt mouse, a snow globe,
    a carved whistle (the snow road); a ship in a bottle, a pink conch, a woven star (the sea road).

Every icon is an ASCII map (one character a pixel, '.' clear) with its own little palette, so it reads at a glance and
re-running reproduces every pixel. Baked by gates-of-elyra/tools/gen_bazaar_art.py.
"""

from PIL import Image

OUT = (52, 34, 24, 255)


def _hex(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def _from_map(rows, pal):
    h = len(rows)
    w = max(len(r) for r in rows)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != "." and ch != " ":
                px[x, y] = pal[ch]
    return img


# ── the curios ─────────────────────────────────────────────────────────────────────────────────────────────

COMPASS = [
    "......oooo......",
    ".....oyyyyo.....",
    "...oooyooyooo...",
    "..oyyyyyyyyyyo..",
    ".oyywwwwwwwwyyo.",
    ".oywwwwrwwwwwyo.",
    "oyywwwwrrwwwwyyo",
    "oywwwwwrrwwwwwyo",
    "oywwwwwkkwwwwwyo",
    "oywwwwwbbwwwwwyo",
    "oyywwwwbwwwwwyyo",
    ".oywwwwwwwwwwyo.",
    ".oyywwwwwwwwyyo.",
    "..oyyyyyyyyyyo..",
    "...oodddddddo...",
    ".....oooooo.....",
]
FAN = [
    "................",
    "....o.o.o.o.....",
    "..oprpwprpwpo...",
    ".oprpwpbpwprpo..",
    "oprpwpbgbpwprpo.",
    "oppwpbgggbpwppo.",
    ".oppwpbgbpwppo..",
    "..oppwpbpwppo...",
    "...oppwpwppo....",
    "....oppwppo.....",
    ".....oppppo.....",
    "......oppo......",
    ".......ko.......",
    "......kyk.......",
    ".......k........",
    "................",
]
SALT = [
    ".......o........",
    "......owo.......",
    "......owo.......",
    ".....owwwo......",
    "oo...owgwo...oo.",
    "owwoowwgwwoowwo.",
    ".owwwwwgwwwwwo..",
    "..owwgggggwwo...",
    "...owwwgwwwo....",
    "..owwwwgwwwwo...",
    ".owwwoowoowwwo..",
    ".owwo..o..owwo..",
    ".owo.......owo..",
    ".oo.........oo..",
    "................",
    "................",
]
MOUSE = [
    "................",
    "................",
    "...oo...........",
    "..oppo..........",
    "..opgoooo.......",
    "...oggggggoo....",
    "..ogkgggggggo...",
    ".oggggggggggo...",
    "opgggggggggggo..",
    ".ooggggggggggo..",
    "...oggggggggo.o.",
    "....oooooooo.ob.",
    "....o.o..o.o.b..",
    "............b...",
    "................",
    "................",
]
GLOBE = [
    ".....oooooo.....",
    "...oowwwwwwoo...",
    "..owlwwwwwwwwo..",
    ".owlwwwwlwwwwwo.",
    ".owwwwwrwwwlwwo.",
    "owwwwwrrrwwwwwwo",
    "owwlwwrcrwwwwlwo",
    "owwwwwwdwwwwwwwo",
    "owwwssssssswwwwo",
    ".owsssssssssswo.",
    ".owwssssssssswo.",
    "..oowwwwwwwwoo..",
    "...oooooooooo...",
    "..oyyyyyyyyyyo..",
    "..oyddddddddyo..",
    "...oooooooooo...",
]
WHISTLE = [
    "................",
    "................",
    "................",
    "..........oo....",
    ".........ohho...",
    "........ohhhho..",
    ".......ohhkhho..",
    "......ohhhhho...",
    ".....ohhkhho....",
    "....ohhhhho.....",
    "...ohhhhho......",
    "..oohhhho.......",
    ".orrohho........",
    ".orroo..........",
    "..oo............",
    "................",
]
SHIP = [
    "..........oo....",
    ".........owwo...",
    ".........owwo...",
    "........oo..oo..",
    ".......o......o.",
    "......o..w.w...o",
    ".....o..wwkww..o",
    "....o..wwwkwww.o",
    "...o...bbbbbbb.o",
    "..o.....bbbbb..o",
    ".o.....ssssss..o",
    "o..............o",
    "o.............o.",
    ".o...........o..",
    "..ooooooooooo...",
    "................",
]
CONCH = [
    "................",
    "........oo......",
    ".......opco.....",
    "......opppco....",
    ".....oppcppco...",
    "....opppcpppco..",
    "...oppppcppppo..",
    "..opppppcpppo...",
    ".ocppppcpppo....",
    "oocccppcppo.....",
    ".oowwwccpo......",
    "...oowwwo.......",
    ".....ooo........",
    "................",
    "................",
    "................",
]
WOVEN = [
    ".......o........",
    "......oyo.......",
    "......oyo.......",
    ".....oydyo......",
    "oooooydydyooooo.",
    ".oyyydyyydyyyo..",
    "..oyyyydyyyyo...",
    "...oyydydyyo....",
    "...oydyyydyo....",
    "..oyyyo.oyyyo...",
    "..oyyo...oyyo...",
    ".oyo.......oyo..",
    ".oo.........oo..",
    "...........r....",
    "..........rr....",
    "................",
]

PALS = {
    "bz_brass_compass": {"o": OUT, "y": _hex("d8a64a"), "d": _hex("9a6e2c"), "w": _hex("f4ead2"), "r": _hex("c8463a"),
                         "b": _hex("3a4a6a"), "k": _hex("2a2a2a")},
    "bz_painted_fan": {"o": OUT, "p": _hex("e06a6a"), "r": _hex("b83c4a"), "w": _hex("f6e6d0"), "b": _hex("4c7cb0"),
                       "g": _hex("e8c25a"), "k": _hex("6a4a2a"), "y": _hex("d8a64a")},
    "bz_salt_star": {"o": _hex("8a8478"), "w": _hex("f4f0e6"), "g": _hex("d0cabc")},
    "bz_felt_mouse": {"o": OUT, "g": _hex("a09488"), "p": _hex("e8a0a0"), "k": _hex("1a1a1a"), "b": _hex("6a5a4a")},
    "bz_snow_globe": {"o": _hex("3a4a5a"), "w": _hex("cfe6f6"), "l": _hex("ffffff"), "r": _hex("b04a3a"),
                      "c": _hex("f0d070"), "d": _hex("6a4a30"), "s": _hex("f4f8fc"), "y": _hex("8a5a34")},
    "bz_horn_whistle": {"o": OUT, "h": _hex("e2cfa4"), "k": _hex("6a5030"), "r": _hex("b84438")},
    "bz_bottled_ship": {"o": _hex("4a7a70"), "w": _hex("c4a070"), "k": _hex("6a4a30"), "b": _hex("8a5a34"),
                        "s": _hex("4a8ab0")},
    "bz_pink_conch": {"o": OUT, "p": _hex("f4b0a4"), "c": _hex("d87a76"), "w": _hex("fbe6dc")},
    "bz_woven_star": {"o": _hex("6a5424"), "y": _hex("d8c06a"), "d": _hex("a88a3a"), "r": _hex("c84a3a")},
}
MAPS = {"bz_brass_compass": COMPASS, "bz_painted_fan": FAN, "bz_salt_star": SALT, "bz_felt_mouse": MOUSE,
        "bz_snow_globe": GLOBE, "bz_horn_whistle": WHISTLE, "bz_bottled_ship": SHIP, "bz_pink_conch": CONCH,
        "bz_woven_star": WOVEN}


def curio(key):
    img = _from_map(MAPS[key], PALS[key])
    if key == "bz_bottled_ship":
        # the bottle's glass: a faint pale fill inside its outline
        px = img.load()
        for y in range(img.height):
            row = [x for x in range(img.width) if px[x, y][3] == 255 and px[x, y][:3] == PALS[key]["o"][:3]]
            if len(row) >= 2:
                for x in range(row[0] + 1, row[-1]):
                    if px[x, y][3] == 0:
                        px[x, y] = (200, 232, 224, 90)
    return img


ITEMS = {k: (lambda k=k: curio(k)) for k in MAPS}


# ── the barrow ─────────────────────────────────────────────────────────────────────────────────────────────
BARROW_W, BARROW_H = 56, 52
BARROW_FOOT = (28, 49)


def barrow():
    img = Image.new("RGBA", (BARROW_W, BARROW_H), (0, 0, 0, 0))
    px = img.load()

    def rect(x0, y0, x1, y1, c):
        for y in range(max(0, y0), min(BARROW_H, y1)):
            for x in range(max(0, x0), min(BARROW_W, x1)):
                px[x, y] = c

    wood, wood_d, wood_l = _hex("8a5a34"), _hex("5a3a20"), _hex("b07a48")
    # shadow
    for y in range(44, 51):
        for x in range(4, 52):
            if ((x - 28) / 24.0) ** 2 + ((y - 47.5) / 3.6) ** 2 <= 1.0:
                px[x, y] = (0, 0, 0, 60)
    # poles
    rect(9, 8, 11, 40, wood_d)
    rect(45, 8, 47, 40, wood_d)
    # the canopy: stripes, a scalloped hem
    stripes = [_hex("c8463a"), _hex("f2e2c0")]
    for x in range(4, 52):
        c = stripes[(x // 4) % 2]
        for y in range(4, 12):
            px[x, y] = c
        if (x // 4) % 2 == 0 or x % 4 in (1, 2):
            px[x, 12] = c
        px[x, 4] = _hex("7a2a24") if c == stripes[0] else _hex("c8b08a")
    for x in range(4, 52):
        px[x, 3] = OUT
    # goods in the box: bundles, a rolled rug, a jar
    rect(13, 22, 21, 30, _hex("6a7a9a"))
    rect(13, 22, 21, 23, _hex("8a9aba"))
    rect(22, 20, 31, 30, _hex("c8a050"))
    rect(22, 20, 31, 21, _hex("e8c070"))
    rect(25, 20, 27, 30, _hex("8a6a30"))
    rect(32, 24, 44, 29, _hex("8a2a30"))
    rect(32, 24, 44, 25, _hex("b04a48"))
    for y in range(24, 29):
        px[44, y] = _hex("f0e0b0")
    rect(38, 19, 42, 24, _hex("5a9a8a"))
    rect(39, 18, 41, 19, _hex("3a6a5a"))
    # the box
    rect(8, 29, 48, 38, wood)
    rect(8, 29, 48, 30, wood_l)
    rect(8, 37, 48, 38, wood_d)
    for x in (16, 28, 40):
        rect(x, 30, x + 1, 37, wood_d)
    # wheels
    for wx in (15, 41):
        for y in range(36, 50):
            for x in range(wx - 7, wx + 8):
                d = ((x - wx) ** 2 + (y - 43) ** 2) ** 0.5
                if 5.0 <= d <= 6.6:
                    px[x, y] = wood_d
                elif d < 1.4:
                    px[x, y] = _hex("3a2a1a")
                elif d < 5.0 and (x == wx or y == 43):
                    px[x, y] = wood
    # the handles, out to the right
    rect(48, 31, 55, 33, wood_d)
    # a lantern hung from the canopy's corner
    rect(5, 13, 6, 16, OUT)
    rect(3, 16, 8, 21, _hex("e8a040"))
    rect(4, 17, 7, 20, _hex("fde6a0"))
    rect(3, 21, 8, 22, OUT)
    return img
