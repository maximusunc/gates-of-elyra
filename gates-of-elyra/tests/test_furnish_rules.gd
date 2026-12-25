class_name TestFurnishRules
## The pure half of furnishing your house (FurnishRules).

static var _fails := 0


static func _ok(cond: bool, label: String) -> void:
	if not cond:
		_fails += 1
		print("  FAIL  furnish: %s" % label)


static func run_all() -> int:
	_fails = 0
	var spots: Array = [
		{ "id": "bed", "fits": "bed", "room": "bedroom", "pieces": [{ "at": [10, 20], "w": 64 }], "solid": [[0, 0, 4, 4]] },
		{ "id": "rug", "fits": "rug", "rug": [1, 2, 3, 4], "color": [0.5, 0.5, 0.5] },
		{ "id": "arm", "fits": "armchairs", "pieces": [{ "at": [1, 1], "w": 24, "face": "e" }, { "at": [2, 1], "w": 24, "face": "w" }] },
	]
	var house := { "walls": [[9, 9, 1, 1]], "furniture_solids": [[8, 8, 1, 1]], "spots": spots }
	var placed := { "bed": { "key": "bed_oak" }, "arm": { "key": "home_armchairs" } }
	_ok(FurnishRules.pieces(spots, {}).is_empty(), "an empty house draws no pieces")
	var p := FurnishRules.pieces(spots, placed)
	_ok(p.size() == 3 and p[0]["kind"] == "bed_oak" and p[1]["kind"] == "armchair_e" and p[2]["kind"] == "armchair_w", "a pair is two pieces, the plain ones by their own kinds")
	_ok(FurnishRules.solids(house, {}, true).size() == 2, "an empty spot walls nothing")
	_ok(FurnishRules.solids(house, placed, true).size() == 3, "a filled one does")
	_ok(FurnishRules.solids(house, placed, false).size() == 1, "only walls while it's being built")
	var plates := [{ "kind": "planks" }, { "kind": "plinth" }, { "kind": "rug" }]
	var with_rug := FurnishRules.with_rugs(plates, spots, { "rug": { "key": "rug_sun" } })
	_ok(with_rug.size() == 3 and with_rug[1]["kind"] == "rug" and with_rug[1]["style"] == "rug_sun", "the rug is laid under the plinths")
	_ok(FurnishRules.with_rugs(with_rug, spots, {}).size() == 2, "and taken up again")
	var inv := [{ "attrs": { "fits": "bed" }, "quantity": 1 }, { "attrs": { "fits": "bed" }, "quantity": 0 }, { "attrs": { "fits": "rug" }, "quantity": 2 }, { "quantity": 1 }]
	_ok(FurnishRules.that_fit(inv, "bed").size() == 1, "only what you have that fits")
	_ok(FurnishRules.newly(placed, placed).is_empty(), "nothing new")
	_ok(FurnishRules.newly({}, placed) == ["bed", "arm"], "both new")
	return _fails
