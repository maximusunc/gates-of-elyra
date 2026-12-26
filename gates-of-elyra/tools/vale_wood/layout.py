"""Where everything in the Vale stands: the one place its plan is written. `python layout.py` -> layout.json (world px, the middle of the
Vale at 0, 0), which ground.py lights and paints and tools/gen_vale_world.py turns into the world's spec. The plan the owner agreed: docs/world-mediums-design.md."""
import json, math, os, random
import numpy as np
import bpy  # noqa: F401  (mathutils comes with it)
from mathutils import Vector, noise as nz
HERE = os.path.dirname(os.path.abspath(__file__)); W, H = 2200, 1700; PX = 17.6; PY = PX * math.sin(math.radians(36))
px = lambda x, y: (x * PX, -y * PY)
def G(x, y):
    """The drawn plan bent a little, and opened out away from the heart, so nothing in the wood is quite straight."""
    q = min(1, max(0, (math.hypot(x, y * .588) - 16) / 16)); q = q * q * (3 - 2 * q); k = 1 + .10 * q; v = Vector((x / 13, y / 20, 0)); return x * k + 2.3 * q * nz.noise(v + Vector((0, 0, 4))), y * k + 3.6 * q * nz.noise(v + Vector((0, 0, 9)))
at = lambda x, y: px(*G(x, y))
def curve(P, step=.05):
    P = [np.array(p, float) for p in P]; o = []
    for i in range(len(P) - 1):
        a, b, c, d = P[max(0, i - 1)], P[i], P[i + 1], P[min(len(P) - 1, i + 2)]
        for t in np.arange(0, 1, step): o.append(.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3))
    return np.array([at(*q) for q in o + [P[-1]]])
PATHS = [curve(p) for p in (
    [(.6, 8.2), (.5, 5), (.2, 1), (-.6, -3), (-1.6, -8), (-3, -15), (-7, -25), (-12, -36), (-14, -46)],      # from the Gateway, south to the Meadow
    [(.3, .4), (4, -.8), (8, -1.3), (11.5, -1.2), (15, -.6), (20, 2), (25, 8), (31, 23), (34, 42)],          # over the bridge to the Overlook
    [(0, -.5), (-4, .2), (-8, 1.6), (-11.3, 3.6)],                                                           # to the round door
    [(-8, 1.6), (-14, -1.5), (-20, -4), (-27, -5), (-35, -4)],                                               # west to the Hollow
    [(-24, 22), (-20, 15), (-17.5, 7), (-16, 1), (-14, -1.5)],                                               # the one small path from the waking glade
    [(-35, -4), (-40, 14), (-37, 32), (-32, 45), (-20, 52), (-6, 50), (4, 52), (16, 50), (26, 46), (34, 42)],                      # the round walk: north
    [(34, 42), (42, 26), (44, 8), (41, -10), (36, -22), (26, -23), (16, -26), (8, -33), (-2, -42), (-14, -46), (-26, -42), (-36, -28), (-38, -14), (-35, -4)])]   # and south
BROOK = curve([(5, 62), (6, 56), (8, 46), (13, 36), (15.5, 26), (16, 18), (15, 12), (13.4, 7), (12.2, 3), (11.5, .2), (11.4, -2.4), (10.4, -5.5), (9.8, -9), (9.5, -16), (9, -23), (12, -29.5), (18, -36), (26, -40)])
POOLS = [(*at(a, b), c * .86 * PX, d * .86 * PY) for a, b, c, d in ((36, -40, 12, 14.5), (27, -37, 6, 8), (44, -46, 7, 9), (9.5, -16, 4.4, 5.0), (-42, -9, 3.2, 3.4), (5, 61, 1.7, 2.2))]
meet = lambda A, B: tuple(A[np.unravel_index(np.hypot(A[:, None, 0] - B[None, :, 0], A[:, None, 1] - B[None, :, 1]).argmin(), (len(A), len(B)))[0]])
P = dict(gate=px(.6, 9), door=px(-11.4, 4.6), oak=px(-11.5, 6), hearth=px(-8.4, -5), signpost=px(3, 1.2), bridge=px(11.5, -1.2), footbridge=meet(PATHS[5], BROOK), ford=meet(PATHS[6], BROOK), rod_post=px(4.3, -14.2), pool=px(9.5, -16),
         wake=at(-24, 22.6), crystal=at(-20.6, 25.5), hollow=at(-36, -4), birchwood=at(-31, 45), spring=at(5, 60), overlook=at(35.5, 48), lake=at(36, -40), meadow=at(-14, -46), mushrooms=at(-28.5, 42.5), leaning_pillar=at(38.2, 49.5), bench=at(33.2, 47.6),
         basin=at(-19, -41), fallen_stone=at(-8.5, -51), log=at(-37.5, 2), chime_stone=at(18.6, 5.4), berry_bush=at(26.8, 8.4), dig_mound=at(17.6, -3.2), wildflowers=at(-15.5, -43.5), glade=at(21.5, 7))
GAPS = [(P['bridge'], 25), (P['footbridge'], 24), (P['ford'], 24)]       # where the brook can be crossed
# the water, as circles: what's drawn, what stops you and what you can fish in are all these (a gap is only not walled)
def fill(a, b, rx, ry):
    o = []; r = min(rx, ry); n = max(1, int(abs(rx - ry) / (r * .35)) + 1)
    for i in range(-n, n + 1): t = i / n; o.append([a + (rx - r) * t, b + (ry - r) * t, r * (1 - .10 * t * t)])
    for k in range(int(6.283 * max(rx, ry) / 26) if max(rx, ry) > 60 else 0): q = k * 26 / max(rx, ry); j = .82 + .05 * math.sin(q * 3 + a); o.append([a + rx * j * math.cos(q), b + ry * j * math.sin(q), r * .17 + 3 * math.sin(q * 5)])
    return o
WATER = [q for p in POOLS for q in fill(*p)]; run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(BROOK, axis=0).T))])
for s in np.arange(0, run[-1], 8.): WATER.append([float(np.interp(s, run, BROOK[:, 0])), float(np.interp(s, run, BROOK[:, 1])), 11.5 + 1.8 * math.sin(s / 47) + 1.2 * math.sin(s / 19)])
WC = np.array(WATER); wet = lambda x, y: (np.hypot(WC[:, 0] - x, WC[:, 1] - y) - WC[:, 2]).min()
AP = np.concatenate(PATHS); onpath = lambda x, y: np.hypot(AP[:, 0] - x, AP[:, 1] - y).min()
GLADES = [(-10, -5, 345, 150)] + [(*at(x, y), c, d) for x, y, c, d in ((-24, 24, 150, 88), (-32, 45, 150, 90), (4.5, 56, 110, 52), (35.5, 47, 165, 92), (36, -40, 240, 172), (-14, -46.5, 250, 118), (-36, -4, 155, 86), (21.5, 7, 110, 55), (9.5, -16, 115, 64))]
inglade = lambda x, y, k=1.: any(((x - a) / (c * k)) ** 2 + ((y - b) / (d * k)) ** 2 < 1 for a, b, c, d in GLADES)
R = random.Random(5); TREES = []; SMALL = []; DECALS = []; HANG = []; got = []
def tree(k, x, y): TREES.append([k, round(x), round(y)]); got.append((x, y))
# the heart's own trees, as drawn
tree('home_oak', *P['oak']); [tree(k, *px(x, y)) for k, x, y in (('beech_a', 15.6, 5.2), ('oak_a', -15.6, 11), ('oak_c', -5, 14.6), ('oak_b', 1.2, 15.6), ('gold', 6.6, 14), ('oak_d', -9.5, 17), ('birch_a', -4.4, 10.8), ('birch_b', -3.7, 11.6), ('blossom', 4.6, 10.0))]
[tree(k, *at(x, y)) for k, x, y in (('great_oak', -44, 7), ('great_beech', 42, 57), ('birch_a', -29, 42), ('birch_b', -36, 49), ('birch_c', -27, 50), ('birch_a', -39, 42), ('blossom', -24, -52), ('blossom', -3, -40), ('blossom', 28, 51), ('blossom', -45, 2), ('blossom', -29, 27))]
def free(x, y, gap, tall=112, wide=40):
    if any((x - a) ** 2 + ((y - b) * 1.25) ** 2 < gap * gap for a, b in got) or onpath(x, y) < 34 or wet(x, y) < 20: return False
    if ((np.abs(AP[:, 0] - x) < wide) & (AP[:, 1] < y) & (AP[:, 1] > y - tall)).any() and R.random() < .93: return False       # nothing tall stands on the near side of a path
    return all(((x - a) / (c + 18)) ** 2 + ((y - b) / (d + 14)) ** 2 > 1 and not (abs(x - a) < c * .9 and y > b and y - tall < b + d * .62) for a, b, c, d in GLADES)
KIND = dict(oak=['oak_a', 'oak_b', 'oak_c', 'oak_d', 'beech_b'], birch=['birch_a', 'birch_b', 'birch_c'], fir=['fir_a', 'fir_b'], willow=['willow'], gold=['gold'])
for i in range(15000):
    x, y = R.uniform(-1160, 1160), R.uniform(-860, 970); e = max(abs(x) / 930, abs(y) / 710); w = math.hypot((x - GLADES[1][0]) / 265, (y - GLADES[1][1] - 20) / 175); f = nz.noise(Vector((x / 210, y / 210, 7))) + .5 * nz.noise(Vector((x / 90, y / 90, 3)))
    if (e < 1 and f < -.10 + .12 * (1 - e) and not .62 < w < 1) or not free(x, y, 56 if e > 1 else 66): continue
    k = 'birch' if math.hypot(x - GLADES[2][0], (y - GLADES[2][1]) * 1.3) < 330 and R.random() < .8 else 'fir' if y < -500 and R.random() < .75 or R.random() < .06 else 'willow' if math.hypot(x - GLADES[5][0], y - GLADES[5][1]) < 330 and R.random() < .6 else 'gold' if R.random() < .035 else 'oak'
    tree(R.choice(KIND[k]), x, y)
# what's small and stands up
busy = [(*P[k], r) for k, r in dict(gate=60, door=40, hearth=62, signpost=26, bridge=44, footbridge=40, ford=34, rod_post=24, wake=44, crystal=26, mushrooms=44, leaning_pillar=34, bench=34, basin=26, fallen_stone=38, log=48, chime_stone=22, berry_bush=34, dig_mound=30, wildflowers=46).items()]; ST = []
def small(k, x, y, gap=11, path=16, far=1, solid=0):
    if abs(x) > 1096 or abs(y) > 846 or wet(x, y) < 4 or onpath(x, y) < path or any(math.hypot(x - a, y - b) < r * far for a, b, r in busy) or any(math.hypot(x - a, y - b) < gap for _, a, b in SMALL) or any(math.hypot(x - a, y - b) < 9 + solid for a, b in got): return False
    SMALL.append([k, round(x), round(y)]); return True
for k, x, y in (('rock_c', -7.2, 9.4), ('rock_b', 3.9, 8.4), ('rock_c', -14.9, 2.4), ('rock_c', 13.6, 2.4), ('rock_a', -3.2, 9), ('rock_c', 14.2, -5), ('rock_a', -6.4, 7.2), ('rock_a', 13, .2), ('rock_a', 10, -3.2), ('rock_a', 12.4, -3.6), ('rock_a', -13.4, -4.5), ('rock_a', 5.4, -9.6), ('foxglove', -13.2, 4.4), ('foxglove', -9, 5.2), ('toadstools_a', -13, 4.3)): SMALL.append([k, *map(round, px(x, y))])
c0 = at(35.5, 49)
for i in range(7): a = .35 + i * .9; q = (c0[0] + 88 * math.cos(a), c0[1] - 62 * math.sin(a)); onpath(*q) > 26 and math.hypot(q[0] - P['bench'][0], q[1] - P['bench'][1]) > 34 and math.hypot(q[0] - P['leaning_pillar'][0], q[1] - P['leaning_pillar'][1]) > 34 and SMALL.append(['standing_' + 'abc'[i % 3], round(q[0]), round(q[1])])
for i in range(11): a = R.uniform(-.3, 3.5); small(R.choice(['rock_b', 'rock_c', 'rocks']), P['spring'][0] + 50 * math.cos(a), P['spring'][1] - 30 * math.sin(a), 20, solid=8)
def lots(c, sx, sy, n, kinds):
    for i in range(n * 3): small(R.choice(kinds) + '_' + R.choice('ab'), c[0] + R.gauss(0, sx), c[1] + R.gauss(0, sy), 17, 18)
for x, y, sx, sy, n, k in ((-14, -45, 105, 48, 34, ['daisies', 'pinks', 'buttercups', 'violets', 'corals']), (-31, 45, 78, 44, 26, ['bluebells', 'bluebells', 'violets']), (35, 46, 68, 34, 11, ['daisies', 'buttercups']), (-36, -5, 68, 34, 10, ['daisies', 'violets']), (21.5, 7, 52, 27, 7, ['pinks', 'daisies']), (-24, 24, 92, 46, 17, ['daisies', 'violets', 'pinks']), (25, -28, 78, 46, 9, ['buttercups', 'daisies'])): lots(at(x, y), sx, sy, n, k)
for x, y, n, s, k in ((3.4, -7.5, 5, 1.6, 'daisies'), (-4.6, -9.6, 5, 1.6, 'violets'), (4.6, 7.4, 3, 1, 'pinks'), (-7.6, 6.6, 3, 1, 'violets'), (-14.4, 3.4, 3, 1, 'daisies'), (14.2, -3.2, 4, 1.2, 'buttercups'), (6.4, -4.2, 3, 1.2, 'daisies'), (2.4, -12, 4, 1.4, 'pinks'), (-12.4, -7.6, 3, 1.2, 'buttercups'), (-1.8, 8.2, 3, 1, 'buttercups'), (8.5, 6.5, 4, 1.4, 'daisies'), (9.6, 3, 2, 1, 'violets')):
    for i in range(n * 2): small(k + '_' + R.choice('ab'), *px(x + R.gauss(0, s), y + R.gauss(0, s)), 15, 15)
for i in range(1500):       # the wood's floor
    x, y = R.uniform(-1090, 1090), R.uniform(-835, 840)
    if inglade(x, y, .86): continue
    k = R.choices(['fern_a', 'fern_b', 'fern_c', 'bush_a', 'bush_b', 'bush_c', 'tuft_a', 'tuft_c', 'toadstools_a', 'toadstools_b', 'rock_a', 'rock_b', 'stump', 'foxglove', 'violets_a'], [12, 11, 9, 5, 4, 3, 12, 7, 2, 2, 2, 1.4, .6, 1.4, 2])[0]; small(k, x, y, 19 if k[0] != 't' else 14, 26 if k[:4] in ('bush', 'rock', 'stum') else 20, solid=6 if k[:4] in ('bush', 'rock', 'stum') else 0)
for i in range(1500):       # and the grass of the open places, thicker away from the middle
    a, b, c, d = GLADES[i % len(GLADES)]; t = R.uniform(0, 6.283); q = math.sqrt(R.random()) ** .7; small(R.choice(['tuft_a', 'tuft_a', 'tuft_b', 'tuft_c', 'tuft_b', 'daisies_a']), a + c * q * math.cos(t), b + d * q * math.sin(t), 24, 15)
for x, y, r in WATER:       # reeds along the banks
    for _ in range(2 if r > 30 else 1):
        if R.random() < (.5 if r > 30 else .16): t = R.uniform(0, 6.283); q = (x + (r + 1) * math.cos(t), y + (r + 1) * math.sin(t)); -3 < wet(*q) < 3 and onpath(*q) > 26 and all(math.hypot(q[0] - a, q[1] - b) > r_ for (a, b), r_ in GAPS) and math.hypot(q[0] - P['rod_post'][0], q[1] - P['rod_post'][1]) > 34 and all(math.hypot(q[0] - a, q[1] - b) > 12 for _, a, b in SMALL) and SMALL.append([R.choice(['reeds_a', 'reeds_b']), round(q[0]), round(q[1])])
# what lies flat
for p, n in zip(PATHS, (1, 1, 1, .5, .3, .35, .35)):
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))]); d = 6.
    while d < s[-1]:
        x, y = np.interp(d, s, p[:, 0]) + R.gauss(0, 3.5), np.interp(d, s, p[:, 1]) + R.gauss(0, 2.4); d += R.uniform(10, 16)
        if wet(x, y) > 8 and R.random() < n: DECALS.append(['step_' + R.choice('abcdef'), round(x), round(y)])
        if R.random() < .12: DECALS.append(['pebbles', round(x + R.gauss(0, 7)), round(y + R.gauss(0, 5))])
for k, x, y in TREES:
    q = 'petals' if k == 'blossom' else R.choice(['leaves_a', 'leaves_b'])
    for _ in range(5 if k == 'blossom' else 3 if k == 'gold' else R.random() < .4): a, b = x + R.gauss(8, 26), y + R.gauss(4, 15); wet(a, b) > 14 and DECALS.append([q, round(a), round(b)])
for a, b, c, d in POOLS[:4]:
    for i in range(int(c * d / 1100)): t = R.uniform(0, 6.283); q = R.uniform(.5, .85); x, y = a + c * q * math.cos(t), b + d * q * math.sin(t); wet(x, y) < -14 and all(math.hypot(x - u, y - v) > 30 for k, u, v in DECALS if k[:4] == 'pads') and DECALS.append([R.choice(['pads_a', 'pads_b', 'pads_c']), round(x), round(y)])
for i in range(4): DECALS.append(['ford_' + 'ab'[i % 2], round(P['ford'][0] - 19 + i * 13), round(P['ford'][1] - 5 + i * 3.4)])
# lanterns in the boughs: where they are on the ground, and how high they hang (units)
HANG = [[*map(round, px(x, y)), z] for x, y, z in ((-13.2, 4.4, 2.7), (-9.8, 4.3, 3.0), (-9.0, 5.2, 2.3), (14.4, 3.6, 2.8), (16.7, 3.9, 3.1), (5.6, 13.0, 2.7), (-14.6, 9.6, 2.9))] + [[*map(round, at(x, y)), z] for x, y, z in ((-42.6, 5.2, 2.8), (-45.6, 4.8, 3.2), (43.6, 55.2, 2.9), (40.4, 55.0, 3.3))]
if __name__ == '__main__':
    r = lambda a: [[round(float(v), 1) for v in q] for q in a]; dry = [q for q in WATER if all(math.hypot(q[0] - a, q[1] - b) > g for (a, b), g in GAPS)]
    json.dump(dict(size=[W, H], at={k: [round(float(v)) for v in q] for k, q in P.items()}, paths=[r(p[::4]) + r(p[-1:]) for p in PATHS], water=r(WATER), ponds=r(dry), glades=r(GLADES), trees=TREES, small=SMALL, decals=DECALS, hang=HANG), open(os.path.join(HERE, 'layout.json'), 'w'), separators=(',', ':')); print(len(TREES), 'trees', len(SMALL), 'small', len(DECALS), 'flat', len(dry), 'ponds')
