extends PlayItemDirector
## THE FRIEND COMPASS. In your hand its needle swings to the nearest friend who is here with you. Use changes which
## friend. With none here it says what the game already knows: whether one is at home, or out somewhere.

const LOOK_EVERY := 0.25
const ASK_EVERY := 30.0      # s between asking the server who our friends are

var _picked := ""            # a friend you chose, while they're here
var _shown := ""             # the friend the needle is on
var _look := 0.0
var _asked := ASK_EVERY
var _here: Array = []        # [{ id, pos, name }]
var _n := 0


func set_held(item: Dictionary) -> void:
	_picked = ""
	_shown = ""
	_look = 0.0
	if not item.is_empty():
		Net.request_friends()
		_asked = 0.0
	else:
		items.show_using({})


func ready_to(_item: Dictionary) -> Dictionary:
	return { "ready": true, "verb": "Next friend" if _here.size() > 1 else "Who?" }


func steps_aside(_item: Dictionary) -> bool:
	return not kit.player.is_sitting()


func use(_item: Dictionary) -> void:
	_read()
	if _here.is_empty():
		kit.hint(elsewhere())
		return
	_picked = PlayRules.compass_next(_here, kit.player.position, _shown)
	_look = 0.0
	_point()
	var name := _name(_shown)
	if name != "":
		kit.hint("The needle swings to %s." % name)


## What we can say when nobody we know is here.
func elsewhere() -> String:
	var friends: Array = Net.friends_snapshot().get("friends", [])
	if friends.is_empty():
		return "No friends yet. Tap somebody to say hello."
	for f in friends:
		if bool(f.get("home_now", false)):
			return "%s is at home. You could visit." % String(f.get("name", "A friend"))
	for f in friends:
		if bool(f.get("online", false)):
			return "%s is out somewhere else in Elyra." % String(f.get("name", "A friend"))
	return "None of your friends are about just now."


func _name(id: String) -> String:
	for f in _here:
		if String(f["id"]) == id:
			return String(f["name"])
	return ""


func _read() -> void:
	_here = []
	if kit.presence == null:
		return
	for f in Net.friends_snapshot().get("friends", []):
		var id := String(f.get("id", ""))
		var p: Variant = kit.presence.peer_position(id)
		if p is Vector2:
			_here.append({ "id": id, "pos": p, "name": String(f.get("name", "A friend")) })


func _point() -> void:
	var view := items.held_view()
	if view == null or not view.has_method("point"):
		return
	var id := PlayRules.compass_friend(_here, kit.player.position, _picked)
	if id != _picked:
		_picked = ""
	var at: Variant = null
	for f in _here:
		if String(f["id"]) == id:
			at = f["pos"]
	view.point(PlayRules.needle(kit.player.position, at) if at is Vector2 else NAN)
	if id != _shown:
		_shown = id
		_n += 1
		if at is Vector2:
			items.using("friend_compass", "to", at, _n)
		else:
			items.show_using({})


func update(delta: float) -> void:
	_asked += delta
	if _asked >= ASK_EVERY:
		_asked = 0.0
		Net.request_friends()
	_look -= delta
	if _look > 0.0:
		return
	_look = LOOK_EVERY
	_read()
	_point()


func on_peer(_peer_id: String, avatar: Node2D, using: Dictionary) -> void:
	var view := items.view_of(avatar)
	if view == null or view.key != "friend_compass":
		return
	var at: Variant = using.get("at") if String(using.get("k", "")) == "friend_compass" else null
	view.point(PlayRules.needle(avatar.position, Vector2(float(at[0]), float(at[1]))) if at is Array else NAN)
