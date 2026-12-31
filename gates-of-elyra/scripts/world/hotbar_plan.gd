class_name HotbarPlan
extends RefCounted
## PUTTING THINGS ON THE ITEM BAR: what a slot tap would do, in one place, so the bag and the shop's windows say the same
## thing and it can be tested on its own. The server does the moving (Server.Hotbar.put, the same rule: something already on
## the bar changes places with what was in the slot); this only says beforehand what will come of it.
##
## `slots` is the bar as Net has it: item ids, null (or 0) for an empty one, possibly shorter than the bar.

const SIZE := 5


## The bar, exactly SIZE long, every empty slot 0.
static func tidy(slots: Array) -> Array:
	var out: Array = []
	for i in SIZE:
		var v: Variant = slots[i] if i < slots.size() else null
		out.append(int(v) if (v is int or v is float) and int(v) > 0 else 0)
	return out


static func slot_of(slots: Array, item: int) -> int:
	return tidy(slots).find(item) if item > 0 else -1


## The first empty slot, or -1 when the bar is full.
static func first_free(slots: Array) -> int:
	return tidy(slots).find(0)


static func is_full(slots: Array) -> bool:
	return first_free(slots) < 0


## Putting `item` in `slot`: { slots, was, how } where `was` is the item that was in it (0: none) and `how` is
##   "same"   it's there already, nothing to do
##   "put"    into an empty slot from the bag
##   "moved"  into an empty slot from another one
##   "swapped"  the two changed places
##   "replaced"  what was there goes back to the bag
##   ""       no such slot
static func put(slots: Array, slot: int, item: int) -> Dictionary:
	var now := tidy(slots)
	if slot < 0 or slot >= SIZE or item <= 0:
		return { "slots": now, "was": 0, "how": "" }
	var from := now.find(item)
	var was := int(now[slot])
	if from == slot:
		return { "slots": now, "was": 0, "how": "same" }
	if from >= 0:
		now[from] = was
	now[slot] = item
	var how := ("moved" if from >= 0 else "put") if was == 0 else ("swapped" if from >= 0 else "replaced")
	return { "slots": now, "was": was, "how": how }


## What to say once it's done. `name` is what was put there, `was_name` what was there before.
static func said(how: String, name: String, was_name: String) -> String:
	match how:
		"put": return "There, on your bar."
		"moved": return "There, moved over."
		"swapped": return "The %s and the %s swapped places." % [name.to_lower(), was_name.to_lower()]
		"replaced": return "There. The %s %s back in your bag." % [was_name.to_lower(), _is(was_name)]
	return ""


## "The lantern is", "the shears are".
static func _is(name: String) -> String:
	var n := name.to_lower()
	return "are" if n.ends_with("s") and not n.ends_with("ss") else "is"
