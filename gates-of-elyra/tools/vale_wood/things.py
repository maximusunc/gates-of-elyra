"""Everything that stands or lies in the Vale, each built round (0, 0) on flat ground: name -> (how wide and tall a window to draw it in, in
units; how high its middle is; what builds it). A builder gives its layers: {suffix: the things to show} ('' for a plain picture)."""
import zlib
from kit import *
T = {}
def thing(name, w, h, up, **o):
    def d(f): T[name] = (w, h, up, f, o); return f
    return d
def made(f): a = set(bpy.data.objects); f(); return [o for o in bpy.data.objects if o not in a]
def skirt(r, n=260, h=.2, front=1.):
    """Grass growing up round something's foot, so it stands in the meadow and not on it."""
    a = N.uniform(-math.pi * front - .2, .2, n) if front < 1 else N.uniform(0, 6.283, n); q = r * N.uniform(.8, 1.5, n)
    tufts(np.stack([q * np.cos(a), q * np.sin(a) * .9 - .04, 0 * a], 1), h * N.uniform(.5, 1.4, n))

# ---- trees
def tree(name, r, h, cols, R_, flat=.6, dens=.8, size=.11, clumps=30, bk=60, up=0., bcol=('5f4334', '8f6d54', 'a3815f', '6b4c3a'), roots=7, tcol='trunk', lean=0):
    def f():
        t = made(lambda: (trunk(0, 0, r, h, tcol, lean, roots), bark(0, 0, r, h, bk, bcol) if bk else None, skirt(r * 1.7, int(900 * r), .22)))
        return {'_trunk': t, '_canopy': made(lambda: crown(lean, .1 * R_, h + .9 + up, R_, cols, size, dens, flat, zlib.crc32(name.encode()) % 997, clumps))}
    T[name] = (R_ * 2 + 2.2, h + R_ * 2.2 + 2.4, (h + R_ * .9) * .42, f, {})
tree('oak_a', .5, 4.3, G1, 2.8); tree('oak_b', .5, 4.5, G1, 2.5, .7); tree('oak_c', .46, 4.2, GM_, 2.55); tree('oak_d', .46, 4.4, GM_, 2.7, .55)
tree('beech_a', .42, 4.6, G2, 2.5, .68); tree('beech_b', .42, 4.3, G2, 2.3, .72); tree('gold', .4, 4.0, G3, 2.1, .7); tree('willow', .4, 2.9, G2, 2.4, .8)
tree('blossom', .2, 2.3, BL, 1.6, .7, 1.1, .085, 24, 20, roots=4)
for i, (l_, c) in enumerate(((.15, G3), (-.15, G2), (.1, G3))): tree('birch_' + 'abc'[i], .14, 4.6, c, 1.25, 1.05, .9, .09, 18, 26, -.6, ('4a423c', '6b625a'), 3, 'bark', l_)
tree('great_oak', .95, 6.4, G1, 4.7, .56, .85, .12, 60, 170, roots=9); tree('great_beech', .9, 6.8, GM_, 4.5, .62, .85, .12, 58, 150, roots=9)
def fir(sd, n, R0):
    def leaves_():
        PP = []; NN = []
        for i in range(n): z0 = .9 + i * .78; R_ = R0 * (1 - i / (n + .6)); m = int(1500 * R_); a = N.uniform(0, 6.28, m); q = np.sqrt(N.random(m)); PP.append(np.stack([np.cos(a) * q * R_, np.sin(a) * q * R_, z0 + (1 - q) * .95 + .05 * np.sin(a * 9)], 1)); NN.append(np.stack([np.cos(a) * .7, np.sin(a) * .7, np.ones(m) * .8], 1))
        P, nn = np.concatenate(PP), np.concatenate(NN); d = N.random(len(P)); leaves(P[d < .6], nn[d < .6], G4[:3], .10, 'leaf', .3); leaves(P[d >= .6], nn[d >= .6], G4[2:], .10, 'leaf', .3)
    return lambda: {'_trunk': made(lambda: (trunk(0, 0, .27, 1.8, roots=6), skirt(.5, 260))), '_canopy': made(leaves_)}
T['fir_a'] = (5, 9.4, 2.7, fir(1, 7, 1.75), {}); T['fir_b'] = (4.6, 8.4, 2.4, fir(2, 6, 1.6), {})

# ---- the wood's floor: what's small and stands up
one = lambda f: lambda: {'': made(f)}
for i, h in enumerate((.55, .7, .85)): T['fern_' + 'abc'[i]] = (2.6, 2.2, .3, one(lambda h=h: (fern(0, 0, h), skirt(.2, 60, .13))), {})
for i, (c, r) in enumerate(((G1, .75), (G2, .62), (GM_, .9))): T['bush_' + 'abc'[i]] = (3, 2.6, .4, one(lambda c=c, r=r, i=i: (crown(0, 0, r * .5, r, c, .08, 1.1, .7, 210 + i, 13), skirt(r * .8, 160))), {})
def clump(n, sp, h): x, y = N.normal(size=n) * sp, N.normal(size=n) * sp * .7; tufts(np.stack([x, y, 0 * x], 1), h * N.uniform(.4, 1.25, n) * np.exp(-(x * x + y * y) / (4 * sp * sp)), r=.014)
for i, (n, sp, h) in enumerate(((220, .28, .55), (300, .40, .42), (160, .20, .72))): T['tuft_' + 'abc'[i]] = (2.8, 2, .25, one(lambda n=n, sp=sp, h=h: clump(n, sp, h)), {})
FL = dict(daisies=('f8f2e4', 'f3d070'), pinks=('f0b8b4', 'f8ecc0'), violets=('b9a5dc', 'f3d070'), buttercups=('f3cf78', 'e0a040'), bluebells=('8f96dc', 'c8c4f0'), corals=('ec9a8a', 'f8ecc0'))
for k, (c, c2) in FL.items():
    for j, (n, sp) in enumerate(((13, .42), (22, .62))): T[k + '_' + 'ab'[j]] = (3.6, 2.4, .2, one(lambda n=n, sp=sp, c=c, c2=c2, k=k: (drift(0, 0, n, sp, c, .072 if k != 'bluebells' else .055, .26 if k != 'bluebells' else .36, c2), clump(90, sp * .8, .24))), {})
def foxglove():
    for i in range(5): x, y, h = rg.gauss(0, .3), rg.gauss(0, .2), rg.uniform(.9, 1.35); tag(limb(mat('6a9048'), (x, y, 0), (x + .05, y, h), .02, .012), 'plant'); P = np.array([(x + .05 * t + rg.gauss(0, .055), y - .05, h * t) for t in np.linspace(.35, 1, 16)]); leaves(P, np.tile([0, -1, .1], (16, 1)).astype(float), ['d98ab4', 'e6a8c8', 'c8709c'], .075, 'flower', .7)
    clump(120, .35, .3)
T['foxglove'] = (2.6, 3, .6, one(foxglove), {})
def shroom(x, y, s_, c='cf5a42'): cyl('f0e4cc', x, y, 0, .05 * s_, .2 * s_, kind='plant'); ball(c, x, y, .21 * s_, .15 * s_, (1, 1, .65), 'flower', 16)
T['toadstools_a'] = (2, 1.6, .2, one(lambda: ([shroom(*q) for q in ((0, 0, 1.6), (.3, -.12, 1.1), (-.26, -.1, .9), (.1, .2, .8))], skirt(.3, 110, .14))), {})
T['toadstools_b'] = (2, 1.6, .2, one(lambda: ([shroom(*q, 'c9a27a') for q in ((0, 0, 1.3), (.24, -.14, 1.0), (-.22, .08, 1.1))], skirt(.3, 110, .14))), {})
def stone(x, y, r_, h=1., k=0): tag(lump(prim('ball', mat(('stone', 'stone2')[k % 2]), (x, y, r_ * .3 * h), s=(r_, r_ * .82, r_ * h)), .18 * r_, 1.3 / r_, k), 'stone'); ball('moss', x - .05 * r_, y + .05, r_ * (.28 + .84 * h), r_ * .62, (1.1, 1, .35), 'plant', 14)
for i, (r_, h) in enumerate(((.3, .8), (.42, .75), (.7, .9))): T['rock_' + 'abc'[i]] = (3.2, 2.6, .3, one(lambda r_=r_, h=h, i=i: (stone(0, 0, r_, h, i + 3), skirt(r_ * .9, 170, .16))), {})
T['rocks'] = (4, 2.8, .4, one(lambda: (stone(-.45, .1, .5, .9, 11), stone(.4, .0, .36, .8, 12), stone(.05, -.32, .22, .8, 13), skirt(.9, 240, .16))), {})
for i, (h, l_) in enumerate(((1.9, .1), (2.3, -.12), (1.6, .05))): T['standing_' + 'abc'[i]] = (2.8, 3.6, .8, one(lambda h=h, i=i: (stone(0, 0, .42, h, i + 21), skirt(.5, 170, .2))), {})
def reeds(n, h): P = np.array([[rg.gauss(0, .22), rg.gauss(0, .10), -.05] for _ in range(n)]); fibres(P, N.normal(size=(n, 3)) * np.array([.5, .4, 0]), N.uniform(.6, 1.2, n) * h, .022, ['6a9048', '8fae58'], 'plant')
def cattail():
    reeds(12, 1.0)
    for i in range(3): x = rg.gauss(0, .2); tag(limb(mat('8fae58'), (x, 0, 0), (x + .04, 0, 1.0), .014, .012), 'plant'); tag(limb(mat('7a5236'), (x + .04, -.01, .92), (x + .05, -.01, 1.14), .045, .04), 'wood')
T['reeds_a'] = (2, 2.2, .5, one(lambda: reeds(16, 1.)), {}); T['reeds_b'] = (2, 2.4, .5, one(cattail), {})
T['stump'] = (2.6, 2, .3, one(lambda: (tag(prim('cyl', mat('trunk'), (0, 0, .22), s=(.42, .4, .24)), 'trunk'), tag(prim('cyl', mat('dcb888'), (0, 0, .47), s=(.37, .35, .02)), 'wood'), [tag(rope(mat('trunk'), [(math.cos(a) * .9 * t, math.sin(a) * .9 * t, .28 * (1 - t) ** 2) for t in np.linspace(.3, 1, 5)], [.2 - .16 * t for t in np.linspace(0, 1, 5)]), 'trunk') for a in (.3, 1.6, 2.9, 4.1, 5.3)], [ball('moss', .4 * math.cos(a), .4 * math.sin(a), .38, .12, (1.3, .8, .7), 'plant', 10) for a in (3.6, 4.2, 5.6)], skirt(.55, 200))), {})

# ---- the things that were always here
def signpost(): tag(limb(mat('6a4a34'), (0, 0, 0), (.10, 0, 1.75), .08, .065), 'wood'); [(tag(prim('box', mat('b98a58'), (.08 + q * .30, -.07, 1.5 - .30 * i), (0, .07 * q, .05 * q), (.48, .04, .12), bevel=.03), 'wood'), tag(prim('box', mat('8a6440'), (.08 + q * .30, -.115, 1.5 - .30 * i), (0, .07 * q, .05 * q), (.30, .006, .018)), 'wood')) for i, q in enumerate((1, -1))]; ball('moss', .06, 0, 1.76, .1, (1.2, 1, .6), 'plant', 10); skirt(.2, 90, .2)
T['p_signpost'] = (3, 3.2, .8, one(signpost), {})
def mound(open_=False): ball('7a5a40', 0, 0, 0, .8, (1.15, .8, .42), 'trunk', 20); [ball(rg.choice(['8d6b4c', '6a4c36', '9a7656']), rg.gauss(0, .5), rg.gauss(-.1, .34), rg.uniform(.08, .3), rg.uniform(.06, .15), kind='trunk', n=8) for i in range(34)]; skirt(1.0, 150, .16)
T['p_dig_mound'] = (3.4, 2, .2, one(mound), {})
def berries(): crown(0, 0, .6, 1.0, G1, .085, 1.15, .75, 520, 16); [ball('d2453e', math.cos(a) * q, -.55 - .4 * math.sin(abs(a)) * .5, z, .075, kind='flower', n=10) for a, q, z in ((rg.uniform(0, 3.14), rg.uniform(.1, .95), rg.uniform(.25, 1.15)) for _ in range(38))]; skirt(.8, 170)
T['p_berry_bush'] = (3.4, 3, .5, one(berries), {})
def chime(): stone(0, 0, .52, 1.75, 5); [tag(prim('torus' if False else 'ball', mat('dfeae4', emit=.7), (.02 + .0 * i, -.43 + .03 * i, .62 + .26 * i), s=(.13 - .03 * i, .02, .03), n=12), 'glow') for i in range(3)]; skirt(.6, 180)
T['p_chime_stone'] = (2.8, 3.2, .6, one(chime), {})
T['p_mushrooms'] = (5.4, 3.4, .1, one(lambda: [(shroom(1.7 * math.cos(i * .571), 1.7 * math.sin(i * .571), rg.uniform(1.3, 2.0)), tufts([(1.7 * math.cos(i * .571) + rg.gauss(0, .14), 1.7 * math.sin(i * .571) - .1 + rg.gauss(0, .05), 0) for _ in range(26)], [rg.uniform(.08, .18) for _ in range(26)])) for i in range(11)]), {})
T['p_pale_mushrooms'] = (2, 1.6, .2, one(lambda: ([shroom(*q, 'efe8d8') for q in ((0, 0, 1.3), (.24, -.12, 1.0), (-.22, .02, 1.1), (.05, -.22, .7))], skirt(.3, 90, .12))), {})
def crystal(): [tag(limb(mat('ffe6b8', emit=1.6), (q * .06, 0, 0), (q * .34, 0, h), .15, .02), 'glow') for q, h in ((0, 1.0), (-1, .6), (1, .7), (.4, .45))]; light((0, -.35, .7), 'ffc080', 22, .3); skirt(.3, 130, .2); [ball('stone', .34 * math.cos(a), .24 * math.sin(a), .04, .1, (1.2, 1, .7), 'stone', 10) for a in (3.4, 4.6, 5.9)]
T['p_crystal'] = (2.4, 2.4, .5, one(crystal), {})
def bench(): [box('wood', 0, q, .42, 1.7, .22, .09, kind='wood') for q in (-.15, .12)]; [box('wood', 0, .32, z, 1.7, .07, .16, kind='wood') for z in (.72, .94)]; [(box('6a4a34', q, 0, 0, .12, .5, .45, kind='wood'), box('6a4a34', q, .34, 0, .10, .10, 1.12, kind='wood')) for q in (-.65, .65)]; ball('moss', -.5, .3, 1.12, .12, (1.6, .7, .5), 'plant', 10); skirt(.8, 150, .2, .5)
T['p_bench'] = (3, 2.6, .5, one(bench), {})
def biglog():
    M = Matrix.Translation((0, 0, .46)) @ Matrix.Rotation(-.18, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'Y')
    for c_, q, s_, t in (('trunk', 0, .62, 2.0), ('c9a27a', 2.0, .54, .03), ('2a1c18', 2.02, .40, .03)): o = prim('cyl', mat(c_)); o.matrix_world = M @ Matrix.Translation((0, 0, q)) @ Matrix.Diagonal((s_, s_, t, 1)); tag(o, 'wood' if c_ != 'trunk' else 'trunk')
    for i in range(26): q = rg.uniform(-1.8, 1.8); ball('moss', q, -.18 * q * .95 + .06 + rg.gauss(0, .12), 1.0, rg.uniform(.12, .30), (1.5, 1, .42), 'plant', 10)
    [shroom(q, -.18 * q - .5, .8, 'e8d8b8') for q in (-1.2, -.9, .6)]; x = N.uniform(-2.1, 2.1, 420); tufts(np.stack([x, -.18 * x - .52 - N.random(420) * .2, 0 * x], 1), .2 * N.uniform(.4, 1.5, 420))
T['p_log'] = (6, 3.4, .5, one(biglog), {})
def wildflowers(): [drift(rg.gauss(0, .6), rg.gauss(0, .45), 9, .42, c, .078, .32) for c in ('f0b8b4', 'ec9a8a', 'f8f2e4', 'b9a5dc', 'f0b8b4', 'f3cf78')]; clump(260, .7, .3)
T['p_wildflowers'] = (5, 3.4, .2, one(wildflowers), {}); T['p_late_blooms'] = (4, 3, .2, one(lambda: ([drift(rg.gauss(0, .3), rg.gauss(0, .25), 9, .36, c, .078, .32) for c in ('f0b8d4', 'f8e0ec', 'd8a0d0')], clump(200, .5, .36))), {})
def basin(): cyl('stone', 0, 0, 0, .36, .72, kind='stone'); tag(lump(prim('cyl', mat('stone2'), (0, 0, .82), s=(.8, .8, .13), top=1.1), .03, 3, 2), 'stone'); cyl('7fb8b4', 0, 0, .935, .68, .03, kind='water'); [ball('moss', .74 * math.cos(a), .74 * math.sin(a), .90, .10, (1.5, 1, .5), 'plant', 10) for a in (2.2, 2.6, 3.9, 5.3)]; [ball('moss', .36 * math.cos(a), .36 * math.sin(a), .1, .12, (1.2, .8, .8), 'plant', 10) for a in (3.7, 4.4, 5.2)]; skirt(.5, 170, .22)
T['p_basin'] = (3, 2.8, .4, one(basin), {})
def fallen(): tag(lump(prim('ball', mat('stone'), (0, 0, .16), (0, 0, .2), (1.35, .85, .5)), .16, 1.2, 4), 'stone'); ball('moss', -.25, .14, .5, .75, (1.3, .9, .3), 'plant', 14); [ball('moss', rg.uniform(-1.1, 1.1), -.6, .1, .14, (1.4, .8, .7), 'plant', 10) for _ in range(6)]; skirt(1.15, 320, .22)
T['p_rubble_pile'] = (4.4, 2.6, .3, one(fallen), {})
def carving():
    box('stone2', 0, .1, .0, 1.3, .3, 1.15, rot=(-.32, 0, .04), b=.1)
    for x, h in ((-.18, .62), (.22, .32)): tag(prim('ball', mat('6f6a62'), (x, -.12 - .0, .30 + h * .55), (-.32, 0, 0), (.09, .02, h * .42), n=14), 'stone'); tag(prim('ball', mat('6f6a62'), (x, -.06 - .0, .34 + h), (-.32, 0, 0), (.08, .02, .08), n=12), 'stone')
    ball('moss', -.5, .2, 1.1, .2, (1.5, .8, .5), 'plant', 12); skirt(.8, 200, .2)
T['p_carving'] = (3, 2.6, .5, one(carving), {})
def pillar(): box('stone', 0, 0, 0, 1.4, 1.2, .26, b=.07); tag(lump(prim('cyl', mat('stone2'), (.17, 0, 1.3), (0, .13, 0), (.40, .40, 1.1)), .02, 4, 3), 'stone'); [tag(prim('cyl', mat('8f8b80'), (.05 + .13 * z, 0, z), (0, .13, 0), (.415, .415, .02)), 'stone') for z in (.95, 1.65)]; [ball('moss', .3 + rg.gauss(0, .16), rg.gauss(0, .16), 2.38, .14, (1.3, 1, .5), 'plant', 10) for _ in range(6)]; [ball('moss', rg.uniform(-.7, .7), -.55, .16, .13, (1.4, .8, .7), 'plant', 10) for _ in range(6)]; skirt(.9, 260, .2)
T['p_broken_pillar'] = (3.4, 4.4, 1.0, one(pillar), {})
def rodpost(rod=True): tag(limb(mat('6a4a34'), (0, 0, 0), (.02, 0, 1.1), .085, .07), 'wood'); tag(limb(mat('8a6440'), (.0, -.06, .95), (.0, -.2, 1.05), .02, .016), 'wood'); skirt(.22, 90, .2); rod and tag(limb(mat('c99a62'), (-.12, -.14, .06), (.62, -.16, 2.25), .032, .012), 'wood'); rod and tag(limb(mat('f0ead8'), (.62, -.16, 2.25), (.72, -.16, 1.1), .006, .006), 'cloth'); rod and ball('d2453e', .72, -.16, 1.06, .05, kind='figure', n=12)
T['p_rod_post'] = (2.6, 3.6, .9, one(rodpost), {})

# ---- the heart: the round door in the old oak, the Gateway, the hearth
def door():
    for k_, (c, r, dy) in enumerate((('6a4a34', .60, 0), ('b9783f', .50, -.07))): tag(prim('cyl', mat(c), (.1, -1.12 + dy, .66), (math.pi / 2 - .06, 0, 0), (r, r * 1.08, .07)), 'wood')
    for q in (-.25, -.02, .22): box('8a5630', .1 + q, -1.28, .22, .02, .02, .86, kind='wood', b=.002)
    ball('e8c060', .42, -1.30, .62, .05, kind='figure'); [box('stone', .1, -1.55 - .3 * i, -.02 - .06 * i, 1.0 + .2 * i, .36, .16, b=.05) for i in range(2)]
    ball('ffcf7a', .72, -.80, 1.55, .20, (1, .35, 1.1), 'glow', emit=9); tag(prim('cyl', mat('6a4a34'), (.72, -.76, 1.55), (math.pi / 2, 0, .55), (.28, .29, .05)), 'wood'); light((.72, -1.2, 1.5), 'ffb865', 12, .15); light((.1, -1.9, 1.0), 'ffb865', 5, .2)
def homeoak():
    t = made(lambda: (trunk(0, 0, .95, 4.6, roots=9), bark(0, 0, .95, 4.6, 120, ['5f4334', '8f6d54', 'a3815f', '6b4c3a']), door(), [shroom(*q) for q in ((1.5, -1.6, 1.), (1.75, -1.8, .7), (-1.4, -1.5, .8))], [(lambda x, y: tufts(np.stack([x[abs(x - .1) > .75], y[abs(x - .1) > .75], 0 * x[abs(x - .1) > .75]], 1), .22 * N.uniform(.4, 1.4, int((abs(x - .1) > .75).sum()))))(N.uniform(-2.2, 2.2, 700), -1.25 - N.random(700) * .5)]))
    return {'_trunk': t, '_canopy': made(lambda: crown(0, .6, 5.3, 3.7, G1, .115, 1.0, .55, 1, 56))}
T['home_oak'] = (10, 12.5, 3.6, homeoak, dict(tall=1))
def curtain(cx, cy, z0, w, h, n, thick=.16, top=lambda x: 0.):
    PP = []
    for i in range(n):
        x0 = N.uniform(-w, w); h_ = h + top(x0); L_ = h_ * N.uniform(.35, 1.); m = int(120 * L_); t = N.random(m); PP.append(np.stack([cx + x0 + .09 * np.sin(t * 8 + i) + N.normal(size=m) * .09, cy - N.random(m) * thick, z0 + h_ - t * L_], 1)); tag(rope(mat('4f4a32'), [(cx + x0 + .09 * math.sin(a * 8 + i), cy, z0 + h_ - a * L_) for a in np.linspace(0, 1, 9)], [.022] * 9), 'plant')
    P = np.concatenate(PP); leaves(P, np.tile([0, -1, .5], (len(P), 1)).astype(float), ['2f5a34', '3f7038', '4f8040', '6c9648', '8fae58'], .085, 'plant', .62)
def hold(o): 
    for q in o: q.is_holdout = True
    return o
def door_ivy(): h = hold(made(lambda: (trunk(0, 0, .95, 4.6, roots=9), door()))); a = made(lambda: (curtain(.15, -1.42, 0, .85, 2.05, 26, .2), [fern(.1 + q, -1.9 - abs(q) * .1, .7) for q in (-.8, -.2, .45, 1.)])); return {'': a + h}
T['door_ivy'] = (5, 5, 1.0, door_ivy, {})
def gate():
    s3 = ['stone', 'stone2', '98968a', 'b0aa98']
    for i, (w, d) in enumerate(((3.9, 1.7), (3.3, 1.3))):
        x = -w / 2
        while x < w / 2 - .05: q = min(rg.uniform(.6, 1.0), w / 2 - x); q = w / 2 - x if w / 2 - x - q < .3 else q; box(rg.choice(s3), x + q / 2, rg.uniform(-.03, .03), -.05 + i * .15, q - .03, d, .17, (rg.uniform(-.03, .03), rg.uniform(-.03, .03), 0), b=.06); x += q
    for q in (-1, 1):
        z = .28
        for i in range(4): h = rg.uniform(.36, .5); box(rg.choice(s3), q * (1.22 + rg.uniform(-.05, .05)), 0, z, .66, .66, h - .02, rot=(rg.uniform(-.04, .04), rg.uniform(-.04, .04), rg.uniform(-.09, .09)), b=.09); z += h
    zc = 1.96; r = 1.22
    for i in range(9): a = math.pi * (i + .5) / 9; tag(prim('box', mat(rg.choice(s3)), (r * math.cos(a), 0, zc + r * math.sin(a)), (0, -a + math.pi / 2 + rg.uniform(-.05, .05), 0), (math.pi * r / 9 * .56, .33, .33 + rg.uniform(-.03, .04)), bevel=.09), 'stone')
    light((0, -.9, 1.5), 'ffc890', 40, .6); light((0, .3, 1.4), 'ffc890', 14, .5); PP = []
    for i in range(80): a = rg.gauss(math.pi * .55, .75); a = min(3.3, max(-.2, a)); q = r + .33 + rg.uniform(-.1, .06); ball('moss', q * math.cos(a), rg.uniform(-.38, .3), zc + q * math.sin(a), rg.uniform(.09, .2), (1.2, 1.1, .6), 'plant', 10)
    for x0, L_ in ((-1.55, 2.5), (-1.2, 1.6), (1.5, 2.1), (1.05, 1.1), (-.5, .7), (.45, .55)): t = N.random(int(130 * L_)); top = zc + math.sqrt(max(0, (r + .3) ** 2 - x0 * x0)) if abs(x0) < 1.5 else zc + .3; PP.append(np.stack([x0 + .10 * np.sin(t * 9 + x0 * 5) + N.normal(size=len(t)) * .10, -.40 - N.random(len(t)) * .09, top - t * L_], 1))
    P = np.concatenate(PP); leaves(P, np.tile([0, -1, .5], (len(P), 1)).astype(float), G1[1:], .075, 'plant', .6)
    for q in (-1, 1): [ball('moss', q * rg.uniform(1.3, 1.95), -rg.uniform(.3, .85), .12, rg.uniform(.12, .25), (1.4, 1.1, .5), 'plant', 10) for i in range(9)]
    x = np.concatenate([N.uniform(-2.3, -1.2, 260), N.uniform(1.2, 2.3, 260), N.uniform(-2, 2, 60)]); tufts(np.stack([x, -.88 - N.random(len(x)) * .2, 0 * x], 1), .22 * N.uniform(.4, 1.4, len(x)))
T['gate'] = (6, 6, 1.6, one(gate), {})
def asleep():
    h = hold(made(gate)); arch = lambda x: math.sqrt(max(0, 1.25 - x * x)) - 1.1
    def grown():
        curtain(0, -.42, .25, .98, 2.75, 27, .14, arch)
        for x0, h_, n in ((-1.62, 2.0, 5), (1.66, 1.7, 5), (-1.2, 2.5, 3), (1.2, 2.4, 3)): curtain(x0, -.55, .1, .20, h_, n)
        for i in range(85): a = rg.uniform(-.05, 3.2); q = rg.uniform(1.15, 1.62); ball('moss', q * math.cos(a), -rg.uniform(.0, .42), 1.96 + q * math.sin(a), rg.uniform(.10, .24), (1.2, 1., .65), 'plant', 10)
        for i in range(16): x0 = rg.uniform(-2.5, 2.5); fern(x0, -rg.uniform(.9, 1.5) - .25 * abs(x0) * rg.random(), rg.uniform(.5, 1.0))
        for x0, b_, h_, w_ in ((-1.45, .9, 2.5, .10), (1.5, -.75, 2.9, .12), (-.75, -.35, 3.1, .07), (.55, .5, 2.6, .06)): tag(rope(mat('6a5240'), [(x0 + b_ * t ** 1.6 + .13 * math.sin(t * 7 + x0 * 3), -.60 - .10 * math.sin(t * 3), .05 + h_ * t) for t in np.linspace(0, 1, 16)], [w_ * (1.25 - t) for t in np.linspace(0, 1, 16)]), 'trunk')
    return {'': made(grown) + h}
T['gate_asleep'] = (7.4, 6, 1.4, asleep, dict(nolamp=1))
def hearth():
    for i in range(11): a = i * .571; ball(rg.choice(['stone', 'stone2']), .52 * math.cos(a), .48 * math.sin(a), .05, rg.uniform(.12, .17), (1.1, 1, .8), 'stone', 12)
    for i in range(4): a = i * .8; tag(limb(mat('5a4032'), (.3 * math.cos(a), .3 * math.sin(a), .03), (-.25 * math.cos(a), -.25 * math.sin(a), .18), .055, .05), 'wood')
    for a in (.5, 2.6, 4.7): tag(limb(mat('5a4032'), (.72 * math.cos(a), .62 * math.sin(a), 0), (0, 0, 1.35), .03, .025), 'wood')
    ball('4a5560', 0, 0, .86, .19, (1, 1, .85), 'wood'); cyl('4a5560', 0, 0, 1.0, .09, .06); tag(limb(mat('4a5560'), (.15, -.05, .86), (.34, -.1, .98), .045, .03), 'wood'); light((0, -.15, .55), 'ff9a48', 40, .25)
    for i in range(60): a = rg.uniform(0, 6.28); R_ = rg.uniform(.6, 1.3); ball(rg.choice(['b9a58a', '8f8474', 'c9b592']), R_ * math.cos(a), R_ * math.sin(a) * .9, .01, rg.uniform(.02, .05), (1.2, 1, .5), 'stone', 8)
T['p_lantern'] = (3.6, 3, .5, one(hearth), {})
def flame(k):
    p = k / 8 * 6.283
    for i, (dx, dy, h, r, c, e) in enumerate(((0, 0, .66, .18, 'ff8a3a', 3), (-.13, .02, .46, .13, 'ff9a42', 3), (.14, .03, .50, .13, 'ff8436', 3), (.02, -.08, .44, .12, 'ffc85e', 5), (-.07, -.10, .30, .09, 'ffe08a', 6), (.09, -.10, .28, .08, 'ffe08a', 6))): h *= 1 + .2 * math.sin(p + i * 1.9); tag(turn2(mat(c, emit=e), dx, dy, .10, [(.01, 0), (r * .75, h * .10), (r, h * .28), (r * .72, h * .52), (r * .3, h * .78), (.005, h)], .06 * math.sin(p + i * 2.4)), 'glow')
for k in range(8): T['flame_%d' % k] = (1.2, 1.4, .35, one(lambda k=k: flame(k)), dict(strip='flame'))
SEATS = [(.3, 'c9705a'), (1.35, None), (2.4, '7f98a8'), (3.5, 'e0b05c'), (4.6, 'c9705a'), (5.5, None)]      # round the hearth: which way from it, and its cushion
for i, (a, c) in enumerate(SEATS): T['seat_%d' % i] = (2.4, 2, .2, one(lambda a=a, c=c: (seat(0, 0, a + 1.57, c), skirt(.55, 150, .16))), {})
def lantern(): tag(rope(mat('4a3a2c'), [(0, 0, .75), (0, 0, .13)], [.012, .012]), 'wood'); ball('ffd488', 0, 0, 0, .15, (1, 1, 1.2), 'glow', emit=7); cyl('6a4a34', 0, 0, .15, .09, .05)
T['lantern'] = (1, 1.6, .25, one(lantern), {})
LINE = ((2.1, 0., 3.5), (8.9, 3.4, 3.35))      # the string of lights, from the old oak to the birches
def string(): A, B = [Vector(q) for q in LINE]; C_ = [A.lerp(B, t) - Vector((0, 0, 2.2 * t * (1 - t))) for t in np.linspace(0, 1, 40)]; tag(rope(mat('4a3a2c'), C_, [.013] * 40), 'wood'); [ball('ffd488', *(C_[i] - Vector((0, 0, .12))), .10, kind='glow', emit=7) for i in range(4, 38, 5)]
T['string'] = (19, 6, 3.4, one(string), {})

# ---- over the brook
def planks(n, w, rise, rails): 
    for i in range(n): t = (i + .5) / n; box(rg.choice(['wood', '9a7450', '84603f']), (i - (n - 1) / 2) * .29, .02 * math.sin(i * 2), .04 + rise * math.sin(math.pi * t), .27, w + rg.uniform(-.06, .06), .08, (0, -.35 * math.cos(math.pi * t) * .6, rg.uniform(-.03, .03)), b=.02, kind='wood')
def rail(q, L_): tag(rope(mat('wood'), [(-L_ + 2 * L_ * t, q, .62 + .20 * math.sin(math.pi * t)) for t in np.linspace(0, 1, 9)], [.04] * 9), 'wood'); [cyl('wood', a, q, -.05, .055, .78 + (.18 if a == 0 else 0)) for a in (-L_ + .05, 0, L_ - .05)]
T['bridge'] = (4.6, 3.2, .3, lambda: (lambda d, f: {'_deck': d, '_rail': f})(made(lambda: (planks(11, 1.7, .2, 1), rail(.82, 1.5))), made(lambda: rail(-.82, 1.5))), {})
T['footbridge'] = (4, 2.4, .1, one(lambda: planks(10, 1.4, .12, 0)), {})
for i in range(6): T['step_%s' % 'abcdef'[i]] = (1.4, 1, 0, one(lambda i=i: tag(lump(prim('ball', mat(('stone2', 'c4b8a0', 'b4a890')[i % 3]), (0, 0, 0), s=(rg.uniform(.24, .34), rg.uniform(.2, .28), .05)), .04, 3, i), 'stone')), {})
T['ford_a'] = (2, 1.4, 0, one(lambda: tag(lump(prim('ball', mat('stone2'), (0, 0, 0), s=(.46, .38, .16)), .05, 2, 1), 'stone')), {}); T['ford_b'] = (2, 1.4, 0, one(lambda: tag(lump(prim('ball', mat('stone'), (0, 0, 0), s=(.40, .36, .15)), .05, 2, 2), 'stone')), {})
def lying(n, sp, cols, size): x, y = N.normal(size=n) * sp, N.normal(size=n) * sp * .8; leaves(np.stack([x, y, 0 * x + .02], 1), np.tile([0, 0, 1.6], (n, 1)), cols, size, 'flower', .6)
T['leaves_a'] = (4, 3, 0, one(lambda: lying(46, .75, ['b98a42', 'c9a552', '8f7a3a'], .07)), {}); T['leaves_b'] = (4, 3, 0, one(lambda: lying(34, .7, ['d8bf62', 'c9a552', 'e0cc80'], .06)), {}); T['petals'] = (4, 3, 0, one(lambda: lying(70, .8, ['f6d8d2', 'fff0ea', 'eebdb9'], .05)), {})
T['pebbles'] = (3, 2, 0, one(lambda: [ball(rg.choice(['b9a58a', 'a39684', 'd6c4a4', '8f8474']), rg.gauss(0, .5), rg.gauss(0, .35), .01, rg.uniform(.02, .06), (1.2, 1, .6), 'stone', 8) for _ in range(26)]), {})
def pads(n, fl): 
    for i in range(n): x, y = rg.gauss(0, .5), rg.gauss(0, .4); r = rg.uniform(.22, .38); cyl(rg.choice(['5a7f44', '4c7040', '6a8c4a']), x, y, .012 * i, r, .02, kind='plant'); (i < fl) and (ball('f6dce0', x, y, .09, .15, (1, 1, .7), 'flower', 8), leaves(np.array([(x + .1 * math.cos(a), y + .1 * math.sin(a), .1) for a in np.arange(0, 6.28, .5)]), np.tile([0, -.4, .9], (13, 1)), ['fbeef0', 'f0c8d0'], .11, 'flower', .6))
T['pads_a'] = (5.2, 3.6, 0, one(lambda: pads(6, 1)), {}); T['pads_b'] = (5.2, 3.6, 0, one(lambda: pads(4, 0)), {}); T['pads_c'] = (5.2, 3.6, 0, one(lambda: pads(7, 2)), {})
