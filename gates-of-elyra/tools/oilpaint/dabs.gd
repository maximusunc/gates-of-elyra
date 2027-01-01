extends SceneTree
## Writes assets/sprites/oil/dabs.scn: every stroke of Loftreach's that belongs to a place, as drawings ready to be drawn (OilGround), so the game deals none of
## them out while you wait. install.py runs it:  godot --headless --script res://tools/oilpaint/dabs.gd -- <dabs.json>
## Grass and flowers are cut into the stretches of land they're on, so only what's in view is drawn.

const STRETCH := 640.0


func _initialize() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var all := Node2D.new()
	all.name = "Dabs"
	var held := OilGround.strip(2)
	for g: Array in _stretches(d["fringe"]).values():
		# each: where it starts, how it hangs, half as wide as, colour
		_add(all, "fringe_%d" % all.get_child_count(), _dabs(g.map(func(f: Array) -> Array: return [f[0] + f[2] * 0.5, f[1] + f[3] * 0.5] + f.slice(2)), held))
	var q := QuadMesh.new()
	q.size = Vector2(1, -1)            # (the right way up in 2D)
	for g: Array in _stretches(d["flowers"]).values():
		var mm := _many(q, g.size())
		for i in g.size():
			var f: Array = g[i]
			var k := 10.0 * float(f[3])
			mm.set_instance_transform_2d(i, Transform2D(Vector2(k, 0), Vector2(0, k), Vector2(f[0], f[1])))
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(i % 8, float(f[2]), 0, 0))
		_add(all, "flowers_%d" % all.get_child_count(), mm)
	for n: String in d["leaves"]:
		_add(all, "leaves_" + n, _dabs(d["leaves"][n], held))
	var s := PackedScene.new()
	s.pack(all)
	var err := ResourceSaver.save(s, "res://assets/sprites/oil/dabs.scn", ResourceSaver.FLAG_COMPRESS)
	print("dabs.scn: %d drawings, %s" % [all.get_child_count(), error_string(err)])
	all.free()
	quit(0 if err == OK else 1)


func _add(all: Node, n: String, mm: MultiMesh) -> void:
	var m := MultiMeshInstance2D.new()
	m.name = n
	m.multimesh = mm
	all.add_child(m)
	m.owner = all


func _stretches(list: Array) -> Dictionary:
	var out := {}
	for f: Array in list:
		var k := Vector2i(floori(f[0] / STRETCH), floori(f[1] / STRETCH))
		if not out.has(k):
			out[k] = []
		out[k].append(f)
	return out


func _many(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	return mm


## Each: x, y of its middle, x, y along it, half as wide as, r, g, b.
func _dabs(list: Array, mesh: Mesh) -> MultiMesh:
	var mm := _many(mesh, list.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = list.size()
	for i in list.size():
		var s: Array = list[i]
		var along := Vector2(s[2], s[3]) * 1.12
		mm.set_instance_transform_2d(i, Transform2D(along, along.orthogonal().normalized() * float(s[4]) * -2.3, Vector2(s[0], s[1])))
		mm.set_instance_color(i, Color(s[5], s[6], s[7]))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	return mm
