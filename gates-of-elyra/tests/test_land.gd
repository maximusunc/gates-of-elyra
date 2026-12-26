class_name TestLand
extends RefCounted
## LandSpots (the net, hammer and spade): the client's answers against the vectors the server is held to too
## (tests/world_fixtures/land_vectors.json, read by server/test/land_test.exs), and the two copies of the numbers.

const VECTORS := "res://tests/world_fixtures/land_vectors.json"


static func _check(cond: bool, label: String) -> int:
	if not cond:
		print("  FAIL  ", label)
	return 0 if cond else 1


static func _close(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


static func run_all() -> int:
	var fails := 0
	var cfg: Dictionary = WorldData.load_json(LandSpots.DATA)
	var server_copy := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../server/priv/land.json"))
	if server_copy != "":
		fails += _check(server_copy == FileAccess.get_file_as_string(LandSpots.DATA), "server/priv/land.json is data/land.json")
	var v: Dictionary = WorldData.load_json(VECTORS)
	var spec: Dictionary = v["spec"]
	var w := LandSpots.net_world(cfg, spec)
	fails += _check(int(w["slots"]) == int(v["slots"]), "the number of slots")
	var wings := 0
	for row in v["wings"]:
		var got := LandSpots.wing(cfg, w, int(row["slot"]), int(row["period"]))
		if row["wing"] == null:
			fails += _check(got.is_empty(), "nothing in slot %d" % int(row["slot"]))
			continue
		wings += 1
		var want: Dictionary = row["wing"]
		fails += _check(not got.is_empty() and got["kind"] == want["kind"] and _close(got["x"], want["x"]) and _close(got["y"], want["y"]),
			"slot %d period %d" % [int(row["slot"]), int(row["period"])])
		var f := LandSpots.flight(cfg, w, int(row["slot"]), int(row["period"]), got, int(row["ms"]))
		fails += _check(_close(f["x"], row["at"]["x"]) and _close(f["y"], row["at"]["y"]) and f["settled"] == row["at"]["settled"],
			"its flight, slot %d" % int(row["slot"]))
		fails += _check(LandSpots.period_of(cfg, w, int(row["slot"]), int(row["ms"])) == int(row["period"]), "its period")
	fails += _check(wings > 4, "the vectors hold some wings")
	var rocks := LandSpots.rocks(cfg, spec)
	var ids: Array = rocks.map(func(r: Dictionary) -> String: return r["id"])
	fails += _check(ids == v["rocks"], "the rocks: %s" % [ids])
	var sw := LandSpots.spade_world(cfg, spec)
	var found := 0
	for row in v["buried"]:
		var at := LandSpots.buried(cfg, sw, int(row["day"]), int(row["cx"]), int(row["cy"]))
		if row["at"] == null:
			fails += _check(at.is_empty(), "nothing buried in %d,%d" % [int(row["cx"]), int(row["cy"])])
		else:
			found += 1
			fails += _check(at.size() == 2 and _close(at[0], row["at"][0]) and _close(at[1], row["at"][1]), "the spot in %d,%d" % [int(row["cx"]), int(row["cy"])])
			fails += _check(LandSpots.open_ground(cfg, sw, at[0], at[1]), "it is open ground")
	fails += _check(found > 4, "the vectors hold some spots")
	fails += _check(not LandSpots.open_ground(cfg, sw, 0.0, -300.0), "no digging in the pond")
	fails += _check(not LandSpots.open_ground(cfg, sw, -200.0, 100.0), "nor on a path")
	fails += _check(LandSpots.spade_world(cfg, { "world_id": "ebbmere", "bounds": spec["bounds"] }).is_empty(), "no spade on Ebbmere's flats")
	fails += _check(int(LandSpots.net_world(cfg, { "world_id": "home:abc", "bounds": spec["bounds"] })["slots"]) == 0, "no net at home")
	fails += _check(LandSpots.rocks(cfg, { "world_id": "the-ruin" }).is_empty(), "no hammer in the Ruin")
	print("test_land: ", "OK" if fails == 0 else "%d FAILED" % fails)
	return fails
