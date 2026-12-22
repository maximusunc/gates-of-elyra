"""Ebbmere's one bag picture, in pixel art like every item: a stoppered bottle with a note in it. The world itself is
watercolour (tools/watercolor/). Baked by tools/gen_ebbmere.py."""
import math

from nocthollow import Canvas

GLASS = ((0.20, 0.42, 0.38), (0.36, 0.62, 0.54), (0.66, 0.88, 0.80))
CORK = ((0.46, 0.32, 0.20), (0.66, 0.48, 0.30), (0.84, 0.68, 0.46))
NOTE = ((0.78, 0.72, 0.58), (0.92, 0.87, 0.74), (1.0, 0.98, 0.90))


def _bottle(c, a, b, note=True):
    """A stoppered glass bottle from its base `a` to its neck `b` (a cork beyond), with a note curled up inside."""
    ax, ay = a
    bx, by = b
    L = math.hypot(bx - ax, by - ay)
    ux, uy = (bx - ax) / L, (by - ay) / L
    body = (ax + ux * L * 0.62, ay + uy * L * 0.62)
    mask = set()
    c.line(a, body, lambda x, y, dx, dy: mask.add((x, y)), width=4.6)
    c.line(body, b, lambda x, y, dx, dy: mask.add((x, y)), width=2.2)
    for (x, y) in mask:
        up = (x, y - 1) not in mask or (x - 1, y) not in mask
        down = (x, y + 1) not in mask or (x + 1, y) not in mask
        c.put(x, y, GLASS[2] if up and not down else (GLASS[0] if down and not up else GLASS[1]))
    if note:   # the note: a little curl of paper seen through the glass
        for t in (0.22, 0.32, 0.42, 0.52):
            c.put(ax + ux * L * t, ay + uy * L * t, NOTE[1])
        c.put(ax + ux * L * 0.32 - uy, ay + uy * L * 0.32 + ux, NOTE[0])
    # a gleam down the glass, and the cork
    c.put(ax + ux * L * 0.25 + uy * 1.4, ay + uy * L * 0.25 - ux * 1.4, (0.94, 1.0, 0.96), solid=False)
    c.put(ax + ux * L * 0.4 + uy * 1.4, ay + uy * L * 0.4 - ux * 1.4, (0.94, 1.0, 0.96), solid=False)
    c.line((bx, by), (bx + ux * 2.0, by + uy * 2.0), lambda x, y, dx, dy: c.put(x, y, CORK[1]), width=2.0)
    c.put(bx + ux * 2.0, by + uy * 2.0 - 1, CORK[2])


def bottle_icon():
    """assets/sprites/items/eb_bottle.png: the bag's and the hotbar's bottle."""
    c = Canvas(16, 16)
    _bottle(c, (3.5, 12.5), (10.5, 5.5))
    c.outline()
    return c.img
