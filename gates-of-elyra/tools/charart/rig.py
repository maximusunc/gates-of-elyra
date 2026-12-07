"""One rig, many people: a parametric front-view character.

Body proportions are numbers (height, build, head size); the head's features are
authored once in a 'head space' (centre 0,0, radius 100) and scaled onto the head.
A 'kind' (person, critter, dino, alien, robot) swaps the parts a skin would swap.
"""
import itertools
_id = itertools.count()
LINE = "#33251f"

def hx(s): s = s.lstrip("#"); return tuple(int(s[i:i+2], 16) for i in (0, 2, 4))
def mix(a, b, t):
    a, b = hx(a), hx(b)
    return "#%02x%02x%02x" % tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))
def dark(c, t=0.22): return mix(c, "#3b2647", t)
def light(c, t=0.25): return mix(c, "#fff4d8", t)

STYLES = {
    "soft":      dict(line=True, lw=1.0, tint=None, shade=True, mute=0.0, feature="#33251f",
                      headk=1.0, hk=1.0, eyes={}),
    "button":    dict(line=False, lw=1.0, tint=None, shade=True, mute=-0.08, feature="#3a2a2a",
                      headk=1.24, hk=0.8, eyes={"round": "dot", "calm": "dot", "big": "big", "happy": "happy"},
                      sheen=True),
    "storybook": dict(line=True, lw=0.6, tint=0.6, shade=True, mute=0.16, feature="#4a3434",
                      headk=0.78, hk=1.22, eyes={"round": "calm", "dot": "calm"}, nose=True,
                      pattern="hatch", sketch=True, paper=True),
    "inked":     dict(line=True, lw=1.7, tint=None, shade=True, mute=-0.2, feature="#141014",
                      headk=1.05, hk=0.96, eyes={"round": "comic", "dot": "comic", "calm": "comic"},
                      pattern="dots"),
    "pixel":     dict(line=False, lw=1.0, tint=None, shade=True, mute=-0.05, feature="#241a20",
                      headk=1.2, hk=0.9, eyes={"round": "pixel", "dot": "pixel", "calm": "pixel", "comic": "pixel", "shut": "pixel_shut"},
                      pixel=True),
}
S = dict(STYLES["soft"])
def set_style(name):
    S.clear(); S.update(STYLES[name])
def F(c):
    if not isinstance(c, str) or not c.startswith("#") or len(c) != 7: return c
    m = S["mute"]
    if m > 0: return mix(c, "#b9ab96", m)
    if m < 0:   # punchier: push away from grey
        r, g, b = hx(c); avg = (r + g + b) / 3; k = -m
        return "#%02x%02x%02x" % tuple(max(0, min(255, round(v + (v - avg) * k))) for v in (r, g, b))
    return c

class Pic:
    def __init__(self, w, h):
        self.w, self.h, self.defs, self.out = w, h, [], []
    def add(self, s): self.out.append(s)
    def shape(self, d, fill, shade=None, sfill=None, line=True, lw=3.5, extra="", tf=""):
        t = f' transform="{tf}"' if tf else ""
        ns = ' vector-effect="non-scaling-stroke"' if tf else ""
        raw_fill = fill; fill = F(fill)
        if not S["shade"]: shade = None
        if sfill: sfill = F(sfill)
        self.add(f'<path d="{d}" fill="{fill}"{t}/>')
        if shade or extra:
            cid = f"k{next(_id)}"
            self.defs.append(f'<clipPath id="{cid}"><path d="{d}"{t}/></clipPath>')
            pf = {"hatch": "url(#hatch)", "dots": "url(#dots)"}.get(S.get("pattern"))
            inner = ((f'<path d="{shade}" fill="{sfill}"{t}/>' if not pf else
                      f'<path d="{shade}" fill="{F(raw_fill)}"{t}/><path d="{shade}" fill="{pf}"{t}/>') if shade else "") + extra
            if S.get("sheen") and shade:
                inner += f'<path d="{shade}" fill="#ffffff" opacity="0" {t}/>'

            self.add(f'<g clip-path="url(#{cid})">{inner}</g>')
        if line and S["line"]:
            lc = dark(raw_fill, S["tint"]) if S["tint"] and raw_fill.startswith("#") and len(raw_fill) == 7 else ("#141014" if S["lw"] > 1.2 else LINE)
            if S.get("sketch"):
                self.add(f'<path d="{d}" fill="none" stroke="{lc}" stroke-width="{lw * 0.45}" opacity=".45" '
                         f'stroke-linejoin="round" stroke-linecap="round" transform="translate(1.6,1.2) {tf}"{ns}/>')
            self.add(f'<path d="{d}" fill="none" stroke="{lc}" stroke-width="{lw * S['lw']}" '
                     f'stroke-linejoin="round" stroke-linecap="round"{t}{ns}/>')
    def stroke(self, d, color=LINE, w=3.5, tf="", op=1):
        color = S["feature"] if color == LINE else F(color)
        t = f' transform="{tf}"' if tf else ""
        ns = ' vector-effect="non-scaling-stroke"' if tf else ""
        if S.get("pixel"):
            w *= 2.4; ns = ""
        self.add(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{w}" stroke-linecap="round" '
                 f'stroke-linejoin="round" opacity="{op}"{t}{ns}/>')
    def blob(self, d, fill, tf="", op=1):
        fill = F(fill)
        t = f' transform="{tf}"' if tf else ""
        self.add(f'<path d="{d}" fill="{fill}" opacity="{op}"{t}/>')
    def svg(self):
        if S.get("pattern") == "hatch":
            self.defs.append('<pattern id="hatch" width="7" height="7" patternUnits="userSpaceOnUse" patternTransform="rotate(40)">'
                             '<rect width="7" height="7" fill="none"/><path d="M0,0 V7" stroke="#3b2647" stroke-width="2.2" opacity=".38"/></pattern>')
        if S.get("pattern") == "dots":
            self.defs.append('<pattern id="dots" width="7" height="7" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">'
                             '<circle cx="3.5" cy="3.5" r="2" fill="#141014" opacity=".55"/></pattern>')
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {self.w} {self.h}" width="{self.w}" '
                f'height="{self.h}"><defs>{"".join(self.defs)}</defs>{"".join(self.out)}</svg>')

def E(cx, cy, rx, ry):
    return f"M{cx-rx},{cy} a{rx},{ry} 0 1 0 {2*rx},0 a{rx},{ry} 0 1 0 {-2*rx},0 Z"

# ------------------------------------------------------------ head-space parts
HAIR_BACK = {
 "bob": "M-106,46 C-120,-72 -62,-118 0,-118 C62,-118 120,-72 106,46 Q110,74 90,88 Q96,66 86,56 L-86,56 Q-96,66 -90,88 Q-110,74 -106,46 Z",
 "long": "M-104,30 C-120,-74 -62,-118 0,-118 C62,-118 120,-74 104,30 L116,196 Q104,214 80,204 L-80,204 Q-104,214 -116,196 Z",
 "bun": "M-60,-118 a44,40 0 1 0 120,0 a44,40 0 1 0 -120,0 Z M0,-150 a40,38 0 1 0 0.1,0 Z",
 "curly": None,  # built below
 "braids": "M-96,40 C-112,-70 -60,-116 0,-116 C60,-116 112,-70 96,40 Z",
}
def _curly():
    import math
    pts = []
    n = 14
    for i in range(n):
        a0 = math.pi * 2 * i / n
        a1 = math.pi * 2 * (i + 1) / n
        r = 130
        x1, y1 = math.cos(a1) * r, -14 + math.sin(a1) * r * 0.92
        if i == 0:
            pts.append(f"M{math.cos(a0)*r:.1f},{-14 + math.sin(a0)*r*0.92:.1f}")
        mx, my = math.cos((a0 + a1) / 2) * (r + 26), -14 + math.sin((a0 + a1) / 2) * (r + 26) * 0.92
        pts.append(f"Q{mx:.1f},{my:.1f} {x1:.1f},{y1:.1f}")
    return " ".join(pts) + " Z"
HAIR_BACK["curly"] = _curly()

HAIR_FRONT = {
 "short": "M-102,-4 C-106,-82 -52,-114 0,-114 C56,-114 106,-82 102,-6 Q92,-26 80,-20 Q74,-52 48,-56 Q32,-38 6,-44 Q-12,-62 -40,-50 Q-60,-62 -78,-38 Q-92,-38 -102,-4 Z",
 "bob": "M-110,12 C-120,-76 -62,-122 6,-122 C72,-120 120,-76 114,0 Q106,-10 100,18 Q96,-14 80,-26 Q76,-8 60,4 Q62,-26 44,-40 Q34,-18 14,-6 Q20,-36 0,-52 Q-12,-28 -34,-16 Q-28,-40 -46,-54 Q-60,-32 -78,-12 Q-74,-30 -86,-38 Q-100,-18 -110,12 Z",
 "long": "M-106,30 C-112,-72 -60,-116 0,-116 C60,-116 112,-72 106,30 C98,-28 62,-66 6,-70 Q0,-60 -6,-70 C-62,-66 -98,-28 -106,30 Z",
 "bun": "M-104,10 C-108,-74 -58,-112 0,-112 C58,-112 108,-74 104,10 C96,-36 60,-64 4,-66 C-56,-64 -96,-36 -104,10 Z",
 "curly": "M-100,-10 Q-112,-40 -90,-56 Q-96,-86 -66,-92 Q-58,-118 -28,-110 Q-10,-128 12,-112 Q40,-124 54,-100 Q86,-102 88,-72 Q112,-62 102,-34 Q114,-14 98,0 Q86,-28 62,-30 Q52,-52 28,-46 Q10,-62 -12,-48 Q-34,-60 -50,-40 Q-76,-44 -80,-20 Q-94,-22 -100,-10 Z",
 "braids": "M-102,10 C-106,-74 -56,-112 0,-112 C56,-112 106,-74 102,10 C96,-34 56,-62 0,-62 C-56,-62 -96,-34 -102,10 Z",
 "mohawk": "M-24,-96 C-30,-130 -14,-150 0,-162 C14,-150 30,-130 24,-96 Q0,-104 -24,-96 Z",
 "none": None,
}

def ears(p, kind, skin, tf):
    if kind == "round":
        for s in (-1, 1):
            p.shape(E(s * 98, 14, 18, 24), skin, tf=tf)
            p.blob(E(s * 100, 16, 8, 12), dark(skin, 0.2), tf=tf)
    elif kind == "pointy":
        for s in (-1, 1):
            p.shape(f"M{s*90},-6 L{s*160},-48 L{s*102},44 Z", skin, tf=tf)
            p.blob(f"M{s*100},6 L{s*142},-34 L{s*104},30 Z", dark(skin, 0.2), tf=tf)
    elif kind == "cat":
        for s in (-1, 1):
            p.shape(f"M{s*30},-96 L{s*82},-150 L{s*96},-50 Z", skin, tf=tf)
            p.blob(f"M{s*50},-92 L{s*78},-126 L{s*86},-66 Z", "#f2a6a0", tf=tf)
    elif kind == "bear":
        for s in (-1, 1):
            p.shape(E(s * 72, -78, 32, 30), skin, tf=tf)
            p.blob(E(s * 72, -76, 16, 15), dark(skin, 0.25), tf=tf)
    elif kind == "floppy":
        for s in (-1, 1):
            p.shape(f"M{s*70},-80 C{s*130},-80 {s*140},40 {s*116},80 C{s*100},96 {s*84},60 {s*86},0 Z", dark(skin, 0.12), tf=tf)

def eyes(p, style, tf, iris="#2a2030"):
    for s in (-1, 1):
        x = s * 38
        if style == "round":
            p.blob(E(x, 12, 13, 17), iris, tf=tf)
            p.blob(E(x + 4, 5, 5, 5), "#fff", tf=tf)
            p.blob(E(x - 4, 19, 2.4, 2.4), "#fff", tf=tf, op=0.8)
            p.stroke(f"M{x-14},2 Q{x},-10 {x+14},0", w=4, tf=tf)
        elif style == "dot":
            p.blob(E(x, 14, 8, 10), iris, tf=tf)
            p.blob(E(x + 3, 10, 2.8, 3.2), "#fff", tf=tf)
        elif style == "calm":
            p.blob(E(x, 14, 6, 8), iris, tf=tf)
            p.blob(E(x + 2, 11, 2, 2.4), "#fff", tf=tf)
            p.stroke(f"M{x-10},2 Q{x},-4 {x+10},2", w=3, tf=tf)
        elif style == "happy":
            p.stroke(f"M{x-12},16 Q{x},4 {x+12},16", w=4.5, tf=tf)
        elif style == "big":
            p.blob(f"M{x - s*30},{0} C{x - s*30},-26 {x + s*20},-30 {x + s*28},-4 C{x + s*32},20 {x},34 {x - s*16},28 C{x - s*28},22 {x - s*30},12 {x - s*30},0 Z", iris, tf=tf)
            p.blob(E(x + s * 4, -8, 8, 7), "#fff", tf=tf)
            p.blob(E(x - s * 10, 16, 3, 3), "#fff", tf=tf, op=0.8)
        elif style == "comic":
            p.shape(E(x, 10, 17, 21), "#ffffff", tf=tf, lw=3)
            p.blob(E(x + s * 3, 14, 9, 12), iris, tf=tf)
            p.blob(E(x + s * 3 + 3, 9, 3, 3.5), "#fff", tf=tf)
        elif style == "pixel":
            p.blob(f"M{x-10},-4 h20 v32 h-20 Z", iris, tf=tf)
            p.blob(f"M{x+1},-4 h9 v10 h-9 Z", "#fff", tf=tf)
        elif style == "screen":
            p.blob(E(x, 8, 12, 14), "#7ff0e0", tf=tf)
            p.blob(E(x, 8, 7, 9), "#e6fffb", tf=tf)
        elif style == "shut":      # asleep (lying down): a closed lid
            p.stroke(f"M{x-12},14 Q{x},22 {x+12},14", w=4, tf=tf)
        elif style == "pixel_shut":   # a lid chunky enough to survive at game size
            p.blob(f"M{x-11},12 h22 v12 h-22 Z", iris, tf=tf)
        elif style == "screen_shut":
            p.stroke(f"M{x-10},10 L{x+10},10", color="#7ff0e0", w=4, tf=tf)

def mouth(p, style, tf):
    if style == "smile":
        p.stroke("M-12,46 Q0,56 12,46", w=3.5, tf=tf)
    elif style == "open":
        p.shape("M-14,44 Q0,46 14,44 Q12,64 0,64 Q-12,64 -14,44 Z", "#8a3a3a", tf=tf, lw=3,
                extra=f'<path d="M-8,58 Q0,52 8,58 Q0,66 -8,58 Z" fill="#e8807a" transform="{tf}"/>')
    elif style == "cat":
        p.stroke("M-16,46 Q-8,54 0,46 Q8,54 16,46", w=3.5, tf=tf)
    elif style == "flat":
        p.stroke("M-10,50 L10,50", w=3.5, tf=tf)
    elif style == "fang":
        p.stroke("M-18,44 Q0,58 18,44", w=3.5, tf=tf)
        p.shape("M6,48 L10,58 L14,46 Z", "#fff", tf=tf, lw=2)
    elif style == "screen":
        p.stroke("M-16,46 Q0,56 16,46", color="#7ff0e0", w=4, tf=tf)

# ------------------------------------------------------------ sitting
SIT_DROP = 0.4   # sitting lowers the upper body by this much of the leg (the old sheets: 3 px of 32)

def sit_legs_front(p, cx, G, hip, hy, lw_, shoe_h, shin_fill, lap_fill, shoes, back):
    """The legs of someone sitting, seen from the front (or from behind, back=True). hy is where
    the hips sit (the feet stay on the ground, G). From the front the thighs come toward you,
    foreshortened into a lap with two knees catching the light, the shins below; from behind
    the legs go away from you, so only the seat of the trousers shows under the body."""
    lxl, lxr = cx - hip * 0.46, cx + hip * 0.46
    x0, x1 = lxl - lw_ - 3, lxr + lw_ + 3
    if back:
        b = hy + 14
        p.shape(f"M{x0},{hy-8} H{x1} V{b-8} Q{x1},{b} {x1-10},{b} H{x0+10} Q{x0},{b} {x0},{b-8} Z", lap_fill,
                shade=f"M{cx+hip*0.2},{hy-20} h100 v60 h-100 Z", sfill=dark(lap_fill))
        return
    knee = hy + 22
    for s in (-1, 1):
        lx = lxl if s < 0 else lxr
        top = knee - 10
        p.shape(f"M{lx-lw_},{top} h{2*lw_} v{G-shoe_h-6-top} h{-2*lw_} Z", shin_fill,
                shade=f"M{lx+lw_*0.3},{top-4} h{lw_*2} v{G-top} h{-lw_*2} Z", sfill=dark(shin_fill))
        tr, tl = (10 if s > 0 else 0), (10 if s < 0 else 0)
        p.shape(f"M{lx-lw_-2},{G-shoe_h-4} Q{lx},{G-shoe_h-10} {lx+lw_+2},{G-shoe_h-4} "
                f"L{lx+lw_+2+tr},{G-4} Q{lx+lw_+tr},{G} {lx+lw_-6+tr},{G} "
                f"L{lx-lw_+6-tl},{G} Q{lx-lw_-tl},{G} {lx-lw_-2-tl},{G-4} Z",
                shoes, shade=f"M{lx-60},{G-7} H{lx+60} V{G+10} H{lx-60} Z", sfill=dark(shoes, 0.35))
    knees = "".join(f'<path d="{E(lx, knee - 4, lw_ * 0.7, 6)}" fill="{light(lap_fill, 0.2)}"/>' for lx in (lxl, lxr))
    p.shape(f"M{x0},{hy-8} H{x1} V{knee-6} Q{x1},{knee+4} {lxr},{knee+4} Q{lxr-lw_},{knee+4} {cx},{knee-4} "
            f"Q{lxl+lw_},{knee+4} {lxl},{knee+4} Q{x0},{knee+4} {x0},{knee-6} Z", lap_fill,
            shade=f"M{lxr+lw_*0.3},{hy-20} h60 v60 h-60 Z", sfill=dark(lap_fill), extra=knees)


# ------------------------------------------------------------ the character
def person(
    height=1.0, build=1.0, head=1.0, belly=0.0, legs_len=1.0,
    kind="person", skin="#eec3a1", head_shape="round",
    eyes_style="round", mouth_style="smile", nose=False, blush=True, freckles=False,
    ear="round", hair="bob", hair_color="#7a4a2e", beard=False, glasses=None,
    horns=None, antennae=False, tail=None, spots=None,
    top="sweater", top_color="#c9603d", bottom="trousers", bottom_color="#4f6a8a",
    shoes="#6b4630", accent="#f4e6cc", scarf=None, belly_color=None,
    W=300, H=580, crop=None, view="front", phase=None, pose=None,
):
    """pose: None (standing or walking), "sit" (on a seat: the upper body lowered, the legs
    their own drawing) or "lie" (on your back: here, the upright view with the eyes shut; see
    rig_side.side for lying across the screen)."""
    head *= S.get("headk", 1.0); height *= S.get("hk", 1.0)
    eyes_style = S.get("eyes", {}).get(eyes_style, eyes_style)
    nose = nose or S.get("nose", False)
    p = Pic(W, H)
    cx, G = W / 2, H - 40
    R = 74 * head
    shoe_h = 16
    leg = 96 * height * legs_len
    torso = 112 * height
    sw = 46 * build              # half shoulder width
    hip = sw + 6 + belly * 20
    hip_y = G - shoe_h - leg
    sh_y = hip_y - torso
    hy = sh_y - R * 0.82
    hw = {"round": 1.0, "wide": 1.12, "oval": 0.9, "square": 1.04}[head_shape]
    tf = f"translate({cx},{hy}) scale({R/100*hw},{R/100})"
    if pose:
        phase = None
    drop = leg * SIT_DROP if pose == "sit" else 0   # sitting lowers everything but the legs
    if pose == "lie":
        eyes_style = S.get("eyes", {}).get("shut", "shut")

    p.add(f'<ellipse cx="{cx}" cy="{G+4}" rx="{sw+50}" ry="11" fill="#1b2a1a" opacity=".16"/>')
    import math
    back = view == "back"
    if phase is not None:
        sn = math.sin(2 * math.pi * phase)
        lifts = {-1: max(0, sn) * 12 * height, 1: max(0, -sn) * 12 * height}
        swing = sn * 7
        bob = abs(math.cos(2 * math.pi * phase)) * 5
    else:
        lifts, swing, bob = {-1: 0, 1: 0}, 0, 0
    if back:   # seen from behind, the left and right swap
        lifts = {-1: lifts[1], 1: lifts[-1]}
    p.add(f'<g transform="translate(0,{drop - bob:.2f})">')
    tG = G - drop   # a tail that reaches the ground still does

    # tail behind everything (in front, from behind)
    def draw_tail():
      if tail == "dino":
        if back:
            p.shape(f"M{cx-22},{hip_y-20} C{cx-20},{hip_y+40} {cx+20},{tG-30} {cx+70},{tG-6} C{cx+40},{tG+4} {cx-10},{tG-20} {cx-30},{hip_y+30} "
                    f"C{cx-34},{hip_y+10} {cx-34},{hip_y-10} {cx-22},{hip_y-20} Z", skin, sfill=dark(skin, 0.2))
            for i in range(4):
                tx, ty = cx - 26 + i * 14, hip_y - 10 + i * 30
                p.shape(f"M{tx},{ty} l-14,-6 l8,16 Z", spots or dark(skin, 0.3), lw=2.5)
            return
        p.shape(f"M{cx+hip-10},{hip_y-30} C{cx+hip+60},{hip_y-20} {cx+hip+90},{hip_y+30} {cx+hip+110},{tG-10} "
                f"C{cx+hip+70},{tG-14} {cx+hip+20},{hip_y+40} {cx+hip-14},{hip_y+10} Z", skin,
                shade=f"M{cx},{hip_y+10} L{cx+hip+120},{tG} V{tG+40} H{cx} Z", sfill=dark(skin, 0.2))
        for i in range(4):
            tx, ty = cx + hip + 18 + i * 22, hip_y - 16 + i * 26
            p.shape(f"M{tx},{ty} l12,-14 l6,18 Z", spots or dark(skin, 0.3), lw=2.5)
      elif tail in ("fluffy", "stub"):
        if tail == "fluffy":
            ox = -hip if back else 0
            p.shape(f"M{cx+hip-10+ox},{hip_y-10} C{cx+hip+70+ox},{hip_y-30} {cx+hip+90+ox},{hip_y-120} {cx+hip+40+ox},{hip_y-150} "
                    f"C{cx+hip+60+ox},{hip_y-90} {cx+hip+20+ox},{hip_y-40} {cx+hip-14+ox},{hip_y+14} Z", skin,
                    extra=f'<path d="{E(cx+hip+44+ox, hip_y-138, 22, 20)}" fill="{light(skin, 0.6)}"/>')
        else:
            p.shape(E(cx + (0 if back else hip + 4), hip_y - 4, 16, 14), light(skin, 0.3))
    if not back:
        draw_tail()

    # back hair (behind body for long hair)
    if hair in HAIR_BACK and kind not in ("robot",) and not back:
        p.shape(HAIR_BACK[hair], hair_color, tf=tf, shade="M30,-200 L200,-200 L200,260 L60,260 Z", sfill=dark(hair_color))
    if hair == "braids" and not back:
        for s in (-1, 1):
            bx = cx + s * R * hw * 0.86
            for i in range(5):
                p.shape(E(bx, hy + R * 0.3 + i * R * 0.28, R * 0.15, R * 0.16), hair_color, lw=3)
            p.shape(E(bx, hy + R * 0.3 + 5 * R * 0.28, R * 0.08, R * 0.08), accent, lw=2.5)

    # legs
    lw_ = 15 * build ** 0.5 + 2
    leg_fill = bottom_color if bottom == "trousers" else skin
    G0 = G
    if pose == "sit":
        p.add(f'<g transform="translate(0,{-drop:.2f})">')   # the legs stay on the ground
        sit_legs_front(p, cx, G, hip, hip_y + drop, lw_, shoe_h, leg_fill,
                       bottom_color if bottom in ("trousers", "shorts") else skin, shoes, back)
        p.add('</g>')
    for s in ((-1, 1) if pose != "sit" else ()):
        G = G0 - lifts[s]
        lx = cx + s * (hip * 0.46)
        p.shape(f"M{lx-lw_},{hip_y-6} h{2*lw_} v{leg - lifts[s]} h{-2*lw_} Z", leg_fill,
                shade=f"M{lx+lw_*0.3},{hip_y-10} h{lw_*2} v{leg+20} h{-lw_*2} Z", sfill=dark(leg_fill))
        if bottom == "shorts":
            p.shape(f"M{lx-lw_-3},{hip_y-6} h{2*lw_+6} v{leg*0.34} h{-2*lw_-6} Z", bottom_color,
                    shade=f"M{lx+lw_*0.3},{hip_y-10} h{lw_*2} v{leg} h{-lw_*2} Z", sfill=dark(bottom_color))
        # shoe
        fx = lx + s * 6
        p.shape(f"M{lx-lw_-2},{G-shoe_h-6} h{2*lw_+4} v{shoe_h+6} h{-2*lw_-10 if s<0 else 0} "
                f"{'' if s<0 else ''}Q{fx - s*0},{G} {fx},{G} Z" if False else
                f"M{lx-lw_-2},{G-shoe_h-4} Q{lx},{G-shoe_h-10} {lx+lw_+2},{G-shoe_h-4} "
                f"L{lx+lw_+2+(10 if s>0 else 0)},{G-4} Q{lx+lw_+(10 if s>0 else 0)},{G} {lx+lw_-6+(10 if s>0 else 0)},{G} "
                f"L{lx-lw_+6-(10 if s<0 else 0)},{G} Q{lx-lw_-(10 if s<0 else 0)},{G} {lx-lw_-2-(10 if s<0 else 0)},{G-4} Z",
                shoes, shade=f"M{lx-60},{G-7} H{lx+60} V{G+10} H{lx-60} Z", sfill=dark(shoes, 0.35))
    G = G0

    # arms (behind torso edge, hanging slightly out)
    arm_len = torso * 0.92
    sleeve = top in ("sweater", "coat") or top == "hoodie"
    for s in (-1, 1):
        ax = cx + s * (sw - 4)
        hx_ = cx + s * (sw + 12 + belly * 18)
        p.add(f'<g transform="rotate({swing * s * (-1 if back else 1):.2f} {ax} {sh_y + 10})">')
        d = (f"M{ax - s*4},{sh_y+4} C{ax + s*22},{sh_y+10} {hx_ + s*8},{sh_y+arm_len*0.5} {hx_ + s*6},{sh_y+arm_len} "
             f"L{hx_ - s*14},{sh_y+arm_len} C{hx_ - s*14},{sh_y+arm_len*0.6} {ax - s*6},{sh_y+arm_len*0.3} {ax - s*18},{sh_y+24} Z")
        p.shape(d, top_color if sleeve else skin,
                shade=f"M{hx_ - 40},{sh_y+arm_len*0.75} h80 v80 h-80 Z" if s < 0 else f"M{hx_-4},{sh_y} h60 v{arm_len+20} h-60 Z",
                sfill=dark(top_color if sleeve else skin))
        if not sleeve:
            p.shape(f"M{ax - s*4},{sh_y+4} C{ax + s*22},{sh_y+10} {hx_ + s*10},{sh_y+arm_len*0.2} {hx_ + s*12},{sh_y+arm_len*0.36} "
                    f"L{hx_ - s*14},{sh_y+arm_len*0.4} C{ax - s*4},{sh_y+arm_len*0.2} {ax - s*8},{sh_y+20} {ax - s*18},{sh_y+24} Z",
                    top_color, sfill=dark(top_color))
        p.shape(E(hx_ - s * 4, sh_y + arm_len + 8, 13, 12), skin)
        p.add('</g>')

    # torso
    hem = hip_y + (leg * 0.45 if top in ("coat",) else leg * 0.55 if top == "dress" else 6)
    flare = 16 if top == "dress" else 6 if top == "coat" else 0
    bl = belly * 26
    d = (f"M{cx-sw},{sh_y+10} Q{cx-sw},{sh_y} {cx-sw+16},{sh_y} L{cx+sw-16},{sh_y} Q{cx+sw},{sh_y} {cx+sw},{sh_y+10} "
         f"C{cx+sw+bl},{(sh_y+hem)/2} {cx+hip+flare+bl*0.6},{hem-30} {cx+hip+flare},{hem-6} Q{cx+hip+flare},{hem} {cx+hip+flare-12},{hem} "
         f"L{cx-hip-flare+12},{hem} Q{cx-hip-flare},{hem} {cx-hip-flare},{hem-6} "
         f"C{cx-hip-flare-bl*0.6},{hem-30} {cx-sw-bl},{(sh_y+hem)/2} {cx-sw},{sh_y+10} Z")
    extra = ""
    if top == "sweater":
        extra = f'<path d="M{cx-200},{hem-14} H{cx+200} V{hem+4} H{cx-200} Z" fill="{dark(top_color, 0.15)}"/>'
    if top == "coat":
        extra = (f'<path d="M{cx+4},{sh_y} L{cx+8},{hem}" stroke="{dark(top_color, 0.45)}" stroke-width="3" fill="none"/>'
                 + "".join(f'<circle cx="{cx+16}" cy="{sh_y + 30 + i*30}" r="5" fill="{accent}"/>' for i in range(3)))
    if top == "dress":
        extra = f'<path d="M{cx-200},{hip_y-14} H{cx+200} V{hip_y-4} H{cx-200} Z" fill="{accent}"/>'
    if top == "overalls":
        extra = f'<path d="M{cx-sw*0.56},{sh_y+38} H{cx+sw*0.56} V{hem+4} H{cx-sw*0.56} Z" fill="{bottom_color}"/>'
    if top == "overalls":
        for sx in (-1, 1):
            extra += f'<path d="M{cx+sx*sw*0.56},{sh_y+42} L{cx+sx*(sw-10)},{sh_y-2}" stroke="{bottom_color}" stroke-width="9"/>'
            extra += f'<circle cx="{cx+sx*sw*0.44}" cy="{sh_y+44}" r="4.5" fill="#f2c65a"/>'
    if back:
        extra = extra if top == "sweater" else ""
        if top == "overalls":
            for sx in (-1, 1):
                extra += f'<path d="M{cx},{sh_y+60} L{cx+sx*(sw-10)},{sh_y-2}" stroke="{bottom_color}" stroke-width="9"/>'
            extra += f'<path d="M{cx-sw*0.6},{hip_y-20} H{cx+sw*0.6} V{hem+4} H{cx-sw*0.6} Z" fill="{bottom_color}"/>'
    if belly_color and not back:
        extra += f'<path d="{E(cx, (sh_y+hem)/2 + 10, sw*0.6, (hem-sh_y)*0.38)}" fill="{belly_color}"/>'
    p.shape(d, top_color, shade=f"M{cx+sw*0.45},{sh_y-10} C{cx+sw*0.7},{sh_y+60} {cx+sw*0.8},{hem-40} {cx+sw*0.6},{hem+10} H{cx+200} V{sh_y-10} Z",
            sfill=dark(top_color), extra=extra)
    if back:
        draw_tail()
    if top in ("sweater", "tee", "dress", "overalls") and not back:
        p.shape(f"M{cx-20},{sh_y+1} Q{cx},{sh_y+16} {cx+20},{sh_y+1} Z", accent if top != "tee" else dark(top_color, 0.1), lw=3)
    if scarf and back:
        p.shape(f"M{cx-sw+4},{sh_y-4} Q{cx},{sh_y+16} {cx+sw-4},{sh_y-4} Q{cx},{sh_y-14} {cx-sw+4},{sh_y-4} Z", scarf, sfill=dark(scarf))
    if scarf and not back:
        p.shape(f"M{cx-sw+4},{sh_y-4} Q{cx},{sh_y+22} {cx+sw-4},{sh_y-4} Q{cx},{sh_y-14} {cx-sw+4},{sh_y-4} Z", scarf,
                shade=f"M{cx+10},{sh_y-20} h60 v40 h-60 Z", sfill=dark(scarf))
        p.shape(f"M{cx-sw*0.5},{sh_y+6} L{cx-sw*0.56},{sh_y+70} L{cx-sw*0.2},{sh_y+72} L{cx-sw*0.18},{sh_y+10} Z", scarf,
                sfill=dark(scarf))

    # ---------------- head
    if kind == "robot":
        ears(p, "none", skin, tf)
    else:
        ears(p, ear, skin, tf)
    if horns:
        for s in (-1, 1):
            p.shape(f"M{s*40},-84 C{s*50},-130 {s*80},-150 {s*96},-150 C{s*84},-130 {s*76},-110 {s*72},-74 Z", horns, tf=tf)
    if antennae:
        for s in (-1, 1):
            p.stroke(f"M{s*30},-86 Q{s*40},-140 {s*60},-160", w=4, tf=tf)
            p.shape(E(s * 62, -164, 12, 12), antennae, tf=tf)

    face = {
        "person": "M-100,0 C-100,-62 -54,-100 0,-100 C54,-100 100,-62 100,0 C100,58 58,96 0,96 C-58,96 -100,58 -100,0 Z",
        "critter": "M-100,4 C-100,-62 -54,-100 0,-100 C54,-100 100,-62 100,4 C100,60 58,94 0,94 C-58,94 -100,60 -100,4 Z",
        "alien": "M-104,-10 C-104,-80 -52,-110 0,-110 C52,-110 104,-80 104,-10 C104,50 50,92 0,96 C-50,92 -104,50 -104,-10 Z",
        "dino": "M-96,-20 C-96,-80 -50,-104 0,-104 C50,-104 96,-80 96,-20 C110,30 104,90 0,94 C-104,90 -110,30 -96,-20 Z",
        "robot": "M-92,-80 Q-92,-96 -76,-96 L76,-96 Q92,-96 92,-80 L92,70 Q92,90 72,90 L-72,90 Q-92,90 -92,70 Z",
    }[kind]
    shade = "M40,-120 C110,-60 110,60 50,120 L160,120 L160,-120 Z"
    fx = ""
    if kind == "dino":
        fx = "".join(f'<path d="{E(x, y, r, r*0.8)}" fill="{spots or dark(skin, 0.25)}" transform="{tf}"/>'
                     for x, y, r in ((-60, -60, 12), (-34, -78, 8), (70, -50, 10), (52, -76, 7)))
    if kind == "critter" and not back:
        fx = f'<path d="{E(0, 46, 46, 34)}" fill="{light(skin, 0.55)}" transform="{tf}"/>'
    p.shape(face, skin, tf=tf, shade=shade, sfill=dark(skin, 0.14), extra=fx)
    if kind == "robot":
        p.shape("M-70,-60 L70,-60 Q80,-60 80,-50 L80,62 Q80,72 70,72 L-70,72 Q-80,72 -80,62 L-80,-50 Q-80,-60 -70,-60 Z",
                "#1d2c3a", tf=tf, lw=3)
        p.stroke("M0,-96 L0,-140", w=4, tf=tf)
        p.shape(E(0, -146, 10, 10), "#f2c65a", tf=tf)
        for bx in (-84, 84):
            p.shape(E(bx, 0, 5, 5), dark(skin, 0.3), tf=tf, lw=2)
    if kind == "dino":
        for i, x in enumerate((-36, -12, 12, 36)):
            p.shape(f"M{x-12},-98 L{x},{-128 - (6 if i in (1, 2) else 0)} L{x+12},-98 Z", spots or dark(skin, 0.3), tf=tf, lw=3)
        p.blob(E(-12, 36, 4, 3), dark(skin, 0.45), tf=tf); p.blob(E(12, 36, 4, 3), dark(skin, 0.45), tf=tf)

    if back:
        if kind == "robot":
            for i in range(4):
                p.stroke(f"M-50,{-40 + i*24} L50,{-40 + i*24}", color=dark(skin, 0.35), w=4, tf=tf)
        elif kind == "dino":
            for i in range(4):
                p.shape(f"M-12,{-80 + i*40} L0,{-104 + i*40} L12,{-80 + i*40} Z", spots or dark(skin, 0.3), tf=tf, lw=3)
        cover = {
            "short": "M-102,40 C-108,-80 -54,-114 0,-114 C54,-114 108,-80 102,40 Q60,74 0,68 Q-60,74 -102,40 Z",
            "bun": "M-102,40 C-108,-80 -54,-114 0,-114 C54,-114 108,-80 102,40 Q60,74 0,68 Q-60,74 -102,40 Z",
            "braids": "M-102,40 C-108,-80 -54,-114 0,-114 C54,-114 108,-80 102,40 Q60,74 0,68 Q-60,74 -102,40 Z",
            "bob": HAIR_BACK["bob"], "long": HAIR_BACK["long"], "curly": HAIR_BACK["curly"],
            "mohawk": "M-22,-150 C-10,-160 10,-160 22,-150 L20,60 Q0,70 -20,60 Z",
        }.get(hair) if kind not in ("robot",) else None
        if hair == "bun" and kind != "robot":
            p.shape(E(0, -128, 44, 40), hair_color, tf=tf, sfill=dark(hair_color))
        if cover:
            p.shape(cover, hair_color, tf=tf, shade="M30,-200 L200,-200 L200,260 L60,260 Z", sfill=dark(hair_color),
                    extra=f'<path d="M-70,-86 C-40,-112 20,-118 50,-104 C10,-100 -40,-88 -60,-62 Z" fill="{light(hair_color, 0.16)}" opacity=".7" transform="{tf}"/>')
        if hair == "braids" and kind != "robot":
            for sd in (-1, 1):
                bx = cx + sd * R * hw * 0.5
                for i in range(5):
                    p.shape(E(bx, hy + R * 0.5 + i * R * 0.26, R * 0.15, R * 0.15), hair_color, lw=3)
        if horns:
            for sd in (-1, 1):
                p.shape(f"M{sd*40},-84 C{sd*50},-130 {sd*80},-150 {sd*96},-150 C{sd*84},-130 {sd*76},-110 {sd*72},-74 Z", horns, tf=tf)
        if antennae:
            for sd in (-1, 1):
                p.stroke(f"M{sd*30},-86 Q{sd*40},-140 {sd*60},-160", w=4, tf=tf)
                p.shape(E(sd * 62, -164, 12, 12), antennae, tf=tf)
        p.add('</g>')
        return p.svg()

    # face features
    if kind == "robot":
        eyes(p, "screen_shut" if pose == "lie" else "screen", tf); mouth(p, "screen", tf)
    else:
        if blush:
            for s in (-1, 1):
                p.blob(E(s * 62, 40, 18, 10), "#ef8f7e", tf=tf, op=0.45)
        if freckles:
            for x, y in ((-64, 30), (-54, 38), (-70, 40), (64, 30), (54, 38), (70, 40)):
                p.blob(E(x, y, 2.6, 2.6), dark(skin, 0.4), tf=tf, op=0.8)
        eyes(p, eyes_style, tf)
        if kind == "critter":
            p.shape("M-12,26 Q0,20 12,26 Q4,40 0,40 Q-4,40 -12,26 Z", "#3a2a2a", tf=tf, lw=2)
        elif nose:
            p.stroke("M2,24 Q8,34 0,36", color=dark(skin, 0.45), w=3, tf=tf)
        mouth(p, mouth_style, tf)
    if beard:
        p.shape("M-92,10 C-90,70 -50,112 0,114 C50,112 90,70 92,10 C80,40 60,56 36,50 Q0,40 -36,50 C-60,56 -80,40 -92,10 Z",
                beard, tf=tf, shade="M30,0 L140,0 L140,140 L20,140 Z", sfill=dark(beard))
        p.stroke("M-12,46 Q0,54 12,46", w=3.5, tf=tf)
    # front hair
    if HAIR_FRONT.get(hair) and kind != "robot":
        p.shape(HAIR_FRONT[hair], hair_color, tf=tf, shade="M40,-180 C110,-120 120,-40 110,40 L200,40 L200,-180 Z",
                sfill=dark(hair_color),
                extra=f'<path d="M-70,-86 C-40,-112 20,-118 50,-104 C10,-100 -40,-88 -60,-62 Z" fill="{light(hair_color, 0.16)}" opacity=".7" transform="{tf}"/>')
    if glasses:
        for s in (-1, 1):
            p.add(f'<path d="{E(s*38, 12, 24, 22)}" fill="#ffffff" opacity=".18" transform="{tf}"/>')
            p.stroke(E(s * 38, 12, 24, 22), color=glasses, w=3.5, tf=tf)
        p.stroke("M-14,8 Q0,2 14,8", color=glasses, w=3.5, tf=tf)
    p.add('</g>')
    out = p.svg()
    if crop == "head":
        top = hy - R * 2.05; size = R * 3.4
        out = out.replace(f'viewBox="0 0 {W} {H}" width="{W}" height="{H}"',
                          f'viewBox="{cx-size/2:.1f} {top:.1f} {size:.1f} {size:.1f}" width="160" height="160"')
    return out
