extends WorldKitDirector
## THIMBLEWICK's own director: LIVING IN THE GARDEN (docs/worlds/thimblewick.md). The garden belongs to a house you
## never see, and you are the size of a beetle in it. Its everyday things keep arriving, giant: something drops over the
## fence, the tea in the forgotten cup goes on being stirred, the gardener comes round with the watering can, the
## dandelions go to seed. Four pieces, from the spec's `thimblewick` block over the pure TwGarden (scripts/world,
## tested), with a server hook (Server.Worlds.Thimblewick) for what it must decide:
##
##   * OVER THE FENCE (`lost`): each UTC day something from the house (a sequin, a needle, a doll's teacup, ...) has
##     come over the fence by one of the four ordinary gaps. Only a rabbit-shaped companion can fetch it: the secret's
##     own trip (FetchDirector), whose finds at today's gap are swapped for today's thing until it's yours. It comes back
##     carried like any find and is set at your feet; take it (the server pays 3 coins and the thing, once a day). Your
##     companion's nose goes as you come near the gap.
##   * THE TEASPOON AND THE LEAVES (`tea`): the spoon on the saucer is the kit's lamp state, so one person's stir is
##     everyone's and wears off for everyone. Stirred, the tea goes round, slowing; then the leaves settle into a
##     picture of today's thing, nudged toward today's gap, and hold it, and drift loose again. Sit on the saucer's edge
##     to read them. Worked out on every screen from the spoon's shared state, so nothing new is sent.
##   * THE WATERING (`shower`): every ten minutes on the shared clock the gardener waters one bed: the can's shadow,
##     forty seconds of great drops, then drips off every leaf. Under a clover leaf you keep dry, and anyone else there
##     with you. Your companion runs to you, and shakes itself off after. Nothing is sent: it is the clock.
##   * WISHES (`wishes`): dandelion clocks lie under the dandelions (kit pickups). With one, Use says Blow: the server
##     takes it and tells the whole garden, and everyone sees your seeds lift and sail away downwind.
##
## Drawing: one node for the leaves (on the flat layer, over the tea), one for the rain and one for the seeds (over the
## scenery). Each redraws only while what it draws moves and is near the view. Per frame: a timer; the real looks run
## every 0.1 to 0.5 s.

const LOOK_STEP := 0.25
const CLOCK_STEP := 0.1
const DAY_CHECK := 20.0
const VIEW_HALF := Vector2(380, 230)     # a little more than half the view, in world px
const LEAF := Color(0.13, 0.11, 0.04)
const LEAF_LIT := Color(0.40, 0.36, 0.16)
const FROTH := Color(0.93, 0.80, 0.56, 0.42)

## The shared clock's ms, when a test holds it still (-1: the real one).
var now_override := -1
## How a message reaches the garden's hook (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)


## The tea leaves floating in the cup.
class Leaves extends Node2D:
	var pts: Array = []
	var rot := 0.0

	func _draw() -> void:
		# a pale ring of tea-froth round each leaf first, so they read against the tea's dark bands
		for p in pts:
			draw_circle(p, 4.6, FROTH)
		for i in pts.size():
			var p: Vector2 = pts[i]
			var a := rot + float(i) * 1.9
			var d := Vector2(cos(a), sin(a))
			var n := Vector2(-d.y, d.x)
			draw_colored_polygon(PackedVector2Array([p - d * 3.6, p + n * 1.6, p + d * 3.6, p - n * 1.6]), LEAF)
			draw_rect(Rect2((p - n * 0.6).floor(), Vector2(1, 1)), LEAF_LIT)


## The watering: the can's shadow, the great drops and their splashes, drips off the clover leaves.
class Rain extends Node2D:
	var shadow := -1.0           # 0..1 across the bed while the can passes over; < 0 none
	var bed := Rect2()
	var drops: Array = []        # [{ pos, h, splash }]
	var drips: Array = []        # [{ pos, h, splash }]
	var wet_at := Vector2.INF    # splashes round your feet while you're out in it
	var t := 0.0

	func _draw() -> void:
		if shadow >= 0.0:
			var c := Vector2(bed.position.x + bed.size.x * shadow, bed.get_center().y)
			for k in 5:
				var r := 200.0 - float(k) * 34.0
				_ell(c, r, r * 0.45, Color(0.10, 0.12, 0.06, 0.05 + 0.02 * float(k)))
		for d in drops:
			var p: Vector2 = d["pos"]
			var h := float(d["h"])
			if h > 0.0:
				var top := p - Vector2(0, h * 140.0 + 10.0)
				draw_line(top, top + Vector2(0, 9), Color(0.74, 0.86, 0.96, 0.75), 2.0)
				draw_rect(Rect2(top.floor() + Vector2(-1, 0), Vector2(1, 3)), Color(1, 1, 1, 0.8))
				draw_circle(p, 1.4, Color(0.10, 0.16, 0.10, 0.18 * (1.0 - h)))
			else:
				_splash(p, float(d["splash"]))
		for d in drips:
			var p2: Vector2 = d["pos"]
			var h2 := float(d["h"])
			if h2 > 0.0:
				draw_circle(p2 - Vector2(0, h2 * 36.0), 1.3, Color(0.80, 0.90, 1.0, 0.85))
			else:
				_splash(p2, float(d["splash"]) * 0.6)
		if wet_at != Vector2.INF:
			for k in 3:
				var u := fposmod(t * 1.7 + float(k) * 0.33, 1.0)
				var off := Vector2(sin(float(k) * 2.1 + floor(t * 1.7)) * 9.0, cos(float(k) * 1.3) * 3.0)
				_ell(wet_at + off, 2.0 + u * 7.0, 1.0 + u * 3.0, Color(0.86, 0.94, 1.0, 0.55 * (1.0 - u)), false)

	func _splash(p: Vector2, s: float) -> void:
		if s <= 0.0 or s >= 1.0:
			return
		_ell(p, 2.0 + s * 9.0, 1.0 + s * 3.6, Color(0.86, 0.94, 1.0, 0.7 * (1.0 - s)), false)
		for k in 3:
			var a := -PI * (0.25 + 0.25 * float(k))
			draw_rect(Rect2((p + Vector2(cos(a), sin(a)) * (3.0 + s * 8.0) - Vector2(0, s * 4.0)).floor(), Vector2(1, 1)), Color(0.9, 0.96, 1.0, 1.0 - s))

	func _ell(c: Vector2, rx: float, ry: float, col: Color, filled := true) -> void:
		var pts := PackedVector2Array()
		for i in 18:
			var a := float(i) / 18.0 * TAU
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		if filled:
			draw_colored_polygon(pts, col)
		else:
			pts.append(pts[0])
			draw_polyline(pts, col, 1.0)


## Dandelion seeds sailing off, each a little white star on a stalk over its faint shadow.
class Seeds extends Node2D:
	var seeds: Array = []        # [{ pos, lift, alpha }]

	func _draw() -> void:
		for s in seeds:
			var a := float(s["alpha"])
			if a <= 0.0:
				continue
			var p: Vector2 = s["pos"]
			var q := (p - Vector2(0, float(s["lift"]))).floor()
			draw_rect(Rect2(p.floor(), Vector2(2, 1)), Color(0.1, 0.12, 0.06, 0.15 * a))
			draw_line(q, q + Vector2(0, 4), Color(0.62, 0.56, 0.40, a), 1.0)
			for k in 6:
				var ang := float(k) / 6.0 * TAU - PI * 0.5
				draw_line(q, q + Vector2(cos(ang), sin(ang) * 0.7) * 3.0, Color(1, 1, 1, 0.9 * a), 1.0)


# the spec
var _lost: Dictionary = {}
var _tea: Dictionary = {}
var _shower: Dictionary = {}
var _wishes: Dictionary = {}
var _gap_mouths: Dictionary = {}     # gap id -> Vector2
var _things: Dictionary = {}         # key -> thing dict
var _tea_seats: Dictionary = {}      # seat index -> true
var _clovers: Array = []             # [Vector2] clover feet
var _dew_props: Array = []           # [{ index, pos }]
var _beds: Array = []                # [{ name, rect: Array, r: Rect2 }]

# the scene
var _leaves: Leaves
var _rain: Rain
var _seeds: Seeds
var _fetch: Object = null            # FetchDirector (found once the secret has set it up)
var _lost_sprite: Sprite2D
var _lost_entry: Dictionary = {}

# state
var _time := 0.0
var _look_acc := LOOK_STEP
var _clock_acc := CLOCK_STEP
var _day_acc := DAY_CHECK
var _day := -2147483648
var _today: Dictionary = {}          # TwGarden.lost_today
var _given_day := -1
var _armed_gap := -1                 # the fetch trip's gap index whose finds are today's thing
var _orig_finds: Array = []
var _said := {}
var _notice_cd := 0.0
var _stir_until := -1                # Time.get_ticks_msec() when the spoon's stir wears off; -1 not stirred
var _tea_now: Dictionary = { "angle": 0.0, "settle": 0.0 }
var _homes: Array = []
var _picture: Array = []
var _pic_center := Vector2.ZERO
var _leaf_acc := 0.0
var _read_for := -1                  # the stir we've read already (its _stir_until)
var _shower_now: Dictionary = {}
var _was_in_rain := false
var _wet_t := 0.0
var _clocks := 0
var _puffs: Array = []               # [{ origin, t, mine }]
var _blown := 0
var _dewed := -1                     # the watering whose dewdrops have glinted


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)
	Net.inventory_received.connect(_on_inventory)
	Net.lamp_lit.connect(_on_lamp_lit)
	Net.lamps_received.connect(_on_lamps)
	if Net.has_inventory():
		_on_inventory(Net.inventory())


func configure(data: Dictionary) -> void:
	var cfg: Dictionary = data.get("thimblewick", {})
	_lost = cfg.get("lost", {})
	_tea = cfg.get("tea", {})
	_shower = cfg.get("shower", {})
	_wishes = cfg.get("wishes", {})
	if cfg.is_empty():
		return
	for g in ((data.get("secret", {}) as Dictionary).get("reveal", {}) as Dictionary).get("gaps", []):
		_gap_mouths[String(g["id"])] = WorldData.to_vec2(g["mouth"])
	for t in _lost.get("things", []):
		_things[String(t["key"])] = t
	if PlayerView.seats != null:
		for id in _tea.get("seats", []):
			var i := PlayerView.seats.index_of(String(id))
			if i >= 0:
				_tea_seats[i] = true
	var fence_y := -700.0
	for t in data.get("trees", []):
		if String(t[2]) == "clover" and float(t[1]) > fence_y:
			_clovers.append(Vector2(float(t[0]), float(t[1])))
	var props: Array = data.get("props", [])
	for i in props.size():
		if String(props[i].get("type", "")) == "dewdrop":
			_dew_props.append({ "index": i, "pos": WorldData.to_vec2(props[i]["position"]) })
	for b in _shower.get("beds", []):
		var r: Array = b["rect"]
		_beds.append({ "name": String(b.get("name", "")), "rect": r, "r": Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])) })
	_homes = TwGarden.leaf_homes(int(_tea.get("leaves", 30)))
	if kit.world_art != null:
		_leaves = Leaves.new()
		_leaves.name = "TwLeaves"
		kit.world_art.add_child(_leaves)
	if kit.scenery != null:
		_rain = Rain.new()
		_rain.name = "TwRain"
		_rain.z_index = 40
		_rain.visible = false
		kit.scenery.add_child(_rain)
		_seeds = Seeds.new()
		_seeds.name = "TwSeeds"
		_seeds.z_index = 41
		kit.scenery.add_child(_seeds)
	_on_lamps(Net.lamps_lit())


# ------------------------------------------------------------------------------------------- per frame
func update(delta: float) -> void:
	if delta <= 0.0 or (_lost.is_empty() and _tea.is_empty()):
		return
	_time += delta
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_day_acc = 0.0
		_check_day()
	_look_acc += delta
	if _look_acc >= LOOK_STEP:
		_look_acc = 0.0
		_find_fetch()
		_look_lost()
		_look_tea()
	_clock_acc += delta
	if _clock_acc >= CLOCK_STEP:
		_update_shower(_clock_acc)
		_clock_acc = 0.0
	_update_leaves(delta)
	_update_rain(delta)
	_update_seeds(delta)


func _check_day() -> void:
	var day := kit.today()
	if day != _day:
		_check_day_for(day)


## Force a day (tests).
func set_day(day: int) -> void:
	_given_day = -1
	_day_acc = 0.0
	_check_day_for(day)


func _check_day_for(day: int) -> void:
	_disarm()
	_clear_lying()
	_day = day
	_today = TwGarden.lost_today(day, _lost)
	var thing: Dictionary = _things.get(String(_today.get("key", "")), {})
	_picture = _picture_points(thing.get("picture", []))
	var mouth: Vector2 = _gap_mouths.get(String(_today.get("gap", "")), Vector2.ZERO)
	_pic_center = TwGarden.picture_center(WorldData.to_vec2(_tea.get("center", [0, 150])), mouth, float(_tea.get("offset", 26.0)))


static func _picture_points(rows: Array) -> Array:
	var pts: Array = []
	var h := rows.size()
	var w := 0
	for r in rows:
		w = maxi(w, String(r).length())
	for j in h:
		var row := String(rows[j])
		for i in row.length():
			if row[i] == "#":
				pts.append([float(i) - float(w - 1) / 2.0, float(j) - float(h - 1) / 2.0])
	return pts


# -------------------------------------------------------------------------------------------- over the fence
func _find_fetch() -> void:
	if _fetch != null and is_instance_valid(_fetch):
		_arm()
		return
	_fetch = null
	if kit.host == null:
		return
	var f := kit.host.find_child("FetchDirector", true, false)
	if f != null and f.has_signal("world_find_dropped"):
		_fetch = f
		f.connect("world_find_dropped", _on_find_dropped)
		var keep: Dictionary = f.get("kept_items")
		for key in _things:
			keep[key] = true
		_arm()


## Today's thing waits at today's gap: the trip there brings it (at any bond), until it's been taken.
func _arm() -> void:
	if _fetch == null or _today.is_empty() or _armed_gap >= 0 or _given_day == _day or not _lost_entry.is_empty():
		return
	var trip: Variant = _fetch.call("trip")
	if trip == null:
		return
	var gaps: Array = (trip as FetchTrip).gaps()
	for i in gaps.size():
		if String(gaps[i]["id"]) == String(_today["gap"]):
			if (trip as FetchTrip).is_busy() and (trip as FetchTrip).current_gap() == i:
				return   # not mid-trip
			_armed_gap = i
			_orig_finds = gaps[i]["finds"]
			gaps[i]["finds"] = [{ "item": String(_today["key"]), "min_bond": 0.0 }]
			return


func _disarm() -> void:
	if _armed_gap < 0 or _fetch == null or not is_instance_valid(_fetch):
		_armed_gap = -1
		return
	var trip: Variant = _fetch.call("trip")
	if trip != null:
		var gaps: Array = (trip as FetchTrip).gaps()
		if _armed_gap < gaps.size():
			gaps[_armed_gap]["finds"] = _orig_finds
	_armed_gap = -1


## Whether today's thing is waiting behind the fence (tests).
func lost_armed() -> bool:
	return _armed_gap >= 0


func today_lost() -> Dictionary:
	return _today


func lost_entry() -> Dictionary:
	return _lost_entry


func _look_lost() -> void:
	if _today.is_empty() or _given_day == _day or not kit.companion.is_met() or not _lost_entry.is_empty():
		return
	var mouth: Vector2 = _gap_mouths.get(String(_today["gap"]), Vector2.INF)
	var d := kit.player.position.distance_to(mouth)
	var lines: Dictionary = _lost.get("lines", {})
	_notice_cd = maxf(0.0, _notice_cd - LOOK_STEP)
	if d < float(_lost.get("notice", 520.0)):
		_say_once("lost_near", String(lines.get("near", "")))
		if _notice_cd <= 0.0 and (_fetch == null or not bool(_fetch.call("is_busy"))):
			_notice_cd = 14.0
			kit.companion.glance_toward(mouth)
	elif kit.player.position.y < -400.0 and d < 1400.0:
		_say_once("lost_far", String(lines.get("near_far", "")))


func _on_find_dropped(item_id: String, pos: Vector2, _gap: String) -> void:
	_disarm()
	if _today.is_empty() or item_id != String(_today["key"]) or _given_day == _day:
		return
	lay_lost(pos)


## Today's thing set down at `pos` (where the companion dropped it): a sprite and a "Take" on the examine list.
func lay_lost(pos: Vector2) -> void:
	_clear_lying()
	var key := String(_today.get("key", ""))
	var thing: Dictionary = _things.get(key, {})
	var tex := ItemIcon.item_texture(key)
	_lost_sprite = Sprite2D.new()
	_lost_sprite.name = "TwLost"
	_lost_sprite.texture = tex
	_lost_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_lost_sprite.scale = Vector2(1.5, 1.5)
	if tex != null:
		_lost_sprite.offset = Vector2(0, -tex.get_height() * 0.5)
	_lost_sprite.position = pos
	if kit.scenery != null:
		kit.scenery.add_child(_lost_sprite)
	_lost_entry = {
		"pos": pos, "label": String(thing.get("label", "something from the house")), "id": "tw_lost",
		"tags": ["small", "made", "found"], "kind": "prop", "render_index": -1, "lore": String(thing.get("lore", "")),
		"affordances": {}, "form_effects": {}, "flare": false, "prompt": "Take", "tw_lost": true,
		"reach": float(_lost.get("take_reach", 60.0)),
	}
	kit.interactables.append(_lost_entry)
	kit.invalidate_nearest()
	kit.hint(String(thing.get("drop", "")))


func _clear_lying() -> void:
	if not _lost_entry.is_empty():
		_lost_entry["_taken"] = true
		_lost_entry = {}
		kit.invalidate_nearest()
	if _lost_sprite != null and is_instance_valid(_lost_sprite):
		_lost_sprite.queue_free()
	_lost_sprite = null


func take_lost() -> void:
	if _lost_entry.is_empty():
		return
	if kit.player.position.distance_to(_lost_entry["pos"]) > float(_lost.get("take_reach", 60.0)) + 12.0:
		kit.hint(String((_lost.get("lines", {}) as Dictionary).get("far", "")))
		return
	send_world.call("lost_take", {})


# ------------------------------------------------------------------------------- the teaspoon and the leaves
func _on_lamp_lit(id: String, left_ms: int, by: String) -> void:
	if id != String(_tea.get("spoon", "")):
		return
	_stir_until = Time.get_ticks_msec() + left_ms
	var c := WorldData.to_vec2(_tea.get("center", [0, 150]))
	if kit.player.position.distance_to(c) < float(_tea.get("watch", 240.0)) and kit.companion.is_met():
		kit.companion.glance_toward(c)
		if by == Net.local_id():
			_say_once("tea_companion", String((_tea.get("lines", {}) as Dictionary).get("companion", "")))


func _on_lamps(lit: Array) -> void:
	var spoon := String(_tea.get("spoon", ""))
	for l in lit:
		if String((l as Dictionary).get("id", "")) == spoon:
			_stir_until = Time.get_ticks_msec() + int(l.get("left_ms", 0))


## Stir as if the server said so (tests): `ago` seconds have passed since.
func stirred(ago: float) -> void:
	var warm := float(_tea.get("warm_seconds", 150))
	_stir_until = Time.get_ticks_msec() + int((warm - ago) * 1000.0)


func since_stir() -> float:
	if _stir_until < 0:
		return -1.0
	var left := float(_stir_until - Time.get_ticks_msec()) / 1000.0
	if left <= 0.0:
		return -1.0
	return float(_tea.get("warm_seconds", 150)) - left


func tea_now() -> Dictionary:
	return _tea_now


func leaves() -> Array:
	return _leaves.pts if _leaves != null else []


func _look_tea() -> void:
	if _tea.is_empty():
		return
	var c := WorldData.to_vec2(_tea.get("center", [0, 150]))
	var lines: Dictionary = _tea.get("lines", {})
	var settle := float(_tea_now.get("settle", 0.0))
	var sitting := _tea_seats.has(kit.player.seat_index())
	if sitting:
		if settle >= 0.85 and _read_for != _stir_until:
			_read_for = _stir_until
			read_leaves()
		elif settle < 0.05:
			_say_once("tea_loose", String(lines.get("loose", "")))
	elif settle > 0.3 and kit.player.position.distance_to(c) < 260.0:
		_say_once("tea_settling", String(lines.get("settling", "")))


## Read the leaves aloud (sat on the saucer's edge, once they've settled).
func read_leaves() -> void:
	if _today.is_empty():
		return
	var lines: Dictionary = _tea.get("lines", {})
	var thing: Dictionary = _things.get(String(_today["key"]), {})
	var where := String((_lost.get("gap_names", {}) as Dictionary).get(String(_today["gap"]), "the fence"))
	var key := "read" if not _said.has("tea_read") else "read_again"
	_said["tea_read"] = true
	var text := String(lines.get(key, "%s, toward %s."))
	var label := String(thing.get("label", "something"))
	if key == "read_again":
		label = label.substr(0, 1).to_upper() + label.substr(1)
	kit.hint(text % [label, where])
	if kit.companion.is_met():
		kit.companion.glance_toward(_pic_center)


func _update_leaves(delta: float) -> void:
	if _leaves == null or _homes.is_empty():
		return
	var c := WorldData.to_vec2(_tea.get("center", [0, 150]))
	if kit.player.position.distance_to(c) > 560.0:
		return
	var since := since_stir()
	_tea_now = TwGarden.tea_state(since, _tea)
	_leaf_acc += delta
	var moving := since >= 0.0
	if _leaf_acc < (1.0 / 15.0 if moving else 0.25) and not _leaves.pts.is_empty():
		return
	_leaf_acc = 0.0
	_leaves.pts = TwGarden.leaf_positions(_homes, _picture, _time, float(_tea_now["angle"]), float(_tea_now["settle"]), c,
		float(_tea.get("radius", 86.0)), _pic_center, float(_tea.get("cell", 8.0)))
	_leaves.rot = float(_tea_now["angle"]) * 0.6 + _time * 0.02
	_leaves.queue_redraw()


# -------------------------------------------------------------------------------------------------- the watering
func shower_now() -> Dictionary:
	return _shower_now


func _view_rect() -> Rect2:
	return Rect2(kit.player.position - VIEW_HALF, VIEW_HALF * 2.0)


func _update_shower(step: float) -> void:
	if _shower.is_empty() or _beds.is_empty():
		return
	_shower_now = TwGarden.shower_at(now_override if now_override >= 0 else kit.now_ms(), _shower)
	var phase := String(_shower_now["phase"])
	var bi := int(_shower_now["bed"])
	var lines: Dictionary = _shower.get("lines", {})
	var in_bed := false
	if bi >= 0 and phase != "dry":
		in_bed = (_beds[bi]["r"] as Rect2).has_point(kit.player.position)
	var cycle := int(_shower_now["cycle"])
	if not in_bed:
		if _was_in_rain and phase == "drip":
			_after_rain(cycle)
		_was_in_rain = false
		return
	match phase:
		"shadow":
			_say_cycle("shadow", cycle, String(lines.get("shadow", "")))
		"rain":
			var under := TwGarden.sheltered(kit.player.position, _clovers, float(_shower.get("shelter", 22.0)))
			if under:
				_wet_t = 0.0
				if _friend_under():
					_say_cycle("together", cycle, String(lines.get("together", "")))
				else:
					_say_cycle("shelter", cycle, String(lines.get("shelter", "")))
			else:
				_say_cycle("rain", cycle, String(lines.get("rain", "")))
				_wet_t += step
				if _wet_t > 8.0:
					_say_cycle("wet", cycle, String(lines.get("wet", "")))
			if not _was_in_rain and kit.companion.is_met() and (_fetch == null or not bool(_fetch.call("is_busy"))):
				kit.companion.issue_command("come")   # it runs to you, out of the wet
			_was_in_rain = true
		"drip":
			if _was_in_rain:
				_after_rain(cycle)
			_was_in_rain = false


func _after_rain(cycle: int) -> void:
	_was_in_rain = false
	var lines: Dictionary = _shower.get("lines", {})
	_say_cycle("after", cycle, String(lines.get("after", "")))
	if kit.companion.is_met():
		kit.companion.delight_at(kit.player.position)
		_say_once("companion_shake", String(lines.get("companion_shake", "")))


func is_sheltered() -> bool:
	return TwGarden.sheltered(kit.player.position, _clovers, float(_shower.get("shelter", 22.0)))


func _friend_under() -> bool:
	if kit.presence == null:
		return false
	for a in kit.presence.remote_actors():
		if a is PlayerView and is_instance_valid(a) and (a as Node2D).position.distance_to(kit.player.position) < 34.0:
			return true
	return false


func _update_rain(delta: float) -> void:
	if _rain == null:
		return
	var phase := String(_shower_now.get("phase", "dry"))
	var bi := int(_shower_now.get("bed", -1))
	if phase == "dry" or bi < 0:
		if _rain.visible:
			_rain.visible = false
			_dewed = -1
		return
	var bed: Rect2 = _beds[bi]["r"]
	var view := _view_rect()
	if not bed.intersects(view):
		_rain.visible = false
		return
	_rain.visible = true
	_rain.t += delta
	var t := float(_shower_now["t"]) + _clock_acc
	var shadow_s := maxf(0.1, float(_shower.get("shadow_s", 7.0)))
	_rain.bed = bed
	_rain.shadow = clampf(t / shadow_s, 0.0, 1.0) if phase == "shadow" else -1.0
	var area := bed.intersection(view)
	var rect := [area.position.x, area.position.y, area.size.x, area.size.y]
	var fall := float(_shower.get("fall", 0.55))
	_rain.drops = []
	_rain.drips = []
	_rain.wet_at = Vector2.INF
	if phase == "rain":
		var n := int(float(_shower.get("drops", 90)) * clampf(area.get_area() / (VIEW_HALF.x * VIEW_HALF.y * 4.0), 0.1, 1.0))
		var fade := clampf(t / 3.0, 0.0, 1.0) * clampf((float(_shower.get("rain_s", 40.0)) - t) / 3.0, 0.0, 1.0)
		n = int(float(n) * fade)
		for i in n:
			_rain.drops.append(TwGarden.drop_at(i, t, rect, fall))
		if bed.has_point(kit.player.position) and not is_sheltered():
			_rain.wet_at = kit.player.position + Vector2(0, 4)
	elif phase == "drip":
		var k := 0
		var thin := clampf(1.0 - t / maxf(1.0, float(_shower.get("drip_s", 30.0))), 0.0, 1.0)
		for c in _clovers:
			if not area.has_point(c):
				continue
			for j in 2:
				var d := TwGarden.drop_at(k * 2 + j, t * (0.6 + 0.2 * float(j)), [c.x - 14.0, c.y - 2.0, 28.0, 4.0], 1.0)
				if fmod(float(k * 7 + j * 3), 10.0) < thin * 10.0:
					_rain.drips.append(d)
			k += 1
		_sparkle_dew(bed)
	_rain.queue_redraw()


## Once a watering, the dewdrops in the watered bed (near you) glint.
func _sparkle_dew(bed: Rect2) -> void:
	var cycle := int(_shower_now.get("cycle", -1))
	if _dewed == cycle or kit.world_art == null:
		return
	_dewed = cycle
	for d in _dew_props:
		if bed.has_point(d["pos"]):
			kit.world_art.pulse_interactable(int(d["index"]))


# ------------------------------------------------------------------------------------------------------ wishes
func _on_inventory(items: Array) -> void:
	var key := String(_wishes.get("item", "tw_clock"))
	var n := 0
	for it in items:
		if String((it as Dictionary).get("key", "")) == key:
			n += int(it.get("quantity", 0))
	_clocks = n


func clocks() -> int:
	return _clocks


func blow() -> void:
	if _clocks <= 0:
		kit.hint(String((_wishes.get("lines", {}) as Dictionary).get("need", "")))
		return
	send_world.call("blow", {})


## A clock blown at `origin` (anyone's: the server's word).
func start_puff(by: String, origin: Vector2) -> void:
	var mine := by == Net.local_id()
	_puffs.append({ "origin": origin, "t": 0.0, "mine": mine })
	var lines: Dictionary = _wishes.get("lines", {})
	if mine:
		_blown += 1
		if _blown == 1:
			kit.hint(String(lines.get("first", "")))
		else:
			var again: Array = lines.get("again", [])
			if not again.is_empty():
				kit.hint(String(again[_blown % again.size()]))
		if _blown == 2 and kit.companion.is_met():
			kit.hint(String(lines.get("companion", "")))
	elif kit.player.position.distance_to(origin) < 420.0:
		_say_once("wish_friend", String(lines.get("friend", "")))
	if kit.companion.is_met() and kit.companion.position.distance_to(origin) < 260.0:
		var wind := WorldData.to_vec2(_wishes.get("wind", [1.0, -0.3])).normalized()
		kit.companion.delight_at(origin + wind * 70.0)


func puffs() -> Array:
	return _puffs


func _update_seeds(delta: float) -> void:
	if _seeds == null:
		return
	if _puffs.is_empty():
		if not _seeds.seeds.is_empty():
			_seeds.seeds = []
			_seeds.queue_redraw()
		return
	var drift := float(_wishes.get("drift_s", 16.0))
	var n := int(_wishes.get("seeds", 22))
	var view := _view_rect().grow(200.0)
	var out: Array = []
	var alive: Array = []
	for p in _puffs:
		p["t"] = float(p["t"]) + delta
		if float(p["t"]) >= drift:
			continue
		alive.append(p)
		if not view.has_point(p["origin"]):
			continue
		for i in n:
			out.append(TwGarden.seed_at(p["origin"], i, float(p["t"]), _wishes))
	_puffs = alive
	_seeds.seeds = out
	_seeds.queue_redraw()


# --------------------------------------------------------------------------------------------- the kit seam
func on_entry(entry: Dictionary) -> bool:
	if entry.has("tw_lost"):
		take_lost()
		return true
	return false


func place_action() -> Dictionary:
	if kit.player.is_sitting():
		return {}
	if not _lost_entry.is_empty() and kit.player.position.distance_to(_lost_entry["pos"]) <= float(_lost.get("take_reach", 60.0)):
		return { "verb": "Take", "icon": String(_today.get("key", "coin")), "rank": 2 }
	if _clocks > 0:
		return { "verb": "Blow", "icon": String(_wishes.get("item", "tw_clock")), "rank": 0 }
	return {}


func place_use() -> void:
	if not _lost_entry.is_empty() and kit.player.position.distance_to(_lost_entry["pos"]) <= float(_lost.get("take_reach", 60.0)):
		take_lost()
	elif _clocks > 0:
		blow()


func _on_world_event(event: String, payload: Dictionary) -> void:
	var lines: Dictionary = _lost.get("lines", {})
	match event:
		"lost_state":
			if bool(payload.get("given", false)):
				_given_day = int(payload.get("day", kit.today()))
				_disarm()
				_clear_lying()
		"lost_ok":
			kit.wallet(int(payload.get("balance", 0)))
			_given_day = _today_day()
			_disarm()
			var at: Vector2 = _lost_entry.get("pos", kit.player.position)
			_clear_lying()
			var t := String(lines.get("given", ""))
			kit.hint(t % int(payload.get("coins", 0)) if t.contains("%d") else t)
			kit.companion.notify_interaction(at, String(payload.get("item", "")), ["made", "found"])
		"lost_refused":
			match String(payload.get("reason", "")):
				"given":
					_given_day = _today_day()
					_disarm()
					_clear_lying()
					kit.hint(String(lines.get("already", "")))
				"away":
					kit.hint(String(lines.get("far", "")))
		"blown":
			start_puff(String(payload.get("by", "")), Vector2(float(payload.get("x", 0.0)), float(payload.get("y", 0.0))))
		"blow_refused":
			if String(payload.get("reason", "")) == "no_clock":
				_clocks = 0
				kit.hint(String((_wishes.get("lines", {}) as Dictionary).get("need", "")))


# ------------------------------------------------------------------------------------------------- small bits
func _today_day() -> int:
	return _day if _day != -2147483648 else kit.today()



func _say_once(key: String, line: String) -> void:
	if _said.has(key) or line == "":
		return
	_said[key] = true
	kit.hint(line)


## A line once per watering (cycle).
func _say_cycle(key: String, cycle: int, line: String) -> void:
	var k := "%s:%d" % [key, cycle]
	if _said.has(k) or line == "":
		return
	_said[k] = true
	kit.hint(line)
