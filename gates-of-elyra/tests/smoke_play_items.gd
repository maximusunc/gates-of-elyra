extends SceneTree
## Headless smoke test for THE THINGS TO PLAY WITH (mechanics/items/{play,ball,sparkler,bubbles,blanket,sky_lantern,spyglass,
## friend_compass}.gd), in the kit's throwaway world with a friend in it: the instruments' row and notes (yours and theirs),
## the ball thrown, fetched by your companion and brought back, never over an order, sparklers, bubbles, the blanket and its
## four seats, the sky lantern, the spyglass sliding and coming home, the compass finding the friend. The server's part is
## played by emitting Net's signals.
##   godot --headless --fixed-fps 30 --path gates-of-elyra --script res://tests/smoke_play_items.gd

const KIT_ID := "9e9e9e9e-0000-4000-8000-00000000c1d7"

var _world: Node
var _net: Node
var _items
var _defs: Array = []
var _frames := 0
var _step := 0
var _wait := 0
var _tries := 0
var _fails := 0
var _peer: Node2D
var _start := Vector2.ZERO
var _ball_to := Vector2.ZERO


func _ok(cond: bool, label: String) -> void:
	print("  PASS  " if cond else "  FAIL  ", label)
	if not cond:
		_fails += 1


func _dir(use_name: String):
	return _items.of(use_name)


func _hold(key: String) -> void:
	for i in _defs.size():
		if _defs[i]["key"] == key:
			_net.hotbar_received.emit([_defs[i]["id"], null, null, null, null])
			_world._fishing_dir.select_slot(1)
			_world._fishing_dir.select_slot(0)
			_world._fishing_dir.update(0.3)


func _verb() -> String:
	_items.set("_ready_age", 100.0)
	_world._fishing_dir.update(0.3)
	return _world._use_button._verb


func _event(use_name: String, event: String, payload := {}) -> void:
	_net.item_event.emit(use_name, event, payload)


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		var spec: Dictionary = WorldData.load_json("res://tests/world_fixtures/kit_test.json")
		_net.prime_world_spec(KIT_ID, spec)
		router.current_world = KIT_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", KIT_ID)
		paused = false
		return false
	paused = false
	if _frames < 10 or _frames < _wait:
		return false
	_step += 1
	var p = _world._player
	var c = _world._companion
	match _step:
		1:
			if not c.is_met():
				c.mark_met(0.0)
			c._brain.get_self().bond = 1.0   # a bonded companion keeps close, so the runs are alike
			_items = _world._fishing_dir.items
			var file := ProjectSettings.globalize_path("res://") + "../server/priv/items/play.json"
			_defs = JSON.parse_string(FileAccess.get_file_as_string(file))["items"]
			var bag: Array = []
			for d in _defs:
				bag.append({ "item_def_id": int(d["id"]), "key": d["key"], "name": d["name"], "category": d["category"], "quantity": 3,
					"use": d["use"], "attrs": d.get("attrs", {}), "color": d["color"] })
			_net._inventory = bag
			_net._has_inventory = true
			_net.inventory_received.emit(bag)
			for u in ["play", "ball", "sparkler", "bubbles", "blanket", "sky_lantern", "spyglass", "friend_compass"]:
				_ok(_items.of(u) != null, "%s has its director" % u)
			p.position = Vector2(0, 40)
			c.position = Vector2(20, 60)
			# a friend, stood a little way off
			var pd = _world._presence_dir
			pd._on_peer_joined("pal")
			_net.state_received.emit("pal", { "p": Vector2(90, 40), "pf": Vector2.DOWN, "c": Vector2(110, 60), "cl": Vector2.DOWN })
			pd.flush_puppets()
			_peer = pd.peer_avatar("pal")
			_net._friends = { "friends": [{ "id": "pal", "name": "Fern Reed", "online": true, "home_now": false }] }
			_wait = _frames + 5
		2:
			_ok(_peer != null, "a friend is here")
			_hold("small_harp")
			_ok(_verb() == "Play", "with a harp Use says Play")
			_world._fishing_dir.use_item()
			var row = _world.get_node("UI").get_node_or_null("NoteRow")
			_ok(row != null and row.notes.size() == 8, "which opens a row of eight notes")
			_dir("play").play_note(2)
			_ok(p.get_node_or_null("Notes") != null, "a note drifts up")
			_ok(_items.held_view() != null, "and the harp is in your hand")
			_event("play", "note", { "by": "pal", "key": "whistle", "n": 3, "voice": "whistle", "midi": 80, "t": _net.server_unix_ms() })
			_wait = _frames + 20
		3:
			_ok(_peer.get_node_or_null("Notes") != null, "a friend's note sounds on them")
			p.position += Vector2(20, 0)
			_wait = _frames + 3
		4:
			_ok(_world.get_node("UI").get_node_or_null("NoteRow") == null, "walking puts the row away")
			# three more notes and your companion comes to listen
			p.position = Vector2(0, 40)
			c.position = Vector2(70, 80)
			_world._fishing_dir.use_item()
			for k in 4:
				_dir("play").play_note(k)
			_wait = _frames + 90
		5:
			_ok(c.is_resting(), "your companion lies down to listen")
			c.issue_command("come")
			_wait = _frames + 8
		6:
			_ok(not c.is_resting(), "and gets up when you call")
			c.rotation = 0.0
			_wait = _frames + 150
		7:
			_hold("ball")
			p.position = Vector2(-80, 40)
			c.position = Vector2(-60, 50)
			p.look_toward(Vector2(1, 0))
			_ok(_verb() == "Throw", "with a ball Use says Throw")
			_start = p.position
			_world._fishing_dir.use_item()
			var b = _dir("ball")._balls.values()[0] if not _dir("ball")._balls.is_empty() else null
			_ok(b != null and b.to.x > p.position.x + 100.0, "it flies the way you face")
			_ball_to = b.to if b != null else Vector2.ZERO
			_ok(_verb() == "It's out", "and can't be thrown twice (%s)" % _verb())
			_wait = _frames + 60
		8:
			var keys: Array = _dir("ball")._balls.keys()
			_ok(keys.size() == 1 and _dir("ball")._balls[keys[0]].phase == "carried", "your companion picks it up (%s)" % [keys])
			_wait = _frames + 120
		9:
			if not _dir("ball")._balls.is_empty() and _tries < 60:      # (it takes its own time about it)
				_tries += 1
				_step -= 1
				_wait = _frames + 5
				return false
			_ok(_dir("ball")._balls.is_empty(), "and brings it back to your feet")
			# thrown at a tap
			_dir("ball").on_tap(p.position + Vector2(0, 90))
			var b = _dir("ball")._balls.values()[0]
			_ok(b.to.distance_to(p.position + Vector2(0, 90)) < 40.0, "a tap throws it there")
			c.issue_command("come")
			_wait = _frames + 75
		10:
			_ok(c.position.distance_to(p.position) < 70.0, "an order is left alone: it stays with you (%s)" % c.position.distance_to(p.position))
			_wait = _frames + 170
		11:
			_ok(_dir("ball")._balls.is_empty(), "and an unfetched ball hops home by itself")
			# a friend's ball near you: their companion (or yours) may get there first
			_event("ball", "throw", { "by": "pal", "n": 1, "from": [90, 40], "to": [-30, 80] })
			_wait = _frames + 100
		12:
			_event("ball", "grab", { "by": "pal", "n": 1, "who": "somebody" })
			_event("ball", "dropped", { "by": "pal", "n": 1, "who": "somebody" })
			_wait = _frames + 60
		13:
			_ok(_dir("ball")._balls.is_empty(), "a friend's ball ends at their feet")
			_hold("sparkler")
			_ok(_verb() == "Light", "with sparklers Use says Light")
			_event("sparkler", "lit", { "seconds": 3 })
			_dir("sparkler").flourish()
			_wait = _frames + 30
		14:
			var t = _dir("sparkler")._trails.get("")
			_ok(t != null and t._pts.size() > 5, "it leaves a trail of light")
			_dir("sparkler").on_peer("pal", _peer, { "k": "sparkler", "ph": "burn", "n": 1 })
			_wait = _frames + 170
		15:
			_ok(not _dir("sparkler")._trails.has(""), "which burns out and fades")
			_dir("sparkler").on_peer("pal", _peer, {})
			_hold("bubble_pipe")
			_ok(_verb() == "Blow", "with a pipe Use says Blow")
			c.position = p.position + Vector2(30, 0)
			_world._fishing_dir.use_item()
			_dir("bubbles").on_peer("pal", _peer, { "k": "bubble_pipe", "ph": "blow", "n": 2, "at": [120, 40] })
			_ok(_dir("bubbles")._puffs.size() == 2, "you see your bubbles and a friend's")
			_wait = _frames + 250
		16:
			_ok(_dir("bubbles")._puffs.is_empty(), "and they pop and are gone")
			_hold("picnic_blanket")
			p.position = Vector2(20, 0)
			p.look_toward(Vector2(0, 1))
			_ok(_verb() == "Spread", "with a blanket on open ground Use says Spread (%s)" % _verb())
			_event("blanket", "spread", { "by": _net.local_id(), "x": 20, "y": 34, "left_ms": 1000 })
			_event("blanket", "spread", { "by": "pal", "x": 200, "y": 34, "left_ms": 1000 })
			var b = _dir("blanket")._laid[_net.local_id()]
			_ok(b["seats"].size() == 4 and _dir("blanket")._laid.size() == 2, "a blanket has four places")
			_ok(_dir("blanket").blocked(Vector2(40, 34)) == "" or _dir("blanket").blocked(Vector2(190, 34)) == "blanket", "and won't lie over another")
			_ok(_verb() == "Fold up", "by yours Use offers to fold it")
			var seat: Dictionary = PlayerView.seats.seat(b["seats"][0])
			p.position = seat["at"] + Vector2(0, -16)
			_world._seat_dir._ask(true)
			_ok(String(_world._seat_dir.place_action().get("verb", "")) == "Sit", "Sit is offered at it")
			c.position = p.position + Vector2(40, 20)
			_world._seat_dir.sit_on(b["seats"][0], true)
			_wait = _frames + 400
		17:
			_ok(p.is_sitting(), "and you sit on it")
			_ok(c.is_perched() and c.position.distance_to(Vector2(20, 41)) < 8.0, "your companion lies on it with you (%s)" % c.position)
			_event("blanket", "folded", { "by": _net.local_id() })
			_ok(not p.is_sitting() and _dir("blanket")._laid.size() == 1, "folded, you stand and it's gone")
			_net.peer_left.emit("nobody")
			_net.peer_left.emit("pal")
			_ok(_dir("blanket")._laid.is_empty(), "a friend who leaves takes theirs")
			_world._presence_dir._on_peer_joined("pal")
			_net.state_received.emit("pal", { "p": Vector2(90, 40), "pf": Vector2.DOWN, "c": Vector2(110, 60), "cl": Vector2.DOWN })
			_world._presence_dir.flush_puppets()
			_peer = _world._presence_dir.peer_avatar("pal")
			_hold("sky_lantern")
			_ok(_verb() == "Let go", "with a lantern Use says Let go")
			_world._fishing_dir.use_item()
			_ok(_dir("sky_lantern")._holding > 0.0, "you hold it a moment")
			_wait = _frames + 60
		18:
			_ok(_dir("sky_lantern")._holding == 0.0, "and let it go")
			for k in 6:
				_event("sky_lantern", "up", { "by": "pal", "x": 20 * k, "y": 30, "seed": k * 77, "age_ms": k * 500 })
			_wait = _frames + 60
		19:
			var sky: Array = _dir("sky_lantern")._sky
			_ok(sky.size() == 6 and sky[0]._paper.position.y < -18.0, "they climb")
			_dir("sky_lantern")._sky[0].age = 59.99
			_hold("spyglass")
			_ok(_verb() == "Hold to look", "with a spyglass Use says Hold to look")
			p.position = Vector2(0, 0)
			p.look_toward(Vector2(1, 0))
			_start = _world._camera.global_position
			_dir("spyglass").hold_override = true
			_world._fishing_dir.use_item()
			_wait = _frames + 90
		20:
			_ok(_world._camera.global_position.x > p.position.x + 40.0, "your view slides ahead (%s)" % _world._camera.global_position)
			_dir("spyglass").hold_override = false
			_wait = _frames + 60
		21:
			_ok(not bool(_world._camera.get("_cinematic")) and not _dir("spyglass").busy(), "let go and it comes back")
			_dir("spyglass")._world_id = "maze"
			_ok(_verb() == "Not here", "and it stays in your pocket in the maze")
			_hold("friend_compass")
			_wait = _frames + 20
		22:
			var v = _items.held_view()
			_ok(v != null and v.has_method("point") and absf(angle_difference(v._want, PlayRules.needle(p.position, _peer.position))) < 0.3,
				"the needle points to your friend")
			_world._fishing_dir.use_item()
			_ok("Fern Reed" in _world._hint.text, "and says who (%s)" % _world._hint.text)
			_net.peer_left.emit("pal")
			_wait = _frames + 20
		23:
			_world._fishing_dir.use_item()
			_ok("somewhere else" in _world._hint.text, "with nobody here it says where they are (%s)" % _world._hint.text)
			print("smoke_play_items: ", "OK" if _fails == 0 else "%d FAILED" % _fails)
			quit(_fails)
	return false
