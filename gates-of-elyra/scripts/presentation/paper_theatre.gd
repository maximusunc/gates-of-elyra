class_name PaperTheatre
extends Node2D
## LANTERNFOLD as a paper theatre, lit by its one great lantern: hands every paper thing the light that falls on it (PaperGround's
## materials) and lays the shadows of whoever WALKS. Everything that stands still has its shadow in the light already
## (tools/paperart/cast.py). There is one light, so every shadow runs straight away from it, and yours swings round as you walk.
## Between the lantern and the cliff a shadow lies up to the cliff's foot and then stands up on it: that part is ShadowScreenView's,
## and the secret's, and isn't touched here. Presentation only.

const WingView := preload("res://scripts/presentation/wing_view.gd")
const FLAT := 0.80            # the ground is seen at a slant: what runs up and down it looks shorter
const AIR := 620.0

var _ground: PaperGround
var _kit: WorldKit
var _live: Dictionary = {}    # an actor's id -> its ShadowPuppet
var _look := 0.0
var _shade_mat: ShaderMaterial


func setup(kit: WorldKit, ground: PaperGround, foot_y: float) -> void:
	name = "PaperTheatre"
	_kit = kit
	_ground = ground
	_shade_mat = ground.lit("res://assets/paper_shadow.gdshader")
	_shade_mat.set_shader_parameter("stop_y", foot_y)
	for n in kit.scenery.get_children():
		if n is TreeView:
			_dress(n)
	var air := Polygon2D.new()
	air.name = "Air"
	air.polygon = PackedVector2Array([Vector2(-AIR, -AIR), Vector2(AIR, -AIR), Vector2(AIR, AIR), Vector2(-AIR, AIR)])
	air.position = ground.lantern + Vector2(0, -74)
	air.z_index = 5
	air.material = ground.lit("res://assets/paper_air.gdshader")
	add_child(air)


func _dress(t: TreeView) -> void:
	var tex := t.canopy_tex if t.canopy_tex != null else t.tex
	if tex == null or not tex.resource_path.contains("/paper/"):
		return
	var great := tex.resource_path.contains("great_lantern")
	var tree := t.canopy_tex != null
	var size := tex.get_size() * t.tex_scale
	var foot := t.foot if t.foot >= 0.0 else 8.0 if t.is_great else 6.0
	t.material = _ground.material_for("lamp") if great else _ground.material_at(t.position, Rect2(-size.x * 0.5, foot - size.y, size.x, size.y - foot), 1.0 if tree else 0.7,
			["cutout", "cart"].any(func(w: String) -> bool: return tex.resource_path.contains(w)))
	t.see_through = tree or great      # (it's thin paper: you show through it)
	t.queue_redraw()


## How a shadow runs from `p`: [the way it goes over the ground, how many px of it to a px of height].
func run_of(p: Vector2) -> Array:
	var v := (p - _ground.lantern) / Vector2(1.0, FLAT)
	var d := v.length()
	return [v / maxf(d, 1.0), clampf(0.75 + d / 560.0, 0.75, 3.2)]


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
		s.transform = Transform2D(side * 1.1 * Vector2(1.0, FLAT), -away * float(run[1]) * Vector2(1.0, FLAT), n.position)
		s.modulate.a = n.modulate.a
		s.queue_redraw()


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
		if n.material == null:
			n.material = _ground.material_for("walks")
		_live[id] = s
	for n in _kit.scenery.get_children():        # (the way home and what lies about to be picked up come later than we do)
		if n is PortalView and not n.has_lit_frame():
			n.light_frame(_ground.material_for("stands"))
		if (n is HarvestDirector.PickupView or n is WingView) and n.material == null:
			n.material = _ground.material_for("walks")
	for id in _live.keys():
		if not seen.has(id):
			(_live[id] as ShadowPuppet).queue_free()
			_live.erase(id)
