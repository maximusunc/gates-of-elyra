#!/usr/bin/env python3
"""Food, brews and treats (docs/shops-kit.md): their 24x24 bag icons and the small pictures held in the hand (2 picture
pixels to a game pixel). Drawn with water.py's pixel tools: masks shaded in three tones from the upper left, outlined.

Run from anywhere:  python3 gates-of-elyra/tools/items/food.py [contact_sheet.png]
"""
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from water import Art, ITEMS, ramp  # noqa: E402

CHINA = ramp((226, 222, 212))
LEAF = ramp((138, 176, 76))
TEA = ramp((170, 200, 104))
BLUE = ramp((98, 132, 172))
BREW = ramp((64, 80, 112))
CLAY = ramp((198, 134, 84))
CHAI = ramp((214, 164, 108))
CINNAMON = ramp((142, 80, 44))
EMBER = ramp((200, 78, 56))
SPICE = ramp((240, 140, 56))
PASTRY = ramp((222, 170, 92))
BERRY = ramp((122, 74, 154))
LOAF = ramp((176, 112, 58))
CRUMB = ramp((232, 196, 130))
BUN = ramp((214, 138, 62))
HONEY = ramp((240, 184, 62))
PAPER = ramp((214, 196, 160))
APPLE = ramp((206, 120, 50))
RED = ramp((198, 60, 56))
BISCUIT = ramp((200, 158, 104))
BOWL = ramp((104, 150, 168))
CREAM = ramp((246, 240, 222))
STEAM = (232, 240, 246, 255)


def steam(a, pts):
    for x, y in pts:
        a.dot(x, y, STEAM[:3])


def cup(body, drink, extra=None, saucer=True, puffs=((10, 6), (9, 5), (10, 4), (14, 7), (15, 6), (14, 5), (14, 4))):
    a = Art()
    if saucer:
        a.oval((3, 17, 20, 21), CHINA)
    a.oval((15, 11, 21, 16), body, False)          # the handle
    a.oval((17, 12, 19, 14), ramp((0, 0, 0)), False)
    for x in (17, 18, 19):
        for y in (12, 13, 14):
            a.im.putpixel((x, y), (0, 0, 0, 0))
    a.poly([(5, 10), (17, 10), (16, 17), (13, 19), (9, 19), (6, 17)], body)
    a.oval((5, 8, 17, 12), body)
    a.oval((7, 9, 15, 11), drink, False)
    a.dot(8, 10, drink[0])
    if extra:
        extra(a)
    im = a.outline()
    for x, y in puffs:
        im.putpixel((x, y), STEAM)
    return im


def spring_tea():
    def sprig(a):
        a.oval((10, 14, 14, 16), LEAF, False)
        a.dot(10, 16, LEAF[2])
        a.poly([(12, 3), (15, 1), (18, 2), (16, 5), (13, 5)], LEAF)
    return cup(CHINA, TEA, sprig, puffs=((8, 6), (7, 5), (8, 4), (9, 3), (11, 6), (12, 5)))


def steady_brew():
    def rings(a):
        a.line([(7, 14), (15, 14)], ramp((200, 210, 228)))
    return cup(BLUE, BREW, rings, saucer=False)


def lucky_chai():
    def bits(a):
        a.line([(12, 9), (18, 3)], CINNAMON, 2, True)
        for x, y in ((9, 13), (11, 13), (10, 15), (9, 15), (11, 15), (10, 14)):
            a.dot(x, y, LEAF[0])
        a.dot(10, 14, LEAF[2])
        a.dot(10, 16, LEAF[2])
    return cup(CHAI, CINNAMON, bits, puffs=((7, 6), (6, 5), (7, 4), (9, 6), (9, 5)))


def ember_cup():
    def flame(a):
        a.poly([(11, 13), (13, 16), (11, 17), (9, 16), (10, 14)], SPICE, False)
        a.dot(11, 16, (255, 228, 140))
    im = cup(EMBER, SPICE, flame, puffs=((10, 6), (11, 5), (10, 4), (11, 3)))
    for x, y in ((5, 5), (17, 6), (14, 2), (3, 8)):
        im.putpixel((x, y), (255, 190, 90, 255))
    return im


def keen_tart():
    a = Art()
    a.poly([(3, 12), (20, 12), (18, 19), (5, 19)], PASTRY)
    for x in (6, 10, 14):
        a.line([(x, 14), (x, 18)], ramp((176, 122, 62)))
    a.oval((3, 8, 20, 15), PASTRY)
    a.oval((5, 9, 18, 14), BERRY, False)
    for x, y in ((6, 9), (10, 8), (14, 9), (8, 11), (12, 11), (15, 11)):
        a.oval((x, y, x + 2, y + 2), BERRY)
        a.dot(x, y, (196, 158, 224))
    im = a.outline()
    for x, y in ((19, 4), (19, 5), (19, 6), (18, 5), (20, 5)):
        im.putpixel((x, y), (255, 244, 170, 255))
    return im


def strong_loaf():
    a = Art()
    a.poly([(2, 15), (3, 11), (7, 8), (13, 7), (18, 8), (21, 11), (21, 17), (19, 19), (4, 19), (2, 17)], LOAF)
    a.line([(3, 17), (20, 17)], ramp((150, 92, 48)))
    for x in (7, 11, 15):
        a.line([(x, 13), (x + 3, 9)], CRUMB, 2, True)
    return a.outline()


def honey_buns():
    a = Art()
    a.oval((3, 5, 12, 14), BUN)
    a.oval((11, 4, 20, 13), BUN)
    a.poly([(3, 11), (7, 13), (11, 11), (15, 13), (20, 10), (19, 21), (4, 21)], PAPER)
    a.line([(4, 17), (19, 17)], RED, 2, True)
    for x, y in ((7, 6), (8, 6), (6, 7), (15, 5), (16, 5), (14, 6)):
        a.dot(x, y, HONEY[0])
    for x, y in ((9, 9), (10, 10), (17, 8), (18, 9)):
        a.dot(x, y, HONEY[1])
    return a.outline()


def apple_pie():
    a = Art()
    a.poly([(3, 14), (18, 17), (18, 21), (3, 17)], PASTRY)                  # the cut side
    a.line([(4, 16), (17, 19)], APPLE, 2, True)
    a.poly([(3, 14), (15, 6), (20, 8), (18, 17)], PASTRY)                    # the top
    a.line([(7, 13), (17, 9)], ramp((176, 116, 56)))
    a.line([(10, 15), (19, 12)], ramp((176, 116, 56)))
    a.line([(10, 10), (15, 16)], ramp((176, 116, 56)))
    a.line([(15, 6), (20, 8), (18, 17), (18, 21)], ramp((196, 132, 62)), 2, True)
    a.dot(9, 12, APPLE[1])
    a.dot(13, 11, APPLE[1])
    return a.outline()


def pet_biscuit():
    a = Art()
    for box in ((3, 7, 8, 13), (7, 2, 12, 9), (13, 2, 18, 9), (17, 7, 22, 13)):
        a.oval(box, BISCUIT)
    a.poly([(8, 12), (12, 10), (15, 12), (19, 17), (17, 21), (13, 20), (9, 21), (6, 18)], BISCUIT)
    for x, y in ((10, 15), (14, 16), (12, 18), (9, 18)):
        a.dot(x, y, BISCUIT[2])
    return a.outline()


def pet_cream():
    a = Art()
    a.poly([(2, 12), (21, 12), (18, 19), (14, 21), (9, 21), (5, 19)], BOWL)
    a.oval((2, 8, 21, 16), BOWL)
    a.oval((4, 9, 19, 14), CREAM)
    a.line([(7, 18), (16, 18)], ramp((226, 222, 212)))
    a.dot(8, 11, (255, 255, 255))
    a.dot(9, 11, (255, 255, 255))
    return a.outline()


# ── held: small, pointing up, gripped at the middle of the bottom edge ──

def held_cup(body, drink, dot=None, puffs=True):
    a = Art(14, 14)
    a.oval((8, 6, 12, 10), body, False)
    a.im.putpixel((10, 8), (0, 0, 0, 0))
    a.poly([(2, 6), (10, 6), (9, 11), (8, 12), (4, 12), (3, 11)], body)
    a.oval((2, 4, 10, 7), body, False)
    a.oval((3, 5, 9, 6), drink, False)
    if dot:
        a.dot(6, 9, dot)
    im = a.outline()
    if puffs:
        for x, y in ((5, 2), (6, 1), (8, 2)):
            im.putpixel((x, y), STEAM)
    return im


def held_tart():
    a = Art(14, 10)
    a.poly([(1, 4), (12, 4), (10, 8), (3, 8)], PASTRY)
    a.oval((1, 2, 12, 6), PASTRY)
    a.oval((3, 2, 10, 5), BERRY)
    a.dot(5, 3, (196, 158, 224))
    a.dot(8, 3, (196, 158, 224))
    return a.outline()


def held_loaf():
    a = Art(18, 11)
    a.poly([(1, 7), (3, 3), (7, 1), (12, 1), (16, 4), (16, 8), (14, 9), (3, 9), (1, 8)], LOAF)
    for x in (5, 9, 13):
        a.line([(x, 5), (x + 2, 3)], CRUMB)
    return a.outline()


def held_buns():
    a = Art(16, 16)
    a.oval((2, 2, 8, 8), BUN)
    a.oval((7, 1, 13, 7), BUN)
    a.poly([(2, 6), (5, 8), (8, 6), (11, 8), (13, 5), (12, 14), (3, 14)], PAPER)
    a.line([(3, 11), (12, 11)], RED)
    a.dot(4, 3, HONEY[0])
    a.dot(10, 2, HONEY[0])
    return a.outline()


def held_pie():
    a = Art(16, 12)
    a.poly([(1, 6), (12, 8), (12, 10), (1, 8)], PASTRY)
    a.poly([(1, 6), (10, 1), (14, 3), (12, 8)], PASTRY)
    a.line([(2, 7), (11, 9)], APPLE)
    a.line([(10, 1), (14, 3), (12, 8)], ramp((196, 132, 62)), 2, True)
    a.dot(8, 4, APPLE[1])
    return a.outline()


def held_biscuit():
    a = Art(12, 12)
    for box in ((1, 3, 3, 6), (3, 1, 5, 4), (7, 1, 9, 4), (9, 3, 11, 6)):
        a.oval(box, BISCUIT)
    a.poly([(4, 6), (7, 6), (9, 9), (8, 10), (3, 10), (2, 9)], BISCUIT)
    return a.outline()


def held_cream():
    a = Art(18, 11)
    a.poly([(1, 4), (16, 4), (14, 8), (11, 9), (6, 9), (3, 8)], BOWL)
    a.oval((1, 1, 16, 7), BOWL)
    a.oval((3, 2, 14, 6), CREAM)
    a.dot(6, 3, (255, 255, 255))
    return a.outline()


ICONS = {
    "spring_tea": spring_tea, "steady_brew": steady_brew, "lucky_chai": lucky_chai, "ember_cup": ember_cup,
    "keen_tart": keen_tart, "strong_loaf": strong_loaf, "honey_buns": honey_buns, "apple_pie": apple_pie,
    "pet_biscuit": pet_biscuit, "pet_cream": pet_cream,
}
HELD = {
    "spring_tea": lambda: held_cup(CHINA, TEA, LEAF[1]), "steady_brew": lambda: held_cup(BLUE, BREW),
    "lucky_chai": lambda: held_cup(CHAI, CINNAMON, LEAF[0]), "ember_cup": lambda: held_cup(EMBER, SPICE, (255, 228, 140)),
    "keen_tart": held_tart, "strong_loaf": held_loaf, "honey_buns": held_buns, "apple_pie": held_pie,
    "pet_biscuit": held_biscuit, "pet_cream": held_cream,
}


def main(argv):
    made = []
    os.makedirs(os.path.join(ITEMS, "held"), exist_ok=True)
    for key, f in ICONS.items():
        im = f()
        im.save(os.path.join(ITEMS, key + ".png"))
        made.append(im)
    held = []
    for key, f in HELD.items():
        im = f()
        im.save(os.path.join(ITEMS, "held", key + ".png"))
        held.append(im)
    if argv:
        sheet = Image.new("RGBA", (5 * 26, 4 * 26), (30, 60, 80, 255))
        for i, im in enumerate(made + held):
            sheet.alpha_composite(im, ((i % 5) * 26 + 1, (i // 5) * 26 + 1))
        sheet.resize((sheet.width * 8, sheet.height * 8), Image.NEAREST).save(argv[0])


if __name__ == "__main__":
    main(sys.argv[1:])
