class_name ShopPanel
extends GridSheet
## A SHOP'S WINDOW (docs/shops-kit.md): what it sells and makes, and what it will buy from you, as two tabs. A picture for each
## thing with its price; tap one and the pane says what it is and what to bring, over one big button. One window for all of
## them: everything in it comes from the server (Server.Shops.view), so a new shop needs nothing here.
##
## A thing to WEAR (an entry with "unlock": "hat:straw") is pictured ON YOU, and once it's yours it can be put on from here.
##
## A tool goes straight onto the item bar if there's room (the server does it). When the bar is FULL the bar's five slots show here,
## so you can say where it goes there and then, or leave it in the bag.

var shop_id := ""
var shop_name := ""
var host: Node

var _shop: Dictionary = {}
var _selling := false
var _busy := false
var _says: Label
var _coins: Label
var _tabs: HBoxContainer
var _picks := { false: "", true: "" }   # what's picked on each tab, so flipping between them keeps your place
var _bought := ""                       # the key of what was just handed over, until we know whether it's on the bar
var _placing: Dictionary = {}           # the tool the full bar had no room for, while its slots show
var _placed := ""                       # what the slot tap did with it


func _build() -> void:
	eyebrow(shop_name)
	_says = heading("...")
	_says.add_theme_font_size_override("font_size", 15)
	_coins = UiStyle.label("", 15, UiStyle.GEM_GOLD, 700)
	_coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_side.add_child(_coins)
	_tabs = HBoxContainer.new()
	header_side.add_child(_tabs)
	build_split()
	Net.shop_received.connect(_on_shop)
	Net.shop_done.connect(_on_done)
	Net.shop_refused.connect(_on_refused)
	Net.sold.connect(_on_sold)
	Net.inventory_received.connect(func(_i: Array) -> void: refresh_soon())
	Net.hotbar_received.connect(_on_hotbar)
	Net.shop_open(shop_id)


func say(line: String) -> void:
	_says.text = line


func _on_shop(shop: Dictionary) -> void:
	if String(shop.get("id", "")) != shop_id:
		return
	var first := _shop.is_empty()
	_shop = shop
	_busy = false
	if first:
		say("\"%s\"" % String(shop.get("greeting", "")))
		_selling = (shop.get("entries", []) as Array).is_empty()
		_fill_all()
	else:
		refresh_soon()


## The items you carry that this shop pays for: [{ item, coins }].
func _wanted() -> Array:
	var buys: Dictionary = _shop.get("buys", {})
	var prices: Dictionary = {}
	for p: Dictionary in buys.get("prices", []):
		prices[int(p["item_def_id"])] = int(p["coins"])
	var cats: Array = buys.get("categories", [])
	var out: Array = []
	for it in Net.inventory():
		if not (it is Dictionary) or int((it as Dictionary).get("quantity", 0)) <= 0:
			continue
		var id := int(it.get("item_def_id", 0))
		var sell: Variant = it.get("sell")
		if prices.has(id):
			out.append({ "item": it, "coins": prices[id] })
		elif String(it.get("category", "")) in cats and (sell is int or sell is float) and int(sell) > 0:
			out.append({ "item": it, "coins": int(sell) })
	return out


func _fill_all() -> void:
	if _shop.is_empty():
		return
	var balance := int(_shop.get("balance", 0))
	_coins.text = _coins_word(balance)
	var entries: Array = _shop.get("entries", [])
	var buys: Dictionary = _shop.get("buys", {})
	var takes: bool = not (buys.get("prices", []) as Array).is_empty() or not (buys.get("categories", []) as Array).is_empty()
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	if takes and not entries.is_empty():
		_tabs.add_child(CozySheet.tabs([["buy", "Buy"], ["sell", "Sell"]], "sell" if _selling else "buy", func(k: String) -> void: _tab(k == "sell")))
	picked = String(_picks[_selling])
	clear_tiles()
	var keys: Array = []
	if _selling:
		for w: Dictionary in _wanted():
			var it: Dictionary = w["item"]
			var key := str(int(it["item_def_id"]))
			keys.append(key)
			add_tile(key, String(it.get("name", "")), ItemIconView.of(it, ART), _coins_word(int(w["coins"])), UiStyle.GEM_GOLD, int(it.get("quantity", 1)))
		if keys.is_empty():
			note("You have nothing they're after just now.", left)
	else:
		for e: Dictionary in entries:
			keys.append(String(e["id"]))
			_entry_tile(e, balance)
		if keys.is_empty():
			note("Nothing on the shelves just yet.", left)
	pick(picked if picked in keys else (String(keys[0]) if not keys.is_empty() else ""))


func _tab(selling: bool) -> void:
	_selling = selling
	_placing = {}
	_fill_all()


func _on_tile(key: String) -> void:
	_placing = {}
	pick(key)


func pick(key: String) -> void:
	_picks[_selling] = key
	super(key)


func _entry(id: String) -> Dictionary:
	for e: Dictionary in _shop.get("entries", []):
		if String(e["id"]) == id:
			return e
	return {}


func _entry_tile(e: Dictionary, balance: int) -> void:
	var coins := int(e.get("coins", 0))
	var caption := "Free" if coins == 0 else _coins_word(coins)
	var colour := UiStyle.GEM_GOLD
	var dim := false
	if e.has("special"):
		caption = String(e.get("name", ""))
		colour = UiStyle.INK_STRONG
	elif bool(e.get("owned", false)):
		caption = "Wearing" if _wearing(e) else "Yours"
		colour = UiStyle.EYEBROW
	elif _short_of(e, balance) != "":
		colour = UiStyle.MUTED
		dim = true
	add_tile(String(e["id"]), String(e.get("name", "")), _picture(e, ART), caption, colour, int(e.get("count", 1)), dim)


## The entry's picture: you, wearing it, or the thing itself.
func _picture(e: Dictionary, px: float) -> Control:
	if String(e.get("unlock", "")) != "" and _my_look().size() > 0:
		return _on_you(e, px)
	return ItemIconView.of(e, px)


## What stands between you and having it, said gently ("" for nothing).
func _short_of(e: Dictionary, balance: int) -> String:
	for n: Dictionary in e.get("needs", []):
		var short := int(n["quantity"]) - _have(int(n["item_def_id"]))
		if short > 0:
			return "Bring %d more %s" % [short, String(n.get("name", "")).to_lower()]
	return "Not quite enough coins" if balance < int(e.get("coins", 0)) else ""


func _fill_detail(key: String) -> void:
	if not _placing.is_empty():
		_fill_placing()
	elif _selling:
		_fill_sell(key)
	else:
		_fill_buy(_entry(key))


func _fill_buy(e: Dictionary) -> void:
	if e.is_empty():
		return
	var id := String(e["id"])
	var needs: Array = e.get("needs", [])
	var coins := int(e.get("coins", 0))
	var balance := int(_shop.get("balance", 0))
	var owned := bool(e.get("owned", false))
	var wear := String(e.get("unlock", ""))
	var count := int(e.get("count", 1))
	var price := _coins_word(coins) if coins > 0 else "No charge"
	if e.has("special"):
		price = ""
	elif owned:
		price = "Yours already" if wear != "" else "Yours"
	about(_picture(e, 46.0), String(e.get("name", "")) + ("  x%d" % count if count > 1 else ""), price,
		UiStyle.GEM_GOLD if not owned and balance >= coins else UiStyle.LABEL)
	var desc := String(e.get("desc", "")) if String(e.get("desc", "")) != "" else String(e.get("line", ""))
	if desc != "":
		note(desc, pane, UiStyle.INK_SOFT)
	if not needs.is_empty() and not owned:
		_needs(needs)
	if e.has("special"):
		act_button("Look", func() -> void: _special(String(e["special"])))
	elif wear != "" and owned:
		var on := _wearing(e)
		var put := act_button("Wearing" if on else "Put it on", _put_on.bind(e))
		put.name = "PutOn_" + id
		put.disabled = on
	elif owned:
		act_button("You have one", func() -> void: pass).disabled = true
	else:
		var short := _short_of(e, balance)
		var b := act_button(short if short != "" else (("Make it" if not needs.is_empty() else "Buy") + ("" if coins == 0 else " for %s" % _coins_word(coins))), func() -> void: _buy(id))
		b.name = "Buy_" + id
		b.disabled = short != ""


## What to bring, one line each: its picture, its name, and how many of them you have.
func _needs(needs: Array) -> void:
	section("Bring", pane)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 3)
	pane.add_child(list)
	for n: Dictionary in needs:
		var need := int(n["quantity"])
		var have := mini(_have(int(n["item_def_id"])), need)
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 8)
		one.add_child(ItemIconView.of(n, 20.0))
		var l := UiStyle.label(String(n.get("name", "")), UiStyle.BODY, UiStyle.INK_STRONG, 600)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		one.add_child(l)
		one.add_child(UiStyle.label("%d of %d" % [have, need], UiStyle.BODY, UiStyle.EYEBROW if have >= need else UiStyle.DANGER, 700))
		list.add_child(one)


func _my_look() -> Dictionary:
	return host.my_look() if host != null and host.has_method("my_look") else {}


## Your look with this on: its field set, and a hat in the colour the shop shows it in.
func _with(e: Dictionary) -> Dictionary:
	var look := _my_look().duplicate()
	var part := String(e.get("unlock", "")).split(":")
	if part.size() == 2:
		look[part[0]] = part[1]
		if part[0] == "hat":
			look["hat_color"] = "#" + FishingDirector.color_of(e.get("color")).to_html(false)
	return look


func _wearing(e: Dictionary) -> bool:
	var part := String(e.get("unlock", "")).split(":")
	return part.size() == 2 and String(_my_look().get(part[0], "")) == part[1]


## A little picture of you wearing it.
func _on_you(e: Dictionary, px: float) -> Control:
	var thumb := RigThumb.new()
	var field := String(e.get("unlock", "")).get_slice(":", 0)
	thumb.crop = "head" if field == "hat" else ("lower" if field == "bottom" else "full")
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.custom_minimum_size = Vector2(px, px)
	thumb.size = thumb.custom_minimum_size
	thumb.show_look.call_deferred(_with(e))
	return thumb


func _put_on(e: Dictionary) -> void:
	if host != null and host.has_method("wear"):
		host.wear(_with(e))
		say("\"Oh, yes. That's you.\"")
		refresh_soon()


static func _have(item_def_id: int) -> int:
	return int(SlotPicker.item_of(item_def_id).get("quantity", 0))


static func _coins_word(n: int) -> String:
	return "%d coin%s" % [n, "" if n == 1 else "s"]


func _fill_sell(key: String) -> void:
	for w: Dictionary in _wanted():
		var it: Dictionary = w["item"]
		var id := int(it["item_def_id"])
		if str(id) != key:
			continue
		var coins := int(w["coins"])
		var q := int(it.get("quantity", 1))
		about(ItemIconView.of(it, 52.0), String(it.get("name", "")), "You have %d, %s each" % [q, _coins_word(coins)] if q > 1 else _coins_word(coins), UiStyle.GEM_GOLD)
		if String(it.get("desc", "")) != "":
			note(String(it["desc"]), pane, UiStyle.INK_SOFT)
		if q == 1:
			act_button("Sell it for %s" % _coins_word(coins), func() -> void: _sell(id, 1)).name = "Sell_1"
			return
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		act.add_child(r)
		var one := act_button("Sell 1", func() -> void: _sell(id, 1), false, r)
		one.name = "Sell_1"
		var all := act_button("Sell all, %d" % (coins * q), func() -> void: _sell(id, 0), true, r)
		all.name = "Sell_all"
		all.size_flags_stretch_ratio = 1.7


## The bar was full when the tool was handed over: its slots, here and now.
func _fill_placing() -> void:
	var id := int(_placing.get("item_def_id", 0))
	about(ItemIconView.of(_placing, 52.0), String(_placing.get("name", "")), "Yours now")
	if _placed == "":
		note("Your item bar is full. Put it in a slot and what's there goes back to your bag.", pane, UiStyle.INK_SOFT)
	var s := SlotPicker.new()
	act.add_child(s)
	s.show_bar(_placed if _placed != "" else "Where should it go?", BagPanel.slot_of(id))
	s.slot_tapped.connect(func(slot: int) -> void:
		var said := SlotPicker.ask(_placing, slot)
		if said != "":
			_placed = said)
	var b := act_button("Done" if _placed != "" else "Leave it in the bag", func() -> void:
		_placing = {}
		refresh_detail.call_deferred(), _placed != "")
	b.name = "PlacingDone"


## The bar as the server has it now. After a purchase, this is when we know whether the new tool found a place on it.
func _on_hotbar(_slots: Array) -> void:
	if _bought != "":
		for it in Net.inventory():
			if it is Dictionary and String((it as Dictionary).get("key", "")) == _bought and String((it as Dictionary).get("category", "")) == "tool" \
					and BagPanel.slot_of(int(it["item_def_id"])) < 0 and HotbarPlan.is_full(Net.hotbar_slots()):
				_placing = it
				_placed = ""
		_bought = ""
	refresh_soon()


func _buy(entry: String) -> void:
	if not _busy:
		_busy = true
		Net.shop_buy(shop_id, entry)


func _sell(item_def_id: int, quantity: int) -> void:
	if not _busy:
		_busy = true
		Net.shop_sell(shop_id, item_def_id, quantity)


## Something with a window of its own (the carpenter's house): the world's controller opens it.
func _special(what: String) -> void:
	close()
	if host != null and host.has_method("open_shop_special"):
		host.open_shop_special(what)


func _on_done(deal: Dictionary) -> void:
	if String(deal.get("shop", "")) != shop_id:
		return
	_busy = false
	_shop["balance"] = int(deal.get("balance", 0))
	if host != null:
		host.set_wallet_balance(int(deal.get("balance", 0)))
	_chink("coin")
	var n := int(deal.get("count", 1))
	if deal.get("unlock") != null:
		say("\"There you are. Shall we try it on?\"")
		return
	_bought = String(deal.get("key", ""))
	say("\"There you are: %s%s.\"" % [String(deal.get("name", "")).to_lower(), " x%d" % n if n > 1 else ""])


func _on_sold(_id: int, quantity: int, coins: int, new_balance: int) -> void:
	_busy = false
	_shop["balance"] = new_balance
	_chink("coins")
	if host != null:
		host.set_wallet_balance(new_balance)
	say("\"%s for %s. Pleasure.\"" % [_coins_word(coins), "that" if quantity == 1 else "those"])
	refresh_soon()


## A coin on the counter, or a few into your hand.
func _chink(name: String) -> void:
	ActionSounds.play(host.get("_player") as Node2D if host != null else null, name)


func _on_refused(shop: String, _entry_id: String, reason: String) -> void:
	if shop != shop_id:
		return
	_busy = false
	match reason:
		"not_enough": say("\"You're a little short of the makings.\"")
		"insufficient_funds": say("\"Not quite enough coins, friend. It'll keep.\"")
		"have": say("\"You've one of those already.\"")
		"not_bought_here": say("\"Not my trade, that. Keep it.\"")
		"keeper_out", "away", "no_shop": close()
		_: say("\"Hm, something's off. Try again?\"")
