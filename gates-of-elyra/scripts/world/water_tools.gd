class_name WaterTools
extends RefCounted
## What the water tools agree on with the server (docs/shops-kit.md): "is it evening on the water" (a clock of our
## own, so it's the same for everyone; Server.Tackle) and which spot of a bank you're working (Server.Items.WaterTool).
## Pure; both held to tests/world_fixtures/water_vectors.json.

const EVENING_MS := 480_000     # every other eight minutes it is evening on the water


static func is_evening(unix_ms: int) -> bool:
	return (unix_ms / EVENING_MS) % 2 == 1


## The spot at `pos` as a node id, "pan:3:-2": a coarse cell `size` px across.
static func cell(use: String, pos: Vector2, size: float = 64.0) -> String:
	return "%s:%d:%d" % [use, floori(pos.x / size), floori(pos.y / size)]
