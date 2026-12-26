extends ItemDirector
## TREATS (docs/shops-kit.md; server: Server.Items.Treat). Use gives it to your companion, or to somebody else's when it
## is beside you. The server says `treated`; then whoever's companion it is plays the little scene: it's set down, the
## companion comes to it, eats or laps, and is delighted, and the bond warms a little (less each time in a day; kept on
## this device). Never over an order: it waits till the companion is free.

const SETTINGS_PATH := "user://settings.json"
const SOUND := "res://assets/audio/food_%s.ogg"

var settings_path := SETTINGS_PATH     # (a test keeps its own)
var warmed := 0.0                      # the last warmth given (tests)
var _cfg: Dictionary = {}
var _attrs: Dictionary = {}            # key -> attrs, of treats we've held
var _wait := 0.0
var _scene: Dictionary = {}            # ours, under way: key, phase, t, view, spot
var _others: Array = []                # friends' treats about to be set down: { to, key, t }


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	_cfg = WorldData.load_json(EffectsLayer.CFG).get("treat", {})
	Net.item_event.connect(_on_event)


func always() -> bool:
	return true      # a treat given to your companion happens whatever you hold


func set_held(item: Dictionary) -> void:
	if not item.is_empty():
		_attrs[String(item["key"])] = item.get("attrs", {})


func steps_aside(_item: Dictionary) -> bool:
	return true


## Whose companion it would go to ("" is yours).
func target() -> String:
	var others: Array = []
	if kit.presence != null:
		for a in kit.presence.companions_near(kit.player.position, float(_cfg.get("reach", 44.0))):
			others.append({ "id": a["id"], "pos": a["pos"] })
	var own := kit.companion.position if kit.companion.is_met() else Vector2.INF
	return EffectRules.treat_for(kit.player.position, own, others, float(_cfg.get("reach", 44.0)))


func ready_to(item: Dictionary) -> Dictionary:
	if ItemsDirector.count(String(item.get("key", ""))) <= 0:
		return { "ready": false, "verb": "Give" }
	if target() == "" and (not kit.companion.is_met() or kit.companion.on_an_order() or not _scene.is_empty()):
		return { "ready": false, "verb": "Busy" }
	return { "ready": true, "verb": "Give" }


func use(item: Dictionary) -> void:
	if _wait > 0.0:
		return
	var to := target()
	if to == "" and not bool(ready_to(item)["ready"]):
		kit.hint("Your companion is busy just now.")
		return
	_wait = 2.2
	_attrs[String(item["key"])] = item.get("attrs", {})
	Net.send_item("treat", "give", { "key": String(item.get("key", "")), "to": to })


func _on_event(use_name: String, event: String, p: Dictionary) -> void:
	if use_name != "treat":
		return
	if event == "refused":
		_wait = 0.0
		match String(p.get("reason", "")):
			"none":
				kit.hint("You've none of that left.")
			"away":
				kit.hint("They've moved on.")
		return
	if event != "treated":
		return
	var me := Net.local_id()
	var by := String(p.get("by", ""))
	var to := String(p.get("to", ""))
	var key := String(p.get("key", ""))
	# whoever gave it holds it out
	var giver: Node2D = kit.player if by == me else (kit.presence.peer_avatar(by) if kit.presence != null else null)
	if giver != null:
		var hand := items.view_of(giver)
		if hand != null:
			hand.play("poke")
	if to == me:
		if by != me:
			kit.hint("%s has something for your companion." % _name(String(p.get("name", ""))))
			if kit.companion.is_met() and giver != null:
				kit.companion.glance_toward(giver.position)
		_scene = { "key": key, "phase": "wait", "t": 0.0 }
	else:
		if by == me:
			kit.hint("You give their companion a treat.")
		_others.append({ "to": to, "key": key, "t": 0.0, "view": null })


func update(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	if not _scene.is_empty():
		_step(delta)
	for o in _others.duplicate():
		_step_other(o, delta)


# Ours.
func _step(delta: float) -> void:
	var c := kit.companion
	var key := String(_scene["key"])
	var lap := _laps(key)
	_scene["t"] = float(_scene["t"]) + delta
	var t := float(_scene["t"])
	match String(_scene["phase"]):
		"wait":
			if c.is_met() and not c.on_an_order():
				var toward := kit.player.position - c.position
				if toward.length() < 12.0:
					toward = Vector2(16, 6)
				var spot := c.position + toward.normalized() * minf(toward.length() * 0.6, float(_cfg.get("set_out", 22.0)))
				var view := TreatView.make(key, lap)
				view.position = spot
				kit.scenery.add_child(view)
				c.glance_toward(spot)
				c.issue_command("visit", spot, { "arrive": 9.0, "dwell": _eat_s(key) + 0.8 })
				_scene = { "key": key, "phase": "go", "t": 0.0, "view": view, "spot": spot }
			elif t > float(_cfg.get("wait_s", 30.0)):
				_finish()      # it's had it on the way
		"go":
			if c.position.distance_to(_scene["spot"]) <= 16.0 or t > 4.0:
				_scene["phase"] = "eat"
				_scene["t"] = 0.0
				_scene["next"] = 0.0
		"eat":
			var view: TreatView = _scene["view"]
			view.eaten = t / _eat_s(key)
			if t >= float(_scene["next"]):
				_scene["next"] = t + 1.0
				c.show_act("sniff", 1.4)
				_sound("sip" if lap else "bite", c)
			# called away: it takes the rest along
			if t >= _eat_s(key) or c.pending_command() in ["come", "pet"]:
				view.eaten = 1.0
				view.leave(2.5 if lap else 0.3)
				_finish()


func _finish() -> void:
	var key := String(_scene.get("key", ""))
	var spot: Variant = _scene.get("spot")
	_scene = {}
	var c := kit.companion
	if not c.is_met():
		return
	var saved := _read()
	var day := kit.today()
	var a: Dictionary = _attrs_of(key)
	warmed = EffectRules.warmth(float(a.get("warm", 0.004)), float(a.get("taper", 0.5)), EffectRules.treats_today(saved, day))
	_write(EffectRules.treated(saved, day))
	c.warm_bond(warmed)
	c.note_moment("treat", spot)
	c.delight_at(kit.player.position)
	kit.hint("Your companion is delighted.")


# Somebody else's: their own screen moves it, so here the treat is just put by their companion while it eats.
func _step_other(o: Dictionary, delta: float) -> void:
	o["t"] = float(o["t"]) + delta
	var comp: CompanionView = kit.presence.peer_companion(String(o["to"])) if kit.presence != null else null
	if comp == null:
		_others.erase(o)
		if is_instance_valid(o["view"]):
			(o["view"] as TreatView).leave()
		return
	var t := float(o["t"])
	var eat := _eat_s(String(o["key"]))
	if o["view"] == null:
		if t >= 1.2:
			var view := TreatView.make(String(o["key"]), _laps(String(o["key"])))
			view.position = comp.position + comp.look_dir().normalized() * 14.0 + Vector2(0, 1)
			kit.scenery.add_child(view)
			o["view"] = view
		return
	(o["view"] as TreatView).eaten = (t - 1.2) / eat
	if t >= 1.2 + eat:
		(o["view"] as TreatView).leave(0.5)
		comp.delight_at(comp.position + comp.look_dir() * 20.0)
		_others.erase(o)


func _attrs_of(key: String) -> Dictionary:
	return _attrs.get(key, {})


# (a friend's treat may be one we've never held: the cream is the one that's lapped)
func _laps(key: String) -> bool:
	return bool(_attrs_of(key).get("lap", key.ends_with("cream")))


func _eat_s(key: String) -> float:
	return float(_attrs_of(key).get("eat_s", 3.4))


func _sound(kind: String, at: Node2D) -> void:
	if not ResourceLoader.exists(SOUND % kind):
		return
	var p := AudioStreamPlayer2D.new()
	p.stream = load(SOUND % kind)
	p.volume_db = -12.0 + Music.sound_offset_db()
	p.pitch_scale = 1.25
	p.max_distance = 420.0
	at.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _read() -> Dictionary:
	var all: Variant = JSON.parse_string(FileAccess.get_file_as_string(settings_path)) if FileAccess.file_exists(settings_path) else null
	var mine: Variant = (all as Dictionary).get("treats", {}) if all is Dictionary else {}
	return mine if mine is Dictionary else {}


# Load, change our own key, save: the other keys kept there are untouched.
func _write(treats: Dictionary) -> void:
	var all: Variant = JSON.parse_string(FileAccess.get_file_as_string(settings_path)) if FileAccess.file_exists(settings_path) else null
	var out: Dictionary = all if all is Dictionary else {}
	out["treats"] = treats
	var f := FileAccess.open(settings_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(out))


static func _name(n: String) -> String:
	return "Someone" if n == "" else n[0].to_upper() + n.substr(1)
