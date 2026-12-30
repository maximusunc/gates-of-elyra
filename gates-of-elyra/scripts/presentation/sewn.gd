class_name Sewn
extends RefCounted
## What everything in a PILLOW world (Dozewood) is drawn with: the pictures in assets/sprites/pillow/, each with the way its cloth faces beside
## it, and the materials that light them (PillowGround's). A view that also has another look asks `Sewn.on()`; a view that is told its picture by
## the spec asks `Sewn.picture(path)`, which gives any other picture back just as it is.
##
## Two pictures in one: a CanvasTexture carries a second one along (Godot means it for light; here the shader reads it as NORMAL_TEXTURE), so
## everything can share one material and still have its own.

const ART := "res://assets/sprites/pillow/"
const TX := 3.0                       # texels a game px
static var ground: PillowGround = null
static var _index: Dictionary = {}
static var _pairs: Dictionary = {}
static var _blank: CanvasTexture = null


static func on() -> bool:
	return ground != null and is_instance_valid(ground)


static func index() -> Dictionary:
	if _index.is_empty():
		_index = WorldData.load_json("res://data/dz_pillow.json")
	return _index


## One of the wood's own, by name.
static func named(n: String) -> Texture2D:
	return picture(ART + n + "@3x.png")


static func picture(path: String) -> Texture2D:
	if path != "" and ResourceLoader.exists(path):
		return pair(load(path) as Texture2D)
	return _nothing() if path.begins_with(ART) else null


## What stands in for a picture that never arrived (a bad connection: the world opens anyway, AssetPacks): there, but nothing to see.
static func _nothing() -> Texture2D:
	if _blank == null:
		_blank = CanvasTexture.new()
		_blank.diffuse_texture = ImageTexture.create_from_image(Image.create(12, 12, false, Image.FORMAT_RGBA8))
	return _blank


static func pair(t: Texture2D) -> Texture2D:
	if t == null or t is CanvasTexture or not t.resource_path.begins_with(ART):
		return t
	var path := t.resource_path
	if not _pairs.has(path):
		var both := CanvasTexture.new()
		both.diffuse_texture = t
		var way := path.replace("@3x.png", "_n.png")
		if ResourceLoader.exists(way):
			both.normal_texture = load(way)
		_pairs[path] = both
	return _pairs[path]


## Game px a texel of `t` covers.
static func scale_of(t: Texture2D) -> float:
	if t is CanvasTexture:
		return 1.0 / TX
	return HiArt.scale_of(t.resource_path) if t != null else 1.0


## How far below its foot a picture goes, px.
static func foot(n: String) -> float:
	return float((index()["feet"] as Dictionary).get(n, 8.0))


## Have `ci` lit like everything else there. sort: "stands", "own" (its light is painted in), "walks".
static func light(ci: CanvasItem, sort := "stands") -> void:
	if on():
		ci.material = ground.material_for(sort)
		ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## A picture stood with its foot at `at`, sorted `toward` px nearer us.
static func sprite(n: String, at: Vector2, toward := 0.0, sort := "stands") -> Sprite2D:
	var s := Sprite2D.new()
	s.name = n
	s.texture = named(n)
	s.centered = false
	s.position = at + Vector2(0, toward)
	s.scale = Vector2.ONE / TX
	s.offset = Vector2(-s.texture.get_width() * 0.5, (foot(n) - toward) * TX - s.texture.get_height())
	light(s, sort)
	return s


## Cut frame `f` (each `size` game px) out of an atlas for a Sprite2D: they run along its rows. The sprite's scale and offset are left alone.
static func cut(s: Sprite2D, f: int, size: Vector2) -> void:
	var k := scale_of(s.texture)
	var px := size / k
	var across := maxi(1, int(round(s.texture.get_width() / px.x)))
	s.region_enabled = true
	s.region_rect = Rect2(Vector2(f % across, f / across) * px, px)
