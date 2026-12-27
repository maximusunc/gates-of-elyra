"""python bake.py <work dir> <samples> <names...>: each thing (things.py), in the day's light and in the evening's, as passes for paint.py."""
import sys, zlib
WORK, SAM = sys.argv[1], int(sys.argv[2]); NAMES = sys.argv[3:]
from things import *
os.makedirs(WORK, exist_ok=True)
SUN = Vector((-.70, .22, .78)).normalized()
def passes(path):
    get = exr(path); g = lambda a, b, t='f2': get(a, b).astype(t); return dict(lit=g('Combined', 'RGBA', 'f'), col=g('Diffuse Color', 'RGB'), n=g('Normal', 'XYZ'), k=g('Object Index', 'X'), em=g('Emission', 'RGB'))
for name in NAMES:
    w, h, up, f, o = T[name]; s = fresh(zlib.crc32(name.encode()) % 100003, SAM); layers = f(); everything = [q for l in layers.values() for q in l]
    bpy.context.view_layer.update(); vl = bpy.context.view_layer; vl.use_pass_normal = vl.use_pass_diffuse_color = vl.use_pass_object_index = vl.use_pass_emit = True
    c = cam((0, 0, 0), (math.pi / 2 - EL, 0, 0), ortho=max(w, h)); c.location = Vector((0, -40 * math.cos(EL), 40 * math.sin(EL))) + Vector((0, math.sin(EL), math.cos(EL))) * up; c.data.clip_end = 200
    s.render.resolution_x, s.render.resolution_y = round(w * PXU * TX), round(h * PXU * TX)
    earth = prim('box', mat('6b8a48'), (0, 0, -.06), s=(60, 60, .02)); earth.is_holdout = True                                         # (hides what's under it) what the meadow throws back up
    lamps = [(q, q.data.energy) for q in bpy.data.objects if q.type == 'LIGHT']; bare = name[:4] in ('step', 'ford', 'pads', 'brid', 'foot', 'pebb', 'leav', 'peta', 'lant', 'flam', 'stri'); earth.visible_camera = not bare; sun = light((0, 0, 0), 'ffdca8', 6.8, .012, 'SUN', SUN.to_track_quat('Z', 'Y').to_euler()); out = {}
    for eve in (0, 1):
        world('5a6cb8' if eve else 'b8cbe8', .42 if eve else 1.1); sun.data.color = lin('8fa4e8' if eve else 'ffdca8')[:3]; sun.data.energy = .75 if eve else 6.8
        for q, e in lamps: q.data.energy = 0 if o.get('nolamp') else e * (2.6 if eve else 1)
        for suf, objs in layers.items():
            for q in everything: q.visible_camera = (q in objs or q.is_holdout) and q.type != 'LIGHT'
            sun.visible_camera = False
            for a, b in passes(os.path.join(WORK, 'x_%s' % name)).items():
                if eve and a not in ('lit',): continue
                out['%s|%s|%d' % (suf, a, eve)] = b
    os.remove(os.path.join(WORK, 'x_%s.exr' % name)) if os.path.exists(os.path.join(WORK, 'x_%s.exr' % name)) else None
    np.savez(os.path.join(WORK, name + '.npz'), up=up, **out); print(name, flush=True)
