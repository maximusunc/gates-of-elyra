class_name TestPlantRules
extends RefCounted
## PlantRules: the tufts match the vectors the server is held to, and what each tool may work on.


static func run_all() -> int:
	var fails := 0
	var v: Dictionary = WorldData.load_json("res://tests/world_fixtures/plant_vectors.json")
	for h in v["hashes"]:
		if PlantRules.stir(h[0]) != int(h[1]):
			printerr("plant hash differs for ", h[0])
			fails += 1
	for w in v["worlds"]:
		var core: Dictionary = WorldData.load_json("res://tests/world_fixtures/%s.json" % w["world"])
		var got := PlantRules.tufts(core, int(w["day"]))
		var same := got.size() == (w["tufts"] as Array).size()
		for i in mini(got.size(), (w["tufts"] as Array).size()):
			var t: Array = w["tufts"][i]
			same = same and got[i]["id"] == t[0] and got[i]["x"] == int(t[1]) and got[i]["y"] == int(t[2]) and got[i]["kind"] == t[3]
		if not same:
			printerr("plant tufts differ in ", w["world"])
			fails += 1
	var vale := { "world_id": "vale", "chopping": false, "trees": [[0, 0, "vale_grass_a"], [100, 0, "vale_oak"]] }
	var checks := [
		PlantRules.cuttable(vale, 1).size() == 1,
		PlantRules.shakeable(vale).size() == 1 and PlantRules.shakeable(vale)[0]["tree"] == 1,
		PlantRules.tappable(vale).size() == 1,
		_works(vale, "chopping") == [true, true],
		_works(vale, "shaking") == [false, true],
		_works(vale, "tapping") == [true, false],
		PlantRules.cuttable({ "world_id": "the-ruin", "trees": [[0, 0, "vale_grass_a"]] }, 1).is_empty(),
	]
	for i in checks.size():
		if not checks[i]:
			printerr("plant rules check ", i)
			fails += 1
	return fails


## With one of a world's three switches off: whether its trees can still be shaken, and tapped. (Each stands on its own; the axe
## doesn't read the other two: HarvestDirector.)
static func _works(core: Dictionary, off: String) -> Array:
	var c := core.duplicate()
	c.erase("chopping")
	c[off] = false
	return [not PlantRules.shakeable(c).is_empty(), not PlantRules.tappable(c).is_empty()]
