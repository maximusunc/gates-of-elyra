class_name SeatDirector
extends Node
## SITTING TOGETHER (Lingerlong): the local half. Near a free seat the use button offers "Sit"; a tap sets you
## on it, and a step on the stick gets you up again. While you sit your companion settles beside you and rests (at a
## table, Lingerlong's lounge, it sits up with you by its shape: TablePerch, CompanionView.perch)
## (CompanionView.set_resting), and gets up when you do.
##
## Nothing here is networked. Being seated is a pure function of position and stillness (SeatLogic): you sit on
## the seat's anchor and keep still, so everyone else's screen draws you sitting from your ordinary state packets,
## and theirs draws you standing the moment you move. Remote avatars need nothing from here at all (PlayerView
## looks its seat up as it stops).
##
## Cost: the "is a free seat in reach?" answer is cached and asked again only when you've moved a few px or every
## RECHECK s (others may have sat down); a grid lookup, and only then a pass over who's nearby.

const REACH := 30.0          # px from a seat's anchor you can sit down from
const MOVE := 4.0            # px you move before the answer is asked again
const RECHECK := 0.5         # s before it's asked again regardless
const SETTLE_R := 48.0       # your companion rests once it's this close to you, and slow
const SETTLE_SPEED := 14.0
const SETTLE_WAIT := 9.0     # s it has for lying down its own way (L-12) before it rests where it is
const FRONT_STEP := 0.25     # s between looks at who lies in a seat with a front lip (a hammock)
const SIT_LINES := [
	"You sit down. Nobody here is in a hurry.",
	"You sit for a while. Your companion settles beside you.",
	"A good seat. The afternoon carries on without you.",
	"You sit. The marble is warm from the sun.",
]

var _host: Node
var _player: PlayerView
var _companion: CompanionView
var _presence: PresenceDirector
var _seats: SeatLogic = null
## Seats (index -> true) where sitting down says nothing here: something else speaks there (the Hollow Fire).
var quiet_seats: Dictionary = {}
## What sitting down says, the first couple of times (a world's `sit_lines`, else SIT_LINES).
var _sit_lines: Array = SIT_LINES

var _free := -1               # the free seat in reach, last time we asked
var _asked_at := Vector2.INF
var _age := INF
var _rested := false          # we laid the companion down (so we're the one to get it up)
var _settling := -1.0         # seconds it has been lying down its own way (-1: it isn't)
var _sat_on := -1             # the seat we sat down on (sit_on), while we sit
var _lines := 0
var _rng := RandomNumberGenerator.new()
var _fronts := {}             # seat index -> the seat's front lip (Scenery.add_prop_fronts), shown while occupied
var _front_acc := 0.0


func setup(host: Node, player: PlayerView, companion: CompanionView, presence: PresenceDirector) -> void:
	_host = host
	_player = player
	_companion = companion
	_presence = presence
	_player.stood_up.connect(_on_stood_up)
	_rng.randomize()


## Read this world's seats. Every avatar in it learns them too (PlayerView.seats), so anyone still on an anchor
## is drawn sitting.
func configure(data: Dictionary) -> void:
	var s := SeatLogic.from_spec(data.get("seats", []))
	_seats = null if s.is_empty() else s
	quiet_seats = {}
	var lines: Variant = data.get("sit_lines", null)
	_sit_lines = lines if lines is Array and not (lines as Array).is_empty() else SIT_LINES
	PlayerView.seats = _seats
	_free = -1
	_age = INF


## The front lips of seats that have one (a hammock's sling edge, keyed by the prop id the seat shares): each is
## shown only while someone, us or a friend, is drawn lying there.
func bind_fronts(by_id: Dictionary) -> void:
	_fronts = {}
	_front_acc = FRONT_STEP
	if _seats == null:
		return
	for i in _seats.size():
		var id := String(_seats.seat(i)["id"])
		if by_id.has(id):
			_fronts[i] = by_id[id]


## The world's seats, made (empty) if it has none, so something can add seats to them at runtime (Dozewood's nooks).
## Every avatar learns them (PlayerView.seats).
func ensure_seats() -> SeatLogic:
	if _seats == null:
		_seats = SeatLogic.new()
		PlayerView.seats = _seats
	return _seats


## One more seat's front lip (a hammock in a nook): shown only while someone lies there, like bind_fronts'.
func bind_front(i: int, front: CanvasItem) -> void:
	if front == null:
		_fronts.erase(i)
	else:
		_fronts[i] = front
	_front_acc = FRONT_STEP


func active() -> bool:
	return _seats != null


## Whether we're lying down (a seat whose pose is "lie": a hammock): sat there on purpose, or drawn there because we
## stopped right on its anchor. DOZEWOOD's Deep Night comes down while we do.
func is_lying() -> bool:
	if _seats == null:
		return false
	var i := _sat_on if _player.is_sitting() and _sat_on >= 0 else _player.seat_index()
	return i >= 0 and i < _seats.size() and String(_seats.seat(i)["pose"]) == "lie"


## PLACE ACTION (FishingDirector.places): "Sit" by a free seat ("Lie down" by a hammock or a lounger), "Stand up"
## while sitting. Cached.
func place_action() -> Dictionary:
	if _seats == null:
		return {}
	if _player.is_sitting():
		return { "verb": "Stand up", "icon": "seat", "rank": 0 }
	if _free < 0:
		return {}
	return { "verb": "Lie down" if String(_seats.seat(_free)["pose"]) == "lie" else "Sit", "icon": "seat", "rank": 2 }


func place_use() -> void:
	if _seats == null:
		return
	if _player.is_sitting():
		_player.stand_up()
		return
	_ask(true)
	if _free < 0:
		return
	sit_on(_free)


## Whether someone else is on seat `i` already.
func is_taken(i: int) -> bool:
	return _seats != null and _presence != null and _seats.taken(i, _presence.remote_player_positions())


## Sit on seat `i` (the use button, a seat's own bubble, or a test). `quiet`: say nothing (something else speaks).
func sit_on(i: int, quiet := false) -> void:
	_player.sit(_seats.seat(i)["at"], _seats.stand_point(i))
	_sat_on = i
	_front_acc = FRONT_STEP   # the hammock's edge folds over us on the next update, not a moment later
	_companion.issue_command("come")   # it comes to you, then settles down beside the seat (update)
	_rested = false
	_settling = -1.0
	_free = -1
	_age = INF
	if _lines < 2 and not quiet and not quiet_seats.has(i):   # a word the first couple of times, then just the sitting
		_lines += 1
		_host.show_hint(String(_sit_lines[_rng.randi() % _sit_lines.size()]))


func update(delta: float) -> void:
	if _seats == null:
		return
	_age += delta
	if not _fronts.is_empty():
		_front_acc += delta
		if _front_acc >= FRONT_STEP:
			_front_acc = 0.0
			_show_fronts()
	if _player.is_sitting():
		if _settling >= 0.0 and not _rested:
			_settling += delta
			if _settling >= SETTLE_WAIT or not _companion.lie_down_by_you():
				_companion.set_resting(true)
				_rested = true
			return
		# Your companion comes to you as it always does; once it's close and has slowed (and has done whatever it always
		# does when you sit, L-12), it lies down to rest: its own way, if it has one.
		if not _rested and not _companion.is_resting() and not _companion.is_at_a_habit() and _companion.position.distance_to(_player.position) < SETTLE_R \
				and _companion.velocity.length() < SETTLE_SPEED:
			# at a table it sits up with you by its shape (TablePerch: on the table, a free chair, under it)
			var others: Array = _presence.remote_player_positions() if _presence != null else []
			var perch := TablePerch.choose(_companion.current_form_species(), _player.seat_index(), _seats, others)
			if perch.is_empty():
				if _companion.lie_down_by_you():
					_settling = 0.0
					return
				_companion.set_resting(true)
			else:
				_companion.perch(perch["spot"], float(perch["lift"]))
			_rested = true
		return
	if _rested:
		_get_companion_up()
	_ask(false)


## Look for a free seat in reach of where we stand, unless we asked from about here a moment ago.
func _ask(force: bool) -> void:
	var p := _player.position
	if not force and _age < RECHECK and p.distance_squared_to(_asked_at) < MOVE * MOVE:
		return
	_asked_at = p
	_age = 0.0
	_free = _seats.nearest_free(p, REACH)
	if _free >= 0 and _presence != null:
		# only now, with a seat in reach, look at who else is about (someone may be sitting on it)
		_free = _seats.nearest_free(p, REACH, _presence.remote_player_positions())


func _on_stood_up() -> void:
	_sat_on = -1
	_settling = -1.0
	_get_companion_up()
	_age = INF
	_front_acc = FRONT_STEP


func _get_companion_up() -> void:
	if _rested:
		_companion.set_resting(false)
		_rested = false


## Who lies in a seat with a front lip: us (at once, so it's there the moment we lie down) and friends.
func _show_fronts() -> void:
	var taken := {}
	if _player.is_sitting():
		taken[_player.seat_index()] = true
	if _presence != null:
		for s in _presence.remote_seated():
			taken[int(s["seat"])] = true
	for i in _fronts:
		var f: CanvasItem = _fronts[i]
		if is_instance_valid(f) and f.visible != taken.has(i):
			f.visible = taken.has(i)
