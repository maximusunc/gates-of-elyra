extends ItemDirector
## TAP AND PAIL: hang it on a big old tree and come back in an hour. Every pail stands where it was hung, for everyone to
## see (Server.Items.TapPail keeps them). Yours, full: "Empty it". Somebody else's, full: empty it for them.

const AT := 46.0             # px from a pail's tree to be "at" it
const HANG := 56.0
const PIC := "res://assets/sprites/plants/pail%s.png"
const LINES := {
	"taken": "There's a pail on this one already.",
	"no_more": "All your pails are out. Empty one first.",
	"too_far": "Step a little closer.",
	"no_tool": "You'll need a tap and pail for that.",
	"not_full": "Not full yet. It's in no hurry.",
	"not_here": "These trees are left to themselves.",
}

var _trees: Array = []            # PlantRules.tappable
var _pails: Dictionary = {}       # node -> { owner, name, gives, full_at (ticks ms), pos, view, full }
var _mine := 0
var _most := 3
var _slow := 0.0


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.item_event.connect(_on_event)


func always() -> bool:
	return true


func configure(data: Dictionary) -> void:
	_trees = PlantRules.tappable(data)
	Net.send_item("tap_pail", "look")


func _on_event(use_name: String, event: String, d: Dictionary) -> void:
	if use_name != "tap_pail":
		return
	match event:
		"pails":
			for node: String in _pails.keys():
				_take_down(node)
			for p: Dictionary in d.get("pails", []):
				_put_up(p)
			_mine = int(d.get("mine", 0))
			_most = int(d.get("most", 3))
		"hung":
			var p: Dictionary = d.get("pail", {})
			_put_up(p)
			if String(p.get("owner", "")) == Net.local_id():
				kit.hint("The pail hangs under its tap. Come back in an hour.")
				kit.companion.delight_at(kit.player.position)
		"emptied":
			_take_down(String(d.get("node", "")))
		"mine":
			_mine = int(d.get("mine", _mine))
		"got":
			var what := String(d.get("name", "syrup")).to_lower()
			var other: Variant = d.get("for", false)
			if other is String:
				kit.hint("You emptied it for %s, and kept a taste: +%d %s." % [other, int(d.get("n", 1)), what])
			else:
				kit.hint("+%d %s (you have %d). The pail is back in your bag." % [int(d.get("n", 1)), what, int(d.get("total", 1))])
			kit.companion.delight_at(kit.player.position)
		"for_you":
			_mine = int(d.get("mine", _mine))
			kit.hint("%s emptied your pail for you: +%d %s." % [String(d.get("name", "Someone")), int(d.get("n", 2)), String(d.get("item", "syrup")).to_lower()])
		"refused":
			kit.hint(String(LINES.get(String(d.get("reason", "")), "")))


func _put_up(p: Dictionary) -> void:
	var node := String(p.get("node", ""))
	if p.get("x") == null or node == "":
		return
	_take_down(node)
	var great := node.begins_with("l")
	var pos := Vector2(float(p["x"]), float(p["y"]))
	var s := Sprite2D.new()
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = pos + Vector2(11 if great else 6, 9)       # just in front of the trunk, to sort after it
	s.offset = Vector2(-7, -28)
	s.texture = load(PIC % "")
	s.set_meta("understory", true)
	kit.scenery.add_child(s)
	_pails[node] = { "owner": String(p.get("owner", "")), "name": String(p.get("name", "Someone")), "gives": String(p.get("gives", "syrup")),
		"full_at": Time.get_ticks_msec() + int(p.get("left_ms", 0)), "pos": pos, "view": s, "full": false }
	_fill(node)


func _take_down(node: String) -> void:
	if not _pails.has(node):
		return
	var s: Sprite2D = _pails[node]["view"]
	if is_instance_valid(s):
		s.queue_free()
	_pails.erase(node)


func _fill(node: String) -> void:
	var p: Dictionary = _pails[node]
	var full := Time.get_ticks_msec() >= int(p["full_at"])
	if full != p["full"]:
		p["full"] = full
		var s: Sprite2D = p["view"]
		if is_instance_valid(s):
			s.texture = load(PIC % (("_" + String(p["gives"])) if full else ""))


func update(delta: float) -> void:
	_slow -= delta
	if _slow > 0.0:
		return
	_slow = 1.0
	for node: String in _pails:
		_fill(node)


## The pail you're standing at, or "".
func _at_pail() -> String:
	var best := ""
	var best_d := AT * AT
	for node: String in _pails:
		var d := kit.player.position.distance_squared_to(_pails[node]["pos"])
		if d <= best_d:
			best = node
			best_d = d
	return best


## The bare big tree you're standing at, or {}.
func _free_tree() -> Dictionary:
	var pos := kit.player.position
	var best: Dictionary = {}
	var best_d := HANG * HANG
	for t: Dictionary in _trees:
		var d := pos.distance_squared_to(t["pos"])
		if d <= best_d and not _pails.has(t["node"]):
			var node := String(t["node"])
			if node.begins_with("t"):
				var tv: TreeView = (kit.scenery as Scenery).spec_tree(int(node.substr(1)))
				if tv == null or tv.felled:
					continue
			best = t
			best_d = d
	return best


func ready_to(_item: Dictionary) -> Dictionary:
	if _at_pail() != "":
		return { "ready": false, "verb": "" }      # (the pail's own action has the button)
	if _trees.is_empty():
		return { "ready": false, "verb": "Not here" }
	if _free_tree().is_empty():
		return { "ready": false, "verb": "Find a big old tree" }
	if _mine >= _most:
		return { "ready": false, "verb": "All %d are out" % _most }
	return { "ready": true, "verb": "Hang it" }


func use(_item: Dictionary) -> void:
	if _at_pail() != "":
		place_use()
		return
	var t := _free_tree()
	if t.is_empty():
		kit.hint("Look for a big old tree, and tap Use to hang your pail." if not _trees.is_empty() else "No tree here is big enough to tap.")
		return
	if _mine >= _most:
		kit.hint(LINES["no_more"])
		return
	kit.player.look_toward((t["pos"] as Vector2) - kit.player.position)
	kit.companion.glance_toward(t["pos"])
	var v := items.held_view()
	if v != null:
		v.play("shake")
	Net.send_item("tap_pail", "hang", { "node": String(t["node"]) })


func place_action() -> Dictionary:
	if _pails.is_empty():
		return {}
	var node := _at_pail()
	if node == "":
		return {}
	var p: Dictionary = _pails[node]
	var mine: bool = p["owner"] == Net.local_id()
	if Time.get_ticks_msec() >= int(p["full_at"]):
		return { "verb": "Empty it" if mine else "Empty it for them", "icon": "tap_pail", "rank": 3 }
	return { "verb": "Peek in", "icon": "tap_pail", "rank": 1 }


func place_use() -> void:
	var node := _at_pail()
	if node == "":
		return
	var p: Dictionary = _pails[node]
	var whose := "Your pail" if p["owner"] == Net.local_id() else "%s's pail" % p["name"]
	var left := int(p["full_at"]) - Time.get_ticks_msec()
	if left > 0:
		kit.hint("%s. %s is coming, drop by drop: about %d min to go." % [whose, String(p["gives"]).capitalize(), ceili(left / 60000.0)])
		return
	Net.send_item("tap_pail", "empty", { "node": node })
