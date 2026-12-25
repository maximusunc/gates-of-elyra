extends ItemDirector
## A made-up item's code, for tests/smoke_shops.gd: remembers what it was told.

var used := 0
var held := {}
var able := true


func ready_to(_i: Dictionary) -> Dictionary:
	return { "ready": able, "verb": "Strike" if able else "Find a rock" }


func use(_i: Dictionary) -> void:
	used += 1


func set_held(i: Dictionary) -> void:
	held = i
