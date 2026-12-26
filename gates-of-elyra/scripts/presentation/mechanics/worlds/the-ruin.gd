extends WorldKitDirector
## THE RUIN's own director: KEEPING THE SANCTUARY (docs/worlds/the-ruin.md). The Ruin was built for pairs, by Wardens
## who kept its lamps lit, walked its colonnade two by two and counted every pair that passed the great door. After the
## secret it is somewhere to keep: its lamps, its carvings, its grove and its count. The wards, the puzzle, the secret
## and the Waking stay the RuinController's (unchanged but for one small read-only hook, `set_region_ease`). The shared
## parts go through the world's own hook (Server.Worlds.Ruin, `w:` events); the rules are pure (RuGroveLight,
## RuProcession, RuKeeping in scripts/world, tested). From the spec's `ru_life` block:
##
##   * KEEPING THE LAMPS (`sconces`, `fire`): seventeen cold wall sconces. Tap one, or Use ("Send the flame"): your
##     companion fetches a mote from the nearest fire burning (a torch, a lit sconce, the Cistern's brazier once it's
##     lit) and carries it back, lighting its way. The sconce burns three hours for everyone, eases its region's gloom a
##     little, lights the carving beside it, and burns low in its last ten minutes. A Call ends the errand. The first
##     flame of a UTC day pays a few coins. Now and then your companion looks from a cold sconce to a burning one.
##   * RUBBINGS (`carvings`, `rubbing`): with a stick of charcoal (lying by the old fires), a LIT carving can be rubbed:
##     a few still seconds, your companion watching, and you have a rubbing of it. Afterwards that carving reads closer.
##   * THE PROCESSION (`procession`): two lanes of paired flagstones down the Gallery. Walk it abreast with a friend and
##     the stones glow under you, the columns light ahead and your companions fall in behind; at the far end, a small
##     warm bloom and the Rite carving lit for a minute. Alone: stand your companion on the other lane's first stone
##     and it keeps abreast of you. Worked out from where everyone is drawn: nothing is sent but the Rite's "rite".
##   * THE LIGHT IN THE GROVE (`grove`): daylight through the broken roof, going slowly round the pool by the shared
##     clock, resting at six places (one of them the last Warden's carving). A grove-lily at each opens while the light
##     rests on it: pick one. Your companion stretches out in the patch of sun, and follows it when it moves.
##   * THE WARDEN'S POST AND THE TALLY (`lantern`, `tally`): once the great door stands open, lay a lily at the foot of
##     the Warden's lantern; up to nine lie there for everyone, each for a day. The Wardens' tally stone, by the way
##     home, counts the door's openings, and how many were by two pairs. Your own two marks read fresh for the visit.
##
## Cost: a 0.25 s tick for nearly everything; per frame only the carried flame, the flicker of lit sconces near you (at
## 10 Hz) and nothing else. The views change only when what they show changes.

const Views := preload("res://scripts/presentation/mechanics/worlds/the-ruin_views.gd")
const TICK := 0.25
const FLICKER := 0.1
const NEAR_FLICKER := 520.0
const GROVE_NEAR := 760.0
const ERRAND_S := 75.0
const RUB_LIGHT := Color(1.0, 0.86, 0.6, 0.55)

## How a world event is sent (a smoke test swaps in its own).
var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)

var _life: Dictionary = {}
var _lines: Dictionary = {}
var _items: Dictionary = {}       # key -> item def id
var _said: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _acc := 0.0
var _flick_acc := 0.0
var _shift_ms := 0
var _action: Dictionary = {}

# the lamps
var _sconces: Array = []          # [{ id, at, face, stand, region, until, view, entry }]
var _by_id: Dictionary = {}
var _burn_ms := 10800000
var _low_ms := 600000
var _ease: Dictionary = {}        # region -> last ease sent
var _errand: Dictionary = {}      # { sconce, fire, phase: "fetch"|"carry", t, visit }
var _mote: Node2D
var _notice_acc := 0.0
var _noticed: Dictionary = {}     # sconce id -> local ms it was last looked at

# rubbings
var _carvings: Dictionary = {}    # id -> { id, lit_by, close, read, pos, entry }
var _rubbed: Dictionary = {}
var _rub: Dictionary = {}         # { id, t, pos }
var _rite_until := 0
var _rite_glow: Sprite2D

# the Procession
var _proc_cfg: Dictionary = {}
var _stones: Views.FlagstoneView
var _columns: Array = []          # [Sprite2D]
var _col_glow: PackedFloat32Array = PackedFloat32Array()
var _last_pos: Dictionary = {}    # peer id -> Vector2 (to tell how they're walking)
var _proc: Dictionary = {}        # { partner, way, start_x, apart }
var _solo: Dictionary = {}        # { lane (the companion's), start_x, done }
var _stone_entries: Array = []

# all of it painted by light (LitHalls), where it's switched on
var _lit: LitHalls
var _sinks: Dictionary = {}       # piece id -> how far its door has gone down (0..1)
var _sink_ms := 0

# the grove
var _grove: Dictionary = {}
var _grove_center := Vector2.ZERO
var _shaft: Views.ShaftView
var _lilies: Array = []           # [{ k, at, view, entry }]
var _picked: Dictionary = {}
var _lily_acc := 999.0
var _sun: Dictionary = {}         # { k, resting }
var _sun_off := 0.0
var _rest_k := -2

# the Warden's post and the Tally
var _lantern: Dictionary = {}
var _foot := Vector2.ZERO
var _laid: Views.LaidLilies
var _laid_list: Array = []
var _foot_entry: Dictionary = {}
var _bowed := false
var _tally_cfg: Dictionary = {}
var _tally_entry: Dictionary = {}
var _tally := { "n": 0, "two": 0 }
var _mine := false
var _marks: Node2D
var _ward_seen := false
var _hall_open := false


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)
	Net.ward_state_received.connect(_on_wards)


func configure(data: Dictionary) -> void:
	_life = data.get("ru_life", {}) if data.get("ru_life", {}) is Dictionary else {}
	if _life.is_empty():
		return
	_lines = _life.get("lines", {})
	_rng.seed = 0x5275
	for it in data.get("items", []):
		if it is Dictionary:
			_items[String(it.get("key", ""))] = int(it.get("id", 0))
	_build_lamps()
	_build_carvings(data.get("props", []))
	_build_procession()
	_build_grove()
	_build_post()
	_build_seats(data.get("seats", []))
	if not (DevMode.on and DevMode.pixel_ruin) and not OS.get_cmdline_user_args().has("--pixel"):
		show_lit(true)
	_acc = TICK


## The shared clock plus a test shift, and our own clock for lifetimes (ms).
func now_ms() -> int:
	return kit.now_ms() + _pin_ms + _shift_ms


func local_ms() -> int:
	return Time.get_ticks_msec() + _shift_ms


## Time passing (tests and screenshots): both clocks move on by `ms`.
func debug_shift_ms(ms: int) -> void:
	_shift_ms += ms
	_acc = TICK
	_lily_acc = 999.0


## Set the shared clock to `unix_ms` (tests and screenshots), leaving our own clock alone.
func pin_clock(unix_ms: int) -> void:
	_pin_ms = unix_ms - (kit.now_ms() + _shift_ms)
	_acc = TICK
	_lily_acc = 999.0


var _pin_ms := 0


func _line(key: String) -> String:
	return String(_lines.get(key, ""))


func _say(key: String, text: String) -> void:
	if text == "" or _said.has(key):
		return
	_said[key] = true
	kit.hint(text)


func _entry(id: String, pos: Vector2, label: String, prompt: String, key: String, reach: float) -> Dictionary:
	var e := { "pos": pos, "label": label, "id": id, "tags": ["ruin", "made"], "kind": "prop", "render_index": -1,
		"lore": "", "affordances": {}, "form_effects": {}, "flare": false, "reach": reach, "prompt": prompt }
	e[key] = true
	kit.interactables.append(e)
	return e


func _me() -> String:
	return Net.local_id()


func _held(key: String) -> int:
	var id := int(_items.get(key, -1))
	var n := 0
	for it in Net.inventory():
		if it is Dictionary and int((it as Dictionary).get("item_def_id", 0)) == id:
			n += int((it as Dictionary).get("quantity", 0))
	return n


func _ward_open(id: String) -> bool:
	return kit.host != null and kit.host.has_method("ward_open") and bool(kit.host.ward_open(id))


func _companion_free() -> bool:
	return kit.companion != null and _errand.is_empty() and _rub.is_empty() and _solo.is_empty() and _proc.is_empty()


func _called() -> bool:
	return kit.companion != null and (kit.companion.pending_command() == "come" or kit.companion.behavior() == "come")


func _petted() -> bool:
	return kit.companion != null and (kit.companion.pending_command() == "pet" or kit.companion.behavior() == "pet")


# ── KEEPING THE LAMPS ────────────────────────────────────────────────────────────────────────────────────

func _build_lamps() -> void:
	_burn_ms = int(float(_life.get("burn_s", 10800)) * 1000.0)
	_low_ms = int(float(_life.get("low_s", 600)) * 1000.0)
	var stand := float(_life.get("stand", 30))
	var reach := float(_life.get("reach", 64))
	for s in _life.get("sconces", []):
		if not (s is Dictionary):
			continue
		var at := WorldData.to_vec2(s.get("at", [0, 0]))
		var face := WorldData.to_vec2(s.get("face", [0, 1])).normalized()
		var v := Views.SconceView.new()
		v.name = "RuSconce_" + String(s["id"])
		v.position = at
		v.setup(WorldData.to_vec2(s["glint"]) if s.has("glint") else null)
		kit.scenery.add_child(v)
		var e := _entry(String(s["id"]), at + face * 10.0, _line("sconce"), _line("send"), "ru_sconce", reach)
		var rec := { "id": String(s["id"]), "at": at, "face": face, "stand": at + face * stand,
			"region": String(s.get("region", "")), "until": 0, "view": v, "entry": e }
		_sconces.append(rec)
		_by_id[rec["id"]] = rec


func sconces() -> Array:
	return _sconces


func _left(rec: Dictionary) -> int:
	return maxi(0, int(rec["until"]) - local_ms())


func _stage(rec: Dictionary) -> int:
	return RuKeeping.sconce_stage(_left(rec), _low_ms)


func lit_ids() -> Dictionary:
	var out := {}
	for rec in _sconces:
		if _left(rec) > 0:
			out[rec["id"]] = true
	return out


## Every sconce's look and words, and each region's gloom eased by how many burn there (on the tick: it changes over
## minutes).
func _refresh_sconces() -> void:
	var per_region := {}
	var changed := false
	for rec in _sconces:
		var st := _stage(rec)
		var v: Views.SconceView = rec["view"]
		if v.stage != st:
			v.set_stage(st)
			changed = true
		var e: Dictionary = rec["entry"]
		var label := _line("sconce") if st == RuKeeping.Stage.COLD else _line("sconce_lit")
		var prompt := "" if st == RuKeeping.Stage.LIT else _line("send")
		if e["label"] != label or e["prompt"] != prompt:
			e["label"] = label
			e["prompt"] = prompt
			changed = true
		if st != RuKeeping.Stage.COLD:
			per_region[rec["region"]] = int(per_region.get(rec["region"], 0)) + 1
	var g: Dictionary = _life.get("gloom", {})
	var ruin: Variant = kit.host.get("_ruin") if kit.host != null else null
	for rec in _sconces:
		var region: String = rec["region"]
		var amount := RuKeeping.region_ease(int(per_region.get(region, 0)), float(g.get("per", 0.035)), float(g.get("cap", 0.14)))
		if not is_equal_approx(float(_ease.get(region, -1.0)), amount):
			_ease[region] = amount
			if ruin != null and (ruin as Object).has_method("set_region_ease"):
				ruin.set_region_ease(region, amount)
	if changed:
		kit.invalidate_nearest()


## Every fire a flame can be fetched from right now: torches, burning sconces, the brazier once its ward is open.
func _fires(skip: String) -> Array:
	var f: Dictionary = _life.get("fire", {})
	var out: Array = []
	for t in f.get("torches", []):
		out.append({ "id": String(t["id"]), "pos": WorldData.to_vec2(t["stand"]), "burning": true, "name": "the torch" })
	for rec in _sconces:
		if rec["id"] != skip and _left(rec) > 0:
			out.append({ "id": rec["id"], "pos": rec["stand"], "burning": true, "name": "the lit sconce" })
	var b: Dictionary = f.get("brazier", {})
	if not b.is_empty() and _ward_open(String(b.get("ward", ""))):
		out.append({ "id": String(b["id"]), "pos": WorldData.to_vec2(b["stand"]), "burning": true, "name": "the brazier" })
	return out


func _route_ok(goal: Vector2) -> bool:
	var route: Array = kit.companion.plan_route(goal)
	if route.is_empty():
		return kit.companion.position.distance_to(goal) <= float((_life.get("fire", {}) as Dictionary).get("range", 640))
	if (route.back() as Vector2).distance_to(goal) > 40.0:
		return false
	var length := 0.0
	var last: Vector2 = kit.companion.position
	for p in route:
		length += last.distance_to(p)
		last = p
	return length <= float((_life.get("fire", {}) as Dictionary).get("route_max", 1900))


func errand() -> Dictionary:
	return _errand


func _send_flame(rec: Dictionary) -> void:
	if kit.companion == null:
		return
	if kit.player.position.distance_to(rec["at"]) > float(_life.get("reach", 64)) + 10.0:
		kit.hint(_line("far"))
		return
	if not _errand.is_empty():
		kit.hint(_line("busy"))
		return
	var fire := RuKeeping.nearest_fire(rec["stand"], _fires(rec["id"]), float((_life.get("fire", {}) as Dictionary).get("range", 640)))
	if fire.is_empty():
		kit.hint(_line("none"))
		return
	if not _route_ok(fire["pos"]):
		kit.hint(_line("lost"))
		return
	_end_solo(false)
	_errand = { "sconce": rec, "fire": fire, "phase": "fetch", "t": 0.0, "visit": false }
	kit.hint(_line("go") % String(fire["name"]))


func _end_errand(line_key: String) -> void:
	_errand = {}
	if _mote != null:
		_mote.visible = false
	if kit.presence != null:
		kit.presence.set_carry("")
	if line_key != "":
		kit.hint(_line(line_key))


func _update_errand(dt: float) -> void:
	if _errand.is_empty() or kit.companion == null:
		return
	if _called():
		_end_errand("called" if String(_errand["phase"]) == "carry" else "")
		return
	_errand["t"] = float(_errand["t"]) + dt
	if float(_errand["t"]) > ERRAND_S:
		_end_errand("lost")
		return
	var arrive := float((_life.get("fire", {}) as Dictionary).get("arrive", 22)) + 8.0
	var cp := kit.companion.position
	var rec: Dictionary = _errand["sconce"]
	var target: Vector2 = (_errand["fire"] as Dictionary)["pos"] if String(_errand["phase"]) == "fetch" else rec["stand"]
	if cp.distance_to(target) <= arrive:
		if String(_errand["phase"]) == "fetch":
			_errand["phase"] = "carry"
			_errand["visit"] = false
			_show_mote(true)
			kit.hint(_line("took"))
			if not _route_ok(rec["stand"]):
				_end_errand("lost")
			return
		var top := _left(rec) > 0
		send_world.call("lamp", { "id": rec["id"] })
		_errand_done_top = top
		_end_errand("")
		kit.companion.glance_toward(rec["at"])
		return
	if _petted():
		return
	if not bool(_errand["visit"]):
		_errand["visit"] = true
		kit.companion.issue_command("visit", target)
	kit.companion.issue_command("guide", target, { "hold": false, "speed": 112.0 })
	kit.companion.postpone_form_drift(10.0)


var _errand_done_top := false


func _show_mote(on: bool) -> void:
	if on and _mote == null:
		_mote = EmberGlow.carried("flame")    # bright through the dark, as friends see it (breathes by itself)
		_mote.name = "RuFlameMote"
		kit.scenery.add_child(_mote)
	if _mote != null:
		_mote.visible = on
		if on:
			_mote.position = kit.companion.position + CharacterAnchors.of(kit.companion, "top") + Vector2(0, -6)
	if kit.presence != null:
		kit.presence.set_carry("flame" if on else "")    # friends see it carried too


func carrying() -> bool:
	return not _errand.is_empty() and String(_errand["phase"]) == "carry"


## Now and then, when your companion is near a cold sconce with a flame burning not far off, it looks from the one to
## the other and back to you (more often with bond).
func _notice(dt: float) -> void:
	_notice_acc += dt
	var cfg: Dictionary = _life.get("notice", {})
	if _notice_acc < float(cfg.get("every_s", 7.0)) or not _companion_free():
		return
	_notice_acc = 0.0
	var cp := kit.companion.position
	var near := float(cfg.get("near", 150))
	for rec in _sconces:
		if _left(rec) > 0 or cp.distance_to(rec["at"]) > near:
			continue
		if local_ms() - int(_noticed.get(rec["id"], -1000000)) < int(float(cfg.get("again_s", 90)) * 1000.0):
			continue
		var fire := RuKeeping.nearest_fire(rec["stand"], _fires(rec["id"]), float(cfg.get("fire_near", 320)))
		if fire.is_empty():
			continue
		var ch: Array = cfg.get("chance", [0.2, 0.6])
		if _rng.randf() > lerpf(float(ch[0]), float(ch[1]), clampf(kit.companion.bond_value(), 0.0, 1.0)):
			return
		_noticed[rec["id"]] = local_ms()
		kit.companion.glance_toward(fire["pos"])
		_glance_back = { "at": rec["at"], "t": 1.3 }
		_say("notice", _line("notice"))
		return


var _glance_back: Dictionary = {}


# ── RUBBINGS ─────────────────────────────────────────────────────────────────────────────────────────────

func _build_carvings(props: Array) -> void:
	var where := {}
	var labels := {}
	for p in props:
		if p is Dictionary:
			where[String(p.get("id", ""))] = WorldData.to_vec2(p.get("position", [0, 0]))
			labels[String(p.get("id", ""))] = String(p.get("label", ""))
	for c in _life.get("carvings", []):
		if not (c is Dictionary) or not where.has(String(c["id"])):
			continue
		var rec := { "id": String(c["id"]), "lit_by": c.get("lit_by", []), "close": String(c.get("close", "")),
			"read": String(c.get("read", "")), "pos": where[String(c["id"])], "entry": {} }
		for e in kit.interactables:
			if e is Dictionary and String((e as Dictionary).get("id", "")) == rec["id"]:
				rec["entry"] = e
				break
		if (rec["entry"] as Dictionary).is_empty():
			# most carvings were scenery only: they become examinable, reading what they show
			var label := String(labels.get(rec["id"], "a carving"))
			var e := _entry(rec["id"], rec["pos"], label, "", "ru_carving", 52.0)
			e["tags"] = ["made", "story"]
			e["lore"] = label.substr(0, 1).to_upper() + label.substr(1) + ("" if label.ends_with(".") else ".")
			rec["entry"] = e
		_carvings[rec["id"]] = rec
	var proc: Dictionary = _life.get("procession", {})
	var rite_id := String(proc.get("carving", ""))
	if _carvings.has(rite_id):
		_rite_glow = Views.Fx.make_glow(70.0, Color(1, 0.84, 0.56, 0.85))
		_rite_glow.position = _carvings[rite_id]["pos"]
		_rite_glow.z_as_relative = false
		_rite_glow.z_index = 3
		_rite_glow.visible = false
		kit.scenery.add_child(_rite_glow)


func carving_lit(id: String) -> bool:
	if not _carvings.has(id):
		return false
	var wards := {}
	for w in ["cistern_light"]:
		if _ward_open(w):
			wards[w] = true
	var st := { "sconces": lit_ids(), "wards": wards, "grove": RuGroveLight.resting(now_ms(), _grove),
		"rite": local_ms() < _rite_until }
	return RuKeeping.carving_lit(_carvings[id]["lit_by"], st)


func rubbed() -> Dictionary:
	return _rubbed


func _can_rub(rec: Dictionary) -> bool:
	return not _rubbed.has(rec["id"]) and _held("ru_charcoal") > 0 and carving_lit(rec["id"])


## Which carvings say "Take a rubbing" in their bubble right now (on the tick: what you carry and what's lit change
## slowly).
func _refresh_carvings() -> void:
	var changed := false
	for id in _carvings:
		var rec: Dictionary = _carvings[id]
		var e: Dictionary = rec["entry"]
		if e.is_empty():
			continue
		var want := _line("rub") if _can_rub(rec) else ""
		if String(e.get("prompt", "")) != want:
			e["prompt"] = want
			changed = true
	if changed:
		kit.invalidate_nearest()


func _dark_line(rec: Dictionary) -> String:
	for l in rec["lit_by"]:
		if String(l).begins_with("grove:"):
			return _line("dark_grove")
		if String(l).begins_with("ward:"):
			return _line("dark_mural")
	return _line("dark")


func _start_rub(rec: Dictionary) -> void:
	var reach := float((_life.get("rubbing", {}) as Dictionary).get("reach", 60))
	if kit.player.position.distance_to(rec["pos"]) > reach:
		kit.hint(_line("rub_far"))
		return
	_rub = { "id": rec["id"], "t": 0.0, "pos": kit.player.position }
	kit.hint(_line("rub_start"))
	if kit.companion != null:
		kit.companion.glance_toward(rec["pos"])


func rubbing() -> Dictionary:
	return _rub


func _update_rub(dt: float) -> void:
	if _rub.is_empty():
		return
	var rec: Dictionary = _carvings[_rub["id"]]
	if kit.player.position.distance_to(_rub["pos"]) > 14.0:
		_rub = {}
		kit.hint(_line("rub_moved"))
		return
	_rub["t"] = float(_rub["t"]) + dt
	if kit.companion != null and int(float(_rub["t"]) / TICK) % 4 == 0:
		kit.companion.glance_toward(rec["pos"])
	if float(_rub["t"]) >= float((_life.get("rubbing", {}) as Dictionary).get("seconds", 3.2)):
		send_world.call("rub", { "id": rec["id"] })
		_rub = {}


# ── THE PROCESSION ───────────────────────────────────────────────────────────────────────────────────────

func _build_procession() -> void:
	_proc_cfg = _life.get("procession", {})
	if _proc_cfg.is_empty():
		return
	_stones = Views.FlagstoneView.new()
	_stones.name = "RuFlagstones"
	_stones.setup(_proc_cfg)
	kit.world_art.add_child(_stones)
	for c in _proc_cfg.get("columns", []):
		var s := Views.Fx.make_glow(44.0, Color(1, 0.82, 0.52, 0.0))
		s.position = WorldData.to_vec2(c) + Vector2(0, -26)
		s.z_as_relative = false
		s.z_index = 3
		s.visible = false
		kit.scenery.add_child(s)
		_columns.append(s)
	_col_glow.resize(_columns.size())
	_col_glow.fill(0.0)
	for lane in 2:
		var p := RuProcession.stone_pos(0, lane, _proc_cfg)
		var e := _entry("ru_stone_%d" % lane, p, _line("stone"), _line("stand"), "ru_stone", 26.0)
		e["ru_lane"] = lane
		_stone_entries.append(e)


func procession() -> Dictionary:
	return _proc


func solo() -> Dictionary:
	return _solo


func stones() -> Views.FlagstoneView:
	return _stones


## Everyone walking, as drawn: you first, then each friend (how fast and which way from how far they moved since the
## last tick).
func _walkers(dt: float) -> Array:
	var out: Array = [{ "id": _me(), "pos": kit.player.position, "vel": kit.player.velocity }]
	if kit.presence == null:
		return out
	var seen := {}
	for pos in kit.presence.remote_player_positions():
		var p: Vector2 = pos
		if not RuProcession.on_floor(p, _proc_cfg):
			continue
		var id: String = kit.presence.peer_at(p + Vector2(0, -14), 2.0)
		if id == "":
			continue
		var last: Vector2 = _last_pos.get(id, p)
		seen[id] = p
		out.append({ "id": id, "pos": p, "vel": (p - last) / maxf(dt, 0.001) })
	_last_pos = seen
	return out


func _light_under(p: Vector2, v: float) -> void:
	var i := RuProcession.stone_at(p.x, _proc_cfg)
	var lane := RuProcession.lane_of(p.y, _proc_cfg, 24.0)
	if i >= 0 and lane >= 0:
		_stones.lit(i, lane, v)


func _light_columns(x: float, way: int, v: float) -> void:
	for i in _columns.size():
		var cx := (_columns[i] as Sprite2D).position.x
		var ahead := (cx - x) * float(way)
		if ahead > -20.0 and ahead < 170.0 and _col_glow[i] < v:
			_col_glow[i] = v


func _update_procession(dt: float) -> void:
	if _stones == null:
		return
	var walkers := _walkers(dt)
	var on := false
	for w in walkers:
		if RuProcession.on_floor(w["pos"], _proc_cfg):
			on = true
			break
	var mine_pair := false
	if on:
		for pr in RuProcession.pairs(walkers, _proc_cfg):
			var a: Dictionary = walkers[pr[0]]
			var b: Dictionary = walkers[pr[1]]
			_light_under(a["pos"], 1.0)
			_light_under(b["pos"], 1.0)
			_light_columns((a["pos"] as Vector2).x, int(pr[2]), 1.0)
			if int(pr[0]) == 0:
				mine_pair = true
				_walk_together(String(b["id"]), int(pr[2]))
	if not mine_pair and not _proc.is_empty():
		_proc["apart"] = float(_proc.get("apart", 0.0)) + dt
		if float(_proc["apart"]) > 1.5:
			_proc = {}
	_update_solo(dt)
	if not _proc.is_empty() and kit.companion != null and not _called() and not _petted():
		var behind := kit.player.position - Vector2(float(_proc["way"]) * float(_proc_cfg.get("behind", 30)), 0)
		kit.companion.issue_command("guide", behind, { "hold": false, "speed": 96.0 })
	var fade := dt / maxf(0.5, float(_proc_cfg.get("glow_s", 7.0)))
	if _stones.fade(fade) or on:
		_stones.queue_redraw()
	for i in _columns.size():
		if _col_glow[i] > 0.0:
			_col_glow[i] = maxf(0.0, _col_glow[i] - fade)
		var s: Sprite2D = _columns[i]
		s.visible = _col_glow[i] > 0.0
		s.modulate.a = 0.85 * _col_glow[i]


func _walk_together(partner: String, way: int) -> void:
	var x := kit.player.position.x
	if _proc.is_empty() or String(_proc["partner"]) != partner or int(_proc["way"]) != way:
		_end_solo(false)
		_proc = { "partner": partner, "way": way, "start_x": x, "apart": 0.0, "visit": false }
		_say("full_start", _line("full_start"))
		if kit.companion != null:
			kit.companion.issue_command("visit", kit.player.position - Vector2(float(way) * 30.0, 0))
	_proc["apart"] = 0.0
	_proc["start_x"] = minf(float(_proc["start_x"]), x) if way > 0 else maxf(float(_proc["start_x"]), x)
	var span := float(_proc_cfg.get("to_x", 964)) - float(_proc_cfg.get("from_x", 404))
	if RuProcession.at_end(x, way, _proc_cfg) and not bool(_proc.get("done", false)) \
			and x - float(_proc["start_x"]) >= span * 0.5:
		_proc["done"] = true
		_rite()


## The far end reached together: a small warm bloom, the Rite carving lit for a minute, a warm line.
func _rite() -> void:
	_rite_until = local_ms() + int(float(_proc_cfg.get("rite_s", 60)) * 1000.0)
	if _rite_glow != null:
		_rite_glow.visible = true
	send_world.call("rite", {})
	Views.bloom(kit.host)
	kit.hint(_line("full_end"))
	if kit.companion != null and _carvings.has(String(_proc_cfg.get("carving", ""))):
		kit.companion.delight_at(_carvings[String(_proc_cfg.get("carving", ""))]["pos"])


func _stand_on_stone(lane: int) -> void:
	if kit.companion == null:
		return
	var other := RuProcession.stone_pos(0, 1 - lane, _proc_cfg)
	if kit.player.position.distance_to(other) > 34.0:
		kit.hint(_line("solo_far"))
		return
	_solo = { "lane": lane, "start_x": kit.player.position.x, "done": false, "visit": false }
	kit.companion.issue_command("visit", RuProcession.stone_pos(0, lane, _proc_cfg))
	kit.hint(_line("solo_ready"))


func _end_solo(say: bool) -> void:
	if _solo.is_empty():
		return
	_solo = {}
	if say:
		kit.hint(_line("solo_off"))


func _update_solo(_dt: float) -> void:
	if _solo.is_empty() or kit.companion == null:
		return
	var p := kit.player.position
	if _called() or not RuProcession.on_floor(p, _proc_cfg):
		_end_solo(true)
		return
	if _petted():
		return
	var lane := int(_solo["lane"])
	var spot := RuProcession.abreast_spot(p, 1 - lane, _proc_cfg)
	kit.companion.issue_command("guide", spot, { "hold": false, "speed": 110.0 })
	var moving := kit.player.velocity.x > float(_proc_cfg.get("speed", 14))
	if moving:
		_light_under(p, 0.45)
		_light_under(kit.companion.position, 0.45)
		_solo["start_x"] = minf(float(_solo["start_x"]), p.x)
	var span := float(_proc_cfg.get("to_x", 964)) - float(_proc_cfg.get("from_x", 404))
	if RuProcession.at_end(p.x, 1, _proc_cfg) and not bool(_solo["done"]) and p.x - float(_solo["start_x"]) >= span * 0.5:
		_solo["done"] = true
		kit.hint(_line("solo_end"))


# ── THE LIGHT IN THE GROVE ───────────────────────────────────────────────────────────────────────────────

func _build_grove() -> void:
	_grove = _life.get("grove", {})
	if _grove.is_empty():
		return
	_grove_center = WorldData.to_vec2(_grove.get("center", [0, 0]))
	_shaft = Views.ShaftView.new()
	_shaft.name = "RuGroveShaft"
	_shaft.patch = float(_grove.get("patch", 34))
	_shaft.visible = false
	kit.scenery.add_child(_shaft)
	var off := WorldData.to_vec2(_grove.get("lily_off", [0, 10]))
	var k := 0
	for p in _grove.get("places", []):
		var at := WorldData.to_vec2(p) + off
		var v := Views.LilyView.new()
		v.name = "RuLily%d" % k
		v.position = at
		kit.scenery.add_child(v)
		var e := _entry("ru_lily_%d" % k, at, _line("lily"), "", "ru_lily", float(_grove.get("reach", 46)))
		e["ru_k"] = k
		_lilies.append({ "k": k, "at": at, "view": v, "entry": e })
		k += 1


func lilies() -> Array:
	return _lilies


func shaft() -> Node2D:
	return _shaft


func _refresh_lilies() -> void:
	var changed := false
	var now := now_ms()
	for l in _lilies:
		var k: int = l["k"]
		var st := RuGroveLight.lily_stage(k, now, _grove)
		var v: Views.LilyView = l["view"]
		v.show_frame(3 if _picked.has(k) else st)
		var e: Dictionary = l["entry"]
		var prompt := _line("pick") if st == RuGroveLight.Stage.OPEN and not _picked.has(k) else ""
		if e["prompt"] != prompt:
			e["prompt"] = prompt
			changed = true
	if changed:
		kit.invalidate_nearest()


func _pick(l: Dictionary) -> void:
	var k: int = l["k"]
	if _picked.has(k):
		kit.hint(_line("lily_again"))
		return
	if RuGroveLight.lily_stage(k, now_ms(), _grove) != RuGroveLight.Stage.OPEN:
		kit.hint(_line("lily_closed"))
		return
	if kit.player.position.distance_to(l["at"]) > float(_grove.get("reach", 46)) + 8.0:
		kit.hint(_line("lily_open"))
		return
	send_world.call("lily", { "k": k })


func _update_grove(dt: float) -> void:
	if _grove.is_empty():
		return
	var near := kit.player.position.distance_to(_grove_center) <= GROVE_NEAR
	_shaft.visible = near
	if not near:
		_leave_sun()
		return
	_say("grove_first", _line("grove_first") if kit.player.position.distance_to(_grove_center) < 320.0 else "")
	_shaft.position = RuGroveLight.position(now_ms(), _grove)
	_lily_acc += dt
	var k := RuGroveLight.resting(now_ms(), _grove)
	if _lily_acc >= 1.0 or k != _rest_k:
		_lily_acc = 0.0
		_refresh_lilies()
	_rest_k = k
	_update_sun(dt, k)


## Your companion stretches out in the patch of sun while it rests near you, and gets up to follow it when it moves.
func _update_sun(dt: float, k: int) -> void:
	_sun_off = maxf(0.0, _sun_off - dt)
	if kit.companion == null:
		return
	if _called() or _petted():
		if bool(_sun.get("resting", false)):
			kit.companion.set_resting(false)
		_sun = {}
		_sun_off = 20.0
		return
	if _sun_off > 0.0 or not _companion_free() or kit.player.position.distance_to(_grove_center) > 360.0:
		_leave_sun()
		return
	if k < 0:
		if bool(_sun.get("resting", false)):
			kit.companion.set_resting(false)
			_say("sun_moved", _line("sun_moved"))
		_sun = {}
		return
	var patch := WorldData.to_vec2(_grove["places"][k])
	if int(_sun.get("k", -1)) != k:
		if bool(_sun.get("resting", false)):
			kit.companion.set_resting(false)
		_sun = { "k": k, "resting": false }
		kit.companion.issue_command("visit", patch)
		return
	if bool(_sun["resting"]):
		return
	if kit.companion.position.distance_to(patch) <= 20.0:
		_sun["resting"] = true
		kit.companion.set_resting(true)
		_say("sun", _line("sun"))
	else:
		kit.companion.issue_command("guide", patch, { "hold": false, "speed": 70.0 })


func _leave_sun() -> void:
	if bool(_sun.get("resting", false)) and kit.companion != null:
		kit.companion.set_resting(false)
	_sun = {}


func sunning() -> bool:
	return bool(_sun.get("resting", false))


# ── THE WARDEN'S POST AND THE TALLY ──────────────────────────────────────────────────────────────────────

func _build_post() -> void:
	_lantern = _life.get("lantern", {})
	if not _lantern.is_empty():
		_foot = WorldData.to_vec2(_lantern.get("foot", [0, 0]))
		_laid = Views.LaidLilies.new()
		_laid.name = "RuLaidLilies"
		_laid.position = _foot
		kit.scenery.add_child(_laid)
		_foot_entry = _entry("ru_lantern_foot", _foot, _line("lilies_label"), "", "ru_foot", float(_lantern.get("reach", 80)))
	_tally_cfg = _life.get("tally", {})
	if not _tally_cfg.is_empty():
		var at := WorldData.to_vec2(_tally_cfg.get("at", [0, 0]))
		var s := Views.Fx.foot_sprite("res://assets/sprites/ru_tally.png")
		s.name = "RuTally"
		s.position = at + Vector2(0, 14)
		kit.scenery.add_child(s)
		_marks = Views.FreshMarks.new()
		_marks.position = Vector2(14, -2)
		_marks.visible = false
		s.add_child(_marks)
		_tally_entry = _entry("ru_tally", at, _line("tally"), "", "ru_tally", float(_tally_cfg.get("reach", 70)))


func _build_seats(seats: Array) -> void:
	for s in seats:
		if not (s is Dictionary):
			continue
		var id := String(s.get("id", ""))
		if not id.begins_with("ru_"):
			continue
		var at := WorldData.to_vec2(s.get("at", [0, 0]))
		var path := "res://assets/sprites/ru_bench.png" if id.contains("bench") else "res://assets/sprites/ru_seat_stone.png"
		var sp := Views.Fx.foot_sprite(path)
		sp.name = "RuSeat_" + id
		sp.position = at + Vector2(0, 6)
		kit.scenery.add_child(sp)


func tally() -> Dictionary:
	return _tally


func laid() -> Array:
	return _laid_list


func _set_lilies(list: Array) -> void:
	_laid_list = list
	if _laid != null:
		_laid.set_count(mini(list.size(), int(_lantern.get("max", 9))))


func _lay() -> void:
	if not _ward_open("paired_hall"):
		kit.hint(_line("lay_shut"))
		return
	if _held("ru_grove_lily") <= 0:
		kit.hint(_lilies_line() if not _laid_list.is_empty() else _line("lay_need"))
		return
	_laying = true
	send_world.call("lay", {})


var _laying := false


func _lilies_line() -> String:
	return RuKeeping.lilies_line(_laid_list, _line("lilies"), _line("lilies_one"))


func _refresh_foot() -> void:
	if _foot_entry.is_empty():
		return
	var prompt := _line("lay") if _ward_open("paired_hall") and _held("ru_grove_lily") > 0 else ""
	if _foot_entry["prompt"] != prompt:
		_foot_entry["prompt"] = prompt
		kit.invalidate_nearest()


func _tally_line() -> String:
	if int(_tally["n"]) <= 0:
		return _line("tally_none")
	var t := _line("tally_read") % [int(_tally["n"]), int(_tally["two"])]
	return t + _line("tally_yours") if _mine else t


func _on_wards(wards: Array) -> void:
	var open := false
	for w in wards:
		if w is Dictionary and String((w as Dictionary).get("id", "")) == "paired_hall":
			open = bool((w as Dictionary).get("open", false))
	if _ward_seen and open and not _hall_open:
		send_world.call("passed", {})
	_ward_seen = true
	_hall_open = open


func _bow() -> void:
	if _bowed or kit.companion == null or _lantern.is_empty() or not _hall_open:
		return
	if kit.companion.position.distance_to(_foot) <= 70.0 and _companion_free():
		_bowed = true
		kit.companion.glance_toward(_foot + Vector2(0, 6))
		_say("bow", _line("bow"))


# ── the director's seam ──────────────────────────────────────────────────────────────────────────────────

func update(delta: float) -> void:
	if _life.is_empty():
		return
	if carrying() and _mote != null:
		_mote.position = kit.companion.position + CharacterAnchors.of(kit.companion, "top") + Vector2(0, -6)
	_flick_acc += delta
	if _flick_acc >= FLICKER:
		var fdt := _flick_acc
		_flick_acc = 0.0
		var p := kit.player.position
		for rec in _sconces:
			if absf((rec["at"] as Vector2).x - p.x) < NEAR_FLICKER and absf((rec["at"] as Vector2).y - p.y) < NEAR_FLICKER:
				(rec["view"] as Views.SconceView).animate(fdt)
	_acc += delta
	if _acc < TICK:
		return
	var dt := _acc
	_acc = 0.0
	_refresh_sconces()
	_update_errand(dt)
	_update_rub(dt)
	_update_procession(dt)
	_update_grove(dt)
	if not _glance_back.is_empty():
		_glance_back["t"] = float(_glance_back["t"]) - dt
		if float(_glance_back["t"]) <= 0.0 and kit.companion != null:
			kit.companion.glance_toward(_glance_back["at"])
			_glance_back = {}
	_notice(dt)
	_refresh_carvings()
	_refresh_foot()
	_bow()
	if _rite_glow != null and _rite_glow.visible and local_ms() >= _rite_until:
		_rite_glow.visible = false
	_action = _work_out_action()


func _nearest_sconce(reach: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := reach
	for rec in _sconces:
		var d := kit.player.position.distance_to(rec["at"])
		if d <= bd:
			bd = d
			best = rec
	return best


func _work_out_action() -> Dictionary:
	if kit.player == null or kit.player.is_sitting():
		return {}
	var p := kit.player.position
	var sc := _nearest_sconce(float(_life.get("reach", 64)))
	if not sc.is_empty() and _stage(sc) != RuKeeping.Stage.LIT and _errand.is_empty():
		return { "verb": _line("send"), "icon": "ru_flame", "rank": 1, "do": "flame", "id": sc["id"] }
	var reach := float((_life.get("rubbing", {}) as Dictionary).get("reach", 60))
	for id in _carvings:
		var rec: Dictionary = _carvings[id]
		if _rub.is_empty() and p.distance_to(rec["pos"]) <= reach and _can_rub(rec):
			return { "verb": _line("rub"), "icon": "ru_charcoal", "rank": 1, "do": "rub", "id": id }
	for l in _lilies:
		if p.distance_to(l["at"]) <= float(_grove.get("reach", 46)) and String((l["entry"] as Dictionary)["prompt"]) != "":
			return { "verb": _line("pick"), "icon": "ru_grove_lily", "rank": 1, "do": "lily", "k": l["k"] }
	if not _foot_entry.is_empty() and String(_foot_entry["prompt"]) != "" and p.distance_to(_foot) <= float(_lantern.get("reach", 80)):
		return { "verb": _line("lay"), "icon": "ru_grove_lily", "rank": 1, "do": "lay" }
	if _solo.is_empty() and _proc.is_empty():
		for e in _stone_entries:
			var lane := int(e["ru_lane"])
			if p.distance_to(RuProcession.stone_pos(0, 1 - lane, _proc_cfg)) <= 30.0:
				return { "verb": _line("stand"), "icon": "ru_flame", "rank": 1, "do": "stone", "lane": lane }
	return {}


func place_action() -> Dictionary:
	return _action


func place_look() -> void:
	_action = _work_out_action()


func place_use() -> void:
	match String(_action.get("do", "")):
		"flame":
			if _by_id.has(String(_action["id"])):
				_send_flame(_by_id[String(_action["id"])])
		"rub":
			_start_rub(_carvings[String(_action["id"])])
		"lily":
			_pick(_lilies[int(_action["k"])])
		"lay":
			_lay()
		"stone":
			_stand_on_stone(int(_action["lane"]))
	_action = _work_out_action()


func on_entry(entry: Dictionary) -> bool:
	if _life.is_empty():
		return false
	if entry.has("ru_sconce"):
		var rec: Dictionary = _by_id[String(entry["id"])]
		var st := _stage(rec)
		if st == RuKeeping.Stage.LIT:
			kit.hint(_line("burning"))
		else:
			if st == RuKeeping.Stage.LOW and kit.player.position.distance_to(rec["at"]) > float(_life.get("reach", 64)) + 10.0:
				kit.hint(_line("low"))
			else:
				_send_flame(rec)
		return true
	if entry.has("ru_lily"):
		_pick(_lilies[int(entry["ru_k"])])
		return true
	if entry.has("ru_foot"):
		if _ward_open("paired_hall") and _held("ru_grove_lily") > 0:
			_lay()
		elif not _laid_list.is_empty():
			kit.hint(_lilies_line())
		else:
			_lay()
		return true
	if entry.has("ru_tally"):
		kit.hint(_tally_line())
		return true
	if entry.has("ru_stone"):
		_stand_on_stone(int(entry["ru_lane"]))
		return true
	var id := String(entry.get("id", ""))
	if _carvings.has(id):
		var rec: Dictionary = _carvings[id]
		if not _rub.is_empty():
			return true
		if _rubbed.has(id):
			if String(rec["close"]) != "":
				kit.hint(String(rec["close"]))
				return true
			return false
		if _held("ru_charcoal") > 0:
			if carving_lit(id):
				_start_rub(rec)
			else:
				kit.hint(_dark_line(rec))
			return true
	return false


func _on_world_event(event: String, payload: Dictionary) -> void:
	match event:
		"ruin":
			_burn_ms = int(payload.get("burn_ms", _burn_ms))
			var others := false
			for s in payload.get("sconces", []):
				if s is Dictionary and _by_id.has(String(s.get("id", ""))):
					_by_id[String(s["id"])]["until"] = local_ms() + int(s.get("left_ms", 0))
					others = true
			if others:
				_say("kept", _line("kept"))
			_set_lilies(payload.get("lilies", []))
			var t: Dictionary = payload.get("tally", {})
			_tally = { "n": int(t.get("n", 0)), "two": int(t.get("two", 0)) }
			for id in payload.get("rubbed", []):
				_rubbed[String(id)] = true
			_refresh_sconces()
		"sconce":
			var id := String(payload.get("id", ""))
			if not _by_id.has(id):
				return
			var rec: Dictionary = _by_id[id]
			rec["until"] = local_ms() + int(payload.get("left_ms", _burn_ms))
			_refresh_sconces()
			if String(payload.get("by", "")) == _me():
				kit.hint(_line("topped" if _errand_done_top else "lit"))
				if kit.companion != null:
					kit.companion.delight_at(rec["at"])
		"lamp_refused":
			match String(payload.get("reason", "")):
				"away":
					kit.hint(_line("far"))
				"no_fire":
					kit.hint(_line("refused"))
		"flame_paid":
			kit.wallet(int(payload.get("balance", 0)))
			kit.hint(_line("paid") % int(payload.get("coins", 0)))
		"rubbed":
			var id := String(payload.get("id", ""))
			_rubbed[id] = true
			if bool(payload.get("again", false)) and _carvings.has(id):
				kit.hint(String(_carvings[id]["close"]))
			else:
				kit.hint(_line("rub_done"))
			_refresh_carvings()
		"rub_refused":
			match String(payload.get("reason", "")):
				"dark":
					var id := String(payload.get("id", ""))
					kit.hint(_dark_line(_carvings[id]) if _carvings.has(id) else _line("dark"))
				"charcoal":
					kit.hint(_line("rub_need"))
				"away":
					kit.hint(_line("rub_far"))
		"lily_picked":
			_picked[int(payload.get("k", -1))] = true
			kit.hint(_line("picked"))
			_refresh_lilies()
		"lily_refused":
			match String(payload.get("reason", "")):
				"closed":
					kit.hint(_line("lily_gone"))
				"picked":
					_picked[int(payload.get("k", -1))] = true
					kit.hint(_line("lily_again"))
		"lilies":
			_set_lilies(payload.get("lilies", []))
			if _laying:
				_laying = false
				kit.hint(_line("laid"))
		"lay_refused":
			match String(payload.get("reason", "")):
				"shut":
					kit.hint(_line("lay_shut"))
				"lily":
					_laying = false
					kit.hint(_line("lay_need"))
		"tally":
			_tally = { "n": int(payload.get("n", 0)), "two": int(payload.get("two", 0)) }
			if (payload.get("by", []) as Array).has(_me()):
				_mine = true
				if _marks != null:
					_marks.visible = true


# ── THE RUIN, PAINTED BY LIGHT ───────────────────────────────────────────────────────────────────────────
# A trial (docs/world-mediums-design.md): every hall, and the wood outside, drawn as pictures whose lights burn as the world's own do.
# Off unless Developer mode switches it on, and not in the web build, whose exports leave its pictures out.

const DOOR_TALL := 1.42           # a ward's door stands this many units high (figures.py), and goes down as far
const DOOR_DOWN := 29.1           # the same in px on the screen
const SINK_S := 1.6


## The Procession's stones glowing over the picture's own.
class LitStones extends Node2D:
	var of: Views.FlagstoneView
	var _any := false

	func _process(_delta: float) -> void:
		var any := false
		for g in of.glow:
			any = any or g > 0.0
		if any or _any:
			queue_redraw()
		_any = any

	func _draw() -> void:
		for i in of.glow.size():
			var g := of.glow[i]
			if g > 0.0:
				var c := RuProcession.stone_pos(i / 2, i % 2, of.cfg)
				for k in 4:
					var r := Vector2(24 - k * 4, 18 - k * 4)
					draw_rect(Rect2(c - r * 0.5 - Vector2(2, 1), r + Vector2(4, 2)), Color(1.0, 0.58, 0.24, 0.11 * g))


func lit_label() -> String:
	if not LitHalls.ready_for(LitHalls.RUIN):
		return ""
	return "The Ruin in pixel art (dev)" if _lit != null else "The Ruin painted by light (dev)"


func toggle_lit() -> void:
	show_lit(_lit == null)
	DevMode.remember_pixel_ruin(_lit == null)


func put_lit_away() -> void:
	show_lit(false)


func lit_halls() -> LitHalls:
	return _lit


func show_lit(on: bool) -> void:
	if on == (_lit != null) or (on and not LitHalls.ready_for(LitHalls.RUIN)):
		return
	if not on:
		_lit.put_away()
		_lit = null
		for s in _columns + [_rite_glow]:
			if s != null:
				(s as Sprite2D).z_index = 3
		_mark_over(false)
		return
	_lit = LitHalls.new()
	_lit.name = "LitRuin"
	_lit.level_of = _lit_level
	_lit.flames_carried = _flames_about
	_lit.things = kit.host.pickup_views
	_lit.pieces = _lit_pieces
	_lit.beam_now = _lit_beam
	if kit.presence != null:
		_lit.actors = kit.presence.remote_actors
	kit.host.add_child(_lit)
	_lit.setup(LitHalls.RUIN, kit.player, kit.companion, kit.scenery, kit.world_art, kit.host.get_node_or_null("DayTint"))
	if _stones != null:
		var g := LitStones.new()
		g.of = _stones
		g.z_index = 2
		g.material = CanvasItemMaterial.new()
		(g.material as CanvasItemMaterial).blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_lit.add_child(g)
	for s in _columns:
		(s as Sprite2D).z_index = LitHalls.Z_FLAT
	_mark_over(true)
	_sinks.clear()


## The fresh marks on the tally stone, over the picture of it.
func _mark_over(on: bool) -> void:
	if _marks != null:
		_marks.z_as_relative = not on
		_marks.z_index = LitHalls.Z_FLAT if on else 0


## How brightly each of a room's lights burns, by the world's own state.
func _lit_level(room: String, which: String) -> float:
	if _by_id.has(which):
		match _stage(_by_id[which]):
			RuKeeping.Stage.COLD: return 0.0
			RuKeeping.Stage.LOW: return 0.55
		return 1.0
	match which:
		"rite": return 1.0 if _rite_until > local_ms() else 0.0
		"brazier": return 1.0 if _ward_open("cistern_light") else 0.0
		"ember":                      # one coal, until it's breathed on
			var it := _piece("cistern_ember")
			return 1.0 if bool(it.get("opened", false)) else 0.35
		"sky": return 0.42 if room == "cistern" and not _ward_open("cistern_light") else 1.0
	return 1.0


func _piece(id: String) -> Dictionary:
	for it: Dictionary in kit.world_art.pieces():
		if it["id"] == id:
			return it
	return {}


var _portals: Array = []
var _portals_of := -1


## The pieces that move or change, for LitHalls: the wards' doors and gaps, plates, the wedge, the last Warden's lantern, the lilies.
func _lit_pieces() -> Array:
	var out: Array = []
	var dt := clampf((Time.get_ticks_msec() - _sink_ms) / 1000.0, 0.0, 0.2)
	_sink_ms = Time.get_ticks_msec()
	var k := 0
	for it: Dictionary in kit.world_art.pieces():
		k += 1
		if bool(it.get("hidden", false)) or bool(it.get("taken", false)):
			continue
		var on := bool(it.get("opened", false))
		var id := "%s%d" % [it["type"], k]
		match String(it["type"]):
			"slab", "nook":
				var r: Rect2 = it["crect"]
				if r.size == Vector2.ZERO:
					continue
				var down: float = _sinks.get(id, 1.0 if on else 0.0)     # (as it is found; after that it takes its time)
				down = move_toward(down, 1.0 if on else 0.0, dt / SINK_S)
				_sinks[id] = down
				var slab := String(it["type"]) == "slab"
				if not slab and down >= 1.0:
					continue
				out.append({ "id": id, "sheet": "door_" + String(it["look"]) if slab else "nook", "pos": Vector2(r.get_center().x, r.end.y),
					"sink": smoothstep(0.0, 1.0, down) * (DOOR_DOWN if slab else 40.0), "tall": DOOR_TALL if slab else 1.2, "flat": down > 0.55 })
			"plate":
				out.append({ "id": id, "sheet": "plate", "pos": it["pos"], "frame": 1 if on else 0, "tall": 0.1, "flat": true })
			"wedge":
				out.append({ "id": id, "sheet": "wedge", "pos": (it["pos"] as Vector2) + Vector2(0, 4) })
			"warden_lantern":
				out.append({ "id": id, "sheet": "lantern", "pos": (it["pos"] as Vector2) + Vector2(0, 8) })
	if _portals_of != kit.scenery.get_child_count():      # (the way out opens in the middle of things; looking every frame would be felt)
		_portals_of = kit.scenery.get_child_count()
		_portals = kit.scenery.get_children().filter(func(c: Node) -> bool: return c is PortalView)
	for n in _portals:
		if is_instance_valid(n):
			out.append({ "id": n.name, "sheet": "portal", "pos": (n as PortalView).position + Vector2(0, 8), "swirl": (n as PortalView).color })
	for l in _lilies:
		var v: Views.LilyView = l["view"]
		out.append({ "id": "lily%d" % int(l["k"]), "sheet": "lily", "pos": l["at"], "frame": maxi(0, v.frame) })
	if _laid != null:
		for i in _laid.count:
			var x := (-1.0 if i % 2 == 0 else 1.0) * (6.0 + float(i / 2) * 9.0) if i > 0 else 0.0
			out.append({ "id": "laid%d" % i, "sheet": "lily", "pos": _foot + Vector2(x, 12.0 - float(i / 2) * 2.0), "frame": 2 })
	return out


## The light that moves round the Grove.
func _lit_beam() -> Vector4:
	if _grove.is_empty():
		return Vector4(0, 0, 0, 0)
	var at := RuGroveLight.position(now_ms(), _grove)
	return Vector4(at.x, at.y, 2.3, 1.5)


## Every flame a companion is carrying: yours, and any friend's.
func _flames_about() -> Array:
	var out: Array = []
	if kit.companion != null and (carrying() or _has_ember()):
		out.append(_flame_at(kit.companion))
	if kit.presence != null:
		for a in kit.presence.remote_actors():
			if a is CompanionView and (a as Node).has_node("CarriedLight"):
				out.append(_flame_at(a))
	for it: Dictionary in kit.world_art.pieces():      # the last Warden's lantern, burning again
		if it["type"] == "warden_lantern" and bool(it.get("opened", false)) and not bool(it.get("hidden", false)):
			out.append([(it["pos"] as Vector2) + Vector2(-6, 8), 34.0, 0.8])
	return out


## Whether your companion is carrying the Cistern's mote.
func _has_ember() -> bool:
	return kit.presence != null and kit.presence.local_carry() == "ember"


func _flame_at(c: CompanionView) -> Array:
	var face: Vector2 = c.velocity.normalized() if c.velocity.length() > 6.0 else c.reflection_pose().get("look", Vector2.DOWN)
	return [c.position + face * 15.0, 26.0, 1.0]
