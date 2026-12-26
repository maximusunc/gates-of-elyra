extends SceneTree
## Headless smoke test for the USE BUTTON letting go of a place: in Dozewood, with something in hand, walk up to a lamp, a free
## garden spot and a seat, then away. The button takes the place's words and picture beside it, and gives BOTH back to what's
## in hand within a frame or two of leaving, though those directors only look round every quarter second to a second.
## Run on its own:
##   godot --headless --path gates-of-elyra --fixed-fps 60 --script res://tests/smoke_use_button.gd

const DOZEWOOD_ID := "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
# (the last is something this build has never heard of, as when a newer one gave it to you)
const HELD := [["lantern", ""], ["rod", "Find water"], ["axe", "Find a tree"], ["thing_from_a_newer_build", "Use"]]
const SETTLE := 70       # frames beside a thing (the garden looks round once a second)
const LET_GO := 2        # frames it may take to let go

var _world: Node
var _frames := 0
var _fails := 0
var _runs: Array = []    # [ what, where, verb, held key, held words ]
var _away := Vector2.INF
var _i := 0
var _at := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(DOZEWOOD_ID, WorldData.load_json("res://tests/world_fixtures/dozewood.json"))
		router.current_world = DOZEWOOD_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", DOZEWOOD_ID)
		paused = false
		return false
	paused = false
	if _frames < 30:
		return false
	var fd = _world._fishing_dir
	var ub: UseButton = _world._use_button
	if _runs.is_empty():
		_plan(fd)
		_begin()
		return false
	var r: Array = _runs[_i]
	_at += 1
	if _at == SETTLE:
		_check(ub._verb == r[2] and ub._kind == "place", "%s in hand, by %s: \"%s\"" % [r[3], r[0], ub._verb])
		_world._player.position = _away
	elif _at == SETTLE + LET_GO:
		_check(ub._verb == r[4], "...and %d frames after leaving it says \"%s\" (\"%s\")" % [LET_GO, r[4], ub._verb])
		_check(ub._key == r[3], "...with the %s's picture again (%s)" % [r[3], ub._key])
		_i += 1
		if _i >= _runs.size():
			print("USE BUTTON: ", "ALL PASSED" if _fails == 0 else "%d FAILED" % _fails)
			quit(1 if _fails > 0 else 0)
			return true
		_begin()
	return false


func _plan(fd) -> void:
	var items: Array = []
	for h in HELD:
		items.append({ "item_def_id": 900 + items.size(), "key": h[0], "name": h[0], "category": "tool", "quantity": 1 })
	fd._on_inventory(items)
	fd._on_hotbar([900, 901, 902, 903])
	_world._garden_dir._herbs = 9
	var garden: NightGarden = _world._garden_dir._garden
	var lamp_dir = _world._lamp_dir
	var lamp: String = lamp_dir._round.nearest_dim(_world._player.position, 100000.0, lamp_dir._now())
	_away = _nowhere(fd)
	for h in HELD:
		_runs.append(["a lamp", lamp_dir._round.position_of(lamp), "Light", h[0], h[1]])
		_runs.append(["a garden spot", garden.position_of(0), "Plant", h[0], h[1]])
	_check(_away != Vector2.INF, "there's a spot with nothing to do in the wood")


## Open moss with nothing to use, no water to cast into and no tree to chop.
func _nowhere(fd) -> Vector2:
	for y in range(-900, 900, 90):
		for x in range(-1300, 1300, 90):
			var p := Vector2(x, y)
			var free := true
			for e in _world._interactables:
				free = free and p.distance_to(e["pos"]) > 110.0
			if not free:
				continue
			_world._player.position = p
			if _world._harvest_dir.can_chop() or fd._water.cast_point(p, _world._player.facing()) != null:
				continue
			if _world._seat_dir._seats.nearest_free(p, 110.0) < 0:
				return p
	return Vector2.INF


func _begin() -> void:
	_at = 0
	_world._player.position = (_runs[_i][1] as Vector2) + Vector2(0, 14)
	for k in HELD.size():
		if HELD[k][0] == _runs[_i][3]:
			_world._fishing_dir.select_slot(k)


func _check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		_fails += 1
