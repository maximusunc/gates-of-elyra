class_name ItemsDirector
extends WorldKitDirector
## EVERYTHING THE SHOPS SELL THAT DOES SOMETHING (docs/shops-kit.md): finds each kind's own code (`mechanics/items/<use>.gd`, an
## ItemDirector) and hands it the button, the frame and what friends are doing. It also puts the item in your hand
## (HeldItemView), and keeps the one list they all share: what's been taken in this world until it grows back.
##
## Cost: only the item in your hand is updated, plus those that say `always()`. Whether Use would do something is asked every
## ASK s, or once you've moved a little.

const DIR := "res://scripts/presentation/mechanics/items/"
const ASK := 0.25
const ASK_MOVE := 5.0

var _by_use: Dictionary = {}         # use -> ItemDirector
var _all: Array[ItemDirector] = []
var _always: Array[ItemDirector] = []
var _held: Dictionary = {}
var _dir: ItemDirector = null        # the held item's
var _view: HeldItemView = null
var _ready_to: Dictionary = {}
var _ready_age := INF
var _ready_pos := Vector2.INF
var _off: Array = []                 # kinds of use this world doesn't allow (its spec's `items_off`)
var _down: Dictionary = {}           # node id -> the msec (Time.get_ticks_msec) it's back


func kit_setup(k: WorldKit) -> void:
	super(k)
	for f in ResourceLoader.list_directory(DIR):
		if not f.ends_with(".gd"):
			continue
		var d: ItemDirector = (load(DIR + f) as GDScript).new()
		d.name = "Item_" + f.get_basename()
		add_child(d)
		d.item_setup(kit, self)
		_all.append(d)
		if d.always():
			_always.append(d)
		for u in d.uses():
			_by_use[u] = d
	Net.harvest_received.connect(func(_list: Array, _ms: int) -> void: _read_down())
	Net.harvested.connect(func(id: String, left_ms: int, _by: String) -> void:
		_down[id] = Time.get_ticks_msec() + left_ms
		_ready_age = INF)
	Net.item_event.connect(_on_dev)
	if kit.presence != null:
		kit.presence.peer_using.connect(_on_peer_using)
	_read_down()


func configure(data: Dictionary) -> void:
	var off: Variant = data.get("items_off", [])
	_off = off if off is Array else []
	for d in _all:
		d.configure(data)


func update(delta: float) -> void:
	_ready_age += delta
	for d in _always:
		d.update(delta)
	if _dir != null and not _dir in _always:
		_dir.update(delta)


## The director for a kind of use (one item's code asking another's), or null.
func of(use_name: String) -> ItemDirector:
	return _by_use.get(use_name)


# ── things of the items' own that stand in the world (a pail on a tree): an ItemDirector with `place_action` / `place_use` (and `place_look`, see FishingDirector.places) ──

var _place: ItemDirector = null


func place_action() -> Dictionary:
	var best: Dictionary = {}
	_place = null
	for d in _always:
		if not d.has_method("place_action"):
			continue
		var a: Dictionary = d.call("place_action")
		if not a.is_empty() and (best.is_empty() or int(a.get("rank", 0)) > int(best.get("rank", 0))):
			best = a
			_place = d
	return best


func place_look() -> void:
	if _place != null and _place.has_method("place_look"):
		_place.call("place_look")


func place_use() -> void:
	if _place != null:
		_place.call("place_use")


# ── the button (FishingDirector asks) ──

func handles(item: Dictionary) -> bool:
	return _by_use.has(String(item.get("use", "")))


func ready_to(item: Dictionary) -> Dictionary:
	var u := String(item.get("use", ""))
	if u in _off:
		return { "ready": false, "verb": "Not here" }
	if _ready_age >= ASK or kit.player.position.distance_squared_to(_ready_pos) > ASK_MOVE * ASK_MOVE:
		_ready_age = 0.0
		_ready_pos = kit.player.position
		_ready_to = (_by_use[u] as ItemDirector).ready_to(item)
	return _ready_to


func use(item: Dictionary) -> void:
	var u := String(item.get("use", ""))
	if not _by_use.has(u):
		return
	if u in _off:
		kit.hint("Not in here.")
		return
	(_by_use[u] as ItemDirector).use(item)
	_ready_age = INF


func busy() -> bool:
	return _dir != null and _dir.busy()


func steps_aside(item: Dictionary) -> bool:
	return _by_use.has(String(item.get("use", ""))) and (_by_use[String(item["use"])] as ItemDirector).steps_aside(item)


## A tap on open ground, offered to the item in your hand (world_controller).
func on_tap(world: Vector2) -> bool:
	return _dir != null and not String(_held.get("use", "")) in _off and _dir.on_tap(world)


## The selected item changed (or how many of it there are).
func set_held(item: Dictionary) -> void:
	_ready_age = INF
	if String(item.get("key", "")) == String(_held.get("key", "")):
		_held = item
		return
	if _dir != null:
		_dir.set_held({})
	_held = item
	_dir = _by_use.get(String(item.get("use", "")))
	if _view != null:
		_view.queue_free()
		_view = null
	if HeldItemView.shows(String(item.get("key", ""))):
		_view = HeldItemView.make(String(item["key"]))
		kit.player.add_child(_view)
	if _dir != null:
		_dir.set_held(item)
	else:
		show_using({})


## What's drawn in your hand, or null (its `play(...)` swings it).
func held_view() -> HeldItemView:
	return _view


## The same for a friend, or null.
func view_of(avatar: Node) -> HeldItemView:
	for c in avatar.get_children():
		if c is HeldItemView and not c.is_queued_for_deletion():
			return c
	return null


# ── what the items' own code asks ──

## How many of something you carry, by its key.
static func count(key: String) -> int:
	for it in Net.inventory():
		if it is Dictionary and String((it as Dictionary).get("key", "")) == key:
			return int((it as Dictionary).get("quantity", 0))
	return 0


## Tell friends what you're doing with an item: a phase word (12 letters at most), and maybe a place, a count, a colour. `{}` as
## `using` clears it. Bump `n` to say "again".
func show_using(using: Dictionary) -> void:
	if kit.presence != null:
		kit.presence.set_using(using)


func using(key: String, phase: String, at := Vector2.INF, n := 0, c := Color.TRANSPARENT) -> void:
	var u := { "k": key, "ph": phase, "n": n }
	if at != Vector2.INF:
		u["at"] = [snappedf(at.x, 0.5), snappedf(at.y, 0.5)]
	if c.a > 0.0:
		u["c"] = [snappedf(c.r, 0.01), snappedf(c.g, 0.01), snappedf(c.b, 0.01)]
	show_using(u)


## Whether something in this world is used up just now (Server.Harvest: a rock broken, a bush picked), and how long until it's back.
func is_down(id: String) -> bool:
	return int(_down.get(id, 0)) > Time.get_ticks_msec()


func down_left_ms(id: String) -> int:
	return maxi(0, int(_down.get(id, 0)) - Time.get_ticks_msec())


func _read_down() -> void:
	_down.clear()
	for d in Net.harvest_down():
		_down[String(d.get("id", ""))] = Time.get_ticks_msec() + int(d.get("left_ms", 0))


func _on_peer_using(peer_id: String, avatar: Node2D, u: Dictionary) -> void:
	for d in _all:
		d.on_peer(peer_id, avatar, u)


func _on_dev(use_name: String, event: String, payload: Dictionary) -> void:
	if use_name != "dev":
		return
	if event == "stocked":
		kit.wallet(int(payload.get("balance", 0)))
		kit.hint("Your bag is full of everything the shops ask for, and there are 500 more coins.")
	else:
		kit.hint("This server doesn't do that.")
