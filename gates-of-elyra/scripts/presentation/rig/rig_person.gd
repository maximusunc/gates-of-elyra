class_name RigPerson
extends RefCounted
## The character rig: one parametric body drawn from a LOOK (sliders, kind, features,
## clothes and colours, a Dictionary) in a STYLE. front() draws the front or back view,
## side() the profile facing right; both return a RigCanvas, the shapes in drawing order,
## which RigPainter turns into pixels.
##
## This is the rig's only definition (a Python design tool came first and is retired). Shapes
## that move with the sliders are built as numbers here; fixed head-space shapes come from
## data/rig/parts.json, the styles from data/rig/styles.json. Look at changes with
## tests/shot_rig.gd, which draws the sample cast (data/rig/cast.json) in every pose.
##
## A POSE: "" (standing, or walking at a phase 0..1), "sit" (on a seat: the upper body lowered,
## the legs their own drawing) or "lie" (on your back, eyes shut: side() lies across the screen
## on a 580 x 580 canvas, head to the left; front() is the upright view for lying along it) or "hold"
## (standing, both hands up holding something out: a fishing rod while the line is out; anchors()' grip).
##
## Colours are hex strings. An empty string means "none" for the optional features
## (beard, glasses, horns, antennae, tail, spots, scarf, belly_color).

const DEFAULTS := {
	"height": 1.0, "build": 1.0, "head": 1.0, "belly": 0.0, "legs_len": 1.0,
	"kind": "person", "skin": "#eec3a1", "head_shape": "round",
	"eyes_style": "round", "mouth_style": "smile", "nose": false, "blush": true, "freckles": false,
	"ear": "round", "hair": "bob", "hair_color": "#7a4a2e", "beard": "", "glasses": "",
	"horns": "", "antennae": "", "tail": "", "spots": "",
	"top": "sweater", "top_color": "#c9603d", "bottom": "trousers", "bottom_color": "#4f6a8a",
	"shoes": "#6b4630", "accent": "#f4e6cc", "scarf": "", "belly_color": "",
}

const IRIS := "#2a2030"
const SCREEN := "#7ff0e0"
const NONE := Transform2D.IDENTITY


static func with_defaults(look: Dictionary) -> Dictionary:
	var o := DEFAULTS.duplicate()
	o.merge(look, true)
	return o


static func _p() -> RigPath:
	return RigPath.new()


static func _or(a: String, b: String) -> String:
	return a if a != "" else b


static func _rect(x: float, y: float, w: float, hh: float) -> RigPath:
	return _p().m(x, y).h(w).v(hh).h(-w).z()


static func _dark(c: String, t: float = 0.22) -> String:
	return RigCanvas.dark(c, t)


static func _light(c: String, t: float = 0.25) -> String:
	return RigCanvas.light(c, t)


# ================================================================== front and back

## HOLDING something out in both hands (pose "hold": a fishing rod while the line is out). From the front the
## hands meet before the chest, HOLD_GRIP_DOWN of an arm below the shoulders and HOLD_GRIP_X right of the middle;
## from the side both arms swing forward and up (degrees; negative is forward), the near one a little higher.
const HOLD_GRIP_DOWN := 0.52
const HOLD_GRIP_X := 20.0
const HOLD_NEAR_ARM := -64.0
const HOLD_FAR_ARM := -54.0

## Where things are on this look's standing front figure, in rig units ABOVE THE GROUND: the hands, the
## shoulders and the top of the head; and `sit`, how far sitting lowers all but the legs. The same arithmetic as
## front(), done alone so held items (a rod, a lantern, an axe) find the hand without building any shapes.
static func anchors(look: Dictionary, style_name: String = "soft") -> Dictionary:
	var st := RigParts.style(style_name)
	var o := with_defaults(look)
	var height: float = float(o.height) * float(st.get("hk", 1.0))
	var r := 74.0 * float(o.head) * float(st.get("headk", 1.0))
	var leg := 96.0 * height * float(o.legs_len)
	var torso := 112.0 * height
	var shoulder := 16.0 + leg + torso
	var arm_len := torso * 0.92
	var reach := arm_len - 5.0   # the side arm's pivot to its hand
	return {
		"hand": shoulder - torso * 0.92 - 8.0,
		"shoulder": shoulder,
		"top": shoulder + r * 1.82,
		"sit": leg * RigParts.sit_drop(),
		# HOLDING (pose "hold"): where the hands meet on the grip. From the front, up before the chest and off
		# to the right; from the side, out in front of you.
		"grip": shoulder - arm_len * HOLD_GRIP_DOWN,
		"grip_x": HOLD_GRIP_X,
		"grip_side": shoulder - 12.0 - reach * cos(deg_to_rad(HOLD_NEAR_ARM)),
		"grip_fwd": 2.0 + reach * sin(deg_to_rad(-HOLD_NEAR_ARM)),
	}


static func front(look: Dictionary, style_name: String = "soft", phase: float = -1.0, back: bool = false,
		pose: String = "") -> RigCanvas:
	var st := RigParts.style(style_name)
	var o := with_defaults(look)
	var p := RigCanvas.new(st, 300.0, 580.0)

	var height: float = float(o.height) * float(st.get("hk", 1.0))
	var head: float = float(o.head) * float(st.get("headk", 1.0))
	var eyes_map: Dictionary = st.get("eyes", {})
	var eyes_style: String = eyes_map.get(o.eyes_style, o.eyes_style)
	var nose: bool = o.nose or st.get("nose", false)
	var build: float = o.build
	var belly: float = o.belly
	var kind: String = o.kind
	var skin: String = o.skin
	var hair: String = o.hair
	var hair_color: String = o.hair_color
	var top: String = o.top
	var top_color: String = o.top_color
	var bottom: String = o.bottom
	var bottom_color: String = o.bottom_color
	var shoes: String = o.shoes
	var accent: String = o.accent
	var spots: String = o.spots
	var horns: String = o.horns
	var antennae: String = o.antennae
	var scarf: String = o.scarf
	var belly_color: String = o.belly_color
	var tail: String = o.tail

	var cx := p.w / 2.0
	var G := p.h - 40.0
	var R := 74.0 * head
	var shoe_h := 16.0
	var leg := 96.0 * height * float(o.legs_len)
	var torso := 112.0 * height
	var sw := 46.0 * build              # half shoulder width
	var hip := sw + 6.0 + belly * 20.0
	var hip_y := G - shoe_h - leg
	var sh_y := hip_y - torso
	var hy := sh_y - R * 0.82
	var hw := RigParts.head_width(o.head_shape)
	var tf := Transform2D(0.0, Vector2(R / 100.0 * hw, R / 100.0), 0.0, Vector2(cx, hy))
	if pose != "":
		phase = -1.0
	var drop := leg * RigParts.sit_drop() if pose == "sit" else 0.0   # sitting lowers all but the legs
	if pose == "lie":
		eyes_style = eyes_map.get("shut", "shut")
	var tG := G - drop   # a tail that reaches the ground still does

	# the walk: each foot lifts in turn, the arms swing, the body bobs
	var lifts := [0.0, 0.0]   # [left (s = -1), right (s = 1)]
	var swing := 0.0
	var bob := 0.0
	if phase >= 0.0:
		var sn := sin(TAU * phase)
		lifts = [maxf(0.0, sn) * 12.0 * height, maxf(0.0, -sn) * 12.0 * height]
		swing = sn * 7.0
		bob = absf(cos(TAU * phase)) * 5.0
	if back:   # seen from behind, the left and right swap
		lifts = [lifts[1], lifts[0]]
	p.push(Transform2D(0.0, Vector2(0.0, drop - bob)))

	# tail behind everything (in front, from behind)
	if not back:
		_front_tail(p, tail, skin, spots, cx, hip, hip_y, tG, back)

	# back hair (behind the body for long hair)
	if RigParts.has("front", "hair_back", hair) and kind != "robot" and not back:
		p.shape(RigParts.path("front", "hair_back", hair), hair_color,
				RigParts.path("front", "hair_back_shade"), _dark(hair_color), true, 3.5, [], tf)
	if hair == "braids" and not back:
		for s in [-1.0, 1.0]:
			var bx: float = cx + s * R * hw * 0.86
			for i in 5:
				p.shape(RigPath.oval(bx, hy + R * 0.3 + i * R * 0.28, R * 0.15, R * 0.16), hair_color, null, "", true, 3.0)
			p.shape(RigPath.oval(bx, hy + R * 0.3 + 5 * R * 0.28, R * 0.08, R * 0.08), accent, null, "", true, 2.5)

	# legs
	var lw_ := 15.0 * sqrt(build) + 2.0
	var leg_fill := bottom_color if bottom == "trousers" else skin
	if pose == "sit":
		p.push(Transform2D(0.0, Vector2(0.0, -drop)))   # the legs stay on the ground
		_sit_legs_front(p, cx, G, hip, hip_y + drop, lw_, shoe_h, leg_fill,
				bottom_color if bottom in ["trousers", "shorts"] else skin, shoes, back)
		p.pop()
	for i in (2 if pose != "sit" else 0):
		var s := -1.0 if i == 0 else 1.0
		var lift: float = lifts[i]
		var g := G - lift
		var lx := cx + s * (hip * 0.46)
		p.shape(_rect(lx - lw_, hip_y - 6.0, 2.0 * lw_, leg - lift), leg_fill,
				_rect(lx + lw_ * 0.3, hip_y - 10.0, lw_ * 2.0, leg + 20.0), _dark(leg_fill))
		if bottom == "shorts":
			p.shape(_rect(lx - lw_ - 3.0, hip_y - 6.0, 2.0 * lw_ + 6.0, leg * 0.34), bottom_color,
					_rect(lx + lw_ * 0.3, hip_y - 10.0, lw_ * 2.0, leg), _dark(bottom_color))
		# shoe, its toe turned outward
		var tr := 10.0 if s > 0.0 else 0.0
		var tl := 10.0 if s < 0.0 else 0.0
		var shoe := _p().m(lx - lw_ - 2.0, g - shoe_h - 4.0).q(lx, g - shoe_h - 10.0, lx + lw_ + 2.0, g - shoe_h - 4.0) \
				.l(lx + lw_ + 2.0 + tr, g - 4.0).q(lx + lw_ + tr, g, lx + lw_ - 6.0 + tr, g) \
				.l(lx - lw_ + 6.0 - tl, g).q(lx - lw_ - tl, g, lx - lw_ - 2.0 - tl, g - 4.0).z()
		p.shape(shoe, shoes, _p().m(lx - 60.0, g - 7.0).habs(lx + 60.0).vabs(g + 10.0).habs(lx - 60.0).z(), _dark(shoes, 0.35))

	# arms (behind the torso's edge, hanging slightly out). Holding, they're drawn after the torso, raised in
	# front of it; from behind, only the upper arms show, reaching forward past the torso.
	var arm_len := torso * 0.92
	var sleeve := top in ["sweater", "coat", "hoodie"]
	if pose == "hold":
		arm_len *= 0.5 if back else 0.0
	for s in ([] if arm_len <= 0.0 else [-1.0, 1.0]):
		var ax: float = cx + s * (sw - 4.0)
		var hx: float = cx + s * (sw + 12.0 + belly * 18.0)
		p.push(RigCanvas.rotate_about(swing * s * (-1.0 if back else 1.0), ax, sh_y + 10.0))
		var arm := _p().m(ax - s * 4.0, sh_y + 4.0) \
				.c(ax + s * 22.0, sh_y + 10.0, hx + s * 8.0, sh_y + arm_len * 0.5, hx + s * 6.0, sh_y + arm_len) \
				.l(hx - s * 14.0, sh_y + arm_len) \
				.c(hx - s * 14.0, sh_y + arm_len * 0.6, ax - s * 6.0, sh_y + arm_len * 0.3, ax - s * 18.0, sh_y + 24.0).z()
		var col := top_color if sleeve else skin
		var arm_shade := _rect(hx - 40.0, sh_y + arm_len * 0.75, 80.0, 80.0) if s < 0.0 \
				else _rect(hx - 4.0, sh_y, 60.0, arm_len + 20.0)
		p.shape(arm, col, arm_shade, _dark(col))
		if not sleeve:
			p.shape(_p().m(ax - s * 4.0, sh_y + 4.0)
					.c(ax + s * 22.0, sh_y + 10.0, hx + s * 10.0, sh_y + arm_len * 0.2, hx + s * 12.0, sh_y + arm_len * 0.36)
					.l(hx - s * 14.0, sh_y + arm_len * 0.4)
					.c(ax - s * 4.0, sh_y + arm_len * 0.2, ax - s * 8.0, sh_y + 20.0, ax - s * 18.0, sh_y + 24.0).z(),
					top_color, null, _dark(top_color))
		if pose != "hold":
			p.shape(RigPath.oval(hx - s * 4.0, sh_y + arm_len + 8.0, 13.0, 12.0), skin)
		p.pop()
	arm_len = torso * 0.92

	# torso
	var hem := hip_y + (leg * 0.45 if top == "coat" else (leg * 0.55 if top == "dress" else 6.0))
	var flare := 16.0 if top == "dress" else (6.0 if top == "coat" else 0.0)
	var bl := belly * 26.0
	var mid := (sh_y + hem) / 2.0
	var body := _p().m(cx - sw, sh_y + 10.0).q(cx - sw, sh_y, cx - sw + 16.0, sh_y).l(cx + sw - 16.0, sh_y) \
			.q(cx + sw, sh_y, cx + sw, sh_y + 10.0) \
			.c(cx + sw + bl, mid, cx + hip + flare + bl * 0.6, hem - 30.0, cx + hip + flare, hem - 6.0) \
			.q(cx + hip + flare, hem, cx + hip + flare - 12.0, hem) \
			.l(cx - hip - flare + 12.0, hem).q(cx - hip - flare, hem, cx - hip - flare, hem - 6.0) \
			.c(cx - hip - flare - bl * 0.6, hem - 30.0, cx - sw - bl, mid, cx - sw, sh_y + 10.0).z()
	var extra: Array = []
	if top == "sweater":
		extra = [RigCanvas.raw(_p().m(cx - 200.0, hem - 14.0).habs(cx + 200.0).vabs(hem + 4.0).habs(cx - 200.0).z(), _dark(top_color, 0.15))]
	if top == "coat":
		extra = [RigCanvas.raw_line(_p().m(cx + 4.0, sh_y).l(cx + 8.0, hem), _dark(top_color, 0.45), 3.0)]
		for i in 3:
			extra.append(RigCanvas.raw(RigPath.oval(cx + 16.0, sh_y + 30.0 + i * 30.0, 5.0, 5.0), accent))
	if top == "dress":
		extra = [RigCanvas.raw(_p().m(cx - 200.0, hip_y - 14.0).habs(cx + 200.0).vabs(hip_y - 4.0).habs(cx - 200.0).z(), accent)]
	if top == "overalls":
		extra = [RigCanvas.raw(_p().m(cx - sw * 0.56, sh_y + 38.0).habs(cx + sw * 0.56).vabs(hem + 4.0).habs(cx - sw * 0.56).z(), bottom_color)]
		for sx in [-1.0, 1.0]:
			extra.append(RigCanvas.raw_line(_p().m(cx + sx * sw * 0.56, sh_y + 42.0).l(cx + sx * (sw - 10.0), sh_y - 2.0), bottom_color, 9.0))
			extra.append(RigCanvas.raw(RigPath.oval(cx + sx * sw * 0.44, sh_y + 44.0, 4.5, 4.5), "#f2c65a"))
	if back:
		if top != "sweater":
			extra = []
		if top == "overalls":
			for sx in [-1.0, 1.0]:
				extra.append(RigCanvas.raw_line(_p().m(cx, sh_y + 60.0).l(cx + sx * (sw - 10.0), sh_y - 2.0), bottom_color, 9.0))
			extra.append(RigCanvas.raw(_p().m(cx - sw * 0.6, hip_y - 20.0).habs(cx + sw * 0.6).vabs(hem + 4.0).habs(cx - sw * 0.6).z(), bottom_color))
	if belly_color != "" and not back:
		extra.append(RigCanvas.raw(RigPath.oval(cx, mid + 10.0, sw * 0.6, (hem - sh_y) * 0.38), belly_color))
	p.shape(body, top_color,
			_p().m(cx + sw * 0.45, sh_y - 10.0).c(cx + sw * 0.7, sh_y + 60.0, cx + sw * 0.8, hem - 40.0, cx + sw * 0.6, hem + 10.0)
				.habs(cx + 200.0).vabs(sh_y - 10.0).z(),
			_dark(top_color), true, 3.5, extra)
	if back:
		_front_tail(p, tail, skin, spots, cx, hip, hip_y, tG, back)
	if top in ["sweater", "tee", "dress", "overalls"] and not back:
		p.shape(_p().m(cx - 20.0, sh_y + 1.0).q(cx, sh_y + 16.0, cx + 20.0, sh_y + 1.0).z(),
				accent if top != "tee" else _dark(top_color, 0.1), null, "", true, 3.0)
	if scarf != "" and back:
		p.shape(_p().m(cx - sw + 4.0, sh_y - 4.0).q(cx, sh_y + 16.0, cx + sw - 4.0, sh_y - 4.0).q(cx, sh_y - 14.0, cx - sw + 4.0, sh_y - 4.0).z(),
				scarf, null, _dark(scarf))
	if scarf != "" and not back:
		p.shape(_p().m(cx - sw + 4.0, sh_y - 4.0).q(cx, sh_y + 22.0, cx + sw - 4.0, sh_y - 4.0).q(cx, sh_y - 14.0, cx - sw + 4.0, sh_y - 4.0).z(),
				scarf, _rect(cx + 10.0, sh_y - 20.0, 60.0, 40.0), _dark(scarf))
		p.shape(_p().m(cx - sw * 0.5, sh_y + 6.0).l(cx - sw * 0.56, sh_y + 70.0).l(cx - sw * 0.2, sh_y + 72.0).l(cx - sw * 0.18, sh_y + 10.0).z(),
				scarf, null, _dark(scarf))

	if pose == "hold" and not back:
		_front_hold_arms(p, cx, sh_y, sw, arm_len, top_color if sleeve else skin, top_color, skin)

	# ---------------- head
	_ears(p, "none" if kind == "robot" else str(o.ear), skin, tf)
	if horns != "":
		_horns(p, horns, tf)
	if antennae != "":
		_antennae(p, antennae, tf)

	var fx: Array = []
	if kind == "dino":
		for e in [[-60.0, -60.0, 12.0], [-34.0, -78.0, 8.0], [70.0, -50.0, 10.0], [52.0, -76.0, 7.0]]:
			fx.append(RigCanvas.raw(RigPath.oval(e[0], e[1], e[2], e[2] * 0.8), _or(spots, _dark(skin, 0.25)), tf))
	if kind == "critter" and not back:
		fx = [RigCanvas.raw(RigPath.oval(0.0, 46.0, 46.0, 34.0), _light(skin, 0.55), tf)]
	p.shape(RigParts.path("front", "face", kind), skin, RigParts.path("front", "face_shade"), _dark(skin, 0.14), true, 3.5, fx, tf)
	if kind == "robot":
		p.shape(RigParts.path("front", "robot_screen"), "#1d2c3a", null, "", true, 3.0, [], tf)
		p.stroke(_p().m(0.0, -96.0).l(0.0, -140.0), RigCanvas.LINE, 4.0, tf)
		p.shape(RigPath.oval(0.0, -146.0, 10.0, 10.0), "#f2c65a", null, "", true, 3.5, [], tf)
		for bx in [-84.0, 84.0]:
			p.shape(RigPath.oval(bx, 0.0, 5.0, 5.0), _dark(skin, 0.3), null, "", true, 2.0, [], tf)
	if kind == "dino":
		var xs := [-36.0, -12.0, 12.0, 36.0]
		for i in 4:
			var x: float = xs[i]
			p.shape(_p().m(x - 12.0, -98.0).l(x, -128.0 - (6.0 if i in [1, 2] else 0.0)).l(x + 12.0, -98.0).z(),
					_or(spots, _dark(skin, 0.3)), null, "", true, 3.0, [], tf)
		p.blob(RigPath.oval(-12.0, 36.0, 4.0, 3.0), _dark(skin, 0.45), tf)
		p.blob(RigPath.oval(12.0, 36.0, 4.0, 3.0), _dark(skin, 0.45), tf)

	if back:
		_back_of_head(p, kind, skin, spots, hair, hair_color, horns, antennae, cx, hy, R, hw, tf)
		p.pop()
		return p

	# face features
	if kind == "robot":
		_eyes(p, "screen_shut" if pose == "lie" else "screen", tf)
		_mouth(p, "screen", tf)
	else:
		if o.blush:
			for s in [-1.0, 1.0]:
				p.blob(RigPath.oval(s * 62.0, 40.0, 18.0, 10.0), "#ef8f7e", tf, 0.45)
		if o.freckles:
			for f in [[-64.0, 30.0], [-54.0, 38.0], [-70.0, 40.0], [64.0, 30.0], [54.0, 38.0], [70.0, 40.0]]:
				p.blob(RigPath.oval(f[0], f[1], 2.6, 2.6), _dark(skin, 0.4), tf, 0.8)
		_eyes(p, eyes_style, tf)
		if kind == "critter":
			p.shape(RigPath.parse("M-12,26 Q0,20 12,26 Q4,40 0,40 Q-4,40 -12,26 Z"), "#3a2a2a", null, "", true, 2.0, [], tf)
		elif nose:
			p.stroke(RigPath.parse("M2,24 Q8,34 0,36"), _dark(skin, 0.45), 3.0, tf)
		_mouth(p, str(o.mouth_style), tf)
	if o.beard != "":
		var beard: String = o.beard
		p.shape(RigParts.path("front", "beard"), beard, RigParts.path("front", "beard_shade"), _dark(beard), true, 3.5, [], tf)
		p.stroke(RigPath.parse("M-12,46 Q0,54 12,46"), RigCanvas.LINE, 3.5, tf)
	# front hair
	if RigParts.has("front", "hair_front", hair) and kind != "robot":
		p.shape(RigParts.path("front", "hair_front", hair), hair_color, RigParts.path("front", "hair_front_shade"),
				_dark(hair_color), true, 3.5, [_shine("front", hair_color, tf)], tf)
	if o.glasses != "":
		var gl: String = o.glasses
		for s in [-1.0, 1.0]:
			p.put(RigCanvas.raw(RigPath.oval(s * 38.0, 12.0, 24.0, 22.0), "#ffffff", tf, 0.18))
			p.stroke(RigPath.oval(s * 38.0, 12.0, 24.0, 22.0), gl, 3.5, tf)
		p.stroke(RigPath.parse("M-14,8 Q0,2 14,8"), gl, 3.5, tf)
	p.pop()
	return p


## The legs of someone sitting, from the front (or from behind, back = true). hy is where the
## hips sit; the feet stay on the ground (G). From the front the thighs come toward you,
## foreshortened into a lap with two knees catching the light, the shins below; from behind the
## legs go away from you, so only the seat of the trousers shows under the body.
static func _sit_legs_front(p: RigCanvas, cx: float, G: float, hip: float, hy: float, lw_: float, shoe_h: float,
		shin_fill: String, lap_fill: String, shoes: String, back: bool) -> void:
	var lxl := cx - hip * 0.46
	var lxr := cx + hip * 0.46
	var x0 := lxl - lw_ - 3.0
	var x1 := lxr + lw_ + 3.0
	if back:
		var b := hy + 14.0
		p.shape(_p().m(x0, hy - 8.0).habs(x1).vabs(b - 8.0).q(x1, b, x1 - 10.0, b).habs(x0 + 10.0).q(x0, b, x0, b - 8.0).z(),
				lap_fill, _rect(cx + hip * 0.2, hy - 20.0, 100.0, 60.0), _dark(lap_fill))
		return
	var knee := hy + 22.0
	for s in [-1.0, 1.0]:
		var lx := lxl if s < 0.0 else lxr
		var top := knee - 10.0
		p.shape(_rect(lx - lw_, top, 2.0 * lw_, G - shoe_h - 6.0 - top), shin_fill,
				_rect(lx + lw_ * 0.3, top - 4.0, lw_ * 2.0, G - top), _dark(shin_fill))
		var tr := 10.0 if s > 0.0 else 0.0
		var tl := 10.0 if s < 0.0 else 0.0
		p.shape(_p().m(lx - lw_ - 2.0, G - shoe_h - 4.0).q(lx, G - shoe_h - 10.0, lx + lw_ + 2.0, G - shoe_h - 4.0)
				.l(lx + lw_ + 2.0 + tr, G - 4.0).q(lx + lw_ + tr, G, lx + lw_ - 6.0 + tr, G)
				.l(lx - lw_ + 6.0 - tl, G).q(lx - lw_ - tl, G, lx - lw_ - 2.0 - tl, G - 4.0).z(),
				shoes, _p().m(lx - 60.0, G - 7.0).habs(lx + 60.0).vabs(G + 10.0).habs(lx - 60.0).z(), _dark(shoes, 0.35))
	var knees: Array = []
	for lx in [lxl, lxr]:
		knees.append(RigCanvas.raw(RigPath.oval(lx, knee - 4.0, lw_ * 0.7, 6.0), _light(lap_fill, 0.2)))
	p.shape(_p().m(x0, hy - 8.0).habs(x1).vabs(knee - 6.0).q(x1, knee + 4.0, lxr, knee + 4.0).q(lxr - lw_, knee + 4.0, cx, knee - 4.0)
			.q(lxl + lw_, knee + 4.0, lxl, knee + 4.0).q(x0, knee + 4.0, x0, knee - 6.0).z(), lap_fill,
			_rect(lxr + lw_ * 0.3, hy - 20.0, 60.0, 60.0), _dark(lap_fill), true, 3.5, knees)


static func _shine(view: String, hair_color: String, tf: Transform2D) -> RigShape:
	return RigCanvas.raw(RigParts.path(view, "hair_shine"), _light(hair_color, 0.16), tf, 0.7)


static func _horns(p: RigCanvas, horns: String, tf: Transform2D) -> void:
	var horn := RigParts.path("front", "horn")
	p.shape(horn, horns, null, "", true, 3.5, [], tf * Transform2D(0.0, Vector2(-1.0, 1.0), 0.0, Vector2.ZERO))
	p.shape(horn, horns, null, "", true, 3.5, [], tf)


static func _antennae(p: RigCanvas, antennae: String, tf: Transform2D) -> void:
	for s in [-1.0, 1.0]:
		p.stroke(_p().m(s * 30.0, -86.0).q(s * 40.0, -140.0, s * 60.0, -160.0), RigCanvas.LINE, 4.0, tf)
		p.shape(RigPath.oval(s * 62.0, -164.0, 12.0, 12.0), antennae, null, "", true, 3.5, [], tf)


static func _front_tail(p: RigCanvas, tail: String, skin: String, spots: String, cx: float, hip: float,
		hip_y: float, G: float, back: bool) -> void:
	if tail == "dino":
		if back:
			p.shape(_p().m(cx - 22.0, hip_y - 20.0).c(cx - 20.0, hip_y + 40.0, cx + 20.0, G - 30.0, cx + 70.0, G - 6.0)
					.c(cx + 40.0, G + 4.0, cx - 10.0, G - 20.0, cx - 30.0, hip_y + 30.0)
					.c(cx - 34.0, hip_y + 10.0, cx - 34.0, hip_y - 10.0, cx - 22.0, hip_y - 20.0).z(),
					skin, null, _dark(skin, 0.2))
			for i in 4:
				var tx := cx - 26.0 + i * 14.0
				var ty := hip_y - 10.0 + i * 30.0
				p.shape(_p().m(tx, ty).rl(-14.0, -6.0).rl(8.0, 16.0).z(), _or(spots, _dark(skin, 0.3)), null, "", true, 2.5)
			return
		p.shape(_p().m(cx + hip - 10.0, hip_y - 30.0).c(cx + hip + 60.0, hip_y - 20.0, cx + hip + 90.0, hip_y + 30.0, cx + hip + 110.0, G - 10.0)
				.c(cx + hip + 70.0, G - 14.0, cx + hip + 20.0, hip_y + 40.0, cx + hip - 14.0, hip_y + 10.0).z(), skin,
				_p().m(cx, hip_y + 10.0).l(cx + hip + 120.0, G).vabs(G + 40.0).habs(cx).z(), _dark(skin, 0.2))
		for i in 4:
			var tx := cx + hip + 18.0 + i * 22.0
			var ty := hip_y - 16.0 + i * 26.0
			p.shape(_p().m(tx, ty).rl(12.0, -14.0).rl(6.0, 18.0).z(), _or(spots, _dark(skin, 0.3)), null, "", true, 2.5)
	elif tail == "fluffy":
		var ox := -hip if back else 0.0
		p.shape(_p().m(cx + hip - 10.0 + ox, hip_y - 10.0)
				.c(cx + hip + 70.0 + ox, hip_y - 30.0, cx + hip + 90.0 + ox, hip_y - 120.0, cx + hip + 40.0 + ox, hip_y - 150.0)
				.c(cx + hip + 60.0 + ox, hip_y - 90.0, cx + hip + 20.0 + ox, hip_y - 40.0, cx + hip - 14.0 + ox, hip_y + 14.0).z(),
				skin, null, "", true, 3.5, [RigCanvas.raw(RigPath.oval(cx + hip + 44.0 + ox, hip_y - 138.0, 22.0, 20.0), _light(skin, 0.6))])
	elif tail == "stub":
		p.shape(RigPath.oval(cx + (0.0 if back else hip + 4.0), hip_y - 4.0, 16.0, 14.0), _light(skin, 0.3))


static func _back_of_head(p: RigCanvas, kind: String, skin: String, spots: String, hair: String, hair_color: String,
		horns: String, antennae: String, cx: float, hy: float, R: float, hw: float, tf: Transform2D) -> void:
	if kind == "robot":
		for i in 4:
			p.stroke(_p().m(-50.0, -40.0 + i * 24.0).l(50.0, -40.0 + i * 24.0), _dark(skin, 0.35), 4.0, tf)
	elif kind == "dino":
		for i in 4:
			p.shape(_p().m(-12.0, -80.0 + i * 40.0).l(0.0, -104.0 + i * 40.0).l(12.0, -80.0 + i * 40.0).z(),
					_or(spots, _dark(skin, 0.3)), null, "", true, 3.0, [], tf)
	if kind != "robot":
		if hair == "bun":
			p.shape(RigPath.oval(0.0, -128.0, 44.0, 40.0), hair_color, null, _dark(hair_color), true, 3.5, [], tf)
		if RigParts.has("front", "hair_cover", hair):
			p.shape(RigParts.path("front", "hair_cover", hair), hair_color, RigParts.path("front", "hair_back_shade"),
					_dark(hair_color), true, 3.5, [_shine("front", hair_color, tf)], tf)
		if hair == "braids":
			for sd in [-1.0, 1.0]:
				var bx: float = cx + sd * R * hw * 0.5
				for i in 5:
					p.shape(RigPath.oval(bx, hy + R * 0.5 + i * R * 0.26, R * 0.15, R * 0.15), hair_color, null, "", true, 3.0)
	if horns != "":
		_horns(p, horns, tf)
	if antennae != "":
		_antennae(p, antennae, tf)


static func _ears(p: RigCanvas, kind: String, skin: String, tf: Transform2D) -> void:
	for s in [-1.0, 1.0]:
		match kind:
			"round":
				p.shape(RigPath.oval(s * 98.0, 14.0, 18.0, 24.0), skin, null, "", true, 3.5, [], tf)
				p.blob(RigPath.oval(s * 100.0, 16.0, 8.0, 12.0), _dark(skin, 0.2), tf)
			"pointy":
				p.shape(_p().m(s * 90.0, -6.0).l(s * 160.0, -48.0).l(s * 102.0, 44.0).z(), skin, null, "", true, 3.5, [], tf)
				p.blob(_p().m(s * 100.0, 6.0).l(s * 142.0, -34.0).l(s * 104.0, 30.0).z(), _dark(skin, 0.2), tf)
			"cat":
				p.shape(_p().m(s * 30.0, -96.0).l(s * 82.0, -150.0).l(s * 96.0, -50.0).z(), skin, null, "", true, 3.5, [], tf)
				p.blob(_p().m(s * 50.0, -92.0).l(s * 78.0, -126.0).l(s * 86.0, -66.0).z(), "#f2a6a0", tf)
			"bear":
				p.shape(RigPath.oval(s * 72.0, -78.0, 32.0, 30.0), skin, null, "", true, 3.5, [], tf)
				p.blob(RigPath.oval(s * 72.0, -76.0, 16.0, 15.0), _dark(skin, 0.25), tf)
			"floppy":
				p.shape(_p().m(s * 70.0, -80.0).c(s * 130.0, -80.0, s * 140.0, 40.0, s * 116.0, 80.0)
						.c(s * 100.0, 96.0, s * 84.0, 60.0, s * 86.0, 0.0).z(), _dark(skin, 0.12), null, "", true, 3.5, [], tf)


static func _eyes(p: RigCanvas, style: String, tf: Transform2D) -> void:
	for s in [-1.0, 1.0]:
		var x: float = s * 38.0
		match style:
			"round":
				p.blob(RigPath.oval(x, 12.0, 13.0, 17.0), IRIS, tf)
				p.blob(RigPath.oval(x + 4.0, 5.0, 5.0, 5.0), "#fff", tf)
				p.blob(RigPath.oval(x - 4.0, 19.0, 2.4, 2.4), "#fff", tf, 0.8)
				p.stroke(_p().m(x - 14.0, 2.0).q(x, -10.0, x + 14.0, 0.0), RigCanvas.LINE, 4.0, tf)
			"dot":
				p.blob(RigPath.oval(x, 14.0, 8.0, 10.0), IRIS, tf)
				p.blob(RigPath.oval(x + 3.0, 10.0, 2.8, 3.2), "#fff", tf)
			"calm":
				p.blob(RigPath.oval(x, 14.0, 6.0, 8.0), IRIS, tf)
				p.blob(RigPath.oval(x + 2.0, 11.0, 2.0, 2.4), "#fff", tf)
				p.stroke(_p().m(x - 10.0, 2.0).q(x, -4.0, x + 10.0, 2.0), RigCanvas.LINE, 3.0, tf)
			"happy":
				p.stroke(_p().m(x - 12.0, 16.0).q(x, 4.0, x + 12.0, 16.0), RigCanvas.LINE, 4.5, tf)
			"big":
				p.blob(_p().m(x - s * 30.0, 0.0).c(x - s * 30.0, -26.0, x + s * 20.0, -30.0, x + s * 28.0, -4.0)
						.c(x + s * 32.0, 20.0, x, 34.0, x - s * 16.0, 28.0)
						.c(x - s * 28.0, 22.0, x - s * 30.0, 12.0, x - s * 30.0, 0.0).z(), IRIS, tf)
				p.blob(RigPath.oval(x + s * 4.0, -8.0, 8.0, 7.0), "#fff", tf)
				p.blob(RigPath.oval(x - s * 10.0, 16.0, 3.0, 3.0), "#fff", tf, 0.8)
			"comic":
				p.shape(RigPath.oval(x, 10.0, 17.0, 21.0), "#ffffff", null, "", true, 3.0, [], tf)
				p.blob(RigPath.oval(x + s * 3.0, 14.0, 9.0, 12.0), IRIS, tf)
				p.blob(RigPath.oval(x + s * 3.0 + 3.0, 9.0, 3.0, 3.5), "#fff", tf)
			"pixel":
				p.blob(_rect(x - 10.0, -4.0, 20.0, 32.0), IRIS, tf)
				p.blob(_rect(x + 1.0, -4.0, 9.0, 10.0), "#fff", tf)
			"screen":
				p.blob(RigPath.oval(x, 8.0, 12.0, 14.0), SCREEN, tf)
				p.blob(RigPath.oval(x, 8.0, 7.0, 9.0), "#e6fffb", tf)
			"shut":   # asleep (lying down): a closed lid
				p.stroke(_p().m(x - 12.0, 14.0).q(x, 22.0, x + 12.0, 14.0), RigCanvas.LINE, 4.0, tf)
			"pixel_shut":   # a lid chunky enough to survive at game size
				p.blob(_rect(x - 11.0, 12.0, 22.0, 12.0), IRIS, tf)
			"screen_shut":
				p.stroke(_p().m(x - 10.0, 10.0).l(x + 10.0, 10.0), SCREEN, 4.0, tf)


static func _mouth(p: RigCanvas, style: String, tf: Transform2D) -> void:
	match style:
		"smile":
			p.stroke(RigPath.parse("M-12,46 Q0,56 12,46"), RigCanvas.LINE, 3.5, tf)
		"open":
			p.shape(RigPath.parse("M-14,44 Q0,46 14,44 Q12,64 0,64 Q-12,64 -14,44 Z"), "#8a3a3a", null, "", true, 3.0,
					[RigCanvas.raw(RigPath.parse("M-8,58 Q0,52 8,58 Q0,66 -8,58 Z"), "#e8807a", tf)], tf)
		"cat":
			p.stroke(RigPath.parse("M-16,46 Q-8,54 0,46 Q8,54 16,46"), RigCanvas.LINE, 3.5, tf)
		"flat":
			p.stroke(RigPath.parse("M-10,50 L10,50"), RigCanvas.LINE, 3.5, tf)
		"fang":
			p.stroke(RigPath.parse("M-18,44 Q0,58 18,44"), RigCanvas.LINE, 3.5, tf)
			p.shape(RigPath.parse("M6,48 L10,58 L14,46 Z"), "#fff", null, "", true, 2.0, [], tf)
		"screen":
			p.stroke(RigPath.parse("M-16,46 Q0,56 16,46"), SCREEN, 4.0, tf)


# ================================================================== profile

static func side(look: Dictionary, style_name: String = "soft", phase: float = 0.0, pose: String = "") -> RigCanvas:
	var st := RigParts.style(style_name)
	var o := with_defaults(look)
	var p := RigCanvas.new(st, 580.0 if pose == "lie" else 340.0, 580.0)
	if pose != "":
		phase = 0.0

	var height: float = float(o.height) * float(st.get("hk", 1.0))
	var head: float = float(o.head) * float(st.get("headk", 1.0))
	var eyes_map: Dictionary = st.get("eyes", {})
	var eyes_style: String = eyes_map.get(o.eyes_style, o.eyes_style)
	if pose == "lie":
		eyes_style = eyes_map.get("shut", "shut")
	var build: float = o.build
	var belly: float = o.belly
	var kind: String = o.kind
	var skin: String = o.skin
	var hair: String = o.hair
	var hair_color: String = o.hair_color
	var top: String = o.top
	var top_color: String = o.top_color
	var bottom_color: String = o.bottom_color
	var accent: String = o.accent
	var spots: String = o.spots
	var horns: String = o.horns
	var antennae: String = o.antennae
	var scarf: String = o.scarf
	var belly_color: String = o.belly_color
	var tail: String = o.tail
	var ear: String = o.ear

	var cx := 340.0 / 2.0 + 2.0
	var G := p.h - 40.0
	var R := 74.0 * head
	var shoe_h := 16.0
	var leg := 96.0 * height * float(o.legs_len)
	var torso := 112.0 * height
	var sw := 46.0 * build
	var d := sw * 0.62
	var hip_y := G - shoe_h - leg
	var sh_y := hip_y - torso
	var hy := sh_y - R * 0.82
	var hw := RigParts.head_width(o.head_shape)
	var tf := Transform2D(0.0, Vector2(R / 100.0 * hw, R / 100.0), 0.0, Vector2(cx + R * 0.08, hy))
	var a := 26.0 * sin(TAU * phase)
	var drop := (leg + shoe_h) * (1.0 - cos(deg_to_rad(absf(a))))
	var sd := leg * RigParts.sit_drop() if pose == "sit" else 0.0   # sitting lowers all but the legs
	var tG := G - sd
	if pose == "lie":   # a quarter turn about the middle of a square canvas: face and toes to the sky
		p.push(RigCanvas.rotate_about(-90.0, p.h / 2.0, p.h / 2.0) * Transform2D(0.0, Vector2((p.h - 340.0) / 2.0, 0.0)))
	p.push(Transform2D(0.0, Vector2(0.0, drop + sd)))
	var arm_len := torso * 0.92
	var limbs := {
		"cx": cx, "hip_y": hip_y, "sh_y": sh_y, "leg": leg, "shoe_h": shoe_h, "arm_len": arm_len,
		"lw": 15.0 * sqrt(build) + 2.0, "leg_fill": bottom_color if o.bottom == "trousers" else skin,
		"bottom": o.bottom, "bottom_color": bottom_color, "shoes": o.shoes, "skin": skin,
		"top_color": top_color, "sleeve": top in ["sweater", "coat"], "G": G, "sd": sd,
		"thigh": bottom_color if o.bottom in ["trousers", "shorts"] else skin,
	}

	# behind: far arm, tail, far leg
	_side_arm(p, limbs, HOLD_FAR_ARM if pose == "hold" else a * 0.8, true)
	if tail == "dino":
		p.shape(_p().m(cx - d + 6.0, hip_y - 40.0).c(cx - d - 50.0, hip_y - 30.0, cx - d - 90.0, hip_y + 30.0, cx - d - 120.0, tG - 8.0)
				.c(cx - d - 80.0, tG - 12.0, cx - d - 30.0, hip_y + 40.0, cx - d + 10.0, hip_y + 10.0).z(), skin,
				_p().m(cx - 200.0, hip_y + 20.0).habs(cx).vabs(tG + 20.0).habs(cx - 200.0).z(), _dark(skin, 0.2))
		for i in 4:
			var tx := cx - d - 20.0 - i * 24.0
			var ty := hip_y - 26.0 + i * 26.0
			p.shape(_p().m(tx, ty).rl(-12.0, -14.0).rl(-4.0, 18.0).z(), _or(spots, _dark(skin, 0.3)), null, "", true, 2.5)
	elif tail == "fluffy":
		p.shape(_p().m(cx - d + 8.0, hip_y - 10.0).c(cx - d - 60.0, hip_y - 30.0, cx - d - 80.0, hip_y - 120.0, cx - d - 30.0, hip_y - 150.0)
				.c(cx - d - 50.0, hip_y - 90.0, cx - d - 10.0, hip_y - 40.0, cx - d + 14.0, hip_y + 14.0).z(), skin,
				null, "", true, 3.5, [RigCanvas.raw(RigPath.oval(cx - d - 34.0, hip_y - 138.0, 22.0, 20.0), _light(skin, 0.6))])
	elif tail == "stub":
		p.shape(RigPath.oval(cx - d - 6.0, hip_y - 6.0, 16.0, 14.0), _light(skin, 0.3))
	if pose == "sit":   # the legs stay on the ground
		p.push(Transform2D(0.0, Vector2(0.0, -sd)))
		_side_sit_leg(p, limbs, true)
		_side_sit_leg(p, limbs, false)
		p.pop()
	else:
		_side_leg(p, limbs, -a, true)
		_side_leg(p, limbs, a, false)

	# torso
	var hem := hip_y + (leg * 0.45 if top == "coat" else (leg * 0.55 if top == "dress" else 6.0))
	var flare := 14.0 if top == "dress" else (5.0 if top == "coat" else 0.0)
	var bl := belly * 30.0
	var mid := (sh_y + hem) / 2.0
	var body := _p().m(cx - d, sh_y + 12.0).q(cx - d, sh_y, cx - d + 14.0, sh_y).l(cx + d - 14.0, sh_y).q(cx + d, sh_y, cx + d, sh_y + 12.0) \
			.c(cx + d + bl, mid, cx + d + flare + bl * 0.5, hem - 30.0, cx + d + flare, hem - 6.0) \
			.q(cx + d + flare, hem, cx + d + flare - 10.0, hem) \
			.l(cx - d - flare + 10.0, hem).q(cx - d - flare, hem, cx - d - flare, hem - 6.0) \
			.c(cx - d - flare, hem - 40.0, cx - d, mid, cx - d, sh_y + 12.0).z()
	var extra: Array = []
	if top == "sweater":
		extra = [RigCanvas.raw(_p().m(cx - 200.0, hem - 14.0).habs(cx + 200.0).vabs(hem + 4.0).habs(cx - 200.0).z(), _dark(top_color, 0.15))]
	if top == "coat":
		for i in 3:
			extra.append(RigCanvas.raw(RigPath.oval(cx + d - 8.0 + bl * 0.3, sh_y + 30.0 + i * 30.0, 5.0, 5.0), accent))
	if top == "dress":
		extra = [RigCanvas.raw(_p().m(cx - 200.0, hip_y - 14.0).habs(cx + 200.0).vabs(hip_y - 4.0).habs(cx - 200.0).z(), accent)]
	if top == "overalls":
		extra = [
			RigCanvas.raw(_p().m(cx - d - 20.0, hip_y - 24.0).habs(cx + d + 40.0).vabs(hem + 4.0).habs(cx - d - 20.0).z()
					.m(cx + d * 0.1, sh_y + 38.0).habs(cx + d + 30.0).vabs(hip_y).habs(cx + d * 0.1).z(), bottom_color),
			RigCanvas.raw_line(_p().m(cx + d * 0.2, sh_y + 40.0).l(cx - d * 0.2, sh_y - 2.0), bottom_color, 9.0),
		]
	if belly_color != "":
		extra.append(RigCanvas.raw(RigPath.oval(cx + d, mid + 10.0, d * 0.5, (hem - sh_y) * 0.36), belly_color))
	p.shape(body, top_color,
			_p().m(cx + d * 0.35, sh_y - 10.0).c(cx + d * 0.6, sh_y + 60.0, cx + d * 0.7, hem - 40.0, cx + d * 0.5, hem + 10.0)
				.habs(cx + 200.0).vabs(sh_y - 10.0).z(),
			_dark(top_color), true, 3.5, extra)
	if scarf != "":
		p.shape(_p().m(cx - d - 2.0, sh_y - 6.0).q(cx, sh_y + 18.0, cx + d + 4.0, sh_y - 6.0).q(cx, sh_y - 16.0, cx - d - 2.0, sh_y - 6.0).z(),
				scarf, null, _dark(scarf))
		p.shape(_p().m(cx - d + 2.0, sh_y + 2.0).l(cx - d - 30.0, sh_y + 60.0).l(cx - d - 12.0, sh_y + 68.0).l(cx - d + 16.0, sh_y + 8.0).z(),
				scarf, null, _dark(scarf))
	_side_arm(p, limbs, HOLD_NEAR_ARM if pose == "hold" else -a * 0.8, false)

	# head
	if hair == "bun" and kind != "robot":
		p.shape(RigPath.oval(-56.0, -104.0, 40.0, 38.0), hair_color, null, _dark(hair_color), true, 3.5, [], tf)
	if RigParts.has("side", "hair_behind", hair) and kind != "robot":
		p.shape(RigParts.path("side", "hair_behind", hair), hair_color, RigParts.path("side", "hair_behind_shade"),
				_dark(hair_color), true, 3.5, [], tf)
	if antennae != "":
		for e in [[0.25, -18.0], [0.0, 14.0]]:
			var off: float = e[1]
			var col := _dark(antennae, e[0]) if e[0] > 0.0 else antennae
			p.stroke(_p().m(off, -100.0).q(off + 10.0, -150.0, off + 40.0, -168.0), RigCanvas.LINE, 4.0, tf)
			p.shape(RigPath.oval(off + 42.0, -172.0, 12.0, 12.0), col, null, "", true, 3.5, [], tf)
	if horns != "":
		p.shape(RigParts.path("side", "horn_far"), _dark(horns, 0.2), null, "", true, 3.5, [], tf)
	var fx: Array = []
	if kind == "critter":
		fx = [RigCanvas.raw(RigPath.oval(96.0, 40.0, 36.0, 26.0), _light(skin, 0.55), tf)]
	if kind == "dino":
		for e in [[-50.0, -50.0, 12.0], [-20.0, -76.0, 8.0], [-60.0, 20.0, 10.0]]:
			fx.append(RigCanvas.raw(RigPath.oval(e[0], e[1], e[2], e[2] * 0.8), _or(spots, _dark(skin, 0.25)), tf))
		for e in [[-70.0, -60.0], [-46.0, -86.0], [-14.0, -100.0], [20.0, -102.0]]:
			var x: float = e[0]
			var y: float = e[1]
			p.shape(_p().m(x - 12.0, y + 8.0).l(x - 6.0, y - 26.0).l(x + 12.0, y + 2.0).z(), _or(spots, _dark(skin, 0.3)),
					null, "", true, 3.0, [], tf)
	p.shape(RigParts.path("side", "face", kind), skin, RigParts.path("side", "face_shade"), _dark(skin, 0.14), true, 3.5, fx, tf)
	if horns != "":
		p.shape(RigParts.path("side", "horn_near"), horns, null, "", true, 3.5, [], tf)
	if ear == "round":
		_side_ears(p, kind, ear, skin, tf)

	# face
	if kind == "robot":
		p.shape(RigPath.parse("M30,-62 L84,-62 L84,64 L30,64 Z"), "#1d2c3a", null, "", true, 3.0, [], tf)
		if pose == "lie":
			p.stroke(RigPath.parse("M56,4 L72,4"), SCREEN, 4.0, tf)
		else:
			p.blob(RigPath.oval(64.0, 2.0, 9.0, 12.0), SCREEN, tf)
		p.stroke(RigPath.parse("M54,40 Q64,48 74,40"), SCREEN, 4.0, tf)
		for i in 3:
			p.stroke(_p().m(-60.0, -30.0 + i * 22.0).l(-10.0, -30.0 + i * 22.0), _dark(skin, 0.35), 4.0, tf)
		p.blob(RigPath.parse("M-13,-94 h6 v-48 h-6 Z"), "#2f2417", tf)
		p.shape(RigPath.oval(-10.0, -146.0, 10.0, 10.0), "#f2c65a", null, "", true, 3.5, [], tf)
	else:
		var ex := 56.0 if kind != "dino" else 60.0
		var ey := 6.0 if kind != "dino" else -14.0
		if o.blush:
			p.blob(RigPath.oval(ex - 4.0, 40.0, 16.0, 9.0), "#ef8f7e", tf, 0.45)
		if o.freckles:
			for f in [[ex - 12.0, 30.0], [ex - 2.0, 38.0], [ex - 16.0, 40.0]]:
				p.blob(RigPath.oval(f[0], f[1], 2.6, 2.6), _dark(skin, 0.4), tf, 0.8)
		_side_eye(p, eyes_style, ex, ey, tf)
		var mouth_style: String = o.mouth_style
		if kind == "critter":
			p.shape(RigPath.parse("M118,22 Q132,24 134,34 Q126,40 118,36 Z"), "#3a2a2a", null, "", true, 2.0, [], tf)
			p.stroke(RigPath.parse("M110,52 Q118,58 124,52"), RigCanvas.LINE, 3.5, tf)
		elif kind == "dino":
			p.blob(RigPath.oval(122.0, 6.0, 4.0, 3.0), _dark(skin, 0.45), tf)
			p.stroke(RigPath.parse("M70,50 Q100,58 126,40"), RigCanvas.LINE, 3.5, tf)
			if mouth_style == "fang":
				p.shape(RigPath.parse("M100,54 L104,64 L108,53 Z"), "#fff", null, "", true, 2.0, [], tf)
		else:
			_side_mouth(p, mouth_style, 78.0, tf)
	if o.beard != "":
		var beard: String = o.beard
		p.shape(RigParts.path("side", "beard"), beard, null, _dark(beard), true, 3.5, [], tf)
		p.stroke(RigPath.parse("M70,50 Q78,56 88,48"), RigCanvas.LINE, 3.5, tf)
	if RigParts.has("side", "hair", hair) and kind != "robot":
		p.shape(RigParts.path("side", "hair", hair), hair_color, RigParts.path("side", "hair_shade"), _dark(hair_color),
				true, 3.5, [_shine("side", hair_color, tf)], tf)
		if hair == "short" and ear == "round" and kind == "person":
			p.shape(RigPath.oval(-16.0, 14.0, 16.0, 22.0), skin, null, "", true, 3.5, [], tf)
			p.blob(RigPath.oval(-16.0, 16.0, 7.0, 11.0), _dark(skin, 0.2), tf)
	if hair == "braids" and kind != "robot":
		for i in 5:
			p.shape(RigPath.oval(-50.0 - i * 3.0, 40.0 + i * 30.0, 15.0, 16.0), hair_color, null, "", true, 3.0, [], tf)
	if ear != "round":
		_side_ears(p, kind, ear, skin, tf)
	if o.glasses != "":
		var gl: String = o.glasses
		p.put(RigCanvas.raw(RigPath.oval(58.0, 12.0, 16.0, 20.0), "#ffffff", tf, 0.18))
		p.stroke(RigPath.oval(58.0, 12.0, 16.0, 20.0), gl, 3.5, tf)
		p.stroke(RigPath.parse("M42,8 L-14,4"), gl, 3.5, tf)
	p.pop()
	if pose == "lie":
		p.pop()
	return p


static func _side_mouth(p: RigCanvas, style: String, mx: float, tf: Transform2D) -> void:
	if style == "open":
		p.shape(_p().m(mx - 8.0, 48.0).q(mx + 4.0, 48.0, mx + 12.0, 46.0).q(mx + 8.0, 64.0, mx, 62.0).q(mx - 6.0, 60.0, mx - 8.0, 48.0).z(),
				"#8a3a3a", null, "", true, 3.0, [], tf)
	elif style == "flat":
		p.stroke(_p().m(mx - 6.0, 52.0).l(mx + 8.0, 52.0), RigCanvas.LINE, 3.5, tf)
	else:
		p.stroke(_p().m(mx - 8.0, 50.0).q(mx, 58.0, mx + 10.0, 48.0), RigCanvas.LINE, 3.5, tf)
		if style == "fang":
			p.shape(_p().m(mx, 53.0).l(mx + 3.0, 62.0).l(mx + 6.0, 52.0).z(), "#fff", null, "", true, 2.0, [], tf)


static func _side_leg(p: RigCanvas, k: Dictionary, angle: float, far: bool) -> void:
	var cx: float = k.cx
	var hip_y: float = k.hip_y
	var leg: float = k.leg
	var lw_: float = k.lw
	var shoe_h: float = k.shoe_h
	var t := 0.22 if far else 0.0
	var lf: String = _dark(k.leg_fill, t) if far else k.leg_fill
	p.push(RigCanvas.rotate_about(angle, cx, hip_y - 4.0))
	p.shape(_rect(cx - lw_, hip_y - 8.0, 2.0 * lw_, leg + 4.0), lf,
			_rect(cx + lw_ * 0.3, hip_y - 10.0, lw_ * 2.0, leg + 20.0), _dark(lf))
	if k.bottom == "shorts":
		var bc: String = _dark(k.bottom_color, t) if far else k.bottom_color
		p.shape(_rect(cx - lw_ - 3.0, hip_y - 8.0, 2.0 * lw_ + 6.0, leg * 0.36), bc, null, _dark(bc))
	var sc: String = _dark(k.shoes, t) if far else k.shoes
	var top_ := hip_y - 4.0 + leg
	p.shape(_p().m(cx - lw_ - 2.0, top_ - 4.0).q(cx, top_ - 10.0, cx + lw_ + 2.0, top_ - 4.0)
			.l(cx + lw_ + 14.0, top_ + shoe_h - 8.0).q(cx + lw_ + 18.0, top_ + shoe_h, cx + lw_ + 8.0, top_ + shoe_h)
			.l(cx - lw_, top_ + shoe_h).q(cx - lw_ - 4.0, top_ + shoe_h, cx - lw_ - 2.0, top_ + shoe_h - 4.0).z(),
			sc, _rect(cx - 60.0, top_ + shoe_h - 4.0, 120.0, 20.0), _dark(sc, 0.35))
	p.pop()


## A seated leg in profile: the thigh straight out from the hip, the shin hanging down to the
## shoe. Drawn in ground space (the feet on G); the far leg a little back and darker.
static func _side_sit_leg(p: RigCanvas, k: Dictionary, far: bool) -> void:
	var cx: float = k.cx
	var leg: float = k.leg
	var lw_: float = k.lw
	var shoe_h: float = k.shoe_h
	var G: float = k.G
	var t := 0.22 if far else 0.0
	var ox := -8.0 if far else 0.0
	var lf: String = _dark(k.leg_fill, t) if far else k.leg_fill
	var th: String = _dark(k.thigh, t) if far else k.thigh
	var sc: String = _dark(k.shoes, t) if far else k.shoes
	var hy: float = float(k.hip_y) + float(k.sd)
	var kx := cx + leg * 0.5 + ox
	var top_ := G - shoe_h - 4.0
	p.shape(_rect(kx - lw_, hy, 2.0 * lw_, top_ - hy), lf, _rect(kx + lw_ * 0.3, hy - 10.0, lw_ * 2.0, leg + 20.0), _dark(lf))
	p.shape(_p().m(kx - lw_ - 2.0, top_ - 4.0).q(kx, top_ - 10.0, kx + lw_ + 2.0, top_ - 4.0)
			.l(kx + lw_ + 14.0, top_ + shoe_h - 8.0).q(kx + lw_ + 18.0, top_ + shoe_h, kx + lw_ + 8.0, top_ + shoe_h)
			.l(kx - lw_, top_ + shoe_h).q(kx - lw_ - 4.0, top_ + shoe_h, kx - lw_ - 2.0, top_ + shoe_h - 4.0).z(),
			sc, _rect(kx - 60.0, top_ + shoe_h - 4.0, 120.0, 20.0), _dark(sc, 0.35))
	p.shape(_p().m(cx - lw_ + ox, hy - lw_).habs(kx).q(kx + lw_, hy - lw_, kx + lw_, hy).q(kx + lw_, hy + lw_, kx, hy + lw_)
			.habs(cx - lw_ + ox).z(), th, _rect(cx - 60.0, hy + lw_ * 0.3, 200.0, 40.0), _dark(th))


## Both arms raised before the chest, holding a grip in both hands (pose "hold", from the front): each upper arm
## out from the shoulder to an elbow by the side, each forearm in to the grip, the hands one over the other.
static func _front_hold_arms(p: RigCanvas, cx: float, sh_y: float, sw: float, arm_len: float, fore: String,
		upper: String, skin: String) -> void:
	var gx := cx + HOLD_GRIP_X
	var gy := sh_y + arm_len * HOLD_GRIP_DOWN
	for s in [-1.0, 1.0]:
		var sh := Vector2(cx + s * (sw - 6.0), sh_y + 12.0)
		var elbow := Vector2(cx + s * (sw + 8.0) + (6.0 if s > 0.0 else 0.0), sh_y + arm_len * 0.62)
		var hand := Vector2(gx + (6.0 if s > 0.0 else -8.0), gy + (6.0 if s > 0.0 else -6.0))
		_limb(p, sh, elbow, 22.0, upper)
		_limb(p, elbow, hand, 20.0, fore)
		p.shape(RigPath.oval(hand.x, hand.y, 13.0, 12.0), skin)


## A straight limb from `a` to `b`, `w` thick, with rounded ends.
static func _limb(p: RigCanvas, a: Vector2, b: Vector2, w: float, col: String) -> void:
	var n := (b - a).orthogonal().normalized() * (w * 0.5)
	p.shape(_p().m(a.x + n.x, a.y + n.y).l(b.x + n.x, b.y + n.y).l(b.x - n.x, b.y - n.y).l(a.x - n.x, a.y - n.y).z(),
			col, null, _dark(col))
	p.shape(RigPath.oval(b.x, b.y, w * 0.5, w * 0.5), col, null, _dark(col))


static func _side_arm(p: RigCanvas, k: Dictionary, angle: float, far: bool) -> void:
	var cx: float = k.cx
	var sh_y: float = k.sh_y
	var arm_len: float = k.arm_len
	var t := 0.22 if far else 0.0
	var col: String = k.top_color if k.sleeve else k.skin
	if far:
		col = _dark(col, t)
	p.push(RigCanvas.rotate_about(angle, cx, sh_y + 12.0))
	p.shape(_p().m(cx - 12.0, sh_y + 4.0).q(cx, sh_y - 4.0, cx + 12.0, sh_y + 4.0).l(cx + 11.0, sh_y + arm_len).l(cx - 11.0, sh_y + arm_len).z(),
			col, _rect(cx + 3.0, sh_y - 10.0, 30.0, arm_len + 20.0), _dark(col))
	if not k.sleeve:
		var tc: String = _dark(k.top_color, t) if far else k.top_color
		p.shape(_p().m(cx - 13.0, sh_y + 4.0).q(cx, sh_y - 6.0, cx + 13.0, sh_y + 4.0).l(cx + 13.0, sh_y + arm_len * 0.36)
				.l(cx - 13.0, sh_y + arm_len * 0.36).z(), tc, null, _dark(tc))
	var sk: String = _dark(k.skin, t) if far else k.skin
	p.shape(RigPath.oval(cx + 1.0, sh_y + arm_len + 7.0, 12.0, 12.0), sk)
	p.pop()


static func _side_ears(p: RigCanvas, kind: String, ear: String, skin: String, tf: Transform2D) -> void:
	if kind == "robot":
		return
	match ear:
		"round":
			p.shape(RigPath.oval(-16.0, 14.0, 16.0, 22.0), skin, null, "", true, 3.5, [], tf)
			p.blob(RigPath.oval(-16.0, 16.0, 7.0, 11.0), _dark(skin, 0.2), tf)
		"pointy":
			p.shape(RigPath.parse("M-6,-4 L-92,-56 L-24,38 Z"), skin, null, "", true, 3.5, [], tf)
			p.blob(RigPath.parse("M-16,4 L-72,-38 L-26,26 Z"), _dark(skin, 0.2), tf)
		"cat":
			p.shape(RigPath.parse("M-40,-80 L-30,-150 L20,-96 Z"), skin, null, "", true, 3.5, [], tf)
			p.blob(RigPath.parse("M-30,-90 L-26,-130 L4,-98 Z"), "#f2a6a0", tf)
		"bear":
			p.shape(RigPath.oval(-36.0, -82.0, 30.0, 28.0), skin, null, "", true, 3.5, [], tf)
			p.blob(RigPath.oval(-34.0, -80.0, 14.0, 13.0), _dark(skin, 0.25), tf)
		"floppy":
			p.shape(RigPath.parse("M-20,-86 C-70,-86 -80,30 -60,80 C-44,96 -24,60 -26,0 Z"), _dark(skin, 0.12), null, "", true, 3.5, [], tf)


static func _side_eye(p: RigCanvas, st: String, ex: float, ey: float, tf: Transform2D) -> void:
	match st:
		"round":
			p.blob(RigPath.oval(ex, ey + 8.0, 9.0, 16.0), IRIS, tf)
			p.blob(RigPath.oval(ex + 3.0, ey + 1.0, 4.0, 5.0), "#fff", tf)
			p.stroke(_p().m(ex - 10.0, ey - 4.0).q(ex + 2.0, ey - 12.0, ex + 12.0, ey - 4.0), RigCanvas.LINE, 4.0, tf)
		"dot":
			p.blob(RigPath.oval(ex, ey + 10.0, 6.0, 9.0), IRIS, tf)
			p.blob(RigPath.oval(ex + 2.0, ey + 6.0, 2.4, 3.0), "#fff", tf)
		"calm":
			p.blob(RigPath.oval(ex, ey + 10.0, 4.5, 7.0), IRIS, tf)
			p.stroke(_p().m(ex - 8.0, ey).q(ex, ey - 5.0, ex + 8.0, ey), RigCanvas.LINE, 3.0, tf)
		"happy":
			p.stroke(_p().m(ex - 9.0, ey + 12.0).q(ex, ey + 2.0, ex + 9.0, ey + 12.0), RigCanvas.LINE, 4.5, tf)
		"big":
			p.blob(_p().m(ex - 14.0, ey).c(ex - 14.0, ey - 26.0, ex + 20.0, ey - 30.0, ex + 22.0, ey - 4.0)
					.c(ex + 24.0, ey + 20.0, ex, ey + 34.0, ex - 8.0, ey + 26.0)
					.c(ex - 14.0, ey + 20.0, ex - 14.0, ey + 10.0, ex - 14.0, ey).z(), IRIS, tf)
			p.blob(RigPath.oval(ex + 6.0, ey - 8.0, 6.0, 6.0), "#fff", tf)
		"comic":
			p.shape(RigPath.oval(ex, ey + 6.0, 12.0, 19.0), "#fff", null, "", true, 3.0, [], tf)
			p.blob(RigPath.oval(ex + 4.0, ey + 10.0, 7.0, 11.0), IRIS, tf)
		"pixel":
			p.blob(_rect(ex - 6.0, ey - 4.0, 14.0, 32.0), IRIS, tf)
			p.blob(_rect(ex + 1.0, ey - 4.0, 7.0, 10.0), "#fff", tf)
		"pixel_shut":
			p.blob(_rect(ex - 6.0, ey + 6.0, 14.0, 12.0), IRIS, tf)
		"shut":
			p.stroke(_p().m(ex - 9.0, ey + 8.0).q(ex, ey + 15.0, ex + 9.0, ey + 8.0), RigCanvas.LINE, 4.0, tf)
