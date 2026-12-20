"""
Phase 1 spike: lay the 3D renders (tests/spike_rig3d.gd's raw sheets) beside today's art, as a 1920x1080
screen shows the game (the 640x360 canvas at 3x). Pillow and numpy, tools only.

  python3 compose.py <raw_dir> <today_dir> <out_dir> [vale.png]

<today_dir> holds today's player sheets (tests/shot_rig_sheets.gd's rig_sheet_soft.png / rig_sheet_pixel.png).
Today's fox is read from the game's assets. With a Vale screenshot taken at 1920x1080, it also pastes both
pairs into the world.

Smooth renders were made at 4x their density: they're averaged down with premultiplied alpha (so edges get
no dark fringe) and shown with bilinear filtering, as the game draws them. Pixel renders get today's
outline (rig_pixel_outline.gdshader, ported) and are shown with nearest filtering.
"""

import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

S = 3                    # screen pixels a game pixel (1920x1080)
SS = 4                   # the renders' oversampling (smooth styles)
GRASS = (150, 178, 118, 255)
INK = (40, 44, 36)
GAME = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"


def font(size):
    try:
        return ImageFont.truetype(FONT, size)
    except OSError:
        return ImageFont.load_default(size)


def pixel_finish(im):
    """Today's Pixel finish: a texel at least 0.63 opaque becomes opaque, fainter ones go, and an empty texel
    beside the figure becomes an outline: its darkest neighbour at a third."""
    a = np.asarray(im.convert("RGBA")).astype(np.float32) / 255.0
    solid = a[..., 3] > 0.63
    out = np.zeros_like(a)
    out[solid, :3] = a[solid, :3]
    out[solid, 3] = 1.0
    h, w = solid.shape
    best = np.full((h, w), 9.0)
    best_rgb = np.zeros((h, w, 3))
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        ns = np.zeros_like(solid)
        nrgb = np.zeros((h, w, 3))
        ys, yd = (slice(0, h - dy), slice(dy, h)) if dy >= 0 else (slice(-dy, h), slice(0, h + dy))
        xs, xd = (slice(0, w - dx), slice(dx, w)) if dx >= 0 else (slice(-dx, w), slice(0, w + dx))
        ns[ys, xs] = solid[yd, xd]
        nrgb[ys, xs] = out[yd, xd, :3]
        lum = nrgb.sum(axis=2)
        better = ns & (lum < best)
        best[better] = lum[better]
        best_rgb[better] = nrgb[better]
    edge = (~solid) & (best < 9.0)
    out[edge, :3] = best_rgb[edge] * 0.32
    out[edge, 3] = 1.0
    return Image.fromarray((out * 255).round().astype(np.uint8), "RGBA")


def shrink(im, k):
    """Averages k x k texels into one, premultiplied (so a figure's edge isn't darkened by the empty texels)."""
    return im.convert("RGBa").reduce(k).convert("RGBA") if k > 1 else im


def show(cell_img, cell_px, smooth):
    """A cell as the screen shows it: cell_px game pixels across, at S screen pixels each."""
    size = (cell_px * S, cell_px * S)
    if cell_img.size == size:
        return cell_img
    if smooth:
        return cell_img.convert("RGBa").resize(size, Image.BILINEAR).convert("RGBA")
    return cell_img.resize(size, Image.NEAREST)


class Sheet:
    """A sheet at its final density: cells `cell * density` texels square."""

    def __init__(self, img, cell, density, smooth):
        self.img, self.cell, self.d, self.smooth = img, cell, density, smooth

    def cell_at(self, row, col):
        k = self.cell * self.d
        return show(self.img.crop((col * k, row * k, col * k + k, row * k + k)), self.cell, self.smooth)


def load_raw(raw_dir, name, cell):
    """One of the spike's raw sheets, finished as the game would finish it."""
    parts = name.split("_")
    style, density = parts[1], int(parts[2][1:])
    im = Image.open(os.path.join(raw_dir, name + ".png")).convert("RGBA")
    if style == "pixel":
        return Sheet(pixel_finish(im), cell, density, False)
    return Sheet(shrink(im, SS), cell, density, True)


def grid(title, rows, cols, out, note=""):
    """rows: [(label, sheet, [(row, col) per column])]; cols: column headings."""
    cell = rows[0][1].cell * S
    lab_w = 330
    head = 40 + (26 if note else 0)
    pad = 8
    W = lab_w + len(cols) * (cell + pad)
    H = head + 30 + len(rows) * (cell + pad)
    img = Image.new("RGBA", (W, H), GRASS)
    d = ImageDraw.Draw(img)
    d.text((12, 8), title, fill=INK, font=font(22))
    if note:
        d.text((12, 38), note, fill=INK, font=font(15))
    for i, c in enumerate(cols):
        d.text((lab_w + i * (cell + pad) + 4, head + 6), c, fill=INK, font=font(14))
    for r, (label, sheet, cells) in enumerate(rows):
        y = head + 30 + r * (cell + pad)
        for j, line in enumerate(label.split("\n")):
            d.text((12, y + cell // 2 - 18 + j * 20), line, fill=INK, font=font(16))
        for i, (rr, cc) in enumerate(cells):
            img.alpha_composite(sheet.cell_at(rr, cc), (lab_w + i * (cell + pad), y))
    img.save(out)
    print("wrote", out)


PERSON_COLS = ["front", "front, walking", "side", "side, walking", "side, walking", "back", "sitting"]
PERSON_3D = [(0, 0), (0, 3), (1, 0), (1, 3), (1, 7), (2, 0), (1, 9)]     # stand, walk 0-7, sit
PERSON_TODAY = [(0, 8), (0, 2), (1, 8), (1, 2), (1, 6), (2, 8), (1, 9)]  # walk 0-7, stand, sit
FOX_COLS = ["down", "down-right", "right", "right, trotting", "right, trotting", "up-right", "up"]
FOX_3D = [(0, 0), (1, 0), (2, 0), (2, 3), (2, 7), (3, 0), (4, 0)]        # stand, trot 0-7, idle 0-15
FOX_TODAY = [(0, 8), (1, 8), (2, 8), (2, 2), (2, 6), (3, 8), (4, 8)]     # motion 0-7, idle 0-15


def main(raw, today, out, vale=None):
    os.makedirs(out, exist_ok=True)
    t_soft = Sheet(Image.open(os.path.join(today, "rig_sheet_soft.png")).convert("RGBA"), 40, 2, True)
    t_pixel = Sheet(Image.open(os.path.join(today, "rig_sheet_pixel.png")).convert("RGBA"), 40, 1, False)
    t_fox = Sheet(Image.open(os.path.join(GAME, "assets/pals/fox_0.png")).convert("RGBA"), 32, 1, False)
    P = lambda n: load_raw(raw, n, 40)
    F = lambda n: load_raw(raw, n, 32)

    grid("The person: today's 2D rig beside the 3D blockout (camera 20 deg down)", [
        ("Today: Soft\n(2D rig, 2x)", t_soft, PERSON_TODAY),
        ("3D Soft 1x\nmodelled face", P("person_soft_d1_e20_modelled"), PERSON_3D),
        ("3D Soft 2x\nmodelled face", P("person_soft_d2_e20_modelled"), PERSON_3D),
        ("3D Soft 3x\nmodelled face", P("person_soft_d3_e20_modelled"), PERSON_3D),
        ("3D Soft 1x\npainted face", P("person_soft_d1_e20_painted"), PERSON_3D),
        ("3D Soft 2x\npainted face", P("person_soft_d2_e20_painted"), PERSON_3D),
        ("3D Soft 3x\npainted face", P("person_soft_d3_e20_painted"), PERSON_3D),
        ("Today: Pixel\n(2D rig, 1x)", t_pixel, PERSON_TODAY),
        ("3D Pixel 1x\npainted face", P("person_pixel_d1_e20_painted"), PERSON_3D),
        ("3D Pixel 2x\npainted face", P("person_pixel_d2_e20_painted"), PERSON_3D),
    ], PERSON_COLS, os.path.join(out, "person_compare.png"),
        "As a 1920x1080 screen shows them (3 screen pixels a game pixel). The 3D one is a rough blockout, not a design.")

    grid("The person: how far the camera looks down (3D Soft 2x, painted face)", [
        ("0 deg (straight on,\nlike today)", P("person_soft_d2_e0_painted"), PERSON_3D),
        ("20 deg", P("person_soft_d2_e20_painted"), PERSON_3D),
        ("35 deg", P("person_soft_d2_e35_painted"), PERSON_3D),
    ], PERSON_COLS, os.path.join(out, "person_angles.png"))

    grid("The fox: today's pixel art beside the 3D blockout (camera 20 deg down)", [
        ("Today\n(pixel art, 1x)", t_fox, FOX_TODAY),
        ("3D Soft 1x", F("fox_soft_d1_e20"), FOX_3D),
        ("3D Soft 2x", F("fox_soft_d2_e20"), FOX_3D),
        ("3D Soft 3x", F("fox_soft_d3_e20"), FOX_3D),
        ("3D Pixel 1x", F("fox_pixel_d1_e20"), FOX_3D),
        ("3D Pixel 2x", F("fox_pixel_d2_e20"), FOX_3D),
    ], FOX_COLS, os.path.join(out, "fox_compare.png"),
        "As a 1920x1080 screen shows them. The 3D fox is a rough blockout with a placeholder trot.")

    grid("The fox: how far the camera looks down (3D Soft 2x)", [
        ("0 deg", F("fox_soft_d2_e0"), FOX_3D),
        ("20 deg", F("fox_soft_d2_e20"), FOX_3D),
        ("35 deg", F("fox_soft_d2_e35"), FOX_3D),
    ], FOX_COLS, os.path.join(out, "fox_angles.png"))

    # Moving: the walk and the trot, today's beside the 3D ones, as animated GIFs at screen size.
    anim(os.path.join(out, "walk.gif"), [
        (t_soft, [(1, c) for c in range(8)]), (P("person_soft_d2_e20_painted"), [(1, 1 + c) for c in range(8)]),
        (t_soft, [(0, c) for c in range(8)]), (P("person_soft_d2_e20_painted"), [(0, 1 + c) for c in range(8)]),
    ], 100)
    anim(os.path.join(out, "fox.gif"), [
        (t_fox, [(2, c) for c in range(8)]), (F("fox_soft_d2_e20"), [(2, 1 + c) for c in range(8)]),
        (t_fox, [(2, 8 + c) for c in range(16)]), (F("fox_soft_d2_e20"), [(2, 9 + c) for c in range(16)]),
    ], 100)

    if vale:
        in_world(vale, os.path.join(out, "in_the_vale.png"), t_soft, t_fox, P("person_soft_d2_e20_painted"),
                 F("fox_soft_d2_e20"))


def anim(path, strips, ms):
    """Each strip a (sheet, cells) pair, played side by side; a strip with fewer frames loops."""
    n = max(len(c) for _, c in strips)
    w = sum(s.cell * S for s, _ in strips) + 12 * (len(strips) + 1)
    h = max(s.cell * S for s, _ in strips) + 24
    frames = []
    for i in range(n):
        f = Image.new("RGBA", (w, h), GRASS)
        x = 12
        for s, cells in strips:
            f.alpha_composite(s.cell_at(*cells[i % len(cells)]), (x, 12))
            x += s.cell * S + 12
        frames.append(f.convert("RGB"))
    frames[0].save(path, save_all=True, append_images=frames[1:], duration=ms, loop=0)
    print("wrote", path)


def in_world(vale, out, t_person, t_fox, n_person, n_fox, labels=("Today", "3D blockout, Soft 2x")):
    """Both pairs set down in a real screenshot of the Vale (taken at 1920x1080, so at the same 3x)."""
    img = Image.open(vale).convert("RGBA")
    W, H = img.size
    d = ImageDraw.Draw(img)
    # The open grass between the berry bush and the trees, in the shot of where you arrive.
    for (x, y), (who, p, f) in zip(((1090, 150), (1090, 330)),
                                   ((labels[0], t_person, t_fox), (labels[1], n_person, n_fox))):
        img.alpha_composite(f.cell_at(2, 0 if f is n_fox else 8), (x + 100, y + 18))
        img.alpha_composite(p.cell_at(1, 0 if p is n_person else 8), (x, y))
        d.rectangle((x + 4, y + 124, x + 232, y + 150), fill=(20, 26, 40, 200))
        d.text((x + 10, y + 127), who, fill=(240, 236, 220), font=font(17))
    img.crop((760, 60, 1520, 620)).save(out)   # the part round both pairs (and the game's own pair below)
    print("wrote", out)


# ------------------------------------------------------------------ Phase 1b: the pixel look from a code

K = 4                 # the code is rendered at 4x: each final pixel votes over a 4x4 block
OPAQUE_VOTES = 7      # a pixel is solid when at least this many of its 16 texels are
LINE_DEPTH = 0.08 / 3.0   # a step farther than this (0.08 units, in the code's 0..1 depth) draws an inside line


def decode(img):
    """The renderer's code: (solid, tone index, depth 0..1, priority) per texel."""
    a = np.asarray(img.convert("RGBA")).astype(np.float32) / 255.0
    solid = a[..., 3] > 0.5
    idx = np.where(solid, np.rint((a[..., 0] - 0.3) / 0.035), 0).astype(int)
    depth = (a[..., 1] - 0.3) / 0.7
    prio = np.where(solid, np.rint((a[..., 2] - 0.3) / 0.1), 0).astype(int)
    return solid, idx, depth, prio


def vote(solid, idx, depth, prio):
    """Down to 1x: a block is solid if enough of it is; it takes the tone with the most votes, where a texel of
    a region with priority p counts p times (so a 1-pixel eye survives), and that tone's average depth."""
    h, w = solid.shape[0] // K, solid.shape[1] // K
    blk = lambda x: x.reshape(h, K, w, K).swapaxes(1, 2).reshape(h, w, K * K)
    s, i, d, p = blk(solid), blk(idx), blk(depth), blk(prio)
    best = np.zeros((h, w), int)
    best_score = np.zeros((h, w))
    for k in np.unique(i[s]):
        mine = s & (i == k)
        score = (mine * p).sum(axis=2)
        better = score > best_score
        best[better], best_score[better] = k, score[better]
    out_solid = (s.sum(axis=2) >= OPAQUE_VOTES) | (best_score >= 6 * 3)
    mine = s & (i == best[..., None])
    out_depth = np.where(mine, d, 0).sum(axis=2) / np.maximum(mine.sum(axis=2), 1)
    return out_solid, np.where(out_solid, best, 0), out_depth


def _neighbours(a, fill):
    """The four neighbours of every pixel, stacked: up, down, left, right."""
    pad = np.pad(a, 1, constant_values=fill)
    return np.stack([pad[:-2, 1:-1], pad[2:, 1:-1], pad[1:-1, :-2], pad[1:-1, 2:]])


def clean(solid, idx, depth, priority_of):
    """A lone pixel goes (solid with no solid neighbour); a hole closed on all four sides fills; a pixel whose tone
    none of its neighbours share, with at least three solid neighbours, takes their commonest tone (never an eye)."""
    ns = _neighbours(solid, False)
    n = ns.sum(axis=0)
    solid = solid & ~(n == 0)
    ni = _neighbours(idx, 0)
    nd = _neighbours(depth, 0.0)

    def commonest(mask_rows):
        out = np.zeros(idx.shape, int)
        best = np.zeros(idx.shape, int)
        for k in np.unique(ni[ns]):
            c = ((ni == k) & ns).sum(axis=0)
            better = mask_rows & (c > best)
            out[better], best[better] = k, c[better]
        return out

    hole = ~solid & (n == 4)
    fill = commonest(hole)
    idx = np.where(hole, fill, idx)
    depth = np.where(hole, (nd * ns).sum(axis=0) / 4.0, depth)
    solid = solid | hole

    ns = _neighbours(solid, False)
    ni = _neighbours(idx, 0)
    alone = solid & ~((ni == idx) & ns).any(axis=0) & (ns.sum(axis=0) >= 3)
    alone &= np.vectorize(lambda k: priority_of.get(k, 1) <= 1)(idx)
    idx = np.where(alone, commonest(alone), idx)
    return solid, idx, depth


def inside_lines(solid, idx, depth, line_of):
    """Where a nearer part covers a farther one, the farther side's pixel becomes a line (its region's shade, or
    darker if it already is that)."""
    ns = _neighbours(solid, False)
    nd = _neighbours(depth, 0.0)
    farther = solid & ((depth[None] - nd > LINE_DEPTH) & ns).any(axis=0)
    out = idx.copy()
    for k, line in line_of.items():
        out[farther & (idx == k)] = line
    return out, farther


def paint(solid, idx, colours):
    """Tone indices to an RGBA picture (index -> (r, g, b)); line indices are negative codes in colours too."""
    h, w = solid.shape
    out = np.zeros((h, w, 4), np.uint8)
    for k, rgb in colours.items():
        m = solid & (idx == k)
        out[m, :3] = rgb
        out[m, 3] = 255
    return Image.fromarray(out, "RGBA")


def hex_rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def pixel_art(raw_path, stages=None):
    """A coded 4x render (tests/spike_rig3d.gd's pixelart) turned into the pixel look at 1x. With `stages` (a
    list), also appends the picture after each step, for showing how it's made."""
    tones = json.load(open(raw_path[:-4] + ".tones.json"))
    colours = {int(k): hex_rgb(v[0]) for k, v in tones.items()}
    priority_of = {int(k): int(v[2]) for k, v in tones.items()}
    # A region's line: its shade tone; for the shade (or a one-tone region), that colour at 60%.
    line_of, extra = {}, {}
    by_region = {}
    for k, v in sorted(tones.items(), key=lambda kv: int(kv[0])):
        by_region.setdefault(v[1], []).append(int(k))
    next_code = 100
    for region, (base, shade) in by_region.items():
        if colours[base] != colours[shade]:
            line_of[base] = shade
        for k in ({shade} if colours[base] != colours[shade] else {base, shade}):
            extra[next_code] = tuple(int(c * 0.6) for c in colours[k])
            line_of[k] = next_code
            next_code += 1
    colours.update(extra)

    solid, idx, depth, prio = decode(Image.open(raw_path))
    if stages is not None:
        stages.append(paint(solid, idx, colours))
    solid, idx, depth = vote(solid, idx, depth, prio)
    if stages is not None:
        stages.append(paint(solid, idx, colours))
    solid, idx, depth = clean(solid, idx, depth, priority_of)
    if stages is not None:
        stages.append(paint(solid, idx, colours))
    idx, _ = inside_lines(solid, idx, depth, line_of)
    pic = paint(solid, idx, colours)
    if stages is not None:
        stages.append(pic)
    final = pixel_finish(pic)   # today's outline rule
    if stages is not None:
        stages.append(final)
    return final


def stage_strip(raw_dir, out):
    """How the pixel look is made, step by step, for one fox cell and one person cell."""
    rows = []
    for name, cell, (r, c) in (("fox_pixelart_d1_e20", 32, (2, 4)), ("person_pixelart_d1_e20_pixel", 40, (1, 3))):
        stages = []
        pixel_art(os.path.join(raw_dir, name + ".png"), stages)
        crops = []
        for i, st in enumerate(stages):
            k = K if i == 0 else 1
            box = (c * cell * k, r * cell * k, (c + 1) * cell * k, (r + 1) * cell * k)
            crops.append(st.crop(box).resize((cell * 6, cell * 6), Image.NEAREST))
        rows.append(crops)
    heads = ["1. the code at 4x\n(shown in its tones)", "2. vote down to 1x\n(eyes count 6x)",
             "3. clean up\n(lone pixels, holes)", "4. inside lines\n(where parts overlap)", "5. outline\n(today's rule)"]
    cw = max(r[0].width for r in rows)
    W = 20 + len(heads) * (cw + 16)
    H = 70 + sum(r[0].height + 16 for r in rows)
    img = Image.new("RGBA", (W, H), GRASS)
    d = ImageDraw.Draw(img)
    for i, h in enumerate(heads):
        for j, line in enumerate(h.split("\n")):
            d.text((20 + i * (cw + 16), 10 + j * 20), line, fill=INK, font=font(15))
    y = 70
    for r in rows:
        for i, crop in enumerate(r):
            img.alpha_composite(crop, (20 + i * (cw + 16), y))
        y += r[0].height + 16
    img.save(out)
    print("wrote", out)


def main_pixelart(raw2, today, out, vale=None, raw1=None):
    os.makedirs(out, exist_ok=True)
    t_pixel = Sheet(Image.open(os.path.join(today, "rig_sheet_pixel.png")).convert("RGBA"), 40, 1, False)
    t_fox = Sheet(Image.open(os.path.join(GAME, "assets/pals/fox_0.png")).convert("RGBA"), 32, 1, False)
    PA = lambda n, cell: Sheet(pixel_art(os.path.join(raw2, n + ".png")), cell, 1, False)
    fox20, fox0 = PA("fox_pixelart_d1_e20", 32), PA("fox_pixelart_d1_e0", 32)
    per20, per0 = PA("person_pixelart_d1_e20_pixel", 40), PA("person_pixelart_d1_e0_pixel", 40)
    for n, sh in (("fox_pixelart_e20", fox20), ("fox_pixelart_e0", fox0), ("person_pixelart_e20", per20),
                  ("person_pixelart_e0", per0)):
        sh.img.save(os.path.join(out, n + "_sheet.png"))

    fox_rows = [("Today\n(pixel art)", t_fox, FOX_TODAY), ("3D pixel look\ncamera 20 deg", fox20, FOX_3D),
                ("3D pixel look\ncamera 0 deg", fox0, FOX_3D)]
    per_rows = [("Today: Pixel\n(2D rig)", t_pixel, PERSON_TODAY),
                ("3D pixel look\ncamera 20 deg", per20, PERSON_3D), ("3D pixel look\ncamera 0 deg", per0, PERSON_3D)]
    if raw1:
        fox_rows.append(("First try\n(3D Pixel 1x)", load_raw(raw1, "fox_pixel_d1_e20", 32), FOX_3D))
        per_rows.append(("First try\n(3D Pixel 1x)", load_raw(raw1, "person_pixel_d1_e20_painted", 40), PERSON_3D))
    grid("The fox: today's pixel art beside the 3D pixel look", fox_rows, FOX_COLS,
         os.path.join(out, "pixel_fox_compare.png"),
         "As a 1920x1080 screen shows them. Today's fox's own four colours; the 3D fox is still a blockout.")
    grid("The person: today's Pixel style beside the 3D pixel look", per_rows, PERSON_COLS,
         os.path.join(out, "pixel_person_compare.png"),
         "As a 1920x1080 screen shows them. The 3D person is still a blockout (no mouth, a simple cap of hair).")
    stage_strip(raw2, os.path.join(out, "pixel_how_its_made.png"))
    anim(os.path.join(out, "pixel_walk.gif"), [
        (t_pixel, [(1, c) for c in range(8)]), (per20, [(1, 1 + c) for c in range(8)]),
        (t_pixel, [(0, c) for c in range(8)]), (per20, [(0, 1 + c) for c in range(8)]),
    ], 100)
    anim(os.path.join(out, "pixel_fox.gif"), [
        (t_fox, [(2, c) for c in range(8)]), (fox20, [(2, 1 + c) for c in range(8)]),
        (t_fox, [(2, 8 + c) for c in range(16)]), (fox20, [(2, 9 + c) for c in range(16)]),
        (t_fox, [(1, c) for c in range(8)]), (fox20, [(1, 1 + c) for c in range(8)]),
    ], 100)
    if vale:
        in_world(vale, os.path.join(out, "pixel_in_the_vale.png"), t_pixel, t_fox, per20, fox20,
                 ("Today", "3D pixel look"))


if __name__ == "__main__":
    if sys.argv[1] == "pixelart":
        main_pixelart(*sys.argv[2:])
    else:
        main(*sys.argv[1:])
