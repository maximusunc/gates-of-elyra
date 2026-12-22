class_name TideLayer
extends Node2D
## EBBMERE's sea: the one node that draws the tide. A child of WorldArt (above the ground, props and litter,
## under every character and tree in the y-sorted Scenery), it is ONE rectangle with ONE shader
## (assets/wash_tide.gdshader: wet paint moving over the finished drawing) that reads the world's baked seabed (TideField) and the current tide level and
## works out, per fragment, whether it is sea, shallows, foam, wet gloss or dry sand. Nothing is rebuilt per
## frame and no render target is used: the director hands it a level once a frame (a uniform) and that is the
## whole cost, plus a handful of small ripples where you and your companion wade. The rectangle covers only
## the part of the flats the water can ever reach, so draw cost follows what is on screen.
## Config: the world's `tide` block (`look` colours and bands).

const RIPPLE_LIFE := 1.2
const RIPPLE_EVERY := 0.30

var _field: TideField
var _mat: ShaderMaterial
var _extent := Rect2()
var _level := 0.5
var _time := 0.0
var _walkers: Callable
var _rings: Rings                  # the wading ripples (a node of their own: the sea's shader would paint over them)
var _prev := {}                   # instance id -> last position (for the wading ripples)
var _wade_t := {}                 # instance id -> seconds to the next ripple


func setup(tide: Dictionary, field: TideField, walkers: Callable) -> bool:
	_field = field
	_walkers = walkers
	if field == null or field.is_empty():
		set_process(false)
		return false
	var look: Dictionary = tide.get("look", {})
	_extent = field.wet_extent(float(tide.get("level_high", 0.78)), float(look.get("wet_band", 0.10)) + 0.03)
	if _extent.size.y <= 0.0:
		set_process(false)
		return false
	var tex := ImageTexture.create_from_image(field.to_image())
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/wash_tide.gdshader")
	for key in ["sheet", "soft"]:
		_mat.set_shader_parameter(key, load(String(look[key])))
	_mat.set_shader_parameter("seabed", tex)
	var r := field.rect()
	_mat.set_shader_parameter("field_rect", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	_mat.set_shader_parameter("deep_elev", field.deep_elev)
	for key in ["deep", "mid", "shallow", "foam", "wet", "sky", "blush"]:
		if look.has(key):
			_mat.set_shader_parameter(key + "_col", WorldData.to_color(look[key]))
	if look.has("wet_band"):
		_mat.set_shader_parameter("wet_band", float(look["wet_band"]))
	material = _mat
	_rings = Rings.new()
	_rings.name = "Ripples"
	add_child(_rings)
	return true


func extent() -> Rect2:
	return _extent


func level() -> float:
	return _level


## The director's one call per frame.
func set_level(l: float) -> void:
	_level = l
	if _mat != null:
		_mat.set_shader_parameter("level", l)


func _process(delta: float) -> void:
	_time += delta
	if _mat != null:
		_mat.set_shader_parameter("time", _time)
	_update_wading(delta)


## A ring spreads from the feet of you and your companion as you wade (only the two that are yours: a friend's
## ripples would need a velocity we don't have and cost more than they say).
func _update_wading(delta: float) -> void:
	if not _walkers.is_valid() or _field == null:
		return
	var list: Array = _walkers.call()
	for i in mini(2, list.size()):
		var w: Node2D = list[i]
		if not is_instance_valid(w):
			continue
		var id := w.get_instance_id()
		var foot: Vector2 = w.position   # a character's feet stand on its origin (CharacterAnchors)
		var last: Vector2 = _prev.get(id, foot)
		_prev[id] = foot
		var speed := foot.distance_to(last) / maxf(delta, 0.0001)
		var left := float(_wade_t.get(id, 0.0)) - delta
		if speed > 14.0 and left <= 0.0 and _field.depth(foot, _level) > 0.012 and not _field.is_deep(foot):
			_rings.add(foot)
			left = RIPPLE_EVERY
		_wade_t[id] = left


func _draw() -> void:
	if _extent.size.y <= 0.0:
		return
	draw_rect(_extent, Color.WHITE)


## The rings that spread from wading feet: two or three loose strokes of bare paper each, never a whole circle. Idle (and
## not redrawn) while nobody wades.
class Rings extends Node2D:
	var _list: Array = []          # { pos, age, turn }

	func add(at: Vector2) -> void:
		_list.append({ "pos": at, "age": 0.0, "turn": fposmod(at.x * 0.7 + at.y * 1.3, TAU) })
		set_process(true)

	func _process(delta: float) -> void:
		for r in _list:
			r["age"] = float(r["age"]) + delta
		_list = _list.filter(func(r: Dictionary) -> bool: return float(r["age"]) < RIPPLE_LIFE)
		queue_redraw()
		if _list.is_empty():
			set_process(false)

	func _draw() -> void:
		for r in _list:
			var p: float = float(r["age"]) / RIPPLE_LIFE
			draw_set_transform(r["pos"], 0.0, Vector2(1.0, 0.45))
			for k in 3:
				var a := float(r["turn"]) + k * TAU / 3.0
				draw_arc(Vector2.ZERO, 4.0 + p * 15.0 + k * 0.8, a, a + 1.5, 9, Color(1.0, 1.0, 0.98, 0.8 * (1.0 - p)), 1.3 * (1.0 - 0.5 * p), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
