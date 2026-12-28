class_name ChoiceCard
extends CozySheet
## A small card with a title, a line of text and a few choices: the card you get when you tap
## another player (Befriend, Invite home, Send home, Block), and the question when someone invites you
## home (Go / Not now). Emits `chosen(id)` and closes; closing any other way emits `chosen("")`.

signal chosen(id: String)

var title := ""
var text := ""
## [{ id, label, gold?: bool, disabled?: bool }]
var choices: Array = []
## The id of the choice Enter picks (it gets the keyboard focus), for a question whose safe answer
## should be the easy one. Null = none.
var default_choice: Variant = null
var _answered := false


func _build() -> void:
	width = 380.0
	closed.connect(func() -> void:
		if not _answered:
			chosen.emit(""))
	heading(title)
	if text != "":
		note(text)
	# Two across, so even a player's card with everything on it fits a phone held sideways.
	var buttons := GridContainer.new()
	buttons.columns = 2 if choices.size() > 1 else 1
	buttons.add_theme_constant_override("h_separation", 8)
	buttons.add_theme_constant_override("v_separation", 8)
	body.add_child(buttons)
	for c in choices:
		var id := String(c["id"])
		var b := CozySheet.pill(String(c["label"]), _choose.bind(id), bool(c.get("gold", false)))
		b.disabled = bool(c.get("disabled", false))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 150.0
		buttons.add_child(b)
		if default_choice != null and id == String(default_choice):
			b.focus_mode = Control.FOCUS_ALL
			b.grab_focus.call_deferred()


func _choose(id: String) -> void:
	_answered = true
	chosen.emit(id)
	close()
