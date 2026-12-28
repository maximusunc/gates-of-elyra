class_name PaperTheatre
extends Node2D
## LANTERNFOLD as a paper theatre, lit by its one great lantern: hands every paper thing the light it stands in (PaperGround's materials)
## and lays the SHADOWS. There is one light, so every shadow on the ground runs straight away from it, longer the further off a thing
## stands, and nobody's falls the same way twice as they walk round it. Between the lantern and the cliff a shadow lies up to the
## cliff's foot and then stands up on it: that part is ShadowScreenView's, and the secret's, and isn't touched here.
##
## The shadows of what never moves are meshes, a block of ground each, laid once. Somebody who walks has a ShadowPuppet of
## their own, the same cut-out profile the cliff shows. Presentation only.

const BLOCK := 480.0
const STRIPS := 4
const FLAT := 0.80            # the ground is seen from above and a little in front: what runs up and down it looks shorter
const PIN := Color(1.0, 0.86, 0.50)

var _ground: PaperGround
var _kit: WorldKit
var _live: Dictionary = {}    # an actor's id -> its ShadowPuppet
var _look := 0.0
var _foot_y := -INF           # the cliff's foot
var _shade_mat: ShaderMaterial


func setup(kit: WorldKit, ground: PaperGround, foot_y: float) -> void:
	name = "PaperTheatre"
	_kit = kit
	_ground = ground
	_foot_y = foot_y
	_shade_mat = _shade(22.0)
	var casts: Array = []
	for n in kit.scenery.get_children():
		if n is TreeView:
			_dress(n, casts)
	for b in ground.bits:
		if not String(b[1]).begins_with("scrap"):
			casts.append([b[0], b[1]])
	_lay(casts)


func _shade(reach: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/paper_shadow.gdshader")
	m.set_shader_parameter("reach", reach)
	m.set_shader_parameter("stop_y", _foot_y)
	return m


func _dress(t: TreeView, casts: Array) -> void:
	var tex := t.canopy_tex if t.canopy_tex != null else t.tex
	if tex == null or not tex.resource_path.contains("/paper/"):
		return
	var n := tex.resource_path.get_file().replace("_canopy", "").replace("@3x.png", "").trim_prefix("prop_")
	t.material = _ground.material_for("lamp" if n.contains("lantern") or n.contains("house") or n.contains("tower") else "stands")
	t.queue_redraw()
	t.see_through = t.canopy_tex != null or n == "lf_great_lantern"      # (it's thin paper: you show through it)
	if n != "lf_great_lantern":
		casts.append([t.position, n])


## How a shadow runs from `p`: [the way it goes, how much of a thing's height it's drawn out to].
func run_of(p: Vector2) -> Array:
	var v := p - _ground.lantern
	var d := v.length()
	return [v / maxf(d, 1.0), clampf(0.70 + d / 700.0, 0.70, 2.1)]


func _lay(casts: Array) -> void:
	var tex: Texture2D = load("res://assets/sprites/paper/shadows.png")
	var where: Dictionary = _ground.index["shadows"]
	var feet: Dictionary = _ground.index["foot"]
	var size := tex.get_size()
	var still := _shade(0.0)
	var blocks := {}
	for c: Array in casts:
		if not where.has(c[1]):
			continue
		var p: Vector2 = c[0]
		var r: Array = where[c[1]]
		var run := run_of(p)
		var away: Vector2 = run[0]
		var side := Vector2(-away.y, away.x)
		if side.x < 0.0:
			side = -side
		var foot := float(feet[c[1]]) + 1.0              # px of the picture under the ground line
		var h := float(r[3]) - foot
		var long := h * float(run[1])
		if p.y > _foot_y and away.y < 0.0:                # toward the cliff: it stops at the cliff's foot
			long = minf(long, (p.y - _foot_y) / maxf(-away.y * FLAT, 0.05))
		var key := Vector2i((p / BLOCK).floor())
		if not blocks.has(key):
			blocks[key] = [PackedVector2Array(), PackedVector2Array(), PackedColorArray()]
		var b: Array = blocks[key]
		for i in STRIPS:
			var t0 := float(i) / STRIPS
			var t1 := float(i + 1) / STRIPS
			var row: Array = []
			for t: float in [t1, t0]:
				var mid := p + away * long * t * Vector2(1.0, FLAT)
				var half := side * float(r[2]) * 0.5 * (0.92 + 0.42 * t) * Vector2(1.0, FLAT)
				row.append_array([mid - half, mid + half])
			b[0].append_array([row[0], row[1], row[3], row[2]])
			var v1 := (float(r[1]) + h * (1.0 - t1)) / size.y
			var v0 := (float(r[1]) + h * (1.0 - t0)) / size.y
			var u0 := float(r[0]) / size.x
			var u1 := float(r[0] + r[2]) / size.x
			b[1].append_array([Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0)])
			var c1 := Color(1, 1, 1, 0.86 * (1.0 - 0.72 * t1))
			var c0 := Color(1, 1, 1, 0.86 * (1.0 - 0.72 * t0))
			b[2].append_array([c1, c1, c0, c0])
	for key in blocks:
		var b: Array = blocks[key]
		add_child(PaperGround.mesh_of(b[0], b[1], b[2], tex, still, "Shadows_%d_%d" % [key.x, key.y]))


func update(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_look_who()
	for id in _live:
		var s: ShadowPuppet = _live[id]
		var n := s.caster
		if not is_instance_valid(n) or not n.visible:
			s.visible = false
			continue
		s.visible = true
		s.observe(delta)
		var run := run_of(n.position)
		var away: Vector2 = run[0]
		var side := Vector2(-away.y, away.x)
		if side.x < 0.0:
			side = -side
		s.transform = Transform2D(side * Vector2(1.0, FLAT), -away * float(run[1]) * Vector2(1.0, FLAT), n.position)
		s.queue_redraw()
		var c := _ground.light_at(n.position)
		c = c.lerp(Color(0.95, 0.86, 0.84), 0.38)          # (nobody is ever lost in the dark)
		c.a = n.modulate.a
		n.modulate = n.modulate.lerp(c, clampf(delta * 7.0, 0.0, 1.0))


## Everyone about who should have a shadow. Asked now and then.
func _look_who() -> void:
	var seen := {}
	for n: Node2D in [_kit.player, _kit.companion] + _kit.presence.drawn_nodes():
		if n == null or not (n.has_method("avatar_layers") or n.has_method("form_sheet_info")):
			continue
		var id := n.get_instance_id()
		seen[id] = true
		if _live.has(id):
			continue
		var s := ShadowPuppet.new()
		s.caster = n
		s.kind = "companion" if n.has_method("form_sheet_info") else "player"
		s.material = _shade_mat
		add_child(s)
		_live[id] = s
	for id in _live.keys():
		if not seen.has(id):
			(_live[id] as ShadowPuppet).queue_free()
			_live.erase(id)
