class_name TestLivePose
## Tests for how a companion drawn live holds itself (LivePose), and for the bones that answer it (LiveRig).
##
## Pins the design: its head follows its eyes and its body only what its neck can't reach; it sits, lies down, stretches
## and bows when that makes sense, and the moment it sets off none of that is in the way; it wears its mood; holding
## still costs no new pictures. The pictures themselves need a graphics chip: tools/rig3d/check_live.py.

const DT := 1.0 / 12.0
const RIGHT := Vector2(80, 0)
const DOWN := Vector2(0, 80)
const UP := Vector2(0, -80)


static func run_all() -> int:
	var fails := 0
	print("TestLivePose")
	fails += _test_the_head_leads()
	fails += _test_the_body_turns_when_the_neck_cannot()
	fails += _test_a_glance_is_only_its_head()
	fails += _test_it_keeps_its_face_to_you()
	fails += _test_its_face_stays_in_view()
	fails += _test_walking_with_you()
	fails += _test_it_never_hides_its_own_ears()
	fails += _test_its_feet_keep_up_with_the_ground()
	fails += _test_it_sits_and_lies_down()
	fails += _test_setting_off_waits_for_nothing()
	fails += _test_a_stretch_and_a_bow()
	fails += _test_it_wears_its_mood()
	fails += _test_pets()
	fails += _test_pointing_and_sleep()
	fails += _test_backing_up()
	fails += _test_the_perspective_view()
	fails += _test_holding_still_is_cheap()
	fails += _test_same_seed_same_poses()
	fails += _test_every_model_answers_every_dial()
	fails += _test_the_sheet_turns_its_head_alike()
	fails += _test_bones_go_where_godot_puts_them()
	fails += _test_it_knows_a_picture_when_it_sees_one()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _cfg() -> Dictionary:
	return WorldData.load_json("res://data/companion.json").get("live_body", {})


static func _pose(facing: Vector2 = RIGHT) -> LivePose:
	var p := LivePose.new(_cfg(), 11)
	p.face(facing)
	return p


## Hold these facts for `seconds`; how many new pictures it asked for.
static func _hold(p: LivePose, seconds: float, facts: Dictionary) -> int:
	var pictures := 0
	for i in int(ceil(seconds / DT)):
		if p.update(DT, facts):
			pictures += 1
	return pictures


## The same facts, but for these.
static func _but(facts: Dictionary, others: Dictionary) -> Dictionary:
	return facts.merged(others, true)


static func _way(p: LivePose) -> float:
	return rad_to_deg(p.heading)


static func _apart(a: float, b: float) -> float:
	return absf(rad_to_deg(angle_difference(deg_to_rad(a), deg_to_rad(b))))


# ── its head and its body ──

static func _test_the_head_leads() -> int:
	var fails := 0
	var p := _pose(DOWN)
	_hold(p, 1.0, { "behavior": "wander", "look": Vector2.from_angle(deg_to_rad(140)) * 90.0 })
	fails += _ok(_apart(_way(p), 90.0) < 1.0, "something within its neck's reach turns its head and not its body")
	fails += _ok(p.dials[LivePose.HEAD_YAW] <= -36.0, "all the way round to it (%d of 50 degrees)" % -p.dials[LivePose.HEAD_YAW])
	_hold(p, 1.0, { "behavior": "wander", "look": Vector2.from_angle(deg_to_rad(40)) * 90.0 })
	fails += _ok(p.dials[LivePose.HEAD_YAW] >= 36.0, "and to the other side")
	return fails


static func _test_the_body_turns_when_the_neck_cannot() -> int:
	var fails := 0
	var p := _pose(RIGHT)
	var facts := { "behavior": "idle", "look": Vector2(-80, 40) }
	_hold(p, 0.3, facts)
	fails += _ok(_apart(_way(p), 0.0) < 1.0, "something behind it: its head goes first")
	_hold(p, 1.5, facts)
	fails += _ok(_apart(_way(p), 0.0) > 90.0 and _apart(_way(p), rad_to_deg((facts.look as Vector2).angle())) <= 78.0, "then it turns round to see it")
	fails += _ok(is_equal_approx(fposmod(_way(p) + 0.001, 45.0), 0.001) or fposmod(_way(p) + 0.01, 45.0) < 0.02, "and stands in one of its eight ways")
	fails += _ok(p.facing % 2 == 0 and p.stride == 0.0, "its feet at rest again")
	# It has come round in front of you, as it always does when you stop (L-12): the look is the point of it.
	var h := _pose(Vector2.UP)
	_hold(h, 0.3, { "behavior": "way", "velocity": Vector2(0, -60), "look": Vector2(0, -80) })
	_hold(h, 0.7, { "behavior": "way", "look": Vector2(-60, 10) })
	fails += _ok(_apart(_way(h), 170.0) < 60.0, "in one of its habits it turns to what it looks at straight away (%d)" % _way(h))
	return fails


static func _test_a_glance_is_only_its_head() -> int:
	var fails := 0
	var far_round := { "behavior": "want", "look": Vector2.from_angle(deg_to_rad(115)) * 90.0 }
	var p := _pose(Vector2(1, 1))   # three-quarters on to us, and that's as far to its right as it can see
	_hold(p, 1.4, far_round)
	fails += _ok(_apart(_way(p), 45.0) < 1.0 and p.dials[LivePose.HEAD_YAW] <= -60.0, "a glance a long way round is only its head")
	_hold(p, 2.0, far_round)
	fails += _ok(_apart(_way(p), 90.0) < 1.0 and p.dials[LivePose.HEAD_YAW] >= -36.0, "if it goes on looking, its body comes round and its neck is at ease")
	# Whatever it's looking at, it settles on one way to stand and keeps to it.
	var most := 0
	for i in 24:
		var q := _pose(Vector2.from_angle((i % 8) * PI / 4.0))
		var turns := 0
		var was := false
		for n in int(20.0 / DT):
			q.update(DT, { "behavior": "want", "look": Vector2.from_angle(i * 0.7) * 90.0 })
			if q._turning and not was:
				turns += 1
			was = q._turning
		most = maxi(most, turns)
	fails += _ok(most == 1, "and it does that once, not again and again (%d)" % most)
	return fails


static func _test_it_keeps_its_face_to_you() -> int:
	var worst := 0.0
	for way in 8:
		for look_way in 8:
			var ahead := Vector2.from_angle(way * PI / 4.0)
			var p := _pose(ahead)
			_hold(p, 5.0, { "behavior": "wander", "look": Vector2.from_angle(look_way * PI / 4.0) * 90.0 })
			worst = maxf(worst, _apart(_way(p), 90.0))
	return _ok(worst < 136.0, "standing, it never ends up with its back square to the viewer (at most %d degrees round)" % worst)


## Which way its head is drawn turned, on the ground (degrees).
static func _head_way(p: LivePose) -> float:
	return _way(p) - p.dials[LivePose.HEAD_YAW]


static func _test_its_face_stays_in_view() -> int:
	var hidden := 0
	var behind := 0.0
	var misled := 0.0
	for deg in range(0, 360, 10):
		var look := Vector2.from_angle(deg_to_rad(deg)) * 90.0
		var p := _pose(RIGHT)
		_hold(p, 5.0, { "behavior": "wander", "look": look })
		if _apart(deg, 90.0) <= 132.0:
			hidden += int(_apart(_head_way(p), 90.0) > 80.0)
		elif _apart(deg, 90.0) >= 142.0:
			behind = maxf(behind, _apart(_head_way(p), deg))
		var q := _pose(RIGHT)
		_hold(q, 5.0, { "behavior": "idle", "look": look, "listen": 1.0 })
		misled = maxf(misled, _apart(_head_way(q), deg))
	var fails := _ok(hidden == 0, "whatever it looks at before it or to its side, you can see its face")
	fails += _ok(behind <= 12.0, "what's behind it, it turns right round to (%d degrees off at most)" % behind)
	return fails + _ok(misled <= 36.0, "listening, its head tells you truly where to go (%d degrees off at most)" % misled)


static func _test_walking_with_you() -> int:
	var fails := 0
	var p := _pose(RIGHT)
	var at_you := 0
	var ahead := 0
	var off_course := 0.0
	var up := 0.0
	for i in 160:
		p.update(1.0 / 16.0, { "behavior": "follow", "velocity": RIGHT, "look": Vector2(8, 34), "you": Vector2(8, 34), "at_you": true })
		off_course = maxf(off_course, _apart(_way(p), 0.0))
		if p.dials[LivePose.HEAD_YAW] < -40.0:
			at_you += 1
			up = minf(up, p.dials[LivePose.HEAD_PITCH])
		elif _apart(_head_way(p), 0.0) < 25.0:
			ahead += 1
	fails += _ok(off_course < 1.0, "walking beside you, its body goes where it's going")
	fails += _ok(at_you > 20 and ahead > 40, "its head turns to you and back to the road (%d and %d of 160)" % [at_you, ahead])
	fails += _ok(up <= -16.0, "and up, when you're close")
	return fails


static func _test_it_never_hides_its_own_ears() -> int:
	var highest := {}
	for way in [DOWN, RIGHT, UP]:
		var p := _pose(way)
		highest[way] = 90.0
		for i in 160:
			p.update(1.0 / 16.0, { "behavior": "follow", "velocity": way, "look": way * 0.4, "you": way * 0.4, "at_you": true, "mood": Vector3(0.2, 0.0, 0.0) })
			highest[way] = minf(highest[way], p.dials[LivePose.HEAD_PITCH])
	return _ok(highest[DOWN] <= -16.0 and highest[RIGHT] <= -16.0 and highest[UP] >= 0.0, \
		"it looks up at you, except walking away from the viewer, where that would hide its ears (%d, %d, %d)" % [highest[DOWN], highest[RIGHT], highest[UP]])


static func _test_its_feet_keep_up_with_the_ground() -> int:
	var fails := 0
	for speed in [45.0, 70.0, 100.0]:
		var p := _pose(RIGHT)
		var steps := 0
		var last := 0
		for i in 160:
			p.update(1.0 / 16.0, { "behavior": "follow", "velocity": Vector2(speed, 0), "look": RIGHT })
			steps += posmod(p.frame - last, 8)
			last = p.frame
		var strides := steps / 8.0
		var want: float = speed * 10.0 / float(_cfg()["stride_px"])
		fails += _ok(absf(strides - want) <= 1.0, "at %d px/s its feet cover the ground (%.1f strides in 10 s, %.1f wanted)" % [speed, strides, want])
	return fails


# ── sitting, lying down, getting up ──

static func _test_it_sits_and_lies_down() -> int:
	var fails := 0
	var with_you := { "behavior": "idle", "look": DOWN, "you": DOWN, "at_you": true, "staying": 8.0 }
	var p := _pose(DOWN)
	_hold(p, 1.0, with_you)
	fails += _ok(p.posture() == "standing", "it stands a moment first")
	_hold(p, 2.5, with_you)
	fails += _ok(p.posture() == "sitting", "then it sits down with you, if it means to stay")
	_hold(p, 2.0, _but(with_you, { "staying": 0.4 }))
	fails += _ok(p.posture() == "sitting", "and stays sitting till it goes")
	var off := _pose(DOWN)
	_hold(off, 6.0, _but(with_you, { "staying": 2.0 }))
	fails += _ok(off.posture() == "standing", "not when it's about to be off again")
	var busy := _pose(DOWN)
	_hold(busy, 8.0, _but(with_you, { "behavior": "want" }))
	fails += _ok(busy.posture() == "standing", "nor while it's asking something of you")
	_hold(busy, 6.0, _but(with_you, { "behavior": "want" }))
	fails += _ok(busy.posture() == "sitting", "though if that takes for ever it waits sitting down")
	var stirred := _pose(DOWN)
	_hold(stirred, 14.0, _but(with_you, { "mood": Vector3(0.1, 0.7, 0.0) }))
	fails += _ok(stirred.posture() == "standing", "nor when it's too stirred up to")
	var r := _pose(DOWN)
	var sat_first := false
	for i in 24:
		r.update(DT, { "behavior": "rest", "rest": true, "look": DOWN })
		if r.posture() == "sitting":
			sat_first = true
	fails += _ok(sat_first and r.posture() == "lying", "a rest: down by way of sitting")
	var away := _pose(UP)
	_hold(away, 3.0, { "behavior": "rest", "rest": true, "look": UP })
	fails += _ok(away.posture() == "lying" and _apart(_way(away), 90.0) < 91.0, "turning about first, if its back was to us")
	return fails


static func _test_setting_off_waits_for_nothing() -> int:
	var fails := 0
	for start in ["lying", "sitting", "bowing"]:
		var p := _pose(RIGHT)
		if start == "lying":
			_hold(p, 20.0, { "behavior": "rest", "rest": true, "look": RIGHT })
		elif start == "sitting":
			_hold(p, 14.0, { "behavior": "idle", "look": RIGHT })
		else:
			_hold(p, 0.5, { "behavior": "frisk", "velocity": RIGHT * 2.0, "look": RIGHT })
			_hold(p, 0.5, { "behavior": "idle", "look": RIGHT })
		var was := p.posture()
		p.update(1.0 / 16.0, { "behavior": "come", "velocity": RIGHT, "look": RIGHT })
		var legs := p.stride
		_hold(p, 0.25, { "behavior": "come", "velocity": RIGHT, "look": RIGHT })
		fails += _ok(was == start and legs == 1.0 and p.posture() == "walking", "called while %s, its legs go at once and it's up in a quarter of a second" % was)
	return fails


static func _test_a_stretch_and_a_bow() -> int:
	var fails := 0
	var p := _pose(RIGHT)
	_hold(p, 20.0, { "behavior": "rest", "rest": true, "look": RIGHT })
	_hold(p, 0.6, { "behavior": "idle", "look": RIGHT })
	fails += _ok(p.posture() == "stretching", "up from a proper rest with nowhere to be: a stretch")
	_hold(p, 1.5, { "behavior": "idle", "look": RIGHT })
	fails += _ok(p.posture() == "standing", "and that's over soon")
	var brief := _pose(RIGHT)
	_hold(brief, 3.0, { "behavior": "rest", "rest": true, "look": RIGHT })
	_hold(brief, 0.6, { "behavior": "idle", "look": RIGHT })
	fails += _ok(brief.posture() == "standing", "not after a brief one")
	var f := _pose(RIGHT)
	_hold(f, 1.0, { "behavior": "frisk", "velocity": Vector2(0, -160), "look": DOWN, "you": DOWN, "at_you": true })
	var bowed := false
	for i in 24:
		f.update(DT, { "behavior": "idle", "look": DOWN, "you": DOWN, "at_you": true })
		if f.posture() == "bowing":
			bowed = bowed or _apart(_way(f), 90.0) <= 46.0
	fails += _ok(bowed, "a dash round you ends in a play bow, to you")
	return fails


# ── what it feels ──

static func _test_it_wears_its_mood() -> int:
	var fails := 0
	var tails := {}
	var heads := {}
	var ears := {}
	var wags := {}
	for m in [["plain", Vector3.ZERO], ["glad", Vector3(0.25, 0.1, 0.1)], ["low", Vector3(-0.25, -0.1, -0.1)], ["unsure", Vector3(-0.05, 0.1, -0.3)]]:
		var p := _pose(DOWN)
		var wag := 0.0
		for i in 30:
			p.update(DT, { "behavior": "want", "look": DOWN * 0.6, "you": DOWN * 0.6, "at_you": true, "mood": m[1] })
			if i > 12:
				wag = maxf(wag, absf(p.dials[LivePose.WAG]))
		tails[m[0]] = p.dials[LivePose.TAIL_1]
		heads[m[0]] = p.dials[LivePose.HEAD_PITCH]
		ears[m[0]] = p.dials[LivePose.EARS_OUT]
		wags[m[0]] = wag
	fails += _ok(tails["glad"] > tails["plain"] and tails["plain"] > tails["low"] and tails["plain"] > tails["unsure"], "its tail is up when it's glad and down when it isn't (%d, %d, %d, %d)" % [tails["glad"], tails["plain"], tails["low"], tails["unsure"]])
	fails += _ok(heads["low"] > heads["plain"] and ears["low"] > ears["plain"] and ears["unsure"] > ears["plain"], "its head and ears droop when it's low, and its ears when it's unsure")
	fails += _ok(wags["glad"] >= 9.0 and wags["plain"] == 0.0 and wags["low"] == 0.0, "it wags when it's glad, only then")
	return fails


static func _test_pets() -> int:
	var fails := 0
	var pet := { "behavior": "pet", "look": DOWN * 0.3, "you": DOWN * 0.3, "at_you": true }
	var p := _pose(DOWN)
	p.cue("love")
	_hold(p, 0.5, pet)
	fails += _ok(p.dials[LivePose.SHUT] == 1.0 and p.dials[LivePose.HEAD_PITCH] < 0.0, "a pet it likes: eyes shut, head up into your hand")
	var q := _pose(DOWN)
	_hold(q, 0.5, pet)
	fails += _ok(q.dials[LivePose.SHUT] == 0.0 and q.dials[LivePose.EARS] < 0.0 and q.dials[LivePose.TAIL_1] < 0.0, "one it wasn't ready for: ears back, tail down")
	_hold(q, 2.0, { "behavior": "idle", "look": DOWN, "you": DOWN, "at_you": true })
	fails += _ok(q.dials[LivePose.EARS] >= 0.0, "soon forgotten")
	return fails


static func _test_pointing_and_sleep() -> int:
	var fails := 0
	var p := _pose(DOWN)
	_hold(p, 1.5, { "behavior": "idle", "point": 1.0, "point_to": Vector2(-60, -60), "look": Vector2(-60, -60) })
	fails += _ok(_apart(_way(p), -135.0) < 1.0, "on point, its whole body says where")
	fails += _ok(maxf(p.dials[LivePose.PAW_L], p.dials[LivePose.PAW_R]) == 1.0 and p.dials[LivePose.WAG] == 0.0, "a paw up, its tail still")
	var l := _pose(DOWN)
	var tilted := 0.0
	for i in 40:
		l.update(DT, { "behavior": "idle", "listen": 1.0, "look": DOWN })
		tilted = maxf(tilted, absf(l.dials[LivePose.HEAD_ROLL]))
	fails += _ok(tilted >= 16.0, "listening, it cocks its head")
	var s := _pose(DOWN)
	_hold(s, 3.0, { "behavior": "idle", "asleep": true, "look": RIGHT })
	var open := 0
	for i in 60:
		s.update(DT, { "behavior": "idle", "asleep": true, "look": RIGHT })
		if s.dials[LivePose.SHUT] < 1.0:
			open += 1
	fails += _ok(open == 0 and s.posture() == "lying", "asleep, its eyes stay shut")
	return fails


static func _test_backing_up() -> int:
	var fails := 0
	var p := _pose(RIGHT)
	var facts := { "behavior": "guide", "velocity": Vector2(-60, 0), "face": Vector2(20, 0), "look": Vector2(20, 0) }
	_hold(p, 0.5, facts)
	var a := p.frame
	p.update(DT, facts)
	var back := posmod(a - p.frame, 8)
	fails += _ok(_apart(_way(p), 0.0) < 1.0 and back > 0 and back < 4, "backing up it faces what it's dragging, and its legs go the other way")
	return fails


# ── drawing it ──

static func _test_the_perspective_view() -> int:
	var p := _pose(RIGHT)
	p.update(DT, { "behavior": "wander", "velocity": RIGHT, "look": RIGHT, "view_yaw": 0.0 })
	var above := p.facing
	p.update(DT, { "behavior": "wander", "velocity": RIGHT, "look": RIGHT, "view_yaw": PI * 0.5 })
	return _ok(above == 0 and p.facing == 12, "seen from another side, it's drawn from that side")


static func _test_holding_still_is_cheap() -> int:
	var fails := 0
	var p := _pose(DOWN)
	_hold(p, 2.0, { "behavior": "want", "look": DOWN })
	var n := _hold(p, 30.0, { "behavior": "want", "look": DOWN })
	fails += _ok(n > 10 and n < 120, "standing about for 30 s it breathes and blinks, in %d new pictures (360 poses)" % n)
	var off := 0
	for i in LivePose.COUNT:
		var steps: float = p.dials[i] / LivePose.STEPS[i]
		if absf(steps - roundf(steps)) > 0.01:
			off += 1
	fails += _ok(off == 0, "every dial stands on a step")
	return fails


static func _test_same_seed_same_poses() -> int:
	var a := _pose(DOWN)
	var b := _pose(DOWN)
	var same := true
	for i in 400:
		var t := i * DT
		var facts := { "behavior": "wander", "velocity": Vector2.from_angle(t) * (60.0 if int(t) % 7 < 3 else 0.0), "look": Vector2.from_angle(t * 0.7) * 60.0, "at_you": int(t) % 2 == 0, "you": Vector2(30, 20), "mood": Vector3(sin(t) * 0.3, 0.0, 0.0) }
		a.update(DT, facts)
		b.update(DT, facts)
		same = same and a.dials == b.dials and a.facing == b.facing and a.frame == b.frame
	return _ok(same, "the same facts and seed give the same poses")


# ── the bones ──

## Every animal with a "live" block. (LiveRig.has is what the game asks.)
static func _models() -> Array:
	var out := []
	for f in DirAccess.get_files_at(LiveRig.DIR):
		if f.ends_with(".json") and LiveRig.has(f.get_basename()):
			out.append(f.get_basename())
	return out


static func _test_every_model_answers_every_dial() -> int:
	var fails := 0
	fails += _ok(_models().has("fox") and not LiveRig.has("cat") and not LiveRig.has(""), "the fox has a model; a shape without one says so")
	for m in _models():
		var bones: Dictionary = LiveRig._kind(m).data["live"]["bones"]
		var used := {}
		for bone in bones:
			for channel in bones[bone]:
				for dial in bones[bone][channel]:
					used[dial] = true
		var missing := []
		for dial in LivePose.DIALS:
			if not used.has(dial):
				missing.append(dial)
		var strange := []
		for dial in used:
			if not LivePose.DIALS.has(dial):
				strange.append(dial)
		fails += _ok(missing.is_empty() and strange.is_empty(), "the %s answers every dial, and no others %s" % [m, str(missing + strange) if missing.size() + strange.size() > 0 else ""])
		var k: LiveRig.Kind = LiveRig._kind(m)
		fails += _ok(k.bones.size() == bones.size() and k.walk_frames == 8 and k.gaps.size() == LiveRig.HEADINGS, "it has all its bones, its stride and where its feet land each way")
	return fails


## Yours is drawn live and a friend's from its sheet: seen from the side, both have their face a little toward us, by the
## same amount.
static func _test_the_sheet_turns_its_head_alike() -> int:
	var fails := 0
	if not bool(_cfg().get("enabled", false)):   # nobody is drawn live just now, so there are no two to match
		print("  (drawing live is off: the sheets are left as they are)")
		return fails
	for species in _models():
		var kind := WorldData.load_json(LiveRig.DIR + species + ".json")
		for f: Array in kind["facings"]:
			var p := _pose(Vector2.from_angle(deg_to_rad(90.0 - float(f[1]))))
			_hold(p, 0.6, { "behavior": "wander", "velocity": Vector2.from_angle(p.heading) * 40.0 })
			var turned := float(f[2]) if f.size() > 2 else 0.0
			fails += _ok(is_equal_approx(p.dials[LivePose.HEAD_YAW], turned), "walking %s, %s's head is turned %d degrees, live and in its sheet" % [String(f[0]).replace("_", " and "), species, absf(turned)])
	return fails


static func _bone_in_model(skel: Skeleton3D, bone: int) -> Transform3D:
	var at := skel.get_bone_pose(bone)
	var up := skel.get_bone_parent(bone)
	return at if up < 0 else _bone_in_model(skel, up) * at


static func _test_bones_go_where_godot_puts_them() -> int:
	var fails := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for m in _models():
		var rig := LiveRig.make(m)
		var dials := PackedFloat32Array()
		dials.resize(LivePose.COUNT)
		var worst := 0.0
		for n in 12:
			for i in LivePose.COUNT:
				dials[i] = rng.randf_range(0.0, 1.0) if i <= LivePose.PAW_R else rng.randf_range(-40.0, 40.0)
			dials[LivePose.BREATH] = 0.0
			dials[LivePose.BLINK] = 0.0
			dials[LivePose.SHUT] = 0.0
			rig._pose(dials, 1.0, n % 8)
			for i in rig.kind.bones.size():
				var b: LiveRig.Bone = rig.kind.bones[i]
				var there := _bone_in_model(rig._skel, b.index).basis.get_rotation_quaternion()
				worst = maxf(worst, rad_to_deg(there.angle_to(rig._turned[i].normalized())))
		fails += _ok(worst < 0.2, "the %s's bones end up where they were meant to (%.2f degrees out)" % [m, worst])
		rig.free()
	return fails


## A graphics chip that can't draw it must not leave you with an invisible companion: a picture that isn't one is told
## from one that is.
static func _test_it_knows_a_picture_when_it_sees_one() -> int:
	var coats: Array = LiveRig._kind("fox").data["variants"]
	var sheet := (load("res://assets/pals/fox_0.png") as Texture2D).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	# the sheet is drawn smooth and the live picture isn't: each pixel in the nearest of the coat's own colours is what it draws
	var coat := []
	for role in coats[0]:
		if String(coats[0][role]).begins_with("#"):
			coat.append(Color.html(String(coats[0][role])))
	var fox := sheet.get_region(Rect2i(PalView.portrait_rect(PalView.sheet_info("fox", 0)["sheet"], "down")))
	for y in fox.get_height():
		for x in fox.get_width():
			var c := fox.get_pixel(x, y)
			var best: Color = coat[0]
			for k: Color in coat:
				if Vector3(c.r - k.r, c.g - k.g, c.b - k.b).length() < Vector3(c.r - best.r, c.g - best.g, c.b - best.b).length():
					best = k
			fox.set_pixel(x, y, Color(best, 1.0 if c.a >= 0.5 else 0.0))
	var fails := _ok(LiveRig.is_a_picture(fox, coats[0]), "a red fox is a picture of a red fox")
	fails += _ok(not LiveRig.is_a_picture(fox, coats[1]), "and not of an arctic one")
	var blank := Image.create(44, 44, false, Image.FORMAT_RGBA8)
	fails += _ok(not LiveRig.is_a_picture(blank, coats[0]) and not LiveRig.is_a_picture(null, coats[0]), "nothing at all isn't one")
	blank.fill(Color.html(String(coats[0]["outline"])))
	fails += _ok(not LiveRig.is_a_picture(blank, coats[0]), "nor is a black square")
	return fails
