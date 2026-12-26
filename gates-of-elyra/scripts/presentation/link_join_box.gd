class_name LinkJoinBox
extends VBoxContainer
## The "enter a code" piece: bringing your companion onto THIS device (issue 175), with a code from another
## one, or with your six recovery words when there's no other device to ask (a line underneath switches
## between the two; words are let straight in, or told what's wrong with them).
## A code field and a Join button; then "Waiting for your other device to let you in…" with a Cancel,
## until the other device answers. Used in three places: the Devices sheet, the welcome card's "Already
## have a companion?" and the gate when this device was signed out (both through LinkJoinPanel).
##
## If this device already has a companion of its own (`warn_met`), Join first asks plainly whether to
## leave it behind. Net does the asking and the waiting (start_redeem); this only shows how it goes.
## Once linked, Net says identity_changed and the gate rebuilds the world as that player.

## Show the leave-it-behind question before starting (this device's companion is met).
var warn_met := false

## Typing recovery words rather than a code.
var by_words := false

const HOW_CODE := "On the device you already play on, open Menu, Devices, and tap Get a code. Type it here."
const HOW_WORDS := "Type your six recovery words, in order, with a space between them."

var _how: Label
var _swap: LinkButton
var _field: LineEdit
var _join: Button
var _status: Label
var _cancel: Button
var _confirm: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 5)
	_how = UiStyle.label("", 9, UiStyle.MUTED, 500)
	_how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_how)
	var entry := HBoxContainer.new()
	entry.add_theme_constant_override("separation", 5)
	_field = CozySheet.field("")
	_field.add_theme_color_override("font_uneditable_color", UiStyle.MUTED)   # still readable while it waits
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.text_changed.connect(_on_typed)
	_field.text_submitted.connect(func(_t: String) -> void: _on_join())
	entry.add_child(_field)
	_join = CozySheet.pill("Join", _on_join, true)
	_join.disabled = true
	entry.add_child(_join)
	add_child(entry)

	_confirm = VBoxContainer.new()
	_confirm.add_theme_constant_override("separation", 5)
	_confirm.visible = false
	var warn := UiStyle.label("This device's own companion will be left behind, and you'll play here with the one you're bringing. Go ahead?", 9, UiStyle.INK_STRONG, 600)
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm.add_child(warn)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation", 5)
	answers.add_child(CozySheet.pill("Bring it here", _start, true))
	answers.add_child(CozySheet.pill("Keep this one", func() -> void: _confirm.visible = false))
	_confirm.add_child(answers)
	add_child(_confirm)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 5)
	_status = UiStyle.label("", 9, UiStyle.MUTED, 500)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_status)
	_cancel = CozySheet.pill("Cancel", Net.cancel_redeem)
	_cancel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_cancel)
	add_child(foot)

	_swap = LinkButton.new()
	_swap.focus_mode = Control.FOCUS_NONE
	_swap.underline = LinkButton.UNDERLINE_MODE_ALWAYS
	_swap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UiStyle.set_font(_swap, 600, 9)
	_swap.add_theme_color_override("font_color", UiStyle.LABEL)
	_swap.add_theme_color_override("font_hover_color", UiStyle.INK_STRONG)
	_swap.add_theme_color_override("font_pressed_color", UiStyle.INK_STRONG)
	_swap.pressed.connect(func() -> void: use_words(not by_words))
	add_child(_swap)
	use_words(by_words)

	Net.redeem_changed.connect(_on_redeem)
	_show(Net.redeem_state() if Net.is_redeeming() else "")


## Ask for recovery words, or for a code.
func use_words(yes: bool) -> void:
	by_words = yes
	_how.text = HOW_WORDS if yes else HOW_CODE
	_field.placeholder_text = "Your six words" if yes else "Enter a code"
	_field.max_length = 90 if yes else 12   # room for a dash or a space or two
	_field.text = ""
	_swap.text = "Use a code from another device" if yes else "No other device? Use your recovery words"
	_confirm.visible = false
	_status.text = ""
	_status.visible = false
	_join.disabled = true


## Put a code (or words) in the field, as if typed.
func set_code(text: String) -> void:
	_field.text = text
	_on_typed(text)


## Upper-case as they type (codes are shown that way), and only offer Join for a whole code.
## Words are left as typed, with a count of them under the field until there are six.
func _on_typed(text: String) -> void:
	if by_words:
		var n := DeviceLink.count_words(text)
		_join.disabled = n != DeviceLink.WORD_COUNT or Net.is_redeeming()
		_status.text = "" if n == 0 or n == DeviceLink.WORD_COUNT else "%d of %d words" % [n, DeviceLink.WORD_COUNT]
		_status.visible = _status.text != ""
		return
	var up := text.to_upper()
	if up != text:
		var caret := _field.caret_column
		_field.text = up
		_field.caret_column = caret
	_join.disabled = not DeviceLink.is_complete(up) or Net.is_redeeming()


func _on_join() -> void:
	if not _is_whole() or Net.is_redeeming():
		return
	if warn_met:
		_confirm.visible = true
		return
	_start()


func _is_whole() -> bool:
	return DeviceLink.count_words(_field.text) == DeviceLink.WORD_COUNT if by_words else DeviceLink.is_complete(_field.text)


func _start() -> void:
	_confirm.visible = false
	Net.start_redeem(_field.text.strip_edges())


func _on_redeem(state: String) -> void:
	if is_inside_tree():
		_show(state)


func _show(state: String) -> void:
	var waiting := state == "waiting"
	_status.text = LinkRedeem.message(LinkRedeem.WAITING if waiting else state, by_words, Net.redeem_unknown_word())
	_status.add_theme_color_override("font_color", UiStyle.INK_STRONG if waiting or state == LinkRedeem.LINKED else UiStyle.MUTED)
	_cancel.visible = waiting
	_field.editable = not waiting and state != LinkRedeem.LINKED
	_join.disabled = waiting or state == LinkRedeem.LINKED or not _is_whole()
	_swap.visible = not waiting and state != LinkRedeem.LINKED
	_status.visible = _status.text != ""
