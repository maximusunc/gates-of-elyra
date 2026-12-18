class_name RuinLipView
extends BuildingView
## The part of a Ruin wall's top that hangs over the floor just north of the wall (StoneGround draws the rest of the
## wall). It stands in the depth-sorted scenery like a building, sorted at the wall's edge, so anyone standing there
## is behind the wall, and it fades while they do. Drawn with StoneGround's own shader (mode 1), so it joins the rest
## of the wall's top with no seam. A spec's `buildings` entry: { rect [x, y, w, d], view "ruin_lip", solid_rects [] }
## (no collision: the wall's edge is the world's `fences`).

const FADED := 0.34


func setup(s: Dictionary, _style: ArtStyle) -> void:
	spec = s
	var r: Array = s["rect"]
	hw = float(r[2]) * 0.5
	depth = float(r[3])
	wall_h = 0.0
	total_h = 0.0
	position = Vector2(float(r[0]) + hw, float(r[1]) + depth)
	material = StoneGround.lip_material
	name = "Lip_%d_%d" % [int(r[0]), int(r[1])]


func cull_rect() -> Rect2:
	return Rect2(position.x - hw, position.y - depth, hw * 2.0, depth)


## Someone whose feet are in the strip (or a little into the wall, the head of someone just north of it).
func occludes(p: Vector2) -> bool:
	var lp := p - position
	return absf(lp.x) <= hw + 4.0 and lp.y < 2.0 and lp.y > -depth - 6.0


func tick(delta: float, _t: float, want_fade: bool) -> void:
	if material == null and StoneGround.lip_material != null:
		material = StoneGround.lip_material
		queue_redraw()
	var target := FADED if want_fade else 1.0
	if not is_equal_approx(_fade, target):
		_fade = move_toward(_fade, target, delta * 3.0)
		modulate.a = _fade


func _draw() -> void:
	if material != null:
		draw_rect(Rect2(-hw, -depth, hw * 2.0, depth), Color.WHITE)
