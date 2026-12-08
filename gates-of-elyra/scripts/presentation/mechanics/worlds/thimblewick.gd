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
##   * THE PICNIC (`picnic`): a handkerchief on Teacup Green with a picnic on it at your size, four places round it
##     (the kit's seats). Sat there you hold a doll's teacup and your companion settles beside you and watches the ants
##     carry the crumbs off (a line of them always, another for each more of you). When somebody sits down with you,
##     you both lift your cups; a while together and the leaves in your cups make one picture between you, the same
##     on both screens (TwGarden.picnic_reading). All from who is drawn sat there: nothing is sent.
##   * SOUNDS (`sounds`): the garden's own small sounds (gen_thimblewick_sounds.py), each played once, positionally,
##     at the Sound slider's level, only on what every screen already knows: the spoon on the china when anyone
##     stirs, the watering's drops (on a clover leaf over you if you shelter), a wish's seeds, your companion in the
##     fence's long grass, a bee going over, cups clinking at the picnic, and the house's far-off everyday sounds
##     (TwGarden.house_at: the shared clock, so everyone in the garden hears the same door shut).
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


## The long grass behind the fence: one quad, its blades worked out by a shader (assets/tw_long_grass.gdshader).
class LongGrass extends Node2D:
	var rect := Rect2()
	var reach := 40.0            # the tallest blade: the quad reaches this far above the back row

	func _draw() -> void:
		draw_rect(Rect2(rect.position - Vector2(4, reach + 4), rect.size + Vector2(8, reach + 6)), Color.WHITE)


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


## A doll's teacup of cordial in a picnicker's hands (a child of their avatar, so it moves and sorts with them).
## Redrawn only while it's being lifted.
class Cup extends Node2D:
	const LAP := Vector2(5, -3)
	const LIPS := Vector2(3, -10)
	const UP := Vector2(7, -15)      # facing away: held up beside the head, so the lift still shows
	var china := Color(0.97, 0.95, 0.96)
	var band := Color(0.94, 0.56, 0.70)
	var drink := Color(0.92, 0.84, 0.46)
	var face := Vector2(0, 1)
	var lift := 0.0                  # 0 in the lap .. 1 raised
	var _t := -1.0
	var _len := 1.6

	func raise(seconds: float) -> void:
		_t = 0.0
		_len = maxf(0.4, seconds)
		set_process(true)

	func is_raised() -> bool:
		return _t >= 0.0

	func _ready() -> void:
		set_process(false)

	func _process(delta: float) -> void:
		_t += delta
		if _t >= _len:
			_t = -1.0
			lift = 0.0
			set_process(false)
		else:
			lift = sin(PI * clampf(_t / _len, 0.0, 1.0))
		queue_redraw()

	func _draw() -> void:
		var side := -1.0 if face.x < -0.3 else 1.0
		var away := face.y < -0.5
		if away and lift <= 0.05:
			return                   # in their lap, behind them
		var to := UP if away else LIPS
		var at := LAP.lerp(to, lift)
		var p := Vector2(at.x * side, at.y).floor()
		draw_rect(Rect2(p + Vector2(-2, 0), Vector2(4, 3)), china)
		draw_rect(Rect2(p + Vector2(-2, 1), Vector2(4, 1)), band)
		draw_rect(Rect2(p + Vector2(-1, 0), Vector2(2, 1)), drink)
		draw_rect(Rect2(p + Vector2(2 * side if side > 0 else -3, 1), Vector2(1, 1)), china)
		draw_rect(Rect2(p + Vector2(-1, 3), Vector2(2, 1)), Color(china.r * 0.8, china.g * 0.8, china.b * 0.85))


## The ants carrying crumbs off the handkerchief: tiny dark bodies, a pale crumb held over the ones going home.
class Ants extends Node2D:
	var ants: Array = []         # [{ pos, carrying, dir }]

	func _draw() -> void:
		for a in ants:
			var p: Vector2 = (a["pos"] as Vector2).floor()
			var d: Vector2 = a["dir"]
			var mid := (p - d * 1.2).floor()
			var back := (p - d * 2.6).floor()
			draw_rect(Rect2(p, Vector2(1, 1)), Color(0.12, 0.07, 0.05))
			draw_rect(Rect2(mid, Vector2(1, 1)), Color(0.10, 0.06, 0.04))
			draw_rect(Rect2(back, Vector2(2, 1)), Color(0.16, 0.08, 0.05))
			if bool(a["carrying"]):
				draw_rect(Rect2(p + Vector2(0, -2), Vector2(2, 2)), Color(0.98, 0.86, 0.52))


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

# the picnic
var _picnic: Dictionary = {}
var _picnic_seats: Dictionary = {}   # seat index -> true
var _picnic_c := Vector2.ZERO
var _ants: Ants
var _ant_lines: Array = []           # [[from, to]]
var _ant_acc := 0.0
var _cups: Dictionary = {}           # sitter id -> Cup
var _sitters: Array = []             # [{ id, seat }] sat at the picnic, sorted by id
var _together_t := 0.0
var _alone_t := 0.0
var _read_key := ""
var _watch_t := 0.0

# sounds
var _snd: Dictionary = {}
var _players: Array = []             # a small pool of AudioStreamPlayer2D
var _pi := 0
var _house_player: AudioStreamPlayer
var _bee_player: AudioStreamPlayer2D
var _streams: Dictionary = {}        # res path -> AudioStream
var _rng := RandomNumberGenerator.new()
var _later: Array = []               # [{ in, kind, pos, db }] sounds still to come (the spoon going round)
var _drop_cd := 0.0
var _house_slot := -1
var _bee_cd := -1.0
var _bee_t := -1.0
var _bee_from := Vector2.ZERO
var _bee_to := Vector2.ZERO
var _fence_hidden := false
var _spoon_at := Vector2.INF
## Every sound asked for, newest last ([kind, pos]; tests read it). Capped.
var sound_log: Array = []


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
	_configure_long_grass(cfg.get("long_grass", {}))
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
	for p in props:
		if String(p.get("id", "")) == String(_tea.get("spoon", "tw_teaspoon")):
			_spoon_at = WorldData.to_vec2(p["position"])
	_configure_picnic(cfg.get("picnic", {}))
	_configure_sounds(cfg.get("sounds", {}))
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
		_look_fence()
		_look_picnic()
	_clock_acc += delta
	if _clock_acc >= CLOCK_STEP:
		_update_shower(_clock_acc)
		_look_house()
		_clock_acc = 0.0
	_update_leaves(delta)
	_update_rain(delta)
	_update_seeds(delta)
	_update_ants(delta)
	_update_sounds(delta)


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
	_stir_sound()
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
	if phase == "rain" and bi >= 0 and at_picnic():
		var wl := String((_picnic.get("lines", {}) as Dictionary).get("watering", ""))
		if wl.contains("%s"):
			_say_cycle("picnic_watering", cycle, wl % String(_beds[bi]["name"]))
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
	play("seeds", origin)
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


# -------------------------------------------------------------------------------------------------- the long grass
## The Far Side is long grass, the grass the rustle shivers when your companion is back there. Over the flat layer
## (so under everything standing, and under the fence, which hides its front rows).
func _configure_long_grass(cfg: Dictionary) -> void:
	if cfg.is_empty() or kit.world_art == null:
		return
	var r: Array = cfg.get("rect", [])
	if r.size() < 4:
		return
	var h: Array = cfg.get("height", [24.0, 40.0])
	var grass := LongGrass.new()
	grass.name = "TwLongGrass"
	grass.rect = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	grass.reach = float(h[1]) + float(cfg.get("sway", 1.6)) + 4.0
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/tw_long_grass.gdshader")
	var light: Array = cfg.get("light", [0.34, 0.62, 0.22])
	var dark: Array = cfg.get("dark", [0.20, 0.46, 0.18])
	mat.set_shader_parameter("light_col", Color(float(light[0]), float(light[1]), float(light[2])))
	mat.set_shader_parameter("dark_col", Color(float(dark[0]), float(dark[1]), float(dark[2])))
	mat.set_shader_parameter("top", grass.rect.position.y)
	mat.set_shader_parameter("front", grass.rect.end.y)
	mat.set_shader_parameter("left", grass.rect.position.x)
	mat.set_shader_parameter("right", grass.rect.end.x)
	mat.set_shader_parameter("spacing", float(cfg.get("spacing", 4.4)))
	mat.set_shader_parameter("row_step", float(cfg.get("row_step", 5.0)))
	mat.set_shader_parameter("h_min", float(h[0]))
	mat.set_shader_parameter("h_max", float(h[1]))
	mat.set_shader_parameter("sway", float(cfg.get("sway", 1.6)))
	mat.set_shader_parameter("wind", float(cfg.get("wind", 1.2)))
	grass.material = mat
	kit.world_art.add_child(grass)


# ------------------------------------------------------------------------------------------------------ the picnic
func _configure_picnic(cfg: Dictionary) -> void:
	_picnic = cfg
	if cfg.is_empty():
		return
	_picnic_c = WorldData.to_vec2(cfg.get("center", [0, 0]))
	if PlayerView.seats != null:
		for id in cfg.get("seats", []):
			var i := PlayerView.seats.index_of(String(id))
			if i >= 0:
				_picnic_seats[i] = true
				if kit.seats != null:
					kit.seats.quiet_seats[i] = true   # the garden's own words there, not the saucer's
	_ant_lines = [[WorldData.to_vec2(cfg.get("crumb", [0, 0])), WorldData.to_vec2(cfg.get("nest", [0, 0]))]]
	if kit.world_art != null:
		_ants = Ants.new()
		_ants.name = "TwAnts"
		kit.world_art.add_child(_ants)


## Whether we're sat at the picnic.
func at_picnic() -> bool:
	return _picnic_seats.has(kit.player.seat_index())


## Who is drawn sat at the picnic right now ([{ id, seat }], sorted by id), us included.
func picnic_sitters() -> Array:
	return _sitters


func picnic_cups() -> Dictionary:
	return _cups


func ant_lines() -> Array:
	return _ant_lines


func _look_picnic() -> void:
	if _picnic.is_empty():
		return
	var near := kit.player.position.distance_to(_picnic_c) < float(_picnic.get("near", 460.0))
	if not near and _sitters.is_empty():
		return
	var me := Net.local_id()
	var now: Array = []
	var mine := kit.player.seat_index()
	if _picnic_seats.has(mine):
		now.append({ "id": me, "seat": mine })
	if kit.presence != null:
		for r in kit.presence.remote_seated():
			if _picnic_seats.has(int(r["seat"])):
				now.append(r)
	now.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["id"]) < String(b["id"]))
	var before := {}
	for s in _sitters:
		before[String(s["id"])] = true
	var joined: Array = []
	var ids: Array = []
	for s in now:
		ids.append(String(s["id"]))
		if not before.has(String(s["id"])):
			joined.append(String(s["id"]))
	for id in before:
		if not ids.has(id):
			_drop_cup(String(id))
	_sitters = now
	for s in now:
		_ensure_cup(String(s["id"]), int(s["seat"]))
	var lines: Dictionary = _picnic.get("lines", {})
	var i_sit := ids.has(me)
	if not joined.is_empty():
		if joined.has(me) and now.size() == 1:
			_say_once("picnic_sit", String(lines.get("sit", "")))
		elif joined.has(me):
			_said["picnic_sit"] = true
		if now.size() >= 2 and before.size() >= 1:
			_toast(joined.has(me), i_sit)
	_set_ant_lines(now)
	if not i_sit:
		_together_t = 0.0
		_alone_t = 0.0
		_watch_t = 0.0
		return
	# sat there: the companion watches the ants now and then; the leaves are read once you've sat a while
	_watch_t -= LOOK_STEP
	if _watch_t <= 0.0 and kit.companion.is_met():
		_watch_t = float(_picnic.get("watch_every", 22.0))
		kit.companion.glance_toward(WorldData.to_vec2(_picnic.get("nest", [0, 0])))
	var read_after := float(_picnic.get("read_after", 7.0))
	if now.size() >= 2:
		_alone_t = 0.0
		_together_t += LOOK_STEP
		if _together_t >= 3.0 and _ant_lines.size() > 1:
			_say_once("picnic_ants_more", String(lines.get("ants_more", "")))
		var key := ",".join(PackedStringArray(ids))
		if _together_t >= read_after and key != _read_key:
			_read_key = key
			read_cups(ids)
	else:
		_together_t = 0.0
		_alone_t += LOOK_STEP
		if _alone_t >= 3.0:
			_say_once("picnic_ants", String(lines.get("ants", "")))
		if _alone_t >= read_after:
			_say_once("picnic_alone", String(lines.get("alone", "")))
		if _alone_t >= read_after * 2.0 and kit.companion.is_met():
			_say_once("picnic_companion", String(lines.get("companion", "")))


## Somebody sat down with somebody: every cup at the picnic lifts, and they clink.
func _toast(i_joined: bool, i_sit: bool) -> void:
	for id in _cups:
		var cup: Cup = _cups[id]
		if is_instance_valid(cup):
			cup.raise(float(_picnic.get("toast_s", 1.6)))
	play("clink", _picnic_c)
	if i_sit:
		var lines: Dictionary = _picnic.get("lines", {})
		kit.hint(String(lines.get("join" if i_joined else "toast", "")))


## What the leaves at the bottom of the picnickers' cups make together (the same on every screen).
func read_cups(ids: Array) -> void:
	var readings: Array = _picnic.get("readings", [])
	var k := TwGarden.picnic_reading(_today_day(), ids, readings.size(), int(_picnic.get("salt", 0)))
	if k < 0:
		return
	var t := String((_picnic.get("lines", {}) as Dictionary).get("together", "%s"))
	kit.hint(t % String(readings[k]) if t.contains("%s") else t)


func _ensure_cup(id: String, seat: int) -> void:
	var node: Node2D = kit.player if id == Net.local_id() else (kit.presence.peer_avatar(id) if kit.presence != null else null)
	if node == null:
		return
	var cup: Cup = _cups.get(id)
	if cup != null and is_instance_valid(cup) and cup.get_parent() == node:
		return
	if cup != null and is_instance_valid(cup):
		cup.queue_free()
	cup = Cup.new()
	cup.name = "TwCup"
	var c: Dictionary = _picnic.get("cup", {})
	cup.china = _col(c.get("china", null), cup.china)
	cup.band = _col(c.get("band", null), cup.band)
	cup.drink = _col(c.get("drink", null), cup.drink)
	cup.face = PlayerView.seats.seat(seat)["face"] if PlayerView.seats != null else Vector2(0, 1)
	node.add_child(cup)
	_cups[id] = cup


func _drop_cup(id: String) -> void:
	var cup: Variant = _cups.get(id)
	if cup != null and is_instance_valid(cup):
		(cup as Node).queue_free()
	_cups.erase(id)


static func _col(v: Variant, fallback: Color) -> Color:
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return fallback


## One line of ants to the crumb always; another from beside each more picnicker (more of you, more crumbs).
func _set_ant_lines(now: Array) -> void:
	var crumb := WorldData.to_vec2(_picnic.get("crumb", [0, 0]))
	var nest := WorldData.to_vec2(_picnic.get("nest", [0, 0]))
	var ants: Dictionary = _picnic.get("ants", {})
	var lines: Array = [[crumb, nest]]
	var n := mini(now.size(), int(ants.get("lines_max", 3)))
	for k in range(1, n):
		var at: Vector2 = PlayerView.seats.seat(int(now[k]["seat"]))["at"]
		lines.append([at.lerp(_picnic_c, 0.3) + Vector2(0, 4), nest])
	_ant_lines = lines


func _update_ants(delta: float) -> void:
	if _ants == null:
		return
	if kit.player.position.distance_to(_picnic_c) > float(_picnic.get("near", 460.0)):
		if not _ants.ants.is_empty():
			_ants.ants = []
			_ants.queue_redraw()
		return
	_ant_acc += delta
	if _ant_acc < 1.0 / 12.0:
		return
	_ant_acc = 0.0
	var cfg: Dictionary = _picnic.get("ants", {})
	var n := int(cfg.get("per_line", 9))
	var speed := float(cfg.get("speed", 8.0))
	var out: Array = []
	for k in _ant_lines.size():
		var l: Array = _ant_lines[k]
		for i in n:
			out.append(TwGarden.ant_at(i, _time + float(k) * 3.7, n, l[0], l[1], speed))
	_ants.ants = out
	_ants.queue_redraw()


# -------------------------------------------------------------------------------------------------------- sounds
func _configure_sounds(cfg: Dictionary) -> void:
	_snd = cfg
	if cfg.is_empty() or kit.scenery == null:
		return
	_rng.randomize()
	for i in 4:
		var p := AudioStreamPlayer2D.new()
		p.name = "TwSound%d" % i
		p.max_distance = float(cfg.get("max_distance", 640.0))
		kit.scenery.add_child(p)
		_players.append(p)
	_bee_player = AudioStreamPlayer2D.new()
	_bee_player.name = "TwBee"
	_bee_player.max_distance = float(cfg.get("max_distance", 640.0))
	kit.scenery.add_child(_bee_player)
	_house_player = AudioStreamPlayer.new()
	_house_player.name = "TwHouse"
	kit.scenery.add_child(_house_player)
	var bee: Dictionary = cfg.get("bee", {})
	var every: Array = bee.get("every", [45.0, 110.0])
	_bee_cd = _rng.randf_range(float(every[0]) * 0.5, float(every[1]) * 0.5)


## The Sound slider's shift (dB), 0 when there's no music player (tests).
func _offset_db() -> float:
	var music := kit.host.get_node_or_null("/root/Music") if kit.host != null and kit.host.is_inside_tree() else null
	if music != null and music.has_method("sound_offset_db"):
		return float(music.sound_offset_db())
	return 0.0


func _stream(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	_streams[path] = s
	return s


## Play one of a kind's files at `pos` (once; a free player from the pool), `db_add` quieter or louder.
func play(kind: String, pos: Vector2, db_add := 0.0, which := -1) -> void:
	var c: Dictionary = _snd.get(kind, {})
	var files: Array = c.get("files", [])
	if files.is_empty():
		return
	var i := which if which >= 0 and which < files.size() else _rng.randi() % files.size()
	sound_log.append([kind, pos])
	if sound_log.size() > 40:
		sound_log.pop_front()
	var db := _db(c, i) + db_add + _offset_db()
	if db <= -60.0 or _players.is_empty():
		return
	var s := _stream(String(files[i]))
	if s == null:
		return
	var p: AudioStreamPlayer2D = _players[_pi % _players.size()]
	_pi += 1
	p.stream = s
	p.position = pos
	p.volume_db = db
	p.pitch_scale = _rng.randf_range(0.97, 1.03)
	p.play()


static func _db(c: Dictionary, i: int) -> float:
	var d: Variant = c.get("db", -30.0)
	if d is Array:
		return float(d[i]) if i < (d as Array).size() else -30.0
	return float(d)


## Someone stirred: the spoon knocks on the china, and twice more as it goes round, softer.
func _stir_sound() -> void:
	if _spoon_at == Vector2.INF:
		return
	play("spoon", _spoon_at)
	var again: Array = (_snd.get("spoon", {}) as Dictionary).get("again", [])
	for k in again.size():
		_later.append({ "in": float(again[k]), "kind": "spoon", "pos": _spoon_at, "db": -4.0 * float(k + 1) })


func _update_sounds(delta: float) -> void:
	if _snd.is_empty():
		return
	if not _later.is_empty():
		var keep: Array = []
		for l in _later:
			l["in"] = float(l["in"]) - delta
			if float(l["in"]) <= 0.0:
				play(String(l["kind"]), l["pos"], float(l["db"]))
			else:
				keep.append(l)
		_later = keep
	_rain_sounds(delta)
	_update_bee(delta)


## The watering heard: drops landing near you (on the clover leaf over you if you're under one), and from a bed
## nearby, fainter, if you're not in it. Nothing while it's dry.
func _rain_sounds(delta: float) -> void:
	var phase := String(_shower_now.get("phase", "dry"))
	var bi := int(_shower_now.get("bed", -1))
	if (phase != "rain" and phase != "drip") or bi < 0:
		return
	_drop_cd -= delta
	if _drop_cd > 0.0:
		return
	var bed: Rect2 = _beds[bi]["r"]
	var me := kit.player.position
	var near := Vector2(clampf(me.x, bed.position.x, bed.end.x), clampf(me.y, bed.position.y, bed.end.y))
	var far := near.distance_to(me)
	if far > float(_snd.get("max_distance", 640.0)):
		_drop_cd = 1.0
		return
	var drip := phase == "drip"
	var c: Dictionary = _snd.get("drop", {})
	var every: Array = c.get("every", [0.2, 0.55])
	_drop_cd = _rng.randf_range(float(every[0]), float(every[1])) * (3.0 if drip else 1.0) * (1.0 + far / 200.0)
	if drip and _rng.randf() > clampf(1.0 - float(_shower_now.get("t", 0.0)) / maxf(1.0, float(_shower.get("drip_s", 30.0))), 0.0, 1.0):
		return   # the drips thin out
	if far <= 0.0 and phase == "rain" and is_sheltered():
		var lc: Dictionary = _snd.get("leaf", {})
		var le: Array = lc.get("every", [0.16, 0.4])
		_drop_cd = _rng.randf_range(float(le[0]), float(le[1]))
		play("leaf", me + Vector2(_rng.randf_range(-6, 6), -12))
		return
	var at := near if far > 0.0 else me + Vector2(_rng.randf_range(-150, 150), _rng.randf_range(-90, 90))
	play("drop", at, -3.0 if drip else 0.0)


## A bee going over now and then: there and gone, across the view (yours alone).
func _update_bee(delta: float) -> void:
	if _bee_player == null:
		return
	var c: Dictionary = _snd.get("bee", {})
	if _bee_t >= 0.0:
		_bee_t += delta
		var secs := float(c.get("seconds", 3.4))
		_bee_player.position = _bee_from.lerp(_bee_to, clampf(_bee_t / secs, 0.0, 1.0))
		if _bee_t >= secs:
			_bee_t = -1.0
		return
	_bee_cd -= delta
	if _bee_cd > 0.0:
		return
	var every: Array = c.get("every", [45.0, 110.0])
	_bee_cd = _rng.randf_range(float(every[0]), float(every[1]))
	var span := float(c.get("span", 300.0))
	var a := _rng.randf() * TAU
	var d := Vector2(cos(a), sin(a) * 0.6)
	var mid := kit.player.position + Vector2(_rng.randf_range(-60, 60), _rng.randf_range(-50, 20))
	_bee_from = mid - d * span * 0.5
	_bee_to = mid + d * span * 0.5
	var files: Array = c.get("files", [])
	sound_log.append(["bee", mid])
	if files.is_empty():
		return
	var db := _db(c, 0) + _offset_db()
	var s := _stream(String(files[_rng.randi() % files.size()]))
	if s == null or db <= -60.0:
		return
	_bee_t = 0.0
	_bee_player.position = _bee_from
	_bee_player.stream = s
	_bee_player.volume_db = db
	_bee_player.play()


## The house's far-off everyday sounds: one at most each slot of the shared clock, the same for everyone here.
func _look_house() -> void:
	var c: Dictionary = _snd.get("house", {})
	if c.is_empty():
		return
	var now := now_override if now_override >= 0 else kit.now_ms()
	var h := TwGarden.house_at(now, c)
	var kind := int(h["kind"])
	if kind < 0 or int(h["slot"]) == _house_slot or now < int(h["start_ms"]) or now - int(h["start_ms"]) > 3000:
		return
	_house_slot = int(h["slot"])
	var files: Array = c.get("files", [])
	sound_log.append(["house", Vector2(kind, 0)])
	if kind >= files.size() or _house_player == null:
		return
	var db := _db(c, kind) + _offset_db()
	var s := _stream(String(files[kind]))
	if s == null or db <= -60.0:
		return
	_house_player.stream = s
	_house_player.volume_db = db
	_house_player.play()


## Your companion squeezing through the fence, and back out: the long grass behind it rustles.
func _look_fence() -> void:
	if _fetch == null or not is_instance_valid(_fetch):
		return
	var trip: Variant = _fetch.call("trip")
	if trip == null:
		return
	var hidden := (trip as FetchTrip).is_hidden()
	if hidden == _fence_hidden:
		return
	_fence_hidden = hidden
	var gi := (trip as FetchTrip).current_gap()
	var gaps: Array = (trip as FetchTrip).gaps()
	if gi >= 0 and gi < gaps.size():
		var m: Variant = gaps[gi]["mouth"]
		play("rustle", (m if m is Vector2 else WorldData.to_vec2(m)) + Vector2(0, -30))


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
