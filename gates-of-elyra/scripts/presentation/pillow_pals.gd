class_name PillowPals
extends RefCounted
## The animals as pillow dolls (Dozewood): for each coat a sheet laid out like the one it stands in for, with a second half under it saying
## which way each bit faces (assets/pillow_actor.gdshader). Made by tools/softwood/pals.py and pals_pack.py; how each is laid out is in
## data/pillow_pals.json. An animal or a coat with none keeps its own sheet.

const DIR := "res://assets/pals/pillow/"
static var _index: Dictionary = {}
static var _made: Dictionary = {}      # an animal's sheet -> [texture, cfg]


## What to draw instead of `tex` (a PalView sheet) and its cfg: [texture, cfg], or [].
static func sheet(tex: Texture2D, cfg: Dictionary) -> Array:
	var file := tex.resource_path.get_file().get_basename()
	var key := "%s:%s" % [file, cfg.get("pose", "")]
	if _made.has(key):
		return _made[key]
	if _index.is_empty():
		_index = WorldData.load_json("res://data/pillow_pals.json")
	var own: Array = []
	if _index.has(file) and ResourceLoader.exists(DIR + file + ".png"):
		var s: Dictionary = _index[file]
		var c := cfg.duplicate()
		c.merge(s, true)
		c["scale"] = 1.0 / float(s["density"])
		c["feet"] = [s["foot"], s["foot"], s["foot"], s["foot"], s["foot"]]
		c["smooth"] = true
		own = [load(DIR + file + ".png"), c]
	_made[key] = own
	return own
