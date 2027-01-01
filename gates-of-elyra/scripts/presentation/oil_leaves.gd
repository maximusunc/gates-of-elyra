class_name OilLeaves
extends MultiMeshInstance2D
## The leaves of one tree in a world painted in oils (OilGround): single strokes over its picture, each trembling by itself. All the trees share one material; one
## that somebody is standing behind has its own for as long as its leaves are coming away.

var _ground: OilGround
var _own: ShaderMaterial = null


func setup(ground: OilGround, n: String) -> OilLeaves:
	_ground = ground
	multimesh = ground.leaves(n)
	material = ground.material_for("leaves")
	return self


## How many of them have come away, 0 none .. 1 all.
func thin_to(k: float) -> void:
	if k <= 0.0:
		material = _ground.material_for("leaves")
		return
	if _own == null:
		_own = _ground.material_for("leaves", true)
	material = _own
	_own.set_shader_parameter("thin", k)
