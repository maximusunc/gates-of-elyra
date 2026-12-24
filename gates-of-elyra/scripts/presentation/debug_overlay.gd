class_name DebugOverlay
extends CanvasLayer
## A dev-only on-screen readout of the companion's inner life, so a playtester can
## correlate what they SEE (it's trailing me / wandering off / came to say hi) with
## what the companion is actually thinking (bond, traits, which drive is winning and
## by how much). Pure presentation: it only READS state the logic exposes via
## debug_state() and renders it — it never decides or mutates anything.
##
## Off by default (set in world.tscn). Toggle by tapping the on-screen DBG button
## (wired by the world controller) or pressing F3 on desktop.

@onready var _label: Label = $Readout

var _companion: CompanionView
var _player: PlayerView


## Handed its subjects by the world controller after the scene is wired.
func setup(companion: CompanionView, player: PlayerView) -> void:
	_companion = companion
	_player = player


func toggle() -> void:
	visible = not visible


func _unhandled_key_input(event: InputEvent) -> void:
	# A developer's tool: F3 does nothing unless Developer mode is on.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3 and DevMode.on:
		toggle()


func _process(_delta: float) -> void:
	if not visible or _companion == null:
		return
	var d := _companion.debug_state()
	if d.is_empty():
		_label.text = "companion: waking up..."
		return
	_label.text = _format(d)


func _format(d: Dictionary) -> String:
	var lines: Array = []

	var bond := float(d.get("bond", 0.0))
	lines.append("BOND %4.2f %s" % [bond, _bar(bond)])
	lines.append("behavior: %s" % str(d.get("behavior", "?")))
	lines.append("dist %d   comfort %d   speed %d" % [
		int(round(float(d.get("dist_to_player", 0.0)))),
		int(round(float(d.get("follow_near", 0.0)))),
		int(round(float(d.get("speed", 0.0)))),
	])

	var pg: Variant = d.get("player_goal", {})
	if pg is Dictionary and not (pg as Dictionary).is_empty():
		lines.append("thinks you're going to: %s  (%.2f, by %s)   after: %s" % [
			str(pg.get("id", "")), float(pg.get("confidence", 0.0)), str(pg.get("source", "")), str(d.get("habit_from", ""))])
	else:
		lines.append("thinks you're going to: -   after: %s" % str(d.get("habit_from", "")))
	var fe: Variant = d.get("feelings", {})
	if fe is Dictionary and not (fe as Dictionary).is_empty():
		var mo: Array = fe["mood"]
		lines.append("mood: good %+.2f  stirred %+.2f  sure %+.2f   now: good %+.2f  stirred %+.2f  sure %+.2f   %s" % [
			float(mo[0]), float(mo[1]), float(mo[2]), float(fe["valence"]), float(fe["arousal"]), float(fe["security"]),
			("%s (%s)" % [str(fe["feeling"]), str(fe["cause"])]) if str(fe["feeling"]) != "" else "nothing much"])
	var yo: Variant = d.get("you", {})
	if yo is Dictionary and not (yo as Dictionary).is_empty():
		var lk: Dictionary = yo.get("likes", {})
		var parts: Array = []
		for key in lk:
			parts.append("%s %+.2f" % [str(key), float(lk[key])])
		lines.append("you: seem %s  pace %.2f  restless %.2f   walked past %d   like: %s   answer: %s" % [
			str(yo["seems"]), float(yo["pace"]), float(yo["restless"]), int(yo["passed"]),
			", ".join(PackedStringArray(yo["tastes"])) if not (yo["tastes"] as Array).is_empty() else "-",
			", ".join(PackedStringArray(parts)) if not parts.is_empty() else "-"])
	var bo: Variant = d.get("body", {})
	if bo is Dictionary and (bo as Dictionary).has("sheet"):
		lines.append("body: from its sheet (%s), %s" % [str(bo["sheet"]), "on its feet" if str(d.get("pose", "")) == "" else str(d["pose"])])
	elif bo is Dictionary and not (bo as Dictionary).is_empty():
		lines.append("body: %s   facing %d of 16, head turned %+d" % [str(bo["posture"]), int(bo["facing"]), int(float(bo["head"]))] \
			if bool(bo["drawn"]) else "body: no 3D model of a %s yet" % str(bo["shape"]))
	var xp: Variant = d.get("expects", {})
	if xp is Dictionary and not (xp as Dictionary).is_empty():
		lines.append("expects: %s   here %ds of a usual %s   last surprise: %s   (%d things)" % [
			("staying at %s %ds of a usual %ds (sure %.2f)" % [str(xp["stay"]), int(float(xp["stay_t"])), int(float(xp["stay_usual"])), float(xp["stay_sure"])]) if str(xp["stay"]) != "" else "no stay",
			int(float(xp["visit_t"])), ("%ds (sure %.2f)" % [int(float(xp["visit_usual"])), float(xp["visit_sure"])]) if float(xp["visit_sure"]) > 0.0 else "?",
			str(xp["last"]) if str(xp["last"]) != "" else "-", int(xp["keys"])])
	var co: Variant = d.get("compose", {})
	if co is Dictionary and not (co as Dictionary).is_empty():
		lines.append("doing: %s   next in %ds%s" % [str(co["chain"]) if str(co["chain"]) != "" else "nothing of its own",
			int(float(co["cooldown"])), ("   last: " + str(co["last"])) if str(co["last"]) != "" else ""])
	var wy: Variant = d.get("ways", {})
	if wy is Dictionary and not (wy as Dictionary).is_empty():
		lines.append("its ways (%.1f h together, %d grown)%s" % [float(wy["hours"]), int(wy["grown"]),
			"   now: %s (%s)" % [str(wy["now"]), str(wy["step"])] if str(wy["now"]) != "" else ""])
		for says in wy["says"]:
			lines.append("   " + str(says))
	var tr: Variant = d.get("tries", {})
	if tr is Dictionary and not (tr as Dictionary).is_empty():
		var doing := "%s (%s)" % [str(tr["now"]), str(tr["step"])] if str(tr["now"]) != "" else \
			"seeing what you make of %s" % str(tr["watching"]) if str(tr["watching"]) != "" else \
			"%s, when it can" % str(tr["asked"]) if str(tr["asked"]) != "" else \
			"the same again (%d)" % int(tr["again"]) if int(tr["again"]) > 0 else \
			"nothing for %ds" % int(float(tr["gap"])) if float(tr["gap"]) > 0.0 else "%s, when the moment comes" % (str(tr["wish"]) if str(tr["wish"]) != "" else "something")
		lines.append("tries on you: %s%s   you like: %s   dropped: %s" % [doing, ("   you joined in: %.1f" % float(tr["warmth"])) if float(tr["warmth"]) > 0.0 else "",
			", ".join(PackedStringArray(tr["liked"])) if not (tr["liked"] as Array).is_empty() else "-",
			", ".join(PackedStringArray(tr["dropped"])) if not (tr["dropped"] as Array).is_empty() else "-"])
	var nd: Variant = d.get("needs", {})
	if nd is Dictionary and not (nd as Dictionary).is_empty():
		lines.append("feels: energy %.2f  curiosity %.2f  closeness %.2f  play %.2f   eyes on: %s" % [
			float(nd["energy"]), float(nd["curiosity"]), float(nd["closeness"]), float(nd["play"]),
			str(d.get("gaze", "")) if str(d.get("gaze", "")) != "" else "-"])
	var wn: Variant = d.get("wants", {})
	if wn is Dictionary and not (wn as Dictionary).is_empty():
		var wk := str(wn.get("kind", ""))
		lines.append("wants: %s   asks again in %ds   turned down %d%s" % [
			("%s (%s%s) -> %s, which it %s" % [wk, str(wn["step"]), (" %d" % (int(wn["tug"]) + 1)) if str(wn["step"]) == "ask" else "",
				str(wn["dest"]) if str(wn["dest"]) != "" else "here", str(wn["why"]) if str(wn["why"]) != "" else "needs"]) if wk != "" else "nothing",
			int(float(wn.get("backoff", 0.0))), int(wn.get("declines", 0)),
			("   last: " + str(wn["last"])) if str(wn.get("last", "")) != "" else ""])
	var mm: Variant = d.get("memory", {})
	if mm is Dictionary and not (mm as Dictionary).is_empty():
		var fav: Dictionary = mm.get("favourite", {})
		var so: Dictionary = mm.get("sour", {})
		var me: Dictionary = mm.get("meet", {})
		lines.append("remembers: favourite %s   sour here %s   new ground %.2f   %d places, %d pairs%s" % [
			("%.1f at %s" % [float(fav["strength"]), str((fav["pos"] as Vector2).round())]) if not fav.is_empty() else "-",
			("%.2f" % float(so["strength"])) if not so.is_empty() else "-",
			float(mm.get("newness", 0.0)), int(mm.get("places", 0)), int(mm.get("pairs", 0)),
			("   meeting %.2f" % float(me["familiarity"])) if not me.is_empty() else ""])
	var st: Variant = d.get("style", {})
	if st is Dictionary and not (st as Dictionary).is_empty():
		var pt: Dictionary = st["parts"]
		var be: Dictionary = st["best"]
		lines.append("how you play (%.1f h): still %d%% (%+.1f)  known ground %d%% (%+.1f)  new ground %d%% (%+.1f)  looks %.0f/h (%+.1f)  company %.0f/h (%+.1f)" % [
			float(st["hours"]), roundi(float(pt["settle"][0]) * 100.0), float(pt["settle"][1]), roundi(float(pt["potter"][0]) * 100.0), float(pt["potter"][1]),
			roundi(float(pt["roam"][0]) * 100.0), float(pt["roam"][1]), float(pt["look"][0]), float(pt["look"][1]), float(pt["pack"][0]), float(pt["pack"][1])])
		lines.append("   born %s   fits best: %s, by %.2f of %.2f, for %.1f h of %.0f" % [
			str(st["born"]), str(be.get("species", "-")), float(be.get("by", 0.0)), float(st["margin"]), float(st["ahead"]), float(st["hold_for"])])
	if d.has("form_feeling"):
		var ff: Dictionary = d["form_feeling"]
		var fs: Dictionary = ff.get("strengths", {})
		lines.append("its own animal: %s   shape feels: %s  (calm %.2f  lively %.2f  guard %.2f)" % [
			str(ff.get("own", "")) if str(ff.get("own", "")) != "" else "-",
			str(ff.get("feeling", "")) if str(ff.get("feeling", "")) != "" else "neutral",
			float(fs.get("calm", 0.0)), float(fs.get("lively", 0.0)), float(fs.get("guarding", 0.0)),
		])

	var t: Dictionary = d.get("traits", {})
	lines.append("dispos  cur %.2f  ene %.2f  cli %.2f" % [
		float(t.get("curiosity", 0.0)),
		float(t.get("energy", 0.0)),
		float(t.get("clinginess", 0.0)),
	])
	# The slow identity anchor beneath the live disposition — watch it learn toward how you
	# play and then lock as the bond deepens.
	var idn: Dictionary = d.get("identity", {})
	if not idn.is_empty():
		lines.append("identy  cur %.2f  ene %.2f  cli %.2f" % [
			float(idn.get("curiosity", 0.0)),
			float(idn.get("energy", 0.0)),
			float(idn.get("clinginess", 0.0)),
		])
	# The resting LOOK those slow traits + bond are bending into — the presentation mirror of the
	# evolution (ear perk/relax, idle liveliness, gaze lift, coat warmth, and the size it's grown to).
	var lk: Dictionary = d.get("look", {})
	if not lk.is_empty():
		lines.append("look    ear %+.2f  bnc %+.2f  tail %.2f  eye %.2f  size %.2f  coat %.2f" % [
			float(lk.get("ear", 0.0)),
			float(lk.get("bounce", 0.0)),
			float(lk.get("wag", 0.0)),
			float(lk.get("eye", 0.0)),
			float(lk.get("scale", 1.0)),
			float(lk.get("coat", 0.0)),
		])

	# Mood (2D): the fast feeling overlaying the traits. Signed bars (centered at the
	# resting point's sign), with the trait values mood is actually bending shown beneath.
	var val := float(d.get("mood_valence", 0.0))
	var aro := float(d.get("mood_arousal", 0.0))
	lines.append("mood  val %+.2f %s  aro %+.2f %s" % [
		val, _signed_bar(val), aro, _signed_bar(aro),
	])
	var eff: Dictionary = d.get("effective", {})
	if not eff.is_empty():
		lines.append("  -> eff ene %.2f (raw %.2f)   eff cli %.2f (raw %.2f)" % [
			float(eff.get("energy", 0.0)), float(t.get("energy", 0.0)),
			float(eff.get("clinginess", 0.0)), float(t.get("clinginess", 0.0)),
		])

	# Route-keeping: >0 means the straight line to its target is blocked and it's
	# steering through that many remaining corners of a planned path (see the polyline).
	var nav_corners := int(d.get("nav_corners", 0))
	if nav_corners > 0:
		lines.append("nav  routing %d corner%s" % [nav_corners, "" if nav_corners == 1 else "s"])

	# Each drive's bid this frame, strongest-first, winner starred — the "why".
	var scores: Dictionary = d.get("scores", {})
	var winner := str(d.get("winner", ""))
	var order := ["investigate", "anticipate", "recall", "checkin", "follow", "rest", "frisk", "wander", "idle"]
	var parts: Array = []
	for id in order:
		if scores.has(id):
			var mark := "*" if id == winner else ""
			parts.append("%s %.1f%s" % [_label_for(id), float(scores[id]), mark])
	lines.append("drives  " + "  ".join(parts))

	# Social referencing: when the player seems focused on something, show how strong that
	# read is — the cue that drives the companion's glances and (once bonded) its approach.
	if bool(d.get("has_attended", false)):
		var att := float(d.get("attention_strength", 0.0))
		lines.append("attending to you  %4.2f %s" % [att, _bar(att)])

	var s: Dictionary = d.get("signals", {})
	lines.append("you  explore %.2f  together %.2f  engage %.2f" % [
		float(s.get("explore", 0.0)),
		float(s.get("together", 0.0)),
		float(s.get("engage", 0.0)),
	])
	lines.append("play %s   interactions %d" % [
		_clock(float(d.get("play_seconds", 0.0))),
		int(d.get("interactions", 0)),
	])
	var area := str(d.get("current_area", ""))
	if area != "":
		lines.append("area %s   places known %d" % [area, int(d.get("areas_found", 0))])
	# How much it liked the last thing you showed it (appraisal); -1 until it examines one.
	var appeal := float(d.get("last_appeal", -1.0))
	if appeal >= 0.0:
		lines.append("last appeal %4.2f %s" % [appeal, _bar(appeal)])

	return "\n".join(lines)


func _bar(value: float, cells: int = 10) -> String:
	var filled := int(round(clampf(value, 0.0, 1.0) * cells))
	return "[" + "#".repeat(filled) + "-".repeat(cells - filled) + "]"


# A bar for a -1..1 value with the zero point in the middle: fills left of center for
# negatives, right for positives, so you can read the sign and size of a mood at a glance.
func _signed_bar(value: float, half: int = 6) -> String:
	var v := clampf(value, -1.0, 1.0)
	var mag := int(round(absf(v) * half))
	if v >= 0.0:
		return "[" + "-".repeat(half) + "|" + "#".repeat(mag) + "-".repeat(half - mag) + "]"
	return "[" + "-".repeat(half - mag) + "#".repeat(mag) + "|" + "-".repeat(half) + "]"


func _clock(seconds: float) -> String:
	var total := int(seconds)
	return "%02d:%02d" % [total / 60, total % 60]


func _label_for(id: String) -> String:
	match id:
		"investigate":
			return "invstg"
		"checkin":
			return "checkin"
		_:
			return id
