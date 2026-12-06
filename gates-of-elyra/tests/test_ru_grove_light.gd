class_name TestRuGroveLight
## Tests for the Ruin's moving light in the grove (RuGroveLight, docs/worlds/the-ruin.md). The REST vectors are shared
## with the server's twin (server/test/ruin_living_test.exs, Server.Worlds.Ruin.grove_rest/2): keep them equal.

const CFG := {
	"center": [-760, -560], "period_s": 1440, "rest_s": 180, "salt_s": 0,
	"places": [[-430, -626], [-620, -450], [-760, -420], [-900, -470], [-910, -620], [-640, -660]],
}
## [unix ms, the place the light rests at, or -1]: shared with the server.
const REST := [[0, 0], [179999, 0], [180000, -1], [240000, 1], [1439999, -1], [1440000, 0], [1300000, 5], [-1, -1],
	[-120000, 5], [1796511750000, 3]]


static func run_all() -> int:
	var fails := 0
	print("TestRuGroveLight")
	fails += _test_rest()
	fails += _test_position()
	fails += _test_lily()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_rest() -> int:
	var f := 0
	for v in REST:
		f += _ok(RuGroveLight.resting(int(v[0]), CFG) == int(v[1]), "at %d it rests at %d (shared vector)" % [v[0], v[1]])
	var salted := CFG.duplicate()
	salted["salt_s"] = 240
	f += _ok(RuGroveLight.resting(0, salted) == 1, "a salt shifts the whole round")
	f += _ok(RuGroveLight.ms_until(0, 0, CFG) == 0, "resting there now: no wait")
	f += _ok(RuGroveLight.ms_until(1, 0, CFG) == 240000, "the next place: one leg away")
	f += _ok(RuGroveLight.ms_until(0, 200000, CFG) == 1240000, "just left: nearly a whole round")
	return f


static func _test_position() -> int:
	var f := 0
	f += _ok(RuGroveLight.position(10000, CFG) == Vector2(-430, -626), "resting: on its place")
	var c := Vector2(-760, -560)
	var mid := RuGroveLight.position(210000, CFG)
	var ra := (Vector2(-430, -626) - c).length()
	var rb := (Vector2(-620, -450) - c).length()
	var rm := (mid - c).length()
	f += _ok(rm >= minf(ra, rb) - 1.0 and rm <= maxf(ra, rb) + 1.0, "between two places it keeps round the pool")
	var near_end := RuGroveLight.position(239999, CFG)
	f += _ok(near_end.distance_to(Vector2(-620, -450)) < 2.0, "it arrives smoothly at the next place")
	var wrap := RuGroveLight.position(1439000, CFG)
	f += _ok(wrap.distance_to(Vector2(-430, -626)) < 4.0, "the last leg comes home to the first place")
	f += _ok(RuGroveLight.position(0, {}) == Vector2.ZERO, "no places: nowhere")
	return f


static func _test_lily() -> int:
	var f := 0
	f += _ok(RuGroveLight.lily_stage(0, 10000, CFG) == RuGroveLight.Stage.OPEN, "the light on it: open")
	f += _ok(RuGroveLight.lily_stage(1, 10000, CFG) == RuGroveLight.Stage.CLOSED, "elsewhere: closed")
	f += _ok(RuGroveLight.lily_stage(0, 185000, CFG) == RuGroveLight.Stage.HALF, "just left: half open")
	f += _ok(RuGroveLight.lily_stage(1, 235000, CFG) == RuGroveLight.Stage.HALF, "the light coming: half open")
	f += _ok(RuGroveLight.lily_stage(3, 210000, CFG) == RuGroveLight.Stage.CLOSED, "far from it: closed")
	return f
