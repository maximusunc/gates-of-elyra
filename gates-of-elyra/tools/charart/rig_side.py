"""The rig in profile, facing right, with a walking stride. Same parameters as rig.person."""
import math
import rig
from rig import Pic, E, dark, light, S, HAIR_BACK

FACE = {
 "person": "M-96,0 C-96,-62 -50,-100 6,-100 C60,-100 96,-64 98,-10 C99,4 106,14 108,24 C110,30 104,34 98,34 C94,62 66,94 10,94 C-50,94 -96,58 -96,0 Z",
 "alien": "M-100,-10 C-100,-80 -50,-112 6,-112 C64,-112 102,-74 102,-10 C102,50 66,94 10,96 C-50,94 -100,50 -100,-10 Z",
 "critter": "M-96,0 C-96,-62 -50,-100 6,-100 C56,-100 90,-64 94,-10 C104,8 128,16 132,34 C136,56 112,66 90,62 C72,88 40,94 4,94 C-50,94 -96,58 -96,0 Z",
 "dino": "M-92,-10 C-92,-84 -30,-108 24,-102 C76,-96 116,-52 132,4 C140,40 124,74 80,82 C30,92 -92,84 -92,-10 Z",
 "robot": "M-90,-80 Q-90,-96 -74,-96 L74,-96 Q92,-96 92,-80 L92,70 Q92,90 72,90 L-72,90 Q-90,90 -90,70 Z",
}
HAIR_SIDE = {
 "short": "M-102,30 C-112,-70 -50,-116 12,-114 C68,-112 104,-72 100,-22 Q88,-36 74,-28 Q66,-52 42,-52 Q30,-30 10,-40 Q-6,-14 -28,0 Q-40,30 -54,44 Q-82,46 -102,30 Z",
 "bob": "M-108,84 C-122,-70 -50,-118 12,-116 C68,-114 106,-72 100,-20 Q88,-34 74,-26 Q66,-52 42,-50 Q30,-28 8,-38 Q-8,-12 -24,12 L-34,88 Q-72,100 -108,84 Z",
 "long": "M-112,196 C-126,-70 -50,-118 12,-116 C68,-114 106,-72 100,-20 Q88,-34 74,-26 Q66,-52 42,-50 Q30,-28 8,-38 Q-8,-12 -24,12 L-40,200 Q-78,214 -112,196 Z",
 "bun": "M-102,30 C-112,-70 -50,-114 12,-112 C68,-110 102,-72 98,-24 C80,-50 50,-64 16,-62 Q-10,-40 -30,0 Q-44,30 -56,44 Q-84,46 -102,30 Z",
 "braids": "M-102,30 C-112,-70 -50,-114 12,-112 C68,-110 102,-72 98,-24 C80,-50 50,-64 16,-62 Q-10,-40 -30,0 Q-44,30 -56,44 Q-84,46 -102,30 Z",
 "curly": None,
 "mohawk": "M-90,-30 C-80,-120 -10,-150 50,-130 C80,-120 96,-100 100,-80 C70,-104 20,-110 -20,-96 C-50,-84 -76,-60 -90,-30 Z",
}

def _curly_side():
    pts = []; n = 13
    for i in range(n):
        a0 = math.pi * 2 * i / n; a1 = math.pi * 2 * (i + 1) / n
        r = 122; cxh, cyh = -26, -20
        if i == 0: pts.append(f"M{cxh + math.cos(a0)*r:.1f},{cyh + math.sin(a0)*r*0.92:.1f}")
        mx, my = cxh + math.cos((a0+a1)/2)*(r+24), cyh + math.sin((a0+a1)/2)*(r+24)*0.92
        pts.append(f"Q{mx:.1f},{my:.1f} {cxh + math.cos(a1)*r:.1f},{cyh + math.sin(a1)*r*0.92:.1f}")
    return " ".join(pts) + " Z"

def side(
    height=1.0, build=1.0, head=1.0, belly=0.0, legs_len=1.0,
    kind="person", skin="#eec3a1", head_shape="round",
    eyes_style="round", mouth_style="smile", nose=False, blush=True, freckles=False,
    ear="round", hair="bob", hair_color="#7a4a2e", beard=False, glasses=None,
    horns=None, antennae=False, tail=None, spots=None,
    top="sweater", top_color="#c9603d", bottom="trousers", bottom_color="#4f6a8a",
    shoes="#6b4630", accent="#f4e6cc", scarf=None, belly_color=None,
    W=340, H=580, phase=0.0, pose=None, **_):
    """pose: None (standing or walking), "sit" (on a seat: the thigh straight out, the shin
    down) or "lie" (on your back, eyes shut: this view given a quarter turn, so you lie across
    the screen in profile, face and toes to the sky, head to the left, on a 580 x 580 canvas)."""
    head *= S.get("headk", 1.0); height *= S.get("hk", 1.0)
    eyes_style = S.get("eyes", {}).get(eyes_style, eyes_style)
    if pose:
        phase = 0.0
    if pose == "lie":
        eyes_style = S.get("eyes", {}).get("shut", "shut")
    p = Pic(H if pose == "lie" else W, H)
    cx, G = W / 2 + 2, H - 40
    R = 74 * head
    shoe_h = 16
    leg = 96 * height * legs_len
    torso = 112 * height
    sw = 46 * build
    d = sw * 0.62
    hip_y = G - shoe_h - leg
    sh_y = hip_y - torso
    hy = sh_y - R * 0.82
    hw = {"round": 1.0, "wide": 1.12, "oval": 0.9, "square": 1.04}[head_shape]
    tf = f"translate({cx + R*0.08},{hy}) scale({R/100*hw},{R/100})"
    a = 26 * math.sin(2 * math.pi * phase)
    drop = (leg + shoe_h) * (1 - math.cos(math.radians(abs(a))))
    sd = leg * rig.SIT_DROP if pose == "sit" else 0   # sitting lowers everything but the legs
    tG = G - sd
    if pose == "lie":   # a quarter turn about the middle of a square canvas
        p.add(f'<g transform="rotate(-90 {H/2} {H/2}) translate({(H - W) / 2},0)">')
    else:
        p.add(f'<ellipse cx="{cx}" cy="{G+4}" rx="{d+46}" ry="11" fill="#1b2a1a" opacity=".16"/>')
    p.add(f'<g transform="translate(0,{drop + sd:.2f})">')
    lw_ = 15 * build ** 0.5 + 2
    leg_fill = bottom_color if bottom == "trousers" else skin
    arm_len = torso * 0.92
    sleeve = top in ("sweater", "coat")

    def leg_at(angle, far):
        k = 0.22 if far else 0.0
        lf = dark(leg_fill, k) if k else leg_fill
        p.add(f'<g transform="rotate({angle:.2f} {cx} {hip_y - 4})">')
        p.shape(f"M{cx-lw_},{hip_y-8} h{2*lw_} v{leg+4} h{-2*lw_} Z", lf,
                shade=f"M{cx+lw_*0.3},{hip_y-10} h{lw_*2} v{leg+20} h{-lw_*2} Z", sfill=dark(lf))
        if bottom == "shorts":
            bc = dark(bottom_color, k) if k else bottom_color
            p.shape(f"M{cx-lw_-3},{hip_y-8} h{2*lw_+6} v{leg*0.36} h{-2*lw_-6} Z", bc, sfill=dark(bc))
        sc = dark(shoes, k) if k else shoes
        top_ = hip_y - 4 + leg + 0
        p.shape(f"M{cx-lw_-2},{top_-4} Q{cx},{top_-10} {cx+lw_+2},{top_-4} L{cx+lw_+14},{top_+shoe_h-8} "
                f"Q{cx+lw_+18},{top_+shoe_h} {cx+lw_+8},{top_+shoe_h} L{cx-lw_},{top_+shoe_h} Q{cx-lw_-4},{top_+shoe_h} {cx-lw_-2},{top_+shoe_h-4} Z",
                sc, shade=f"M{cx-60},{top_+shoe_h-4} h120 v20 h-120 Z", sfill=dark(sc, 0.35))
        p.add('</g>')

    def arm_at(angle, far):
        k = 0.22 if far else 0.0
        col = top_color if sleeve else skin
        col = dark(col, k) if k else col
        p.add(f'<g transform="rotate({angle:.2f} {cx} {sh_y + 12})">')
        p.shape(f"M{cx-12},{sh_y+4} Q{cx},{sh_y-4} {cx+12},{sh_y+4} L{cx+11},{sh_y+arm_len} L{cx-11},{sh_y+arm_len} Z", col,
                shade=f"M{cx+3},{sh_y-10} h30 v{arm_len+20} h-30 Z", sfill=dark(col))
        if not sleeve:
            tc = dark(top_color, k) if k else top_color
            p.shape(f"M{cx-13},{sh_y+4} Q{cx},{sh_y-6} {cx+13},{sh_y+4} L{cx+13},{sh_y+arm_len*0.36} L{cx-13},{sh_y+arm_len*0.36} Z", tc, sfill=dark(tc))
        sk = dark(skin, k) if k else skin
        p.shape(E(cx + 1, sh_y + arm_len + 7, 12, 12), sk)
        p.add('</g>')

    # behind: far arm, tail, long hair, far leg
    arm_at(a * 0.8, True)
    if tail == "dino":
        p.shape(f"M{cx-d+6},{hip_y-40} C{cx-d-50},{hip_y-30} {cx-d-90},{hip_y+30} {cx-d-120},{tG-8} "
                f"C{cx-d-80},{tG-12} {cx-d-30},{hip_y+40} {cx-d+10},{hip_y+10} Z", skin, sfill=dark(skin, 0.2),
                shade=f"M{cx-200},{hip_y+20} H{cx} V{tG+20} H{cx-200} Z")
        for i in range(4):
            tx, ty = cx - d - 20 - i * 24, hip_y - 26 + i * 26
            p.shape(f"M{tx},{ty} l-12,-14 l-4,18 Z", spots or dark(skin, 0.3), lw=2.5)
    elif tail == "fluffy":
        p.shape(f"M{cx-d+8},{hip_y-10} C{cx-d-60},{hip_y-30} {cx-d-80},{hip_y-120} {cx-d-30},{hip_y-150} "
                f"C{cx-d-50},{hip_y-90} {cx-d-10},{hip_y-40} {cx-d+14},{hip_y+14} Z", skin,
                extra=f'<path d="{E(cx-d-34, hip_y-138, 22, 20)}" fill="{light(skin, 0.6)}"/>')
    elif tail == "stub":
        p.shape(E(cx - d - 6, hip_y - 6, 16, 14), light(skin, 0.3))
    if hair == "long" and kind != "robot":
        pass
    def sit_leg(far):
        k = 0.22 if far else 0.0
        ox = -8 if far else 0
        lf = dark(leg_fill, k) if k else leg_fill
        th = bottom_color if bottom in ("trousers", "shorts") else skin
        th = dark(th, k) if k else th
        sc = dark(shoes, k) if k else shoes
        hy = hip_y + sd
        kx = cx + leg * 0.5 + ox
        top_ = G - shoe_h - 4
        p.shape(f"M{kx-lw_},{hy} h{2*lw_} v{top_-hy} h{-2*lw_} Z", lf,
                shade=f"M{kx+lw_*0.3},{hy-10} h{lw_*2} v{leg+20} h{-lw_*2} Z", sfill=dark(lf))
        p.shape(f"M{kx-lw_-2},{top_-4} Q{kx},{top_-10} {kx+lw_+2},{top_-4} L{kx+lw_+14},{top_+shoe_h-8} "
                f"Q{kx+lw_+18},{top_+shoe_h} {kx+lw_+8},{top_+shoe_h} L{kx-lw_},{top_+shoe_h} Q{kx-lw_-4},{top_+shoe_h} {kx-lw_-2},{top_+shoe_h-4} Z",
                sc, shade=f"M{kx-60},{top_+shoe_h-4} h120 v20 h-120 Z", sfill=dark(sc, 0.35))
        p.shape(f"M{cx-lw_+ox},{hy-lw_} H{kx} Q{kx+lw_},{hy-lw_} {kx+lw_},{hy} Q{kx+lw_},{hy+lw_} {kx},{hy+lw_} H{cx-lw_+ox} Z", th,
                shade=f"M{cx-60},{hy+lw_*0.3} h200 v40 h-200 Z", sfill=dark(th))

    if pose == "sit":   # the legs stay on the ground
        p.add(f'<g transform="translate(0,{-sd:.2f})">')
        sit_leg(True)
        sit_leg(False)
        p.add('</g>')
    else:
        leg_at(-a, True)
        leg_at(a, False)

    # torso
    hem = hip_y + (leg * 0.45 if top == "coat" else leg * 0.55 if top == "dress" else 6)
    flare = 14 if top == "dress" else 5 if top == "coat" else 0
    bl = belly * 30
    td = (f"M{cx-d},{sh_y+12} Q{cx-d},{sh_y} {cx-d+14},{sh_y} L{cx+d-14},{sh_y} Q{cx+d},{sh_y} {cx+d},{sh_y+12} "
          f"C{cx+d+bl},{(sh_y+hem)/2} {cx+d+flare+bl*0.5},{hem-30} {cx+d+flare},{hem-6} Q{cx+d+flare},{hem} {cx+d+flare-10},{hem} "
          f"L{cx-d-flare+10},{hem} Q{cx-d-flare},{hem} {cx-d-flare},{hem-6} C{cx-d-flare},{hem-40} {cx-d},{(sh_y+hem)/2} {cx-d},{sh_y+12} Z")
    extra = ""
    if top == "sweater":
        extra = f'<path d="M{cx-200},{hem-14} H{cx+200} V{hem+4} H{cx-200} Z" fill="{dark(top_color, 0.15)}"/>'
    if top == "coat":
        extra = "".join(f'<circle cx="{cx+d-8+bl*0.3}" cy="{sh_y + 30 + i*30}" r="5" fill="{accent}"/>' for i in range(3))
    if top == "dress":
        extra = f'<path d="M{cx-200},{hip_y-14} H{cx+200} V{hip_y-4} H{cx-200} Z" fill="{accent}"/>'
    if top == "overalls":
        extra = (f'<path d="M{cx-d-20},{hip_y-24} H{cx+d+40} V{hem+4} H{cx-d-20} Z M{cx+d*0.1},{sh_y+38} H{cx+d+30} V{hip_y} H{cx+d*0.1} Z" fill="{bottom_color}"/>'
                 f'<path d="M{cx+d*0.2},{sh_y+40} L{cx-d*0.2},{sh_y-2}" stroke="{bottom_color}" stroke-width="9"/>')
    if belly_color:
        extra += f'<path d="{E(cx+d, (sh_y+hem)/2 + 10, d*0.5, (hem-sh_y)*0.36)}" fill="{belly_color}"/>'
    p.shape(td, top_color, shade=f"M{cx+d*0.35},{sh_y-10} C{cx+d*0.6},{sh_y+60} {cx+d*0.7},{hem-40} {cx+d*0.5},{hem+10} H{cx+200} V{sh_y-10} Z",
            sfill=dark(top_color), extra=extra)
    if scarf:
        p.shape(f"M{cx-d-2},{sh_y-6} Q{cx},{sh_y+18} {cx+d+4},{sh_y-6} Q{cx},{sh_y-16} {cx-d-2},{sh_y-6} Z", scarf, sfill=dark(scarf))
        p.shape(f"M{cx-d+2},{sh_y+2} L{cx-d-30},{sh_y+60} L{cx-d-12},{sh_y+68} L{cx-d+16},{sh_y+8} Z", scarf, sfill=dark(scarf))
    arm_at(-a * 0.8, False)

    # head
    if hair in ("long", "bob") and kind != "robot":
        pass  # drawn as part of HAIR_SIDE, which covers the back of the head
    if hair == "bun" and kind != "robot":
        p.shape(E(-56, -104, 40, 38), hair_color, tf=tf, sfill=dark(hair_color))
    if hair == "curly" and kind != "robot":
        p.shape(_curly_side(), hair_color, tf=tf, shade="M30,-200 L200,-200 L200,260 L60,260 Z", sfill=dark(hair_color))
    if antennae:
        for k_, off in ((0.25, -18), (0, 14)):
            col = dark(antennae, k_) if k_ else antennae
            p.stroke(f"M{off},-100 Q{off + 10},-150 {off + 40},-168", w=4, tf=tf)
            p.shape(E(off + 42, -172, 12, 12), col, tf=tf)
    if horns:
        p.shape("M-30,-84 C-40,-130 -80,-150 -100,-150 C-84,-130 -76,-110 -62,-74 Z", dark(horns, 0.2), tf=tf)
    fx = ""
    if kind == "critter":
        fx = f'<path d="{E(96, 40, 36, 26)}" fill="{light(skin, 0.55)}" transform="{tf}"/>'
    if kind == "dino":
        fx = "".join(f'<path d="{E(x, y, r, r*0.8)}" fill="{spots or dark(skin, 0.25)}" transform="{tf}"/>'
                     for x, y, r in ((-50, -50, 12), (-20, -76, 8), (-60, 20, 10)))
    if kind == "dino":
        for i, (x, y) in enumerate(((-70, -60), (-46, -86), (-14, -100), (20, -102))):
            p.shape(f"M{x-12},{y+8} L{x - 6},{y - 26} L{x+12},{y+2} Z", spots or dark(skin, 0.3), tf=tf, lw=3)
    p.shape(FACE[kind], skin, tf=tf, shade="M-120,40 C-80,100 40,110 140,80 L140,140 L-140,140 Z", sfill=dark(skin, 0.14), extra=fx)
    if horns:
        p.shape("M-10,-90 C-14,-136 -50,-160 -74,-160 C-58,-140 -46,-116 -40,-80 Z", horns, tf=tf)
    def draw_ears():
        if kind != "robot":
            if ear == "round":
                p.shape(E(-16, 14, 16, 22), skin, tf=tf); p.blob(E(-16, 16, 7, 11), dark(skin, 0.2), tf=tf)
            elif ear == "pointy":
                p.shape("M-6,-4 L-92,-56 L-24,38 Z", skin, tf=tf); p.blob("M-16,4 L-72,-38 L-26,26 Z", dark(skin, 0.2), tf=tf)
            elif ear == "cat":
                p.shape("M-40,-80 L-30,-150 L20,-96 Z", skin, tf=tf); p.blob("M-30,-90 L-26,-130 L4,-98 Z", "#f2a6a0", tf=tf)
            elif ear == "bear":
                p.shape(E(-36, -82, 30, 28), skin, tf=tf); p.blob(E(-34, -80, 14, 13), dark(skin, 0.25), tf=tf)
            elif ear == "floppy":
                p.shape("M-20,-86 C-70,-86 -80,30 -60,80 C-44,96 -24,60 -26,0 Z", dark(skin, 0.12), tf=tf)
    if ear == 'round': draw_ears()
    # face
    if kind == "robot":
        p.shape("M30,-62 L84,-62 L84,64 L30,64 Z", "#1d2c3a", tf=tf, lw=3)
        if pose == "lie":
            p.stroke("M56,4 L72,4", color="#7ff0e0", w=4, tf=tf)
        else:
            p.blob(E(64, 2, 9, 12), "#7ff0e0", tf=tf)
        p.stroke("M54,40 Q64,48 74,40", color="#7ff0e0", w=4, tf=tf)
        for i in range(3):
            p.stroke(f"M-60,{-30 + i*22} L-10,{-30 + i*22}", color=dark(skin, 0.35), w=4, tf=tf)
        p.blob("M-13,-94 h6 v-48 h-6 Z", "#2f2417", tf=tf)
        p.shape(E(-10, -146, 10, 10), "#f2c65a", tf=tf)
    else:
        ex, ey = (56, 6) if kind != "dino" else (60, -14)
        if blush:
            p.blob(E(ex - 4, 40, 16, 9), "#ef8f7e", tf=tf, op=0.45)
        if freckles:
            for x, y in ((ex - 12, 30), (ex - 2, 38), (ex - 16, 40)):
                p.blob(E(x, y, 2.6, 2.6), dark(skin, 0.4), tf=tf, op=0.8)
        st = eyes_style
        if st == "round":
            p.blob(E(ex, ey + 8, 9, 16), "#2a2030", tf=tf); p.blob(E(ex + 3, ey + 1, 4, 5), "#fff", tf=tf)
            p.stroke(f"M{ex-10},{ey-4} Q{ex+2},{ey-12} {ex+12},{ey-4}", w=4, tf=tf)
        elif st == "dot":
            p.blob(E(ex, ey + 10, 6, 9), "#2a2030", tf=tf); p.blob(E(ex + 2, ey + 6, 2.4, 3), "#fff", tf=tf)
        elif st == "calm":
            p.blob(E(ex, ey + 10, 4.5, 7), "#2a2030", tf=tf); p.stroke(f"M{ex-8},{ey} Q{ex},{ey-5} {ex+8},{ey}", w=3, tf=tf)
        elif st == "happy":
            p.stroke(f"M{ex-9},{ey+12} Q{ex},{ey+2} {ex+9},{ey+12}", w=4.5, tf=tf)
        elif st == "big":
            p.blob(f"M{ex-14},{ey} C{ex-14},{ey-26} {ex+20},{ey-30} {ex+22},{ey-4} C{ex+24},{ey+20} {ex},{ey+34} {ex-8},{ey+26} C{ex-14},{ey+20} {ex-14},{ey+10} {ex-14},{ey} Z", "#2a2030", tf=tf)
            p.blob(E(ex + 6, ey - 8, 6, 6), "#fff", tf=tf)
        elif st == "comic":
            p.shape(E(ex, ey + 6, 12, 19), "#fff", tf=tf, lw=3); p.blob(E(ex + 4, ey + 10, 7, 11), "#2a2030", tf=tf)
        elif st == "pixel":
            p.blob(f"M{ex-6},{ey-4} h14 v32 h-14 Z", "#2a2030", tf=tf); p.blob(f"M{ex+1},{ey-4} h7 v10 h-7 Z", "#fff", tf=tf)
        elif st == "pixel_shut":
            p.blob(f"M{ex-6},{ey+6} h14 v12 h-14 Z", "#2a2030", tf=tf)
        elif st == "shut":
            p.stroke(f"M{ex-9},{ey+8} Q{ex},{ey+15} {ex+9},{ey+8}", w=4, tf=tf)
        if kind == "critter":
            p.shape("M118,22 Q132,24 134,34 Q126,40 118,36 Z", "#3a2a2a", tf=tf, lw=2)
            p.stroke("M110,52 Q118,58 124,52", w=3.5, tf=tf)
        elif kind == "dino":
            p.blob(E(122, 6, 4, 3), dark(skin, 0.45), tf=tf)
            p.stroke("M70,50 Q100,58 126,40", w=3.5, tf=tf)
            if mouth_style == "fang":
                p.shape("M100,54 L104,64 L108,53 Z", "#fff", tf=tf, lw=2)
        else:
            mx = 78
            if mouth_style == "open":
                p.shape(f"M{mx-8},48 Q{mx+4},48 {mx+12},46 Q{mx+8},64 {mx},62 Q{mx-6},60 {mx-8},48 Z", "#8a3a3a", tf=tf, lw=3)
            elif mouth_style == "flat":
                p.stroke(f"M{mx-6},52 L{mx+8},52", w=3.5, tf=tf)
            else:
                p.stroke(f"M{mx-8},50 Q{mx},58 {mx+10},48", w=3.5, tf=tf)
                if mouth_style == "fang":
                    p.shape(f"M{mx},53 L{mx+3},62 L{mx+6},52 Z", "#fff", tf=tf, lw=2)
    if beard:
        p.shape("M-24,16 C-10,70 30,106 70,98 C98,92 106,62 102,40 C88,52 72,56 58,50 Q20,42 -24,16 Z", beard, tf=tf, sfill=dark(beard))
        p.stroke("M70,50 Q78,56 88,48", w=3.5, tf=tf)
    if HAIR_SIDE.get(hair) and kind != "robot":
        p.shape(HAIR_SIDE[hair], hair_color, tf=tf, shade="M-200,20 C-60,60 40,80 200,60 L200,260 L-200,260 Z", sfill=dark(hair_color),
                extra=f'<path d="M-40,-96 C0,-114 50,-110 70,-96 C30,-96 -10,-88 -30,-70 Z" fill="{light(hair_color, 0.16)}" opacity=".7" transform="{tf}"/>')
        if hair == "short" and ear == "round" and kind == "person":
            p.shape(E(-16, 14, 16, 22), skin, tf=tf); p.blob(E(-16, 16, 7, 11), dark(skin, 0.2), tf=tf)
    if hair == "braids" and kind != "robot":
        for i in range(5):
            p.shape(E(-50 - i * 3, 40 + i * 30, 15, 16), hair_color, tf=tf, lw=3)
    if ear != 'round': draw_ears()
    if glasses:
        p.add(f'<path d="{E(58, 12, 16, 20)}" fill="#ffffff" opacity=".18" transform="{tf}"/>')
        p.stroke(E(58, 12, 16, 20), color=glasses, w=3.5, tf=tf)
        p.stroke("M42,8 L-14,4", color=glasses, w=3.5, tf=tf)
    p.add('</g>')
    if pose == "lie":
        p.add('</g>')
    return p.svg()
