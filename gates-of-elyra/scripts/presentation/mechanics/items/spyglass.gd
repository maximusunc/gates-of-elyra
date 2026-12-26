extends PlayItemDirector
## THE SPYGLASS. Hold Use and your view slides a long way the way you're facing (drag to turn it), in a round brass frame,
## as far as the world's edge; let go and it comes home. You don't move, and you see no better than you would from there.
## Off where seeing far would give the game away (`attrs.not_in`), and in a world already seen from inside.

const DRAG_MIN := 8.0

var _looking := false
var _returning := false
var _dist := 0.0
var _dir := Vector2.RIGHT
var _drag := Vector2.ZERO
var _lens: Lens = null
var _attrs: Dictionary = {}
var _since := 0.0
## Tests hold the button without a finger.
var hold_override := false


func set_held(item: Dictionary) -> void:
	if not item.is_empty():
		_attrs = item.get("attrs", {}) if item.get("attrs", {}) is Dictionary else {}
	else:
		_stop()


func allowed_here() -> bool:
	return not world_id() in _attrs.get("not_in", []) and PerspectiveView.active == null


func ready_to(item: Dictionary) -> Dictionary:
	_attrs = item.get("attrs", _attrs)
	return { "ready": allowed_here(), "verb": "Hold to look" if allowed_here() else "Not here" }


func steps_aside(_item: Dictionary) -> bool:
	return not kit.player.is_sitting()


func busy() -> bool:
	return _looking


func use(item: Dictionary) -> void:
	_attrs = item.get("attrs", _attrs)
	if not allowed_here():
		kit.hint("The glass stays in your pocket here.")
		return
	var cam: CameraRig = _camera()
	if _looking or cam == null or bool(cam.get("_cinematic")):
		return
	_looking = true
	_returning = false
	_dist = 0.0
	_since = 0.0
	_drag = Vector2.ZERO
	_dir = kit.player.facing().normalized()
	_lens = Lens.new()
	var ui: Node = kit.host.get_node("UI")
	ui.add_child(_lens)
	ui.move_child(_lens, 0)
	var view := items.held_view()
	if view != null:
		view.play("lift")
	items.using("spyglass", "look", kit.player.position + _dir * 40.0)


func _camera() -> CameraRig:
	return kit.host.get("_camera") as CameraRig


func _pressed() -> bool:
	if hold_override or Input.is_physical_key_pressed(KEY_F):
		return true
	var b: Variant = kit.host.get("_use_button")
	return b != null and (b as UseButton).held()


func _stop() -> void:
	if not _looking:
		return
	_looking = false
	var cam := _camera()
	if cam != null:
		cam.end_hold()
	if is_instance_valid(_lens):
		_lens.queue_free()
	_lens = null
	items.show_using({})


func _exit_tree() -> void:
	if _looking and kit != null and is_instance_valid(kit.host):
		_stop()


func update(delta: float) -> void:
	if not _looking:
		return
	_since += delta
	var cam := _camera()
	if cam == null or kit.player.velocity.length() > 20.0:
		_stop()
		return
	if not _returning and not _pressed():
		_returning = true
		if _since < 0.35:
			kit.hint("Hold the button down to look.")
	var far := float(_attrs.get("far", 480))
	var speed := float(_attrs.get("speed", 190))
	_dist = move_toward(_dist, 0.0 if _returning else far, delta * (speed * 3.0 if _returning else speed))
	if _drag.length() > DRAG_MIN:
		_dir = _dir.slerp(_drag.normalized(), 1.0 - exp(-4.0 * delta))
	cam.hold_view(kit.player.position + _dir * _dist, cam.zoom.x)
	_lens.strength = clampf(_dist / 90.0, 0.0, 1.0)
	if _returning and _dist <= 0.0:
		_stop()


## Drag anywhere while looking to turn the glass.
func _input(event: InputEvent) -> void:
	if not _looking or TapInput.is_touch_twin(event):
		return
	if event is InputEventScreenDrag:
		_drag = (_drag + (event as InputEventScreenDrag).relative).limit_length(60.0)
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_drag = (_drag + (event as InputEventMouseMotion).relative).limit_length(60.0)


## The round frame: dark outside, a brass rim. One full-screen quad, its shader told only how far out we are.
class Lens extends ColorRect:
	const SHADER := """
shader_type canvas_item;
uniform float strength = 0.0;
uniform vec2 size = vec2(640.0, 360.0);
void fragment() {
	vec2 p = (UV - 0.5) * size;
	float r = min(size.x, size.y) * mix(0.9, 0.44, strength);
	float d = length(p) - r;
	vec4 dark = vec4(0.04, 0.06, 0.09, 0.94);
	vec3 brass = mix(vec3(0.83, 0.65, 0.28), vec3(0.45, 0.33, 0.14), smoothstep(-1.0, 7.0, d + p.y / r * 3.0));
	vec4 c = vec4(0.0, 0.0, 0.0, smoothstep(-r * 0.22, 0.0, d) * 0.35);
	c = mix(c, vec4(brass, 1.0), smoothstep(-0.8, 0.0, d));
	c = mix(c, vec4(0.08, 0.06, 0.04, 1.0), smoothstep(6.0, 7.0, d));
	c = mix(c, dark, smoothstep(8.0, 10.0, d));
	COLOR = vec4(c.rgb, c.a * min(1.0, strength * 2.0));
}
"""
	var strength := 0.0:
		set(v):
			if not is_equal_approx(v, strength):
				strength = v
				(material as ShaderMaterial).set_shader_parameter("strength", v)

	func _init() -> void:
		var sh := Shader.new()
		sh.code = SHADER
		var m := ShaderMaterial.new()
		m.shader = sh
		material = m
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		(material as ShaderMaterial).set_shader_parameter("size", get_viewport_rect().size)
