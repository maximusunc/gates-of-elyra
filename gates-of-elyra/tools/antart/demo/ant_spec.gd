extends RefCounted
## Thimblewick as an ant would see it, while it's only being tried out: the live world's fixture, patched. For tests/shot_ant.gd and the
## page it can be walked about on (demo.gd). Not part of the game.

const ART := "res://assets/sprites/ant/"


static func patched() -> Dictionary:
	var spec: Dictionary = WorldData.load_json("res://tests/world_fixtures/thimblewick.json")
	var ents: Dictionary = spec["art"]["entities"]
	var kinds := { "tree": ["grass0", "grass1", "grass2"], "grass": ["grass0", "grass1", "grass2"], "clover": ["clover0", "clover1"], "daisy": ["daisy"], "poppy": ["poppy"], "cosmos": ["cosmos"],
		"dandelion": ["dandelion"], "foxglove": ["foxglove"], "bluebell": ["bluebell"], "great_tree": ["great_gold", "great_ember"], "picket": ["picket0", "picket1", "picket2", "picket0", "picket1", "picket_lean"], "cup": ["cup"], "dew": ["dew"] }
	for k in kinds:
		var e := { "render": "sprite", "sway": 0.0 if k in ["picket", "cup", "dew"] else 1.0, "foot": 7.0 if k in ["tree", "grass"] else 4.0, "mipmaps": true, "variants": [] }
		for v in kinds[k]:
			e["variants"].append({ "sprite": ART + v + "@3x.png" })
		if k == "cup":
			e["foot"] = 26.0
		ents[k] = e
	ents["ambient_life"] = { "butterflies": { "count": 0 } }
	ents["ground"] = { "render": "ant" }
	ents.erase("understory")
	ents["understory"] = { "density": 0.0 }
	spec["art"]["actor_look"] = { "ant": {} }
	var trees: Array = spec["trees"]
	for p in spec["props"]:
		if String(p["type"]) == "dewdrop":
			trees.append([p["position"][0], p["position"][1], "dew"])
	spec["props"] = []
	spec["pickups"] = []
	spec["trees"] = trees.filter(func(t: Array) -> bool: return not _open(WorldData.to_vec2(t)) or String(t[2]) == "picket")
	trees = spec["trees"]
	trees.append([0, 196, "cup"])
	# more grass: at this size it's a forest
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 900:
		var at := Vector2(r.randf_range(-1560, 1560), r.randf_range(-1160, 1160))
		if _open(at) or absf(at.y + 700.0) < 26.0 or AntGround.off_path(at, spec["paths"]) < 34.0:
			continue
		trees.append([at.x, at.y, ["grass", "grass", "grass", "clover", "dew"][r.randi() % 5]])
	spec["atmosphere"] = { "day_tint": [1, 1, 1], "vignette": { "strength": 0.0 }, "wind": { "strength": 2.2, "speed": 0.8 } }
	spec["view"] = { "projection": "perspective", "shader": "res://assets/ant_view.gdshader", "camera": { "height": 46, "back": 176, "pitch_deg": 0, "shift": 44, "far": 900 },
		"linger_camera": { "height": 40, "back": 160, "pitch_deg": 0, "shift": 48, "far": 900 }, "sky": {}, "backdrop": {}, "faded": 0.0, "near_fade": [2.1, 2.5] }
	return spec


## The two places looked at: open ground before the cup, and along the foot of the fence.
static func _open(p: Vector2) -> bool:
	return p.distance_to(Vector2(0, 150)) < 200.0 or (absf(p.x + 20.0) < 95.0 and p.y > 100.0 and p.y < 640.0) or (p.y < -610.0 and p.y > -700.0) or (absf(p.x - 150.0) < 70.0 and p.y < -480.0 and p.y > -700.0)
