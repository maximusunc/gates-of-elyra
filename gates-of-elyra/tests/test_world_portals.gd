class_name TestWorldPortals
## Pins the shape of the doorways across every world fixture (each is an exact copy of a server seed):
## the Vale is the hub, and its only doorway is the big Gateway (no small direct portals); every other
## world has a small portal home in view of where you arrive, and every portal home leads to the Vale's
## Gateway. "In view" means on the smallest screen (640x360, so 320 px either side of you and 180 up or
## down), with room for the ring itself. It also stands a couple of seconds' walk off, so a step or two
## the wrong way on arrival never sends a newcomer straight back to the Vale (the trigger is 22 px; you
## walk 118 px a second). Your own home is the exception: its way out stays close by the door.

const FIXTURES := ["riverbank", "bazaar", "maze", "ruin", "nocthollow", "bobbledown", "clickton", "drifthallow", "dozewood", "steamhollow", "hollowsong", "underroot", "lanternfold", "stillglass", "ebbmere", "loftreach", "thimblewick", "farmeadow", "ohmstead", "lingerlong", "glintwold", "glyphfall", "home"]
const ARM_CLEAR := 40.0  # world_controller's PORTAL_RANGE + PORTAL_ARM_BUFFER
const VIEW_X := 280.0    # how far left or right of the arrival spot the way home may stand (half the view is 320)
const VIEW_Y := 140.0    # ...and up or down (half the view is 180; the ring is about 40 px tall)
const FAR := 140.0       # how far it stands at least: over a second's walk once its trigger is taken off
const CLOSE_BY := ["home"]  # worlds whose way out stays right by the arrival spot
const VALE_ID := "11111111-1111-1111-1111-111111111111"
const HUB_GATEWAY_ID := "vale_gateway"


static func run_all() -> int:
	var fails := 0
	print("TestWorldPortals")
	fails += _test_vale_has_only_the_gateway()
	for name in FIXTURES:
		fails += _test_way_home_by_the_arrival(name)
	return fails


static func _ok(cond: bool, label: String) -> int:
	if cond:
		print("  PASS  ", label)
		return 0
	print("  FAIL  ", label)
	return 1


static func _load(name: String) -> Dictionary:
	return WorldData.load_json("res://tests/world_fixtures/%s.json" % name)


static func _test_vale_has_only_the_gateway() -> int:
	var d := _load("vale")
	var fails := 0
	fails += _ok(String(d.get("gateway", {}).get("id", "")) == HUB_GATEWAY_ID, "the Vale has its Gateway")
	fails += _ok((d.get("portals", []) as Array).is_empty(), "the Gateway is the Vale's only doorway")
	return fails


static func _test_way_home_by_the_arrival(name: String) -> int:
	var d := _load(name)
	var spawn := WorldData.to_vec2(d["player_spawn"])
	var fails := 0
	var nearest := INF
	var in_view := false
	for p in d.get("portals", []):
		fails += _ok(String(p["target_world"]) == VALE_ID and String(p["target_portal"]) == HUB_GATEWAY_ID,
			"%s: %s leads to the Vale's Gateway" % [name, p["id"]])
		var off := WorldData.to_vec2(p["position"]) - spawn
		nearest = minf(nearest, off.length())
		in_view = in_view or (absf(off.x) <= VIEW_X and absf(off.y) <= VIEW_Y)
	fails += _ok(in_view, "%s: a portal home is in view from the arrival spot" % name)
	fails += _ok(nearest > ARM_CLEAR, "%s: …but you don't arrive inside its trigger" % name)
	if not name in CLOSE_BY:
		fails += _ok(nearest >= FAR, "%s: …and it's a couple of seconds' walk off (%.0f px)" % [name, nearest])
	return fails
