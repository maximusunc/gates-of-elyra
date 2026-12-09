class_name HeartbeatWatch
extends RefCounted
## Notices a connection that has died without closing. A phone that moves from wifi to mobile data can leave
## the socket saying "open" for minutes while nothing gets through; the game would sit there, friends frozen,
## and nothing we did would count. Phoenix answers every heartbeat at once, so a heartbeat left unanswered for
## REPLY_TIMEOUT_MS means the link is gone. Pure: Net tells it what it sent and what came back, with the clock.

## How long a heartbeat may go unanswered before the link is taken for dead.
const REPLY_TIMEOUT_MS := 10000

var _ref := ""       # the heartbeat waiting for its answer ("" = none)
var _sent_ms := 0


## A heartbeat went out with this ref. (If one was already waiting, the older one still sets the clock: a
## link that answers nothing must not be kept alive by sending more.)
func sent(ref: String, now_ms: int) -> void:
	if _ref == "":
		_sent_ms = now_ms
	_ref = ref


## A reply arrived for `ref`: if it is the heartbeat's, the link is alive.
func replied(ref: String) -> void:
	if ref != "" and ref == _ref:
		_ref = ""


## True once a heartbeat has waited too long for its answer.
func dead(now_ms: int) -> bool:
	return _ref != "" and now_ms - _sent_ms >= REPLY_TIMEOUT_MS


## A new connection: nothing is waiting.
func reset() -> void:
	_ref = ""
	_sent_ms = 0
