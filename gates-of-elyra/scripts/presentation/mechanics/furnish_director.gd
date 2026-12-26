class_name FurnishDirector
extends Node
## FURNISHING YOUR HOUSE (Server.Furnish). A child of HouseDirector, at work in a home with a house. In your own,
## once it's built, every spot can be arranged: by a piece (or by an empty spot, which shows a faint outline as you
## come near) a bubble says "Arrange" and opens FurnishPanel. The server moves the piece between your bag and the
## spot and tells everyone in the home (`furnished`), and this puts the house as it now is: the pieces, the walls
## they make, the rugs, the seats, the tank and the glass garden. Visitors see the same and change nothing (they
## can still look in the glass garden). Pure rules in FurnishRules.

const REACH := 22.0        # px from a spot's `look` that it offers itself
const OUTLINE_NEAR := 46.0 # px from an empty spot that its outline shows

var _host: Node
var _house_dir: HouseDirector
var _view: HouseView
var _mine := false
var _data: Dictionary = {}
var _interactables: Array = []
var _entries: Dictionary = {}    # spot id -> its examine entry
var _seats: Dictionary = {}      # spot id -> the seat indices it added
var _outline: Node2D
var _outlined := ""
var _near_at := Vector2.INF
var _was_inside := false
var _panel: FurnishPanel


func begin(host: Node, house_dir: HouseDirector, data: Dictionary, interactables: Array, mine: bool) -> void:
	_host = host
	_house_dir = house_dir
	_view = house_dir.view()
	_data = data
	_interactables = interactables
	_mine = mine
	Net.item_event.connect(_on_item_event)
	if _view.built:
		start.call_deferred()   # (after the view's own parts are in the scenery)


## The house is standing: offer its spots, seat its seats, set its tank.
func start() -> void:
	_make_entries()
	_sync_seats()
	_sync_tank()
	if _mine and _outline == null:
		_outline = Node2D.new()
		_outline.name = "FurnishOutline"
		_outline.set_meta("understory", true)
		_outline.draw.connect(_draw_outline)
		_outline.visible = false
		_view.get_parent().add_child(_outline)


func house() -> Dictionary:
	return _view.house


func spots() -> Array:
	return _view.house.get("spots", [])


func placed() -> Dictionary:
	return _view.house.get("placed", {})


func wings() -> Array:
	return _view.house.get("wings", [])


func mine() -> bool:
	return _mine


func wing_capacity() -> int:
	return 3


func update(player_at: Vector2) -> void:
	if _view == null or not _view.built:
		return
	var inside := _view.inside()
	if inside != _was_inside:
		_was_inside = inside
		_sync_reach()
		_near_at = Vector2.INF
	if _outline != null and player_at.distance_squared_to(_near_at) > 16.0:
		_near_at = player_at
		_show_outline(player_at)


# ── the examine bubbles ──

func _make_entries() -> void:
	for s in spots():
		var id := String(s["id"])
		var fits := String(s["fits"])
		if fits == "tank" or _entries.has(id):
			continue   # (the tank has its own, and its window offers Arrange)
		if not _mine and fits != "glass_garden":
			continue
		var e := {
			"pos": WorldData.to_vec2(s["look"]), "label": String(s.get("label", "a spot")), "id": "furnish_" + id,
			"tags": ["made"], "kind": "prop", "render_index": -1, "lore": "", "affordances": {}, "furnish_spot": id,
			"prompt": "Arrange" if _mine else "Look", "reach": REACH,
		}
		_entries[id] = e
		_interactables.append(e)
	_sync_reach()


## Only offer what's in front of you: the rooms' spots while you're inside, the garden's any time, and a visitor
## only an occupied glass garden.
func _sync_reach() -> void:
	var inside := _view.inside()
	for id in _entries:
		var s := FurnishRules.spot(spots(), id)
		var off := not inside and String(s.get("room", "")) != "garden"
		if not _mine:
			off = off or FurnishRules.key_at(placed(), id) == ""
		_entries[id]["_taken"] = off
	_host.secret_taken()   # (the examine scan's cache is stale)


## A spot's bubble was tapped.
func open(spot_id: String) -> void:
	var s := FurnishRules.spot(spots(), spot_id)
	if s.is_empty():
		return
	_house_dir.glance(WorldData.to_vec2(s["look"]))
	_open_panel(spot_id)


## The whole house, listed (from a spot's sheet or the curio cabinet).
func open_house() -> void:
	_open_panel("")


func _open_panel(spot_id: String) -> void:
	_panel = FurnishPanel.new()
	_panel.director = self
	_panel.spot_id = spot_id
	_host.open_sheet(_panel)


func place(spot_id: String, item_def_id: int) -> void:
	Net.send_item("furnish", "place", { "spot": spot_id, "item_def_id": item_def_id if item_def_id > 0 else null })


func put_wing(item_def_id: int) -> void:
	Net.send_item("furnish", "wing_put", { "item_def_id": item_def_id })


func take_wing(index: int) -> void:
	Net.send_item("furnish", "wing_take", { "index": index })


# ── what the server says ──

func _on_item_event(use: String, event: String, payload: Dictionary) -> void:
	if use != "furnish" or _view == null:
		return
	if event == "refused":
		var reason := String(payload.get("reason", ""))
		if reason == "too_many_fish":
			_host.show_hint("Take some fish out first. The little tank only holds three.")
		elif reason == "not_empty":
			_host.show_hint("Let everyone out of the glass garden first.")
		elif reason == "not_enough":
			_host.show_hint("That isn't in your bag any more.")
		if is_instance_valid(_panel):
			_panel.refresh()
		return
	if event != "furnished":
		return
	var home: Dictionary = _data.get("home", {})
	if String(payload.get("owner", "")) != String(home.get("owner_id", "")):
		return
	var before := placed().duplicate()
	_view.house["placed"] = payload.get("placed", {})
	_view.house["wings"] = payload.get("wings", [])
	home["tank_capacity"] = int(payload.get("tank_capacity", 3))
	_apply()
	# Your companion goes to look at what's new.
	var fresh := FurnishRules.newly(before, placed())
	if not fresh.is_empty():
		var s := FurnishRules.spot(spots(), String(fresh[0]))
		if not s.is_empty():
			_house_dir.notice(WorldData.to_vec2(s["look"]))
	if is_instance_valid(_panel):
		_panel.refresh()


## Put the house on screen as `placed` now has it.
func _apply() -> void:
	_view.refurnish()
	_house_dir.lay_house()
	_sync_seats()
	_sync_tank()
	_sync_reach()
	_near_at = Vector2.INF


func _sync_tank() -> void:
	var home: Dictionary = _data.get("home", {})
	_house_dir.set_tank(int(home.get("tank_capacity", 3)), FurnishRules.key_at(placed(), "tank") == "tank_big")


## Seats where there's something to sit or lie on (SeatLogic only ever adds, so each is made once and switched
## on or off).
func _sync_seats() -> void:
	var seats := _house_dir.seat_logic()
	if seats == null:
		return
	for s in spots():
		var id := String(s["id"])
		var list: Array = s.get("seats", [])
		if list.is_empty():
			continue
		var filled := FurnishRules.key_at(placed(), id) != ""
		if not _seats.has(id):
			if not filled:
				continue
			var made: Array = []
			for i in list.size():
				var spec: Dictionary = (list[i] as Dictionary).duplicate()
				spec["id"] = "home_%s_%d" % [id, i]
				made.append(seats.add(spec))
			_seats[id] = made
		for i in _seats[id]:
			seats.set_enabled(i, filled)


# ── the faint outline of an empty spot ──

func _show_outline(player_at: Vector2) -> void:
	var best := ""
	var best_d := OUTLINE_NEAR * OUTLINE_NEAR
	for s in spots():
		var id := String(s["id"])
		if FurnishRules.key_at(placed(), id) != "" or String(s["fits"]) == "tank":
			continue
		if not _view.inside() and String(s.get("room", "")) != "garden":
			continue
		var d := player_at.distance_squared_to(WorldData.to_vec2(s["look"]))
		if d < best_d:
			best = id
			best_d = d
	if best == _outlined:
		return
	_outlined = best
	_outline.visible = best != ""
	if best != "":
		var s := FurnishRules.spot(spots(), best)
		var a: Array = s["area"]
		# On the floor it sorts under whoever stands there; on a wall or the counter, just in front of it.
		var y := float(a[1])
		if s.has("wall"):
			y = _view.position.y - _view.depth + 1.0
		elif String(s["fits"]) == "counter":
			y = WorldData.to_vec2(s["pieces"][0]["at"]).y + 0.5
		_outline.position = Vector2(float(a[0]), y)
		_outline.queue_redraw()


func _draw_outline() -> void:
	var s := FurnishRules.spot(spots(), _outlined)
	if s.is_empty():
		return
	var a: Array = s["area"]
	var r := Rect2(Vector2(0, float(a[1]) - _outline.position.y), Vector2(float(a[2]), float(a[3])))
	var c := Color(1.0, 0.97, 0.86, 0.5)
	var corner := minf(8.0, minf(r.size.x, r.size.y) * 0.4)
	_outline.draw_rect(r, Color(1.0, 0.97, 0.86, 0.08))
	for k in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)]]:
		var p: Vector2 = k[0]
		var d: Vector2 = k[1]
		_outline.draw_line(p, p + Vector2(d.x * corner, 0), c, 1.0)
		_outline.draw_line(p, p + Vector2(0, d.y * corner), c, 1.0)
	var m := r.get_center()
	_outline.draw_line(m + Vector2(-3, 0), m + Vector2(3, 0), c, 1.0)
	_outline.draw_line(m + Vector2(0, -3), m + Vector2(0, 3), c, 1.0)
