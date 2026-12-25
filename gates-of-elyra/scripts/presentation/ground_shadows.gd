class_name GroundShadows
extends Node2D
## Shadows for the perspective view, drawn ON THE GROUND. Top-down, every tree and actor draws its own little
## oval shadow inside its sprite, squashed for a view from above. In perspective the ground is squashed far flatter
## than that (more so the farther away), so a sprite's own shadow comes out too tall and too low and the thing
## above it seems to hover. Instead, PerspectiveView puts two of these in the flat layer (the top-down world it
## renders into the ground textures), where a shadow is drawn as it lies on the ground: the perspective then
## foreshortens it exactly like the ground under it. TreeView skips its own shadow while a perspective view is up.
##
## Each is an afternoon shadow: a dark pool right at the foot (the contact), and a softer tongue cast away from the
## sun along the ground, longer for taller things. That shadow running off from the foot is what pins a thing to
## the ground.
##
## One holds the things that never move (trees, windmills, the keep, haystacks): ONE mesh, so one draw however many there are.
## The other holds the actors (you, your companion, friends, pals), redrawn every frame. Both are made of a picture of a disc and
## never of draw_circle: every circle is a draw call and a buffer of its own, and a garden of 1,600 plants took 23,000 a frame,
## which a phone's browser closed the page over.

const CONTACT_ALPHA := 0.42
const CAST_ALPHA := 0.2
const AWAY := Vector2(0.62, -0.78)  # the way shadows fall across the ground (the sun low in the south-west)
const CAST_STEPS := 5

var _shadow_color := Color(0.1, 0.12, 0.08)
var _spots: Array = []     # static: [pos, radius, cast length]
var _actors: Array = []    # live: [node, radius, cast length]
var _live := false
var _mesh: ArrayMesh = null
static var _disc_tex: ImageTexture = null


func setup_static(spots: Array, shadow: Color) -> void:
	if _mesh != null and spots == _spots and shadow == _shadow_color:      # (asked again whenever anyone comes or goes)
		return
	_spots = spots
	_shadow_color = shadow
	_live = false
	_mesh = _mesh_of(spots)
	queue_redraw()


func setup_actors(actors: Array, shadow: Color) -> void:
	_actors = actors
	_shadow_color = shadow
	_live = true


func _process(_delta: float) -> void:
	if _live:
		queue_redraw()


func _draw() -> void:
	if not _live:
		if _mesh != null:
			draw_mesh(_mesh, _disc())
		return
	for a in _actors:
		if not is_instance_valid(a[0]):      # (gone since the list was made: casting it would be an error)
			continue
		var n := a[0] as Node2D
		if n.visible:
			for d in _discs(n.global_position, float(a[1]), float(a[2])):
				draw_texture_rect(_disc(), Rect2(d[0] - Vector2.ONE * d[1], Vector2.ONE * d[1] * 2.0), false, d[2])


## One thing's shadow: [middle, radius, colour] for each disc of it, in the order they're laid.
func _discs(p: Vector2, r: float, cast: float) -> Array:
	var sc := _shadow_color
	var out := []
	# the cast: a run of overlapping discs off along the ground, thinning and fading
	for i in range(CAST_STEPS, 0, -1):
		var t := float(i) / CAST_STEPS
		out.append([p + AWAY * cast * t, r * (1.0 - 0.45 * t), Color(sc.r, sc.g, sc.b, CAST_ALPHA * (1.0 - 0.6 * t))])
	# the contact: darkest right under it
	out.append([p, r * 1.2, Color(sc.r, sc.g, sc.b, CONTACT_ALPHA * 0.5)])
	out.append([p, r * 0.8, Color(sc.r, sc.g, sc.b, CONTACT_ALPHA)])
	return out


func _mesh_of(spots: Array) -> ArrayMesh:
	if spots.is_empty():
		return null
	var at := PackedVector2Array()
	var uv := PackedVector2Array()
	var colours := PackedColorArray()
	var order := PackedInt32Array()
	for s in spots:
		for d in _discs(s[0], float(s[1]), float(s[2])):
			var n := at.size()
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				at.append(d[0] + (corner * 2.0 - Vector2.ONE) * d[1])
				uv.append(corner)
				colours.append(d[2])
			order.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A white disc that fills its square, made once.
static func _disc() -> ImageTexture:
	if _disc_tex == null:
		const SIDE := 64
		var img := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		for y in SIDE:
			for x in SIDE:
				var off := Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * SIDE * 0.5)
				img.set_pixel(x, y, Color(1, 1, 1, clampf(SIDE * 0.5 - off + 0.5, 0.0, 1.0)))
		_disc_tex = ImageTexture.create_from_image(img)
	return _disc_tex
