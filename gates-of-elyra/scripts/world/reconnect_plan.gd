class_name ReconnectPlan
extends RefCounted
## When the link to the server drops by itself (a phone put the tab to sleep, wifi changed, the server was
## redeployed), try again by itself before asking the player to. Pure: it only counts and says how long to
## wait; the gate (Lobby) does the connecting.
##
## Two stretches. First a few QUIET tries (the world pauses under a soft line, the gate stays down), which
## cover a blip. Then PATIENT tries: the gate shows, saying it's still trying, with Try again there if the
## player wants it sooner. These cover a server restart (a deploy can take a minute or more), so a player
## isn't stranded on the gate because the server was briefly away.
##
## next_delay() gives the wait before the next try, or -1.0 once they're all used up (then the gate says it
## couldn't get through, with Try again). quiet() says whether the try just counted is one of the quiet
## ones. succeeded() starts afresh, so a later drop gets its own full set of tries.

## Seconds to wait before each quiet try: a moment, then a little longer, then longer still.
const DELAYS := [1.0, 3.0, 8.0]
## ...then, with the gate up, before each patient try: about three minutes more in all.
const PATIENT_DELAYS := [5.0, 10.0, 10.0, 15.0, 15.0, 20.0, 20.0, 30.0, 30.0, 30.0]

var _tries := 0


## The wait before the next try, counting it as made; -1.0 when there are no tries left.
func next_delay() -> float:
	var d := delay_of(_tries)
	if d >= 0.0:
		_tries += 1
	return d


## The wait before try `i` (0 = the first after a drop), or -1.0 past the last.
static func delay_of(i: int) -> float:
	if i < 0:
		return -1.0
	if i < DELAYS.size():
		return float(DELAYS[i])
	i -= DELAYS.size()
	if i < PATIENT_DELAYS.size():
		return float(PATIENT_DELAYS[i])
	return -1.0


## Whether a try is under way (or has been made since the last success).
func trying() -> bool:
	return _tries > 0


## Whether the try under way is still a quiet one (the gate stays down); false once they've run out and
## the gate is showing while it keeps trying.
func quiet() -> bool:
	return _tries > 0 and _tries <= DELAYS.size()


## The link is back (or the player has taken over with Try again): the next drop starts from the first try.
func succeeded() -> void:
	_tries = 0


## Go straight to the patient tries (a first connect failed: there's no world to keep quiet over).
func skip_quiet() -> void:
	_tries = maxi(_tries, DELAYS.size())
