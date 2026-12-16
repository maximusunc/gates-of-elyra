class_name CompanionComposer
extends RefCounted
## COMPOSED BEHAVIOUR (M-4 in docs/companion-design.md, "One mind"). A small set of PIECES and a
## chooser that chains two or three of them toward what the companion wants right now, coloured by
## its mood. Nobody writes the chains: "walk to the well, sniff it, call you over, show you" and
## "come to you, circle you, lie down" both fall out of the same search. Pure logic, no nodes.
##
## It is for the companion's OWN time only. Orders, leads, routes and the secrets' mechanics are
## the existing actions and are walked exactly as authored (always competent); a chain is dropped
## the moment an order comes, or you walk on.
##
## PIECES (each takes a target: "you", or a thing / creature / place near you):
##   go_to     walk to it                      look_at   stand and look at it (from where it is)
##   sniff     nose right up to a thing        circle    trot a loop round it
##   call      look to you: come and see       wait      wait for you to come (after a call)
##   show      look from it to you and back    lie_down  lie down where it is
##
## PLANNING is a shallow search (`max_steps`, a small beam) over a tiny model of the moment: where it
## is, whether you are with it, and its four needs. Each piece says when it can be done, how long it
## takes and what it does to the needs; a chain scores by how much it eases what is pressing, times
## the mood's liking for each piece, less the time it takes.
##
## What needs art (a sniffing pose, carrying something in its mouth) is logic only here: the body
## stands at the thing with its ears up. There is no "carry" piece yet: nothing in a world can be
## picked up by it.

const PIECES := ["go_to", "look_at", "sniff", "circle", "call", "wait", "show", "lie_down"]

var chain: Array = []        # [{ piece, target }]
var step := 0
var came := 0                # after a wait: 1 you came, -1 you didn't, 0 not asked

var _cfg: Dictionary = {}
var _targets: Dictionary = {}   # id -> { id, kind, pos, appeal, new, tags }
var _t := 0.0
var _started := false
var _angle := 0.0
var _swept := 0.0
var _cooldown := 0.0
var _consider := 0.0
var _result := ""
var _done_steps: Array = []     # pieces finished this chain, for the caller to spend needs by
var _seen: Dictionary = {}      # target id -> times it has been to it this visit


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg
	_consider = _num("first_after", 20.0)


func enabled() -> bool:
	return bool(_cfg.get("enabled", false))


func _num(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


func _piece(name: String) -> Dictionary:
	var p: Variant = (_cfg.get("pieces", {}) as Dictionary).get(name, {})
	return p if p is Dictionary else {}


func active() -> bool:
	return not chain.is_empty()


func arrive() -> void:
	drop("arrived")
	_seen = {}
	_cooldown = 0.0
	_consider = _num("first_after", 20.0)


# ---- planning -----------------------------------------------------------------------------------

## Whether `piece` can be done on `target` in planning state `st`.
## st: { at (target id or ""), with_you (bool), called (bool), needs { curiosity, closeness, play, energy }, did {} }.
static func can(piece: String, target: Dictionary, st: Dictionary) -> bool:
	var id := String(target["id"])
	var kind := String(target["kind"])
	var you := kind == "you"
	if (st["did"] as Dictionary).has(piece + ":" + id):
		return false
	match piece:
		"go_to":
			return String(st["at"]) != id
		"look_at":
			# One look a chain: three looks in a row is just standing there.
			return not you and String(st["at"]) != id and not (st["did"] as Dictionary).has("look_at")
		"sniff":
			return String(st["at"]) == id and (kind == "thing" or kind == "place")
		"circle":
			return String(st["at"]) == id and kind != "place"
		"call":
			return String(st["at"]) == id and not you and not bool(st["with_you"]) and not bool(st["called"])
		"wait":
			return String(st["at"]) == id and bool(st["called"]) and not bool(st["with_you"])
		"show":
			return String(st["at"]) == id and not you and bool(st["with_you"])
		"lie_down":
			return String(st["at"]) == id and (you or kind == "place")
	return false


## What doing it leaves: the new state, the seconds it takes and how much it eased.
## `ctx`: { walk (px/s), come (0..1, the chance you come when called), weights { piece: scale } }.
func apply(piece: String, target: Dictionary, st: Dictionary, ctx: Dictionary) -> Dictionary:
	var p := _piece(piece)
	var needs: Dictionary = (st["needs"] as Dictionary).duplicate()
	var out := { "at": st["at"], "with_you": st["with_you"], "called": st["called"], "needs": needs,
		"did": (st["did"] as Dictionary).duplicate(), "pos": st["pos"] }
	out["did"][piece + ":" + String(target["id"])] = true
	out["did"][piece] = true
	var time := float(p.get("time", 2.0))
	var you := String(target["kind"]) == "you"
	var worth := 1.0 if you else float(target.get("appeal", 1.0)) * lerpf(float(p.get("old", 0.4)), 1.0, float(target.get("new", 1.0)))
	match piece:
		"go_to":
			time = (st["pos"] as Vector2).distance_to(target["pos"]) / maxf(float(ctx.get("walk", 64.0)), 1.0)
			out["at"] = String(target["id"])
			out["pos"] = target["pos"]
			out["with_you"] = you or bool(target.get("by_you", false))
			out["called"] = false
		"call":
			out["called"] = true
		"wait":
			# In the plan, you come if it thinks you probably will.
			out["with_you"] = float(ctx.get("come", 0.5)) >= _num("come_trust", 0.45)
			time *= lerpf(1.0, 0.5, float(ctx.get("come", 0.5)))
	# What it eases: each need by its share, never past what is there.
	var eased := 0.0
	var eases: Dictionary = p.get("eases", {})
	for need in eases:
		var amount := float(eases[need]) * worth
		if need == "closeness" and not bool(out["with_you"]):
			amount = 0.0
		var level := float(needs.get(need, 0.0))
		var press := (1.0 - level) if need == "energy" else level
		var got := minf(absf(amount), press)
		needs[need] = (level + got) if need == "energy" else (level - got)
		eased += got * press
	var weight := float((ctx.get("weights", {}) as Dictionary).get(piece, 1.0))
	return { "state": out, "time": time, "gain": eased * weight }


## How much the mood likes each piece right now: { piece: scale }. `lift` is the feelings' shown()
## (valence, arousal, security), all 0 in its ordinary mood, when every scale is exactly 1.
func weights(lift: Vector3) -> Dictionary:
	var out := {}
	for name in PIECES:
		var m: Dictionary = _piece(name).get("mood", {})
		out[name] = clampf(1.0 + float(m.get("v", 0.0)) * lift.x + float(m.get("a", 0.0)) * lift.y + float(m.get("s", 0.0)) * lift.z,
			_num("weight_low", 0.3), _num("weight_high", 2.0))
	return out


## The best few chains from here. facts: { pos (the companion's), with_you (bool), needs {}, targets
## [{ id, kind, pos, appeal, new, by_you }], walk, come, lift (Vector3) }. Returns [{ chain, score }],
## best first.
func plan(facts: Dictionary) -> Array:
	var ctx := { "walk": float(facts.get("walk", 64.0)), "come": float(facts.get("come", 0.5)),
		"weights": weights(facts.get("lift", Vector3.ZERO)) }
	var targets: Array = facts.get("targets", [])
	var start := { "at": "you" if bool(facts.get("with_you", false)) else "", "with_you": bool(facts.get("with_you", false)),
		"called": false, "needs": (facts.get("needs", {}) as Dictionary).duplicate(), "did": {}, "pos": facts.get("pos", Vector2.ZERO) }
	var beam: Array = [{ "state": start, "chain": [], "gain": 0.0, "time": 0.0 }]
	var found: Array = []
	var width := int(_num("beam", 8.0))
	var cost := _num("time_cost", 0.004)
	for depth in int(_num("max_steps", 3.0)):
		var next: Array = []
		for node in beam:
			if not (node["chain"] as Array).is_empty() and String(node["chain"][-1]["piece"]) == "lie_down":
				continue   # lying down ends a chain
			for t in targets:
				for piece in PIECES:
					if not can(piece, t, node["state"]):
						continue
					var r := apply(piece, t, node["state"], ctx)
					var c: Array = (node["chain"] as Array).duplicate()
					c.append({ "piece": piece, "target": String(t["id"]) })
					var n := { "state": r["state"], "chain": c, "gain": float(node["gain"]) + float(r["gain"]),
						"time": float(node["time"]) + float(r["time"]) }
					n["score"] = float(n["gain"]) - cost * float(n["time"])
					next.append(n)
		next.sort_custom(func(a, b): return float(a["score"]) > float(b["score"]))
		beam = next.slice(0, width)
		for n in beam:
			# A chain has to END somewhere (not on a walk, a call or a wait that leads to nothing) and DO
			# something: looking alone is what its eyes do anyway.
			var last := String(n["chain"][-1]["piece"])
			var did: Dictionary = n["state"]["did"]
			var does := did.has("sniff") or did.has("circle") or did.has("show") or did.has("lie_down")
			if does and (n["chain"] as Array).size() >= int(_num("min_steps", 2.0)) and last != "go_to" and last != "call" and last != "wait":
				found.append({ "chain": n["chain"], "score": float(n["score"]) })
	found.sort_custom(func(a, b): return float(a["score"]) > float(b["score"]))
	return found


## Every frame, whatever it is doing: the pauses between chains run down.
func tick(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_consider = maxf(0.0, _consider - delta)


## While no chain runs and the moment allows one. facts: plan()'s, plus { roll, roll_b, chance (0..1) }.
## Returns true when a chain has just begun.
func consider(facts: Dictionary) -> bool:
	if not enabled() or _cooldown > 0.0 or _consider > 0.0:
		return false
	_consider = _num("consider_every", 6.0)
	if float(facts.get("roll", 1.0)) >= float(facts.get("chance", 0.5)):
		return false
	# Nothing pressing: don't even look (planning is the costly part, and it would find nothing).
	var needs: Dictionary = facts.get("needs", {})
	var press := maxf(maxf(float(needs.get("curiosity", 0.0)), float(needs.get("closeness", 0.0))),
		maxf(float(needs.get("play", 0.0)), 1.0 - float(needs.get("energy", 1.0))))
	if press < _num("min_press", 0.45):
		return false
	var found := plan(facts)
	if found.is_empty() or float(found[0]["score"]) < _num("min_score", 0.12):
		_consider = _num("consider_every", 6.0) * 3.0   # nothing worth doing just now: look again later
		return false
	# One of the best few, so it isn't the same thing every time.
	var pick := 0
	var top := mini(found.size(), int(_num("choose_from", 3.0)))
	var total := 0.0
	for i in top:
		if float(found[i]["score"]) >= _num("min_score", 0.12):
			total += float(found[i]["score"])
	var at := clampf(float(facts.get("roll_b", 0.0)), 0.0, 0.9999) * total
	for i in top:
		if float(found[i]["score"]) < _num("min_score", 0.12):
			continue
		at -= float(found[i]["score"])
		if at < 0.0:
			pick = i
			break
	chain = found[pick]["chain"]
	step = 0
	came = 0
	_done_steps = []
	_result = ""
	_begin_step()
	_targets = {}
	for t in facts.get("targets", []):
		_targets[String(t["id"])] = t
	return true


func _begin_step() -> void:
	_t = 0.0
	_started = true
	_swept = 0.0


## Stop what it is doing. It asks nothing for a while after.
func drop(why: String) -> void:
	if chain.is_empty():
		return
	chain = []
	_result = why
	_cooldown = maxf(_cooldown, _num("cooldown", 25.0))


## How fresh a target still is to it this visit: 1 the first time, less each time it has been.
func freshness(id: String) -> float:
	return 1.0 / (1.0 + float(_seen.get(id, 0)))


## The pieces finished since this was last asked (for the caller to spend the needs they eased).
func take_done() -> Array:
	var d := _done_steps
	_done_steps = []
	return d


# ---- doing it -----------------------------------------------------------------------------------

## One frame of the chain. facts: { delta, companion_pos, player_pos, walk_speed, run_speed, where
## (Dictionary id -> Vector2, for targets that move) }. Returns { behavior, move_target, speed,
## look_at, reactions, piece, target }.
func act(facts: Dictionary) -> Dictionary:
	var delta := float(facts.get("delta", 0.0))
	var cp: Vector2 = facts["companion_pos"]
	var pp: Vector2 = facts["player_pos"]
	var walk := float(facts.get("walk_speed", 64.0))
	var out := { "behavior": "compose", "move_target": cp, "speed": 0.0, "look_at": pp, "reactions": [], "piece": "", "target": "" }
	if chain.is_empty():
		return out
	var cur: Dictionary = chain[step]
	var piece := String(cur["piece"])
	var tid := String(cur["target"])
	var you := tid == "you"
	var tpos := pp
	if not you:
		var where: Dictionary = facts.get("where", {})
		if where.has(tid):
			tpos = where[tid]
		elif _targets.has(tid):
			tpos = _targets[tid]["pos"]
		else:
			drop("lost")
			return out
	var p := _piece(piece)
	var first := _started
	_started = false
	_t += delta
	out["piece"] = piece
	out["target"] = tid
	out["look_at"] = tpos
	var done := false
	match piece:
		"go_to":
			var off := _num("stand_you", 46.0) if you else _num("stand_off", 26.0)
			var from := cp - tpos
			var stand := tpos + (from.normalized() * off if from.length() > 1.0 else Vector2(off, 0.0))
			if cp.distance_to(stand) <= _num("arrive", 14.0) or cp.distance_to(tpos) <= off:
				done = true
			else:
				out["move_target"] = stand
				out["speed"] = walk * float(p.get("pace", 1.0))
			if _t >= _num("go_max", 14.0):
				drop("too far")
				return out
		"look_at":
			done = _t >= float(p.get("time", 1.6))
		"sniff":
			if first:
				out["reactions"].append("perk")
			var close := _num("sniff_distance", 12.0)
			if cp.distance_to(tpos) > close + 4.0 and _t < 1.5:
				out["move_target"] = tpos + (cp - tpos).normalized() * close
				out["speed"] = walk * 0.6
			done = _t >= float(p.get("time", 2.2))
		"circle":
			var r := _num("circle_radius", 44.0)
			if first:
				_angle = (cp - tpos).angle()
			var stepa := 0.7
			var spot := tpos + Vector2.from_angle(_angle + stepa) * r
			if cp.distance_to(spot) <= 22.0:
				_angle += stepa
				_swept += stepa
				spot = tpos + Vector2.from_angle(_angle + stepa) * r
			out["move_target"] = spot
			out["speed"] = walk * float(p.get("pace", 1.5))
			out["look_at"] = spot
			if _swept >= TAU * float(p.get("turns", 1.0)) or _t >= float(p.get("max_time", 7.0)):
				out["reactions"].append("hop")
				done = true
		"call":
			out["look_at"] = pp
			if first:
				out["reactions"].append("look")
			done = _t >= float(p.get("time", 1.0))
		"wait":
			out["look_at"] = pp if fmod(_t, 2.4) < 1.6 else tpos
			if pp.distance_to(tpos) <= _num("with_you", 110.0):
				came = 1
				out["reactions"].append("hop")
				done = true
			elif _t >= float(p.get("time", 6.0)):
				came = -1
				# You didn't come: whatever needed you is let go, with no fuss.
				drop("you didn't come")
				return out
		"show":
			if first:
				out["reactions"].append("delight")
			out["look_at"] = tpos if fmod(_t, 1.4) < 0.7 else pp
			done = _t >= float(p.get("time", 2.6))
		"lie_down":
			out["behavior"] = "at_rest"
			out["look_at"] = pp
			done = _t >= float(p.get("time", 10.0))
	if done:
		_done_steps.append(cur)
		if piece != "go_to" and piece != "call" and piece != "wait":
			_seen[tid] = int(_seen.get(tid, 0)) + 1
		step += 1
		if step >= chain.size():
			chain = []
			_result = "done"
			_cooldown = _num("cooldown", 25.0)
		else:
			_begin_step()
	return out


func snapshot() -> Dictionary:
	var parts: Array = []
	for i in chain.size():
		parts.append(("[%s %s]" if i == step else "%s %s") % [String(chain[i]["piece"]), String(chain[i]["target"])])
	return { "chain": ", ".join(PackedStringArray(parts)), "cooldown": _cooldown, "last": _result }
