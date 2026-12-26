extends PlayItemDirector
## THE PICNIC BLANKET (server: Server.Items.Blanket). On open ground, Use spreads it just ahead of you, for everyone here:
## four places to sit (the usual Sit), and your companions rest beside you on it. It stays twenty minutes, until you fold
## it up, or until you leave. It won't go on water, on anything solid, by a way out or over another blanket.

const AHEAD := 34.0
const FOLD_R := 90.0

var _laid := {}              # owner -> { view, at, seats: [seat index] }
var _ways: Array = []        # ways out of this world
var _attrs: Dictionary = {}
var _count := 0
var _sat := 0.0              # s you've been sitting on a blanket
var _on_it := false          # we've had your companion hop on


func always() -> bool:
	return true


## Sat on any blanket, your companion comes and lies on it with you; get up and it does too.
func update(delta: float) -> void:
	var at: Variant = _sitting_on()
	var c := kit.companion
	if at == null:
		_sat = 0.0
		if _on_it:
			_on_it = false
			if c.is_perched():
				c.set_resting(false)
		return
	_sat += delta
	if _on_it or _sat < 0.6 or not c.is_met() or c.is_perched():
		return
	var spot: Vector2 = at + Vector2(0, 7)
	if c.position.distance_to(spot) < 90.0 and c.pending_command() == "" and (c.behavior() != "come" or c.position.distance_to(spot) < 45.0):
		c.perch(spot, 0.0)
		_on_it = true


## The middle of the blanket you're sitting on, or null.
func _sitting_on() -> Variant:
	if _laid.is_empty() or not kit.player.is_sitting():
		return null
	var seat := kit.player.seat_index()
	for m in _laid.values():
		if seat in (m["seats"] as Array):
			return m["at"]
	return null


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.item_event.connect(_on_event)
	Net.peer_left.connect(func(id: String) -> void: _take_up(id))


func configure(data: Dictionary) -> void:
	super(data)
	_ways = []
	var gate: Variant = data.get("gateway")
	for w in data.get("portals", []) + ([gate] if gate is Dictionary else []):
		var at: Variant = (w as Dictionary).get("position", (w as Dictionary).get("at"))
		if at != null:
			_ways.append(WorldData.to_vec2(at))


func set_held(item: Dictionary) -> void:
	if not item.is_empty():
		_attrs = item.get("attrs", {}) if item.get("attrs", {}) is Dictionary else {}


func size() -> Vector2:
	return Vector2(float(_attrs.get("width", 64)), float(_attrs.get("height", 44)))


## Folding yours comes first when you're by it; Sit and Stand up always win.
func steps_aside(_item: Dictionary) -> bool:
	return true


func ready_to(_item: Dictionary) -> Dictionary:
	if _by_mine():
		return { "ready": true, "verb": "Fold up" }
	var ok := blocked(spot()) == ""
	return { "ready": ok, "verb": "Spread" if ok else "Find open ground" }


func use(_item: Dictionary) -> void:
	if _by_mine():
		Net.send_item("blanket", "fold")
		return
	var at := spot()
	var why := blocked(at)
	if why != "":
		_say(why)
		return
	var view := items.held_view()
	if view != null:
		view.play("swing")
	Net.send_item("blanket", "spread", { "at": [roundf(at.x), roundf(at.y)] })


func _by_mine() -> bool:
	var m: Variant = _laid.get(Net.local_id())
	return m != null and kit.player.position.distance_to(m["at"]) < FOLD_R


## Where it would go: just ahead of you.
func spot() -> Vector2:
	return kit.player.position + kit.player.facing() * AHEAD


## Why a blanket can't lie at `at`, or "".
func blocked(at: Vector2) -> String:
	var half := size() * 0.5
	var water: FishingWater = kit.host.get("_fishing_dir").water() if kit.host != null else null
	var c := kit.companion
	# close enough together that not even a lamp post comes up through the middle of it
	for i in 7:
		for j in 5:
			var p := at + Vector2(lerpf(-half.x, half.x, i / 6.0), lerpf(-half.y, half.y, j / 4.0))
			if water != null and water.is_water(p):
				return "water"
			if Solids.resolve(p, 5.0, c.get("_solids"), c.get("_bounds"), float(c.get("_margin"))).distance_to(p) > 1.0:
				return "solid"
	for w in _ways:
		if at.distance_to(w) < 70.0:
			return "portal"
	for id in _laid:
		if id != Net.local_id() and PlayRules.blankets_overlap(at, _laid[id]["at"], size()):
			return "blanket"
	return ""


func _say(why: String) -> void:
	kit.hint({ "water": "Not on the water.", "solid": "Find some open ground for it.", "portal": "Leave the way out clear.",
		"blanket": "There's a blanket there already. Spread yours beside it.", "away": "Lay it a little nearer.",
		"not_here": "Not in here.", "none": "You haven't got a blanket." }.get(why, "It won't lie there."))


func _on_event(use_name: String, event: String, payload: Dictionary) -> void:
	if use_name != "blanket":
		return
	match event:
		"spread":
			var by := String(payload.get("by", ""))
			_lay(by, Vector2(float(payload.get("x", 0)), float(payload.get("y", 0))))
			if by == Net.local_id():
				kit.companion.glance_toward(_laid[by]["at"])
				kit.hint("There's room for four. Sit down whenever you like.")
		"blankets":
			for d in payload.get("blankets", []):
				_lay(String(d.get("by", "")), Vector2(float(d.get("x", 0)), float(d.get("y", 0))))
		"folded":
			_take_up(String(payload.get("by", "")))
		"refused":
			_say(String(payload.get("reason", "")))


func _lay(by: String, at: Vector2) -> void:
	_take_up(by)
	var view := Cloth.new()
	view.name = "Blanket"
	view.wide = size()
	view.hue = absi(hash(by)) % 4
	# Its node stands at its far edge, so everyone on it is drawn over it.
	view.position = at - Vector2(0, size().y * 0.5)
	view.set_meta("understory", true)
	kit.scenery.add_child(view)
	var seats: Array = []
	if kit.seats != null:
		var logic: SeatLogic = kit.seats.ensure_seats()
		var k := 0
		for s in PlayRules.blanket_seats(at, size()):
			_count += 1
			seats.append(logic.add({ "id": "blanket:%s:%d" % [by, _count],
				"at": [s["at"].x, s["at"].y], "face": [s["face"].x, s["face"].y], "off": [s["off"].x, s["off"].y] }))
			k += 1
	_laid[by] = { "view": view, "at": at, "seats": seats }


func _take_up(by: String) -> void:
	var m: Variant = _laid.get(by)
	if m == null:
		return
	_laid.erase(by)
	if kit.seats != null:
		for i in m["seats"]:
			var logic: SeatLogic = kit.seats.ensure_seats()
			if kit.player.seat_index() == i:
				kit.player.stand_up()
			logic.set_enabled(i, false)
	if is_instance_valid(m["view"]):
		(m["view"] as Node).queue_free()


## The cloth: gingham in one of four colours (by whose it is), with a fringe.
class Cloth extends Node2D:
	const HUES := [Color(0.82, 0.33, 0.29), Color(0.30, 0.55, 0.66), Color(0.78, 0.60, 0.24), Color(0.46, 0.56, 0.36)]
	var wide := Vector2(64, 44)
	var hue := 0

	func _draw() -> void:
		var c: Color = HUES[hue]
		var pale := c.lerp(Color(1, 0.97, 0.9), 0.6)
		var r := Rect2(Vector2(-wide.x * 0.5, 0), wide)
		draw_rect(r.grow(1.5).abs(), Color(0.15, 0.1, 0.1, 0.35))
		draw_rect(r, pale)
		var step := 8.0
		var nx := int(wide.x / step)
		var ny := int(wide.y / step)
		for i in nx:
			if i % 2 == 0:
				draw_rect(Rect2(r.position + Vector2(i * step, 0), Vector2(step, wide.y)), Color(c, 0.45))
		for j in ny:
			if j % 2 == 0:
				draw_rect(Rect2(r.position + Vector2(0, j * step), Vector2(wide.x, step)), Color(c, 0.45))
		draw_rect(r, c, false, 1.5)
		for i in int(wide.x / 4.0):
			var x := r.position.x + 2.0 + i * 4.0
			draw_line(Vector2(x, r.end.y), Vector2(x, r.end.y + 3.0), pale, 1.0)
			draw_line(Vector2(x, r.position.y), Vector2(x, r.position.y - 3.0), pale, 1.0)
