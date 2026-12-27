"""The Vale's floor. python ground.py tiles <work dir> <samples>: grass (short, and deep), earth and brook bed, each a square of 256 px that joins up with itself;
python ground.py light <work dir> <samples>: how the sun and the lamps fall on the whole Vale, from the very trees that stand in it; python ground.py paint <work
dir> <out dir>: all that, painted, with the map that says what lies where. The shader that puts them together is assets/vale_ground.gdshader."""
import sys, json
DO, WORK = sys.argv[1:3]; ARG = sys.argv[3]
from things import *
LAY = json.load(open(os.path.join(HERE, 'layout.json'))); W, H_ = LAY['size']; TW, TH = 256 / PXU, 256 / PYU; TILES = ('grass', 'deep', 'earth', 'bed')
def save(name, cam_h, w, h, eve=0):
    s = bpy.context.scene; vl = bpy.context.view_layer; vl.use_pass_normal = vl.use_pass_diffuse_color = vl.use_pass_object_index = True; s.render.resolution_x, s.render.resolution_y = w, h
    get = exr(os.path.join(WORK, 'x_g_%s%s' % (name, eve))); np.savez(os.path.join(WORK, 'g_%s%s.npz' % (name, eve or '')), lit=get('Combined', 'RGBA'), col=get('Diffuse Color', 'RGB').astype('f2'), n=get('Normal', 'XYZ').astype('f2'), k=get('Object Index', 'X').astype('f2')); print(name, eve, flush=True)
if DO == 'tiles':
    SUN = Vector((-.70, .22, .78)).normalized()
    for j, name in enumerate(TILES):
        if sys.argv[4:] and name not in sys.argv[4:]: continue
        s = fresh(40 + j, int(ARG)); X = lambda n: np.stack([N.uniform(0, TW, n), N.uniform(0, TH, n), 0. * np.arange(n)], 1)
        def build():
            grass = name in ('grass', 'deep'); tag(prim('box', mat({'grass': '6f9046', 'deep': '4f7340', 'earth': 'c6a278', 'bed': '8d7a5c'}[name]), (TW / 2, TH / 2, -.02), s=(TW / 2, TH / 2, .02)), 'ground')
            if grass:
                n = 230000 if name == 'grass' else 190000; P = X(n); f = lambda x, y, a, b, c: np.sin(6.283 * (a * x / TW + b * y / TH) + c); den = .8 + .28 * f(P[:, 0], P[:, 1], 1, 2, .4) + .22 * f(P[:, 0], P[:, 1], -2, 3, 1.7) + .18 * f(P[:, 0], P[:, 1], 3, 1, 3.)
                tufts(P, (.17 if name == 'grass' else .25) * np.clip(den, .35, 1.6) * N.uniform(.6, 1.3, n), ('5f8240', '78994a', '8da653', 'a8b95e') if name == 'grass' else ('3f6a38', '4f7a3e', '628c46', '7a9c50'), .012 if name == 'grass' else .016)
                P = X(900 if name == 'grass' else 500); leaves(P + [0, 0, .12], np.tile([0, 0, 1.6], (len(P), 1)), ['5f9a4a', '74ab54'] if name == 'grass' else ['86a058', 'b99a52', '8a7a44'], .055, 'plant', .75)
                if name == 'grass': P = X(26); P[:, 2] = .2; leaves(np.repeat(P, 5, 0) + N.normal(size=(130, 3)) * [.03, .03, 0], np.tile([0, -.4, 1.], (130, 1)), ['f8f2e4', 'f6e6a8'], .04, 'flower', .7)
            else:
                for q in X(380 if name == 'earth' else 900): ball(rg.choice(['b9a58a', 'a39684', 'd6c4a4', '8f8474', 'cbb38e'] if name == 'earth' else ['8f8474', '7a7264', 'a39684', '6f7a66']), q[0], q[1], .0, rg.uniform(.015, .05) if name == 'earth' else rg.uniform(.05, .16), (1.3, 1, .5), 'stone', 8)
                if name == 'earth': P = X(1500); tufts(P, N.uniform(.03, .09, 1500), ('8a9a58', 'a4a862'), .010); P = X(60); leaves(P + [0, 0, .02], np.tile([0, 0, 2.], (60, 1)), ['b98a42', 'c9a552', '9a8a4a'], .05, 'plant', .6)
        one_ = made(build); bpy.context.view_layer.update()
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                for o in one_ if a or b else (): q = o.copy(); q.matrix_world = Matrix.Translation((a * TW, b * TH, 0)) @ o.matrix_world; bpy.context.collection.objects.link(q)
        c = cam((0, 0, 0), (math.pi / 2 - EL, 0, 0), ortho=TW); c.location = Vector((TW / 2, TH / 2, 0)) + Vector((0, -30 * math.cos(EL), 30 * math.sin(EL))); world('b8cbe8', 1.1); light((0, 0, 0), 'ffdca8', 6.8, .012, 'SUN', SUN.to_track_quat('Z', 'Y').to_euler()); save(name, 0, 768, 768)
if DO == 'light':
    s = fresh(9, int(ARG)); at = lambda x, y: (x / PXU, -y / PYU); C_ = bpy.context.collection; tag(prim('box', mat('ffffff', 'glass'), (0, 0, -.02), s=(90, 110, .02)), 'ground'); mat('ffffff', 'glass').node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 1
    def proto(k):     # the same tree, in fewer and larger leaves: all we want of it is its shade
        import things; full = crown
        def light_(x, y, z, R_, cols, size=.1, dens=1., flat=.62, seed=0, clumps=34): full(x, y, z, R_, cols, size * 1.9, dens * 1.25, flat, seed, clumps)
        things.crown = light_; f = T[k][3]; f.__globals__['crown'] = light_; o = [q for l in f().values() for q in l]; things.crown = full; f.__globals__['crown'] = full
        for q in [q for q in o if q.type == 'LIGHT' or q.type == 'CURVES']: bpy.data.objects.remove(q); o.remove(q)
        return o
    seen = {}; lamps = []; dice = random.Random(3)
    def lamp(x, y, z, e, r=.25, c='ffb060'): q = light((x, y, z), c, e, r); lamps.append(q)
    put = [t for t in LAY['trees']] + [t for t in LAY['small'] if t[0][:4] in ('bush', 'rock', 'stan', 'stum', 'fern')] + [[k, *LAY['at'][a]] for k, a in (('gate', 'gate'), ('p_signpost', 'signpost'), ('p_berry_bush', 'berry_bush'), ('p_bench', 'bench'), ('p_log', 'log'), ('p_basin', 'basin'), ('p_rubble_pile', 'fallen_stone'), ('p_broken_pillar', 'leaning_pillar'), ('p_chime_stone', 'chime_stone'), ('p_rod_post', 'rod_post'), ('p_lantern', 'hearth'))]
    for k, x, y in put:
        x, y = at(x, y)
        if k not in seen: seen[k] = proto(k); [setattr(o, 'location', o.location) for o in seen[k]]; bpy.context.view_layer.update(); seen[k] = [(o, o.matrix_world.copy()) for o in seen[k]]; [setattr(o, 'hide_render', True) for o, _ in seen[k]]
        M = Matrix.Translation((x, y, 0))
        for o, m in seen[k]: q = o.copy(); q.hide_render = False; q.matrix_world = M @ m; q.visible_camera = False; C_.objects.link(q)
    gx, gy = at(*LAY['at']['gate']); hx, hy = at(*LAY['at']['hearth']); ox, oy = at(*LAY['at']['oak']); cx, cy = at(*LAY['at']['crystal'])
    lamp(gx, gy - 1.3, 1.3, 150, .5, 'ffc890'); lamp(gx, gy + 1.2, 1.3, 40, .5, 'ffc890'); lamp(hx, hy, 1.0, 260, .3, 'ff9a48'); lamp(ox + .8, oy - 1.7, 1.5, 70); lamp(cx, cy - .3, .9, 90, .3)
    for x, y, z in LAY['hang']: x, y = at(x, y); lamp(x, y, z - .3, 80, .2)
    A, B_ = [Vector((ox, oy, 0)) + Vector(q) for q in LINE]
    for t in np.linspace(.1, .95, 7): q = A.lerp(B_, t); lamp(q.x, q.y, 2.9, 28, .2)
    for o in C_.objects:
        if o.type == 'LIGHT': o.visible_camera = False
    SUN = Vector((-.70, .22, .78)).normalized(); sun = light((0, 0, 0), 'ffffff', 3.2, .03, 'SUN', SUN.to_track_quat('Z', 'Y').to_euler()); c = cam((0, 0, 60), (0, 0, 0), ortho=max(W / PXU, H_ / PYU)); c.data.clip_end = 200; w, h = 1100, round(1100 * (H_ / PYU) / (W / PXU))
    es = [q.data.energy for q in lamps]
    for q in lamps: q.data.energy = 0
    world('ffffff', .25); save('light', 0, w, h); sun.data.energy = 0; world('ffffff', 0)
    for q, e in zip(lamps, es): q.data.energy = e
    save('light', 0, w, h, 1)
if DO == 'paint':
    from brush import *; import cv2
    OUT = ARG; os.makedirs(OUT, exist_ok=True); png = lambda n, c: cv2.imwrite(os.path.join(OUT, n), (np.clip(c, 0, 1)[..., ::-1] * 255 + .5).astype('u1') if c.shape[-1] == 3 else (np.clip(c[..., [2, 1, 0, 3]], 0, 1) * 255 + .5).astype('u1'), [cv2.IMWRITE_PNG_COMPRESSION, 9]); G = np.random.default_rng(4)
    for name in TILES:
        z = np.load(os.path.join(WORK, 'g_%s.npz' % name)); pad = 48; f = lambda a: np.pad(a.astype('f'), ((pad, pad), (pad, pad), (0, 0)), mode='wrap'); k = np.rint(f(z['k'])[..., 0]).astype(int); b = day(np.clip(f(z['lit'])[..., :3], 0, 40)); a = np.ones(k.shape, 'f')
        c, _ = work(b, k, enc(np.clip(f(z['col']), 0, 1)), f(z['n']), a, np.random.default_rng(7)); c = c[pad:-pad, pad:-pad]
        for e in (0, 1):       # strokes don't know the square joins up: ease the last few texels of each edge into what the other side begins with
            c = np.moveaxis(c, e, 0); t = np.linspace(.5, 0, 26)[:, None, None]; lo, hi = c[:26].copy(), c[-26:][::-1].copy(); c[:26] = lo * (1 - t) + hi * t; c[-26:] = (hi * (1 - t) + lo * t)[::-1]; c = np.moveaxis(c, 0, e)
        up = c.mean(-1); up = (up - up.mean()) / (up.std() * 5) + .5; png(name + '.png', np.dstack([c.astype('f'), np.clip(up, 0, 1).astype('f')]))
    d = np.load(os.path.join(WORK, 'g_light.npz'))['lit'][..., 0]; e = np.load(os.path.join(WORK, 'g_light1.npz'))['lit'][..., :3].mean(-1); size = (W // 2, H_ // 2); print('sun', np.percentile(d, (1, 20, 50, 80, 99)), 'lamp', np.percentile(e, (50, 90, 99, 99.9)))
    sun = cv2.resize(d.astype('f'), size, interpolation=cv2.INTER_AREA); lampy = cv2.resize(e.astype('f'), size, interpolation=cv2.INTER_AREA); top = np.percentile(sun, 97); sky = cv2.GaussianBlur(sun / top, (0, 0), 9)
    yy, xx = np.mgrid[0:size[1], 0:size[0]].astype('f'); wx, wy = xx * 2 + 1 - W / 2, yy * 2 + 1 - H_ / 2
    def near(P_, r=None):
        P_ = np.array(P_, 'f'); o = np.full(wx.shape, 1e9, 'f'); r = np.zeros(len(P_)) if r is None else np.array(r, 'f')
        for (a, b), q in zip(P_[:, :2], r): R_ = 60 + q; x0, x1, y0, y1 = [int(np.clip(v, 0, m)) for v, m in (((a - R_ + W / 2) / 2, size[0]), ((a + R_ + W / 2) / 2, size[0]), ((b - R_ + H_ / 2) / 2, size[1]), ((b + R_ + H_ / 2) / 2, size[1]))]; s_ = np.s_[y0:y1, x0:x1]; o[s_] = np.minimum(o[s_], np.hypot(wx[s_] - a, wy[s_] - b) - q)
        return o
    nz_ = lambda sc, sd: (lambda r: cv2.resize(r.normal(size=(int(size[1] / sc) + 3, int(size[0] / sc) + 3)).astype('f'), size, interpolation=cv2.INTER_CUBIC))(np.random.default_rng(sd))
    paths = np.concatenate([np.stack([np.interp(np.linspace(0, 1, 6 * len(p)), np.linspace(0, 1, len(p)), np.array(p)[:, i]) for i in (0, 1)], 1) for p in LAY['paths']]); g = LAY['at']['gate']; hh = LAY['at']['hearth']; w_ = nz_(22, 1) * 1.6 + nz_(8, 2) * .7
    pd = near(paths) - 10.5 + w_; pd = np.minimum(pd, np.hypot((wx - g[0]) / 1.5, wy - g[1] - 12) - 20 + w_); pd = np.minimum(pd, np.hypot(wx - hh[0], (wy - hh[1]) * 1.4) - 30 + w_ * 1.5); wd = near([q[:2] for q in LAY['water']], [q[2] for q in LAY['water']]); wd = cv2.GaussianBlur(np.clip(wd, -60, 60), (0, 0), 1.6)
    gl = np.full(wx.shape, 0., 'f')
    for a, b, c_, d_ in LAY['glades']: gl = np.maximum(gl, np.clip(1.7 - np.hypot((wx - a) / c_, (wy - b) / d_), 0, 1))
    deep = np.clip((.62 - gl) * 2.2 + (.72 - sky) * 1.1 + nz_(30, 5) * .16, 0, 1); q = lambda v, r: np.clip(v / (2 * r) + .5, 0, 1)
    png('map.png', np.dstack([q(-pd, 24), q(-wd, 48), deep]).astype('f')); png('light.png', np.dstack([np.clip(sun / top, 0, 1), np.sqrt(np.clip(lampy / 1.6, 0, 1)), np.clip(sky, 0, 1)]).astype('f'))
