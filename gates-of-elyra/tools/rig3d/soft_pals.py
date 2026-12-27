"""The animals' smooth look: what bake_pals.py does with a kind that has a "finish". It is the players' Soft style
(styles.py), so an animal and the person beside it are drawn by one hand: each colour region flat, one soft shade down
the side away from the light, a thin dark line round the outside and where a nearer part passes a farther one, and every
edge smooth.

It works from facts, not from a code to vote on: which region each texel is, how far away it is, and which way it faces
(tests/bake_rig3d_codes.gd), at 4 x 4 texels to a sheet pixel. The kind's file (data/rig3d/<kind>.json) says the rest,
and "finish" what is only this look's ("soft" for all of these as they are, or {what differs}):

  shade_from   how far round to the right the surface has turned where the shade begins (0 faces us, 1 the very edge)
  darker       by how much, toward the shade's colour
  step         how much nearer than what's behind it a part must be to get a line (units; a region's "line_step" wins)
  eye, nose    how many texels bigger all round each is drawn than it is on the model (a quarter of a sheet pixel each):
               at this size a true one is only a speck

Markings on one skin (a stripe, a pale chin) meet without a line, as they do on a real animal.
"""

import numpy as np
from PIL import Image

from styles import DARK_TO, LINE, SIDES, decode, mix, moved, rgb

K = 4
DEFAULTS = {"shade_from": 0.5, "darker": 0.2, "step": 0.05, "eye": 1.8, "nose": 1.0}


def _bigger(m, by):
    """m, grown by so many texels all round."""
    out, r = m.copy(), int(np.ceil(by))
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if 0 < dx * dx + dy * dy <= by * by + 0.3:
                out |= moved(m, dx, dy, False)
    return out


def cell(what, turn, tones, colours, how, fine=1.0):
    """One picture: RGBA, a quarter of the facts' size each way. tones: region -> its settings, in the order they are
    numbered from 1; colours: role -> (r, g, b). fine: how many times finer than the game's own sheet it is."""
    solid, part, depth, n = decode(what, turn)
    h, w = solid.shape
    names = [None] + list(tones)
    for name in ("nose", "eyes"):
        i = names.index(name) if name in names else 0
        here = part == i
        if i and here.any():
            part = np.where(_bigger(here, how["eye" if name == "eyes" else name] * fine) & solid & (part > 0), i, part)
    fill = np.zeros((len(names), 3))
    step = np.full(len(names), float(how["step"]))
    own = np.zeros(len(names), bool)
    plain = np.zeros(len(names), bool)                       # drawn on the face: neither shaded nor outlined
    for i, name in enumerate(names[1:], 1):
        t = tones[name]
        fill[i] = colours[t["role"]]
        step[i] = min(float(t.get("line_step", how["step"])), how["step"])
        own[i] = bool(t.get("self_lines"))
        plain[i] = name in ("eyes", "nose")
    dark = mix(fill, rgb(DARK_TO), how["darker"])
    tilt = np.radians(35)
    away = n[..., 0] * np.cos(tilt) - n[..., 1] * np.sin(tilt)
    shade = solid & (away > how["shade_from"]) & ~plain[part]
    colour = np.where(shade[..., None], dark[part], fill[part])

    near, far = np.zeros(solid.shape, bool), np.zeros(solid.shape, bool)
    for dx, dy in SIDES:
        s, p, d = moved(solid, dx, dy, False), moved(part, dx, dy, 0), moved(depth, dx, dy, 9.0)
        # a step within one region counts only where it asks for it, or is a big one: a flank curving away isn't a line
        need = np.where((p == part) & ~own[part], np.maximum(step[part], 0.09), np.where(depth < d, step[part], step[p]))
        line = (solid | s) & ((solid != s) | ((np.abs(depth - d) > need) & ~plain[part] & ~plain[p]))
        near |= solid & line & (depth <= d)
        far |= line & (depth > d)
    line = _bigger(near | far, fine - 1) if fine > 1 else near | far

    colour = np.where(line[..., None], rgb(LINE), colour)
    alpha = (solid | line).astype(np.float32)
    a = alpha.reshape(h // K, K, w // K, K).mean(axis=(1, 3))
    c = (colour * alpha[..., None]).reshape(h // K, K, w // K, K, 3).mean(axis=(1, 3)) / np.maximum(a, 1e-6)[..., None]
    return Image.fromarray(np.dstack([np.clip(c, 0, 255), a * 255]).round().astype(np.uint8), "RGBA")


def sheet(what_png, turn_png, meta, variant, kind):
    """The whole sheet for one coat."""
    what, turn = (Image.open(p).convert("RGBA") for p in (what_png, turn_png))
    how = dict(DEFAULTS, **(kind["finish"] if isinstance(kind["finish"], dict) else {}))
    colours = {role: rgb(v) for role, v in variant.items() if isinstance(v, str) and v.startswith("#")}
    (cw, ch), out = meta["cell"], None
    out = Image.new("RGBA", (cw * len(meta["columns"]), ch * len(meta["rows"])))
    for r, facing in enumerate(meta["rows"]):
        for c in range(len(meta["columns"])):
            box = (c * cw * K, r * ch * K, (c + 1) * cw * K, (r + 1) * ch * K)
            out.paste(cell(what.crop(box), turn.crop(box), kind["tones"], colours, how, meta["density"] / 2), (c * cw, r * ch))
    return out


def fewer_colours(img, count=96):
    """The same picture with only so many colours in it, as a palette picture: flat colours and the blends along their
    edges need no more, and it's a third of the download. The commonest colours keep theirs."""
    a = np.array(img.convert("RGBA"))
    a[a[..., 3] == 0] = 0
    first = np.array(Image.fromarray(a).quantize(count, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).convert("RGBA"))
    colours, at, times = np.unique(a.reshape(-1, 4), axis=0, return_inverse=True, return_counts=True)
    middles = np.unique(first.reshape(-1, 4), axis=0).astype(np.float32)
    middles[0] = 0                                       # see-through stays quite see-through
    c = colours.astype(np.float32)
    seen = np.float32([1, 1, 1, 1])
    for _ in range(8):
        near = np.argmin((((c[:, None] - middles[None]) * seen) ** 2).sum(axis=2), axis=1)
        for i in range(1, len(middles)):
            mine = near == i
            if mine.any():
                middles[i] = np.average(c[mine], axis=0, weights=np.sqrt(times[mine]))
    near = np.argmin((((c[:, None] - middles[None]) * seen) ** 2).sum(axis=2), axis=1)
    near[colours[:, 3] == 0] = 0
    table = np.rint(middles).astype(np.uint8)
    out = Image.fromarray(near[at].reshape(a.shape[:2]).astype(np.uint8), "P")
    out.putpalette(table.tobytes(), "RGBA")
    return out
