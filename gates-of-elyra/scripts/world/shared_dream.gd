class_name SharedDream
extends RefCounted
## SHARED DREAMS (Dozewood, issue #188) as pure logic: when your companion is asleep in a nap spot and a friend's
## companion is asleep in the SAME spot, the two of them dream one dream together. No nodes, nothing drawn: the
## SharedDreamDirector feeds it which spot your companion sleeps in (-1 awake) and what it knows of everyone else's
## (each friend's identity carries `rest`, their companion's spot while it sleeps), and turns the answer into a
## bigger, moonlit bubble, the Moon-Hollow lighting up, and a page of the Dream-book.
##
## The rule:
##   * PARTNERS are the peers whose companion is asleep (`spot` >= 0) in the same spot as yours, and (when this
##     screen can see their companion at all) lying near that spot (`near`, the director's check of the puppet's
##     position: an identity flag and a body somewhere else is not a shared dream).
##   * The dream becomes SHARED once there has been at least one partner for `hold` seconds (so a friend's companion
##     flickering awake for a frame doesn't start or stop anything).
##   * It stays shared while there is a partner, and `linger` seconds after the last one wakes (it fades, it doesn't
##     pop). It ends at once if YOUR companion wakes.
##   * `had` is set the first time a dream is shared (this visit), and `partners_had` keeps everyone you have shared
##     a dream with this visit, in the order you first did.
## Events from `update`: "begin" (it became shared), "join" (someone else's companion joined a shared dream), "end".

const DEFAULTS := {
	"hold": 2.0,     # seconds asleep together before the dream is shared
	"linger": 6.0,   # seconds a shared dream lasts after the last partner wakes
}

## Whether the dream is shared right now.
var shared := false
## Who it is shared with right now (peer ids, sorted). Kept while it lingers.
var mates: Array = []
## True once a dream has been shared (this visit).
var had := false
## Everyone a dream has been shared with this visit, in the order it first was.
var partners_had: Array = []

var _cfg: Dictionary = {}
var _together := 0.0
var _apart := 0.0


func _init(cfg: Dictionary = {}) -> void:
	_cfg = DEFAULTS.duplicate()
	for k in cfg:
		if DEFAULTS.has(k):
			_cfg[k] = float(cfg[k])


## The peers asleep in the same spot as you: `my_spot` (-1 awake), `peers` [{ id, spot, near? }] (spot -1 awake;
## near defaults to true, for a peer whose companion isn't drawn here). Sorted, each once.
static func partners(my_spot: int, peers: Array) -> Array:
	var out: Array = []
	if my_spot < 0:
		return out
	for p in peers:
		if not (p is Dictionary):
			continue
		var id := String(p.get("id", ""))
		if id == "" or id in out:
			continue
		if int(p.get("spot", -1)) == my_spot and bool(p.get("near", true)):
			out.append(id)
	out.sort()
	return out


## Whether `pos` and `companion` both stand within reach of a place (the Moon-Hollow): you within `reach` of it,
## your companion within `companion_reach`.
static func together_at(at: Vector2, player: Vector2, companion: Vector2, reach: float, companion_reach: float) -> bool:
	return player.distance_to(at) <= reach and companion.distance_to(at) <= companion_reach


## One step: `my_spot` where your companion sleeps (-1 awake), `peers` as for `partners`. Returns
## { shared, with, events }.
func update(delta: float, my_spot: int, peers: Array) -> Dictionary:
	var events: Array = []
	var now := partners(my_spot, peers)
	if my_spot < 0:
		_together = 0.0
		_apart = 0.0
		if shared:
			shared = false
			mates = []
			events.append("end")
		return { "shared": shared, "with": mates, "events": events }
	if not now.is_empty():
		_together += delta
		_apart = 0.0
		if not shared and _together >= float(_cfg["hold"]):
			shared = true
			had = true
			mates = now
			events.append("begin")
			_remember(now)
		elif shared:
			var joined := now.any(func(id: String) -> bool: return not id in mates)
			mates = now
			if joined:
				events.append("join")
			_remember(now)
	else:
		_together = 0.0
		if shared:
			_apart += delta
			if _apart >= float(_cfg["linger"]):
				shared = false
				mates = []
				_apart = 0.0
				events.append("end")
	return { "shared": shared, "with": mates, "events": events }


## Forget this visit (leaving the world).
func reset() -> void:
	shared = false
	mates = []
	had = false
	partners_had = []
	_together = 0.0
	_apart = 0.0


func _remember(ids: Array) -> void:
	for id in ids:
		if not id in partners_had:
			partners_had.append(id)
