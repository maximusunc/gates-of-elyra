extends SceneTree
## Headless check of developer mode: the switch is saved in user://settings.json (so it survives world
## changes and restarts), and a local companion's bond grows at bond.time_scale normally and at
## bond.dev_time_scale in developer mode, switching live. Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_dev_mode.gd

var _frames := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:  # autoloads are in the tree from the first frame
		quit(_run())
	return false


func _run() -> int:
	var fails := 0
	var dev := root.get_node("/root/DevMode")
	var path: String = dev.SETTINGS_PATH
	var saved: Dictionary = root.get_node("/root/SaveStore").load_json(path)
	var was_on: bool = dev.on

	var bond_cfg: Dictionary = WorldData.load_json("res://data/companion.json")["bond"]
	var normal := float(bond_cfg["time_scale"])
	var fast := float(bond_cfg["dev_time_scale"])
	fails += _ok(is_equal_approx(normal, 1.0), "the real game grows the bond at time_scale 1")
	fails += _ok(fast > normal, "developer mode grows it faster")

	# Who may use it is the server's word (issue 205), and the switch alone does nothing.
	var net := root.get_node("/root/Net")
	net._dispatch("account", { "developer": false, "words_made_ms": null })
	dev.set_on(true)
	fails += _ok(not dev.on, "someone the server hasn't allowed can't switch it on")
	dev._wanted = true
	fails += _ok(not dev.on, "nor by a saved setting on their device")
	dev._wanted = false
	net._dispatch("account", { "developer": true, "words_made_ms": null })
	fails += _ok(dev.allowed and not dev.on, "allowed: it's theirs to switch, and still off")

	dev.set_on(false)
	var c := CompanionView.new()
	root.add_child(c)
	fails += _ok(is_equal_approx(float(c._cfg["bond"]["time_scale"]), normal), "dev mode off: the normal bond rate")
	dev.set_on(true)
	fails += _ok(is_equal_approx(float(c._cfg["bond"]["time_scale"]), fast), "dev mode on: the fast rate, at once")
	fails += _ok(bool(root.get_node("/root/SaveStore").load_json(path).get("dev_mode", false)), "the switch is saved")
	dev.remember_debug_readout(true)
	fails += _ok(bool(root.get_node("/root/SaveStore").load_json(path).get("dev_debug_readout", false)),
		"the debug readout is remembered while it's on")
	net._dispatch("account", { "developer": false, "words_made_ms": null })
	fails += _ok(is_equal_approx(float(c._cfg["bond"]["time_scale"]), normal), "taken away on the server: the normal rate, at once")
	net._dispatch("account", { "developer": true, "words_made_ms": null })
	fails += _ok(is_equal_approx(float(c._cfg["bond"]["time_scale"]), fast), "given back: as it was left")
	dev.set_on(false)
	fails += _ok(is_equal_approx(float(c._cfg["bond"]["time_scale"]), normal), "and back off")
	dev.remember_inside_view(true)
	fails += _ok(not bool(root.get_node("/root/SaveStore").load_json(path).get("dev_inside_view", false)),
		"nothing is remembered while it's off")
	c.free()

	# Leave this device's settings as they were.
	root.get_node("/root/SaveStore").save_json(path, saved)
	dev.on = was_on
	dev.allowed = false
	print("ALL DEV MODE CHECKS PASSED" if fails == 0 else "%d DEV MODE CHECK(S) FAILED" % fails)
	return fails


static func _ok(cond: bool, label: String) -> int:
	print("  PASS  " if cond else "  FAIL  ", label)
	return 0 if cond else 1
