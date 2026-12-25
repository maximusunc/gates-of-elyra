class_name BagPanel
extends CozySheet
## The BAG (usable items; docs/usable-items-design.md, docs/shops-kit.md): everything you carry, with how many of each and a line
## about it, grouped by what it is. Something Use does something with can be put on the item bar from here: into the first free slot,
## or in place of whatever is selected when the bar is full. Fills from what the server last told us (Net.inventory) and refreshes
## when that changes.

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

var _list: VBoxContainer
var _scroll: ScrollContainer


func _build() -> void:
	width = 340.0
	body.custom_minimum_size.x = minf(width, get_viewport_rect().size.x - 32.0)
	eyebrow("Bag")
	heading("What you carry")
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, minf(250.0, get_viewport_rect().size.y - 140.0))
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	_scroll.add_child(_list)
	body.add_child(_scroll)
	var done := CozySheet.pill("Close", close, false, 10)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(done)
	Net.inventory_received.connect(_fill)
	Net.hotbar_received.connect(func(_s: Array) -> void: _fill(Net.inventory()))
	_fill(Net.inventory())


func _fill(items: Array) -> void:
	for c in _list.get_children():
		c.queue_free()
	var any := false
	for g in GROUPS:
		var rows: Array = []
		for it in items:
			if it is Dictionary and String((it as Dictionary).get("category", "")) == String(g[0]) and int((it as Dictionary).get("quantity", 0)) > 0:
				rows.append(it)
		if rows.is_empty():
			continue
		any = true
		section(String(g[1]), _list)
		for it in rows:
			_list.add_child(item_row(it, _buttons(it), String(it.get("desc", ""))))
	if not any:
		note("Nothing yet. There's a fishing rod on a post by the little pond in the Vale.", _list)


func _buttons(it: Dictionary) -> Array:
	if not usable(it):
		return []
	var id := int(it.get("item_def_id", 0))
	if slot_of(id) >= 0:
		return [CozySheet.pill("Off the bar", func() -> void: Net.hotbar_put(slot_of(id), 0), false, 8)]
	return [CozySheet.pill("On the bar", func() -> void: Net.hotbar_put(slot_for_new(), id), true, 8)]


## Whether Use does something with it (so it's worth a place on the bar).
static func usable(it: Dictionary) -> bool:
	return String(it.get("use", "")) != "" or String(it.get("category", "")) in ["tool", "drink"]


static func slot_of(item_def_id: int) -> int:
	var slots := Net.hotbar_slots()
	for i in slots.size():
		if slots[i] != null and int(slots[i]) == item_def_id:
			return i
	return -1


## Where something new goes: the first free slot, else the selected one.
static func slot_for_new() -> int:
	var slots := Net.hotbar_slots()
	for i in FishingDirector.SLOTS:
		if i >= slots.size() or slots[i] == null:
			return i
	return clampi(Net.hotbar_selected, 0, FishingDirector.SLOTS - 1)


## One item: its picture, its name, how many, and a line about it.
static func item_row(it: Dictionary, buttons: Array = [], sub := "") -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	r.add_child(ItemIconView.make(String(it.get("key", "")), String(it.get("category", "")), FishingDirector.color_of(it.get("color"))))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	var qty := int(it.get("quantity", 0))
	var name_label := UiStyle.label(String(it.get("name", "something")) + ("  x%d" % qty if qty > 1 else ""), 10, UiStyle.INK_STRONG, 700)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	words.add_child(name_label)
	if sub != "":
		var about := UiStyle.label(sub, 8, UiStyle.MUTED, 500)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(about)
	r.add_child(words)
	for b in buttons:
		(b as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(b)
	return r
