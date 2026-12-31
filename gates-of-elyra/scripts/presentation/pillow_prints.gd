class_name PillowPrints
extends SubViewport
## The footprints everyone leaves in the duvet (a pillow world's ground). Each is one instance of a MultiMesh (one draw call for all of them,
## and the shader fades each by its age, so nothing is touched again once it's made), drawn into a small map of just what's in view, which
## the ground's shader reads. The map is drawn again only when somebody has taken a step, the view has moved on, or a few times a second.

const TEXEL := 2.0
const ROOM := 48.0           # px of map past the edge of the view
const MOST := 1200
const LASTS := 90.0          # s until one has puffed back up: whole for the first third
const EVERY := 0.25

var _mm := MultiMesh.new()
var _mat := ShaderMaterial.new()
var _next := 0
var _t := 0.0
var _wait := 0.0
var _fresh := false
var _drawn := Rect2()        # what the map shows
var _steps: Dictionary = {}  # an actor's id -> [where it last put a foot down, which foot]


func _init() -> void:
	name = "Prints"
	transparent_bg = true
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	size = Vector2i(8, 8)
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0
	_mm.mesh = q
	_mm.instance_count = MOST
	_mm.visible_instance_count = 0
	_mat.shader = load("res://assets/pillow_print.gdshader")
	_mat.set_shader_parameter("lasts", LASTS)
	var all := MultiMeshInstance2D.new()
	all.multimesh = _mm
	all.material = _mat
	add_child(all)


## Somebody is at `p`: a foot goes down each time they've gone `stride` px, left then right.
func walk(id: int, p: Vector2, wide: float, stride: float) -> void:
	if not _steps.has(id):
		_steps[id] = [p, 1.0]
		return
	var s: Array = _steps[id]
	var gone := p - (s[0] as Vector2)
	var far := gone.length()
	if far < stride:
		return
	s[0] = p
	if far > stride * 6.0:       # (carried off somewhere: no print half way)
		return
	s[1] = -float(s[1])
	press(p + (gone / far).orthogonal() * float(s[1]) * wide * 0.42 * Vector2(1.0, 0.7), wide * 0.62, 0.85)


func press(p: Vector2, wide: float, deep: float) -> void:
	var r := wide / 0.45
	_mm.set_instance_transform_2d(_next, Transform2D(Vector2(r, 0), Vector2(0, r * PillowGround.FLAT), p))
	_mm.set_instance_custom_data(_next, Color(_t, deep, 0, 0))
	_next = (_next + 1) % MOST
	_mm.visible_instance_count = maxi(_mm.visible_instance_count, _next if _next > 0 else MOST)
	_fresh = true


func count() -> int:
	return _mm.visible_instance_count


## Call once a frame. Returns the part of the world the map shows now.
func update(delta: float, view: Rect2) -> Rect2:
	_t += delta
	_wait -= delta
	if _mm.visible_instance_count == 0 or not view.has_area():
		return Rect2()
	if not (_fresh or _wait <= 0.0 or not _drawn.encloses(view)):
		return _drawn
	_fresh = false
	_wait = EVERY
	var box := view.grow(ROOM)
	box.position = (box.position / TEXEL).floor() * TEXEL
	var want := Vector2i((box.size / TEXEL).ceil() / 8.0 + Vector2.ONE) * 8
	if size != want:
		size = want
	_drawn = Rect2(box.position, Vector2(size) * TEXEL)
	canvas_transform = Transform2D(Vector2(1.0 / TEXEL, 0), Vector2(0, 1.0 / TEXEL), -_drawn.position / TEXEL)
	_mat.set_shader_parameter("now", _t)
	render_target_update_mode = SubViewport.UPDATE_ONCE
	return _drawn
