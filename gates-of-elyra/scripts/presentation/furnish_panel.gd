class_name FurnishPanel
extends CozySheet
## Furnishing your house (FurnishDirector): one spot's sheet (what's there, what in your bag would go there; the
## glass garden's wings too), or the whole house as a list you can pick a spot from. It asks; the server answers,
## and the sheet is filled again from what it says.

const ROOMS := [["kitchen", "Kitchen"], ["living", "Living room"], ["bedroom", "Bedroom"], ["garden", "By the door"]]

var director: FurnishDirector
var spot_id := ""             # "" = the whole house

var _heading: Label
var _list: VBoxContainer
var _buttons: HBoxContainer
var _busy := false


func _build() -> void:
	width = 320.0
	eyebrow("Your house" if director.mine() else "Their house")
	_heading = heading("")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, minf(216.0, get_viewport_rect().size.y - 130.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 5)
	scroll.add_child(_list)
	body.add_child(scroll)
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 8)
	body.add_child(_buttons)
	Net.inventory_received.connect(_on_inventory)
	refresh()


func _on_inventory(_items: Array) -> void:
	refresh()


func refresh() -> void:
	_busy = false
	for box in [_list, _buttons]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	if spot_id == "":
		_fill_house()
	else:
		_fill_spot()
	_buttons.add_child(CozySheet.pill("Done", close, false, 10))


func _fill_house() -> void:
	_heading.text = "Every spot in the house"
	for room in ROOMS:
		section(room[1], _list)
		for s in director.spots():
			if String(s.get("room", "")) != room[0]:
				continue
			var id := String(s["id"])
			var there: Variant = director.placed().get(id)
			var sub := String((there as Dictionary).get("name", "")) if there is Dictionary else "Nothing yet"
			row(String(s["label"]), [CozySheet.pill("Choose", _go.bind(id), false, 9)], _list, sub)


func _go(id: String) -> void:
	spot_id = id
	refresh()


func _fill_spot() -> void:
	var s := FurnishRules.spot(director.spots(), spot_id)
	_heading.text = String(s.get("label", "A spot"))
	var there: Variant = director.placed().get(spot_id)
	var garden := String(s.get("fits", "")) == "glass_garden"
	if director.mine():
		_buttons.add_child(CozySheet.pill("The whole house", _go.bind(""), false, 9))
		section("Here now", _list)
		if there is Dictionary:
			var item := { "key": there.get("key", ""), "category": "furniture", "name": there.get("name", "something"), "quantity": 1 }
			var away: Array = []
			if not (garden and not director.wings().is_empty()):
				away.append(CozySheet.pill("Put it away", _place.bind(0), false, 9))
			_list.add_child(BagPanel.item_row(item, away))
		else:
			note("Nothing here yet.", _list)
	if garden and there is Dictionary:
		_fill_wings()
	if not director.mine():
		return
	section("From your bag", _list)
	var fits := FurnishRules.that_fit(Net.inventory(), String(s.get("fits", "")))
	for it in fits:
		var put := CozySheet.pill("Put it here", _place.bind(int(it.get("item_def_id", 0))), true, 9)
		_list.add_child(BagPanel.item_row(it, [put]))
	if fits.is_empty():
		note("Nothing in your bag goes here. The shops in the Bazaar make things that do.", _list)


func _fill_wings() -> void:
	var wings := director.wings()
	section("Inside (%d of %d)" % [wings.size(), director.wing_capacity()], _list)
	if wings.is_empty():
		note("Moss and flowers, waiting. Rare winged things can live here.", _list)
	for i in wings.size():
		var w: Dictionary = wings[i]
		var item := { "key": w.get("key", ""), "category": "rare_wing", "color": w.get("color"), "name": w.get("name", "a wing"), "quantity": 1 }
		var out: Array = []
		if director.mine():
			out.append(CozySheet.pill("Take out", _take.bind(i), false, 9))
		_list.add_child(BagPanel.item_row(item, out))
	if not director.mine() or wings.size() >= director.wing_capacity():
		return
	for it in Net.inventory():
		if it is Dictionary and String(it.get("category", "")) == "rare_wing" and int(it.get("quantity", 0)) > 0:
			var put := CozySheet.pill("Put in", _put.bind(int(it.get("item_def_id", 0))), true, 9)
			_list.add_child(BagPanel.item_row(it, [put]))


func _place(item_def_id: int) -> void:
	if not _busy:
		_busy = true
		director.place(spot_id, item_def_id)


func _put(item_def_id: int) -> void:
	if not _busy:
		_busy = true
		director.put_wing(item_def_id)


func _take(index: int) -> void:
	if not _busy:
		_busy = true
		director.take_wing(index)
