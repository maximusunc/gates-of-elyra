extends SceneTree
## Headless smoke test for the CREATOR SCREEN (player revamp step 5), with no server: loads the real World scene
## (the Vale) and walks a newcomer's path. Checks:
##   * New Companion's path: the welcome card, then the creator screen (the search for the companion held
##     meanwhile); every tab builds, a tile for every choice; choosing changes the working look and the preview;
##   * stills nobody wants any more are dropped before they're built (a slider dragged through many values), and
##     the spares kept stay under their memory cap;
##   * Done: you're drawn with the new look at once, the screen goes, the search is let go;
##   * the menu's Look: opening it starts from your look, and Done with no change keeps it.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_creator.gd

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _wait := 0
var _fails := 0
var _screen: CreatorScreen


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(router.VALE_ID, WorldData.load_json("res://tests/world_fixtures/vale.json"))
		router.current_world = router.VALE_ID
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", router.VALE_ID)
		return false
	if _frames == 3:
		_net.leave()
	if _frames < 10:
		return false
	paused = false
	if _wait > 0:
		_wait -= 1
		return false
	_step += 1
	match _step:
		1:
			_world._open_creation()
			_wait = 30
		2:
			var welcome := _find(WelcomePanel)
			_check(welcome != null, "the welcome card comes first")
			_check(_world._encounter_dir.held, "the search is held meanwhile")
			_check(_find(CreatorScreen) == null, "and the creator isn't up yet")
			if welcome != null:
				welcome._go_next()
			_wait = 30
		3:
			_screen = _find(CreatorScreen)
			_check(_screen != null, "Make yourself opens the creator screen")
			if _screen == null:
				return _finish()
			_check(_world._encounter_dir.held, "the search is still held")
			_check(_screen.editor.look == _world._player.look(), "it starts from your look")
			_tabs()
			_wait = 5
		4:
			_screen._show_tab(3)   # hair
			_screen._choose("hair", "bun")
			_screen._choose("hair_color", "#e3be6e")
			_check(_screen.editor.look.hair == "bun" and _screen.editor.look.hair_color == "#e3be6e", "choosing changes the working look")
			_check(_world._player.look().get("hair") != "bun", "but not you, until Done")
			var chosen := _screen._tiles.filter(func(t: Dictionary) -> bool: return t.value == "bun")
			_check(chosen.size() == 1, "the bun tile is there")
			_drag()
			_wait = 120
		5:
			_check(not PlayerSheets.busy(), "every picture is built in a couple of seconds' worth of frames")
			_check(_screen._preview.ready_to_show(), "the preview shows the newest look")
			_check(_screen._tiles.all(func(t: Dictionary) -> bool: return (t.thumb as RigThumb).ready_to_show()), "and every tile its picture")
			_screen._on_done()
			_wait = 30
		6:
			var look: Dictionary = _world._player.look()
			_check(look.hair == "bun" and look.hair_color == "#e3be6e", "Done: you're drawn with the new look")
			_check(_find(CreatorScreen) == null, "the screen goes")
			_check(not _world._encounter_dir.held, "and the search is let go")
			_check(_world._player.input_enabled, "you can walk again")
			# (the menu lists Look only with a server, like Bag and Journal; here its item is pressed directly)
			_world._on_gear_item("wardrobe")
			_wait = 20
		7:
			_screen = _find(CreatorScreen)
			_check(_screen != null and _screen.editor.look == _world._player.look(), "Look opens the creator on your look")
			_check(not _world._player.input_enabled, "and you stand still while it's up")
			if _screen != null:
				_screen._on_done()
			_wait = 30
		8:
			_check(_find(CreatorScreen) == null and _world._player.look().hair == "bun", "Done with no change keeps your look")
			return _finish()
	return false


## Every tab builds, with a tile for every choice of its tile rows that this newcomer may make (what the Bazaar sells waits).
func _tabs() -> void:
	for i in LookEditor.tabs().size():
		_screen._show_tab(i)
		var want := 0
		for sec in LookEditor.tabs()[i].sections:
			if sec.type == "tiles" and not (sec.has("owned") and _screen.editor.offered(String(sec.owned)).size() < 2):
				want += _screen.editor.offered(String(sec.field)).size()
		_check(_screen._tiles.size() == want, "tab %s: a tile for every choice (%d)" % [LookEditor.tabs()[i].id, want])


## A slider dragged through many values asks for a still each time; the ones passed over are dropped unbuilt.
func _drag() -> void:
	var before := PlayerSheets.count()
	for k in 30:
		_screen._choose("height", 0.8 + k * 0.015)
	while PlayerSheets.busy():
		PlayerSheets._node.next()
	var stills := 0
	for key in PlayerSheets._sheets:
		if (PlayerSheets._sheets[key] as PlayerSheets.Sheet).still and (PlayerSheets._sheets[key] as PlayerSheets.Sheet).done == 0:
			stills += 1
	_check(stills == 0, "no half-wanted stills are left waiting (%d)" % stills)
	_check(PlayerSheets.count() - before < 30, "the dragged-over stills were dropped (%d new)" % (PlayerSheets.count() - before))
	_screen._choose("height", 1.0)
	var spare := 0
	for key in PlayerSheets._spare_stills:
		spare += (PlayerSheets._sheets[key] as PlayerSheets.Sheet).plan.bytes()
	_check(spare <= PlayerSheets.SPARE_STILL_BYTES, "spare pictures stay under their memory cap (%d KB)" % (spare / 1024))


func _find(type: Variant) -> Node:
	for c in _world.get_node("UI").get_children():
		if is_instance_of(c, type) and not c.is_queued_for_deletion():
			return c
	return null


func _check(cond: bool, what: String) -> void:
	print(("  PASS  " if cond else "  FAIL  ") + what)
	if not cond:
		_fails += 1


func _finish() -> bool:
	print("ALL CREATOR SMOKE CHECKS PASSED" if _fails == 0 else "CREATOR SMOKE FAILED: %d" % _fails)
	quit(_fails)
	return true
