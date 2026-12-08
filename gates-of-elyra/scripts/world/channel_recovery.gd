class_name ChannelRecovery
extends RefCounted
## What to do when the server's side of the world we're in breaks while the connection itself stays up.
##
## The server runs one small process (a channel) per player per world. If it crashes, the socket stays open
## and only that world goes deaf: our own walking still looks fine, but nothing we do reaches the server and
## friends freeze. Net notices (the server's "phx_error" / "phx_close" for our join, or "unmatched topic"
## answers) and asks this what to do:
##   * the first loss is retried once, quietly (most crashes are one-offs);
##   * a second loss within WINDOW_MS of the first, a rejoin that's refused, or one that doesn't answer
##     within REJOIN_TIMEOUT_MS gives up: the player gets a card (Back to the Vale / Try again).
## Try again is one more rejoin; if that breaks too, the card comes straight back (no second quiet retry).
## Pure state, times passed in, so it's tested without a server.

const WINDOW_MS := 60000
const REJOIN_TIMEOUT_MS := 10000

enum { OK, REJOINING, BROKEN }

var state := OK
var _last_lost_ms := -1
var _rejoin_started_ms := 0


## Our channel was lost. Returns "rejoin" (try once, quietly) or "broken" (give up: show the card).
func lost(now_ms: int) -> String:
	if state == BROKEN:
		return "broken"
	if state == REJOINING or (_last_lost_ms >= 0 and now_ms - _last_lost_ms < WINDOW_MS):
		state = BROKEN
		return "broken"
	state = REJOINING
	_last_lost_ms = now_ms
	_rejoin_started_ms = now_ms
	return "rejoin"


## The player asked to try again from the card. One rejoin; another loss soon after goes straight to the card.
func retry(now_ms: int) -> void:
	state = REJOINING
	_last_lost_ms = now_ms
	_rejoin_started_ms = now_ms


## The server welcomed us back. True if that ended a rejoin.
func joined() -> bool:
	if state != REJOINING:
		return false
	state = OK
	return true


## The rejoin was refused. True if that means giving up.
func join_failed() -> bool:
	if state != REJOINING:
		return false
	state = BROKEN
	return true


## Called while rejoining. True the moment the rejoin has taken too long (give up).
func timed_out(now_ms: int) -> bool:
	if state != REJOINING or now_ms - _rejoin_started_ms < REJOIN_TIMEOUT_MS:
		return false
	state = BROKEN
	return true


## A fresh start: a new connection, or we went to another world on purpose.
func reset() -> void:
	state = OK
	_last_lost_ms = -1
	_rejoin_started_ms = 0
