class_name LullabyListener
extends RefCounted
## BOBBLEDOWN's LULLABY STAND (docs/worlds/bobbledown.md): seven note-bubbles anyone can ring, heard by everyone. This
## listens to the notes as they come (yours and everyone else's, in the order they reach this screen) and says when the
## Burbler's lullaby has just been played through: every note of `tune`, in order, none more than `gap` seconds after
## the one before. Who played which note doesn't matter, so two or three people can play it together.
##
## Forgiving, because nothing here should feel like a test: a note that repeats the one just heard (a friend's echo, a
## double tap) is let pass; a wrong note simply starts listening again (and if it's the tune's first note, it counts as
## that). Pure: notes and times in, a bool out.

const ECHO := 0.6          # s: the same note again this soon is an echo, not a mistake

var tune: Array = []
var gap := 12.0

var _at := 0               # how many notes of the tune we've heard in a row
var _last_t := -INF
var _last_note := -1


func _init(t: Array = [], g: float = 12.0) -> void:
	tune = t.duplicate()
	gap = g


## A note was rung at time `t` (seconds, any clock that only goes forward). True when it completes the tune.
func hear(note: int, t: float) -> bool:
	if tune.is_empty():
		return false
	if _at > 0 and t - _last_t > gap:
		_at = 0
	if _at > 0 and note == _last_note and t - _last_t <= ECHO:
		_last_t = t
		return false
	_last_note = note
	_last_t = t
	if note == int(tune[_at]):
		_at += 1
	elif note == int(tune[0]):
		_at = 1
	else:
		_at = 0
	if _at >= tune.size():
		_at = 0
		return true
	return false


## How far into the tune we are (0 = waiting for its first note).
func progress() -> int:
	return _at


func reset() -> void:
	_at = 0
	_last_t = -INF
	_last_note = -1
