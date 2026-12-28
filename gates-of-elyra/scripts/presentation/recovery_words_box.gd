class_name RecoveryWordsBox
extends VBoxContainer
## Your six recovery words (issue 175): what brings your companion back when this device is lost, or its
## browser is cleared. Used in the Devices sheet, and on a card of its own (RecoveryWordsPanel) that the
## newcomer's "Keep it safe" card opens. Three faces:
##   * none made yet: what they're for, and "Get my words";
##   * just made: the six of them, large, with Copy. This is the only time they can be seen;
##   * made before: when, and "New words" (which asks first: new ones end the old).
## Net asks and the server makes them; it keeps only a scrambled form, so nothing can show them again.

var _shown := false   # the words are up: nothing may redraw over them


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	Net.account_received.connect(_on_account)
	Net.recovery_words_received.connect(_show_words)
	_render()


func _on_account(_developer: bool, _made_ms: int) -> void:
	if is_inside_tree() and not _shown:
		_render()


func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()


func _note(text: String, color := UiStyle.MUTED) -> Label:
	var l := UiStyle.label(text, UiStyle.BODY, color, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _render() -> void:
	_clear()
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	var made := Net.words_made_ms()
	var words: Label
	var b: Button
	if made <= 0:
		words = _note("Six plain words that bring your companion back if you lose this device, or its browser is cleared.")
		b = CozySheet.pill("Get my words", _ask, true)
	else:
		var now := int(Time.get_unix_time_from_system() * 1000.0)
		words = _note("You made your words %s. If you've lost them, you can make new ones." % DeviceLink.made_text(made, now))
		b = CozySheet.pill("New words", _confirm_new)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(words)
	r.add_child(b)
	add_child(r)


func _ask() -> void:
	_clear()
	add_child(_note("Finding you six good words…"))
	Net.request_recovery_words()


func _confirm_new() -> void:
	var card := ChoiceCard.new()
	card.title = "Make new words?"
	card.text = "The words you have now will stop working. Your companion stays just as it is."
	card.choices = [{ "id": "new", "label": "New words", "gold": true }, { "id": "", "label": "Keep the old" }]
	card.default_choice = ""
	card.chosen.connect(func(choice: String) -> void:
		if choice == "new":
			_ask())
	var sheet: Node = self
	while sheet.get_parent() != null and not (sheet is CozySheet):
		sheet = sheet.get_parent()
	sheet.get_parent().add_child(card)


func _show_words(words: Array) -> void:
	if not is_inside_tree() or words.is_empty():
		return
	_shown = true
	_clear()
	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiStyle.DEEP
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	frame.add_theme_stylebox_override("panel", sb)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 5)
	for i in words.size():
		var cell := HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 4)
		cell.add_child(UiStyle.label(str(i + 1), UiStyle.SMALL, UiStyle.MUTED, 500))
		cell.add_child(UiStyle.label(String(words[i]), 16, UiStyle.INK_STRONG, 700))
		grid.add_child(cell)
	frame.add_child(grid)
	add_child(frame)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	var how := _note("Write them down somewhere safe: they're only shown now. Anyone who has them can play as you.", UiStyle.INK_SOFT)
	how.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(how)
	var copy := CozySheet.pill("Copy", func() -> void: pass)
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(" ".join(PackedStringArray(words)))
		copy.text = "Copied")
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(copy)
	add_child(r)
