class_name AntGround
extends RefCounted
## An ANT'S world (Thimblewick, being tried out): gives the perspective view's ground its soil, its path of grains, its shade and its far
## garden (assets/ant_view.gdshader), and makes the eye it's all seen with (assets/ant_eye.gdshader).

const ART := "res://assets/sprites/ant/"
const TEXEL := 8.0
const PATH := 26.0      # px, half a path's width


static func off_path(p: Vector2, paths: Array) -> float:
	var best := INF
	for s in paths:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, WorldData.to_vec2(s["from"]), WorldData.to_vec2(s["to"]))))
	return best


## r: how far inside a path (0.5 + px / 128); g: how much stands over the place.
static func map_of(area: Rect2, spec: Dictionary) -> Image:
	var size := Vector2i((area.size / TEXEL).ceil())
	var data := PackedByteArray()
	data.resize(size.x * size.y * 2)
	for s in spec["paths"]:
		var a := WorldData.to_vec2(s["from"])
		var b := WorldData.to_vec2(s["to"])
		_stamp(data, size, area, 0, Rect2(a, Vector2.ZERO).expand(b).grow(PATH + 64.0), func(p: Vector2) -> float: return 0.5 + (PATH - p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))) / 128.0)
	for t in spec["trees"]:
		var c := WorldData.to_vec2(t)
		var kind := String(t[2]) if t.size() > 2 else ""
		if kind == "dew":
			continue
		var r := 170.0 if kind == "cup" else (22.0 if kind == "picket" else 46.0)
		_stamp(data, size, area, 1, Rect2(c, Vector2.ZERO).grow(r), func(p: Vector2) -> float: return 1.0 - p.distance_to(c) / r)
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RG8, data)


static func _stamp(data: PackedByteArray, size: Vector2i, area: Rect2, channel: int, box: Rect2, how: Callable) -> void:
	var lo := Vector2i(((box.position - area.position) / TEXEL).floor()).clamp(Vector2i.ZERO, size)
	var hi := Vector2i(((box.end - area.position) / TEXEL).ceil()).clamp(Vector2i.ZERO, size)
	for y in range(lo.y, hi.y):
		for x in range(lo.x, hi.x):
			var v := int(clampf(how.call(area.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * TEXEL), 0.0, 1.0) * 255.0)
			var i := (y * size.x + x) * 2 + channel
			if v > data[i]:
				data[i] = v


static func dress(view: PerspectiveView, spec: Dictionary) -> void:
	var mat := view.ground_material()
	mat.set_shader_parameter("soil", load(ART + "soil.png"))
	mat.set_shader_parameter("sand", load(ART + "sand.png"))
	mat.set_shader_parameter("garden", load(ART + "far.png"))
	var b: Dictionary = spec["bounds"]
	var area := Rect2(WorldData.to_vec2(b["min"]), WorldData.to_vec2(b["max"]) - WorldData.to_vec2(b["min"])).grow(TEXEL * 8)
	var img := map_of(area, spec)
	mat.set_shader_parameter("map", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("map_rect", Vector4(area.position.x, area.position.y, img.get_width() * TEXEL, img.get_height() * TEXEL))


## `lenses`: how many to a ring (fewer: bigger), or 0 for the shader's own.
static func eye(lenses := 0.0) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "AntEye"
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/ant_eye.gdshader")
	if lenses > 0.0:
		mat.set_shader_parameter("round_us", lenses)
	rect.material = mat
	layer.add_child(rect)
	return layer
