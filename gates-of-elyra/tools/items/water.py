#!/usr/bin/env python3
"""The water tools' pictures (docs/shops-kit.md): 24x24 bag icons for rods, bait, pan, crab pot, magnet and what they
bring up, the pictures held in the hand, and the crab pot's float. Pixel art: shapes drawn as masks, shaded in three
tones lit from the upper left, then given one dark outline.

Run from anywhere:  python3 gates-of-elyra/tools/items/water.py [contact_sheet.png]
"""
import math
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
SPRITES = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "sprites"))
ITEMS = os.path.join(SPRITES, "items")
INK = (38, 28, 30, 255)


def ramp(mid):
    """(light, mid, dark) from a middle colour: lights lean warm, darks lean blue."""
    r, g, b = mid
    lit = (min(255, int(r * 1.22) + 18), min(255, int(g * 1.22) + 16), min(255, int(b * 1.14) + 10))
    dark = (int(r * 0.66), int(g * 0.64), min(255, int(b * 0.72) + 6))
    return (lit, mid, dark)


WOOD = ramp((140, 96, 56))
WILLOW = ramp((150, 172, 82))
LONG = ramp((176, 122, 62))
NIGHT = ramp((92, 96, 164))
CORK = ramp((206, 166, 112))
IRON = ramp((138, 142, 154))
BRASS = ramp((198, 150, 62))
GOLD = ramp((240, 188, 58))
TIN = ramp((190, 136, 84))
WATER = ramp((92, 160, 184))
BREAD = ramp((220, 176, 110))
CRUST = ramp((168, 108, 58))
MOSS = ramp((134, 208, 176))
CRAB = ramp((212, 102, 62))
SHELL = ramp((180, 138, 94))
SKIN = ramp((200, 176, 140))
GLASS = ramp((106, 176, 144))
RED = ramp((196, 76, 70))
STRING = ramp((226, 216, 190))
GEM = ramp((176, 108, 210))
BEAD = ramp((88, 164, 200))
OLD = ramp((162, 136, 88))


class Art:
    def __init__(self, w=24, h=24):
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.w, self.h = w, h

    def shape(self, draw, col, shade=True):
        """`draw(ImageDraw)` paints a mask; it goes on shaded: lit along its upper left edge, dark along its lower right."""
        m = Image.new("L", (self.w, self.h), 0)
        draw(ImageDraw.Draw(m))
        px = m.load()
        out = self.im.load()

        def inside(x, y):
            return 0 <= x < self.w and 0 <= y < self.h and px[x, y] > 0

        for y in range(self.h):
            for x in range(self.w):
                if not px[x, y]:
                    continue
                c = col[1]
                if shade:
                    if not inside(x + 1, y + 1) or not inside(x, y + 1):
                        c = col[2]
                    elif not inside(x - 1, y - 1) or not inside(x, y - 1):
                        c = col[0]
                out[x, y] = c + (255,)

    def poly(self, pts, col, shade=True):
        self.shape(lambda d: d.polygon(pts, fill=255), col, shade)

    def oval(self, box, col, shade=True):
        self.shape(lambda d: d.ellipse(box, fill=255), col, shade)

    def rect(self, box, col, shade=True):
        self.shape(lambda d: d.rectangle(box, fill=255), col, shade)

    def line(self, pts, col, width=1, shade=False):
        self.shape(lambda d: d.line(pts, fill=255, width=width), col, shade)

    def dot(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.im.putpixel((x, y), tuple(c[:3]) + (255,))

    def outline(self):
        src = self.im.copy().load()
        for y in range(self.h):
            for x in range(self.w):
                if src[x, y][3]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < self.w and 0 <= ny < self.h and src[nx, ny][3] > 200:
                        self.im.putpixel((x, y), INK)
                        break
        return self.im


def rod(cane, tip, mid, float_col, reel=True, star=False):
    a = Art()
    a.line([(3, 20), mid, tip], cane, 2, True)
    a.line([(2, 21), (7, 16)], ramp((86, 56, 36)), 3, True)
    if reel:
        a.oval((7, 15, 11, 19), IRON)
        a.dot(9, 17, INK)
    # the line down from the tip, and the float on it
    tx, ty = tip
    for y in range(ty + 1, 15):
        a.dot(tx, y, STRING[1])
    a.oval((tx - 2, 13, tx + 2, 17), float_col)
    a.rect((tx - 1, 13, tx + 1, 14), ramp((236, 232, 222)), False)
    im = a.outline()
    if star:
        for x, y in ((tx - 3, 12), (tx + 3, 18), (tx + 3, 11)):
            if 0 <= x < 24:
                im.putpixel((x, y), (242, 255, 150, 255))
        im.putpixel((tx, 16), (242, 255, 150, 255))
        im.putpixel((tx - 1, 15), (242, 255, 150, 255))
    return im


def bait_bread():
    a = Art()
    a.poly([(3, 12), (4, 8), (8, 5), (15, 5), (19, 8), (20, 12), (18, 13), (18, 20), (5, 20), (5, 13)], CRUST)
    a.poly([(6, 12), (6, 9), (9, 7), (14, 7), (17, 9), (17, 12), (16, 13), (16, 18), (7, 18), (7, 13)], BREAD)
    for x, y in ((9, 11), (13, 14), (10, 15), (14, 10)):
        a.dot(x, y, BREAD[2])
    a.oval((16, 16, 21, 21), BREAD)
    return a.outline()


def bait_glow():
    a = Art()
    a.oval((5, 8, 18, 21), ramp((150, 182, 190)))
    a.oval((7, 11, 16, 19), MOSS)
    a.rect((8, 5, 15, 8), ramp((150, 182, 190)))
    a.rect((8, 3, 15, 5), CORK)
    for x, y in ((10, 14), (13, 16), (12, 13)):
        a.dot(x, y, (232, 255, 206))
    im = a.outline()
    for x, y in ((3, 7), (20, 10), (2, 16), (21, 18)):
        im.putpixel((x, y), (184, 250, 210, 255))
    return im


def pan():
    a = Art()
    a.oval((2, 8, 21, 20), ramp((132, 88, 50)))
    a.oval((2, 6, 21, 17), TIN)
    a.oval((5, 8, 18, 15), ramp((150, 104, 66)))
    a.oval((6, 9, 17, 15), WATER)
    for x, y, c in ((9, 13, GOLD[0]), (13, 12, GOLD[1]), (11, 14, (80, 62, 48)), (14, 13, (80, 62, 48))):
        a.dot(x, y, c)
    a.line([(8, 11), (11, 10)], ramp((222, 240, 244)))
    return a.outline()


def crab_pot(w=24, h=24):
    a = Art(w, h)
    dome = [(3, 20), (3, 13), (6, 9), (10, 7), (13, 7), (17, 9), (20, 13), (20, 20)]
    a.poly(dome, ramp((64, 52, 46)), False)
    for x in (3, 7, 12, 16, 20):
        top = 7 if x == 12 else (9 if x in (7, 16) else 13)
        a.line([(x, top + 1), (x, 20)], WOOD)
    a.line([(3, 13), (6, 9), (10, 7), (13, 7), (17, 9), (20, 13)], LONG, 2, True)
    a.line([(3, 15), (20, 15)], LONG)
    a.rect((2, 19, 21, 21), WOOD)
    a.line([(12, 6), (14, 3), (18, 3)], STRING)
    a.oval((17, 1, 21, 5), RED)
    return a.outline()


def magnet():
    a = Art()
    a.line([(12, 1), (12, 8)], STRING, 1)
    a.oval((10, 6, 14, 10), IRON, False)
    a.shape(lambda d: (d.pieslice((4, 9, 19, 24), 180, 360, fill=255), d.pieslice((9, 14, 14, 19), 180, 360, fill=0),
                       d.rectangle((9, 17, 14, 23), fill=0), d.rectangle((4, 17, 8, 19), fill=255),
                       d.rectangle((15, 17, 19, 19), fill=255)), RED)
    a.rect((4, 20, 8, 22), IRON)
    a.rect((15, 20, 19, 22), IRON)
    return a.outline()


def gold_fleck():
    a = Art()
    a.poly([(7, 11), (11, 7), (15, 9), (17, 14), (13, 17), (8, 16)], GOLD)
    a.poly([(15, 17), (18, 16), (19, 19), (16, 20)], GOLD)
    a.poly([(4, 17), (6, 16), (7, 19), (5, 19)], GOLD)
    a.dot(10, 10, (255, 250, 214))
    a.dot(11, 9, (255, 250, 214))
    im = a.outline()
    for x, y in ((18, 5), (17, 6), (19, 6), (18, 7), (18, 6)):
        im.putpixel((x, y), (255, 246, 190, 255))
    return im


def bead():
    a = Art()
    a.line([(2, 19), (7, 16)], STRING)
    a.line([(17, 8), (21, 4)], STRING)
    a.oval((5, 5, 18, 18), BEAD)
    a.oval((10, 10, 13, 13), ramp((40, 66, 90)), False)
    a.line([(7, 13), (10, 16), (15, 15)], ramp((235, 235, 225)))
    a.rect((8, 7, 9, 8), ramp((232, 250, 255)), False)
    return a.outline()


def gem_chip():
    a = Art()
    a.poly([(6, 10), (10, 5), (16, 6), (19, 11), (12, 20)], GEM)
    a.poly([(10, 6), (14, 11), (7, 10)], (GEM[0], GEM[0], GEM[0]), False)
    a.poly([(14, 11), (18, 11), (12, 19)], (GEM[2], GEM[2], GEM[2]), False)
    a.line([(10, 6), (14, 11), (12, 19)], ramp((226, 190, 244)))
    a.line([(7, 10), (18, 11)], ramp((226, 190, 244)))
    a.dot(10, 8, (255, 255, 255))
    return a.outline()


def crab():
    a = Art()
    for pts in ([(6, 15), (3, 17), (2, 20)], [(7, 17), (6, 20)], [(17, 15), (20, 17), (21, 20)], [(16, 17), (17, 20)]):
        a.line(pts, CRAB, 2)
    a.line([(6, 12), (4, 9)], CRAB, 2)
    a.line([(17, 12), (19, 9)], CRAB, 2)
    a.shape(lambda d: (d.ellipse((1, 2, 8, 9), fill=255), d.polygon([(4, 5), (3, 1), (7, 1)], fill=0)), CRAB)
    a.shape(lambda d: (d.ellipse((15, 4, 21, 10), fill=255), d.polygon([(18, 7), (17, 3), (20, 3)], fill=0)), CRAB)
    a.oval((5, 10, 18, 19), CRAB)
    for x in (9, 14):
        a.line([(x, 8), (x, 10)], CRAB)
        a.oval((x - 1, 6, x + 1, 9), ramp((246, 240, 224)), False)
        a.dot(x, 7, INK)
    a.line([(9, 16), (11, 17), (13, 17), (14, 16)], ramp((120, 50, 36)))
    return a.outline()


def snail():
    a = Art()
    a.poly([(2, 20), (3, 17), (7, 16), (19, 16), (18, 9), (21, 9), (22, 17), (20, 20)], SKIN)
    a.oval((4, 5, 18, 18), SHELL)
    a.line([(11, 6), (15, 9), (16, 13), (13, 16), (9, 15), (8, 12), (10, 10), (13, 11), (12, 13)], ramp((108, 70, 46)))
    a.line([(19, 9), (18, 5)], SKIN)
    a.line([(21, 9), (22, 5)], SKIN)
    a.oval((17, 3, 19, 5), SKIN, False)
    a.oval((21, 3, 23, 5), SKIN, False)
    a.dot(18, 4, INK)
    a.dot(22, 4, INK)
    a.dot(20, 12, INK)
    return a.outline()


def odd_bottle():
    a = Art()
    a.poly([(6, 11), (9, 8), (9, 5), (14, 5), (14, 8), (17, 11), (17, 20), (15, 21), (8, 21), (6, 20)], GLASS)
    a.rect((8, 3, 15, 5), GLASS)
    a.line([(8, 12), (8, 18)], ramp((206, 244, 220)))
    a.line([(10, 7), (10, 9)], ramp((206, 244, 220)))
    a.line([(9, 17), (15, 17)], (GLASS[2], GLASS[2], GLASS[2]))
    a.dot(13, 14, (206, 244, 220))
    return a.outline()


def old_key():
    a = Art()
    a.shape(lambda d: (d.ellipse((2, 2, 12, 12), fill=255), d.ellipse((5, 5, 9, 9), fill=0)), OLD)
    a.line([(10, 10), (19, 19)], OLD, 3, True)
    a.line([(16, 17), (13, 20)], OLD, 2, True)
    a.line([(19, 19), (16, 22)], OLD, 2, True)
    a.dot(13, 14, (104, 130, 110))
    a.dot(5, 10, (104, 130, 110))
    return a.outline()


def small_bell():
    a = Art()
    a.shape(lambda d: d.ellipse((9, 1, 14, 6), outline=255, width=2), BRASS)
    a.poly([(8, 7), (10, 5), (13, 5), (15, 7), (17, 16), (20, 18), (3, 18), (6, 16)], BRASS)
    a.line([(7, 14), (16, 14)], (BRASS[2], BRASS[2], BRASS[2]))
    a.oval((10, 18, 13, 21), IRON)
    a.line([(9, 8), (8, 12)], ramp((255, 232, 150)))
    return a.outline()


def cog():
    a = Art()

    def teeth(d):
        pts = []
        for i in range(8):
            base = i * math.pi / 4
            r_out = 7.6 if i == 6 else 10.6   # one tooth short
            for off, r in ((-0.30, 7.6), (-0.19, r_out), (0.19, r_out), (0.30, 7.6)):
                pts.append((11.5 + r * math.cos(base + off), 11.5 + r * math.sin(base + off)))
        d.polygon(pts, fill=255)
        d.ellipse((8, 8, 15, 15), fill=0)

    a.shape(teeth, IRON)
    a.dot(6, 14, (156, 104, 76))
    a.dot(15, 17, (156, 104, 76))
    return a.outline()


# ── in the hand (2 picture pixels to a game pixel, gripped at the middle of the bottom edge) ──

def held_pan():
    a = Art(22, 14)
    a.oval((1, 2, 20, 12), ramp((132, 88, 50)))
    a.oval((1, 1, 20, 10), TIN)
    a.oval((4, 3, 17, 8), ramp((150, 104, 66)))
    return a.outline()


def held_magnet():
    """(Drawn by held/magnet.gd on its string; this is what a picture-only drawer would show.)"""
    return magnet().crop((2, 0, 22, 24))


def held_crab_pot():
    return crab_pot().crop((0, 0, 24, 23))


def buoy():
    """The pot's float, 2 picture pixels to a game pixel; its waterline is 4 px above the bottom."""
    a = Art(18, 24)
    a.line([(9, 2), (9, 8)], WOOD, 2)
    a.poly([(10, 2), (16, 4), (10, 7)], ramp((240, 204, 84)))
    a.oval((3, 7, 14, 21), RED)
    a.rect((4, 12, 13, 15), ramp((240, 234, 220)))
    a.rect((2, 19, 15, 23), WATER, False)
    im = a.outline()
    px = im.load()
    for y in range(19, 24):   # under the waterline: faint
        for x in range(18):
            r, g, b, al = px[x, y]
            px[x, y] = (r, g, b, 0) if y > 20 else ((176, 214, 226, 190) if al else (0, 0, 0, 0))
    return im


ICONS = {
    "rod_willow": lambda: rod(WILLOW, (19, 4), (13, 5), ramp((240, 194, 62)), False),
    "rod_long": lambda: rod(LONG, (21, 1), (13, 9), ramp((66, 148, 184))),
    "rod_night": lambda: rod(NIGHT, (18, 3), (11, 9), ramp((120, 110, 170)), True, True),
    "bait_bread": bait_bread, "bait_glow": bait_glow, "pan": pan, "crab_pot": crab_pot, "magnet": magnet,
    "gold_fleck": gold_fleck, "bead": bead, "gem_chip": gem_chip, "crab": crab, "snail": snail,
    "odd_bottle": odd_bottle, "old_key": old_key, "small_bell": small_bell, "cog": cog,
}


def main(argv):
    os.makedirs(os.path.join(ITEMS, "held"), exist_ok=True)
    made = []
    for key, fn in ICONS.items():
        im = fn()
        im.save(os.path.join(ITEMS, key + ".png"))
        made.append(im)
    for key, fn in (("pan", held_pan), ("magnet", held_magnet), ("crab_pot", held_crab_pot)):
        im = fn()
        im.save(os.path.join(ITEMS, "held", key + ".png"))
        made.append(im)
    b = buoy()
    b.save(os.path.join(SPRITES, "crab_buoy.png"))
    made.append(b)
    if argv:
        cols, cell = 6, 26 * 8
        sheet = Image.new("RGBA", (cols * cell, ((len(made) + cols - 1) // cols) * cell), (30, 62, 80, 255))
        for i, im in enumerate(made):
            sheet.alpha_composite(im.resize((im.width * 8, im.height * 8), Image.NEAREST), ((i % cols) * cell + 8, (i // cols) * cell + 8))
        sheet.save(argv[0])


if __name__ == "__main__":
    main(sys.argv[1:])
