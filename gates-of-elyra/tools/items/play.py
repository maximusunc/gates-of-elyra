#!/usr/bin/env python3
"""The pictures of the things to play with (docs/shops-kit.md): 24x24 bag icons for the whistle, drum, harp, ball,
sparklers, bubble pipe, picnic blanket, sky lantern, spyglass and friend compass, and the ones held in the hand
(2 picture pixels to a game pixel, pointing up, gripped at the middle of the bottom edge). The drawing tools are
water.py's.

Run from anywhere:  python3 gates-of-elyra/tools/items/play.py [contact_sheet.png]
"""
import math
import os
import sys

from PIL import Image

from water import Art, ramp, INK, ITEMS, WOOD, BRASS, IRON, CORK, RED, STRING, GOLD

HELD = os.path.join(ITEMS, "held")
PEWTER = ramp((172, 184, 196))
SKIN = ramp((222, 190, 146))
HIDE = ramp((226, 208, 172))
GOLDWOOD = ramp((216, 170, 80))
FELT = ramp((220, 78, 64))
CREAM = ramp((240, 228, 196))
PAPER = ramp((255, 180, 84))
BLUE = ramp((138, 198, 232))
GINGHAM = ramp((208, 90, 80))
FLAME = ramp((255, 224, 120))
DARK = ramp((92, 74, 66))


def whistle():
    a = Art()
    a.line([(4, 19), (18, 5)], PEWTER, 4, True)
    a.line([(2, 21), (5, 18)], RED, 5, True)
    for x, y in ((9, 14), (12, 11), (15, 8)):
        a.dot(x, y, INK)
    return a.outline()


def hand_drum():
    a = Art()
    a.oval((2, 5, 21, 21), WOOD)
    a.oval((3, 4, 20, 17), ramp((166, 110, 60)))
    a.oval((5, 5, 18, 15), HIDE)
    a.oval((9, 8, 14, 12), ramp((198, 172, 132)))
    for x in (4, 8, 12, 16, 19):
        a.line([(x, 14), (x, 19)], STRING, 1)
    return a.outline()


def small_harp():
    a = Art()
    a.line([(5, 3), (5, 21)], GOLDWOOD, 3, True)
    a.line([(4, 4), (10, 3), (15, 5), (20, 3)], GOLDWOOD, 3, True)
    a.line([(5, 21), (20, 4)], GOLDWOOD, 3, True)
    for x in (8, 11, 14, 17):
        top = 5 if x != 17 else 5
        for y in range(top, 24 - x):
            a.dot(x, y, (250, 244, 220))
    return a.outline()


def ball():
    a = Art()
    a.oval((4, 4, 20, 20), FELT)
    for x, y in ((5, 11), (6, 12), (7, 13), (8, 13), (9, 14), (10, 14), (11, 14), (12, 14), (13, 13), (14, 13),
                 (15, 12), (16, 12), (17, 11), (18, 10), (19, 9)):
        a.dot(x, y, CREAM[1])
    a.dot(8, 7, (255, 176, 150))
    a.dot(9, 6, (255, 176, 150))
    a.dot(8, 8, (255, 176, 150))
    return a.outline()


def sparks(a, x, y):
    for dx, dy, c in ((0, 0, (255, 255, 236)), (-1, 0, (255, 232, 130)), (1, 0, (255, 232, 130)), (0, -1, (255, 232, 130)),
                      (0, 1, (255, 232, 130)), (-3, -2, (255, 196, 70)), (3, -3, (255, 232, 130)), (3, 2, (255, 196, 70)),
                      (-2, 3, (255, 232, 130)), (0, -4, (255, 196, 70)), (-4, 1, (255, 232, 130)), (4, 0, (255, 196, 70))):
        a.dot(x + dx, y + dy, c)


def sparkler():
    a = Art()
    a.line([(4, 21), (14, 11)], IRON, 2, True)
    a.line([(3, 22), (8, 17)], RED, 2, True)
    a.line([(9, 21), (18, 14)], IRON, 2, True)
    im = a.outline()
    sparks(a, 15, 7)
    return a.im


def bubble_pipe():
    a = Art()
    a.line([(3, 20), (11, 15)], WOOD, 2, True)
    a.poly([(9, 11), (17, 11), (15, 17), (11, 17)], WOOD)
    a.line([(9, 11), (17, 11)], ramp((180, 130, 80)), 1)
    im = a.outline()
    for cx, cy, r in ((14, 6, 3), (20, 4, 2), (20, 11, 1.6)):
        for i in range(36):
            t = i / 36 * math.tau
            a.dot(int(round(cx + math.cos(t) * r)), int(round(cy + math.sin(t) * r)), BLUE[1])
        a.dot(int(cx - r / 2), int(cy - r / 2), (255, 255, 255))
    return a.im


def checks(a, box):
    x0, y0, x1, y1 = box
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if a.im.getpixel((x, y))[3] and ((x // 3) % 2 == 0) ^ ((y // 3) % 2 == 0):
                p = a.im.getpixel((x, y))
                a.dot(x, y, tuple(min(255, int(c * 0.45 + 140)) for c in p[:3]))


def picnic_blanket():
    a = Art()
    a.poly([(3, 10), (18, 4), (22, 13), (7, 20)], GINGHAM)
    checks(a, (0, 0, 23, 23))
    a.oval((2, 11, 9, 21), GINGHAM)
    a.oval((4, 14, 7, 18), CREAM)
    return a.outline()


def lantern(a, cx, top, w, h):
    a.poly([(cx - w // 2 + 2, top), (cx + w // 2 - 2, top), (cx + w // 2, top + h // 3), (cx + w // 2 - 2, top + h),
            (cx - w // 2 + 2, top + h), (cx - w // 2, top + h // 3)], PAPER)
    a.rect((cx - w // 4, top + h, cx + w // 4, top + h + 1), DARK)
    for y in range(top + 3, top + h - 1):
        a.dot(cx, y, (255, 232, 160))
        a.dot(cx - w // 4 - 1, y, PAPER[2])
        a.dot(cx + w // 4 + 1, y, PAPER[2])
    a.dot(cx - 1, top + h - 2, (255, 248, 200))
    a.dot(cx + 1, top + h - 2, (255, 248, 200))
    a.dot(cx, top + h - 1, (255, 255, 224))


def sky_lantern():
    a = Art()
    lantern(a, 12, 3, 16, 16)
    return a.outline()


def spyglass():
    a = Art()
    a.line([(4, 19), (10, 13)], DARK, 4, True)
    a.line([(8, 15), (15, 8)], BRASS, 5, True)
    a.line([(14, 9), (19, 4)], BRASS, 7, True)
    a.line([(10, 12), (12, 14)], GOLD, 2)
    im = a.outline()
    for x, y in ((19, 3), (20, 4), (18, 3), (20, 5)):
        a.dot(x, y, (196, 232, 255))
    return a.im


def friend_compass():
    a = Art()
    a.oval((3, 4, 20, 21), BRASS)
    a.oval((5, 6, 18, 19), CREAM)
    a.oval((9, 1, 14, 6), BRASS)
    a.oval((11, 3, 12, 4), ramp((60, 40, 30)), False)
    a.poly([(16, 9), (11, 12), (13, 14)], RED)
    a.poly([(7, 16), (11, 12), (13, 14)], ramp((110, 128, 160)))
    a.dot(12, 13, INK)
    return a.outline()


# ── in the hand ──

def held_whistle():
    a = Art(8, 26)
    a.rect((2, 2, 5, 24), PEWTER)
    a.rect((2, 1, 5, 6), RED)
    for y in (11, 14, 17):
        a.dot(3, y, INK)
    return a.outline()


def held_drum():
    a = Art(24, 22)
    a.oval((1, 3, 22, 20), WOOD)
    a.oval((2, 2, 21, 17), ramp((166, 110, 60)))
    a.oval((4, 3, 19, 15), HIDE)
    a.oval((9, 7, 14, 11), ramp((198, 172, 132)))
    for x in (4, 9, 14, 19):
        a.line([(x, 15), (x, 18)], STRING, 1)
    return a.outline()


def held_harp():
    a = Art(20, 24)
    a.line([(4, 2), (4, 22)], GOLDWOOD, 3, True)
    a.line([(4, 3), (9, 2), (13, 4), (17, 2)], GOLDWOOD, 3, True)
    a.line([(4, 22), (17, 3)], GOLDWOOD, 3, True)
    for x in (7, 10, 13):
        for y in range(5, 26 - int(x * 1.45)):
            a.dot(x, y, (250, 244, 220))
    return a.outline()


def held_ball():
    a = Art(12, 11)
    a.oval((1, 1, 10, 10), FELT)
    for x, y in ((2, 6), (3, 7), (4, 7), (5, 7), (6, 7), (7, 6), (8, 6), (9, 5)):
        a.dot(x, y, CREAM[1])
    return a.outline()


def held_sparkler():
    a = Art(10, 30)
    a.line([(5, 29), (5, 7)], IRON, 2, True)
    a.line([(5, 29), (5, 20)], RED, 2, True)
    a.line([(5, 13), (5, 7)], DARK, 2, True)
    return a.outline()


def held_pipe():
    a = Art(14, 20)
    a.line([(6, 19), (6, 9)], WOOD, 2, True)
    a.poly([(3, 3), (11, 3), (9, 10), (5, 10)], WOOD)
    a.line([(3, 3), (11, 3)], BLUE, 1)
    return a.outline()


def held_blanket():
    a = Art(22, 14)
    a.rect((2, 3, 19, 12), GINGHAM)
    checks(a, (0, 0, 21, 13))
    a.oval((15, 3, 20, 12), GINGHAM)
    a.oval((16, 6, 19, 9), CREAM)
    a.rect((6, 3, 7, 12), DARK)
    return a.outline()


def held_lantern():
    a = Art(18, 22)
    lantern(a, 9, 2, 14, 16)
    return a.outline()


def held_spyglass():
    a = Art(12, 28)
    a.rect((4, 18, 7, 26), DARK)
    a.rect((3, 10, 8, 18), BRASS)
    a.rect((2, 2, 9, 10), BRASS)
    a.rect((2, 9, 9, 10), GOLD)
    a.rect((3, 1, 8, 2), ramp((150, 200, 230)))
    return a.outline()


ICONS = {"whistle": whistle, "hand_drum": hand_drum, "small_harp": small_harp, "ball": ball, "sparkler": sparkler,
         "bubble_pipe": bubble_pipe, "picnic_blanket": picnic_blanket, "sky_lantern": sky_lantern,
         "spyglass": spyglass, "friend_compass": friend_compass}
HANDS = {"whistle": held_whistle, "hand_drum": held_drum, "small_harp": held_harp, "ball": held_ball,
         "sparkler": held_sparkler, "bubble_pipe": held_pipe, "picnic_blanket": held_blanket,
         "sky_lantern": held_lantern, "spyglass": held_spyglass}


def main(argv):
    os.makedirs(HELD, exist_ok=True)
    icons = {k: f() for k, f in ICONS.items()}
    hands = {k: f() for k, f in HANDS.items()}
    for k, im in icons.items():
        im.save(os.path.join(ITEMS, k + ".png"))
    for k, im in hands.items():
        im.save(os.path.join(HELD, k + ".png"))
    if len(argv) > 0:
        sheet = Image.new("RGBA", (5 * 200, 4 * 250), (58, 92, 104, 255))
        for i, (k, im) in enumerate(icons.items()):
            big = im.resize((192, 192), Image.NEAREST)
            sheet.alpha_composite(big, ((i % 5) * 200 + 4, (i // 5) * 250 + 4))
        for i, (k, im) in enumerate(hands.items()):
            big = im.resize((im.width * 6, im.height * 6), Image.NEAREST)
            sheet.alpha_composite(big, ((i % 5) * 200 + 20, 500 + (i // 5) * 250 + 20))
        sheet.save(argv[0])


if __name__ == "__main__":
    main(sys.argv[1:])
