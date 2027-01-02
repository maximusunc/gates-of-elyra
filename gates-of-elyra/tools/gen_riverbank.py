#!/usr/bin/env python3
"""Draw the Riverbank's three own items as they look in your bag and on the item bar (docs/worlds/riverbank.md), each with its .import:

  assets/sprites/items/rb_windfall_apple.png, rb_heron_feather.png, rb_red_float.png

The world itself is modelling clay: tools/riverbank_look/. Pillow only (tools-only); the PNGs are committed. After running it, run
`godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_riverbank.py
"""
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))
OUTLINE = (44, 38, 34, 255)


def _save(img, rel):
    path = os.path.join(ROOT, rel)
    img.save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel)


class Canvas:
    def __init__(self, w, h):
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.w, self.h = w, h

    def px(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.img.putpixel((int(x), int(y)), c)

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.img.getpixel((int(x), int(y)))
        return (0, 0, 0, 0)

    def ellipse(self, cx, cy, rx, ry, c, shade=None, light=None):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                dx = (x + 0.5 - cx) / max(rx, 0.01)
                dy = (y + 0.5 - cy) / max(ry, 0.01)
                d = dx * dx + dy * dy
                if d <= 1.0:
                    col = c
                    if shade and (dy > 0.35 or (dx > 0.55 and dy > -0.1)):
                        col = shade
                    if light and dy < -0.35 and dx < 0.2:
                        col = light
                    self.px(x, y, col)

    def line(self, x0, y0, x1, y1, c):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n + 1):
            t = i / max(n, 1)
            self.px(round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t), c)

    def rect(self, x, y, w, h, c):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.px(xx, yy, c)

    def outline(self, c=OUTLINE, x0=0, y0=0, x1=None, y1=None):
        x1 = self.w if x1 is None else x1
        y1 = self.h if y1 is None else y1
        add = []
        for y in range(y0, y1):
            for x in range(x0, x1):
                if self.get(x, y)[3] > 0:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if x0 <= x + dx < x1 and y0 <= y + dy < y1 and self.get(x + dx, y + dy)[3] > 0 \
                            and self.get(x + dx, y + dy) != c:
                        add.append((x, y))
                        break
        for x, y in add:
            self.px(x, y, c)


# ── the river's own items (16x16 icons) ────────────────────────────────────────────────────────────────────────────
def item_apple():
    cv = Canvas(16, 16)
    cv.ellipse(8, 9.5, 5.0, 4.6, (206, 62, 48, 255), shade=(156, 40, 36, 255), light=(236, 120, 96, 255))
    cv.px(6, 7, (252, 200, 182, 255))
    cv.line(8, 5, 8, 3, (96, 70, 40, 255))
    cv.ellipse(10.5, 3.5, 1.8, 1.0, (98, 150, 64, 255))
    cv.outline()
    return cv.img


def item_feather():
    cv = Canvas(16, 16)
    for i in range(12):
        x, y = 3 + i, 13 - i
        w = 1 if i < 2 or i > 10 else (2 if i < 4 or i > 8 else 3)
        for k in range(0, w):
            cv.px(x + k, y + k - 1, (198, 204, 214, 255))
            cv.px(x - k, y - k + 1, (160, 166, 178, 255))
    cv.line(2, 14, 14, 2, (238, 240, 242, 255))
    cv.outline((90, 94, 104, 255))
    return cv.img


def item_float():
    cv = Canvas(16, 16)
    cv.line(8, 1, 8, 2, (30, 30, 30, 255))
    cv.ellipse(8, 5.5, 2.6, 2.8, (216, 44, 36, 255), shade=(170, 30, 28, 255), light=(246, 120, 100, 255))
    cv.rect(6, 7, 5, 3, (240, 236, 226, 255))
    cv.rect(7, 10, 3, 2, (226, 220, 206, 255))
    cv.line(8, 12, 8, 14, (168, 132, 90, 255))
    cv.outline()
    return cv.img


if __name__ == "__main__":
    _save(item_apple(), "assets/sprites/items/rb_windfall_apple.png")
    _save(item_feather(), "assets/sprites/items/rb_heron_feather.png")
    _save(item_float(), "assets/sprites/items/rb_red_float.png")
