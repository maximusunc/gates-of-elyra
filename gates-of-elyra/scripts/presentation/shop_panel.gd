class_name ShopPanel
extends CozySheet
## A SHOP'S WINDOW (docs/shops-kit.md): what it sells and makes, and what it will buy from you, as two tabs. One window for all of
## them: everything in it comes from the server (Server.Shops.view), so a new shop needs nothing here.
##
## A thing to WEAR (an entry with "unlock": "hat:straw") is pictured ON YOU, and once it's yours it can be put on from here.

var shop_id := ""
var shop_name := ""
var host: Node

var _shop: Dictionary = {}
var _selling := false
var _busy := false
var _says: Label
var _coins: Label
var _tabs: HBoxContainer
var _list: VBoxContainer


func _build() -> void:
	width = 380.0
	body.custom_minimum_size.x = minf(width, get_viewport_rect().size.x - 32.0)
	eyebrow(shop_name)
	_says = heading("...")
	_coins = note("", null, UiStyle.LABEL)
	_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tabs = HBoxContainer.new()
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs.add_theme_constant_override("separation", 6)
	body.add_child(_tabs)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, minf(236.0, get_viewport_rect().size.y - 178.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)
	body.add_child(scroll)
	var done := CozySheet.pill("Done", close, false, 10)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(done)
	Net.shop_received.connect(_on_shop)
	Net.shop_done.connect(_on_done)
	Net.shop_refused.connect(_on_refused)
	Net.sold.connect(_on_sold)
	Net.inventory_received.connect(func(_i: Array) -> void: _fill())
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
	_fill()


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


func _fill() -> void:
	if _shop.is_empty():
		return
	var balance := int(_shop.get("balance", 0))
	_coins.text = "You have %d coin%s." % [balance, "" if balance == 1 else "s"]
	var entries: Array = _shop.get("entries", [])
	var buys: Dictionary = _shop.get("buys", {})
	var takes: bool = not (buys.get("prices", []) as Array).is_empty() or not (buys.get("categories", []) as Array).is_empty()
	for c in _tabs.get_children() + _list.get_children():
		c.queue_free()
	if takes and not entries.is_empty():
		_tabs.add_child(CozySheet.pill("Buy", _tab.bind(false), not _selling, 10))
		_tabs.add_child(CozySheet.pill("Sell", _tab.bind(true), _selling, 10))
	if _selling:
		_fill_sell()
		return
	if entries.is_empty():
		note("Nothing on the shelves just yet.", _list)
	for e: Dictionary in entries:
		_entry(e, balance)


func _tab(selling: bool) -> void:
	_selling = selling
	_fill()


func _entry(e: Dictionary, balance: int) -> void:
	var needs: Array = e.get("needs", [])
	var coins := int(e.get("coins", 0))
	var makes := not needs.is_empty()
	var can := balance >= coins
	for n: Dictionary in needs:
		can = can and _have(int(n["item_def_id"])) >= int(n["quantity"])
	var buttons: Array = []
	var id := String(e["id"])
	var wear := String(e.get("unlock", ""))
	if wear != "" and bool(e.get("owned", false)):
		buttons.append(UiStyle.label("Yours already", 8, UiStyle.LABEL, 700))
		var on := _wearing(e)
		var put := CozySheet.pill("Wearing" if on else "Put it on", _put_on.bind(e), not on, 9)
		put.name = "PutOn_" + id
		put.disabled = on
		buttons.append(put)
	elif e.has("special"):
		buttons.append(CozySheet.pill("Look", func() -> void: _special(String(e["special"])), true, 10))
	elif bool(e.get("owned", false)):
		buttons.append(UiStyle.label("Yours", 9, UiStyle.LABEL, 700))
	else:
		var b := CozySheet.pill("Make" if makes else "Buy", func() -> void: _buy(id), true, 10)
		b.name = "Buy_" + id
		b.disabled = not can
		buttons.append(b)
	var price := "" if e.has("special") else ("%d coin%s" % [coins, "" if coins == 1 else "s"] if coins > 0 else "No charge")
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 7)
	if wear != "" and _my_look().size() > 0:
		head.add_child(_on_you(e))
	else:
		head.add_child(ItemIconView.make(String(e.get("key", "")), String(e.get("category", "")), FishingDirector.color_of(e.get("color")), 26.0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	var count := int(e.get("count", 1))
	words.add_child(UiStyle.label(String(e.get("name", "")) + ("  x%d" % count if count > 1 else ""), 10, UiStyle.INK_STRONG, 700))
	var about := String(e.get("desc", "")) if String(e.get("desc", "")) != "" else String(e.get("line", ""))
	if about != "":
		note(about, words)
	head.add_child(words)
	if price != "" and not bool(e.get("owned", false)):
		var p := UiStyle.label(price, 9, UiStyle.INK_STRONG if balance >= coins else UiStyle.MUTED, 700)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(p)
	for b: Control in buttons:
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(b)
	_list.add_child(head)
	if makes and not bool(e.get("owned", false)):
		_list.add_child(_needs(needs))
	var rule := HSeparator.new()
	rule.modulate.a = 0.25
	_list.add_child(rule)


## "Bring: 3 wood (2 of 3), ..." as small pictures with counts.
func _needs(needs: Array) -> Control:
	var box := HFlowContainer.new()
	box.add_theme_constant_override("h_separation", 9)
	box.add_theme_constant_override("v_separation", 2)
	box.add_child(UiStyle.label("Bring", 8, UiStyle.MUTED, 600))
	for n: Dictionary in needs:
		var have := _have(int(n["item_def_id"]))
		var need := int(n["quantity"])
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 3)
		one.add_child(ItemIconView.make(String(n.get("key", "")), String(n.get("category", "")), FishingDirector.color_of(n.get("color")), 14.0))
		one.add_child(UiStyle.label("%s %d/%d" % [String(n.get("name", "")), mini(have, need), need], 8, UiStyle.INK_STRONG if have >= need else UiStyle.MUTED, 600))
		box.add_child(one)
	return box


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
func _on_you(e: Dictionary) -> Control:
	var thumb := RigThumb.new()
	var field := String(e.get("unlock", "")).get_slice(":", 0)
	thumb.crop = "head" if field == "hat" else ("lower" if field == "bottom" else "full")
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.custom_minimum_size = Vector2(36, 40)
	thumb.size = thumb.custom_minimum_size
	thumb.show_look.call_deferred(_with(e))
	return thumb


func _put_on(e: Dictionary) -> void:
	if host != null and host.has_method("wear"):
		host.wear(_with(e))
		say("\"Oh, yes. That's you.\"")
		_fill()


static func _have(item_def_id: int) -> int:
	for it in Net.inventory():
		if it is Dictionary and int((it as Dictionary).get("item_def_id", 0)) == item_def_id:
			return int((it as Dictionary).get("quantity", 0))
	return 0


func _fill_sell() -> void:
	var wanted := _wanted()
	for w: Dictionary in wanted:
		var it: Dictionary = w["item"]
		var id := int(it["item_def_id"])
		var coins := int(w["coins"])
		var q := int(it.get("quantity", 1))
		var buttons: Array = [CozySheet.pill("Sell 1", func() -> void: _sell(id, 1), false, 9)]
		if q > 1:
			buttons.append(CozySheet.pill("All (%d)" % (coins * q), func() -> void: _sell(id, 0), true, 9))
		_list.add_child(BagPanel.item_row(it, buttons, "%d coin%s each" % [coins, "" if coins == 1 else "s"]))
	var others: Array = []
	for p: Dictionary in (_shop.get("buys", {}) as Dictionary).get("prices", []):
		if _have(int(p["item_def_id"])) <= 0:
			others.append(p)
	if wanted.is_empty():
		note("You have nothing they're after just now.", _list)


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
	say("\"There you are: %s%s.\"" % [String(deal.get("name", "")).to_lower(), " x%d" % n if n > 1 else ""])


func _on_sold(_id: int, quantity: int, coins: int, new_balance: int) -> void:
	_busy = false
	_shop["balance"] = new_balance
	_chink("coins")
	if host != null:
		host.set_wallet_balance(new_balance)
	say("\"%d coin%s for %s. Pleasure.\"" % [coins, "" if coins == 1 else "s", "that" if quantity == 1 else "those"])
	_fill()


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
