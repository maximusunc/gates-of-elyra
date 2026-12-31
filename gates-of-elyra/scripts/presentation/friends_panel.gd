class_name FriendsPanel
extends CozySheet
## Friends (FR-0..FR-5), from the gear menu: who you are (your generated name, with a New name button,
## and your friend code), adding someone by their code, requests waiting for you, your
## friends (whether they're home or playing), with Remove and Block one tap further in, and the switch that closes
## your home to visitors. It reads Net's snapshot and re-draws whenever the server sends a fresh one, so
## it's never out of date while it's open.

var _you: VBoxContainer       # the left column: your name and code, adding someone, your home
var _them: VBoxContainer      # the right one: requests, and your friends
var _code_field: LineEdit
var _result: Label
var _copy_button: Button


func _build() -> void:
	width = 660.0
	eyebrow("Friends")
	heading("You and your friends")
	var cols := CozySheet.columns(body)
	_you = cols[0]
	_them = cols[1]
	Net.friends_received.connect(func(_s: Dictionary) -> void: _render())
	Net.profile_received.connect(func(_n: String, _c: String) -> void: _render())
	Net.friend_result.connect(_on_friend_result)
	_render()
	Net.request_friends()


func _render() -> void:
	var typed := _code_field.text if _code_field != null else ""
	var result_text := _result.text if _result != null else ""
	for box in [_you, _them]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	var snap := Net.friends_snapshot()

	# Who you are.
	section("You", _you)
	row(Net.my_name() if Net.my_name() != "" else "…", [CozySheet.pill("New name", Net.reroll_name)], _you)
	_copy_button = CozySheet.pill("Copy", _copy_code)
	_copy_button.disabled = Net.friend_code() == ""
	row(Net.friend_code() if Net.friend_code() != "" else "…", [_copy_button], _you, "Your friend code. Send it to a friend.")

	# Add by code.
	section("Add a friend", _you)
	var add := HBoxContainer.new()
	add.add_theme_constant_override("separation", 8)
	_code_field = CozySheet.field("Their friend code")
	_code_field.text = typed
	_code_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_field.text_submitted.connect(func(_t: String) -> void: _send_code())
	add.add_child(_code_field)
	add.add_child(CozySheet.pill("Ask", _send_code, true))
	_you.add_child(add)
	_result = note(result_text, _you)
	_result.visible = result_text != ""

	# Your home.
	section("Your home", _you)
	var home_closed := bool(snap.get("home_closed", false))
	row("Closed to visitors" if home_closed else "Open to friends",
		[CozySheet.pill("Open it" if home_closed else "Close it", _set_home_closed.bind(not home_closed), home_closed)], _you,
		"Nobody can visit until you open it." if home_closed else "They can visit any time.")

	# Requests waiting for you.
	var incoming: Array = snap.get("incoming", [])
	if not incoming.is_empty():
		section("Waiting for you", _them)
		for r in incoming:
			var id := String(r["id"])
			var who := String(r["name"])
			row(who, [
				CozySheet.pill("Accept", Net.accept_friend.bind(id), true),
				_more(_ask_about_request.bind(id, who)),
			], _them, "Would like to be friends")

	# Your friends.
	section("Your friends", _them)
	var friends: Array = snap.get("friends", [])
	if friends.is_empty():
		note("No friends yet. Tap someone you meet, or share your code.", _them)
	for f in friends:
		row(String(f["name"]), [_more(_ask_about_friend.bind(String(f["id"]), String(f["name"])))], _them, FriendsPanel.status_text(f))


## The "..." at the end of a row: the things you'd seldom want, and never want to press by accident.
func _more(on_press: Callable) -> Button:
	var b := CozySheet.pill("···", on_press)
	b.name = "More"
	b.tooltip_text = "More"
	b.add_theme_font_size_override("font_size", 20)
	UiStyle.touchable(b, 52.0)
	return b


func _ask_about_friend(id: String, who: String) -> void:
	_ask(who, "", [{ "id": "remove", "label": "Remove friend" }, { "id": "block", "label": "Block" }, { "id": "", "label": "Never mind", "gold": true }], id)


func _ask_about_request(id: String, who: String) -> void:
	_ask(who, "They'd like to be friends.", [{ "id": "decline", "label": "Not now" }, { "id": "block", "label": "Block" }, { "id": "", "label": "Never mind", "gold": true }], id)


func _ask(title: String, text: String, choices: Array, id: String) -> void:
	var card := ChoiceCard.new()
	card.title = title
	card.text = text
	card.choices = choices
	card.chosen.connect(_answer.bind(id))
	get_parent().add_child(card)


func _answer(choice: String, id: String) -> void:
	match choice:
		"remove": Net.remove_friend(id)
		"decline": Net.decline_friend(id)
		"block": Net.block_player(id)


func _set_home_closed(yes: bool) -> void:
	Net.set_home_closed(yes)


## Put our friend code on the clipboard (the browser's, on the web build), and say so on the button
## for a moment.
func _copy_code() -> void:
	DisplayServer.clipboard_set(Net.friend_code())
	var button := _copy_button
	button.text = "Copied!"
	get_tree().create_timer(1.5, true).timeout.connect(func() -> void:
		if is_instance_valid(button):
			button.text = "Copy")


## "In their home", "Playing", or "Away": how a friend is right now.
static func status_text(f: Dictionary) -> String:
	if bool(f.get("home_now", false)):
		return "In their home"
	if bool(f.get("online", false)):
		return "Playing"
	return "Away"


func _send_code() -> void:
	var code := _code_field.text.strip_edges()
	if code == "":
		return
	Net.request_friend_by_code(code)
	_say("Asking…")


func _on_friend_result(r: Dictionary) -> void:
	if _result == null:
		return
	if bool(r.get("ok", false)):
		_code_field.text = ""
		_say(("You and %s are friends now." if String(r.get("status", "")) == "friends" \
			else "Asked %s. They'll see it next time they look.") % String(r.get("name", "them")))
	else:
		_say(FriendsPanel.reason_text(String(r.get("reason", ""))))


func _say(line: String) -> void:
	_result.text = line
	_result.visible = line != ""


static func reason_text(reason: String) -> String:
	match reason:
		"no_such_code": return "No one has that code."
		"self": return "That's your own code."
		"already_friends": return "You're already friends."
		_: return "That didn't go through."
