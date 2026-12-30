class_name TeaDirector
extends Node
## DROWSE-TEA (Dozewood, docs/dozewood-replay-design.md, "Third pass", B; issue #182): a thing to make, carry and
## share. Created by world_controller in every world (a cup can be sipped anywhere you can sit) and freed with it.
##
##   * HERBS grow wild in Dozewood (drowsy blossoms, moss-mint, lilac sleepbuds): ordinary pickups, HarvestDirector's
##     (examine one and it's yours; it grows back a few minutes later for everyone).
##   * The KETTLE hangs over the Hollow Fire (FireView draws it; the world's `hangout.tea` says where). Near it, or sat
##     round the fire, with two herbs in your bag, Use says "Brew"; a tap or Examine on the kettle brews too. The
##     server makes the cup (Server.Tea: the herbs consumed, a cup granted onto your hotbar, ledgered) and the kettle
##     sings. The day's flavour (a name and a colour, TeaAlmanac from the UTC date) is the same for everyone.
##   * SIP: with the cup selected and you sitting (anywhere: a log by the fire, a toadstool, Lingerlong's benches) Use
##     says "Sip". The server takes the cup (the sink) and tells everyone else (`sipped`); everyone sees steam rise from
##     a little cup in your hands and a saucer set down by your companion.
##   * What it does: for `drowsy_seconds` after a sip your companion drifts off at a nap spot in `fill_scale` of the
##     time (DozeDirector reads TeaAlmanac.drowse_scale over Net.tea_until_ms). Never needed for anything.
##   * POUR for someone: a player's card offers "Pour them a cup" (SocialDirector); the server moves one of your cups
##     to them (`give_tea`), and they're told.
##
##   * ANY DRINK (Lingerlong's bar pours them, docs/worlds/lingerlong.md): an item of category "drink" sips the same
##     way, in any world (`sip_tea` with its key). Its glass, colour and words are data/drinks.json (ItemIcon.drink_look);
##     no drowsiness, but your companion gets a little dish too.
##
## The words and numbers live in data/tea.json (everywhere) and the world's `hangout.tea.lines` (by the kettle).
## Cost: nothing per frame but the cached place_action check; the steam and saucers animate only while they live.

const DATA_PATH := "res://data/tea.json"
const CUP_KEY := "drowse_tea"
const HERB_KEYS := ["drowsy_blossom", "moss_mint", "sleepbud"]
var _ingredients: Array = HERB_KEYS.duplicate()   # what goes in the pot (spec `hangout.tea.ingredients`)
const ANSWER_WAIT := 4.0        # s before we stop waiting on the server's answer
const FRIEND_LINE_GAP := 20.0   # s between "a friend sips" lines
const FRIEND_LINE_NEAR := 420.0 # ...and only for someone this near
const SAUCER_AT := Vector2(9, 4)

static var _data: Dictionary = {}

## Overridable for the smoke tests (no server there): how a brew / sip is sent.
var send_brew: Callable = func() -> void: Net.send_brew_tea()
var send_sip: Callable = func(item: String) -> void: Net.send_sip_tea("" if item == CUP_KEY else item)
## The examine list (the world controller's): the kettle is added to it.
var interactables: Array = []

var _host: Node
var _player: PlayerView
var _companion: CompanionView
var _presence: PresenceDirector
var _scenery: Node2D
var _fire: FireView = null
var _kettle := Vector2.INF        # where the kettle hangs ([x, y] of hangout.tea.kettle), or INF for none
var _reach := 72.0
var _per_cup := 2
var _lines: Dictionary = {}       # the world's hangout.tea.lines
var _fire_seats: Dictionary = {}  # seats round the fire (sat there, you can reach the kettle)
var _naps := false                # this world has nap spots (the cup's drowsiness matters here)
var _herbs := 0                   # herbs we carry (from the inventory, cached)
var _cups := 0                    # cups we carry
var _drinks: Dictionary = {}      # any other drink we carry: key -> how many
var _brew_wait := 0.0             # waiting on the server's answer to a brew (s left)
var _sip_wait := 0.0              # ...to a sip
var _since_friend_line := INF
var _rng := RandomNumberGenerator.new()


## The shared data (data/tea.json), loaded once.
static func data() -> Dictionary:
	if _data.is_empty():
		_data = WorldData.load_json(DATA_PATH)
	return _data


## How much quicker a cup makes a companion drift off (data's `fill_scale`).
static func fill_scale() -> float:
	return float(data().get("fill_scale", 0.5))


## Today's tea (its name and colour), by the server's clock.
static func today() -> Dictionary:
	var fl: Array = data().get("flavours", [])
	var day := DreamAlmanac.day_of(Net.server_unix_ms())
	return { "name": TeaAlmanac.flavour_name(day, fl), "color": TeaAlmanac.flavour_color(day, fl) }


func setup(host: Node, player: PlayerView, companion: CompanionView, presence: PresenceDirector, scenery: Node2D) -> void:
	_host = host
	_player = player
	_companion = companion
	_presence = presence
	_scenery = scenery
	_rng.randomize()
	Net.inventory_received.connect(_on_inventory)
	Net.tea_brewed.connect(_on_brewed)
	Net.tea_sipped.connect(_on_sip_ok)
	Net.sipped.connect(_on_sipped)
	Net.tea_given.connect(_on_given)
	Net.tea_poured.connect(_on_poured)
	Net.tea_refused.connect(_on_refused)
	if Net.has_inventory():
		_on_inventory(Net.inventory())


## Read this world's kettle (`hangout.tea`), hang it over the fire, and put it on the examine list. Call AFTER
## HangoutDirector.configure (the fire's view and seats).
func configure(data: Dictionary, fire: FireView, fire_seats: Dictionary) -> void:
	var tea: Dictionary = (data.get("hangout", {}) as Dictionary).get("tea", {})
	_naps = String(((data.get("secret", {}) as Dictionary).get("reveal", {}) as Dictionary).get("type", "")) == "dream"
	_fire = fire
	_fire_seats = fire_seats
	_lines = tea.get("lines", {})
	_kettle = Vector2.INF
	if tea.has("kettle"):
		_kettle = WorldData.to_vec2(tea["kettle"])
		_reach = float(tea.get("reach", 72.0))
		_per_cup = maxi(1, int(tea.get("herbs", 2)))
		# THE WORLD KIT: what goes in the pot (item keys; Server.Tea reads the same). The cup stays drowse-tea.
		var ing: Variant = tea.get("ingredients", [])
		_ingredients = (ing as Array).duplicate() if ing is Array and not (ing as Array).is_empty() else HERB_KEYS.duplicate()
		if Net.has_inventory():
			_on_inventory(Net.inventory())
		if _fire != null:
			_fire.set_kettle(true)
		interactables.append({
			"pos": _kettle, "label": "the kettle", "id": "tea_kettle", "tags": ["warm", "together"], "kind": "kettle",
			"render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false, "kettle": true,
		})


func has_kettle() -> bool:
	return _kettle != Vector2.INF


func cups() -> int:
	return _cups


func herbs() -> int:
	return _herbs


func update(delta: float) -> void:
	_brew_wait = maxf(0.0, _brew_wait - delta)
	_sip_wait = maxf(0.0, _sip_wait - delta)
	_since_friend_line += delta


# ── the kettle ──

## Whether you're where you can brew: by the kettle, or sat on a log round the fire.
func at_kettle() -> bool:
	if not has_kettle():
		return false
	if _player.is_sitting() and _fire_seats.has(_player.seat_index()):
		return true
	return _player.position.distance_to(_kettle) <= _reach


## PLACE ACTION (FishingDirector.places): "Brew" by the kettle with enough herbs. Above "Sit" (a log by the fire
## offers both; you can sit after).
func place_action() -> Dictionary:
	if not has_kettle() or _herbs < _per_cup or _brew_wait > 0.0 or not at_kettle():
		return {}
	return { "verb": "Brew", "icon": "kettle", "rank": 3 }


func place_use() -> void:
	brew()


## Brew a cup (Use, or a tap / Examine on the kettle). Says why not, when it can't.
func brew() -> void:
	if not has_kettle() or _brew_wait > 0.0:
		return
	if _herbs < _per_cup:
		_say_world("need", _line("brew_need"))
		return
	if not at_kettle():
		_host.show_hint(_line("brew_away"))
		return
	_brew_wait = ANSWER_WAIT
	send_brew.call()
	_companion.notify_interaction(_kettle, "tea_kettle", ["warm", "together"])


## A tap or Examine on the kettle brews (true: handled).
func on_entry(entry: Dictionary) -> bool:
	if not entry.has("kettle"):
		return false
	if _herbs < _per_cup:
		_say_world("need", _line("brew_need"))
	else:
		brew()
	return true


func _on_brewed(cups: int) -> void:
	_brew_wait = 0.0
	_cups = maxi(_cups, cups)
	if _fire != null and _fire.has_kettle():
		_fire.brew()
	var line := String(_lines.get("brewed", "You pour a cup of %s. It's on your hotbar."))
	_host.show_hint(line % String(today()["name"]) if line.contains("%s") else line)
	_companion.delight_at(_kettle if has_kettle() else _player.position)


# ── sipping ──

## How many of a drink we carry (the cup of drowse-tea by default).
func held(key := CUP_KEY) -> int:
	return _cups if key == CUP_KEY else int(_drinks.get(key, 0))


## Whether Use with a drink in hand (a cup of tea unless another key) would sip right now: sitting, holding one, not
## already waiting on one.
func can_sip(key := CUP_KEY) -> bool:
	return _player.is_sitting() and held(key) > 0 and _sip_wait <= 0.0


## Use with a drink selected (the cup of tea unless another key).
func use_cup(key := CUP_KEY) -> void:
	if _sip_wait > 0.0:
		return
	if held(key) <= 0:
		_host.show_hint(_line("no_cup"))
		return
	if not _player.is_sitting():
		_host.show_hint(_line("sit_first" if key == CUP_KEY else "sit_first_drink"))
		return
	_sip_wait = ANSWER_WAIT
	send_sip.call(key)


## The colour of a drink (the day's tea for a cup of tea; a drink's own, data/drinks.json).
static func drink_color(key: String) -> Color:
	if key == CUP_KEY:
		return today()["color"]
	var c: Variant = ItemIcon.drink_look(key).get("color", null)
	return FishingDirector.color_of(c) if c != null else Color(0.9, 0.8, 0.7)


## The server took the cup: steam, a saucer, the drowsiness, a word. (Any other drink: its glass, a dish, its line.)
func _on_sip_ok(left: int, item := CUP_KEY) -> void:
	_sip_wait = 0.0
	if item != CUP_KEY:
		_drinks[item] = left
		var dc := drink_color(item)
		SipFx.show_on(_player, dc, float(data().get("sip_seconds", 4.5)), item)
		if _companion.is_met():
			_set_saucer(_companion, dc)
		_host.show_hint(String(ItemIcon.drink_look(item).get("sip", "You sip your drink.")))
		return
	_cups = left
	var d := data()
	var t := today()
	SipFx.show_on(_player, t["color"], float(d.get("sip_seconds", 4.5)))
	if _companion.is_met():
		_set_saucer(_companion, t["color"])
	var now := Net.server_unix_ms()
	Net.tea_until_ms = TeaAlmanac.drowsy_until(now, Net.tea_until_ms, float(d.get("drowsy_seconds", 300.0)))
	var lines: Array = (d.get("lines", {}) as Dictionary).get("sip", [])
	var line := String(lines[_rng.randi() % lines.size()]) if not lines.is_empty() else ""
	if line.contains("%s"):
		line = line % String(t["name"])
	if _naps:
		line += " " + _line("sip_drowsy")
	_host.show_hint(line.strip_edges())


## Someone ELSE sipped: steam in their hands, a saucer by their companion (if they're drawn here).
func _on_sipped(by: String, item := CUP_KEY) -> void:
	if by == Net.local_id() or _presence == null:
		return
	var avatar := _presence.peer_avatar(by)
	if avatar == null:
		return
	var dc := drink_color(item)
	SipFx.show_on(avatar, dc, float(data().get("sip_seconds", 4.5)), item)
	var comp := _presence.peer_companion(by)
	if comp != null:
		_set_saucer(comp, dc)
	if _since_friend_line >= FRIEND_LINE_GAP and avatar.position.distance_to(_player.position) <= FRIEND_LINE_NEAR:
		_since_friend_line = 0.0
		var line := _line("sipped_friend")
		if line.contains("%s"):
			line = line % _presence.peer_name(by)
		if line != "":
			line = line[0].to_upper() + line.substr(1)   # "a wanderer sips..." starts the sentence
		_host.show_hint(line)


## A saucer of tea set down just in front of a companion, in the scenery (so it depth-sorts), fading after a while.
func _set_saucer(comp: Node2D, tint: Color) -> SaucerView:
	var sv := SaucerView.new()
	sv.name = "TeaSaucer"
	var face := 1.0
	if comp.has_method("look_dir"):
		face = -1.0 if (comp.call("look_dir") as Vector2).x < -0.2 else 1.0
	sv.position = comp.position + Vector2(SAUCER_AT.x * face, SAUCER_AT.y)
	sv.tint = tint
	sv.life = float(data().get("saucer_seconds", 45.0))
	_scenery.add_child(sv)
	return sv


## The saucers set down right now (tests).
func saucers() -> Array:
	return _scenery.get_children().filter(func(n: Node) -> bool: return n is SaucerView and not n.is_queued_for_deletion())


# ── pouring for someone ──

func _on_given(_to: String, name: String, left: int) -> void:
	_cups = left
	var line := _line("given")
	if line.count("%s") == 2:
		line = line % [name, String(today()["name"])]
	_host.show_hint(line)


func _on_poured(_from: String, name: String) -> void:
	var line := _line("poured")
	if line.count("%s") == 2:
		line = line % [name, String(today()["name"])]
	_host.show_hint(line)


func _on_refused(act: String, reason: String) -> void:
	match act:
		"brew":
			_brew_wait = 0.0
			if reason == "away":
				_host.show_hint(_line("brew_away"))
			elif reason == "not_enough":
				_host.show_hint(_line("brew_need"))
		"sip":
			_sip_wait = 0.0
			if reason == "not_enough":
				_host.show_hint(_line("no_cup"))
		"give":
			if reason == "away":
				_host.show_hint(_line("give_away"))
			elif reason == "not_here":
				_host.show_hint(_line("give_gone"))
			elif reason == "not_enough":
				_host.show_hint(_line("no_cup"))


# ── helpers ──

func _on_inventory(items: Array) -> void:
	_herbs = 0
	_cups = 0
	_drinks.clear()
	for it in items:
		if not (it is Dictionary):
			continue
		var key := String((it as Dictionary).get("key", ""))
		var q := int((it as Dictionary).get("quantity", 0))
		if key in _ingredients:
			_herbs += q
		elif key == CUP_KEY:
			_cups += q
		elif String((it as Dictionary).get("category", "")) == "drink":
			_drinks[key] = int(_drinks.get(key, 0)) + q


func _line(key: String) -> String:
	return String((data().get("lines", {}) as Dictionary).get(key, ""))


## A line from the world's own tea words, else the shared one.
func _say_world(key: String, fallback: String) -> void:
	var line := String(_lines.get(key, fallback))
	if line != "":
		_host.show_hint(line)


## A little cup in a sipper's hands, steam curling up from it, lifted to the lips once or twice. A child of the
## avatar (so it moves and depth-sorts with it); frees itself.
class SipFx extends Node2D:
	const LAP := Vector2(5, -2)      # the cup held in the lap (x mirrored to the side you face)
	const LIPS := Vector2(2, -8)     # ...and lifted to the lips
	const SIPS := [0.25, 0.62]       # when, as shares of its life
	var tint := Color(0.84, 0.66, 0.46)
	var life := 4.5
	var key := "drowse_tea"          # which drink: a cup of tea, or a glass (ItemIcon.draw_drink)
	var _age := 0.0
	var _sips := 0

	static func show_on(parent: Node2D, color: Color, seconds: float, drink := "drowse_tea") -> SipFx:
		var old := parent.get_node_or_null("TeaSip")
		if old != null:
			old.queue_free()
		var fx := SipFx.new()
		fx.name = "TeaSip"
		fx.tint = color
		fx.life = seconds
		fx.key = drink
		parent.add_child(fx)
		return fx

	func _process(delta: float) -> void:
		_age += delta
		if _age >= life:
			queue_free()
			return
		if _sips < SIPS.size() and _age >= life * float(SIPS[_sips]):
			_sips += 1
			LandFx.sound(self, "res://assets/audio/food_sip.ogg", Vector2.ZERO, -13.0)
		queue_redraw()

	func _draw() -> void:
		var a := minf(1.0, minf(_age / 0.3, (life - _age) / 0.5))
		var side := 1.0
		var raise := 0.0
		var p := get_parent()
		if p != null and p.has_method("facing"):
			var f: Vector2 = p.call("facing")
			side = -1.0 if f.x < -0.2 else 1.0
		# sat on a seat that raises the figure (or lowers it), the hands go with it
		if p is PlayerView and PlayerView.seats != null and (p as PlayerView).seat_index() >= 0:
			raise = float(PlayerView.seats.seat((p as PlayerView).seat_index()).get("pose_lift", 0.0))
		# lifted to the lips twice, held in the lap between
		var lift := 0.0
		for at in SIPS:
			var t := (_age / life - float(at)) / 0.14
			if t > -1.0 and t < 1.0:
				lift = maxf(lift, cos(t * PI * 0.5))
		var c := LAP.lerp(LIPS, lift) * Vector2(side, 1.0) - Vector2(0, raise)
		var look := {} if key == "drowse_tea" else ItemIcon.drink_look(key)
		if key == "drowse_tea":
			ItemIcon.draw_cup(self, c, 0.38, tint, a, 0.0)
		else:
			ItemIcon.draw_drink(self, key, c, 0.38, tint, a, 0.0)
		if bool(look.get("fizz", false)) or bool(look.get("sparkle", false)):
			# bubbles (or little stars) rising out of the glass and winking out
			for k in 4:
				var t := fposmod(_age * 0.8 + float(k) / 4.0, 1.0)
				var q := c + Vector2(sin(float(k) * 2.4 + _age) * 1.6, -2.0 - t * 9.0)
				var col := Color(0.9, 0.92, 1.0, 0.8 * a * (1.0 - t)) if not bool(look.get("sparkle", false)) \
					else Color(tint.lightened(0.5), 0.9 * a * (1.0 - t))
				draw_circle(q, 0.5 + 0.4 * (1.0 - t), col)
		if key != "drowse_tea" and not bool(look.get("hot", false)):
			return
		# steam: three wisps rising and swaying, fading as they go
		for k in 3:
			var t := fposmod(_age * 0.55 + float(k) / 3.0, 1.0)
			var q := c + Vector2(sin(_age * 2.0 + float(k) * 2.1) * 2.0 * (0.4 + t), -3.0 - t * 16.0)
			SoftGlow.draw(self, q, 1.4 + 3.2 * t, Color(1.0, 0.98, 1.0, 0.5 * a * sin(t * PI)), 1.0)


## A saucer of tea on the ground before a companion. A y-sorted node in the Scenery; it fades in, a ripple goes
## round it now and then (being lapped), and it fades away after `life` seconds.
class SaucerView extends Node2D:
	var tint := Color(0.84, 0.66, 0.46)
	var life := 45.0
	var _age := 0.0
	var _since := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= life:
			queue_free()
			return
		# redrawn only a few times a second (a ripple is slow), and every frame while fading in or out
		_since += delta
		if _since >= 0.2 or _age < 0.5 or life - _age < 1.5:
			_since = 0.0
			queue_redraw()

	func _draw() -> void:
		var a := minf(1.0, minf(_age / 0.5, (life - _age) / 1.5))
		draw_set_transform(Vector2(0, 0.5), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 6.5, Color(0.10, 0.08, 0.20, 0.22 * a))
		draw_circle(Vector2(0, -1.2), 5.6, Color(0.70, 0.66, 0.84, a))
		draw_circle(Vector2(0, -2.0), 5.0, Color(0.95, 0.93, 0.99, a))
		draw_circle(Vector2(0, -2.2), 3.4, Color(tint.darkened(0.1), a))
		var r := fposmod(_age * 0.6, 1.0)
		draw_arc(Vector2(0, -2.2), 1.0 + 2.2 * r, 0.0, TAU, 12, Color(1, 1, 1, 0.45 * a * (1.0 - r)), 0.6, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
