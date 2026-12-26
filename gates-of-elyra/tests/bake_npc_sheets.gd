extends SceneTree
## Dev tool: BAKE the sheets of the people the game itself dresses (the Bazaar's walkers, stallholders,
## shoppers and pedlar; the carpenter at home; Lingerlong's bartenders) into PNGs, so the game loads them instead of drawing
## ~90 sheets the moment you walk into the Bazaar (PlayerSheets.acquire looks for a "people" sheet in PlayerSheets.BAKED_LIST
## first, which also says how tall each one is). Their looks come from the seeds (tools/rig_people.py through gen_bazaar.py
## and gen_home_house.py), always in the Soft style. Re-run whenever the model, the Soft style or those looks change. Stale
## PNGs are removed. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --script res://tests/bake_npc_sheets.gd
## then `godot --headless --path gates-of-elyra --import` to import them.

const SEEDS := ["res://../server/priv/world_seeds/bazaar.json", "res://../server/priv/home/home.json",
		"res://../server/priv/world_seeds/lingerlong.json"]
const HANDS_FROM := "res://../server/priv/home/home.json"      # only the carpenter carries anything

var _sheets: Array = []
var _carrying := []
var _settled := 0
var _frames := 0


func _initialize() -> void:
	PlayerSheets.use_baked = false
	var looks := {}
	for path in SEEDS:
		var abs_path := ProjectSettings.globalize_path(path)
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(abs_path))
		if data == null:
			push_error("can't read " + abs_path)
			quit(1)
			return
		var here := {}
		_collect(data, here)
		looks.merge(here)
		if path == HANDS_FROM:
			_carrying = here.keys()
	for key in looks:
		var s := PlayerSheets.acquire(looks[key], "soft", "people")
		s.set_meta("carries", key in _carrying)
		_sheets.append(s)
	print("baking %d sheets" % _sheets.size())


func _collect(v: Variant, out: Dictionary) -> void:
	if v is Dictionary:
		if v.get("kind", "") is String and PlayerLook.rules()["choices"]["kind"].has(v.get("kind", "")) \
				and v.has("skin"):
			out[JSON.stringify(PlayerLook.drawable(v), "", true)] = v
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
	if PlayerSheets.busy():
		return false
	_settled += 1
	if _settled < 3:
		return false      # the last of them is drawn at the end of the frame
	var dir := ProjectSettings.globalize_path(PlayerSheets.BAKED_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	var keep := {}
	for s: PlayerSheets.Sheet in _sheets:
		var img := s.texture.get_image()
		var file := PlayerSheets.baked_file(s.key)
		var anchors := {}
		for name in s.anchors:
			anchors[name] = snappedf(s.anchors[name], 0.1)
		var hands := []
		if s.get_meta("carries"):
			for h in s._hands:
				hands.append([snappedf(h.x, 0.1), snappedf(h.y, 0.1)])
		keep[file] = {"anchors": anchors, "hands": hands}
		img.save_png(dir + file)
	var list := FileAccess.open(ProjectSettings.globalize_path(PlayerSheets.BAKED_LIST), FileAccess.WRITE)
	var lines := []
	for file in keep:
		lines.append("  %s: %s" % [JSON.stringify(file), JSON.stringify(keep[file])])
	lines.sort()
	list.store_string("{\n%s\n}\n" % ",\n".join(lines))
	var removed := 0
	for f in DirAccess.get_files_at(dir):
		var base := f.trim_suffix(".import")
		if base.ends_with(".png") and not keep.has(base):
			DirAccess.remove_absolute(dir + f)
			removed += 1
	print("baked %d sheets into %s (%d stale files removed)" % [_sheets.size(), dir, removed])
	return true
