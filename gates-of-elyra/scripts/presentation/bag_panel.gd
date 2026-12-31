class_name BagPanel
extends GridSheet
## The BAG (usable items; docs/usable-items-design.md, docs/shops-kit.md): a picture of everything you carry, grouped by what it
## is, and beside it a few words about the one you've picked. Something Use does something with can be put on the item bar from
## here, in whichever slot you like: its five slots show under it (SlotPicker), and a tap puts it there. What was in the slot goes
## back to the bag, or changes places with it if it was on the bar already.
##
## Opened from an EMPTY slot of the bar (`fill_slot`), it asks the question the other way round: only what would go there is shown,
## and a tap on it puts it in that slot.
##
## Fills from what the server last told us (Net.inventory, Net.hotbar_slots) and refreshes when that changes.

const GROUPS := [
	["tool", "Tools"],
	["toy", "For fun"],
	["bait", "Bait"],
	["food", "To eat"],
	["drink", "To drink"],
	["fish", "Fish"],
	["rare_fish", "Rare fish"],
	["wing", "Wings"],
	["rare_wing", "Rare wings"],
	["trinket", "Old things"],
	["furniture", "For your house"],
	["material", "Odds and ends"],
]

const EMPTY := "Nothing yet. There's a fishing rod on a post by the little pond in the Vale."

## The bar's slot we were opened to fill (-1: none).
var fill_slot := -1

var _title: Label
var _said := ""               # what the last slot tap did


func _build() -> void:
	eyebrow("Bag")
	_title = heading("What you carry")
	build_split()
	Net.inventory_received.connect(func(_i: Array) -> void: refresh_soon())
	Net.hotbar_received.connect(func(_s: Array) -> void: refresh_soon())
	_fill_all()


func _fill_all() -> void:
	var filling := fill_slot >= 0
	_title.text = "What goes in this slot?" if filling else "What you carry"
	clear_tiles()
	var keys: Array = []
	var first_loose := ""     # something Use works with that isn't on the bar yet: the likeliest reason to be here
	for g: Array in GROUPS:
		var some := false
		for it in Net.inventory():
			if not (it is Dictionary) or String((it as Dictionary).get("category", "")) != String(g[0]) or int((it as Dictionary).get("quantity", 0)) <= 0:
				continue
			if filling and not usable(it):
				continue
			if not some:
				some = true
				shelf(String(g[1]))
			var id := int(it.get("item_def_id", 0))
			var on_bar := usable(it) and slot_of(id) >= 0
			var key := str(id)
			keys.append(key)
			if first_loose == "" and usable(it) and not on_bar:
				first_loose = key
			add_tile(key, String(it.get("name", "something")), ItemIconView.of(it, ART), "On the bar" if on_bar else String(it.get("name", "something")),
				UiStyle.EYEBROW if on_bar else UiStyle.INK_STRONG, int(it.get("quantity", 1)))
	if keys.is_empty():
		note(EMPTY if Net.inventory().is_empty() or not filling else "Nothing you carry goes on the bar just yet. The tinker in the Bazaar makes tools that do.", left)
	if filling:
		pick("")
	elif picked in keys:
		pick(picked)
	else:
		pick(first_loose if first_loose != "" else (String(keys[0]) if not keys.is_empty() else ""))


func _on_tile(key: String) -> void:
	_said = ""
	if fill_slot >= 0:
		var slot := fill_slot
		fill_slot = -1
		_said = SlotPicker.ask(SlotPicker.item_of(int(key)), slot)
		picked = key
		refresh_soon()
		return
	pick(key)


func _fill_detail(key: String) -> void:
	if fill_slot >= 0:
		var h := UiStyle.label("An empty slot", 16, UiStyle.INK_STRONG, 700)
		pane.add_child(h)
		note("Tap something on the left and it goes in the lit slot below.", pane, UiStyle.INK_SOFT)
		_slots("Your item bar", fill_slot, _on_other_slot)
		return
	var it := SlotPicker.item_of(int(key)) if key != "" else {}
	if it.is_empty():
		return
	var id := int(it.get("item_def_id", 0))
	var q := int(it.get("quantity", 1))
	var can := usable(it)
	var at := slot_of(id) if can else -1
	var where := "On your item bar" if at >= 0 else "In your bag"
	about(ItemIconView.of(it, 48.0), String(it.get("name", "something")), "You have %d" % q if q > 1 else where)
	if String(it.get("desc", "")) != "":
		note(String(it["desc"]), pane, UiStyle.INK_SOFT)
	if not can:
		note("It stays in your bag. Only things you can use go on the item bar.", act)
		return
	_slots(_said if _said != "" else ("Tap another slot to move it" if at >= 0 else "Tap a slot to put it there"), at, func(slot: int) -> void:
		var said := SlotPicker.ask(it, slot)
		if said != "":
			_said = said)
	if at >= 0:
		act_button("Take off the bar", func() -> void:
			_said = ""
			Net.hotbar_put(at, 0), false).name = "OffBar"


func _slots(tip: String, lit: int, on_tap: Callable) -> void:
	var s := SlotPicker.new()
	act.add_child(s)
	s.show_bar(tip, lit)
	s.slot_tapped.connect(on_tap)


## Filling a slot, and another was tapped: an empty one is filled instead; a full one shows what's in it.
func _on_other_slot(slot: int) -> void:
	var there := int(HotbarPlan.tidy(Net.hotbar_slots())[slot])
	if there == 0:
		fill_slot = slot
		refresh_detail.call_deferred()
		return
	fill_slot = -1
	picked = str(there)
	refresh_soon()


## Whether Use does something with it (so it's worth a place on the bar).
static func usable(it: Dictionary) -> bool:
	return String(it.get("use", "")) != "" or String(it.get("category", "")) in ["tool", "drink"]


static func slot_of(item_def_id: int) -> int:
	return HotbarPlan.slot_of(Net.hotbar_slots(), item_def_id)


## One item as a row of a list (the tank, the furnishing sheet, the drinks): its picture, its name, how many, and a line about it.
static func item_row(it: Dictionary, buttons: Array = [], sub := "") -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	r.custom_minimum_size.y = UiStyle.TOUCH
	r.add_child(ItemIconView.of(it, 38.0))
	var qty := int(it.get("quantity", 0))
	r.add_child(CozySheet.row_words(String(it.get("name", "something")) + ("  x%d" % qty if qty > 1 else ""), sub))
	for b in buttons:
		(b as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(b)
	return r
