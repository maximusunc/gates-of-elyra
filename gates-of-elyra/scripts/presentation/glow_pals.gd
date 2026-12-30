class_name GlowPals
extends RefCounted
## The animals in the glowing Nocthollow. Each kind has one sheet for all its coats, made from its 3D model, that says what colour each dot takes and which way it
## faces (tools/nightlight/pals.py; data/glow_pals.json says how it's laid out and each coat's eight colours). A coat is that sheet with its colours beside it, as
## PillowPals does it: a CanvasTexture carries a second, tiny picture along, and assets/glow_actor.gdshader colours and lights the animal as it's drawn.

const DIR := "res://assets/pals/glow/"
static var _index: Dictionary = {}
static var _made: Dictionary = {}      # an animal's sheet -> [texture, cfg]


## What to draw instead of `tex` (a PalView sheet, "fox_2.png" or "fox_2_poses.png") and its cfg: [texture, cfg], or [].
static func sheet(tex: Texture2D, cfg: Dictionary) -> Array:
	var file := tex.resource_path.get_file().get_basename()
	var key := "%s:%s" % [file, cfg.get("pose", "")]
	if _made.has(key):
		return _made[key]
	if _index.is_empty():
		_index = WorldData.load_json("res://data/glow_pals.json")
	var own: Array = []
	var name := file.split("_")            # kind, coat[, "poses"]
	var path := DIR + name[0] + ("_poses.png" if name.size() > 2 else ".png")
	if name.size() >= 2 and _index.has(name[0]) and name[1].is_valid_int() and ResourceLoader.exists(path):
		var kind: Dictionary = _index[name[0]]
		var coats: Array = kind["coats"]
		var laid: Dictionary = kind["poses" if name.size() > 2 else "main"]
		var c := cfg.duplicate()
		var finer := float(laid["density"]) / float(cfg.get("density", 1))
		c.merge(laid, true)
		c["scale"] = float(cfg.get("scale", 1.0)) / finer
		c["feet"] = (cfg.get("feet", []) as Array).map(func(gap: float) -> float: return gap * finer - float(laid["cut"]))      # (its cells are cut down to what's in them)
		c["smooth"] = true
		var dyed := CanvasTexture.new()
		dyed.diffuse_texture = load(path)
		dyed.normal_texture = _swatch(coats[posmod(int(name[1]), coats.size())])
		own = [dyed, c]
	_made[key] = own
	return own


static func _swatch(colours: Array) -> Texture2D:
	var img := Image.create(colours.size(), 1, false, Image.FORMAT_RGB8)
	for i in colours.size():
		img.set_pixel(i, 0, Color(String(colours[i])))
	return ImageTexture.create_from_image(img)
