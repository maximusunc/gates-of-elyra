class_name SoundPanel
extends CozySheet
## The SOUND sheet (gear menu): one slider for the background music's volume. The music follows the
## slider while you drag, so you set it by ear; the choice is saved on this device when you let go
## (the Music autoload keeps it, see music_player.gd).
##
## HSlider is Godot's built-in horizontal slider Control: it holds a value between min_value and
## max_value and emits value_changed as it moves, and drag_ended when the finger or mouse lets go.

var _amount: Label


func _build() -> void:
	width = 340.0
	eyebrow("Sound")
	heading("Music")
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Music.volume
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.slider(slider)
	r.add_child(slider)
	_amount = UiStyle.label("", UiStyle.BUTTON_TEXT, UiStyle.INK_STRONG, 700)
	_amount.custom_minimum_size = Vector2(48, 0)
	_amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(_amount)
	body.add_child(r)
	_show(slider.value)
	slider.value_changed.connect(func(v: float) -> void:
		Music.set_volume(v, false)
		_show(v))
	slider.drag_ended.connect(func(_changed: bool) -> void: Music.set_volume(slider.value))
	note("The middle is the quiet background level each world is made for.")
	# A tap on the track (not a drag) still saves: drag_ended doesn't fire for it, so save on close too.
	closed.connect(func() -> void: Music.set_volume(slider.value))


func _show(v: float) -> void:
	_amount.text = "Off" if v <= 0.0 else "%d%%" % roundi(v * 100.0)
