class_name StopMotion
extends RefCounted
## A world made of clay is photographed a picture at a time: everybody takes a new pose 12 times a second and holds it in between (animators call it "on twos").
## ClayGround counts the pictures; a node marked as clay ("redrawn_in": "clay") asks here whether it may change its pose yet. Only the pose waits: where somebody is
## goes on being drawn every frame, so nothing feels slow to answer.

const POSES := 12.0          # a second: whoever is alive
const THINGS := 6.0          # the river, the leaves, whatever floats by

static var picture := 0      # which one we're on


## Whether `n` has already posed for this picture. Asking when it hasn't counts as posing.
static func posed(n: Object) -> bool:
	if n.get_meta("redrawn_in", "") != "clay":
		return false
	if n.get_meta("posed_for", -1) == picture:
		return true
	n.set_meta("posed_for", picture)
	return false


## What `n` is drawn with: `now`, or for a clay one whatever it took for this picture.
static func hold(n: Object, now: Array) -> Array:
	if n.get_meta("redrawn_in", "") != "clay":
		return now
	if n.get_meta("held_for", -1) == picture:
		return n.get_meta("held")
	n.set_meta("held_for", picture)
	n.set_meta("held", now)
	return now
