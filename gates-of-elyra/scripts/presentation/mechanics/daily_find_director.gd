class_name DailyFindDirector
extends WorldKitDirector
## THE WORLD KIT's DAILY FINDS (docs/world-kit.md, "A daily find"): small somethings waiting at a few places, worth a
## few coins (and maybe one of the world's own items) once a UTC day. Generalised from Dozewood's dream-lanterns and the
## Sleepwalker's gift; the server is Server.DailyFinds (`daily_find` -> `daily_find_ok` / `daily_find_refused`).
##
## The spec's `hangout.daily_finds` is a list of finds. Each has `key`, `spots` ([[x, y], ...]), a `rule` (DayClock.pick:
## which spots are live today, the same on every screen and the server) and its payout (the server's), plus what only
## the client reads:
##   label, lore           the examine bubble's name and what Examine says before it's taken;
##   look                  { sprite (res path), foot [x, y] (px from the sprite's top-left to its ground point), or
##                         icon (an ItemIcon key, default the item's key, else "coin"), size, glow [r, g, b] };
##   show                  "always" (default: there while it's live), or "together" (only once you AND your companion
##                         have come within `show_within` px of it: walking there together finds it), or "near"
##                         (once you come within `show_within`, default 140);
##   verb, icon            what Use says beside it (default "Take", the look's icon);
##   notice                your companion notices a live one this near you, now and then (0: never; default 180);
##   lines                 { found, given ("%d" the coins; "{item}" the item's name), already, not_today, away }.
##
## What it knows locally: which finds you've had today (from the server's answers, kept for this session), so a find
## you've taken stays gone when you come back. After a restart a taken one shows again; touching it says "already".
##
## Cost: nothing per frame but a timer. Every STEP s: (only if you've moved) which hidden "together"/"near" spots now
## show, and the companion's notice; every 30 s, today's spots again (the UTC day may have turned). Views are static
## drawings (redrawn only when shown or hidden).

const STEP := 0.5
const MOVE := 6.0
const DAY_CHECK := 30.0
const TAP_SLACK := 14.0
const NOTICE_GAP := 20.0
const NOTICE_CHANCE := 0.4
const DEFAULT_LINES := {
	"given": "You take it. %d coins{item}.",
	"already": "You've had this one today. It will be back tomorrow.",
	"not_today": "Whatever was here has gone for today.",
	"away": "Walk up to it to take it.",
}

## Finds taken today, kept across world hops this session: "<world>:<key>:<day>" (and ":<spot>" for per-spot finds).
static var _had: Dictionary = {}


## Whether a find was taken (or refused as already had) today this session: `world` is the spec's short name, `day`
## the UTC day (and `spot` for a per-spot find). For a world's own director that follows one of its finds.
static func had_today(world: String, key: String, day: int, spot: int = -1) -> bool:
	var k := "%s:%s:%d" % [world, key, day]
	return _had.has(k + (":%d" % spot) if spot >= 0 else k)

## How a claim is sent (a smoke test swaps in its own).
var send_claim: Callable = func(key: String, spot: int) -> void: Net.send_daily_find(key, spot)

var _world := ""
var _finds: Array = []      # [{ key, spots: [Vector2], rule, reach, show, show_within, label, lore, look, lines, verb, icon, per, notice }]
var _live: Array = []       # [{ find: int, spot: int, entry: Dictionary, view: Node2D, shown: bool }]
var _day := -2147483648
var _acc := 0.0
var _day_acc := 0.0
var _asked_at := Vector2.INF
var _near := -1             # index into _live of the shown find in reach (Use), or -1
var _since_notice := INF
var _wait := 0.0
var _rng := RandomNumberGenerator.new()


func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	_rng.randomize()
	Net.daily_find_ok.connect(_on_ok)
	Net.daily_find_refused.connect(_on_refused)


func configure(data: Dictionary) -> void:
	_clear()
	_finds = []
	_world = String(data.get("world_id", ""))
	var list: Variant = (data.get("hangout", {}) as Dictionary).get("daily_finds", [])
	if not list is Array:
		return
	for f in list:
		if not f is Dictionary or String((f as Dictionary).get("key", "")) == "":
			continue
		var spots: Array = []
		for p in (f as Dictionary).get("spots", []):
			if p is Array and (p as Array).size() >= 2:
				spots.append(WorldData.to_vec2(p))
		if spots.is_empty():
			continue
		var lines := DEFAULT_LINES.duplicate()
		lines.merge((f as Dictionary).get("lines", {}), true)
		var look: Dictionary = (f as Dictionary).get("look", {})
		var item := String((f as Dictionary).get("item", ""))
		_finds.append({
			"key": String(f["key"]), "spots": spots, "rule": (f as Dictionary).get("rule", {}),
			"reach": float((f as Dictionary).get("reach", 70.0)), "per": String((f as Dictionary).get("per", "day")),
			"show": String((f as Dictionary).get("show", "always")), "show_within": float((f as Dictionary).get("show_within", 140.0)),
			"companion_within": float((f as Dictionary).get("companion_within", 160.0)),
			"label": String((f as Dictionary).get("label", "something small")), "lore": String((f as Dictionary).get("lore", "")),
			"look": look, "lines": lines, "item": item, "item_name": String((f as Dictionary).get("item_name", item.replace("_", " "))),
			"verb": String((f as Dictionary).get("verb", "Take")),
			"icon": String((f as Dictionary).get("icon", look.get("icon", item if item != "" else "coin"))),
			"notice": float((f as Dictionary).get("notice", 180.0)),
		})
	_day_acc = DAY_CHECK
	_refresh_day()


func active() -> bool:
	return not _finds.is_empty()


## The live spots today, for tests: [{ key, spot, pos, shown }].
func live() -> Array:
	var out: Array = []
	for l in _live:
		out.append({ "key": _finds[int(l["find"])]["key"], "spot": int(l["spot"]), "pos": (l["entry"] as Dictionary)["pos"],
			"shown": bool(l["shown"]) })
	return out


func update(delta: float) -> void:
	if _finds.is_empty():
		return
	_wait = maxf(0.0, _wait - delta)
	_since_notice += delta
	_day_acc += delta
	if _day_acc >= DAY_CHECK:
		_refresh_day()
	_acc += delta
	if _acc < STEP:
		return
	_acc = 0.0
	var p := kit.player.position
	if p.distance_squared_to(_asked_at) < MOVE * MOVE:
		return
	_asked_at = p
	_look_round(p)


## Today's spots (again, if the UTC day has turned): build their entries and views.
func _refresh_day() -> void:
	_day_acc = 0.0
	var day := DayClock.day_of(Net.server_unix_ms())
	if day == _day:
		return
	_clear()
	_day = day
	for fi in _finds.size():
		var f: Dictionary = _finds[fi]
		for si in DayClock.pick(day, (f["spots"] as Array).size(), f["rule"]):
			if _had.has(_had_key(f, si)):
				continue
			var pos: Vector2 = f["spots"][si]
			var entry := {
				"pos": pos, "label": f["label"], "id": "daily_%s_%d" % [f["key"], si], "tags": ["small", "odd"], "kind": "prop",
				"render_index": -1, "lore": f["lore"], "affordances": {}, "form_effects": {}, "flare": false,
				"daily_find": f["key"], "daily_spot": si, "_taken": true,
			}
			kit.interactables.append(entry)
			var view := DailyFindView.new()
			view.name = "DailyFind_%s_%d" % [f["key"], si]
			view.position = pos
			view.setup(f["look"], String(f["icon"]))
			view.modulate.a = 0.0
			kit.scenery.add_child(view)
			_live.append({ "find": fi, "spot": si, "entry": entry, "view": view, "shown": false })
	_asked_at = Vector2.INF
	_look_round(kit.player.position)


func _clear() -> void:
	for l in _live:
		(l["entry"] as Dictionary)["_taken"] = true
		if is_instance_valid(l["view"]):
			(l["view"] as Node).queue_free()
	_live = []
	_near = -1
	_day = -2147483648


func _had_key(f: Dictionary, spot: int) -> String:
	var k := "%s:%s:%d" % [_world, f["key"], _day]
	return k + (":%d" % spot) if String(f["per"]) == "spot" else k


## Show what should show from here; pick the one Use would take; maybe let the companion notice one.
func _look_round(p: Vector2) -> void:
	var changed := false
	_near = -1
	var best := INF
	for i in _live.size():
		var l: Dictionary = _live[i]
		var f: Dictionary = _finds[int(l["find"])]
		var at: Vector2 = (l["entry"] as Dictionary)["pos"]
		if not bool(l["shown"]):
			var show := String(f["show"])
			var ok := show == "always" \
				or (show == "near" and p.distance_to(at) <= float(f["show_within"])) \
				or (show == "together" and p.distance_to(at) <= float(f["show_within"]) and kit.companion.position.distance_to(at) <= float(f["companion_within"]))
			if ok:
				_show(l, show != "always")
				changed = true
		if bool(l["shown"]):
			var d := p.distance_to(at)
			if d <= float(f["reach"]) - 6.0 and d < best:
				best = d
				_near = i
	if changed:
		kit.invalidate_nearest()
	_maybe_notice(p)


func _show(l: Dictionary, say: bool) -> void:
	l["shown"] = true
	(l["entry"] as Dictionary)["_taken"] = false
	var view: Node2D = l["view"]
	var tw := view.create_tween()
	tw.tween_property(view, "modulate:a", 1.0, 0.8 if say else 0.0)
	if say:
		kit.hint(String((_finds[int(l["find"])]["lines"] as Dictionary).get("found", "")))
		kit.companion.notify_interaction((l["entry"] as Dictionary)["pos"], String((l["entry"] as Dictionary)["id"]), ["small", "odd"])


func _hide(l: Dictionary) -> void:
	l["shown"] = false
	(l["entry"] as Dictionary)["_taken"] = true
	var view: Node2D = l["view"]
	if is_instance_valid(view):
		var tw := view.create_tween()
		tw.tween_property(view, "modulate:a", 0.0, 0.6)
	kit.invalidate_nearest()


func _maybe_notice(p: Vector2) -> void:
	if _since_notice < NOTICE_GAP or not kit.companion.is_met() or kit.player.is_sitting():
		return
	for l in _live:
		var f: Dictionary = _finds[int(l["find"])]
		var at: Vector2 = (l["entry"] as Dictionary)["pos"]
		if bool(l["shown"]) and float(f["notice"]) > 0.0 and p.distance_to(at) <= float(f["notice"]):
			_since_notice = 0.0
			if _rng.randf() <= NOTICE_CHANCE:
				kit.companion.glance_toward(at + Vector2(0, -8))
				kit.companion.notify_interaction(at, String((l["entry"] as Dictionary)["id"]), ["small", "odd"])
			return


func on_entry(entry: Dictionary) -> bool:
	if not entry.has("daily_find"):
		return false
	var l := _find_live(String(entry["daily_find"]), int(entry["daily_spot"]))
	if l.is_empty() or not bool(l["shown"]):
		return true
	var f: Dictionary = _finds[int(l["find"])]
	if kit.player.position.distance_to(entry["pos"]) > float(f["reach"]) + TAP_SLACK:
		kit.hint(String((f["lines"] as Dictionary).get("away", "")))
		return true
	_claim(l)
	return true


func place_action() -> Dictionary:
	if _near < 0 or _near >= _live.size() or _wait > 0.0 or kit.player.is_sitting():
		return {}
	var f: Dictionary = _finds[int(_live[_near]["find"])]
	return { "verb": f["verb"], "icon": f["icon"], "rank": 1 }


func place_look() -> void:
	if _near < 0 or _near >= _live.size():
		return
	var l: Dictionary = _live[_near]
	if kit.player.position.distance_to((l["entry"] as Dictionary)["pos"]) > float(_finds[int(l["find"])]["reach"]) - 6.0:
		_near = -1
		_asked_at = Vector2.INF   # (a step back may bring it into reach again)


func place_use() -> void:
	if _near >= 0 and _near < _live.size():
		_claim(_live[_near])


func _claim(l: Dictionary) -> void:
	if _wait > 0.0:
		return
	_wait = 3.0
	var f: Dictionary = _finds[int(l["find"])]
	var lore := String(f["lore"])
	if lore != "":
		kit.hint(lore)
	kit.world_art.pulse_interactable(-1)
	send_claim.call(String(f["key"]), int(l["spot"]))


func _find_live(key: String, spot: int) -> Dictionary:
	for l in _live:
		if _finds[int(l["find"])]["key"] == key and int(l["spot"]) == spot:
			return l
	return {}


## Taken (or already had today): every spot of the find goes (or just this spot, for a per-spot find).
func _mark_had(key: String, spot: int) -> void:
	for l in _live:
		var f: Dictionary = _finds[int(l["find"])]
		if f["key"] != key or (String(f["per"]) == "spot" and int(l["spot"]) != spot):
			continue
		_had[_had_key(f, int(l["spot"]))] = true
		if bool(l["shown"]) or not bool((l["entry"] as Dictionary)["_taken"]):
			_hide(l)
		else:
			(l["entry"] as Dictionary)["_taken"] = true
		l["shown"] = false
	_near = -1
	_asked_at = Vector2.INF


func _on_ok(key: String, spot: int, coins: int, item: String, count: int, balance: int) -> void:
	var l := _find_live(key, spot)
	if l.is_empty():
		return
	_wait = 0.0
	var f: Dictionary = _finds[int(l["find"])]
	var line := String((f["lines"] as Dictionary).get("given", ""))
	var item_part := "" if item == "" else (" and %s" % (String(f["item_name"]) if count <= 1 else "%d %s" % [count, f["item_name"]]))
	line = line.replace("{item}", item_part)
	if line.contains("%d"):
		line = line % coins
	kit.hint(line)
	kit.wallet(balance)
	kit.companion.notify_interaction((l["entry"] as Dictionary)["pos"], String((l["entry"] as Dictionary)["id"]), ["small", "odd"])
	_mark_had(key, spot)


func _on_refused(key: String, spot: int, reason: String) -> void:
	var l := _find_live(key, spot)
	if l.is_empty():
		return
	_wait = 0.0
	var f: Dictionary = _finds[int(l["find"])]
	match reason:
		"given":
			kit.hint(String((f["lines"] as Dictionary).get("already", "")))
			_mark_had(key, spot)
		"not_today":
			kit.hint(String((f["lines"] as Dictionary).get("not_today", "")))
			_mark_had(key, spot)
		"away":
			kit.hint(String((f["lines"] as Dictionary).get("away", "")))


## A find, drawn: its sprite standing on its ground point, or a small icon with a soft glow under it. Static: drawn once.
class DailyFindView extends Node2D:
	var _icon := "coin"
	var _size := 14.0
	var _glow := Color(0, 0, 0, 0)

	func setup(look: Dictionary, icon: String) -> void:
		_icon = icon
		_size = float(look.get("size", 14.0))
		if look.has("glow"):
			var g := WorldData.to_color(look["glow"])
			_glow = Color(g.r, g.g, g.b, float(look.get("glow_alpha", 0.35)))
		var path := String(look.get("sprite", ""))
		if path != "" and ResourceLoader.exists(path):
			var tex: Texture2D = load(path)
			var spr := Sprite2D.new()
			spr.texture = tex
			spr.centered = false
			var foot: Variant = look.get("foot", null)
			var f := WorldData.to_vec2(foot) if foot is Array else Vector2(tex.get_width() * 0.5, tex.get_height())
			var k := HiArt.scale_of(path)   # ("foot" is in world px)
			if k < 1.0:
				spr.scale = Vector2(k, k)
				spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				if not (foot is Array):
					f *= k
			spr.position = -f
			add_child(spr)
			_icon = ""
		queue_redraw()

	func _draw() -> void:
		if _glow.a > 0.0:
			SoftGlow.draw(self, Vector2(0, -_size * 0.4), _size * 1.6, _glow, 0.8)
		if _icon != "":
			draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.4))
			draw_circle(Vector2.ZERO, _size * 0.45, Color(0, 0, 0, 0.14))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			ItemIcon.draw(self, _icon, "", Vector2(0, -_size * 0.5), _size)
