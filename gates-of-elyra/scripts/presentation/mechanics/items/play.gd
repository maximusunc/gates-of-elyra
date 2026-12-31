extends PlayItemDirector
## THE INSTRUMENTS (tin whistle, hand drum, small harp; server: Server.Items.Play). With one in the hand, Use opens a row of
## notes above the button (or keys H J K L U I O); each tap sounds one, near and far, and everyone here hears it, a moment
## after you played it so a tune keeps its time. Little notes drift up, and a companion near by sways, or comes and lies
## down to listen. All of it is in one key, so nothing anyone plays together is wrong. Walking puts the row away.

const KEYS := [KEY_H, KEY_J, KEY_K, KEY_L, KEY_U, KEY_I, KEY_O, KEY_M]
const CLOSE := 160.0        # your companion listens to music within this
const LIE_AFTER := 3        # notes before it comes to lie down
const QUIET := 3.5          # s without a note before it gets up again
const SIDE := Vector2(26, 6)
const LOUD := { "whistle": -15.0, "drum": -7.0, "harp": -5.0 }   # dB, so none drowns the others

var _key := ""
var _attrs: Dictionary = {}
var _row: NoteRow = null
var _open_at := Vector2.INF
var _listen_to := Vector2.ZERO
var _notes := 0
var _quiet := 0.0
var _sway := 0.0
var _lying := false          # we laid it down
var _going := false
var _later: Array = []       # friends' notes waiting for their moment
var _fx := {}                # node id -> NoteFx


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.item_event.connect(_on_event)


func always() -> bool:
	return true


func set_held(item: Dictionary) -> void:
	_close()
	_key = String(item.get("key", ""))
	_attrs = item.get("attrs", {}) if item.get("attrs", {}) is Dictionary else {}


func ready_to(_item: Dictionary) -> Dictionary:
	return { "ready": true, "verb": "Put away" if _row != null else "Play" }


func steps_aside(_item: Dictionary) -> bool:
	return not kit.player.is_sitting()


func use(_item: Dictionary) -> void:
	if _row != null:
		_close()
		return
	var notes: Array = _attrs.get("notes", [])
	if notes.is_empty():
		return
	_row = NoteRow.new()
	_row.name = "NoteRow"
	_row.voice = String(_attrs.get("voice", ""))
	_row.notes = notes
	_row.tapped.connect(play_note)
	var ui: Node = kit.host.get_node("UI")
	ui.add_child(_row)
	if kit.host.has_method("make_room_for_notes"):
		_row.keep_clear(kit.host.make_room_for_notes(_row.buttons(), NoteRow.D))
	_open_at = kit.player.position
	kit.hint("Tap the notes. Nothing you play can go wrong.")


func _close() -> void:
	if _row != null:
		_row.queue_free()
		_row = null
		if kit.host.has_method("make_room_for_notes"):
			kit.host.make_room_for_notes([], 0.0)


## Sound note `n` of what's in your hand.
func play_note(n: int) -> void:
	var notes: Array = _attrs.get("notes", [])
	if _key == "" or n < 0 or n >= notes.size():
		return
	if _row != null:
		_row.flash(n)
	_heard(kit.player, _key, String(_attrs.get("voice", "")), int(notes[n]), float(n) / maxf(1.0, float(notes.size() - 1)))
	Net.send_item("play", "note", { "key": _key, "n": n, "t": kit.now_ms() })


## A note sounding on somebody: the sound, the instrument moving, a little note drifting up, and the listening.
func _heard(who: Node2D, key: String, voice: String, midi: int, high: float) -> void:
	sound("play_%s_%d" % [voice.validate_filename(), midi], who, float(LOUD.get(voice, -10.0)), 1.0, float(_attrs.get("reach", 520)))
	var view: HeldItemView = items.held_view() if who == kit.player else items.view_of(who)
	if view != null and view.key == key:
		view.play("shake" if voice == "drum" else "poke")
	var fx: NoteFx = _fx.get(who.get_instance_id())
	if not is_instance_valid(fx):
		fx = NoteFx.new()
		fx.name = "Notes"
		who.add_child(fx)
		_fx[who.get_instance_id()] = fx
	fx.add(clampf(high, 0.0, 1.0))
	_listened(who.position)


func _on_event(use_name: String, event: String, payload: Dictionary) -> void:
	if use_name != "play" or event != "note":
		return
	var wait := PlayRules.note_wait_ms(int(payload.get("t", 0)), kit.now_ms())
	_later.append({ "note": payload, "in": float(wait) / 1000.0 })


func _friend_note(d: Dictionary) -> void:
	var avatar: Node2D = kit.presence.peer_avatar(String(d.get("by", ""))) if kit.presence != null else null
	if avatar != null:
		_heard(avatar, String(d.get("key", "")), String(d.get("voice", "")), int(d.get("midi", 0)), float(d.get("n", 0)) / 8.0)


func _listened(at: Vector2) -> void:
	if kit.companion == null or kit.companion.position.distance_to(at) > CLOSE:
		return
	_listen_to = at
	_notes += 1
	_quiet = 0.0
	_sway = 0.8


func update(delta: float) -> void:
	for d in _later.duplicate():
		d["in"] -= delta
		if d["in"] <= 0.0:
			_later.erase(d)
			_friend_note(d["note"])
	if _row != null and kit.player.position.distance_squared_to(_open_at) > 36.0:
		_close()
	if _notes == 0:
		return
	_quiet += delta
	var c := kit.companion
	if _sway > 0.0:
		_sway = maxf(0.0, _sway - delta)
		c.rotation = sin(Time.get_ticks_msec() * 0.008) * 0.06 * minf(1.0, _sway * 2.0)
	if _lying and (c.pending_command() != "" or c.position.distance_to(_listen_to) > CLOSE + 40.0 or _quiet > QUIET):
		_lying = false
		c.set_resting(false)
	elif _going:
		var spot := _listen_to + SIDE
		if c.position.distance_to(spot) < 14.0:
			_going = false
			release_companion()
			c.set_resting(true)
			_lying = true
		elif _quiet > QUIET or not send_companion(spot, 70.0):
			_going = false
			release_companion()
	elif _notes >= LIE_AFTER and not _lying and _quiet < 0.5 and companion_free():
		c.glance_toward(_listen_to)
		_going = true
	if _quiet > QUIET + 1.0 and not _lying and not _going:
		_notes = 0
		c.rotation = 0.0


func _unhandled_key_input(event: InputEvent) -> void:
	if _row == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var i := KEYS.find((event as InputEventKey).physical_keycode)
	if i >= 0 and i < (_attrs.get("notes", []) as Array).size():
		play_note(i)
		get_viewport().set_input_as_handled()


## The row of notes: round buttons, thumb-sized, low to high, just above the item bar and the Use button.
class NoteRow extends Control:
	signal tapped(n: int)
	const D := 46.0
	const GAP := 3.0
	var voice := ""
	var notes: Array = []
	var _buttons: Array = []
	var _lit: Array = []
	var _column := Rect2()     # the companion column, to keep clear of

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in notes.size():
			var b := Control.new()
			b.name = "Note%d" % i
			b.mouse_filter = Control.MOUSE_FILTER_STOP
			b.size = Vector2(D, D)
			b.draw.connect(_draw_note.bind(i, b))
			b.gui_input.connect(_on_input.bind(i, b))
			add_child(b)
			_buttons.append(b)
			_lit.append(0.0)
		set_process(false)
		_layout()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and is_node_ready():
			_layout()

	func _layout() -> void:
		var n := _buttons.size()
		var y := size.y - Hotbar.CLEAR - D
		var right := size.x - 12.0
		if _column.size.x > 0.0 and _column.end.y > y - 6.0:
			right = _column.position.x - 8.0
		var x := right - n * D - (n - 1) * GAP
		for i in n:
			# the drum's edge and higher notes sit a little higher: a hint of a tune's shape
			(_buttons[i] as Control).position = Vector2(x + i * (D + GAP), y - float(i % 2) * 4.0)

	func keep_clear(column: Rect2) -> void:
		_column = column
		_layout()

	func buttons() -> Array:
		return _buttons

	func flash(i: int) -> void:
		if i >= 0 and i < _lit.size():
			_lit[i] = 1.0
			set_process(true)
			(_buttons[i] as Control).queue_redraw()

	func _process(delta: float) -> void:
		var any := false
		for i in _lit.size():
			if _lit[i] > 0.0:
				_lit[i] = maxf(0.0, _lit[i] - delta * 3.0)
				(_buttons[i] as Control).queue_redraw()
				any = any or _lit[i] > 0.0
		if not any:
			set_process(false)

	## Any finger works, not just the first (TapInput), so chords and quick runs answer.
	func _on_input(event: InputEvent, i: int, b: Control) -> void:
		if TapInput.is_touch_twin(event):
			b.accept_event()
		elif TapInput.press_at(event) != null:
			tapped.emit(i)
			b.accept_event()

	func _draw_note(i: int, b: Control) -> void:
		var c := Vector2(D, D) * 0.5
		var lit: float = _lit[i]
		var u := float(i) / maxf(1.0, float(notes.size() - 1))
		var fill: Color = UiStyle.HUD_BG.lerp(UiStyle.ACCENT, 0.25 + lit * 0.75)
		b.draw_circle(c + Vector2(0, 2), D * 0.5, Color(UiStyle.INK, 0.7))
		b.draw_circle(c, D * 0.5, UiStyle.INK)
		b.draw_circle(c, D * 0.5 - 2.0, fill)
		# a little bar, longer for a lower note
		var w := lerpf(22.0, 9.0, u)
		b.draw_rect(Rect2(c.x - w * 0.5, c.y - 1.5, w, 3.0), Color(1, 1, 1, 0.9))


## Little notes drifting up off somebody who's playing.
class NoteFx extends Node2D:
	const LIFE := 1.6
	var _notes: Array = []      # [{ age, x, hue }]

	func add(high: float) -> void:
		_notes.append({ "age": 0.0, "x": (high - 0.5) * 18.0 + randf_range(-3.0, 3.0), "hue": high })
		if _notes.size() > 14:
			_notes.pop_front()
		z_index = 20
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		for d in _notes:
			d["age"] += delta
		while not _notes.is_empty() and float(_notes[0]["age"]) > LIFE:
			_notes.pop_front()
		if _notes.is_empty():
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		for d in _notes:
			var t: float = d["age"]
			var at := Vector2(float(d["x"]) + sin(t * 4.0 + float(d["x"])) * 3.0, -30.0 - t * 18.0)
			var col := Color.from_hsv(0.12 + float(d["hue"]) * 0.45, 0.35, 1.0, clampf((LIFE - t) / 0.6, 0.0, 1.0))
			var ink := Color(0.15, 0.1, 0.15, col.a * 0.8)
			draw_circle(at + Vector2(0, 1), 2.6, ink)
			draw_circle(at, 2.0, col)
			draw_line(at + Vector2(1.6, 0), at + Vector2(1.6, -8), ink, 2.2)
			draw_line(at + Vector2(1.6, 0), at + Vector2(1.6, -8), col, 1.1)
			draw_line(at + Vector2(1.6, -8), at + Vector2(5, -5.5), col, 1.4)
