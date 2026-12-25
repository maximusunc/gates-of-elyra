class_name AntLand
extends RefCounted
## Where everything grows in the garden seen from inside (AntGarden), worked out from the world's spec and nothing else, so it comes out
## the same every time and for everyone. What stands in the way (the spec's `trees`) stays exactly where it is; between them grows what's
## only there to be walked through: thick in the thickets, thin in the glades, none on the paths or round the things that matter.

const PX := 32.0
const PATCH := 7.0                     # units, a patch of the garden made and shown together
const TEXELS := 3.0                    # of the paths' picture, a unit
const MARGIN := 12.0                   # units past the world's edge that still grow
const TALL := ["grass", "grass", "grass", "grass", "clover", "clover", "daisy", "cosmos", "poppy", "bluebell"]

var bounds: Rect2                      # px
var fence_y := -700.0
var gaps: Array = []
var _lines: Array = []                 # the paths, [from, to] px
var _keep: Array = []                  # [at, how far round it stays open] px
var _spilled: Array[Vector2] = []       # earth, out of a tipped pot, px
var _trees := {}                       # patch -> [[at, kind]...]
var _thick := FastNoiseLite.new()
var _data := PackedByteArray()
var _size := Vector2i.ZERO
var _corner := Vector2.ZERO            # units


func _init(spec: Dictionary, extra: Dictionary = {}) -> void:
	var b: Dictionary = spec["bounds"]
	bounds = Rect2(WorldData.to_vec2(b["min"]), WorldData.to_vec2(b["max"]) - WorldData.to_vec2(b["min"]))
	_thick.seed = 12
	_thick.frequency = 0.0042
	for p in spec.get("paths", []):
		_lines.append([WorldData.to_vec2(p["from"]), WorldData.to_vec2(p["to"])])
	for t in extra.get("trails", []):
		for i in (t as Array).size() - 1:
			_lines.append([WorldData.to_vec2(t[i]), WorldData.to_vec2(t[i + 1])])
	for g in ((spec.get("secret", {}) as Dictionary).get("reveal", {}) as Dictionary).get("gaps", []):
		var gap := { "id": String(g["id"]), "at": Vector2(WorldData.to_vec2(g["mouth"]).x, fence_y), "inside": WorldData.to_vec2(g["inside"]), "cache": WorldData.to_vec2(g["cache"]) }
		gaps.append(gap)
	for p in spec.get("ponds", []):
		_keep.append([WorldData.to_vec2(p["center"]), float(p["radius"]) + 92.0])
	for p in spec.get("props", []):
		if String(p["type"]) != "teacup":
			_keep.append([WorldData.to_vec2(p["position"]), float({ "tw_hanky": 104.0, "watering_can": 118.0, "coiled_hose": 124.0, "tipped_pot": 120.0, "lost_button": 72.0, "seed_packet": 62.0, "clothes_peg": 60.0, "snail_shell": 48.0 }.get(String(p["type"]), 36.0))])
			if String(p["type"]) == "tipped_pot":
				_spilled.append(WorldData.to_vec2(p["position"]) + Vector2(-34, 26))
	for p in spec.get("portals", []):
		_keep.append([WorldData.to_vec2(p["position"]), 74.0])
	for p in spec.get("pickups", []):
		_keep.append([WorldData.to_vec2(p["position"]), 26.0])
	_keep.append([WorldData.to_vec2(spec["player_spawn"]), 86.0])
	for t in spec.get("trees", []):
		_plant(Vector2(float(t[0]), float(t[1])), String(t[2]) if (t as Array).size() > 2 else "grass")
	for l in spec.get("landmarks", []):
		_keep.append([WorldData.to_vec2(l["position"]), 60.0])
	_draw_paths()


func _plant(at: Vector2, kind: String) -> void:
	var key := patch_of(at)
	if not _trees.has(key):
		_trees[key] = []
	_trees[key].append([at, kind])


static func patch_of(at: Vector2) -> Vector2i:
	return Vector2i((at / PX / PATCH).floor())


## The patches the garden is made of: its own ground and MARGIN round it.
func has_patch(key: Vector2i) -> bool:
	return bounds.grow(MARGIN * PX).intersects(Rect2(Vector2(key) * PATCH * PX, Vector2.ONE * PATCH * PX))


# ---------------------------------------------------------------------------------------------------- the paths

## How near a path everywhere is, as a picture for the ground's shader (r: 1 on its middle, 0 from 3 units off it; g: bare worn earth).
func paths_picture() -> Image:
	return Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RG8, _data)


## Where that picture lies: its corner and how wide it is, in units.
func paths_rect() -> Vector4:
	return Vector4(_corner.x, _corner.y, _size.x / TEXELS, _size.y / TEXELS)


func _draw_paths() -> void:
	var all := Rect2(bounds.position / PX, bounds.size / PX).grow(4.0)
	_corner = all.position
	_size = Vector2i((all.size * TEXELS).ceil())
	_data.resize(_size.x * _size.y * 2)
	for l in _lines:
		_stamp(l[0], l[1], 0, 3.0)
	for g in gaps:
		_stamp(g["at"] + Vector2(0, 34), g["inside"], 1, 1.9)
		_stamp(g["inside"], g["cache"], 1, 1.3)
	for at: Vector2 in _spilled:
		_stamp(at, at, 1, 3.4)


func _stamp(a: Vector2, b: Vector2, channel: int, reach: float) -> void:
	a = (a / PX - _corner) * TEXELS
	b = (b / PX - _corner) * TEXELS
	var r := reach * TEXELS
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(r)
	var ab := b - a
	var long := maxf(ab.length_squared(), 0.0001)
	for y in range(maxi(0, int(box.position.y)), mini(_size.y, int(box.end.y) + 1)):
		for x in range(maxi(0, int(box.position.x)), mini(_size.x, int(box.end.x) + 1)):
			var p := Vector2(x + 0.5, y + 0.5) - a
			var t := clampf(p.dot(ab) / long, 0.0, 1.0)
			var v := int(255.0 * (1.0 - p.distance_to(ab * t) / r))
			var i := (y * _size.x + x) * 2 + channel
			if v > _data[i]:
				_data[i] = v


## How far a place is from the nearest path, px (96 when it's further than that).
func off_path(p: Vector2) -> float:
	var q := Vector2i(((p / PX - _corner) * TEXELS).floor())
	if q.x < 0 or q.y < 0 or q.x >= _size.x or q.y >= _size.y:
		return 96.0
	return (1.0 - _data[(q.y * _size.x + q.x) * 2] / 255.0) * 96.0


# ------------------------------------------------------------------------------------------------- what grows

## May something tall that isn't in the spec grow here?
func open_for(p: Vector2, near: Array) -> bool:
	if off_path(p) < 48.0 or absf(p.y - fence_y) < 34.0:
		return false
	for k in near:
		if p.distance_to(k[0]) < k[1]:
			return false
	if p.y < fence_y + 80.0 and p.y > fence_y - 160.0:
		for g in gaps:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, g["at"], g["inside"])) < 58.0 or p.distance_to(Geometry2D.get_closest_point_to_segment(p, g["inside"], g["cache"])) < 50.0:
				return false
			if g["at"].distance_to(p) < 90.0 and p.y > fence_y:
				return false
	return true


## Plants snipped short just now (the shears), by where they stand.
var cut: Dictionary = {}


## Everything growing in a patch: [[at px, kind, size]...], the same every time it's asked.
func grown(key: Vector2i) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	var box := Rect2(Vector2(key) * PATCH * PX, Vector2.ONE * PATCH * PX)
	var near := _keep.filter(func(k: Array) -> bool: return box.grow(k[1]).has_point(k[0]))
	var out: Array = []
	var stand: Array[Vector2] = []
	for t in _trees.get(key, []):
		if t[1] != "picket":
			out.append([t[0], t[1], r.randf_range(0.88, 1.18) * (0.4 if cut.has((t[0] as Vector2).round()) else 1.0)])
			stand.append(t[0])
	const TRY := 6
	for j in TRY:
		for i in TRY:
			var at := box.position + (Vector2(i, j) + Vector2(r.randf(), r.randf())) * box.size / TRY
			var pick := r.randi()
			var size := r.randf_range(0.80, 1.18)
			var luck := r.randf()
			var thick := clampf(_thick.get_noise_2dv(at) * 1.5 + 0.44, 0.10, 0.80)
			if not bounds.has_point(at):
				thick = 0.95            # past the edge it closes in
			if luck > thick or not open_for(at, near) or stand.any(func(s: Vector2) -> bool: return s.distance_squared_to(at) < 34.0 * 34.0):
				if r.randf() < 0.42 and off_path(at) > 32.0 and absf(at.y - fence_y) > 8.0 and not near.any(func(k: Array) -> bool: return at.distance_to(k[0]) < k[1] * 0.80):
					out.append([at, "low", r.randf_range(0.25, 0.7)])      # short grass in the open
				continue
			stand.append(at)
			out.append([at, TALL[pick % TALL.size()], size])
	for p in stand:
		for i in 2 + r.randi() % 2:
			out.append([p + Vector2.from_angle(r.randf() * TAU) * r.randf_range(10, 26), "low", r.randf_range(0.55, 1.1)])
	# along the feet of the fence
	if box.position.y <= fence_y + 14.0 and box.end.y > fence_y + 14.0:
		for i in 40:
			var p := Vector2(box.position.x + r.randf() * box.size.x, fence_y + [-12.0, 13.0][i % 2] + r.randf_range(-6, 6))
			if not gaps.any(func(g: Dictionary) -> bool: return absf(p.x - g["at"].x) < 16.0):
				out.append([p, "low", r.randf_range(0.3, 0.75)])
	return out


## The fence's pickets in a patch, px.
func pickets(key: Vector2i) -> Array:
	var out: Array = []
	for t in _trees.get(key, []):
		if t[1] == "picket":
			out.append(t[0])
	var box := Rect2(Vector2(key) * PATCH * PX, Vector2.ONE * PATCH * PX)
	if box.position.y <= fence_y and box.end.y > fence_y:      # it goes on past the garden's edges
		var x := ceilf(box.position.x / 12.0) * 12.0
		while x < box.end.x:
			if x < bounds.position.x + 2.0 or x > bounds.end.x - 2.0:
				out.append(Vector2(x, fence_y))
			x += 12.0
	return out


## Pebbles in a patch: [at px, size], most along the paths.
func pebbles(key: Vector2i) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(key) + 5
	var box := Rect2(Vector2(key) * PATCH * PX, Vector2.ONE * PATCH * PX)
	var out: Array = []
	for i in 90:
		var at := box.position + Vector2(r.randf(), r.randf()) * box.size
		var off := off_path(at)
		var size := 0.03 + 0.17 * pow(r.randf(), 4.0)
		var luck := r.randf()
		if off < 20.0:
			size = minf(size, 0.05)
		if luck > (0.9 if off < 48.0 else 0.10) or (absf(at.y - fence_y) < 12.0 and size > 0.06):
			continue
		out.append([at, size])
	return out
