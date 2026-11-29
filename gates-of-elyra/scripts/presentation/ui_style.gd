class_name UiStyle
extends RefCounted
## The game's shared UI voice — the wardrobe screen's design language, lifted out as tokens
## plus tiny factories so every surface (HUD chips, menus, dialogs, the wardrobe itself)
## reads as one hand: deep sea-blue panels, foam-white text, chunky bottom-drop buttons,
## sea-glass teal for the one primary action, Space Grotesk text with Silkscreen for tiny
## pixel caps. The palette is "Sea Glass" (2026-11): the same deep blue as the loading
## screens (tools/gen_loading.py BG), so a menu reads as a piece of that night.
##
## Pure presentation helpers: no state, no scene assumptions. Screens call the factories
## and keep their own layout.

# ---- palette: Sea Glass ----
const DEEP := Color("0d1b2a")         # the loading screens' backdrop; the darkest blue
const INK := Color("0b1a24")          # hard outlines and frames, text on the teal button
const TEXT := Color("e9f1f0")         # primary text on panels (foam), and light fills/carets
const INK_STRONG := Color("e9f1f0")   # headings on panels
const INK_SOFT := Color("d0e0e0")     # body text on panels and on the HUD's dark buttons
const MUTED := Color("8eaab4")        # secondary text on panels
const MUTED_2 := Color("6a8794")      # captions, placeholders
const LABEL := Color("9fbcc4")        # small section labels, the coin count
const LEGEND_TEXT := Color("7d99a4")  # legend / fine print, a disabled button's text
const PANEL_TOP := Color("13263a")    # panel fill (gradient top)
const PANEL_BOTTOM := Color("10223a") # panel gradient bottom
const PILL_BG := Color("1a3048")      # idle pill / tile / field fill
const PILL_BORDER := Color("2b4a66")  # idle pill border
const PILL_TEXT := Color("c4d6d8")    # idle pill text
const SELECTED_BG := Color("1d4450")  # a selected tile or slot (teal-tinted)
const TAB_ON_BG := Color("e9f1f0")    # active pill / segment fill (foam on the dark panel)
const TAB_ON_TEXT := Color("0d1b2a")  # active pill / segment text
const TOGGLE_TRACK := Color("0e1f31")
const TOGGLE_IDLE_TEXT := Color("8eaab4")
const ACCENT := Color("5ec4b6")       # sea glass: the primary-action button, focus rings, fills
const DIVIDER := Color("22405a")
const EYEBROW := Color("7fd6c9")      # tiny Silkscreen eyebrows (CUSTOMIZE, THE GREAT GATE)
const PAPER := Color("e9f1f0")        # light text on dark pills
const DANGER := Color("f0907f")       # a careful action (Leave): soft coral
const PRIMARY_BG := Color("1f3d57")   # the everyday big tiles (Bag, Wardrobe, Journal), a step lighter
const GEM_GOLD := Color("f2c65a")     # treasure: coins, "Secret found", a lit trick
const BADGE_GOLD := Color("c2902f")
# On-world (HUD) button chrome: translucent deep blue over the grass, a dark drop.
const HUD_BG := Color(19.0 / 255.0, 38.0 / 255.0, 58.0 / 255.0, 0.92)
const HUD_BORDER := Color(4.0 / 255.0, 12.0 / 255.0, 20.0 / 255.0, 0.6)
# Dark translucent pills floating over the world (nameplates, badges).
const DARK_PILL_BG := Color(10.0 / 255.0, 22.0 / 255.0, 34.0 / 255.0, 0.76)
const DARK_PILL_BORDER := Color(233.0 / 255.0, 241.0 / 255.0, 240.0 / 255.0, 0.28)


# ---- text ----
static func label(text: String, size: int, color: Color, weight := 400) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	var f := UiFonts.grotesk(weight)
	if f != null:
		l.add_theme_font_override("font", f)
	return l


static func pixel_label(text: String, size: int, color: Color, spacing := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	var f := UiFonts.pixel(false, spacing)
	if f != null:
		l.add_theme_font_override("font", f)
	return l


## Give any Control the UI face at a weight (and optionally a size) — for nodes that
## already exist (scene labels, buttons) rather than ones built by the factories above.
static func set_font(c: Control, weight: int, size := -1) -> void:
	var f := UiFonts.grotesk(weight)
	if f != null:
		c.add_theme_font_override("font", f)
	if size > 0:
		c.add_theme_font_size_override("font_size", size)


static func set_button_text_color(b: Button, color: Color) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, color)


## Apply styleboxes across a button's states (hover shares normal; pressed may differ).
static func set_button_boxes(b: Button, sb: StyleBox, pressed: StyleBox = null) -> void:
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", pressed if pressed != null else sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


# ---- boxes ----
## The on-world button chrome (the wardrobe's back chevron): translucent deep-blue tile with a
## dark border and a chunky hard bottom drop. Also drawable directly for custom icons.
static func hud_box(radius := 10, pressed := false, pad_h := 0.0, pad_v := 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var bg := HUD_BG
	if pressed:
		bg = Color(bg.r * 0.92, bg.g * 0.92, bg.b * 0.92, bg.a)
	sb.bg_color = bg
	sb.set_border_width_all(2)
	sb.border_width_bottom = 4
	sb.border_color = HUD_BORDER
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


## A centred dialog panel (the dock's cousin): deep-blue fill, dark border, rounded.
static func panel_box(radius := 12, margin := 14.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_TOP
	sb.set_border_width_all(2)
	sb.border_color = INK
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb


# ---- buttons ----
## An on-world (HUD) button: deep-blue tile, dark border, hard bottom drop, foam text.
static func hud_button(b: Button, font_size := 11, weight := 600, radius := 10, pad_h := 12.0, pad_v := 5.0) -> void:
	b.focus_mode = Control.FOCUS_NONE
	set_font(b, weight, font_size)
	set_button_text_color(b, INK_SOFT)
	set_button_boxes(b, hud_box(radius, false, pad_h, pad_v), hud_box(radius, true, pad_h, pad_v))


## The primary-action button (the wardrobe's Equip look): sea-glass fill inside a hard ink
## frame whose thick bottom edge is the drop shadow.
static func gold_button(b: Button, font_size := 10, radius := 8, pad_h := 12.0, pad_v := 7.0) -> void:
	b.focus_mode = Control.FOCUS_NONE
	set_font(b, 700, font_size)
	set_button_text_color(b, INK)
	var sb := StyleBoxFlat.new()
	sb.bg_color = ACCENT
	sb.set_border_width_all(2)
	sb.border_width_bottom = 5
	sb.border_color = INK
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	var pressed := sb.duplicate() as StyleBoxFlat
	pressed.bg_color = ACCENT.darkened(0.08)
	set_button_boxes(b, sb, pressed)
	# A disabled teal button sinks into the panel so it still reads but can't be pressed.
	var off := sb.duplicate() as StyleBoxFlat
	off.bg_color = PILL_BG
	off.border_color = INK
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_color_override("font_disabled_color", LEGEND_TEXT)


## A quiet pill button (the wardrobe's idle category pill) — secondary actions on panels.
static func pill_button(b: Button, font_size := 10, weight := 600, radius := 999, pad_h := 12.0, pad_v := 5.0) -> void:
	b.focus_mode = Control.FOCUS_NONE
	set_font(b, weight, font_size)
	set_button_text_color(b, PILL_TEXT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = PILL_BG
	sb.set_border_width_all(2)
	sb.border_color = PILL_BORDER
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	var pressed := sb.duplicate() as StyleBoxFlat
	pressed.bg_color = PILL_BG.lightened(0.06)
	set_button_boxes(b, sb, pressed)
