extends ItemDirector
## THE BUTTERFLY NET, and the winged things it is for (docs/shops-kit.md). Where each one is comes from LandSpots and the shared
## clock, so everyone sees the same ones, net or not, with nothing simulated or sent. CREEP UP: hurrying at one startles it (it
## lifts and drifts off on your screen only, and comes back); walk slowly or stand, wait for it to settle, swing. The server
## decides the catch (Server.Items.Net).
##
## Cost: which ones are about is looked up twice a second; only those near the view move or redraw.

const WingView := preload("res://scripts/presentation/wing_view.gd")
const LOOK := 0.5
const SWING_GAP := 0.6

var _cfg: Dictionary = {}
var _net: Dictionary = {}              # LandSpots.net_world
var _wings: Dictionary = {}            # slot -> { view, period, wing, shy (s left), away (Vector2), live }
var _look := 0.0
var _trail: Array = []                 # your last second: [[age, position]]
var _held := false
var _swing_wait := 0.0
var _swings := 0
var _peer_n: Dictionary = {}
var _watched := -1


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	_cfg = WorldData.load_json(LandSpots.DATA)
	Net.item_event.connect(_on_event)


func configure(data: Dictionary) -> void:
	_net = LandSpots.net_world(_cfg, data)


func always() -> bool:
	return true


func set_held(item: Dictionary) -> void:
	_held = not item.is_empty()
	_watched = -1


func update(delta: float) -> void:
	if int(_net.get("slots", 0)) <= 0:
		return
	_swing_wait = maxf(0.0, _swing_wait - delta)
	var now := kit.now_ms()
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		_look_about(now)
	if _held:
		_remember(delta)
	var c: Dictionary = _cfg["net"]
	var near := -1
	var near_d := 90.0
	for slot: int in _wings:
		var w: Dictionary = _wings[slot]
		var view: WingView = w["view"]
		if not w["live"]:
			continue
		var f := LandSpots.flight(_cfg, _net, slot, int(w["period"]), w["wing"], now)
		var at := Vector2(f["x"], f["y"])
		# startled: off it drifts, away from you, and back when it feels like it
		if float(w["shy"]) > 0.0:
			w["shy"] = float(w["shy"]) - delta
			var k := sin(clampf(float(w["shy"]) / float(c["startle_s"]), 0.0, 1.0) * PI)
			at += (w["away"] as Vector2) * 46.0 * k
		view.position = at
		view.settled = f["settled"] and float(w["shy"]) <= 0.0
		view.fade = _fade(slot, w, now)
		view.advance(delta)
		if not _held:
			continue
		var d := kit.player.position.distance_to(at)
		if float(w["shy"]) <= 0.0 and d < float(c["startle_radius"]) and _rushing(at, d):
			_startle(w, at)
		if d < near_d:
			near_d = d
			near = slot
	# your companion keeps very still and watches it with you
	if _held and near >= 0 and kit.companion != null and kit.companion.is_met():
		var at: Vector2 = (_wings[near]["view"] as Node2D).position
		kit.companion.listen_toward(at, 0.8)
		if near != _watched:
			_watched = near
			kit.companion.glance_toward(at)


# Which slots hold something right now, and which of those are near enough to bother drawing.
func _look_about(now: int) -> void:
	var seen := ViewCull.visible_world_rect(kit.scenery, 80.0)
	for slot in int(_net["slots"]):
		var period := LandSpots.period_of(_cfg, _net, slot, now)
		var w: Dictionary = _wings.get(slot, {})
		if w.is_empty() or int(w["period"]) != period:
			var wing := LandSpots.wing(_cfg, _net, slot, period)
			if w.is_empty():
				var view := WingView.new()
				view.name = "Wing%d" % slot
				view.visible = false
				kit.scenery.add_child(view)
				w = { "view": view }
				_wings[slot] = w
			w.merge({ "period": period, "wing": wing, "shy": 0.0, "away": Vector2.ZERO }, true)
			if not wing.is_empty():
				(w["view"] as WingView).become(String(wing["kind"]), slot)
		var anchor: Dictionary = w["wing"]
		var at := Vector2(anchor.get("x", 0.0), anchor.get("y", 0.0))
		w["live"] = not anchor.is_empty() and not items.is_down("net:%d:%d" % [slot, period]) \
			and (seen.has_point(at) if seen.has_area() else kit.player.position.distance_to(at) < 480.0)
		(w["view"] as WingView).visible = w["live"]


# Fading in as its time starts and out as it ends.
func _fade(slot: int, w: Dictionary, now: int) -> float:
	var start := LandSpots.period_start(_cfg, _net, slot, int(w["period"]))
	var into := float(now - start) / 1000.0
	var left := float(start + int(_cfg["net"]["period_ms"]) - now) / 1000.0
	return clampf(minf(into, left) / 1.5, 0.0, 1.0)


func _remember(delta: float) -> void:
	for t in _trail:
		t[0] += delta
	_trail.append([0.0, kit.player.position])
	while _trail.size() > 1 and float(_trail[0][0]) > 1.0:
		_trail.pop_front()


## How fast you've been going, over the last second (px a second).
func pace() -> float:
	var gone := 0.0
	for i in range(1, _trail.size()):
		gone += (_trail[i][1] as Vector2).distance_to(_trail[i - 1][1])
	return gone


func _rushing(at: Vector2, d: float) -> bool:
	return pace() > float(_cfg["net"]["startle_speed"]) and (_trail[0][1] as Vector2).distance_to(at) > d + 4.0


func _startle(w: Dictionary, at: Vector2) -> void:
	w["shy"] = float(_cfg["net"]["startle_s"])
	var away := at - kit.player.position
	w["away"] = away.normalized() if away.length() > 0.1 else Vector2.UP


## The nearest one in the air or settled, and how far: [slot, distance], or [-1, INF].
func nearest() -> Array:
	var best := -1
	var best_d := INF
	for slot: int in _wings:
		if not _wings[slot]["live"]:
			continue
		var d := kit.player.position.distance_to((_wings[slot]["view"] as Node2D).position)
		if d < best_d:
			best = slot
			best_d = d
	return [best, best_d]


func ready_to(_item: Dictionary) -> Dictionary:
	var n := nearest()
	if int(n[0]) >= 0 and float(n[1]) <= float(_cfg["net"]["reach"]):
		var settled: bool = (_wings[n[0]]["view"] as WingView).settled
		return { "ready": settled, "verb": "Swing" if settled else "Wait" }
	if float(n[1]) <= 130.0:
		return { "ready": false, "verb": "Creep up" }
	return { "ready": false, "verb": "Find wings" }


func use(_item: Dictionary) -> void:
	if _swing_wait > 0.0:
		return
	_swing_wait = SWING_GAP
	var n := nearest()
	var slot := int(n[0])
	var close := slot >= 0 and float(n[1]) <= float(_cfg["net"]["reach"])
	var at := kit.player.position + kit.player.facing() * 14.0
	if close:
		at = (_wings[slot]["view"] as Node2D).position
		kit.player.look_toward(at - kit.player.position)
	var view := items.held_view()
	if view != null:
		view.play("swing")
	LandFx.sound(kit.scenery, "res://assets/audio/land_swish.ogg", kit.player.position, -10.0, randf_range(0.95, 1.08))
	_swings += 1
	items.using("net", "swing", at, _swings)
	if not close:
		if int(_net.get("slots", 0)) <= 0:
			kit.hint("Nothing with wings in here.")
		return
	var w: Dictionary = _wings[slot]
	if (w["view"] as WingView).settled:
		Net.send_item("net", "catch", { "slot": slot, "period": int(w["period"]) })
	else:
		_startle(w, at)
		kit.hint("Up it goes. Wait for it to settle.")


func on_peer(peer_id: String, avatar: Node2D, u: Dictionary) -> void:
	if String(u.get("k", "")) != "net" or int(u.get("n", 0)) == int(_peer_n.get(peer_id, -1)):
		return
	_peer_n[peer_id] = int(u.get("n", 0))
	var view := items.view_of(avatar)
	if view != null:
		view.play("swing")
		LandFx.sound(kit.scenery, "res://assets/audio/land_swish.ogg", avatar.position, -14.0)


func _on_event(use_name: String, event: String, p: Dictionary) -> void:
	if use_name != "net":
		return
	if event == "caught":
		var slot := int(p.get("slot", -1))
		if _wings.has(slot):
			var view: Node2D = _wings[slot]["view"]
			LandFx.puff(kit.scenery, view.position + Vector2(0, -10), Color(1.0, 0.96, 0.75), 8, 60.0)
			view.visible = false
			_wings[slot]["live"] = false
		kit.hint("Caught: %s. You have %d." % [String(p.get("name", "something")), int(p.get("count", 1))])
		if kit.companion != null and kit.companion.is_met():
			kit.companion.delight_at(kit.player.position)
			kit.companion.note_moment("catch", kit.player.position)
	elif event == "missed":
		match String(p.get("reason", "")):
			"gone":
				kit.hint("Someone got there first.")
			"enough":
				kit.hint("That's plenty for one day.")
			_:
				kit.hint("Just missed.")
