extends ItemDirector
## THE PICKING POLE: hook a branch, give it a shake, CATCH WHAT FALLS. Up to a few things drop from the crown, each to a
## spot near you with its shadow growing under it: walk under one and it's caught. The rest roll away. The tree stays
## standing, and rests a while for everyone (Server.Items.PickingPole decides what falls).

const CELL := 128.0
const CATCH := 13.0          # px from the spot, as it lands
const LINES := {
	"gone": "That one has only just been shaken.",
	"too_far": "Step a little closer.",
	"no_tool": "You'll need a picking pole for that.",
	"enough": "That's plenty of gathering for one day.",
	"not_here": "The trees here are left to themselves.",
}

var _cells: Dictionary = {}     # Vector2i -> Array of { tree, pos }
var _any := false
var _waiting := 0.0
var _falls: Array = []          # Drop nodes still in the air
var _caught: Array = []
var _tree := -1
var _n := 0
var _fall_s := 1.5


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.item_event.connect(_on_event)
	# a shaken tree shivers for everyone
	Net.harvested.connect(func(id: String, _ms: int, _by: String) -> void:
		if id.begins_with("p") and id.substr(1).is_valid_int():
			_shake(int(id.substr(1))))


func configure(data: Dictionary) -> void:
	_cells.clear()
	_any = false
	for t: Dictionary in PlantRules.shakeable(data):
		var c := Vector2i(((t["pos"] as Vector2) / CELL).floor())
		if not _cells.has(c):
			_cells[c] = []
		(_cells[c] as Array).append(t)
		_any = true


func _shake(tree: int) -> void:
	var tv: TreeView = (kit.scenery as Scenery).spec_tree(tree)
	if tv == null or tv.felled:
		return
	tv.shake()
	ActionSounds.play(kit.scenery, "rustle", tv.position)
	var leaves := Leaves.new()
	leaves.position = tv.position + Vector2(0, 2)
	kit.scenery.add_child(leaves)
	get_tree().create_timer(0.35).timeout.connect(func() -> void:
		if is_instance_valid(tv):
			tv.shake())


func _nearest() -> Dictionary:
	var pos := kit.player.position
	var reach := float(PlantRules.config()["shake"]["reach"])
	var best: Dictionary = {}
	var best_d := reach * reach
	var c := Vector2i((pos / CELL).floor())
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			for t: Dictionary in _cells.get(c + Vector2i(dx, dy), []):
				var d := pos.distance_squared_to(t["pos"])
				if d <= best_d:
					var tv: TreeView = (kit.scenery as Scenery).spec_tree(int(t["tree"]))
					if tv != null and not tv.felled:
						best = t
						best_d = d
	return best


func ready_to(item: Dictionary) -> Dictionary:
	_fall_s = float((item.get("attrs", {}) as Dictionary).get("fall_s", _fall_s))
	if not _falls.is_empty():
		return { "ready": false, "verb": "Catch!" }
	if not _any:
		return { "ready": false, "verb": "Not here" }
	var t := _nearest()
	if t.is_empty():
		return { "ready": false, "verb": "Find a tree" }
	if items.is_down("p%d" % t["tree"]):
		return { "ready": false, "verb": "Resting" }
	return { "ready": true, "verb": "Shake" }


func busy() -> bool:
	return not _falls.is_empty() or _waiting > 0.0


func always() -> bool:
	return true          # (what's in the air keeps falling if you put the pole away)


func use(_item: Dictionary) -> void:
	if busy():
		return
	var t := _nearest()
	if t.is_empty():
		kit.hint("Walk up to a tree and tap Use to shake it." if _any else "The trees here are left to themselves.")
		return
	if items.is_down("p%d" % t["tree"]):
		kit.hint(LINES["gone"])
		return
	kit.player.look_toward((t["pos"] as Vector2) - kit.player.position)
	kit.companion.glance_toward((t["pos"] as Vector2) + Vector2(0, -30))
	var v := items.held_view()
	if v != null:
		v.play("lift")
	_waiting = 3.0
	_n += 1
	items.using("picking_pole", "hook", t["pos"], _n)
	Net.send_item("picking_pole", "hook", { "tree": int(t["tree"]) })


func _on_event(use_name: String, event: String, d: Dictionary) -> void:
	if use_name != "picking_pole":
		return
	match event:
		"shaken":
			_waiting = 0.0
			_start_falling(int(d.get("tree", -1)), d.get("drops", []))
		"got":
			var said: Array = []
			for it: Dictionary in d.get("items", []):
				said.append("%d %s" % [int(it.get("n", 1)), String(it.get("name", "")).to_lower()])
			kit.hint("Caught: %s." % ", ".join(said))
			kit.companion.delight_at(kit.player.position)
		"refused":
			_waiting = 0.0
			kit.hint(String(LINES.get(String(d.get("reason", "")), "")))


func _start_falling(tree: int, drops: Array) -> void:
	var v := items.held_view()
	if v != null:
		v.play("shake")
	_tree = tree
	_caught = []
	_falls = []
	var tv: TreeView = (kit.scenery as Scenery).spec_tree(tree)
	var from := tv.position if tv != null else kit.player.position + Vector2(0, -30)
	var away := (kit.player.position - from).angle()
	for i in drops.size():
		var drop := Drop.new()
		drop.index = i
		drop.pic = ItemIcon.item_texture(String(drops[i]))
		# to either side of you and a little out from the trunk, a step or two off
		drop.position = kit.player.position + Vector2.from_angle(away + (1.0 if i % 2 == 0 else -1.0) * randf_range(0.6, 1.9)) * randf_range(19.0, 30.0)
		drop.delay = 0.2 + 0.5 * i
		drop.fall = _fall_s
		kit.scenery.add_child(drop)
		_falls.append(drop)


func update(delta: float) -> void:
	_waiting = maxf(0.0, _waiting - delta)
	if _falls.is_empty():
		return
	for drop: Drop in _falls.duplicate():
		if drop.tick(delta, kit.player.position):
			_falls.erase(drop)
			if drop.caught:
				ActionSounds.play(kit.scenery, "catch", drop.position)
				_caught.append(drop.index)
	if _falls.is_empty():
		items.show_using({})
		if not _caught.is_empty():
			Net.send_item("picking_pole", "caught", { "tree": _tree, "got": _caught })


func on_peer(_peer_id: String, avatar: Node2D, u: Dictionary) -> void:
	var v: HeldItemView = items.view_of(avatar)
	if v != null and String(u.get("k", "")) == "picking_pole":
		v.play("lift")


## One thing falling: its shadow grows on the spot, it drops, and it's caught there or rolls away.
class Drop extends Node2D:
	var pic: Texture2D
	var index := 0
	var delay := 0.0
	var fall := 1.5
	var caught := false
	var _t := 0.0
	var _after := -1.0
	var _side := 1.0

	func _ready() -> void:
		set_process(false)

	## True once it has landed (caught or not); it then finishes its own little goodbye.
	func tick(delta: float, player: Vector2) -> bool:
		_t += delta
		if _t < delay + fall:
			queue_redraw()
			return false
		caught = position.distance_to(player) <= CATCH
		_after = 0.0
		_side = 1.0 if position.x >= player.x else -1.0
		set_process(true)
		return true

	func _process(delta: float) -> void:
		_after += delta
		queue_redraw()
		if _after > (0.35 if caught else 0.9):
			queue_free()

	func _draw() -> void:
		var k := clampf((_t - delay) / fall, 0.0, 1.0)
		if _t < delay:
			return
		var sz := Vector2(12, 12)
		if _after < 0.0:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
			draw_circle(Vector2.ZERO, 3.0 + 6.0 * k, Color(0.05, 0.05, 0.12, 0.18 + 0.22 * k))
			draw_set_transform(Vector2.ZERO)
			var h := lerpf(-58.0, -4.0, k * k)
			if pic != null:
				draw_texture_rect(pic, Rect2(Vector2(-6, h - 6), sz), false)
		elif caught:
			var a := 1.0 - _after / 0.35
			if pic != null:
				draw_texture_rect(pic, Rect2(Vector2(-6, -10 - _after * 40.0), sz), false, Color(1, 1, 1, a))
			for i in 4:
				var p := Vector2.from_angle(TAU * i / 4.0 + 0.6) * (6.0 + _after * 24.0) + Vector2(0, -8)
				draw_rect(Rect2(p, Vector2(1.5, 1.5)), Color(1.0, 0.95, 0.6, a))
		else:
			var r := minf(1.0, _after / 0.9)
			if pic != null:
				draw_set_transform(Vector2(_side * 18.0 * r, -5.0 - absf(sin(r * PI * 2.0)) * 4.0 * (1.0 - r)), _side * r * 6.0)
				draw_texture_rect(pic, Rect2(Vector2(-6, -6), sz), false, Color(1, 1, 1, 1.0 - r * r))
				draw_set_transform(Vector2.ZERO)


## A few leaves shaken loose.
class Leaves extends Node2D:
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t > 1.6:
			queue_free()

	func _draw() -> void:
		for i in 7:
			var x := (i - 3) * 6.0 + sin(_t * 4.0 + i * 2.0) * 4.0
			var y := -44.0 + (i % 3) * 7.0 + _t * (22.0 + i * 2.0)
			draw_rect(Rect2(Vector2(x, minf(y, 2.0)).floor(), Vector2(3, 2)), Color(0.45 + 0.05 * (i % 2), 0.62, 0.30, clampf(1.6 - _t, 0.0, 1.0)))
