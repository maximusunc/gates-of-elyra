class_name TestTwGarden
## Tests for THIMBLEWICK's pure rules for living in the garden (docs/worlds/thimblewick.md, TwGarden): today's lost
## thing (held to the server's vectors), the tea and its leaves, the watering's clock, shelter, drops and wishes' seeds.

const LOST := {
	"gaps": ["gap_roots", "gap_hollow", "gap_stoop", "gap_corner"],
	"things": [{ "key": "tw_sequin" }, { "key": "tw_needle" }, { "key": "tw_safety_pin" }, { "key": "tw_marble" },
		{ "key": "tw_doll_cup" }, { "key": "tw_brass_key" }, { "key": "tw_ribbon" }],
	"salt_gap": 1381, "salt_thing": 1387,
}
## [day, gap index, thing index]: the same vectors as server/test/thimblewick_living_test.exs.
const LOST_VECTORS := [[0, 0, 6], [1, 1, 1], [2, 2, 4], [3, 3, 2], [20425, 1, 5], [20426, 2, 3], [20427, 0, 4],
	[20428, 2, 6], [20429, 3, 5], [20430, 1, 2], [20431, 0, 1], [20432, 1, 0]]
const TEA := { "warm_seconds": 150, "spin_seconds": 9.0, "spin": 2.6, "settle_from": 11.0, "settle_to": 26.0, "loosen": 30.0 }
const SHOWER := { "period_s": 600, "start_s": 150, "shadow_s": 7.0, "rain_s": 40.0, "drip_s": 30.0, "salt": 1383,
	"beds": [{ "rect": [0, 0, 10, 10] }, { "rect": [0, 0, 10, 10] }, { "rect": [0, 0, 10, 10] }] }


static func run_all() -> int:
	var fails := 0
	print("TestTwGarden")
	fails += _test_lost()
	fails += _test_tea()
	fails += _test_leaves()
	fails += _test_compass()
	fails += _test_shower()
	fails += _test_drops_and_seeds()
	fails += _test_house()
	fails += _test_picnic()
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _test_lost() -> int:
	var fails := 0
	var same := true
	for v in LOST_VECTORS:
		var l := TwGarden.lost_today(int(v[0]), LOST)
		same = same and int(l["gap_index"]) == int(v[1]) and int(l["thing"]) == int(v[2])
		same = same and String(l["gap"]) == String(LOST["gaps"][int(v[1])]) and String(l["key"]) == String(LOST["things"][int(v[2])]["key"])
	fails += _ok(same, "today's lost thing matches the server's vectors")
	var seen_gaps := {}
	var seen_things := {}
	for day in range(20440, 20468):   # four weeks
		var l := TwGarden.lost_today(day, LOST)
		seen_gaps[l["gap"]] = true
		seen_things[l["key"]] = true
	fails += _ok(seen_gaps.size() == 4 and seen_things.size() == 7, "over four weeks every gap and every thing comes up")
	fails += _ok(TwGarden.lost_today(5, {}).is_empty(), "an empty block has nothing lost")
	return fails


static func _test_tea() -> int:
	var fails := 0
	var never := TwGarden.tea_state(-1.0, TEA)
	fails += _ok(float(never["angle"]) == 0.0 and float(never["settle"]) == 0.0, "unstirred: still and loose")
	var a1 := float(TwGarden.tea_state(1.0, TEA)["angle"])
	var a5 := float(TwGarden.tea_state(5.0, TEA)["angle"])
	var a40 := float(TwGarden.tea_state(40.0, TEA)["angle"])
	var a80 := float(TwGarden.tea_state(80.0, TEA)["angle"])
	fails += _ok(a1 > 0.0 and a5 > a1 and a40 > a5, "a stir goes round")
	fails += _ok(a5 - a1 > a80 - a40, "and slows")
	fails += _ok(float(TwGarden.tea_state(5.0, TEA)["settle"]) == 0.0, "the leaves don't settle while it spins")
	fails += _ok(is_equal_approx(float(TwGarden.tea_state(60.0, TEA)["settle"]), 1.0), "then they lie in the picture")
	var late := float(TwGarden.tea_state(140.0, TEA)["settle"])
	fails += _ok(late > 0.0 and late < 1.0, "and loosen toward the end (%.2f)" % late)
	fails += _ok(float(TwGarden.tea_state(150.0, TEA)["settle"]) == 0.0, "and are loose again when the stir wears off")
	return fails


static func _test_leaves() -> int:
	var fails := 0
	var homes := TwGarden.leaf_homes(30)
	var inside := true
	for h in homes:
		inside = inside and (h as Vector2).length() <= 0.96
	fails += _ok(homes.size() == 30 and inside, "thirty leaves rest inside the cup")
	fails += _ok(TwGarden.leaf_homes(30) == homes, "the same every time")
	var c := Vector2(0, 150)
	var pic := [[0, 0], [1, 0], [-1, 2]]
	var p := TwGarden.picture_center(c, Vector2(-500, -550), 26.0)
	fails += _ok(is_equal_approx(p.distance_to(c), 26.0) and p.x < c.x and p.y < c.y, "the picture is nudged toward the gap")
	var loose := TwGarden.leaf_positions(homes, pic, 0.0, 0.0, 0.0, c, 86.0, p, 8.0)
	var ok := true
	for q in loose:
		ok = ok and (q as Vector2).distance_to(c) <= 86.0
	fails += _ok(ok, "loose leaves float on the tea")
	var set := TwGarden.leaf_positions(homes, pic, 3.0, 12.0, 1.0, c, 86.0, p, 8.0)
	fails += _ok((set[0] as Vector2).is_equal_approx(p) and (set[2] as Vector2).is_equal_approx(p + Vector2(-8, 16)), "settled, the first leaves draw the picture")
	fails += _ok(is_equal_approx((set[10] as Vector2).distance_to(c), 86.0 * 0.96), "and the rest drift to the rim")
	return fails


static func _test_compass() -> int:
	var fails := 0
	var o := Vector2.ZERO
	fails += _ok(TwGarden.compass(o, Vector2(0, -100)) == "north" and TwGarden.compass(o, Vector2(100, 0)) == "east", "north is up, east is right")
	fails += _ok(TwGarden.compass(o, Vector2(-100, -100)) == "north-west" and TwGarden.compass(o, Vector2(80, 90)) == "south-east", "and the diagonals")
	return fails


static func _test_shower() -> int:
	var fails := 0
	var period := 600000
	var cycle := 2941583    # some cycle in late 2025
	var base := cycle * period
	var dry := TwGarden.shower_at(base + 10000, SHOWER)
	var shadow := TwGarden.shower_at(base + 145000, SHOWER)
	var rain := TwGarden.shower_at(base + 160000, SHOWER)
	var drip := TwGarden.shower_at(base + 200000, SHOWER)
	var after := TwGarden.shower_at(base + 230000, SHOWER)
	fails += _ok(dry["phase"] == "dry" and is_equal_approx(float(dry["next_s"]), 133.0), "before it, dry (the shadow in 133 s)")
	fails += _ok(shadow["phase"] == "shadow" and rain["phase"] == "rain" and drip["phase"] == "drip" and after["phase"] == "dry",
		"then the can's shadow, the rain, the drips, and dry again")
	fails += _ok(is_equal_approx(float(rain["t"]), 10.0), "ten seconds into the rain")
	fails += _ok(int(rain["bed"]) == int(drip["bed"]) and int(rain["cycle"]) == cycle, "one bed for the whole watering")
	var beds := {}
	for k in 9:
		beds[int(TwGarden.shower_at((cycle + k) * period + 160000, SHOWER)["bed"])] = true
	fails += _ok(beds.size() == 3, "every bed gets its turn")
	fails += _ok(TwGarden.in_bed(Vector2(5, 5), [0, 0, 10, 10]) and not TwGarden.in_bed(Vector2(12, 5), [0, 0, 10, 10]), "in a bed or not")
	fails += _ok(TwGarden.sheltered(Vector2(10, 10), [Vector2(30, 20), Vector2(15, 12)], 22.0)
		and not TwGarden.sheltered(Vector2(100, 10), [Vector2(30, 20)], 22.0), "under a clover leaf or not")
	return fails


static func _test_drops_and_seeds() -> int:
	var fails := 0
	var rect := [100, 200, 300, 100]
	var inside := true
	var falling := 0
	var splashing := 0
	for i in 60:
		var d := TwGarden.drop_at(i, 3.3, rect, 0.55)
		inside = inside and TwGarden.in_bed(d["pos"], rect)
		if float(d["h"]) > 0.0:
			falling += 1
		if float(d["splash"]) > 0.0:
			splashing += 1
	fails += _ok(inside, "every drop lands in the bed")
	fails += _ok(falling > 10 and splashing > 5, "some falling, some splashing (%d, %d)" % [falling, splashing])
	var cfg := { "wind": [1.0, -0.3], "speed": 24.0, "drift_s": 16.0 }
	var o := Vector2(50, 50)
	var s0 := TwGarden.seed_at(o, 3, 0.0, cfg)
	var s8 := TwGarden.seed_at(o, 3, 8.0, cfg)
	var s16 := TwGarden.seed_at(o, 3, 16.0, cfg)
	fails += _ok((s0["pos"] as Vector2).distance_to(o) < 8.0 and float(s0["alpha"]) == 1.0, "a seed starts at the mouth")
	fails += _ok((s8["pos"] as Vector2).x > o.x + 60.0, "and sails off downwind")
	fails += _ok(float(s16["alpha"]) == 0.0, "and is gone by the end")
	return fails


static func _test_house() -> int:
	var fails := 0
	var cfg := { "period_s": 80, "chance": 0.55, "salt": 1391, "kinds": 4 }
	var base := 1764979200000   # 2025-12-06 00:00 UTC, a slot boundary
	var a := TwGarden.house_at(base + 1000, cfg)
	var b := TwGarden.house_at(base + 79000, cfg)
	fails += _ok(int(a["slot"]) == int(b["slot"]) and a["kind"] == b["kind"] and a["start_ms"] == b["start_ms"],
		"one sound (or none) a slot, the same all through it")
	var heard := 0
	var kinds := {}
	var inside := true
	for k in 400:
		var h := TwGarden.house_at(base + k * 80000 + 5, cfg)
		inside = inside and int(h["start_ms"]) >= base + k * 80000 and int(h["start_ms"]) <= base + k * 80000 + 70000
		if int(h["kind"]) >= 0:
			heard += 1
			kinds[int(h["kind"])] = true
	fails += _ok(heard > 160 and heard < 280, "about half the slots have a sound in them (%d of 400)" % heard)
	fails += _ok(kinds.size() == 4, "every kind comes round")
	fails += _ok(inside, "each starts inside its slot, with time to finish")
	fails += _ok(int(TwGarden.house_at(base, { "kinds": 0 })["kind"]) == -1, "a house with no sounds is quiet")
	return fails


static func _test_picnic() -> int:
	var fails := 0
	fails += _ok(TwGarden.picnic_reading(20425, ["me"], 8) == -1, "alone, the leaves make nothing much")
	var r := TwGarden.picnic_reading(20425, ["me", "you"], 8)
	fails += _ok(r >= 0 and r < 8 and r == TwGarden.picnic_reading(20425, ["you", "me"], 8), "together: one reading, the same on both screens")
	var days := {}
	for d in 40:
		days[TwGarden.picnic_reading(20425 + d, ["me", "you"], 8)] = true
	fails += _ok(days.size() >= 5, "a different one most days (%d of 8 over 40 days)" % days.size())
	var pairs := {}
	for k in 20:
		pairs[TwGarden.picnic_reading(20425, ["me", "friend%d" % k], 8)] = true
	fails += _ok(pairs.size() >= 4, "and with different company")
	fails += _ok(TwGarden.fnv("") == 0x011C9DC5 and TwGarden.fnv("a") == TwGarden.fnv("a") and TwGarden.fnv("a") != TwGarden.fnv("b"),
		"the hash is FNV-1a, steady")
	var crumb := Vector2(0, 0)
	var nest := Vector2(100, 0)
	var out := TwGarden.ant_at(0, 0.0, 8, crumb, nest, 20.0)
	var back := TwGarden.ant_at(0, 5.0, 8, crumb, nest, 20.0)
	fails += _ok((out["pos"] as Vector2).distance_to(nest) < 3.0 and not out["carrying"], "an ant sets out from the nest empty")
	fails += _ok((back["pos"] as Vector2).distance_to(crumb) < 3.0 and back["carrying"] == true, "and turns for home at the crumb, carrying")
	var spread := 0.0
	for i in 8:
		spread += (TwGarden.ant_at(i, 2.0, 8, crumb, nest, 20.0)["pos"] as Vector2).x
	fails += _ok(absf(spread / 8.0 - 50.0) < 12.0, "the line is spread out along the way")
	return fails
