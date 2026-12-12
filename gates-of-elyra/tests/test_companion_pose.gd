class_name TestCompanionPose
## Tests for CompanionPose (A-3): which small act a still body shows.
##
## Pins the design: lying when the mind settles it, one stretch on the way up, a sit after standing
## still beside a player who has stopped (sooner when tired), a short sniff on arriving at a potter,
## nothing an animal's art can't show, and any movement ends an act at once.

const DT := 0.1
const ALL := ["sit", "sniff", "stretch", "lie"]


static func run_all() -> int:
	var fails := 0
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json")["poses"]
	print("TestCompanionPose")
	fails += _test_sits_when_you_stop(cfg)
	fails += _test_lies_and_stretches(cfg)
	fails += _test_sniffs_on_a_potter(cfg)
	fails += _test_only_what_the_art_has(cfg)
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _run(p: CompanionPose, seconds: float, facts: Dictionary) -> String:
	var out := ""
	var t := 0.0
	while t < seconds:
		out = p.update(DT, facts)
		t += DT
	return out


static func _test_sits_when_you_stop(cfg: Dictionary) -> int:
	var p := CompanionPose.new(cfg)
	var still := { "moving": false, "behavior": "idle", "player_moving": false, "energy": 1.0, "has": ALL }
	var fails := _ok(_run(p, 1.5, still) == "", "just stopped, it stands")
	fails += _ok(_run(p, 2.5, still) == "sit", "a few seconds on, it sits")
	fails += _ok(_run(p, 30.0, still) == "sit" and p.held > 20.0, "and stays sat")
	var walking: Dictionary = still.duplicate()
	walking["moving"] = true
	fails += _ok(_run(p, 0.1, walking) == "", "it is up the moment it moves")
	var tired := CompanionPose.new(cfg)
	var spent: Dictionary = still.duplicate()
	spent["energy"] = 0.0
	fails += _ok(_run(tired, 1.6, spent) == "sit", "a tired one sits almost at once")
	var leaving := CompanionPose.new(cfg)
	var away: Dictionary = still.duplicate()
	away["player_moving"] = true
	fails += _ok(_run(leaving, 8.0, away) == "", "it doesn't sit down while you are walking off")
	var friend := CompanionPose.new(cfg)
	fails += _ok(_run(friend, 4.0, { "moving": false, "behavior": "", "has": ALL }) == "sit", "a friend's companion, seen from outside, sits too")
	return fails


static func _test_lies_and_stretches(cfg: Dictionary) -> int:
	var p := CompanionPose.new(cfg)
	var down := { "moving": false, "lying": true, "behavior": "at_rest", "has": ALL }
	var fails := _ok(_run(p, 0.2, down) == "lie", "settled by the mind, it lies down")
	var up := { "moving": false, "lying": false, "behavior": "idle", "has": ALL }
	fails += _ok(_run(p, 0.2, up) == "stretch", "getting up, it stretches")
	fails += _ok(_run(p, 0.8, up) == "stretch", "for a moment")
	fails += _ok(_run(p, 1.0, up) != "stretch", "once")
	var q := CompanionPose.new(cfg)
	_run(q, 0.2, down)
	var off := { "moving": true, "lying": false, "behavior": "follow", "has": ALL }
	fails += _ok(_run(q, 0.1, off) == "" and _run(q, 0.3, up) == "", "called away from lying, it just goes: no stretch later")
	return fails


static func _test_sniffs_on_a_potter(cfg: Dictionary) -> int:
	var p := CompanionPose.new(cfg)
	var there := { "moving": false, "behavior": "wander", "has": ALL }
	var fails := _ok(_run(p, 0.6, there) == "sniff", "arrived on a potter, it sniffs about")
	fails += _ok(_run(p, 3.0, there) == "", "for a couple of seconds, then looks up")
	fails += _ok(_run(p, 6.0, there) == "", "one sniff a stop")
	_run(p, 0.2, { "moving": true, "behavior": "wander", "has": ALL })
	fails += _ok(_run(p, 0.6, there) == "sniff", "the next stop gets its own")
	return fails


static func _test_only_what_the_art_has(cfg: Dictionary) -> int:
	var p := CompanionPose.new(cfg)
	var still := { "moving": false, "behavior": "idle", "player_moving": false, "has": [] }
	var fails := _ok(_run(p, 10.0, still) == "", "an animal with no acts in its art only stands")
	var only_lie := CompanionPose.new(cfg)
	fails += _ok(_run(only_lie, 10.0, { "moving": false, "behavior": "idle", "has": ["lie"] }) == "", "and one that can only lie doesn't sit")
	var off: Dictionary = cfg.duplicate()
	off["enabled"] = false
	fails += _ok(_run(CompanionPose.new(off), 10.0, { "moving": false, "behavior": "idle", "has": ALL }) == "", "switched off, it only stands")
	return fails
