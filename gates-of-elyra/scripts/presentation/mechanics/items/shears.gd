extends ItemDirector
## SHEARS: one long unbroken snip. By a reed, a flower, a fern or a bramble, HOLD Use and the blades run down the stem; let
## go early and it's left where you got to. The server gives what it was (Server.Items.Shears) and the plant stands cut, for
## everyone, until it grows back. In green worlds with little to cut, tufts come up by the day (PlantRules).

const CELL := 128.0
const LINES := {
	"gone": "Someone has just had that one.",
	"too_far": "Step a little closer.",
	"no_tool": "You'll need shears for that.",
	"enough": "Your pockets are full of cuttings. Leave some for tomorrow.",
	"no_plant": "There's nothing there to cut.",
}
const TUFT := "res://assets/sprites/plants/tuft_%s%s.png"

var _core: Dictionary = {}
var _picture := TUFT
var _day := -1
var _plants: Array = []          # PlantRules.cuttable
var _by_node: Dictionary = {}    # node -> its entry
var _cells: Dictionary = {}      # Vector2i -> Array of entries
var _tufts: Dictionary = {}      # node -> Sprite2D
var _cut: Dictionary = {}        # node -> true, while it's cut
var _done: Dictionary = {}       # node -> how far down a snip has got
var _target: Dictionary = {}     # the one being snipped now
var _mark: SnipMark = null
var _view: Node = null
var _slow := 0.0
var _got := 0


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.harvested.connect(func(id: String, _ms: int, _by: String) -> void:
		if id.begins_with("cut:"):
			_set_cut(id.substr(4), true))
	Net.harvest_received.connect(func(_l: Array, _ms: int) -> void: _read_cut())
	Net.item_event.connect(_on_event)


func always() -> bool:
	return true


func configure(data: Dictionary) -> void:
	_core = data
	_build()


## Lay out what can be cut here today.
func _build() -> void:
	_day = DayClock.day_of(Net.server_unix_ms())
	_picture = String(kit.style.entity("understory").get("tufts", TUFT))      # (a world may draw its own: 22 px square over its foot)
	for s: Sprite2D in _tufts.values():
		if is_instance_valid(s):
			s.queue_free()
	_tufts.clear()
	_by_node.clear()
	_cells.clear()
	_cut.clear()
	_plants = PlantRules.cuttable(_core, _day)
	for p: Dictionary in _plants:
		_by_node[p["node"]] = p
		var c := Vector2i(((p["pos"] as Vector2) / CELL).floor())
		if not _cells.has(c):
			_cells[c] = []
		(_cells[c] as Array).append(p)
		if p["of"] == "tuft":
			var s := Sprite2D.new()
			s.texture = load(_picture % [p["kind"], ""])
			s.centered = false
			s.offset = Vector2(-11, -22)
			s.position = p["pos"]
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if _picture != TUFT:
				var k := HiArt.scale_of(_picture)
				s.scale = Vector2.ONE * k
				s.offset /= k
				s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			s.set_meta("understory", true)
			kit.scenery.add_child(s)
			_tufts[p["node"]] = s
	_read_cut()


func _read_cut() -> void:
	for d in Net.harvest_down():
		var id := String(d.get("id", ""))
		if id.begins_with("cut:"):
			_set_cut(id.substr(4), true)


func _set_cut(node: String, on: bool) -> void:
	var p: Dictionary = _by_node.get(node, {})
	if p.is_empty():
		return
	if on:
		_cut[node] = true
		_done.erase(node)
		if not _target.is_empty() and _target["node"] == node:
			_stop()
	else:
		_cut.erase(node)
	match String(p["of"]):
		"tuft":
			var s: Sprite2D = _tufts.get(node)
			if s != null and is_instance_valid(s):
				s.texture = load(_picture % [p["kind"], "_cut" if on else ""])
		"tree":
			var tv: TreeView = (kit.scenery as Scenery).spec_tree(int(node.substr(1)))
			if tv != null:
				tv.set_cut(on)
		"prop":
			kit.world_art.set_prop_cut(node, on)
			for c in kit.scenery.get_children():   # (an upright prop stands in the scenery instead)
				if c is TreeView and (c as TreeView).position == p["pos"]:
					(c as TreeView).set_cut(on)
	get_tree().call_group("ant_garden", "set_cut", p["pos"], on)


## The plant within reach that's nearest, or {}.
func _nearest() -> Dictionary:
	var pos := kit.player.position
	var reach := float(PlantRules.config()["shears"]["reach"])
	var best: Dictionary = {}
	var best_d := reach * reach
	var c := Vector2i((pos / CELL).floor())
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			for p: Dictionary in _cells.get(c + Vector2i(dx, dy), []):
				var d := pos.distance_squared_to(p["pos"])
				if d <= best_d and not _cut.has(p["node"]):
					best = p
					best_d = d
	return best


func set_held(item: Dictionary) -> void:
	if item.is_empty():
		_stop()


func ready_to(_item: Dictionary) -> Dictionary:
	if not _target.is_empty():
		return { "ready": true, "verb": "Keep holding" }
	if _plants.is_empty():
		return { "ready": false, "verb": "Not here" }
	return { "ready": true, "verb": "Hold to snip" } if not _nearest().is_empty() else { "ready": false, "verb": "Find a plant" }


func busy() -> bool:
	return not _target.is_empty()


func use(_item: Dictionary) -> void:
	if not _target.is_empty():
		return
	var p := _nearest()
	if p.is_empty():
		kit.hint("Walk up to reeds, tall grass or flowers, then hold Use." if not _plants.is_empty() else "Nothing here wants cutting.")
		return
	_target = p
	kit.player.look_toward((p["pos"] as Vector2) - kit.player.position)
	kit.companion.glance_toward(p["pos"])
	if _mark == null or not is_instance_valid(_mark):
		_mark = SnipMark.new()
		kit.scenery.add_child(_mark)
	_mark.position = (p["pos"] as Vector2) + Vector2(0, 1)
	_mark.at = float(_done.get(p["node"], 0.0))
	_mark.visible = true
	_view = items.held_view()
	if _view != null and "snipping" in _view:
		_view.set("snipping", true)
	items.using("shears", "snip", p["pos"])


func _stop() -> void:
	if _target.is_empty():
		return
	_target = {}
	if _mark != null and is_instance_valid(_mark):
		_mark.visible = false
	if _view != null and is_instance_valid(_view):
		_view.set("snipping", false)
	items.show_using({})


## Whether Use is still held down.
func _holding() -> bool:
	return PlantKit.holding(get_tree())


func update(delta: float) -> void:
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.5
		if DayClock.day_of(Net.server_unix_ms()) != _day:
			_stop()
			_build()
		for node: String in _cut.keys():
			if not items.is_down("cut:" + node):
				_set_cut(node, false)
	if _target.is_empty():
		return
	var cfg: Dictionary = PlantRules.config()["shears"]
	if not _holding() or kit.player.position.distance_to(_target["pos"]) > float(cfg["reach"]) + 10.0:
		if float(_done.get(_target["node"], 0.0)) > 0.15:
			kit.hint("Half snipped. Hold Use to carry on.")
		_stop()
		return
	var n := String(_target["node"])
	_done[n] = float(_done.get(n, 0.0)) + delta / float(cfg["secs"])
	_mark.at = minf(1.0, float(_done[n]))
	_mark.queue_redraw()
	if float(_done[n]) >= 1.0:
		Net.send_item("shears", "snip", { "node": n })
		_done.erase(n)
		_stop()


func _on_event(use_name: String, event: String, d: Dictionary) -> void:
	if use_name != "shears":
		return
	if event == "cut":
		kit.hint("Snip. +%d %s (you have %d)." % [int(d.get("n", 1)), String(d.get("name", "")).to_lower(), int(d.get("total", 1))])
		_got += 1
		if _got % 4 == 1:
			kit.companion.delight_at(kit.player.position)
	elif event == "refused":
		kit.hint(String(LINES.get(String(d.get("reason", "")), "")))


func on_peer(_peer_id: String, avatar: Node2D, u: Dictionary) -> void:
	var v: Node = items.view_of(avatar)
	if v != null and "snipping" in v:
		v.set("snipping", String(u.get("k", "")) == "shears" and String(u.get("ph", "")) == "snip")


## The blades' way down the stem: a pale line, and a small bright pair of blades as far as you've got.
class SnipMark extends Node2D:
	var at := 0.0

	func _draw() -> void:
		var top := -20.0
		var y := lerpf(top, -1.0, at)
		draw_line(Vector2(0, top), Vector2(0, y), Color(1.0, 0.97, 0.80, 0.85), 1.0)
		for i in range(int(y) + 3, 0, 4):
			draw_rect(Rect2(-0.5, i, 1, 1), Color(1, 1, 1, 0.55))
		for s in [-1.0, 1.0]:
			draw_line(Vector2(0, y), Vector2(s * 4.0, y - 3.0), Color(0.16, 0.10, 0.10, 0.7), 2.5)
			draw_line(Vector2(0, y), Vector2(s * 4.0, y - 3.0), Color(0.94, 0.96, 1.0), 1.0)
