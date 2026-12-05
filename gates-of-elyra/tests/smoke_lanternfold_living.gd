extends SceneTree
## Headless smoke test for LANTERNFOLD's "living by the lantern" (docs/worlds/lanternfold.md). Loads the real World scene
## from the fixture and checks every piece is up, through the world's own director (mechanics/worlds/lanternfold.gd):
##   * the world's own things: its items in its own range, paper offcuts lying about the lanes;
##   * TONIGHT'S BILL: closed while the mural's bird is missing; once the flock is whole, today's play is on the notice,
##     its part is a pale gap on the cliff, the right animal is helped onto its spot, standing still there fills it, the
##     kit's daily find is asked for, and the server's word inks the figure in;
##   * KEPT SHADOWS: in the light Use says "Hold still", holding still asks the cliff to keep you (with your companion),
##     moving lets it go, and kept shadows (yours, a friend who's gone) are drawn in ink on the cliff;
##   * CUT-OUTS: three offcuts at the cart say "Cut", a cut-out by the lantern says "Hold up", and a slide sails across
##     the cliff and goes;
##   * SHADOWS THAT MEET: a meeting puts a paper heart between them.
## The secret's own test is smoke_lanternfold.gd (untouched).
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_lanternfold_living.gd

const LANTERNFOLD_ID := "eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee"
const FIXTURE := "res://tests/world_fixtures/lanternfold.json"

var _world: Node
var _net: Node
var _frames := 0
var _step := 0
var _fails := 0
var _spec: Dictionary
var _sent: Array = []
var _finds: Array = []


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json(FIXTURE)
		_net.prime_world_spec(LANTERNFOLD_ID, _spec)
		router.current_world = LANTERNFOLD_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", LANTERNFOLD_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	_step += 1
	match _step:
		1:
			if not _world._companion.is_met():
				_world._companion.mark_met(0.0)
			_net._my_id = "me"
			_kit_checks()
		2:
			_bill_checks()
		3:
			_keep_checks()
		4:
			_slide_checks()
		5:
			_meet_checks()
			return _finish()
	return false


func _lf():
	for d in _world._kit_dirs:
		if d.has_method("bill_info"):
			return d
	return null


func _kit_checks() -> void:
	var lf = _lf()
	_check(lf != null, "Lanternfold's own director is there")
	lf.send_world = func(e: String, p: Dictionary) -> void: _sent.append([e, p])
	lf.send_find = func(k: String, s: int) -> void: _finds.append([k, s])
	var ids_ok := true
	for i in _spec["items"]:
		ids_ok = ids_ok and int(i["id"]) >= 1180 and int(i["id"]) <= 1199
	_check(ids_ok and (_spec["items"] as Array).size() == 7, "seven things of its own, in its own item range")
	var picks: Array = _world._interactables.filter(func(x: Dictionary) -> bool: return x.has("pickup"))
	_check(picks.size() == (_spec["pickups"] as Array).size() and picks.size() >= 12, "paper offcuts lie about (%d)" % picks.size())
	_tick(lf, 0.3)
	_check(lf.screen_layer() != null, "its layer is on the cliff's screen")
	var info: Dictionary = lf.bill_info()
	_check(not bool(info["open"]) and int(info["play"]) == -1, "while the flock is missing its bird, the theatre is closed")
	var board := _entry("stage_board")
	_check(String(board.get("lore", "")).contains("When the flock is whole"), "the notice says so")


func _bill_checks() -> void:
	var lf = _lf()
	var sd = _world._secret_dir.get_node_or_null("ShadowDirector")
	sd.set_found()
	_tick(lf, 0.3)
	var info: Dictionary = lf.bill_info()
	var plays: Array = _spec["lanternfold"]["bill"]["plays"]
	var today := LfStage.play_of(DayClock.day_of(_net.server_unix_ms()), plays.size())
	_check(bool(info["open"]) and int(info["play"]) == today, "once the flock is whole, tonight's play is on (%d)" % today)
	var pl: Dictionary = plays[today]
	_check(String(_entry("stage_board").get("lore", "")).contains(String(pl["title"]).to_upper()), "the notice names it")
	_check(bool(info["ghost"]) and not bool(info["ink"]), "its part is a pale gap on the cliff")
	var spot: Vector2 = info["spot"]
	var p := ShadowCast.project(_spec["secret"]["reveal"]["face"], WorldData.to_vec2(_spec["secret"]["reveal"]["lantern"]), spot)
	_check(absf(float(p["x"]) - float(pl["x"])) < 0.5 and absf(float(p["s"]) - float(pl["s"])) < 0.01, "standing on its spot throws the part")
	var species := String(pl["species"])
	_check(sd.settle_hook.is_valid() and sd.settle_hook.call(species, spot + Vector2(12, 8), Vector2.ZERO) == spot,
		"the right animal told to stand near its part is helped onto it")
	_check(sd.settle_hook.call("bird" if species != "bird" else "fox", spot + Vector2(12, 8), Vector2(1, 2)) == Vector2(1, 2),
		"another animal is not")
	var c: CompanionView = _world._companion
	c._set_form(species, 0)
	_check(c.current_form_species() == species, "the companion wears tonight's animal (%s)" % species)
	_world._player.position = spot + Vector2(0, 60)
	# a wrong animal on the spot never fills it
	var other := "wolf" if species != "wolf" else "fox"
	c._set_form(other, 0)
	for _k in 60:
		c.position = spot
		c.velocity = Vector2.ZERO
		lf.update(0.05)
	_check(_finds.is_empty(), "a %s on the spot doesn't fill a %s's part" % [other, species])
	c._set_form(species, 0)
	for _k in 60:
		c.position = spot
		c.velocity = Vector2.ZERO
		lf.update(0.05)
	_check(_finds.size() == 1 and _finds[0][0] == "lf_bill" and int(_finds[0][1]) == today, "standing still on it plays the part, and the find is asked for")
	_net._dispatch("daily_find_ok", { "key": "lf_bill", "spot": today, "coins": 3, "item": "lf_playbill", "count": 1, "balance": 12 })
	info = lf.bill_info()
	_check(bool(info["filled"]) and bool(info["ink"]) and not bool(info["ghost"]), "the server's word inks the figure into tonight's play")
	_check(_world._hint.text.contains("playbill"), "and a playbill comes with it: %s" % _world._hint.text)


func _keep_checks() -> void:
	var lf = _lf()
	var pl: PlayerView = _world._player
	pl.position = Vector2(10, -880)
	pl.velocity = Vector2.ZERO
	_tick(lf, 0.3)
	_check(String(lf.place_action().get("verb", "")) == "Hold still", "in the lantern's light, Use says Hold still")
	lf.place_use()
	_check(lf.holding(), "you hold still")
	pl.velocity = Vector2(60, 0)
	lf.update(0.05)
	_check(not lf.holding() and _sent.is_empty(), "moving lets it go")
	pl.velocity = Vector2.ZERO
	lf.place_use()
	_world._companion.position = pl.position + Vector2(20, 6)
	_tick(lf, 3.0)
	_check(_sent.size() == 1 and _sent[0][0] == "keep", "held still, the cliff is asked to keep you")
	var pay: Dictionary = _sent[0][1] if _sent.size() == 1 else {}
	_check(pay.has("pf") and pay.has("sp") and pay.has("cx"), "with your companion beside you in the light: %s" % [pay])
	_net._dispatch("w:kept", { "id": "me:1", "by": "me", "x": 20.0, "s": 2.0, "f": 1, "sp": "fox", "cx": 60.0, "cs": 2.1, "cf": -1,
		"left_ms": 900000, "life_ms": 900000 })
	_check(lf.kept_count() == 1, "the cliff keeps it")
	_net._dispatch("w:stage", { "kept": [{ "id": "gone:3", "by": "gone", "x": -120.0, "s": 1.5, "f": -1, "sp": "", "cx": 0.0, "cs": 1.0,
		"cf": 1, "left_ms": 100000, "life_ms": 900000 }], "slide": null })
	_check(lf.kept_count() == 2, "and one kept by someone who has gone")
	var layer: Node2D = lf.screen_layer()
	var inked := 0
	for n in layer.get_children():
		if n is Node2D and (n as Node2D).material != null and (n as CanvasItem).modulate.a > 0.0 and n.visible:
			inked += 1
	_check(inked >= 4, "drawn as ink on the cliff (%d figures)" % inked)
	_sent.clear()


func _slide_checks() -> void:
	var lf = _lf()
	var cart := _entry("puppeteer_cart")
	_world._player.position = WorldData.to_vec2([cart["pos"].x, cart["pos"].y + 20])
	_net._dispatch("inventory", { "items": [{ "key": "lf_offcut", "quantity": 3, "item_def_id": 1180 }] })
	_tick(lf, 0.3)
	_check(lf.offcuts() == 3 and String(lf.place_action().get("verb", "")) == "Cut", "three offcuts by the cart: Use says Cut")
	lf.place_use()
	_check(_sent.size() == 1 and _sent[0][0] == "cut", "the cart is asked to cut")
	_net._dispatch("w:cut_ok", { "item": "lf_cut_whale" })
	_check(_world._hint.text.contains("paper whale"), "a paper whale: %s" % _world._hint.text)
	_net._dispatch("inventory", { "items": [{ "key": "lf_cut_whale", "quantity": 1, "item_def_id": 1183 }] })
	_world._player.position = Vector2(0, -790)
	_tick(lf, 0.3)
	_check(String(lf.place_action().get("verb", "")) == "Hold up", "by the great lantern with a cut-out: Use says Hold up")
	lf.place_use()
	_check(_sent.size() == 2 and _sent[1][0] == "hold_up" and _sent[1][1]["item"] == "lf_cut_whale", "it's held up")
	_net._dispatch("w:slide", { "item": "lf_cut_whale", "by": "me", "dir": 1, "left_ms": 45000, "life_ms": 45000 })
	_check(lf.slide_info().get("item", "") == "lf_cut_whale", "its giant shadow is on the cliff")
	_net._dispatch("w:slide", { "item": "lf_cut_whale", "by": "friend", "dir": -1, "left_ms": 300, "life_ms": 45000 })
	_check(int(lf.slide_info().get("dir", 0)) == -1, "a friend's slide, nearly across")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 450:
		OS.delay_msec(20)
	lf.update(0.05)
	_check(lf.slide_info().is_empty(), "and then it's gone")


func _meet_checks() -> void:
	var lf = _lf()
	var a := { "x": -20.0, "v": 0.0, "s": 1.1, "w": 6.0, "ground": Vector2(-18, -950), "node": _world._player, "mine": true }
	var b := { "x": 6.6, "v": 0.0, "s": 3.0, "w": 6.0, "ground": Vector2(5, -860), "node": _world._companion, "mine": true }
	_check(LfStage.meeting(a, b), "two shadows meeting by the light alone")
	lf.debug_meet(a, b)
	_check(lf.hearts() == 1, "a paper heart flutters up between them")
	_check(_world._hint.text.contains("meet"), "and the first time, a word: %s" % _world._hint.text)
	# what it costs a frame, on the stage with the bill open (desktop, headless; the web build is several times slower)
	_world._player.position = Vector2(10, -880)
	var t0 := Time.get_ticks_usec()
	for _k in 600:
		lf.update(0.016)
	var per := float(Time.get_ticks_usec() - t0) / 600.0
	print("  (the director costs %.1f us a frame on the stage)" % per)
	_check(per < 400.0, "cheap a frame (%.1f us)" % per)


func _entry(id: String) -> Dictionary:
	for e in _world._interactables:
		if String((e as Dictionary).get("id", "")) == id:
			return e
	return {}


func _tick(lf, secs: float) -> void:
	var n := int(ceil(secs / 0.05))
	for _k in n:
		lf.update(0.05)


func _finish() -> bool:
	if _fails == 0:
		print("ALL LANTERNFOLD LIVING SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("LANTERNFOLD LIVING SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
