class_name HudTips
extends RefCounted
## Which one-time tips the companion column should show now. A newcomer meets the column with no words on
## it, so the first time each thing appears it is named once: the portrait ("Tap its picture to ask for a
## shape", only once it can take shapes) and each icon ("Call", "Pet", "Go look", "Howl", "Go up"). Pure:
## the column says what is on screen, this says what is due, and remembers what has been shown (the column
## keeps that on the device).

const PORTRAIT := "portrait"

var seen: Array = []


func _init(already_seen: Array = []) -> void:
	seen = already_seen.duplicate()


## The tips due now: "portrait" first (if the companion can take shapes), then each icon id on screen that
## hasn't been named yet, in the order given.
func due(icon_ids: Array, shapes_offered: bool) -> Array:
	var out: Array = []
	if shapes_offered and not seen.has(PORTRAIT):
		out.append(PORTRAIT)
	for id in icon_ids:
		if not seen.has(String(id)) and not out.has(String(id)):
			out.append(String(id))
	return out


## These have been shown: never again.
func mark(ids: Array) -> void:
	for id in ids:
		if not seen.has(String(id)):
			seen.append(String(id))
