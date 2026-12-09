class_name ReconnectPlan
extends RefCounted
## When the link to the server drops by itself (a phone put the tab to sleep, wifi changed, the server was
## redeployed), try again QUIETLY a few times before showing the player the gate. Pure: it only counts and
## says how long to wait; the gate (Lobby) does the connecting.
##
## next_delay() gives the wait before the next quiet try, or -1.0 once they're used up (then the gate shows
## with Try again). succeeded() starts afresh, so a later drop gets its own full set of tries.

## Seconds to wait before each quiet try: a moment, then a little longer, then longer still.
const DELAYS := [1.0, 3.0, 8.0]

var _tries := 0


## The wait before the next quiet try, counting it as made; -1.0 when there are no tries left.
func next_delay() -> float:
	if _tries >= DELAYS.size():
		return -1.0
	var d: float = DELAYS[_tries]
	_tries += 1
	return d


## Whether a quiet try is under way (or has been made since the last success).
func trying() -> bool:
	return _tries > 0


## The link is back: the next drop starts from the first try again.
func succeeded() -> void:
	_tries = 0
