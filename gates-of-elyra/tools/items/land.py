#!/usr/bin/env python3
"""Draw the net's, hammer's and spade's icons (24x24) and the three pictures held in the hand (2 picture px to a game px,
pointing up, gripped at the middle of the bottom edge). Lit from the upper left, three tones a part, a dark outline.

  python3 gates-of-elyra/tools/items/land.py [contact_sheet.png]
"""
import os
import sys

from PIL import Image, ImageDraw

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "sprites", "items"))
INK = (38, 28, 44, 255)


def tone(c, k):
    """Lighter (k > 0, toward a warm white) or darker (k < 0, toward a cool dusk)."""
    to = (255, 250, 232) if k > 0 else (48, 30, 72)
    return tuple(int(round(a + (b - a) * abs(k))) for a, b in zip(c, to)) + (255,)


class Icon:
    def __init__(self, w=24, h=24):
        self.im = Image.new("RGBA", (w, h))

    def part(self, colour, shape, *args, flat=False, ink=False, **kw):
        """One piece: its own shading from its own edges, and (ink) its own dark line over what's under it."""
        m = Image.new("L", self.im.size)
        getattr(ImageDraw.Draw(m), shape)(*args, fill=255, **kw)
        px, mk = self.im.load(), m.load()
        w, h = self.im.size
        inside = lambda x, y: 0 <= x < w and 0 <= y < h and mk[x, y] > 0
        if ink:
            for y in range(h):
                for x in range(w):
                    if not inside(x, y) and px[x, y][3] and any(inside(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                        px[x, y] = INK
        for y in range(h):
            for x in range(w):
                if not inside(x, y):
                    continue
                k = 0.0
                if not flat:
                    if not inside(x - 1, y) or not inside(x, y - 1):
                        k = 0.45
                    elif not inside(x + 1, y) or not inside(x, y + 1):
                        k = -0.38
                px[x, y] = tone(colour, k) if k else colour + (255,)
        return self

    def dot(self, colour, *points):
        for p in points:
            self.im.putpixel(p, colour + (255,) if len(colour) == 3 else colour)
        return self

    def done(self):
        src = self.im.copy()
        px, sp = self.im.load(), src.load()
        w, h = src.size
        for y in range(h):
            for x in range(w):
                if sp[x, y][3] == 0 and any(0 <= x + a < w and 0 <= y + b < h and sp[x + a, y + b][3] > 200
                                            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    px[x, y] = INK
        return self.im


WOOD = (168, 112, 66)
IRON = (140, 143, 156)


def net_icon():
    i = Icon()
    i.part(WOOD, "line", [(3, 21), (11, 13)], width=2)
    i.part((206, 214, 208), "ellipse", [9, 2, 21, 14], flat=True)
    # the mesh, and the hoop round it
    for y in range(3, 14):
        for x in range(10, 21):
            if i.im.getpixel((x, y))[3] and (x + y) % 3 == 0 or i.im.getpixel((x, y))[3] and (x - y) % 3 == 0:
                i.dot((140, 160, 168), (x, y))
    d = ImageDraw.Draw(i.im)
    d.ellipse([9, 2, 21, 14], outline=(232, 190, 104, 255))
    d.arc([9, 2, 21, 14], 10, 130, fill=(170, 118, 60, 255))
    return i.done()


def hammer_icon():
    i = Icon()
    i.part(WOOD, "line", [(5, 20), (14, 11)], width=3)
    i.part(IRON, "polygon", [(9, 6), (13, 2), (22, 11), (18, 15)], ink=True)
    i.dot((96, 98, 112), (15, 8), (16, 9))
    return i.done()


def spade_icon():
    i = Icon()
    i.part(WOOD, "line", [(12, 11), (18, 5)], width=2)
    i.part(WOOD, "line", [(16, 3), (20, 7)], width=2)
    i.part((126, 144, 108), "polygon", [(8, 9), (15, 16), (10, 20), (3, 21), (4, 14)], ink=True)
    i.dot((188, 204, 162), (7, 13), (6, 14), (6, 15))
    return i.done()


def wings(upper, lower, body=(62, 48, 66), dots=(), dot_at=((6, 7),)):
    i = Icon()
    i.part(upper, "polygon", [(11, 10), (7, 4), (3, 4), (2, 8), (5, 12), (11, 12)])
    i.part(upper, "polygon", [(12, 10), (16, 4), (20, 4), (21, 8), (18, 12), (12, 12)])
    i.part(lower, "polygon", [(11, 13), (6, 13), (4, 16), (6, 19), (9, 19), (11, 16)], ink=True)
    i.part(lower, "polygon", [(12, 13), (17, 13), (19, 16), (17, 19), (14, 19), (12, 16)], ink=True)
    for x, y in dot_at:
        if dots:
            i.dot(dots, (x, y), (23 - x, y))
    i.part(body, "rectangle", [11, 8, 12, 17], ink=True)
    i.dot(INK[:3], (10, 6), (9, 5), (13, 6), (14, 5))
    return i.done()


def moth():
    """Broad, low wings like a tent, and feathery feelers."""
    i = Icon()
    c = (186, 160, 122)
    i.part(c, "polygon", [(11, 7), (8, 8), (2, 15), (3, 18), (7, 18), (11, 14)])
    i.part(c, "polygon", [(12, 7), (15, 8), (21, 15), (20, 18), (16, 18), (12, 14)])
    d = ImageDraw.Draw(i.im)
    for a, b in (((4, 15), (10, 9)), ((19, 15), (13, 9))):
        d.line([a, b], fill=tone(c, -0.25))
    i.dot((106, 82, 74), (6, 15), (7, 15), (6, 16), (16, 15), (17, 15), (17, 16))
    i.part((110, 84, 66), "rectangle", [11, 7, 12, 18], ink=True)
    i.dot(INK[:3], (10, 5), (9, 4), (8, 4), (9, 3), (13, 5), (14, 4), (15, 4), (14, 3))
    return i.done()


def moonlace():
    im = wings((214, 218, 255), (190, 196, 244), dots=(120, 124, 190), dot_at=((5, 7), (5, 8), (6, 9), (7, 16)))
    for p in ((6, 7), (6, 8), (17, 7), (17, 8), (3, 6), (20, 6), (5, 18), (18, 18)):
        im.putpixel(p, (255, 255, 255, 255))
    return im


def glasswing():
    im = wings((192, 236, 230), (170, 222, 222), body=(52, 96, 104))
    px = im.load()
    # you see through it: the middles are thin, the veins are not
    for x0, y0, x1, y1 in ((4, 6, 8, 9), (15, 6, 19, 9), (6, 15, 9, 17), (14, 15, 17, 17)):
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                if px[x, y][3] and px[x, y][:3] != INK[:3]:
                    px[x, y] = px[x, y][:3] + (96,)
    d = ImageDraw.Draw(im)
    for a, b in (((10, 11), (4, 6)), ((13, 11), (19, 6)), ((10, 13), (6, 17)), ((13, 13), (17, 17))):
        d.line([a, b], fill=(74, 140, 146, 255))
    return im


def dragonfly():
    i = Icon()
    for pts in ([(11, 9), (3, 4), (2, 7), (10, 11)], [(12, 9), (20, 4), (21, 7), (13, 11)],
                [(11, 12), (3, 13), (3, 16), (11, 14)], [(12, 12), (20, 13), (20, 16), (12, 14)]):
        i.part((178, 232, 222), "polygon", pts, ink=True)
    i.part((72, 176, 150), "rectangle", [11, 6, 12, 21], ink=True)
    i.part((72, 176, 150), "ellipse", [10, 3, 13, 6], ink=True)
    i.dot(INK[:3], (11, 14), (12, 14), (11, 17), (12, 17))
    return i.done()


def light():
    i = Icon()
    im = i.im
    d = ImageDraw.Draw(im)
    d.ellipse([3, 3, 20, 20], fill=(255, 236, 150, 60))
    d.ellipse([6, 6, 17, 17], fill=(255, 238, 168, 120))
    i.part((255, 232, 140), "ellipse", [8, 8, 15, 15], ink=True)
    i.dot((255, 255, 236), (10, 10), (11, 10), (10, 11))
    i.dot((255, 240, 176), (4, 11), (19, 8), (12, 2), (7, 19), (17, 18))
    return i.im


def loose_letter():
    i = Icon()
    g = (204, 219, 140)
    i.part(g, "line", [(5, 19), (10, 5), (12, 4)], width=3)
    i.part(g, "line", [(12, 4), (17, 19)], width=3)
    i.part(g, "rectangle", [8, 13, 15, 14])
    i.part(g, "rectangle", [3, 19, 8, 20])
    i.part(g, "rectangle", [15, 19, 20, 20])
    return i.done()


def clay():
    i = Icon()
    c = (186, 120, 90)
    i.part(c, "polygon", [(3, 17), (5, 11), (9, 8), (13, 9), (17, 7), (20, 11), (21, 17), (16, 20), (7, 20)])
    i.part(tone(c, 0.18)[:3], "ellipse", [7, 9, 12, 13])
    i.dot(tone(c, -0.3)[:3], (10, 16), (11, 16), (12, 15), (15, 12), (16, 13))
    return i.done()


def geode():
    i = Icon()
    i.part((143, 138, 148), "polygon", [(3, 13), (5, 7), (11, 3), (18, 5), (21, 12), (18, 19), (8, 20)])
    # split open a crack's width: a purple hollow with a few bright points
    i.part((104, 62, 140), "polygon", [(8, 7), (13, 8), (17, 13), (15, 17), (11, 15), (9, 11)], ink=True)
    i.dot((190, 140, 232), (10, 9), (13, 11), (14, 14), (11, 12), (15, 13))
    i.dot((240, 220, 255), (11, 9), (13, 13))
    i.dot((110, 106, 118), (6, 16), (7, 17), (16, 7), (6, 10))
    return i.done()


def brick():
    i = Icon()
    c = (224, 80, 62)
    i.part(c, "rectangle", [3, 11, 20, 19])
    i.part(tone(c, -0.15)[:3], "rectangle", [3, 16, 20, 19], flat=True)
    for x in (5, 14):
        i.part(c, "rectangle", [x, 7, x + 4, 10], ink=False)
        i.dot(tone(c, 0.5)[:3], (x + 1, 8), (x + 2, 8))
    return i.done()


def crystal(c):
    i = Icon()
    i.part(c, "polygon", [(3, 16), (5, 9), (9, 12), (10, 19), (6, 20)], ink=True)
    i.part(c, "polygon", [(16, 12), (19, 8), (21, 15), (18, 20), (14, 19)], ink=True)
    i.part(c, "polygon", [(9, 7), (12, 2), (16, 7), (15, 20), (10, 20)], ink=True)
    d = ImageDraw.Draw(i.im)
    d.line([(12, 3), (12, 19)], fill=tone(c, 0.25))
    d.line([(10, 8), (10, 15)], fill=tone(c, 0.6))
    i.dot((255, 255, 250), (11, 6))
    return i.done()


def bulb():
    i = Icon()
    c = (202, 162, 108)
    i.part(c, "polygon", [(12, 6), (17, 11), (18, 15), (15, 19), (9, 19), (6, 15), (7, 11)])
    d = ImageDraw.Draw(i.im)
    d.line([(10, 10), (9, 15), (10, 18)], fill=tone(c, -0.25))
    d.line([(14, 10), (15, 15), (14, 18)], fill=tone(c, -0.25))
    i.part((124, 178, 92), "polygon", [(11, 7), (11, 3), (14, 2), (13, 6)], ink=True)
    i.dot((150, 112, 76), (9, 20), (12, 21), (14, 20), (11, 20))
    return i.done()


def old_coin():
    i = Icon()
    c = (198, 162, 66)
    i.part(c, "ellipse", [3, 3, 20, 20])
    d = ImageDraw.Draw(i.im)
    d.ellipse([6, 6, 17, 17], outline=tone(c, -0.3))
    d.line([(9, 12), (11, 9), (12, 14), (14, 11)], fill=tone(c, -0.4))
    i.dot((110, 150, 110), (15, 16), (16, 15), (7, 15), (8, 16))
    i.dot((255, 242, 190), (7, 6), (8, 5), (6, 7))
    return i.done()


def button():
    i = Icon()
    c = (80, 136, 184)
    i.part(c, "ellipse", [4, 4, 19, 19])
    i.part(tone(c, -0.2)[:3], "ellipse", [7, 7, 16, 16])
    i.dot(INK[:3], (10, 10), (13, 10), (10, 13), (13, 13))
    d = ImageDraw.Draw(i.im)
    d.line([(10, 10), (13, 13)], fill=(238, 226, 200, 255))
    return i.done()


def shard():
    i = Icon()
    c = (196, 112, 64)
    i.part(c, "polygon", [(4, 8), (13, 3), (21, 9), (16, 13), (18, 17), (8, 21), (7, 15)])
    d = ImageDraw.Draw(i.im)
    d.line([(6, 10), (13, 7), (19, 10)], fill=(240, 222, 180, 255))
    d.line([(8, 14), (12, 12), (15, 12)], fill=(78, 110, 150, 255))
    i.dot((78, 110, 150), (10, 16), (13, 17), (11, 18))
    return i.done()


def locket():
    i = Icon()
    c = (224, 192, 112)
    d = ImageDraw.Draw(i.im)
    d.line([(4, 3), (7, 3), (9, 5), (11, 7)], fill=tone(c, -0.2))
    d.line([(19, 3), (16, 3), (14, 5), (12, 7)], fill=tone(c, -0.2))
    i.part(c, "polygon", [(12, 9), (14, 7), (17, 7), (19, 10), (19, 13), (16, 17), (12, 21), (7, 17), (4, 13), (4, 10), (6, 7), (9, 7)], ink=True)
    i.part(tone(c, 0.3)[:3], "ellipse", [9, 11, 14, 16], ink=True)
    i.dot((255, 250, 220), (7, 9), (6, 10))
    return i.done()


def held_net():
    i = Icon(22, 44)
    i.part(WOOD, "rectangle", [10, 18, 12, 42])
    i.part((122, 78, 52), "rectangle", [10, 34, 12, 42])
    d = ImageDraw.Draw(i.im)
    # the bag hanging from the back of the hoop, then the hoop
    d.polygon([(3, 8), (1, 18), (5, 24), (9, 18), (11, 12)], fill=(222, 228, 220, 120))
    d.ellipse([3, 1, 19, 19], fill=(222, 228, 220, 90))
    for k in range(-16, 24, 4):
        for x in range(22):
            for y in (x + k, k + 20 - x):
                if 0 <= y < 26 and i.im.getpixel((x, y))[3] in (90, 120):
                    i.im.putpixel((x, y), (232, 238, 232, 220))
    d.ellipse([3, 1, 19, 19], outline=(232, 190, 104, 255), width=2)
    return i.done()


def held_hammer():
    i = Icon(20, 28)
    i.part(WOOD, "rectangle", [8, 8, 11, 26])
    i.part((122, 78, 52), "rectangle", [8, 19, 11, 26])
    i.part(IRON, "polygon", [(2, 3), (4, 1), (16, 1), (18, 3), (18, 9), (16, 11), (4, 11), (2, 9)], ink=True)
    i.part((100, 102, 118), "rectangle", [8, 2, 11, 10])
    return i.done()


def held_spade():
    i = Icon(16, 34)
    i.part(WOOD, "rectangle", [6, 14, 9, 30])
    i.part(WOOD, "rectangle", [3, 30, 12, 32], ink=True)
    i.part((126, 144, 108), "polygon", [(7, 1), (8, 1), (13, 7), (13, 16), (2, 16), (2, 7)], ink=True)
    d = ImageDraw.Draw(i.im)
    d.line([(7, 4), (7, 15)], fill=(92, 108, 84, 255))
    return i.done()


ICONS = {
    "net": net_icon, "hammer": hammer_icon, "spade": spade_icon,
    "wing_blue": lambda: wings((106, 166, 224), (84, 132, 204), dots=(226, 242, 255), dot_at=((5, 6), (6, 7))),
    "wing_moth": moth,
    "wing_dragonfly": dragonfly, "wing_light": light, "wing_moonlace": moonlace,
    "wing_sungold": lambda: wings((255, 194, 62), (236, 140, 46), dots=(255, 250, 214), dot_at=((5, 6), (6, 6), (5, 7), (7, 16))),
    "wing_glasswing": glasswing, "loose_letter": loose_letter, "clay": clay, "geode": geode, "loose_brick": brick,
    "crystal_plum": lambda: crystal((152, 92, 198)), "crystal_ember": lambda: crystal((238, 118, 60)),
    "crystal_sea": lambda: crystal((72, 184, 176)), "bulb": bulb, "old_coin": old_coin, "button": button,
    "pot_shard": shard, "locket": locket,
}
HELD = {"net": held_net, "hammer": held_hammer, "spade": held_spade}

if __name__ == "__main__":
    os.makedirs(os.path.join(OUT, "held"), exist_ok=True)
    made = []
    for k, f in ICONS.items():
        made.append(f())
        made[-1].save(os.path.join(OUT, k + ".png"))
    for k, f in HELD.items():
        made.append(f())
        made[-1].save(os.path.join(OUT, "held", k + ".png"))
    if len(sys.argv) > 1:
        sheet = Image.new("RGBA", (8 * 200, 200 * 2 + 200 + 370), (34, 62, 86, 255))
        for n, im in enumerate(made[:len(ICONS)]):
            sheet.alpha_composite(im.resize((192, 192), 0), ((n % 8) * 200 + 4, (n // 8) * 200 + 4))
        for n, im in enumerate(made[len(ICONS):]):
            sheet.alpha_composite(im.resize((im.width * 8, im.height * 8), 0), (n * 200 + 10, 610))
        for n, im in enumerate(made[:len(ICONS)]):
            sheet.alpha_composite(im, (10 + n * 30, 600 - 30))
        sheet.save(sys.argv[1])
