extends ItemDirector
## BAIT (docs/shops-kit.md; server: Server.Items.Bait). Using it from the bar puts it on your line for its next few
## casts; the server keeps count and says what's left as you cast. A new bait takes the old one's place.

var _line := ""          # the key on the line, "" for none
var _left := 0
var _names := {}         # key -> name, as seen in the bag


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.item_event.connect(_on_event)


func set_held(item: Dictionary) -> void:
	if not item.is_empty():
		_names[String(item.get("key", ""))] = String(item.get("name", "Bait"))


## Bait can be threaded anywhere, so a place's own action (Sit, Haul up) goes first.
func steps_aside(_item: Dictionary) -> bool:
	return true


func ready_to(item: Dictionary) -> Dictionary:
	if String(item.get("key", "")) == _line and _left > 0:
		return { "ready": false, "verb": "On: %d casts left" % _left }
	return { "ready": true, "verb": "Swap bait" if _left > 0 else "Bait your line" }


func use(item: Dictionary) -> void:
	_names[String(item.get("key", ""))] = String(item.get("name", "Bait"))
	Net.send_item("bait", "on", { "key": String(item.get("key", "")) })


func _on_event(use_name: String, event: String, payload: Dictionary) -> void:
	if use_name != "bait" or event != "line":
		return
	var fresh := String(payload.get("key", "")) != _line or int(payload.get("left", 0)) > _left
	_line = String(payload.get("key", ""))
	_left = int(payload.get("left", 0))
	if bool(payload.get("quiet", false)):
		return
	var what := String(_names.get(_line, "Your bait"))
	if bool(payload.get("already", false)):
		kit.hint("%s is already on your line: %d casts left." % [what, _left])
	elif fresh:
		kit.hint("%s is on your line for %d casts. Take up your rod." % [what, _left])
		kit.companion.glance_toward(kit.player.position)
	elif _left > 0:
		kit.hint("%s on the line: %d %s left." % [what, _left, "cast" if _left == 1 else "casts"])
	else:
		kit.hint("That's the last of the %s." % what.to_lower())
