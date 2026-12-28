class_name TestHotbarPlan
## Tests for HotbarPlan: what a tap on one of the item bar's slots does, and what's said about it.

static func run_all() -> int:
	var fails := 0
	print("TestHotbarPlan")
	fails += _ok(HotbarPlan.tidy([7, null, 3.0]) == [7, 0, 3, 0, 0], "a short bar is filled out, empties are 0")
	fails += _ok(HotbarPlan.first_free([7, null, 3]) == 1 and not HotbarPlan.is_full([1, 2, 3, 4]), "the first empty slot")
	fails += _ok(HotbarPlan.first_free([1, 2, 3, 4, 5]) == -1 and HotbarPlan.is_full([1, 2, 3, 4, 5]), "a full bar has none")
	fails += _ok(HotbarPlan.slot_of([7, null, 3], 3) == 2 and HotbarPlan.slot_of([7], 9) == -1 and HotbarPlan.slot_of([], 0) == -1, "where an item is")

	var p := HotbarPlan.put([7, null, 3], 1, 9)
	fails += _ok(p["slots"] == [7, 9, 3, 0, 0] and p["how"] == "put", "into an empty slot from the bag")
	p = HotbarPlan.put([7, null, 3], 1, 3)
	fails += _ok(p["slots"] == [7, 3, 0, 0, 0] and p["how"] == "moved", "into an empty slot from another")
	p = HotbarPlan.put([7, null, 3], 0, 3)
	fails += _ok(p["slots"] == [3, 0, 7, 0, 0] and p["how"] == "swapped" and p["was"] == 7, "two on the bar change places")
	p = HotbarPlan.put([1, 2, 3, 4, 5], 4, 9)
	fails += _ok(p["slots"] == [1, 2, 3, 4, 9] and p["how"] == "replaced" and p["was"] == 5, "from the bag onto a full bar, what was there comes off")
	fails += _ok(HotbarPlan.put([7], 0, 7)["how"] == "same" and HotbarPlan.put([7], 5, 8)["how"] == "" and HotbarPlan.put([7], 1, 0)["how"] == "", "nothing to do")

	fails += _ok(HotbarPlan.said("replaced", "Axe", "Lantern") == "There. The lantern is back in your bag.", "it says what came off")
	fails += _ok("shears are back" in HotbarPlan.said("replaced", "Axe", "Shears"), "in the plural too")
	fails += _ok(HotbarPlan.said("swapped", "Shears", "Fishing Rod") == "The shears and the fishing rod swapped places.", "and what swapped")
	return fails


static func _ok(cond: bool, label: String) -> int:
	print(("  PASS  " if cond else "  FAIL  ") + label)
	return 0 if cond else 1
