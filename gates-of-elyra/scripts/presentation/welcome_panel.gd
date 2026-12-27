class_name WelcomePanel
extends CozySheet
## The newcomer's CARDS: a few short, warm pages that tell someone what Gates of Elyra is and what to do
## next. Each is one named card from data/welcome.json, and a panel plays any sequence of them:
##   * "welcome"  right after the connection gate, for a brand-new player, with a live portrait of
##                their starting look (the creator screen follows it, to make yourself)
##   * "find"     as the search for their companion begins
##   * "keep"     after bonding, once the Gateway has appeared: your six recovery words (its "action")
##   * "explore"  straight after it
##   * all three  again from the gear menu's Welcome (a reread: no search)
## The world controller decides when each plays; this script only lays the words out. Pure
## presentation.

## The reader pressed the last card's button (not emitted when a reread is waved away early).
signal finished()
## The reader tapped a card's small "link" line (the welcome's "Already have a companion? Bring it here").
signal link_pressed()
## The reader pressed a card's own offer ("keep": Get my six words). Say action_done() once it's been taken up.
signal action_pressed()

const DATA_PATH := "res://data/welcome.json"
const PAGE_MIN_HEIGHT := 190.0  # keeps the card from jumping in size between pages

## Which cards to play, in order (keys of "cards" in data/welcome.json).
var card_ids: Array = []
## The last card's button label. "" uses that card's own "button".
var final_button := ""
## For a card with show_avatar: the player's look (PlayerLook).
var look: Dictionary = {}
## Show a card's "link" line, if it has one (only on a newcomer's first welcome, not a reread).
var offer_link := false
## Whether this browser will forget the player when it closes (a private window: Godot can't keep user://
## there). The newcomer's welcome card then says so, gently, once (its "private_note").
var storage_forgets := WelcomePanel.browser_forgets()

var _cards: Array = []
var _index := 0
var _action_taken := false
var _page: VBoxContainer
var _dots: HBoxContainer
var _back: Button
var _next: Button


func _build() -> void:
	width = 320.0
	var data := WelcomePanel.load_data()
	var all: Dictionary = data.get("cards", {})
	for id in card_ids:
		if all.has(id):
			_cards.append(all[id])
	if _cards.is_empty():
		_cards.append({ "heading": "Welcome to Gates of Elyra." })
	_page = VBoxContainer.new()
	_page.custom_minimum_size = Vector2(0, PAGE_MIN_HEIGHT)
	_page.add_theme_constant_override("separation", 6)
	body.add_child(_page)
	_dots = HBoxContainer.new()
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 5)
	body.add_child(_dots)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 8)
	_back = CozySheet.pill("Back", _go_back, false, 10)
	_next = CozySheet.pill("Next", _go_next, true, 10)
	buttons.add_child(_back)
	buttons.add_child(_next)
	body.add_child(buttons)
	_show_page(0)


## The cards' words, from data/welcome.json. An empty dictionary if the file is missing or broken
## (a panel then shows a single fallback line rather than nothing).
## True on the web when the browser won't keep this site's storage (a private or incognito window).
static func browser_forgets() -> bool:
	return OS.has_feature("web") and not OS.is_userfs_persistent()


static func load_data() -> Dictionary:
	var text := FileAccess.get_file_as_string(DATA_PATH)
	var parsed: Variant = JSON.parse_string(text) if text != "" else null
	if parsed is Dictionary:
		return parsed
	push_warning("WelcomePanel: couldn't read %s" % DATA_PATH)
	return {}


func _show_page(i: int) -> void:
	_index = clampi(i, 0, _cards.size() - 1)
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	var card: Dictionary = _cards[_index]
	# The welcome shows YOU ("this is you"); the other cards keep the loading screen's little fox.
	if bool(card.get("show_avatar", false)) and not look.is_empty():
		var portrait := RigPortrait.new()
		portrait.zoom = 2.0
		portrait.walk = true
		portrait.custom_minimum_size = Vector2(80, 84)
		portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_page.add_child(portrait)
		portrait.show_look(look)
	else:
		var fox := TrottingFox.new(1)
		fox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_page.add_child(fox)
	if String(card.get("eyebrow", "")) != "":
		var eb := UiStyle.pixel_label(String(card["eyebrow"]).to_upper(), 7, UiStyle.EYEBROW, 1)
		eb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_page.add_child(eb)
	var h := UiStyle.label(String(card.get("heading", "")), 13, UiStyle.INK_STRONG, 700)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page.add_child(h)
	for para in card.get("body", []):
		var l := note(String(para), _page, UiStyle.INK_SOFT)
		l.add_theme_font_size_override("font_size", 10)
	if String(card.get("tip", "")) != "":
		note(String(card["tip"]), _page)
	if modal and storage_forgets and String(card.get("private_note", "")) != "":
		note(String(card["private_note"]), _page, UiStyle.EYEBROW)
	if String(card.get("action", "")) != "":
		_page.add_child(_action_button(card))
	if offer_link and String(card.get("link", "")) != "":
		_page.add_child(_link_button(String(card["link"])))
	_refresh_controls()


## A card's own offer, as a button under its words; once it's been taken up, a line saying so instead.
func _action_button(card: Dictionary) -> Control:
	if _action_taken:
		var l := UiStyle.label(String(card.get("action_done", "")), 10, UiStyle.EYEBROW, 600)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return l
	var b := CozySheet.pill(String(card["action"]), func() -> void: action_pressed.emit(), true, 10)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return b


func action_done() -> void:
	_action_taken = true
	if is_inside_tree() and not _closed:
		_show_page(_index)


## A quiet, underlined line of text that's a button: small, so it never competes with the card's own.
func _link_button(text: String) -> LinkButton:
	var b := LinkButton.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.underline = LinkButton.UNDERLINE_MODE_ALWAYS
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiStyle.set_font(b, 600, 9)
	b.add_theme_color_override("font_color", UiStyle.LABEL)
	b.add_theme_color_override("font_hover_color", UiStyle.INK_STRONG)
	b.add_theme_color_override("font_pressed_color", UiStyle.INK_STRONG)
	b.pressed.connect(func() -> void: link_pressed.emit())
	return b


func _refresh_controls() -> void:
	for c in _dots.get_children():
		_dots.remove_child(c)
		c.queue_free()
	if _cards.size() > 1:
		for i in _cards.size():
			var dot := Panel.new()
			dot.custom_minimum_size = Vector2(6, 6)
			var sb := StyleBoxFlat.new()
			sb.bg_color = UiStyle.TEXT if i == _index else UiStyle.PILL_BORDER
			sb.set_corner_radius_all(999)
			dot.add_theme_stylebox_override("panel", sb)
			_dots.add_child(dot)
	_back.visible = _index > 0
	if _is_last():
		var own := String((_cards[_index] as Dictionary).get("button", "Close"))
		_next.text = final_button if final_button != "" else own
	else:
		_next.text = String((_cards[_index] as Dictionary).get("next", "Next")) if not _action_taken else "Next"
	# While a card's own offer is waiting, that's the bright button and moving on is the quiet one.
	if String((_cards[_index] as Dictionary).get("action", "")) != "" and not _action_taken:
		UiStyle.pill_button(_next, 10)
	else:
		UiStyle.gold_button(_next, 10)


func _is_last() -> bool:
	return _index >= _cards.size() - 1


func _go_next() -> void:
	if _closed:
		return  # already fading out; a second press mustn't finish twice
	if _is_last():
		finished.emit()
		close()
	else:
		_show_page(_index + 1)


func _go_back() -> void:
	if _index > 0:
		_show_page(_index - 1)


## Keyboard paging: Enter/Space or → for Next, ← for Back. Claimed here so they don't also reach the
## world underneath (where Enter would Examine). Esc still closes a non-modal panel (CozySheet).
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		_go_next()
		return
	if event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		_go_back()
		return
	super._unhandled_input(event)
