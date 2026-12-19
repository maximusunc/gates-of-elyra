class_name LingerlongBar
extends Node
## LINGERLONG's BAR (docs/worlds/lingerlong.md, "Drinks"), owned by the world's director (lingerlong.gd), which hands
## it taps, Use and the world's events. The rules are LoungeBar's (scripts/world, tested); the server decides
## (Server.Worlds.Lingerlong).
##
##   * Come up to the bar and Use says "Order" (or tap / examine the bartender): a sheet lists the drinks, today's
##     special a coin cheaper. What you can't pay is on the house.
##   * The server pours (`order` -> `order_ok`): the bartender turns to you, a glass slides along the counter, and the
##     drink is in your hand (your hotbar). Sit anywhere, in any world, and Use says "Sip" (TeaDirector, `sip_tea`
##     with the drink's key).
##   * Someone else orders (`ordered`): the bartender turns to them and pours for them too.
##
## Cost: nothing per frame but a distance to the counter when you've moved; the glass on the counter draws only while
## it slides.

const ANSWER_WAIT := 4.0
const NEAR := 70.0            # how near the counter's front Use offers "Order" (the server allows more)
const COUNTER_TOP := -36.0    # the glass stands this far above the counter's foot line
const GLASS_SECONDS := 2.6

var send_world: Callable = func(event: String, payload: Dictionary) -> void: Net.send_world(event, payload)

var kit: WorldKit
var _bar: Dictionary = {}
var _drinks: Array = []
var _lines: Dictionary = {}
var _special := ""
var _bartenders: Array = []        # the StandingPerson nodes behind the bar, found once
var _turn_backs: Dictionary = {}   # bartender node -> seconds until it turns back to the room
var _wait := 0.0
var _sheet: DrinkSheet = null
var _near := false
var _near_pos := Vector2.INF


func setup(k: WorldKit, bar: Dictionary) -> void:
	kit = k
	_bar = bar
	_drinks = LoungeBar.drinks(bar)
	_lines = bar.get("lines", {})
	_special = LoungeBar.special(kit.today(), bar)
	Net.world_event.connect(_on_world_event)


func active() -> bool:
	return not _drinks.is_empty()


func special() -> String:
	return _special


func update(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	for b in _turn_backs.keys():
		_turn_backs[b] = float(_turn_backs[b]) - delta
		if float(_turn_backs[b]) < 0.0:
			_turn_backs.erase(b)
			if is_instance_valid(b):
				_face(b, Vector2.DOWN)
	if kit.player == null:
		return
	var p := kit.player.position
	if p.distance_squared_to(_near_pos) > 16.0:
		_near_pos = p
		_near = LoungeBar.distance_to_counter(_bar, p) <= NEAR


## Use's offer at the bar.
func place_action() -> Dictionary:
	if not active() or not _near or _wait > 0.0 or _sheet != null:
		return {}
	return { "verb": "Order", "icon": "bar_glass", "rank": 3 }


func place_use() -> void:
	open_menu()


## The ids of the people behind the bar (the spec's `bartenders`, or the one `bartender`).
func bartender_ids() -> Array:
	var ids: Variant = _bar.get("bartenders", [])
	if ids is Array and not (ids as Array).is_empty():
		return ids
	return [String(_bar.get("bartender", "bartender"))]


## A tap or Examine on a bartender opens the drinks (true: it was one of them).
func on_entry(entry: Dictionary) -> bool:
	if not active() or not bartender_ids().has(String(entry.get("id", ""))):
		return false
	open_menu()
	return true


## The drinks sheet.
func open_menu() -> void:
	if not active() or _sheet != null:
		return
	if LoungeBar.distance_to_counter(_bar, kit.player.position) > NEAR + 60.0:
		kit.hint(String(_lines.get("away", "Come up to the bar to order.")))
		return
	var sheet := DrinkSheet.new()
	sheet.drinks = _drinks
	sheet.special = _special
	sheet.special_word = String(_lines.get("special", "Today's special"))
	sheet.balance = int(kit.host.call("wallet_balance")) if kit.host != null and kit.host.has_method("wallet_balance") else 0
	sheet.greeting = String(_lines.get("hello", ""))
	sheet.order = order
	_sheet = sheet
	sheet.closed.connect(func() -> void: _sheet = null)
	if kit.host != null and kit.host.has_method("open_sheet"):
		kit.host.open_sheet(sheet)
	_turn_to(kit.player.position)
	if kit.companion != null:
		kit.companion.notify_interaction(_bartender_pos(kit.player.position), "bartender", ["person", "warm"])


func order(key: String) -> void:
	if _wait > 0.0:
		return
	_wait = ANSWER_WAIT
	send_world.call("order", { "key": key })


func sheet() -> DrinkSheet:
	return _sheet


func _on_world_event(event: String, p: Dictionary) -> void:
	match event:
		"bar_state":
			var s := String(p.get("special", ""))
			if s != "":
				_special = s
		"order_ok":
			_wait = 0.0
			var key := String(p.get("key", ""))
			var name := _name_of(key)
			var on_house := int(p.get("paid", 0)) < int(p.get("price", 0))
			var line := String(_lines.get("on_house" if on_house else "poured", "The bartender pours you a %s."))
			kit.hint(line % name if line.contains("%s") else line)
			if p.has("balance"):
				kit.wallet(int(p["balance"]))
			_pour(key, kit.player.position)
			if _sheet != null and is_instance_valid(_sheet):
				var done := _sheet
				_sheet = null
				done.close()
		"order_refused":
			_wait = 0.0
			if String(p.get("reason", "")) == "away":
				kit.hint(String(_lines.get("away", "Come up to the bar to order.")))
			if _sheet != null and is_instance_valid(_sheet):
				_sheet.unbusy()
		"ordered":
			var by := String(p.get("by", ""))
			var who: Variant = kit.presence.peer_avatar(by) if kit.presence != null else null
			if who is Node2D:
				_pour(String(p.get("key", "")), (who as Node2D).position)


func _name_of(key: String) -> String:
	for d in _drinks:
		if String(d["key"]) == key:
			return String(d["name"])
	return "drink"


# ── the bartenders ──

func bartenders() -> Array:
	if not _bartenders.is_empty() or kit.scenery == null:
		return _bartenders
	for id in bartender_ids():
		var n := kit.scenery.get_node_or_null("StandingPerson_%s" % String(id))
		if n is Node2D:
			_bartenders.append(n)
	return _bartenders


## Whoever behind the bar is nearest `p` (null if nobody's drawn).
func nearest_bartender(p: Vector2) -> Node2D:
	var best: Node2D = null
	for b in bartenders():
		if is_instance_valid(b) and (best == null or absf((b as Node2D).position.x - p.x) < absf(best.position.x - p.x)):
			best = b
	return best


func _bartender_pos(p: Vector2) -> Vector2:
	var b := nearest_bartender(p)
	if b != null:
		return b.position
	var at: Variant = _bar.get("at", [0, 0])
	return Vector2(float(at[0]), float(at[1]))


func _face(b: Node2D, dir: Vector2) -> void:
	if b != null and b.has_method("set_remote_state"):
		b.call("set_remote_state", b.position, dir)


## The nearest one turns toward whoever they're serving, and back to the room a few seconds later.
func _turn_to(p: Vector2) -> void:
	var b := nearest_bartender(p)
	if b == null:
		return
	var d := p - b.position
	_face(b, Vector2(signf(d.x), 0.0) if absf(d.x) > absf(d.y) * 0.6 else Vector2.DOWN)
	_turn_backs[b] = 5.0


## A glass set on the counter in front of the bartender, sliding along to where the customer is.
func _pour(key: String, to: Vector2) -> void:
	_turn_to(to)
	var c: Variant = _bar.get("counter", null)
	var y := float(c[2]) if c is Array and (c as Array).size() >= 3 else _bartender_pos(to).y + 60.0
	var x0 := float(c[0]) if c is Array else to.x - 200.0
	var x1 := float(c[1]) if c is Array else to.x + 200.0
	var glass := CounterGlass.new()
	glass.name = "CounterGlass"
	glass.key = key
	glass.tint = TeaDirector.drink_color(key)
	glass.from = Vector2(_bartender_pos(to).x, y - 6.0)
	glass.to = Vector2(clampf(to.x, x0 + 10.0, x1 - 10.0), y - 6.0)
	glass.position = glass.from
	if kit.scenery != null:
		kit.scenery.add_child(glass)


## A glass sliding along the counter (y-sorted in the Scenery, a step in front of the counter's foot), then gone.
class CounterGlass extends Node2D:
	var key := ""
	var tint := Color.WHITE
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= GLASS_SECONDS:
			queue_free()
			return
		var t := clampf(_age / 0.9, 0.0, 1.0)
		position = from.lerp(to, 1.0 - pow(1.0 - t, 3.0))
		queue_redraw()

	func _draw() -> void:
		var a := minf(1.0, minf(_age / 0.2, (GLASS_SECONDS - _age) / 0.5))
		ItemIcon.draw_drink(self, key, Vector2(0, COUNTER_TOP + 6.0), 0.42, tint, a, 1.0)


## The drinks, as a sheet: the bartender's greeting, each drink with its blurb and what it costs today.
class DrinkSheet extends CozySheet:
	var drinks: Array = []
	var special := ""
	var special_word := "Today's special"
	var balance := 0
	var greeting := ""
	var order: Callable
	var _list: VBoxContainer
	var _busy := false

	func _build() -> void:
		width = 330.0
		eyebrow("The bar")
		heading("What'll it be?")
		if greeting != "":
			var t := note(greeting)
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var coins := note("You have %d coins." % balance, null, UiStyle.LABEL)
		coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list = VBoxContainer.new()
		_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_theme_constant_override("separation", 6)
		body.add_child(_list)
		var done := CozySheet.pill("Done", close, false, 10)
		done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(done)
		_fill()

	func unbusy() -> void:
		_busy = false
		_fill()

	func row_count() -> int:
		return drinks.size()

	## Order the drink at `i` (tests).
	func press(i: int) -> void:
		if i >= 0 and i < drinks.size():
			_order(String(drinks[i]["key"]))

	func _fill() -> void:
		if _list == null:
			return
		for c in _list.get_children():
			c.queue_free()
		for d in drinks:
			var key := String(d["key"])
			var price := LoungeBar.price_today(d, special)
			var pay := LoungeBar.paid(price, balance)
			var label := "On the house" if pay == 0 else ("%d coin" % pay if pay == 1 else "%d coins" % pay)
			var b := CozySheet.pill(label, func() -> void: _order(key), key == special, 10)
			b.disabled = _busy
			var sub := String(d.get("blurb", ""))
			if key == special:
				sub = special_word + ("  ·  " + sub if sub != "" else "")
			var r := BagPanel.item_row({ "key": key, "category": "drink", "color": TeaDirector.drink_color(key),
				"name": d.get("name", key), "quantity": 1 }, [b], sub)
			_list.add_child(r)

	func _order(key: String) -> void:
		if _busy or not order.is_valid():
			return
		_busy = true
		_fill()
		order.call(key)
