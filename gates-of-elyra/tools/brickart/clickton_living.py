"""
Brick art for LIVING IN CLICKTON (docs/worlds/clickton.md): the pieces that make the city of bricks somewhere people
build things together, a step at a time.

  * THE LOT'S MODELS: six authored builds (a windmill, a rocket, a sailing boat, a castle tower, a hot-air balloon and a
    little steam engine), each split into the numbered steps of an instruction booklet. For every model we bake one
    atlas: row 0 is the model after 0, 1, 2, ... n steps (frame 0 is the bare build plate), row 1 is what each step ADDS
    (the pixels that changed), so the client can drop a step's bricks in, or lift them off, with two sprites and no
    per-brick drawing.
  * the Lot's props: the plan on its stand, the bin of loose bricks.
  * THE HARBOUR WALL: a long low wall of single bricks along the quay, every brick a slot someone can set their own
    colour into; and the PICK-A-BRICK counter at its end, a bin of every colour.
  * the little brick a visitor carries from the counter to the wall.

Everything is drawn by bricks.py's renderer (the same studs, rims and order as every other prop in the city).
"""

import random

from PIL import Image

import bricks as B
from bricks import Model, Part, mul, _order, _draw_part, _rect

W, PL, D = 8, 2, 4          # the city's scale: 8 px a stud, 2 px a plate, 4 px of depth a stud row
FOOT = 8

# ── the colours the Lot's models are built from (the box's own) ────────────────────────────────────
RED, BLUE, YELLOW, GREEN, ORANGE, WHITE = B.RED, B.BLUE, B.YELLOW, B.GREEN, B.ORANGE, B.WHITE
TAN, GREY, DKGREY, BLACK, BROWN, SKY = B.TAN, B.GREY, B.DKGREY, B.BLACK, B.BROWN, B.SKY
LIME, PINK, LAVENDER, TEAL, NOUGAT = B.LIME, B.PINK, B.LAVENDER, B.TEAL, B.NOUGAT
PLATE_GREEN = (75, 151, 74)


class Steps:
    """A model built in numbered steps: `step(label)` opens the next step, `brick`/`plate`/`add` put pieces in it."""

    def __init__(self, key, name):
        self.key, self.name = key, name
        self.labels = []
        self.steps = []

    def step(self, label):
        self.labels.append(label)
        self.steps.append([])
        return self

    def add(self, x, y, z, nx, ny, ph, color, studs=True):
        self.steps[-1].append(Part(x, y, z, nx, ny, ph, color, False, studs))
        return self

    def brick(self, x, y, z, nx, ny, color):
        return self.add(x, y, z, nx, ny, 3, color)

    def plate(self, x, y, z, nx, ny, color, studs=True):
        return self.add(x, y, z, nx, ny, 1, color, studs)

    def tile(self, x, y, z, nx, ny, color):
        return self.add(x, y, z, nx, ny, 1, color, False)


# The build plate every model stands on: 10 studs wide, 6 deep, one plate tall. Models build at z >= 1 on x 1..8, y 0..5.
PLATE_NX, PLATE_NY = 10, 6


def build_plate():
    return [Part(0, 0, 0, PLATE_NX, PLATE_NY, 1, PLATE_GREEN, False, True)]


def m_windmill():
    s = Steps("windmill", "a windmill")
    s.step("the footing").brick(3, 1, 1, 4, 4, TAN).plate(2, 0, 1, 6, 1, GREEN)
    s.step("the first course").brick(3, 1, 4, 4, 4, WHITE).brick(4, 1, 4, 2, 1, BROWN)
    s.step("the second course").brick(3, 1, 7, 4, 4, WHITE).plate(4, 1, 7, 2, 1, BROWN, studs=False)
    s.step("a window").brick(3, 1, 10, 4, 4, WHITE).brick(4, 1, 10, 2, 1, SKY)
    s.step("the third course").brick(3, 1, 13, 4, 4, WHITE).plate(3, 1, 16, 4, 4, RED)
    s.step("the cap").brick(3, 1, 17, 4, 3, RED).brick(4, 1, 20, 2, 3, RED).plate(4, 1, 23, 2, 2, DKGREY)
    s.step("the hub").brick(4, 0, 14, 2, 1, DKGREY).plate(4, 0, 17, 2, 1, YELLOW)
    # four sails, standing in front of the tower in an X of single bricks
    s.step("the first sail")
    for i in range(1, 4):
        s.brick(5 + i, 0, 17 + i * 3, 1, 1, WHITE)
    s.step("the second sail")
    for i in range(1, 4):
        s.brick(4 - i, 0, 17 + i * 3, 1, 1, WHITE)
    s.step("the third sail")
    for i in range(1, 4):
        s.brick(5 + i, 0, 14 - i * 3, 1, 1, WHITE)
    s.step("the last sail")
    for i in range(1, 4):
        s.brick(4 - i, 0, 14 - i * 3, 1, 1, WHITE)
    s.step("the pennant").brick(4, 2, 26, 1, 1, DKGREY).plate(4, 2, 29, 1, 1, YELLOW).plate(5, 2, 28, 2, 1, RED, studs=False)
    return s


def m_rocket():
    s = Steps("rocket", "a rocket")
    s.step("the launch pad").plate(1, 0, 1, 8, 6, DKGREY).plate(2, 1, 2, 6, 4, YELLOW, studs=False)
    s.step("the fins").brick(2, 2, 3, 1, 2, RED).brick(7, 2, 3, 1, 2, RED).brick(3, 1, 3, 4, 1, RED)
    s.step("the engine").brick(3, 2, 3, 4, 2, GREY).brick(4, 2, 6, 2, 2, DKGREY)
    s.step("the first stage").brick(3, 1, 6, 4, 3, WHITE).brick(3, 1, 9, 4, 3, WHITE)
    s.step("a stripe").plate(3, 1, 12, 4, 3, RED).brick(3, 1, 13, 4, 3, WHITE)
    s.step("the porthole").brick(4, 1, 16, 2, 1, SKY).brick(3, 1, 16, 1, 3, WHITE).brick(6, 1, 16, 1, 3, WHITE).brick(4, 2, 16, 2, 2, WHITE)
    s.step("the second stage").brick(3, 1, 19, 4, 3, WHITE).plate(3, 1, 22, 4, 3, BLUE)
    s.step("the shoulders").brick(4, 1, 23, 2, 3, WHITE).brick(3, 2, 23, 1, 1, WHITE).brick(6, 2, 23, 1, 1, WHITE)
    s.step("the nose").brick(4, 1, 26, 2, 2, RED).brick(4, 2, 29, 2, 1, RED)
    s.step("the tip").plate(4, 2, 32, 1, 1, YELLOW).plate(5, 2, 32, 1, 1, YELLOW).brick(4, 2, 33, 1, 1, WHITE, )
    return s


def m_sailboat():
    s = Steps("sailboat", "a sailing boat")
    s.step("the sea").plate(1, 0, 1, 8, 6, BLUE).plate(1, 0, 2, 2, 1, SKY, studs=False).plate(7, 4, 2, 2, 1, SKY, studs=False)
    s.step("the keel").brick(3, 2, 2, 4, 2, BROWN)
    s.step("the hull").brick(2, 1, 5, 6, 3, RED).brick(1, 2, 5, 1, 2, RED).brick(8, 2, 5, 1, 1, RED)
    s.step("the gunwale").plate(1, 1, 8, 8, 3, WHITE).plate(8, 2, 8, 1, 1, WHITE)
    s.step("the deck").plate(2, 2, 9, 6, 2, NOUGAT, studs=False).brick(6, 2, 9, 2, 2, BROWN)
    s.step("the mast").brick(4, 2, 9, 1, 1, DKGREY).brick(4, 2, 12, 1, 1, DKGREY).brick(4, 2, 15, 1, 1, DKGREY)
    s.step("more mast").brick(4, 2, 18, 1, 1, DKGREY).brick(4, 2, 21, 1, 1, DKGREY).brick(4, 2, 24, 1, 1, DKGREY)
    s.step("the mainsail").brick(5, 2, 12, 3, 1, WHITE).brick(5, 2, 15, 2, 1, WHITE).brick(5, 2, 18, 2, 1, WHITE).brick(5, 2, 21, 1, 1, WHITE)
    s.step("the jib").brick(2, 2, 12, 2, 1, WHITE).brick(3, 2, 15, 1, 1, WHITE).brick(3, 2, 18, 1, 1, WHITE)
    s.step("the flag").plate(4, 2, 27, 1, 1, YELLOW).plate(5, 2, 26, 2, 1, YELLOW, studs=False)
    return s


def m_tower():
    s = Steps("tower", "a castle tower")
    stone = [GREY, mul(GREY, 0.9), mul(GREY, 1.08)]
    rng = random.Random(7)

    def ring(z, door=False, window=False):
        for x in range(2, 8):
            for y in (1, 4):
                if door and y == 1 and x in (4, 5):
                    continue
                if window and y == 1 and x == 4:
                    continue
                s.brick(x, y, z, 1, 1, rng.choice(stone))
        for y in (2, 3):
            for x in (2, 7):
                s.brick(x, y, z, 1, 1, rng.choice(stone))

    s.step("the foundation").plate(1, 0, 1, 8, 6, DKGREY)
    s.step("the doorway")
    ring(2, door=True)
    s.add(4, 1, 2, 2, 1, 3, BROWN)
    s.step("the second course")
    ring(5, door=True)
    s.add(4, 1, 5, 2, 1, 3, BROWN)
    s.step("the lintel").brick(3, 1, 8, 4, 1, DKGREY).brick(2, 1, 8, 1, 1, rng.choice(stone)).brick(7, 1, 8, 1, 1, rng.choice(stone))
    for y in (2, 3, 4):
        s.brick(2, y, 8, 1, 1, rng.choice(stone)).brick(7, y, 8, 1, 1, rng.choice(stone))
    s.brick(3, 4, 8, 4, 1, rng.choice(stone))
    s.step("an arrow slit")
    ring(11, window=True)
    s.add(4, 1, 11, 1, 1, 3, BLACK)
    s.step("the next course")
    ring(14, window=True)
    s.add(4, 1, 14, 1, 1, 3, BLACK)
    s.step("the floor").plate(1, 0, 17, 8, 6, DKGREY)
    s.step("the battlements")
    for x in (1, 3, 5, 7):
        s.brick(x, 0, 18, 1, 1, rng.choice(stone)).brick(x + 1, 5, 18, 1, 1, rng.choice(stone))
    for y in (2, 4):
        s.brick(1, y, 18, 1, 1, rng.choice(stone)).brick(8, y - 1, 18, 1, 1, rng.choice(stone))
    s.step("the flagpole").brick(6, 3, 18, 1, 1, DKGREY).brick(6, 3, 21, 1, 1, DKGREY).brick(6, 3, 24, 1, 1, DKGREY)
    s.step("the banner").brick(4, 3, 24, 2, 1, BLUE).plate(4, 3, 23, 2, 1, YELLOW, studs=False).plate(6, 3, 27, 1, 1, YELLOW)
    return s


def m_balloon():
    s = Steps("balloon", "a hot-air balloon")
    s.step("the landing mat").plate(2, 1, 1, 6, 4, LIME).plate(3, 2, 2, 4, 2, GREEN, studs=False)
    s.step("the basket").brick(4, 2, 3, 2, 2, BROWN).plate(4, 2, 6, 2, 2, NOUGAT, studs=False)
    s.step("the ropes").brick(4, 2, 7, 1, 1, TAN).brick(5, 3, 7, 1, 1, TAN).brick(4, 2, 10, 1, 1, TAN).brick(5, 3, 10, 1, 1, TAN)
    s.step("the burner").plate(4, 2, 13, 2, 2, DKGREY).plate(4, 2, 14, 2, 2, ORANGE, studs=False)
    bands = [RED, YELLOW, BLUE, YELLOW, RED, WHITE]

    def band(z, x0, x1, i):
        for x in range(x0, x1):
            s.brick(x, 2, z, 1, 2, bands[(x + i) % len(bands)])

    s.step("the skirt")
    band(15, 3, 7, 0)
    s.step("the first band")
    band(18, 2, 8, 1)
    s.step("the widest band")
    band(21, 1, 9, 2)
    s.step("the next band")
    band(24, 1, 9, 3)
    s.step("the shoulder")
    band(27, 2, 8, 4)
    s.step("the crown")
    band(30, 3, 7, 5)
    s.plate(4, 2, 33, 2, 2, RED)
    return s


def m_engine():
    s = Steps("engine", "a little steam engine")
    s.step("the track").plate(0, 1, 1, 10, 4, DKGREY).plate(0, 1, 2, 10, 1, GREY, studs=False).plate(0, 4, 2, 10, 1, GREY, studs=False)
    s.step("the wheels").brick(2, 0, 2, 1, 1, BLACK).brick(4, 0, 2, 1, 1, BLACK).brick(7, 0, 2, 1, 1, BLACK).brick(2, 4, 2, 1, 1, BLACK).brick(4, 4, 2, 1, 1, BLACK).brick(7, 4, 2, 1, 1, BLACK)
    s.step("the frame").plate(1, 1, 5, 8, 3, RED).plate(1, 0, 5, 8, 1, RED, studs=False).plate(9, 1, 5, 1, 3, BLACK)
    s.step("the boiler").brick(4, 1, 6, 5, 3, GREEN).brick(4, 1, 9, 5, 3, GREEN)
    s.step("the brass bands").plate(6, 1, 9, 1, 3, YELLOW, studs=False).plate(8, 1, 12, 1, 3, YELLOW)
    s.step("the cab").brick(1, 1, 6, 3, 3, GREEN).brick(1, 1, 9, 3, 3, GREEN).brick(2, 1, 9, 1, 1, SKY)
    s.step("the roof").brick(1, 1, 12, 3, 3, GREEN).plate(1, 0, 15, 3, 4, BLACK)
    s.step("the chimney").brick(7, 2, 12, 1, 1, BLACK).brick(7, 2, 15, 1, 1, BLACK).plate(7, 2, 18, 1, 1, YELLOW)
    s.step("the dome and the lamp").brick(5, 2, 12, 1, 1, YELLOW).brick(9, 1, 6, 1, 1, YELLOW).plate(9, 1, 9, 1, 1, WHITE)
    s.step("a puff of steam").plate(7, 2, 19, 1, 1, WHITE, studs=False).brick(7, 2, 20, 2, 1, WHITE).brick(8, 2, 23, 1, 1, WHITE)
    return s


MODELS = [m_windmill, m_rocket, m_sailboat, m_tower, m_balloon, m_engine]


def _canvas(parts):
    x0 = min(p.x for p in parts)
    x1 = max(p.x + p.nx for p in parts)
    ymax = max(p.y + p.ny for p in parts)
    top = max(p.z + p.ph for p in parts)
    pad = 2
    w = (x1 - x0) * W + pad * 2
    h = top * PL + ymax * D + 2 + pad + FOOT
    return w, h, x0


def _paint(parts, size, x0):
    w, h = size
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ox = 2 - x0 * W
    oy = h - FOOT
    for p in _order(parts):
        _draw_part(img, p, ox, oy, W, PL, D, "base")
    return img


def _with_plate_shadow(img):
    """A hard shadow under the build plate, a stud down and to the right, like every prop's."""
    w, h = img.size
    sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ox = 2
    oy = h - FOOT
    _rect(sh, ox + 2, oy - PLATE_NY * D + 2, ox + PLATE_NX * W + W // 2, oy + 2, (20, 20, 40, 60))
    sh.alpha_composite(img)
    return sh


def model_atlas(steps):
    """The baked atlas for one model and its index: row 0 the model after 0..n steps, row 1 each step's own pixels."""
    plate = build_plate()
    every = plate + [p for st in steps.steps for p in st]
    w, h, x0 = _canvas(every)
    n = len(steps.steps)
    atlas = Image.new("RGBA", (w * (n + 1), h * 2), (0, 0, 0, 0))
    prev = None
    have = list(plate)
    for k in range(n + 1):
        if k > 0:
            have = have + steps.steps[k - 1]
        frame = _with_plate_shadow(_paint(have, (w, h), x0))
        atlas.paste(frame, (k * w, 0))
        if prev is not None:
            diff = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            a, b = prev.load(), frame.load()
            dp = diff.load()
            for yy in range(h):
                for xx in range(w):
                    if a[xx, yy] != b[xx, yy] and b[xx, yy][3] > 0:
                        dp[xx, yy] = b[xx, yy]
            atlas.paste(diff, (k * w, h))
        prev = frame
    # where the plate's front-left foot is in each frame, and the plate's centre, so the client can stand it on the ground
    index = {"key": steps.key, "name": steps.name, "steps": n, "labels": steps.labels, "frame": [w, h],
             "foot": [2 + PLATE_NX * W // 2, h - FOOT]}
    return atlas, index


# ── the Lot's props ─────────────────────────────────────────────────────────────────────────────────
def prop_plan():
    """The plan on its stand: a little lectern with the open booklet, its pages white with a coloured picture."""
    m = Model()
    m.brick(1, 1, 0, 1, 1, DKGREY)
    m.brick(1, 1, 3, 1, 1, DKGREY)
    m.plate(0, 0, 6, 3, 2, DKGREY)
    m.plate(0, 0, 7, 3, 2, WHITE, studs=False)
    m.plate(0, 0, 8, 1, 1, RED, studs=False)
    m.plate(2, 1, 8, 1, 1, BLUE, studs=False)
    return m


def prop_brick_bin():
    """A wide bin brimming with loose bricks of every colour: where the models' bricks go back to."""
    m = Model()
    m.brick(0, 0, 0, 4, 3, YELLOW)
    m.plate(0, 0, 3, 4, 3, mul(YELLOW, 0.8), studs=False)
    rng = random.Random(12)
    for x in range(4):
        for y in range(3):
            m.plate(x, y, 4, 1, 1, rng.choice([RED, BLUE, GREEN, WHITE, ORANGE, PINK, LIME, SKY]))
    m.brick(1, 1, 5, 2, 1, RED)
    m.plate(0, 2, 5, 1, 1, BLUE)
    return m


# ── the Harbour Wall and the Pick-a-Brick counter ───────────────────────────────────────────────────
WALL_ROWS = 3
SAND = (222, 200, 150)
WALL_EMPTY = (232, 222, 196)


def harbour_wall(cols):
    """The wall: `cols` single bricks long, WALL_ROWS courses tall, every brick a pale, empty slot, with a row of studs
    along its top. Bottom edge FOOT px below the wall's foot, left edge at x = 0 (the first slot's left)."""
    m = Model()
    rng = random.Random(31)
    for r in range(WALL_ROWS):
        for c in range(cols):
            v = 1.0 + rng.uniform(-0.03, 0.03)
            m.brick(c, 0, r * 3, 1, 1, mul(WALL_EMPTY, v))
    w = cols * W + 4
    h = WALL_ROWS * 3 * PL + D + 2 + 2 + FOOT
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for p in _order(m.parts):
        _draw_part(img, p, 2, h - FOOT, W, PL, D, "base")
    sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    _rect(sh, 4, h - FOOT - D + 2, w - 1, h - FOOT + 2, (20, 20, 40, 50))
    sh.alpha_composite(img)
    return sh


# the colours of the Pick-a-Brick counter (and of the bricks people set): name, colour
PICK = [("red", RED), ("orange", ORANGE), ("yellow", YELLOW), ("lime", LIME), ("green", GREEN),
        ("sky blue", SKY), ("blue", BLUE), ("pink", PINK)]


def pick_counter():
    """A long low counter of grey bricks with an open bin of each colour, two studs wide each, heaped with studs."""
    m = Model()
    n = len(PICK)
    m.brick(0, 0, 0, n * 2, 2, DKGREY)
    for i, (_name, col) in enumerate(PICK):
        x = i * 2
        m.plate(x, 0, 3, 2, 2, GREY, studs=False)
        m.add(x, 0, 4, 2, 1, 2, mul(col, 0.85), True, False)       # the bin's front lip
        m.plate(x, 1, 4, 2, 1, col)                                 # the heap behind it
        m.plate(x, 1, 5, 1, 1, mul(col, 1.08))
    # a sign along the back: PICK A BRICK, as a row of white tiles
    m.add(0, 2, 0, n * 2, 1, 9, (200, 200, 205), False, False)
    m.plate(0, 2, 9, n * 2, 1, WHITE, studs=True)
    # (tint flag on the lips is never used: the counter has no tint layer)
    for p in m.parts:
        p.tint = False
    return m


def carried_brick():
    """A single 2x1 brick, white, for the client to tint: the brick a visitor carries from the counter to the wall."""
    m = Model()
    m.brick(0, 0, 0, 2, 1, (236, 236, 236))
    return B.render(m, "base", foot=2, pad=1)
