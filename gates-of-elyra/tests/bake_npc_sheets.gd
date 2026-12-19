extends SceneTree
## Dev tool: BAKE the sheets of the people the game itself dresses (the Bazaar's walkers, stallholders,
## shoppers and pedlar; the carpenter at home; Lingerlong's bartender) into PNGs, so the game loads them instead of building ~90
## sheets the moment you walk into the Bazaar (RigSheets.acquire looks in RigSheets.BAKED_DIR first).
## Their looks come from the seeds (tools/rig_people.py through gen_bazaar.py and gen_home_house.py), always
## in the Soft style. Re-run whenever the rig, the Soft style or those looks change. Stale PNGs are removed.
## Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --script res://tests/bake_npc_sheets.gd
## then `godot --headless --path gates-of-elyra --import` to import them.

const SEEDS := ["res://../server/priv/world_seeds/bazaar.json", "res://../server/priv/home/home.json",
		"res://../server/priv/world_seeds/lingerlong.json"]

var _sheets: Array = []
var _frames := 0


func _initialize() -> void:
	RigSheets.use_baked = false
	var looks := {}
	for path in SEEDS:
		var abs_path := ProjectSettings.globalize_path(path)
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(abs_path))
		if data == null:
			push_error("can't read " + abs_path)
			quit(1)
			return
		_collect(data, looks)
	for look in looks.values():
		_sheets.append(RigSheets.acquire(look, "soft"))
	print("baking %d sheets" % _sheets.size())


func _collect(v: Variant, out: Dictionary) -> void:
	if v is Dictionary:
		if v.get("kind", "") is String and PlayerLook.rules()["choices"]["kind"].has(v.get("kind", "")) \
				and v.has("skin"):
			out[JSON.stringify(PlayerLook.clean(v), "", true)] = v
			return
		for k in v:
			_collect(v[k], out)
	elif v is Array:
		for x in v:
			_collect(x, out)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	for s in _sheets:
		if not s.complete or s._vp != null:
			return false   # still building, or its finished copy not drawn yet
	var dir := ProjectSettings.globalize_path(RigSheets.BAKED_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	var keep := {}
	for s in _sheets:
		var img: Image = s._out_vp.get_texture().get_image()
		var file := RigSheets.baked_path(s.key).get_file()
		keep[file] = true
		img.save_png(dir + file)
	var removed := 0
	for f in DirAccess.get_files_at(dir):
		var base := f.trim_suffix(".import")
		if base.ends_with(".png") and not keep.has(base):
			DirAccess.remove_absolute(dir + f)
			removed += 1
	print("baked %d sheets into %s (%d stale files removed)" % [_sheets.size(), dir, removed])
	return true
