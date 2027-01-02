class_name HarvestDirector
extends Node
## HARVESTING (home building; docs/usable-items-design.md "Home building"): chopping trees with an axe, and
## picking up the loose things lying about (the Riverbank's stones and driftwood). Created by world_controller
## in every world and freed with it on a world hop. The server judges every step (Server.Harvest):
##
##   * **Chop.** With the axe selected, tap Use (or F) beside a tree. You turn to it and swing; one swing fells
##     it (a chop that takes time, `Net.chop_ms()` > 0, is several swings, the crown shivering at each). The
##     server gives you the wood and tells everyone here the tree is down: it topples, and a stump stays until
##     it grows back (the server's regrow time). Not in the Vale or at home (`"chopping": false`), and only
##     trees that are wood (not a fence picket, a crystal, a flower stalk; mirrors Server.Harvest's list). A world
##     whose trees are made of something else names what they give (its spec's `felled`: Dozewood's feathers).
##   * **Pick up.** A stone or a piece of driftwood is examinable; examining it picks it up. It's gone for
##     everyone until it washes back.
##
## What's down when we arrive comes with the join (Net.harvest_down()); each node grows back on its own timer
## here, from the server's own figure, so nothing more need be sent.

const CHOP_REACH := 40.0        # px from your feet to a trunk to swing at it
const SWING_GAP := 0.5          # s between swings while a chop takes time
const WALK_OFF := 18.0          # px you can shuffle mid-chop before you stop
# Tree kinds that aren't wood (keep in step with Server.Harvest's @not_wood).
const NOT_WOOD := ["picket", "grass", "clover", "daisy", "poppy", "cosmos", "dandelion", "foxglove", "bluebell",
	"crystal_spire", "bell_flower", "spore_stalk", "bubble_stalk", "lolli", "gumdrop", "pillar", "mound", "fungus",
	"gw_spire", "gw_hill", "gw_boulder"]
const PICKUP_NAMES := { "stone": "a river stone", "driftwood": "a piece of driftwood",
	# Dozewood's herbs for drowse-tea (Server.Tea): two brew a cup at the kettle over the Hollow Fire
	"drowsy_blossom": "a drowsy blossom", "moss_mint": "a sprig of moss-mint", "sleepbud": "a lilac sleepbud" }
const HERBS := ["drowsy_blossom", "moss_mint", "sleepbud"]
## What picking up the first herb of a visit adds (a world's `hangout.tea.lines.first_herb`), or "".
var _herb_line := ""
## What a felled tree gives here when it isn't wood (the spec's `felled`: { gives: an item's key, says: a cry }), or {}.
var _felled: Dictionary = {}

var _host: Node
var _player: PlayerView
var _companion: CompanionView
var _scenery: Scenery
var _axe: AxeView

var _allowed := true
var _trees: Array = []          # [{ index, pos, wood }] (the spec's trees, in order)
var _pickups: Dictionary = {}   # id -> { view: PickupView, entry: Dictionary }
## THE WORLD KIT: this world's own pickup kinds (its spec `items` with a `pickup` label): key -> { label, color }.
var _world_kinds: Dictionary = {}
var _regrow: Dictionary = {}    # node id -> seconds until it grows back
var _held := false              # whether the axe is the selected item

# A chop in hand (while chops take time): the tree's index, where we stood, time left, time to the next swing.
var _chop_index := -1
var _chop_anchor := Vector2.ZERO
var _chop_left := 0.0
var _swing_wait := 0.0
var _waiting := false           # a chop sent, waiting for the server's answer

# The last "is there a tree in reach?" answer, and where it was asked (rechecked as you move).
var _ready_pos := Vector2.INF
var _ready_age := INF
var _ready := -1


func setup(host: Node, player: PlayerView, companion: CompanionView, scenery: Scenery) -> void:
	_host = host
	_player = player
	_companion = companion
	_scenery = scenery
	_axe = AxeView.new()
	_axe.name = "Axe"
	_axe.visible = false
	_player.add_child(_axe)
	_axe.bit.connect(func() -> void: ActionSounds.play(_axe, "pomf" if _soft() else "chop"))
	Net.harvest_received.connect(func(_d: Array, _ms: int) -> void: _apply_down())
	Net.harvested.connect(_on_harvested)
	Net.harvest_got.connect(_on_got)
	Net.harvest_refused.connect(_on_refused)


## Read this world's trees and pickups (folding the pickups into the examine list), then lay out what's
## already down.
func configure(data: Dictionary, interactables: Array) -> void:
	_allowed = data.get("chopping", true) != false
	_felled = data.get("felled", {})
	_herb_line = String((((data.get("hangout", {}) as Dictionary).get("tea", {}) as Dictionary).get("lines", {}) as Dictionary).get("first_herb", ""))
	_trees.clear()
	var trees: Array = data.get("trees", [])
	for i in trees.size():
		var t: Variant = trees[i]
		if not (t is Array) or (t as Array).size() < 2:
			continue
		var kind := String(t[2]) if (t as Array).size() > 2 else "tree"
		_trees.append({ "index": i, "pos": WorldData.to_vec2(t), "wood": not NOT_WOOD.has(kind) })
	_world_kinds = {}
	for it in data.get("items", []):
		if it is Dictionary and String((it as Dictionary).get("pickup", "")) != "" and String((it as Dictionary).get("key", "")) != "":
			var col: Variant = (it as Dictionary).get("color", [0.8, 0.8, 0.8])
			_world_kinds[String(it["key"])] = { "label": String(it["pickup"]),
				"color": WorldData.to_color(col) if col is Array and (col as Array).size() >= 3 else Color(0.8, 0.8, 0.8) }
	for p in data.get("pickups", []):
		if not (p is Dictionary):
			continue
		var kind := String(p.get("kind", ""))
		if not PICKUP_NAMES.has(kind) and not _world_kinds.has(kind):
			continue
		var id := String(p.get("id", ""))
		var pos := WorldData.to_vec2(p.get("position", [0, 0]))
		var view := PickupView.new()
		view.kind = kind
		if _world_kinds.has(kind):
			view.world_kind = true
			view.tint = _world_kinds[kind]["color"]
		view.position = pos
		view.name = "Pickup_%s" % id
		view.set_meta("understory", true)   # cleared with the scenery on a rebuild
		_scenery.add_child(view)
		var entry := {
			"pos": pos, "label": String(PICKUP_NAMES[kind]) if PICKUP_NAMES.has(kind) else String(_world_kinds[kind]["label"]), "id": id, "tags": ["pickup", kind], "kind": "pickup",
			"render_index": -1, "lore": "", "affordances": {}, "pickup": id,
		}
		interactables.append(entry)
		_pickups[id] = { "view": view, "entry": entry }
	_apply_down()


## The axe is (or isn't) the selected item: carried at your side, or put away.
func set_held(held: bool) -> void:
	_held = held
	_axe.visible = held
	if not held:
		_stop_chop()


## The use button with the axe selected: chop the tree you're standing at.
func use_axe() -> void:
	if _chop_index >= 0 or _waiting:
		return
	if not _allowed:
		_host.show_hint("The trees here are for keeping. Try another world.")
		return
	var i := _target(true)
	if i < 0:
		# Nothing choppable in reach: say why (a gumdrop or a crystal isn't wood; otherwise there's no tree).
		if _target(false) >= 0:
			_host.show_hint("That's not something to take an axe to.")
		else:
			_host.show_hint("Walk up to a tree and tap Use to chop it.")
		return
	var t: Dictionary = _trees[i]
	_player.look_toward((t["pos"] as Vector2) - _player.position)
	_axe.swing()
	var tv := _scenery.spec_tree(int(t["index"]))
	if tv != null:
		tv.shake()
	var ms := Net.chop_ms()
	if ms <= 0:
		_waiting = true
		Net.chop(int(t["index"]))
		get_tree().create_timer(3.0).timeout.connect(func() -> void: _waiting = false)
		return
	_chop_index = int(t["index"])
	_chop_anchor = _player.position
	_chop_left = float(ms) / 1000.0
	_swing_wait = SWING_GAP
	Net.chop_start(_chop_index)
	_host.show_hint("Chop, chop...")


## Whether the use button should look ready: the axe has a tree to swing at.
func can_chop() -> bool:
	if not _allowed:
		return false
	var pos := _player.position
	if _ready_age < 0.4 and pos.distance_squared_to(_ready_pos) < 9.0:
		return _ready >= 0
	_ready_pos = pos
	_ready_age = 0.0
	# Only wood counts, here and in use_axe alike: the cached answer and a fresh one must agree, or the
	# button flips between "Chop" and "Find a tree" every few frames beside a tree that isn't wood.
	_ready = _target(true)
	return _ready >= 0


## The things lying about to be picked up, as they're drawn.
func pickup_views() -> Array:
	return _pickups.values().map(func(p: Dictionary) -> PickupView: return p["view"])


## Examining a stone or a piece of driftwood: pick it up.
func examine_pickup(entry: Dictionary) -> void:
	_companion.notify_interaction(entry["pos"], String(entry["id"]), entry["tags"])
	Net.gather(String(entry["pickup"]))


func update(delta: float) -> void:
	_ready_age += delta
	# Everything that's down grows back on its own clock.
	if not _regrow.is_empty():
		for id in _regrow.keys():
			_regrow[id] = float(_regrow[id]) - delta
			if float(_regrow[id]) <= 0.0:
				_regrow.erase(id)
				_grow_back(String(id))
	if _chop_index >= 0:
		if _player.position.distance_to(_chop_anchor) > WALK_OFF:
			_stop_chop()
			_host.show_hint("You lower the axe.")
			return
		_chop_left -= delta
		_swing_wait -= delta
		if _swing_wait <= 0.0:
			_swing_wait = SWING_GAP
			_axe.swing()
			var tv := _scenery.spec_tree(_chop_index)
			if tv != null:
				tv.shake()
		if _chop_left <= 0.0:
			_waiting = true
			Net.chop(_chop_index)
			_chop_index = -1
			get_tree().create_timer(3.0).timeout.connect(func() -> void: _waiting = false)


# ── the shared state ──

## Lay out what's down right now (on arrival, and when the join's push lands after the world was built).
func _apply_down() -> void:
	for d in Net.harvest_down():
		var id := String(d.get("id", ""))
		_regrow[id] = float(d.get("left_ms", 0)) / 1000.0
		_set_down(id, false)


func _on_harvested(node_id: String, left_ms: int, by: String) -> void:
	_regrow[node_id] = float(left_ms) / 1000.0
	_set_down(node_id, true, by)


func _set_down(id: String, animate: bool, by := "") -> void:
	if id.begins_with("t") and id.substr(1).is_valid_int():
		var tv := _scenery.spec_tree(int(id.substr(1)))
		if tv == null or tv.felled:
			return
		if animate:
			# It falls away from whoever chopped it (us, or a friend), or to the right.
			var from := _player.position if by == Net.local_id() or by == "" else tv.position + Vector2(-1, 0)
			tv.fell(1.0 if tv.position.x >= from.x else -1.0)
			ActionSounds.play(_scenery, "flump" if _soft() else "timber", tv.position)
		else:
			tv.set_felled_now()
		_invalidate_ready()
		return
	if _pickups.has(id):
		var pk: Dictionary = _pickups[id]
		var view: PickupView = pk["view"]
		view.set_taken(true, animate)
		if animate:
			ActionSounds.play(_scenery, ActionSounds.pickup(view.kind), view.position, 0.0 if by == Net.local_id() else ActionSounds.FRIEND_DB)
		(pk["entry"] as Dictionary)["_taken"] = true
		_host.secret_taken()   # (the examine scan's cache is stale)


func _grow_back(id: String) -> void:
	if id.begins_with("t") and id.substr(1).is_valid_int():
		var tv := _scenery.spec_tree(int(id.substr(1)))
		if tv != null and tv.felled:
			tv.regrow()
		_invalidate_ready()
		return
	if _pickups.has(id):
		var pk: Dictionary = _pickups[id]
		(pk["view"] as PickupView).set_taken(false, true)
		(pk["entry"] as Dictionary)["_taken"] = false
		_host.secret_taken()


func _on_got(info: Dictionary) -> void:
	_waiting = false
	var key := String(info.get("key", ""))
	var n := int(info.get("count", 1))
	var total := int(info.get("total", n))
	var name := String(info.get("name", "something")).to_lower()
	_companion.delight_at(_player.position)
	if key == "wood":
		_host.show_hint("Timber! +%d wood (you have %d)." % [n, total])
	elif not _felled.is_empty() and key == String(_felled.get("gives", "")):
		_host.show_hint("%s +%d %s%s (you have %d)." % [String(_felled.get("says", "Timber!")), n, name, "" if n == 1 else "s", total])
	elif key in HERBS:
		var said := "You pick %s (you have %d)." % [String(PICKUP_NAMES[key]), total]
		if _herb_line != "":
			said += " " + _herb_line
			_herb_line = ""   # once a visit
		_host.show_hint(said)
	elif _world_kinds.has(key):
		var said := "You pick up %s (you have %d)." % [String(_world_kinds[key]["label"]), total]
		if _herb_line != "":
			said += " " + _herb_line
			_herb_line = ""   # once a visit
		_host.show_hint(said)
	else:
		_host.show_hint("You pick up %s %s (you have %d)." % [_article(name), name, total])


func _on_refused(_node_id: String, reason: String) -> void:
	_waiting = false
	match reason:
		"no_axe":
			_host.show_hint("You'll need an axe. The tinker in the bazaar can make you one.")
		"no_chopping":
			_host.show_hint("The trees here are for keeping. Try another world.")
		"not_wood":
			_host.show_hint("That's not something to take an axe to.")
		"too_far":
			_host.show_hint("Step a little closer.")
		_:
			pass   # someone else got there first: it's already falling


# ── helpers ──

## The tree to swing at: the nearest standing one in reach, preferring one in the way you face. With
## `wood_only`, growths that aren't wood (Bobbledown's gumdrops and lollies, a crystal) are passed over, so
## one standing nearer never hides a real tree behind it.
func _target(wood_only: bool) -> int:
	var pos := _player.position
	var face := _player.facing()
	var best := -1
	var best_score := INF
	for i in _trees.size():
		var t: Dictionary = _trees[i]
		if wood_only and not bool(t["wood"]):
			continue
		var to: Vector2 = (t["pos"] as Vector2) - pos
		var d := to.length()
		if d > CHOP_REACH:
			continue
		var tv := _scenery.spec_tree(int(t["index"]))
		if tv == null or tv.felled:
			continue
		var score := d - (8.0 * to.normalized().dot(face) if d > 0.01 else 0.0)
		if score < best_score:
			best_score = score
			best = i
	return best


## Whether the trees here are stuffed rather than wood (Dozewood's, full of feathers): an axe goes "pomf".
func _soft() -> bool:
	return String(_felled.get("gives", "")).contains("feather")


func _stop_chop() -> void:
	_chop_index = -1


func _invalidate_ready() -> void:
	_ready_age = INF


static func _article(word: String) -> String:
	if word.begins_with("a ") or word.begins_with("an ") or word.begins_with("some "):
		return ""
	return "an" if word.length() > 0 and "aeiou".contains(word[0]) else "a"


## A stone, a piece of driftwood or a herb (Dozewood) lying about: a small y-sorted node in the Scenery. Taken, it lifts
## and fades; back again, it fades in.
class PickupView extends Node2D:
	var kind := "stone"
	var world_kind := false             # a world's own item (docs/world-kit.md): its picture, or a tinted little clump
	var tint := Color(0.8, 0.8, 0.8)
	var _alpha := 1.0
	var _target := 1.0
	var _lift := 0.0
	var _worn: Array = []               # [its picture, its shadow's, px a texel]: what its world's own helper dressed it in (ClayThings)
	var _pic: Texture2D = null          # assets/sprites/pickup_<kind>@3x.png (or @2x), if the world drew one

	func _ready() -> void:
		var stem := "res://assets/sprites/pickup_" + kind
		var suffix := HiArt.suffix(stem)
		if Sewn.on() and ResourceLoader.exists(Sewn.ART + "herb_" + kind + "@3x.png"):
			_pic = Sewn.named("herb_" + kind)
			Sewn.light(self)
		elif suffix != "":
			_pic = load(stem + suffix)
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	## A picture out of a sheet, and its shadow's, each with where its foot is.
	func wear(picture: Texture2D, shade: Texture2D, px: float) -> void:
		_worn = [picture, shade, px]
		queue_redraw()

	func undressed() -> bool:
		return _worn.is_empty()

	func set_taken(taken: bool, animate: bool) -> void:
		_target = 0.0 if taken else 1.0
		if not animate:
			_alpha = _target
		_lift = 0.0
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		if is_equal_approx(_alpha, _target):
			set_process(false)
			return
		_alpha = move_toward(_alpha, _target, delta * 2.5)
		if _target == 0.0:
			_lift += delta * 30.0
		queue_redraw()

	## In a room painted by light its body is a node of its own: there, or taken.
	func _draw_state() -> void:
		if has_meta("lit_body"):
			var b: Node2D = get_meta("lit_body")
			b.scale = Vector2.ONE * maxf(_alpha, 0.01)
			b.visible = _alpha > 0.01

	func _draw() -> void:
		_draw_state()
		if _alpha <= 0.01:
			return
		var a := _alpha
		var up := Vector2(0, -_lift)
		if has_meta("lit_body"):   # drawn from 3D, in a room painted by light: its shadow is the room's
			return
		if not _worn.is_empty():
			for i in [1, 0]:
				var px: float = _worn[2] * (2.0 if i == 1 else 1.0)      # (a shadow is half as fine)
				draw_texture_rect(_worn[i], Rect2(up * (1.0 - i) - _worn[i].get_meta("foot") * px, _worn[i].get_size() * px), false, Color(1, 1, 1, a))
			return
		if not _pic is CanvasTexture:   # (on the duvet nothing has a round shadow)
			draw_set_transform(Vector2(0, 3), 0.0, Vector2(1.0, 0.4))
			var small := world_kind or kind in HERBS
			draw_circle(Vector2.ZERO, 6.0 if small else 9.0, Color(0, 0, 0, (0.10 if small else 0.16) * a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if _pic != null:   # drawn in the world's own medium (Underroot's pebbles)
			var sz := _pic.get_size() * Sewn.scale_of(_pic)
			draw_texture_rect(_pic, Rect2(up + Vector2(-sz.x * 0.5, 3.0 - sz.y), sz), false, Color(1, 1, 1, a))
		elif world_kind:
			SoftGlow.draw(self, up + Vector2(0, -5), 13.0, Color(1.0, 0.96, 0.86, 0.14 * a), 0.8)
			ItemIcon.draw(self, kind, "material", up + Vector2(0, -6), 14.0, tint, a)
		elif kind == "driftwood":
			ItemIcon.draw_driftwood(self, up + Vector2(0, -3), 0.9, Color(0.70, 0.60, 0.48), a)
		elif kind in HERBS:
			# a faint pale glow, so a herb reads as something to pick, not the moss's own litter
			SoftGlow.draw(self, up + Vector2(0, -5), 13.0, Color(1.0, 0.96, 0.86, 0.16 * a), 0.8)
			# a little clump: two sprigs of it, the second smaller and leaning
			ItemIcon.draw_herb(self, kind, up + Vector2(-3, -7), 0.6, a)
			ItemIcon.draw_herb(self, kind, up + Vector2(4, -5), 0.45, a * 0.9)
		else:
			# a little heap of river stones
			ItemIcon.draw_stone(self, up + Vector2(-4, -1), 0.55, Color(0.58, 0.60, 0.62), a)
			ItemIcon.draw_stone(self, up + Vector2(4, 0), 0.5, Color(0.66, 0.66, 0.64), a)
			ItemIcon.draw_stone(self, up + Vector2(0, -4), 0.6, Color(0.62, 0.64, 0.68), a)
