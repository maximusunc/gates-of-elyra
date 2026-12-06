class_name TestDhSnowman
## Tests for DRIFTHALLOW's snowmen and skating (DhSnowman, DhSkate; docs/worlds/drifthallow.md, "The owner's three
## yeses"). SNOWMAN_VECTORS are shared with the server's twin (server/test/drifthallow_living_test.exs): keep them equal.

const CFG := { "idle_s": 600, "stand_s": 1500, "fade_s": 240, "toppers": { "fox": "fox", "bird": "bird" } }
## [steps, left_ms, life_ms(steps), slump(left) * 1000 rounded, action(steps, left)]
const SNOWMAN_VECTORS := [
	[0, 0, 0, 1000, "step"],
	[1, 500_000, 600_000, 0, "step"],
	[3, 120_000, 600_000, 500, "step"],
	[4, 0, 600_000, 1000, "step"],
	[5, 1_000_000, 1_500_000, 0, "none"],
	[5, 240_000, 1_500_000, 0, "none"],
	[5, 239_000, 1_500_000, 4, "pat"],
	[5, 60_000, 1_500_000, 750, "pat"],
	[5, 0, 1_500_000, 1000, "step"],
]


static func run_all() -> int:
	var fails := 0
	print("TestDhSnowman")
	fails += _test_snowman_vectors()
	fails += _test_snowman_stage_and_topper()
	fails += _test_on_ice()
	fails += _test_wobble_and_pair()
	fails += _test_companion_ways()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_snowman_vectors() -> int:
	var bad: Array = []
	for v in SNOWMAN_VECTORS:
		var k := int(v[0])
		var left := int(v[1])
		var got := [DhSnowman.life_ms(k, CFG), int(round(DhSnowman.slump(left, CFG) * 1000.0)), DhSnowman.action(k, left, CFG)]
		if got != [int(v[2]), int(v[3]), String(v[4])]:
			bad.append([v, got])
	return _ok(bad.is_empty(), "a snowman's life, slump and what a touch does (shared with the server) %s" % [bad])


static func _test_snowman_stage_and_topper() -> int:
	return _ok(DhSnowman.stage(3, 1000) == 3 and DhSnowman.stage(3, 0) == 0 and DhSnowman.stage(9, 10) == 5
		and DhSnowman.topper("fox", CFG) == "fox" and DhSnowman.topper("cat", CFG) == "sprig" and DhSnowman.topper("", CFG) == "sprig",
		"what's drawn: its steps while it stands, an untouched patch once it's gone; a fox's ears, else a sprig")


static func _test_on_ice() -> int:
	var rink := Vector3(0, 0, 100)
	var lake := [Vector3(50, 0, 300), Vector3(-200, 0, 150)]
	return _ok(DhSkate.on_ice(Vector2(90, 0), rink, lake, false, 14) and not DhSkate.on_ice(Vector2(120, 0), rink, lake, false, 14)
		and DhSkate.on_ice(Vector2(120, 0), rink, lake, true, 14) and DhSkate.on_ice(Vector2(-300, 0), rink, lake, true, 14)
		and not DhSkate.on_ice(Vector2(-345, 0), rink, lake, true, 14) and not DhSkate.on_ice(Vector2(1000, 0), rink, lake, true, 14),
		"skating ice: the swept round every day, the whole lake (a little in from its edge) on a clear day")


static func _test_wobble_and_pair() -> int:
	var w := { "speed": 95.0, "turn": -0.55 }
	var p := { "near": 36.0, "pull": 1.6 }
	var pulled := DhSkate.pull(Vector2(100, 0), Vector2(0, 100), 0.2, p)
	return _ok(DhSkate.wobble(Vector2(120, 0), Vector2(-1, 0.1), w) and not DhSkate.wobble(Vector2(60, 0), Vector2(-1, 0), w)
		and not DhSkate.wobble(Vector2(120, 0), Vector2(0, 1), w) and not DhSkate.wobble(Vector2(120, 0), Vector2.ZERO, w)
		and DhSkate.pair(Vector2(0, 0), Vector2(30, 10), p) and not DhSkate.pair(Vector2(0, 0), Vector2(40, 10), p)
		and pulled.x < 100.0 and pulled.y > 0.0 and pulled.x > 50.0,
		"a sharp turn at speed wobbles (never a fall); two close skaters link hands and pull gently together")


static func _test_companion_ways() -> int:
	var cfg := { "ways": { "fox": "skid", "cat": "watch" } }
	var d := DhSkate.dash_spot(Vector2.ZERO, Vector2(100, 0), 1.0)
	return _ok(DhSkate.way("fox", cfg) == "skid" and DhSkate.way("cat", cfg) == "watch" and DhSkate.way("owl", cfg) == ""
		and d.x > 30.0 and absf(d.y) > 10.0,
		"each shape comes onto the ice its own way, dashing on ahead of you")
