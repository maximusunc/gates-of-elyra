class_name TestHudTips
## Tests for HudTips: which one-time names the companion column shows, and that each shows only once.

static func run_all() -> int:
	var fails := 0
	print("TestHudTips")
	var t := HudTips.new()
	fails += _ok(t.due(["call", "pet"], false) == ["call", "pet"], "a newcomer's icons are each named")
	fails += _ok(t.due(["call", "pet"], true) == ["portrait", "call", "pet"], "…and the portrait first, once it can take shapes")
	t.mark(["portrait", "call", "pet"])
	fails += _ok(t.due(["call", "pet"], true).is_empty(), "once named, never again")
	fails += _ok(t.due(["call", "pet", "howl"], true) == ["howl"], "an icon that turns up later is named the first time")
	var again := HudTips.new(t.seen)
	fails += _ok(again.due(["call", "pet", "howl"], true) == ["howl"], "what was shown is remembered from the saved list")
	return fails


static func _ok(cond: bool, label: String) -> int:
	print(("  PASS  " if cond else "  FAIL  ") + label)
	return 0 if cond else 1
