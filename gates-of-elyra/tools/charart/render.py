"""Render the character rig: stills, walk cycles and the kinds-by-styles sheet.

    python render.py stills  OUT [names] [--style soft]      front, side and back of each player
    python render.py walk    OUT [names] [--style pixel]     8-frame walk in each facing, a GIF per player
    python render.py kinds   OUT                             dino, alien, robot and fox in every style
    python render.py pixel   OUT [names] [--tall 40]         game-size pixel sprites (front, side, back)
    python render.py poses   OUT [names] [--style soft]      sitting (front, side, back) and lying (across, along)

Names come from cast.CAST (default: all of them). Pixel sprites are drawn at --tall pixels
(40 by default: the size chosen for players in the game) with hard edges, then outlined.
The SVGs are turned into PNGs by headless Chromium (shotmany.js, Playwright).
"""
import argparse, os, re, subprocess
from PIL import Image
import rig, rig_side
from cast import CAST

HERE = os.path.dirname(os.path.abspath(__file__))
STYLES = ["soft", "pixel", "button", "storybook", "inked"]
STARTERS = ["soft", "pixel", "button"]   # everyone can pick these; the rest unlock
VIEWS = ["front", "side", "back"]
FRAMES = 8
GRASS = (179, 204, 147, 255)
PIXEL_TALL = 40


def svg_for(kw, view, phase=None, pose=None):
    if view == "side":
        return rig_side.side(**kw, phase=phase or 0.0, pose=pose)
    return rig.person(**kw, view=view, phase=phase, pose=pose)


POSES = [("front", "sit"), ("side", "sit"), ("back", "sit"), ("side", "lie"), ("front", "lie")]


def poses(out, names, style, tall):
    """Each player sitting (front, side, back) and lying (across the screen, then along it), in a row."""
    rig.set_style(style)
    jobs = []
    for n in names:
        for v, ps in POSES:
            svg = svg_for(CAST[n], v, pose=ps)
            if style == "pixel":
                svg = re.sub(r'width="(\d+)" height="580"',
                             lambda m: f'width="{round(int(m.group(1)) * tall / 580)}" height="{tall}" shape-rendering="crispEdges"',
                             svg, count=1)
            jobs.append((svg, os.path.join(out, f"{n}_{style}_{v}_{ps}.png"), 1))
    rig.set_style("soft")
    shoot(jobs, out)
    k = 6 if style == "pixel" else 1
    cell = (tall + 2) * k if style == "pixel" else 300
    sheet = Image.new("RGBA", (cell * len(POSES), cell * len(names)), GRASS)
    for r, n in enumerate(names):
        for c, (v, ps) in enumerate(POSES):
            im = Image.open(os.path.join(out, f"{n}_{style}_{v}_{ps}.png")).convert("RGBA")
            if style == "pixel":
                im = outline(im)
                im = im.resize((im.width * k, im.height * k), Image.NEAREST)
            else:
                im.thumbnail((cell, cell * 580 // max(im.width, 580)))
            sheet.alpha_composite(im, (c * cell + (cell - im.width) // 2, r * cell + (cell - im.height) // 2))
    sheet.save(os.path.join(out, f"poses_{style}.png"))


def at_size(svg, tall):
    """Draw the SVG `tall` pixels high with hard edges (the pixel style)."""
    return re.sub(r'width="(\d+)" height="580"',
                  lambda m: f'width="{round(int(m.group(1)) * tall / 580)}" height="{tall}" shape-rendering="crispEdges"',
                  svg, count=1)


def shoot(jobs, out):
    """jobs: (svg text, png path, scale). Renders them all in one browser."""
    lines = []
    for svg, png, scale in jobs:
        src = png[:-4] + ".svg"
        with open(src, "w") as f:
            f.write(svg)
        lines.append(f"{src} {png} {scale}")
    listing = os.path.join(out, "jobs.txt")
    with open(listing, "w") as f:
        f.write("\n".join(lines))
    subprocess.run(["node", os.path.join(HERE, "shotmany.js"), listing], check=True)


def outline(im):
    """Drop half-transparent pixels, then add a 1px outline tinted from the colour beside it."""
    im = im.convert("RGBA")
    px = im.load(); W, H = im.size
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a > 160 else (0, 0, 0, 0)
    out = Image.new("RGBA", (W + 2, H + 2), (0, 0, 0, 0)); out.alpha_composite(im, (1, 1))
    op = out.load(); src = out.copy().load()
    for y in range(H + 2):
        for x in range(W + 2):
            if src[x, y][3]:
                continue
            ns = [src[x + dx, y + dy] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                  if 0 <= x + dx < W + 2 and 0 <= y + dy < H + 2 and src[x + dx, y + dy][3]]
            if ns:
                c = min(ns, key=lambda c: sum(c[:3]))
                op[x, y] = tuple(round(v * 0.32) for v in c[:3]) + (255,)
    return out


def stills(out, names, style):
    rig.set_style(style)
    jobs = [(svg_for(CAST[n], v), os.path.join(out, f"{n}_{style}_{v}.png"), 1) for n in names for v in VIEWS]
    rig.set_style("soft")
    shoot(jobs, out)


def pixel(out, names, tall):
    rig.set_style("pixel")
    jobs = [(at_size(svg_for(CAST[n], v), tall), os.path.join(out, f"{n}_{v}_{tall}.png"), 1) for n in names for v in VIEWS]
    rig.set_style("soft")
    shoot(jobs, out)
    for _, png, _ in jobs:
        im = outline(Image.open(png))
        im.crop(im.getbbox()).save(png)


def walk(out, names, style, tall):
    rig.set_style(style)
    jobs = []
    for n in names:
        for v in VIEWS:
            for i in range(FRAMES):
                svg = svg_for(CAST[n], v, i / FRAMES)
                if style == "pixel":
                    svg = at_size(svg, tall)
                jobs.append((svg, os.path.join(out, f"{n}_{style}_{v}_{i}.png"), 1))
    rig.set_style("soft")
    shoot(jobs, out)
    for n in names:
        fr = {v: [Image.open(os.path.join(out, f"{n}_{style}_{v}_{i}.png")).convert("RGBA") for i in range(FRAMES)] for v in VIEWS}
        if style == "pixel":
            fr = {v: [outline(f) for f in fs] for v, fs in fr.items()}
            boxes = [f.getbbox() for fs in fr.values() for f in fs]
            x0, y0 = min(b[0] for b in boxes) - 2, min(b[1] for b in boxes) - 2
            x1, y1 = max(b[2] for b in boxes) + 2, max(b[3] for b in boxes) + 2
            cw, ch, k = x1 - x0, y1 - y0, 6
            frames = []
            for i in range(FRAMES):
                c = Image.new("RGBA", (cw * 3, ch), GRASS)
                for j, v in enumerate(VIEWS):
                    c.alpha_composite(fr[v][i].crop((x0, y0, x1, y1)), (j * cw, 0))
                frames.append(c.resize((cw * 3 * k, ch * k), Image.NEAREST))
        else:
            frames = []
            for i in range(FRAMES):
                c = Image.new("RGBA", (1020, 560), GRASS)
                for j, v in enumerate(VIEWS):
                    box = (22, 10, 322, 570) if v == "side" else (0, 10, 300, 570)  # the side view is wider
                    c.alpha_composite(fr[v][i].crop(box), (30 + j * 330, 0))
                frames.append(c.resize((680, 373), Image.LANCZOS))
        rgb = [f.convert("RGB") for f in frames]
        rgb[0].save(os.path.join(out, f"{n}_{style}.gif"), save_all=True, append_images=rgb[1:], duration=110, loop=0)


def kinds(out, tall):
    who = ["dino", "alien", "robot", "fox_kid"]
    jobs = []
    for st in STYLES:
        rig.set_style(st)
        for n in who:
            for v in ("front", "side"):
                svg = svg_for(CAST[n], v)
                if st == "pixel":
                    svg = at_size(svg, tall)
                jobs.append((svg, os.path.join(out, f"kind_{st}_{n}_{v}.png"), 1 if st == "pixel" else 2))
    rig.set_style("soft")
    shoot(jobs, out)
    cw, ch = 150, 290
    sheet = Image.new("RGBA", (cw * 2 * len(who), ch * len(STYLES)), (244, 236, 218, 255))
    for r, st in enumerate(STYLES):
        for c, n in enumerate(who):
            for k, v in enumerate(("front", "side")):
                im = Image.open(os.path.join(out, f"kind_{st}_{n}_{v}.png")).convert("RGBA")
                if st == "pixel":
                    big = outline(im)
                    big = big.resize((big.width * 9 * 64 // tall, big.height * 9 * 64 // tall), Image.NEAREST)
                    im = Image.new("RGBA", (300 if v == "front" else 340, 580), (0, 0, 0, 0))
                    im.alpha_composite(big, ((im.width - big.width) // 2, max(0, 580 - 22 - big.height)))
                    if v == "side":
                        im = im.crop((20, 0, 320, 580))
                    im = im.resize((cw, ch), Image.NEAREST)
                else:
                    if v == "side":
                        im = im.crop((44, 0, 644, 1160))
                    im = im.resize((cw, ch), Image.LANCZOS)
                sheet.alpha_composite(im, ((c * 2 + k) * cw, r * ch))
    sheet.save(os.path.join(out, "kinds_sheet.png"))


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("what", choices=["stills", "walk", "kinds", "pixel", "poses"])
    ap.add_argument("out")
    ap.add_argument("names", nargs="*")
    ap.add_argument("--style", default=None, choices=STYLES)
    ap.add_argument("--tall", type=int, default=PIXEL_TALL)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    names = a.names or list(CAST)
    if a.what == "stills":
        stills(a.out, names, a.style or "soft")
    elif a.what == "pixel":
        pixel(a.out, names, a.tall)
    elif a.what == "poses":
        poses(a.out, names, a.style or "soft", a.tall)
    elif a.what == "walk":
        walk(a.out, names, a.style or "soft", a.tall)
    else:
        kinds(a.out, a.tall)
    print("wrote", a.out)
