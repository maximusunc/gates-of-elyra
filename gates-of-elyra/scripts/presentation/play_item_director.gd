class_name PlayItemDirector
extends ItemDirector
## What the things to play with share (docs/shops-kit.md): their little sounds, and the manners of asking your companion
## to join in: never over an order, and letting go the moment you give one. Its guide command is the same one the
## companion leads you with, so it walks round walls and lapses by itself if nobody renews it.

const SOUND := "res://assets/audio/%s.ogg"

var _players := {}            # "name_nodeid" -> AudioStreamPlayer2D
var _sending := false         # we're the ones guiding the companion just now


## A short sound at `on` (you, or a friend's figure), following the Sound slider.
func sound(name: String, on: Node2D = null, db := -10.0, pitch := 1.0, reach := 600.0) -> void:
	var at: Node2D = on if on != null and is_instance_valid(on) else kit.player
	var id := "%s_%d" % [name, at.get_instance_id()]
	var p: Variant = _players.get(id)
	if not is_instance_valid(p):
		if not ResourceLoader.exists(SOUND % name):
			return
		p = AudioStreamPlayer2D.new()
		p.stream = load(SOUND % name)
		p.max_distance = reach
		p.max_polyphony = 4
		p.attenuation = 1.3
		at.add_child(p)
		_players[id] = p
	p.volume_db = db + Music.sound_offset_db()
	p.pitch_scale = pitch
	p.play()


func world_id() -> String:
	return _world_id


var _world_id := ""


func configure(data: Dictionary) -> void:
	_world_id = String(data.get("world_id", ""))


## Whether your companion has nothing better to do: not under an order, not perched, resting or hiding.
func companion_free() -> bool:
	var c := kit.companion
	if c == null or not c.is_met() or c.is_perched() or c.is_resting() or c.is_hiding():
		return false
	return PlayRules.is_free(c.behavior(), c.pending_command())


## Whether what we asked of it still stands: nothing of yours has come since.
func companion_ours() -> bool:
	var pending := kit.companion.pending_command()
	return (pending == "" or pending == "guide") and (not _sending or not ["come", "pet", "seek", "visit", "settle"].has(kit.companion.behavior()))


## Ask it to head for `at` (call every frame while you mean it). False, having let go, if you've given it an order.
func send_companion(at: Vector2, speed: float, hold := false) -> bool:
	if not companion_ours():
		_sending = false
		return false
	_sending = true
	kit.companion.issue_command("guide", at, { "speed": speed, "hold": hold })
	return true


func release_companion() -> void:
	_sending = false
