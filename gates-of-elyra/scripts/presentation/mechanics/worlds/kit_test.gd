extends WorldKitDirector
## THE WORLD KIT's worked example of a world's own director (docs/world-kit.md, "Your own world director"), for the
## throwaway test world `kit_test` (tests/world_fixtures/kit_test.json). Copy it to `<your world_id>.gd` beside it.
##
## Its server half is `Server.Worlds.KitTest` (server/test/support/kit_test_hook.ex): a bell anyone standing by can
## ring, heard by everyone. This file is found by its name: world_controller loads
## `res://scripts/presentation/mechanics/worlds/<world_id>.gd` when the spec's `world_id` matches, so a world adds
## its director with no line anywhere else.
##
## What it shows: an examine entry of its own (handled in on_entry), a Use action beside it (place_action, answered
## from a cache refreshed on a slow timer), a message to the world's hook (Net.send_world) and the hook's answers
## (Net.world_event, "w:" already stripped), and the companion joining in.

const BELL := Vector2(100, 0)
const REACH := 54.0                 # a little inside the server's 60
const STEP := 0.25                  # s between "am I by the bell?" looks

## How a ring is sent (a smoke test swaps in its own).
var send_ring: Callable = func() -> void: Net.send_world("ring")

var rung := 0                       # rings heard this visit (anyone's)
var _entry: Dictionary = {}
var _near := false
var _acc := 0.0


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)


func configure(_data: Dictionary) -> void:
	_entry = {
		"pos": BELL, "label": "a little bell", "id": "kit_bell", "tags": ["music", "metal"], "kind": "prop",
		"render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false, "kit_bell": true,
	}
	kit.interactables.append(_entry)


func update(delta: float) -> void:
	_acc += delta
	if _acc < STEP:
		return
	_acc = 0.0
	_near = kit.player.position.distance_to(BELL) <= REACH


func on_entry(entry: Dictionary) -> bool:
	if not entry.has("kit_bell"):
		return false
	if kit.player.position.distance_to(BELL) > REACH:
		kit.hint("Walk up to the bell to ring it.")
	else:
		send_ring.call()
	return true


func place_action() -> Dictionary:
	if not _near or kit.player.is_sitting():
		return {}
	return { "verb": "Ring", "icon": "chimes", "rank": 1 }


func place_look() -> void:
	_near = kit.player.position.distance_to(BELL) <= REACH


func place_use() -> void:
	send_ring.call()


func _on_world_event(event: String, payload: Dictionary) -> void:
	match event:
		"rung":
			rung += 1
			kit.companion.notify_interaction(BELL, "kit_bell", ["music", "metal"])
			if String(payload.get("by", "")) == Net.local_id():
				kit.hint("Ding.")
		"ring_refused":
			if String(payload.get("reason", "")) == "away":
				kit.hint("Walk up to the bell to ring it.")
		"bell":
			pass   # sent on join: where it is (this example already knows)
