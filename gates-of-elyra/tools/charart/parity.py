"""Check the game's rig against this design tool: draw the same looks both ways and compare.

    python parity.py OUT [names] [--styles soft,pixel] [--godot PATH]

For every cast member, style and view (front, back, side, plus one walk pose each) it renders
the Python rig's SVG with headless Chromium and the game's rig (scripts/presentation/rig/) with
Godot (tests/shot_rig.gd, under xvfb-run), both at 2x on a transparent canvas, then compares the
two pictures. It writes side-by-side images and prints the share of pixels that differ.

Small differences are expected (anti-aliasing: Chromium smooths edges, the game's raw triangles
don't until they are drawn down to size). A real mismatch shows as a shape in the wrong place.
"""
import argparse, json, os, re, subprocess
from PIL import Image, ImageChops
import rig, rig_side
from cast import CAST
from render import shoot, STYLES

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.normpath(os.path.join(HERE, "..", ".."))
COLOR_KEYS = ("beard", "glasses", "horns", "antennae", "tail", "spots", "scarf", "belly_color")
POSES = [("front", None, None), ("back", None, None), ("side", 0.0, None), ("front", 0.25, None), ("side", 0.25, None),
         ("front", None, "sit"), ("back", None, "sit"), ("side", None, "sit"), ("side", None, "lie"), ("front", None, "lie")]
SCALE = 2


def game_look(kw):
    """rig.person() arguments as the game's look Dictionary: no feature is "" rather than None/False."""
    out = {}
    for k, v in kw.items():
        if k in COLOR_KEYS and not v:
            v = ""
        out[k] = v
    return out


def svg(kw, view, phase, pose):
    s = (rig_side.side(**kw, phase=phase or 0.0, pose=pose) if view == "side"
         else rig.person(**kw, view=view, phase=phase, pose=pose))
    return re.sub(r'<ellipse[^>]*fill="#1b2a1a"[^>]*/>', "", s, count=1)   # the ground shadow isn't the rig's


def diff(a_path, b_path):
    a = Image.open(a_path).convert("RGBA")
    b = Image.open(b_path).convert("RGBA")
    if a.size != b.size:
        return 1.0, None
    d = ImageChops.difference(a, b).convert("L").point(lambda v: 255 if v > 48 else 0)
    hist = d.histogram()
    covered = sum(1 for px in a.getchannel("A").tobytes() if px) or 1
    return hist[255] / covered, d


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("out")
    ap.add_argument("names", nargs="*")
    ap.add_argument("--styles", default="soft,pixel,button,storybook,inked")
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    out = os.path.abspath(a.out)
    names = a.names or list(CAST)
    styles = [s for s in a.styles.split(",") if s in STYLES]

    jobs, gd = [], []
    for st in styles:
        rig.set_style(st)
        for n in names:
            for view, ph, pose in POSES:
                tag = (f"{n}_{st}_{view}" + ("" if ph is None or (view == "side" and ph == 0.0) else f"_{ph}")
                       + (f"_{pose}" if pose else ""))
                jobs.append((svg(CAST[n], view, ph, pose), os.path.join(out, tag + "_py.png"), SCALE))
                gd.append({"look": game_look(CAST[n]), "style": st, "view": view, "pose": pose or "",
                           "phase": -1 if ph is None else ph, "out": os.path.join(out, tag + "_gd.png"), "tag": tag})
    rig.set_style("soft")
    shoot(jobs, out)
    spec = os.path.join(out, "jobs.json")
    with open(spec, "w") as f:
        json.dump({"scale": SCALE, "jobs": gd}, f)
    subprocess.run(["xvfb-run", "-a", "-s", "-screen 0 1280x720x24", a.godot, "--path", PROJECT,
                    "--script", "res://tests/shot_rig.gd", "--", spec], check=True)

    worst = []
    for j in gd:
        py = j["out"].replace("_gd.png", "_py.png")
        share, d = diff(py, j["out"])
        worst.append((share, j["tag"]))
        A, B = Image.open(py).convert("RGBA"), Image.open(j["out"]).convert("RGBA")
        side = Image.new("RGBA", (A.width * 3, A.height), (244, 236, 218, 255))
        side.alpha_composite(A, (0, 0))
        side.alpha_composite(B, (A.width, 0))
        if d is not None:
            side.paste(d.convert("RGBA"), (A.width * 2, 0))
        side.save(os.path.join(out, j["tag"] + "_cmp.png"))
    worst.sort(reverse=True)
    print("pixels that differ, as a share of the figure (worst first):")
    for share, tag in worst[:15]:
        print(f"  {share * 100:5.1f}%  {tag}")
    print(f"mean {sum(s for s, _ in worst) / len(worst) * 100:.2f}% over {len(worst)} poses")


if __name__ == "__main__":
    main()
