class_name PillowPals
extends RefCounted
## The animals as pillow dolls (Dozewood). Each kind has one sheet of undyed cloth for all its coats, laid out like the one it stands in for
## (tools/softwood/pals.py and pals_pack.py; how, and each coat's four colours, is in data/pillow_pals.json). A coat is that sheet with its
## colours beside it: a CanvasTexture carries a second, tiny picture along, and assets/pillow_actor.gdshader dyes the animal as it's drawn. So
## changing coat costs nothing, and nothing has to be told which coat a node is wearing.

const DIR := "res://assets/pals/pillow/"
static var _index: Dictionary = {}
static var _made: Dictionary = {}      # an animal's sheet -> [texture, cfg]


## What to draw instead of `tex` (a PalView sheet, "fox_2.png" or "fox_2_poses.png") and its cfg: [texture, cfg], or [].
static func sheet(tex: Texture2D, cfg: Dictionary) -> Array:
	var file := tex.resource_path.get_file().get_basename()
	var key := "%s:%s" % [file, cfg.get("pose", "")]
	if _made.has(key):
		return _made[key]
	if _index.is_empty():
		_index = WorldData.load_json("res://data/pillow_pals.json")
	var own: Array = []
	var name := file.split("_")            # kind, coat[, "poses"]
	if name.size() >= 2 and _index.has(name[0]) and name[1].is_valid_int() and ResourceLoader.exists(DIR + name[0] + ("_poses.png" if name.size() > 2 else ".png")):
		var kind: Dictionary = _index[name[0]]
		var coats: Array = kind["coats"]
		var posed := name.size() > 2
		var c := cfg.duplicate()
		c.merge(kind["poses" if posed else "main"], true)
		c["scale"] = 1.0 / float(c["density"])
		c["feet"] = [c["foot"], c["foot"], c["foot"], c["foot"], c["foot"]]
		c["smooth"] = true
		var dyed := CanvasTexture.new()
		dyed.diffuse_texture = load(DIR + name[0] + ("_poses.png" if posed else ".png"))
		dyed.normal_texture = _swatch(coats[posmod(int(name[1]), coats.size())])
		own = [dyed, c]
	_made[key] = own
	return own


static func _swatch(colours: Array) -> Texture2D:
	var img := Image.create(4, 1, false, Image.FORMAT_RGB8)
	for i in 4:
		img.set_pixel(i, 0, Color(String(colours[i])))
	return ImageTexture.create_from_image(img)
