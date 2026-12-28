class_name SlotPicker
extends VBoxContainer
## The item bar's five slots as five big buttons, inside a window: what's in each, and a "+" in the empty ones. It is how
## you choose WHERE something goes: the bag shows it under whatever you've picked, and a shop does when you've bought a
## tool and the bar is full. A line above says what a tap will do, then what it did.
##
## Pure presentation over HotbarPlan: it reads the bar from Net and reports the slot tapped; whoever owns it asks the server.

signal slot_tapped(index: int)

const SLOT_H := 50.0

var _tip: Label
var _row: HBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_tip = UiStyle.label("", 13, UiStyle.INK_STRONG, 700)
	_tip.name = "Tip"
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_tip)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 5)
	add_child(_row)


## Show the bar as it is now, slot `lit` picked out (-1: none), under the line `tip`.
func show_bar(tip: String, lit: int) -> void:
	_tip.text = tip
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	var slots := HotbarPlan.tidy(Net.hotbar_slots())
	for i in slots.size():
		_row.add_child(_slot(i, SlotPicker.item_of(int(slots[i])), i == lit))


func _slot(i: int, item: Dictionary, lit: bool) -> Button:
	var b := Button.new()
	b.name = "Slot_%d" % (i + 1)
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, SLOT_H)
	b.tooltip_text = String(item.get("name", "Empty"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiStyle.SELECTED_BG if lit else UiStyle.PILL_BG
	sb.border_color = UiStyle.ACCENT if lit else UiStyle.PILL_BORDER
	sb.set_border_width_all(3 if lit else 2)
	sb.set_corner_radius_all(10)
	var down := sb.duplicate() as StyleBoxFlat
	down.bg_color = sb.bg_color.lightened(0.06)
	UiStyle.set_button_boxes(b, sb, down)
	if item.is_empty():
		b.draw.connect(func() -> void: HudIcons.draw(b, "plus", b.size * 0.5, 20.0, UiStyle.EYEBROW, 2.6))
	else:
		var pic := ItemIconView.of(item)
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		b.add_child(pic)
	b.pressed.connect(func() -> void: slot_tapped.emit(i))
	return b


## What we carry with this id, or {}.
static func item_of(item_def_id: int) -> Dictionary:
	if item_def_id > 0:
		for it in Net.inventory():
			if it is Dictionary and int((it as Dictionary).get("item_def_id", 0)) == item_def_id and int((it as Dictionary).get("quantity", 0)) > 0:
				return it
	return {}


## Ask for `item` to go in `slot`. Returns what to say about it ("" when there's nothing to do).
static func ask(item: Dictionary, slot: int) -> String:
	var id := int(item.get("item_def_id", 0))
	var p := HotbarPlan.put(Net.hotbar_slots(), slot, id)
	if String(p["how"]) in ["", "same"]:
		return ""
	Net.hotbar_put(slot, id)
	return HotbarPlan.said(String(p["how"]), String(item.get("name", "it")), String(SlotPicker.item_of(int(p["was"])).get("name", "other one")))
