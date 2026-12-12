class_name CompanionPose
extends RefCounted
## Which SMALL ACT the companion's body is showing (A-3 in docs/companion-design.md): sitting,
## sniffing the ground, stretching, lying down. The brain decides what it does (follow, potter,
## rest); this decides how a still body carries it. Pure rules over a few facts, so it runs the
## same for your own companion and for a friend's seen from outside, and can be tested with no
## scene. The drawing (PalSprite, the sheet's pose columns) only shows what this names.
##
##   * It LIES DOWN when the mind has settled it (resting by you, its favourite place, a nap).
##   * Getting up from lying, if it isn't off at once, it STRETCHES first, once.
##   * Standing still a few seconds beside you, it SITS (sooner when tired), and stays sat until it
##     moves. Never while you are walking away: a sit says "we've stopped".
##   * Arrived somewhere on a potter of its own, it SNIFFS about for a moment.
##
## Any movement ends an act at once. Tuned by the "poses" block in data/companion.json.

var pose := ""          # "", "sit", "sniff", "stretch", "lie"
var held := 0.0         # seconds the current act has been shown (the sprite's animation clock)

var _cfg: Dictionary
var _still := 0.0       # seconds the body has stood still
var _was_lying := false
var _sniffed := false   # one sniff per stop


func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg


## facts: moving (the body is travelling), lying (the mind has settled it down), behavior (the mind's
## behaviour, "" when unknown: a friend's companion), player_moving, energy (0..1, 1 when unknown),
## has (the acts this animal's art can show). Returns the act to show, "" for none.
func update(delta: float, facts: Dictionary) -> String:
	var has: Array = facts.get("has", [])
	var want := ""
	if not bool(_cfg.get("enabled", true)) or has.is_empty():
		want = ""
	elif bool(facts.get("moving", false)):
		_still = 0.0
		_sniffed = false
		_was_lying = false
		want = ""
	else:
		_still += delta
		var lying := bool(facts.get("lying", false))
		var behavior := String(facts.get("behavior", ""))
		if lying:
			want = "lie"
		elif _was_lying or (pose == "stretch" and held < float(_cfg.get("stretch_time", 1.5))):
			# Up from lying: a stretch, played through once.
			want = "stretch"
		elif pose == "sit":
			want = "sit" if not bool(facts.get("player_moving", false)) or behavior == "" else ""
		elif behavior in (_cfg.get("sniff_behaviors", ["wander"]) as Array):
			if not _sniffed and _still >= float(_cfg.get("sniff_after", 0.3)):
				want = "sniff"
		elif behavior == "" or behavior in (_cfg.get("sit_behaviors", ["idle", "follow"]) as Array):
			var wait := lerpf(float(_cfg.get("sit_after_tired", 1.2)), float(_cfg.get("sit_after", 3.0)), clampf(float(facts.get("energy", 1.0)), 0.0, 1.0))
			if _still >= wait and not bool(facts.get("player_moving", false)):
				want = "sit"
		if pose == "sniff" and want == "sniff" and held >= float(_cfg.get("sniff_time", 2.0)):
			want = ""
			_sniffed = true
		_was_lying = lying
	if want != "" and not has.has(want):
		want = ""
	if want != pose:
		if pose == "sniff":
			_sniffed = true
		pose = want
		held = 0.0
	else:
		held += delta
	return pose
