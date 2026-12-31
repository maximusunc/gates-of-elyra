extends SceneTree
## Dev tool: screenshots of Dozewood's Hollow Fire, to LOOK at it (docs/dozewood-replay-design.md, "Third pass", A).
## Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_hollow_fire.gd -- <out_dir> [stage ...]
## Stages: "fire" (you and three friends round the fire, burning high, a dream rising in the smoke, a friend
## waving, the gesture row showing), "embers" (nobody there: banked embers), "hammock" and "toadstool" (sitting on
## the wood's other seats), "hammock_empty" (standing beside an empty hammock: its front lip is hidden, so it is
## exactly the prop), "lamps" (the Lamp Round: one lamp lit warm, its neighbour still dim), "tea" (drowse-tea: you and a
## friend sipping by the fire, steam rising, saucers by the companions, the kettle singing), "kettle" (standing at
## the kettle, Use offering Brew), "pals" (every animal in every coat, by the landing), "herbs" (herbs growing by the landing), "garden" (the Night Garden beside the fire,
## its spots at every stage, standing by a free one with herbs so Use offers Plant), "garden_open" (every spot in
## flower, all five kinds, with a friend standing among them), "garden_empty" (the bed with nothing planted),
## "deep_night" (lying in a hammock at deep night), "moon_flower" (up again in the held night, standing by an open
## moon-flower), "dream_book" (the journal's Dream-book page, a few flowers pressed), "shared_dream" (your companion and a
## friend's asleep in the landing's hollow, dreaming the Moon-Hollow together), "moon_hollow" (the glade lit after a
## shared dream, you and your companion in it, the moon-lantern waiting), "moon_hollow_dark" (the glade on an ordinary
## night), "dream_book_together" (the Dream-book page with a shared dream and the glade in it), "sleepwalker" (Odd Nights:
## the Sleepwalker crossing the trees by the landing, you and your companion watching), "sleepwalker_rest" (it resting, its
## gift from the last resting place shown too), "upside_down" (an upside-down night by the ponds: lamps hanging from the
## ground, the sky in the water, your companion's dream upside-down), "whale" (the lantern-whale over the wood),
## "dream_book_thread" (the Dream-book page with the quiet thread's lines). YOUR NOOK's cottages: "nook_bare" (a free
## cottage, dark, you walking up to it), "nook_doorstep" (by its door: the "Make it yours" bubble, and Use the same),
## "nook" (your own from outside: windows lit, your tag, a friend in the hammock, two things on show), "nook_pair" (yours
## and a free one side by side), "nook_inside" (in the room: the cutaway, the plan on the back wall, by the chair its
## "Settle in" bubble), "nook_plan" (by the plan, its "Arrange" bubble), "nook_chair_tap" (the chair's bubble tapped:
## sat down with the settle-in sheet open), "nook_sit" (in your armchair), "nook_bench" (a friend's cottage, you on their
## log bench), "nook_friend_chair" (in a friend's cottage, by their chair: "Sit"), "nook_hammock_near" (by your hammock
## outside: "Settle in"), "nook_hammock" (lying in your hammock outside), "nook_behind" (behind the crown, it fades),
## "nook_sheet" (the arrange sheet, from the plan), "nook_far" (the sheet from outside: only "Let it go"),
## "nook_settle" (sat in your armchair, the Settle in sheet open), "nook_shelf" (its shelf of storybooks), "nook_read" (a
## book open in the reading panel), "nook_reading" (you reading in your armchair and a friend reading in your hammock),
## "nook_knit_sheet" (the knitting sheet), "nook_knitting" (you knitting), "nook_show_sheet" (the arrange sheet with
## things you've made to put on show), "nook_on_show" (three things on show by the door), "nook_whittle_sheet" (the
## whittling sheet), "nook_whittling" (you whittling; "_start" and "_nearly" for the progress bar just begun and nearly done, as for
## "nook_knitting"; "nook_whittling,0.8" films the hands, that far through), "nook_watch" (lying in your hammock watching the night: first
## person, looking up), "nook_watch_whale" (the lantern-whale swimming over),
## "nook_watch_sleepwalker" (the Sleepwalker passing over the treetops), "nook_watch_eyes" (a shot every sixth of a
## second through the eyes closing on the wood, opening on the sky with their first slow blink, and closing and opening
## on the wood again; run with --fixed-fps 60), "nook_watch_star" (a shooting star crossing the whole sky: _25, _50, _75 of the way).

const DOZEWOOD_ID := "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
const LOOKS := [
	{ "hair": "long", "top": "tee", "top_color": "#c9603d", "hair_color": "#e3cf9a", "skin": "#8a5a3c" },
	{ "hair": "mohawk", "top_color": "#6f8a4a", "hair_color": "#b5442e", "skin": "#f6d8bf", "glasses": "#2b211c", "scarf": "#d0a33a" },
	{ "hair": "short", "top": "tee", "top_color": "#7a5a96", "hair_color": "#5a5470", "skin": "#f0bfa4", "bottom_color": "#4f6a8a" },
	{ "hair": "long", "top_color": "#d0a33a", "hair_color": "#7a4a2e", "skin": "#e0a66f" },
]

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _peers := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["fire", "embers", "hammock", "toadstool"]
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
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null and gate.visible:
		gate.visible = false
	if _frames < 100:
		return false
	if _frames == 100:
		for n in ["DebugOverlay"]:
			var layer := _world.get_node_or_null(n) as CanvasLayer
			if layer != null:
				layer.visible = false
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	var hd = _world._hangout_dir
	if OS.get_environment("ROD") != "":      # (ROD=1: everybody carries a rod)
		for who: Node2D in [_world._player] + _world._presence_dir._remote_pairs.keys().map(func(p: String) -> Node2D: return _world._presence_dir.peer_avatar(p)):
			if who != null and who.get_node_or_null("ShotRod") == null:
				var rod := RodView.new()
				rod.name = "ShotRod"
				who.add_child(rod)
				rod.set_held(true)
	if stage == "fire":
		hd.fire()._cfg["rise_seconds"] = 0.3
		if t == 100:
			hd.fire_view().tell(load("res://assets/sprites/pillow/dream_three_stones@3x.png"))
		if t == 145:
			GestureFx.show_on(_world._presence_dir.peer_avatar("peer-1"), "wave")
			GestureFx.show_on(_world._presence_dir.peer_avatar("peer-2"), "hum")
			if hd.chimes_view() != null:
				hd.chimes_view().ring(1)
				hd.chimes_view().ring(3)
	if stage == "embers":
		hd.fire()._cfg["fall_seconds"] = 0.3
	if stage == "tea" and t == 128:
		var net := root.get_node("/root/Net")
		net._my_id = "me"
		_world._tea_dir._sip_wait = 0.0
		net._dispatch("tea_sipped", { "left": 0 })
		net._dispatch("sipped", { "by": "peer-%d" % _peers })
		hd.fire_view().brew()
	if stage == "kettle" and t == 120:
		root.get_node("/root/Net")._dispatch("tea_brewed", { "cups": 1 })
	if stage == "shared_dream" and t > 2:
		# keep both companions asleep in the landing's hollow (the nap's gate would otherwise wait for a pet)
		var g: DreamGate = _world._secret_dir.doze().gate()
		g.phase = DreamGate.Phase.ASLEEP
		g.drowse = 1.0
		g.dream_spot = 0
	if stage == "upside_down" and t > 2:
		_world._companion.position = Vector2(206, 400)
	if (stage == "dream_book_together" or stage == "dream_book_thread") and t == 150:
		for sc in _world.find_children("*", "ScrollContainer", true, false):
			(sc as ScrollContainer).scroll_vertical = 100000
	if stage == "nook_read" and t == 40:
		_world._nook_act_dir._look()
		_world._nook_act_dir.open_book("lamp_round")
	if stage.begins_with("nook_"):   # (there is no server here: when the connection gives up it forgets who we are)
		root.get_node("/root/Net")._my_id = "me"
	if stage.begins_with("nook_watch") and t == 40:
		var ad = _world._nook_act_dir
		ad._look()
		if stage == "nook_watch_whale":
			var whale = load("res://scripts/presentation/lantern_whale_view.gd").new()
			_world.add_child(whale)
			var now: int = root.get_node("/root/Net").server_unix_ms()
			whale.swim(now - 200000, now + 400000)
			ad.whale_view = func() -> Node: return whale
		if stage == "nook_watch_sleepwalker":
			var sv = load("res://scripts/presentation/sleepwalker_view.gd").new()
			sv.setup(((_world._world_data["hangout"] as Dictionary)["odd_nights"] as Dictionary).get("sleepwalker", {}))
			var at: Vector2 = _world._player.position + Vector2(-70, -150)
			ad.walker_state = func() -> Dictionary: return { "pos": at }
			ad.walker_view = func() -> Node: return sv
			ad.odd_kind = func() -> String: return "sleepwalker"
		ad.start("watch")
	if (stage == "nook_watch" or stage == "nook_watch_whale" or stage == "nook_watch_sleepwalker" or stage == "nook_watch_star") and t > 40 and t < 150:
		_world._nook_act_dir.update(0.1)
		_world._nook_act_dir.watch()._star_due = 999.0   # (no stray shooting star in these shots)
	if stage == "nook_watch_star" and t >= 151 and t <= 159:
		# a real shooting star (the generator's own), seen at three points of its crossing: a quarter, half way, three
		# quarters (saved as nook_watch_star_25/_50/_75; the stage's own shot is the last again)
		var w = _world._nook_act_dir.watch()
		if t == 151:
			w.seed_stars(4)
			w._star_due = 0.0
			w.step(true, 0.0)
		var frac := { 152: 0.25, 155: 0.5, 158: 0.75 }
		if frac.has(t) and not w._star.is_empty():
			w._star["age"] = float(w._star["dur"]) * float(frac[t])
			_world._nook_act_dir.update(0.0)
			_shot("%s_%02d" % [stage, int(float(frac[t]) * 100.0)])
	if stage == "nook_watch_eyes":
		# from frame 40 the eyes close on the wood and open on the sky (about 4.6 s), then from frame 400 they close on it
		# and open on the wood (2.1 s); run with --fixed-fps 60 so every frame is a sixtieth of a second
		var ad = _world._nook_act_dir
		if t == 40:
			ad._look()
			ad.start("watch")
		if t > 40:
			ad.watch()._star_due = 999.0
		if t == 400:
			ad.stop()
		if (t >= 40 and t <= 360 and (t - 40) % 10 == 0) or (t >= 400 and t <= 540 and (t - 400) % 10 == 0):
			_shot("%s_%03d" % [stage, t])
		if t < 550:
			return false
	if (stage.begins_with("nook_whittling") or stage.begins_with("nook_knitting")) and t == 40:
		# "_start" just begun, "_nearly" nearly done, else partway (the progress bar over the item bar shows which)
		var ad = _world._nook_act_dir
		ad._look()
		ad.send_work = func(_a: String, _k: String) -> void: pass
		ad.make("whittle:owl" if stage.begins_with("nook_whittling") else "knit:scarf:moss")
		ad._done_ms = 0.0 if stage.ends_with("_start") else (172000.0 if stage.ends_with("_nearly") else 100000.0)
		ad._run_s = 0.0
		ad._refresh_progress()
	if (stage.begins_with("nook_whittling") or stage.begins_with("nook_knitting")) and stage.get_slice_count(",") > 1 and t >= 60 and t < 156:
		# "nook_whittling,0.8": twelve moments of the hands at work, that far through the piece
		var ad = _world._nook_act_dir
		var fx: Node = _world._player.get_node_or_null("NookActivity")
		var k := (t - 60) / 8
		ad._done_ms = float(stage.get_slice(",", 1)) * 180000.0
		ad._run_s = 0.0
		if fx != null:
			fx.progress = float(stage.get_slice(",", 1))
			fx._age = k * (0.6 if stage.begins_with("nook_whittling") else 0.12)
		if (t - 60) % 8 == 7:
			_shot("%s_%02d" % [stage, k])
	if stage == "nook_reading" and t == 40:
		_world._nook_act_dir._look()
		_world._nook_act_dir.start("read")
		_world._nook_act_dir._set_activity("read:hollow_fire")
	if stage == "nook_reading" and t > 60 and _world._player.get_node_or_null("NookActivity") != null:
		_world._player.get_node("NookActivity")._turn = 0.36      # (a page half over)
	if t == 162 and stage != "nook_watch_eyes":
		_shot(stage)
	if (t == 166 and stage != "nook_watch_eyes") or (stage == "nook_watch_eyes" and t == 550):
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _next() -> void:
	_at += 1
	_start = _frames
	var seats: SeatLogic = PlayerView.seats
	match String(_stages[_at]).get_slice(",", 0) if String(_stages[_at]).begins_with("nook_") else String(_stages[_at]):
		"fire":
			_sit_me("fire_log_se_a")
			_peer_on(seats, "fire_log_n_a", 0)
			_peer_on(seats, "fire_log_n_b", 1)
			_peer_on(seats, "fire_log_sw_a", 2)
		"embers":
			if _world._player.is_sitting():
				_world._player.stand_up()
			for pid in _world._presence_dir._remote_pairs.keys():
				_world._presence_dir._on_peer_left(pid)
			_world._player.position = Vector2(250, 880)
			_world._companion.position = Vector2(220, 890)
		"hammock":
			_sit_me("hammock_1")
		"lamps":
			if _world._player.is_sitting():
				_world._player.stand_up()
			_world._player.position = Vector2(415, 925)
			_world._companion.position = Vector2(450, 935)
			root.get_node("/root/Net")._dispatch("lamp_lit", { "id": "drowse_landing_dz_hanging_lamp_2", "left_ms": 600000, "by": "x" })
		"hammock_empty":
			if _world._player.is_sitting():
				_world._player.stand_up()
			_world._player.position = Vector2(620, 640)
			_world._companion.position = Vector2(700, 660)
		"pals":
			_world._player.position = Vector2(60, 840)
			_world._companion.position = Vector2(20, 960)
			var i := 0
			for kind: String in ["fox", "wolf", "cat", "rabbit", "bird"]:
				for v in (3 if kind == "fox" else 4):
					_peer_standing(Vector2(-90 + (i % 7) * 48, 800 + i / 7 * 46), 0, Vector2.DOWN)
					var pair: Dictionary = _world._presence_dir._remote_pairs["peer-%d" % _peers]
					_world._presence_dir._apply_remote_identity("peer-%d" % _peers, { "companion_form": { "species": kind, "variant": v } })
					pair["player"].modulate.a = 0.0
					i += 1
		"toadstool":
			_sit_me("landing_seat")
		"gifts":   # what can be found: the Sleepwalker's gift, and a dream-lantern
			var there := Vector2(-60, -880)
			_world._player.position = there
			_world._world_art.add_interactable(there + Vector2(-40, 10), Color.WHITE, "dz_sleeper_gift")
			_world._world_art.add_interactable(there + Vector2(44, 6), Color(1.0, 0.9, 0.62), "dream_lantern")
		_ when String(_stages[_at]).begins_with("at,"):   # stood at a spot: "at,-60,-900"
			var xy := String(_stages[_at]).split_floats(",")
			if _world._player.is_sitting():
				_world._player.stand_up()
			_world._player.position = Vector2(xy[1], xy[2])
			_world._companion.position = Vector2(xy[1] + 40.0, xy[2] + 14.0)
		_ when String(_stages[_at]).begins_with("felling,"):   # a tree being chopped, held `s` seconds after it went down ("felling,0": still being swung at)
			_fell(float(String(_stages[_at]).get_slice(",", 1)))
		"tea":
			_sit_me("fire_log_sw_a")
			_peer_on(seats, "fire_log_n_b", 1)
		"kettle":
			if _world._player.is_sitting():
				_world._player.stand_up()
			for pid in _world._presence_dir._remote_pairs.keys():
				_world._presence_dir._on_peer_left(pid)
			root.get_node("/root/Net")._dispatch("inventory", { "items": [
				{ "item_def_id": 245, "name": "Drowsy Blossom", "category": "material", "key": "drowsy_blossom", "quantity": 2 }] })
			_world._player.position = Vector2(256, 826)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = Vector2(290, 840)
		"garden", "garden_open", "garden_empty":
			if _world._player.is_sitting():
				_world._player.stand_up()
			var net := root.get_node("/root/Net")
			net._my_id = "me"
			var now: int = net.server_unix_ms()
			var h := 3600000
			var plots: Array = []
			if String(_stages[_at]) == "garden":
				# sprout, leafy, bud, open (two kinds), wilted ... and spot 6 free
				var ages := [2, 25, 45, 90, 600, 21 * 60 + 20, -1, 75, 5]
				var kinds := ["moonbell", "starcup", "lampflower", "hushrose", "sleepwort", "moonbell", "", "starcup", "lampflower"]
				for i in ages.size():
					if int(ages[i]) >= 0:
						plots.append({ "spot": i, "kind": kinds[i], "at": now - int(ages[i]) * 60000, "by": "x%d" % i, "name": "Mossy Wren" })
				net._dispatch("inventory", { "items": [
					{ "item_def_id": 245, "name": "Drowsy Blossom", "category": "material", "key": "drowsy_blossom", "quantity": 2 }] })
			elif String(_stages[_at]) == "garden_open":
				var kinds := ["moonbell", "starcup", "lampflower", "hushrose", "sleepwort"]
				for i in 9:
					plots.append({ "spot": i, "kind": kinds[i % 5], "at": now - (2 + i) * h, "by": "x%d" % i, "name": "Mossy Wren" })
				_peer_standing(Vector2(398, 800), 0, Vector2.UP)
			net._dispatch("garden", { "full": true, "plots": plots, "grow_ms": h, "open_ms": 20 * h, "wilt_ms": h })
			_world._player.position = Vector2(358, 798)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = Vector2(326, 806)
		"deep_night", "moon_flower":
			var nd = _world._night_dir
			nd.now_ms = func() -> int: return 1 * 86_400_000 + 3_600_000   # day 1: the drift poppy (10) is open
			nd._day = -1
			nd._check_day()
			if String(_stages[_at]) == "deep_night":
				_sit_me("hammock_1")
			else:
				if _world._player.is_sitting():
					_world._player.stand_up()
				_world._player.position = Vector2(562, 752)
				_world._player.look_toward(Vector2.LEFT)
				_world._companion.position = Vector2(590, 770)
			nd.night()._raw = 1.0
			nd.night()._hold = 90.0
		"dream_book":
			var net := root.get_node("/root/Net")
			net._my_id = "me"
			_world._social_dir.open_journal("", "book")
			net._dispatch("journal", { "owner": "me", "name": "Me", "entries": [], "dream_book": { "pages": [
				"moon:moonpenny", "moon:hushbell", "moon:starmoss", "moon:night_candle", "moon:drift_poppy",
				"garden:moonbell", "garden:lampflower"], "lines": [] } })
		"shared_dream":
			if _world._player.is_sitting():
				_world._player.stand_up()
			var spot := Vector2(-380, 770)
			_world._shared_dream_dir.logic()._cfg["hold"] = 0.2
			_world._player.position = spot + Vector2(-40, 30)
			_world._player.look_toward(Vector2.RIGHT)
			_world._companion.position = spot + Vector2(-12, 0)
			_peer_standing(spot + Vector2(56, 26), 1, Vector2.LEFT)
			var pid := "peer-%d" % _peers
			var rc = _world._presence_dir._remote_pairs[pid]["companion"]
			rc.position = spot + Vector2(14, 2)
			rc.set_remote_state(spot + Vector2(14, 2), Vector2.LEFT)
			var net := root.get_node("/root/Net")
			net.emit_signal("state_received", pid, { "p": spot + Vector2(56, 26), "pf": Vector2.LEFT, "c": spot + Vector2(14, 2), "cl": Vector2.LEFT })
			net.emit_signal("identity_received", pid, { "name": "Mossy Wren", "look": (LOOKS[1] as Dictionary).duplicate(true),
				"companion_form": { "species": "rabbit", "variant": 0 }, "rest": 0 })
		"moon_hollow", "moon_hollow_dark":
			if _world._player.is_sitting():
				_world._player.stand_up()
			for pid in _world._presence_dir._remote_pairs.keys():
				_world._presence_dir._on_peer_left(pid)
			var sdd = _world._shared_dream_dir
			var at: Vector2 = sdd.view().glade()
			_world._secret_dir.doze().gate().phase = DreamGate.Phase.AWAKE
			if not sdd.gift().is_empty():
				sdd._take_gift("")
				sdd._gift_done = false
			if String(_stages[_at]) == "moon_hollow":
				sdd.logic().had = true
				sdd.view().set_lit(true)
				sdd.view()._lit = 0.97
				_world._player.position = at + Vector2(-26, 30)
				_world._companion.position = at + Vector2(-44, 22)
			else:
				sdd.logic().had = false
				sdd.view().set_lit(false)
				_world._player.position = at + Vector2(-20, 70)
				_world._companion.position = at + Vector2(-50, 76)
			_world._player.look_toward(Vector2.UP)
		"dream_book_together":
			var net := root.get_node("/root/Net")
			net._my_id = "me"
			_world._social_dir.open_journal("", "book")
			net._dispatch("journal", { "owner": "me", "name": "Me", "entries": [], "dream_book": { "pages": [
				"moon:moonpenny", "moon:hushbell", "garden:moonbell", "together:Mossy Wren", "together:Amber Finch",
				"hollow:moon"], "lines": [] } })
		"sleepwalker", "sleepwalker_rest":
			if _world._player.is_sitting():
				_world._player.stand_up()
			for pid in _world._presence_dir._remote_pairs.keys():
				_world._presence_dir._on_peer_left(pid)
			var odd = _world._odd_dir
			odd.force = "sleepwalker"
			var path: SleepwalkerPath = odd.path()
			var want := Vector2(-120, 1004)
			var best := 0.0
			var bd := INF
			for k in 4000:
				var tt := float(k) * path.period() / 4000.0
				var st := path.state(tt)
				if String(_stages[_at]) == "sleepwalker_rest" and not bool(st["resting"]):
					continue
				var dd := (st["pos"] as Vector2).distance_to(want) if String(_stages[_at]) == "sleepwalker" else 0.0
				if String(_stages[_at]) == "sleepwalker_rest" and int(st["rest"]) != 3:
					continue
				if dd < bd:
					bd = dd
					best = tt + (40.0 if String(_stages[_at]) == "sleepwalker_rest" else 0.0)
			var ms := 20789 * 86_400_000 + int(fposmod(best - fposmod(20789.0 * 86400.0, path.period()), path.period()) * 1000.0)
			odd.clock = func() -> int: return ms
			odd.refresh()
			var wp: Vector2 = odd.sleepwalker_state()["pos"]
			if String(_stages[_at]) == "sleepwalker":
				_world._player.position = wp + Vector2(150, 70)
				_world._companion.position = wp + Vector2(110, 84)
				_world._player.look_toward(Vector2.LEFT)
			else:
				_world._player.position = wp + Vector2(-130, 60)
				_world._companion.position = wp + Vector2(-100, 76)
				_world._player.look_toward(Vector2.RIGHT)
		"upside_down":
			var odd = _world._odd_dir
			odd.force = "upside_down"
			odd.clock = func() -> int: return 20797 * 86_400_000 + 3_600_000
			odd.refresh()
			_world._player.position = Vector2(250, 420)
			_world._companion.position = Vector2(206, 400)
			_world._player.look_toward(Vector2.LEFT)
			var b := DreamBubble.new()
			b.name = "ShotBubble"
			_world._companion.add_child(b)
			b.set_picture(load("res://assets/sprites/pillow/dream_three_stones@3x.png"))
			b.set_sleep(1.0)
			b.set_dream(1.0)
			_world._companion.set_resting(true)
		"whale":
			var odd = _world._odd_dir
			_world._companion.set_resting(false)
			var sb: Node = _world._companion.get_node_or_null("ShotBubble")
			if sb != null:
				sb.queue_free()
			odd.force = ""
			var net := root.get_node("/root/Net")
			var now: int = net.server_unix_ms()
			odd.clock = func() -> int: return net.server_unix_ms()
			odd.refresh()
			_world._player.position = Vector2(100, 880)
			_world._companion.position = Vector2(70, 895)
			net._dispatch("dream_stays", { "start": now - 40_000, "until": now + 560_000 })
		"dream_book_thread":
			var net := root.get_node("/root/Net")
			net._my_id = "me"
			_world._social_dir.open_journal("", "book")
			net._dispatch("journal", { "owner": "me", "name": "Me", "entries": [], "dream_book": { "pages": [
				"moon:moonpenny", "moon:hushbell", "garden:moonbell", "together:Mossy Wren"], "lines": [
				"The wood is dreaming. You are almost sure of it now.",
				"Somebody fell asleep here, long before the moss. The moss came afterwards, to keep them warm.",
				"Whoever it was, they were small, and they slept curled up, nose tucked under a paw.",
				"Nobody hung the lamps. They are the dreamer, remembering what lamps were like."] } })
		"nook_bare", "nook_doorstep", "nook", "nook_pair", "nook_inside", "nook_plan", "nook_chair_tap", "nook_sit", "nook_bench", "nook_friend_chair", "nook_hammock_near", "nook_hammock", "nook_behind", "nook_sheet", "nook_far":
			for sh in _world.get_node("UI").get_children():
				if sh is CozySheet:
					(sh as CozySheet).queue_free()
			if _world._player.is_sitting():
				_world._player.stand_up()
			for pid in _world._presence_dir._remote_pairs.keys():
				_world._presence_dir._on_peer_left(pid)
			_world._nook_act_dir._sheet = null
			var net := root.get_node("/root/Net")
			net._my_id = "me"
			var nd = _world._nook_dir
			var k: int = nd.rules().nook_at(Vector2(-560, 1010), 200)
			var c: Vector2 = nd.rules().position_of(k)
			var st := String(_stages[_at])
			var list: Array = []
			if st in ["nook", "nook_pair", "nook_inside", "nook_plan", "nook_chair_tap", "nook_sit", "nook_hammock_near", "nook_hammock", "nook_behind", "nook_sheet", "nook_far"]:
				list.append({ "nook": k, "by": "me", "name": "Mossy Wren", "arrangement": { "cushion": "lilac", "lamp": "jar",
					"rest": "hammock", "shelf": "shelf", "pot": "fern" }, "shelf": { "label": "a hedge seed", "color": [0.45, 0.75, 0.42] },
					"show": ["knit:scarf:moss", "whittle:fox"] })
			elif st == "nook_bench" or st == "nook_friend_chair":
				list.append({ "nook": k, "by": "friend", "name": "Dusky Owl", "arrangement": { "cushion": "bench", "lamp": "paper",
					"rest": "hammock", "shelf": "none", "pot": "sleepbud" } })
			net._dispatch("nooks", { "full": true, "nooks": list, "freed": [] })
			_world._player.position = c + Vector2(30, 76)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = c + Vector2(52, 82)
			match st:
				"nook_doorstep":
					_world._player.position = c + Vector2(0, 50)
				"nook":
					_peer_on(seats, "nook_%d_hammock" % k, 2)
				"nook_pair":
					var other: int = nd.rules().nook_at(Vector2(-964, 1020), 200)
					var oc: Vector2 = nd.rules().position_of(other)
					_world._player.position = (c + oc) * 0.5 + Vector2(0, 70)
					_world._companion.position = _world._player.position + Vector2(24, 8)
				"nook_inside", "nook_chair_tap", "nook_friend_chair":
					_world._player.position = c + Vector2(-14, 4)
					_world._player.look_toward(Vector2.LEFT)
					_world._companion.position = c + Vector2(22, 10)
				"nook_plan", "nook_sheet":
					_world._player.position = c + Vector2(32, -10)
					_world._player.look_toward(Vector2.UP)
					_world._companion.position = c + Vector2(4, 8)
				"nook_hammock_near":
					_world._player.position = c + Vector2(82, 50)
					_world._player.look_toward(Vector2.UP)
					_world._companion.position = c + Vector2(56, 60)
				"nook_sit":
					_sit_me("nook_%d_cushion" % k)
					_world._companion.position = c + Vector2(-6, 6)
				"nook_bench":
					_sit_me("nook_%d_bench" % k)
					_world._companion.position = c + Vector2(-6, 6)
				"nook_hammock":
					_sit_me("nook_%d_hammock" % k)
				"nook_behind":
					_world._player.position = c + Vector2(14, -70)
					_world._companion.position = c + Vector2(34, -64)
			nd._look(true)
			nd.update(1.0)
			nd.update(1.0)
			_world._invalidate_nearest()
			if st == "nook_chair_tap":
				nd.on_entry(nd.entry(k, "seat"))
			if st == "nook_sheet":
				nd.on_entry(nd.entry(k, "plan"))
			elif st == "nook_far":
				nd.open_arrange(k, false)
		"nook_settle", "nook_shelf", "nook_read", "nook_reading", "nook_knit_sheet", "nook_knitting", "nook_show_sheet", "nook_on_show", "nook_whittle_sheet", "nook_whittling", "nook_watch", "nook_watch_whale", "nook_watch_sleepwalker", "nook_watch_eyes", "nook_watch_star", "nook_knitting_start", "nook_knitting_nearly", "nook_whittling_start", "nook_whittling_nearly":
			for sh in _world.get_node("UI").get_children():
				if sh is CozySheet:
					(sh as CozySheet).queue_free()
			_world._nook_act_dir._sheet = null
			if _world._player.is_sitting():
				_world._player.stand_up()
			for pid in _world._presence_dir._remote_pairs.keys():
				_world._presence_dir._on_peer_left(pid)
			var net := root.get_node("/root/Net")
			net._my_id = "me"
			var nd = _world._nook_dir
			var ad = _world._nook_act_dir
			ad.load_marks = func() -> Dictionary: return {}
			ad.save_marks = func(_m: Dictionary) -> void: pass
			ad._marks = { "lamp_round": 2, "hollow_fire": 4 }
			var k: int = nd.rules().nook_at(Vector2(-560, 1010), 200)
			var st := String(_stages[_at])
			var shows: Array = ["knit:scarf:moss", "whittle:fox", "knit:beanie:clay"] if st == "nook_on_show" else []
			net._dispatch("nooks", { "full": true, "nooks": [{ "nook": k, "by": "me", "name": "Mossy Wren", "arrangement": {
				"cushion": "lilac", "lamp": "paper", "rest": "hammock", "shelf": "shelf", "pot": "fern" },
				"show": shows }], "freed": [] })
			net._dispatch("nook_work", { "made": { "knit:scarf:moss": 1, "knit:beanie:clay": 2, "knit:throw:gold": 1, "knit:mittens:river": 1, "whittle:fox": 1, "whittle:sleepwalker": 1 },
				"wip": { "knit:mittens:violet": 60000 }, "on": null, "done_ms": 0, "need_ms": 0 })
			_sit_me("nook_%d_%s" % [k, "hammock" if st.begins_with("nook_watch") else "cushion"])
			_world._player.refresh_seat()
			ad._look()
			if st == "nook_settle":
				ad.open_choices()
			elif st == "nook_shelf":
				ad.open_choices(true)
			elif st == "nook_knit_sheet":
				ad._settled = "cushion"
				ad.open_choices()
				var kp = _world.get_node("UI").get_children().filter(func(n: Node) -> bool: return n is NookActivityPanel)
				if not kp.is_empty():
					kp[0]._choose("knit")
			elif st == "nook_whittle_sheet":
				ad._settled = "cushion"
				ad.open_choices()
				var wp = _world.get_node("UI").get_children().filter(func(n: Node) -> bool: return n is NookActivityPanel)
				if not wp.is_empty():
					wp[0]._choose("whittle")
			elif st == "nook_show_sheet":
				_world._player.stand_up()
				_world._player.position = nd.rules().position_of(k) + Vector2(32, -10)
				nd._look(true)
				nd.open_arrange(k)
			elif st == "nook_on_show":
				_world._player.stand_up()
				_world._player.position = nd.rules().position_of(k) + Vector2(-36, 72)
				_world._player.look_toward(Vector2.UP)
			elif st == "nook_reading":
				_peer_on(seats, "nook_%d_hammock" % k, 1)
				_world._presence_dir._apply_remote_identity("peer-%d" % _peers, { "look": LOOKS[1], "activity": "read:moon_hollow" })
		"herbs":
			if _world._player.is_sitting():
				_world._player.stand_up()
			_world._player.position = Vector2(150, 900)
			_world._companion.position = Vector2(120, 915)


## The standing tree nearest the landing, with you beside it and the axe out: it's kept at that moment while the picture is taken.
func _fell(s: float) -> void:
	if _world._player.is_sitting():
		_world._player.stand_up()
	var tree: TreeView = null
	for i in 400:
		var t: TreeView = _world._scenery.spec_tree(i)
		if t != null and t.tex_scale < 1.0 and not t.is_great and (tree == null or t.position.distance_to(Vector2(0, 700)) < tree.position.distance_to(Vector2(0, 700))):
			tree = t
	_world._player.position = tree.position + Vector2(-26, 8)
	_world._companion.position = tree.position + Vector2(-70, 20)
	_world._harvest_dir.set_held(true)
	process_frame.connect(func() -> void:
		if s <= 0.0:
			tree._shake_at = tree._time - 0.1
			tree._bites = [tree._time - 0.2, tree._time - 0.7, tree._time - 1.2, tree._time - 1.7]
		else:
			tree.felled = true
			tree._fell_at = tree._time - s
		tree.queue_redraw())


func _index(id: String) -> int:
	var seats: SeatLogic = PlayerView.seats
	for i in seats.size():
		if String(seats.seat(i)["id"]) == id:
			return i
	push_error("no seat " + id)
	return 0


func _sit_me(id: String) -> void:
	if _world._player.is_sitting():
		_world._player.stand_up()
	var i := _index(id)
	_world._companion.position = PlayerView.seats.stand_point(i) + Vector2(-20, 6)
	_world._seat_dir.sit_on(i)


func _peer_on(seats: SeatLogic, id: String, look: int) -> void:
	var at: Vector2 = seats.seat(_index(id))["at"]
	_peer_standing(at, look, Vector2.DOWN)


func _peer_standing(at: Vector2, look: int, face: Vector2) -> void:
	_peers += 1
	var pid := "peer-%d" % _peers
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var net := root.get_node("/root/Net")
	net.emit_signal("state_received", pid, { "p": at, "pf": face, "c": at + Vector2(26, 12), "cl": Vector2.DOWN })
	pd.flush_puppets()
	var app: Dictionary = (LOOKS[look] as Dictionary).duplicate(true)
	pd._apply_remote_identity(pid, { "look": app })
	var pair: Dictionary = pd._remote_pairs[pid]
	var rp = pair["player"]
	rp.position = at
	rp.set_remote_state(at, face)
	var rc = pair["companion"]
	rc.position = at + Vector2(26, 12)
	rc.set_remote_state(at + Vector2(26, 12), Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/fire_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
