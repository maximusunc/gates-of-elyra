class_name ActionSounds
extends RefCounted
## The short sounds of the things you do: an axe biting, a line whirring out, a fish on, a coin on the counter. One table of
## them all, and one way to play one: `ActionSounds.play(on, "chop", at)`. The files are assets/audio/act_<name>.ogg, rendered by
## tools/gen_action_sounds.py, which brings every one to the same loudness, so the levels here can be compared with each other.
##
## Each plays through an AudioStreamPlayer2D: Godot's player for a sound that HAS A PLACE. It is louder in the ear on its side
## of the screen, and fades to nothing `REACH` px away, so a friend chopping across the wood is a soft knock over there.
## They follow the Sound slider like everything else.

const PATH := "res://assets/audio/act_%s.ogg"
const REACH := 600.0
const AT_ONCE := 10        # sounds still ringing before another is let go by
const FRIEND_DB := -6.0    # somebody else's, beside your own

## name -> [takes (0: one file, no number), level in dB, how far the pitch wanders each time]
const SOUNDS := {
	"chop": [3, -6.0, 0.05], "pomf": [2, -7.0, 0.06], "timber": [0, -6.0, 0.05], "flump": [0, -7.0, 0.05],
	"cast": [0, -8.0, 0.03], "plip": [0, -11.0, 0.06], "reel": [0, -12.0, 0.04], "bite": [0, -6.0, 0.0],
	"ring_0": [0, -11.0, 0.0], "ring_1": [0, -10.5, 0.0], "ring_2": [0, -10.0, 0.0], "ring_3": [0, -9.5, 0.0], "ring_4": [0, -7.0, 0.0],
	"land": [0, -6.0, 0.0], "rare": [0, -5.0, 0.0], "oddment": [0, -7.0, 0.04], "slip": [0, -9.0, 0.0],
	"stone": [2, -10.0, 0.06], "stick": [2, -10.0, 0.06], "sprig": [2, -11.0, 0.08],
	"dig": [2, -8.0, 0.06], "rustle": [0, -11.0, 0.05], "catch": [0, -8.0, 0.04],
	"coin": [0, -11.0, 0.02], "coins": [0, -10.0, 0.03],
}

## What a loose thing sounds like as you pick it up, by the kinds in the worlds' `pickups`; anything else is a sprig.
const HARD := ["stone", "sg_skip_stone", "ur_pebble", "gw_rough", "hs_flat_stone"]
const WOODEN := ["driftwood", "ru_charcoal"]

static var recent: Array[String] = []      # the last few played (the tests listen here)
static var _streams: Dictionary = {}       # path -> AudioStream, kept once heard
static var _last_take: Dictionary = {}     # name -> the take just used, so the same one never comes twice running


## Play `name` at `at` (world space; where `on` stands if left out). `on` is what it belongs to: it moves with it, and goes with it.
static func play(on: Node2D, name: String, at: Variant = null, extra_db := 0.0) -> void:
	if on == null or not on.is_inside_tree() or not SOUNDS.has(name):
		return
	recent.append(name)
	if recent.size() > 24:
		recent.pop_front()
	# (by path, so a script run before the autoloads exist can still name this class)
	var music := on.get_node_or_null("/root/Music")
	var s: Array = SOUNDS[name]
	var db: float = float(s[1]) + extra_db + (float(music.sound_offset_db()) if music != null else 0.0)
	if db <= -60.0 or on.get_tree().get_node_count_in_group("action_sounds") >= AT_ONCE:
		return
	var stream := _stream(name, int(s[0]))
	if stream == null:
		return
	var p := AudioStreamPlayer2D.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = 1.0 + randf_range(-1.0, 1.0) * float(s[2])
	p.max_distance = REACH
	p.finished.connect(p.queue_free)
	p.add_to_group("action_sounds")
	on.add_child(p)
	if at is Vector2:
		p.global_position = at
	p.play()


static func pickup(kind: String) -> String:
	return "stone" if kind in HARD else ("stick" if kind in WOODEN else "sprig")


static func _stream(name: String, takes: int) -> AudioStream:
	var path := PATH % name
	if takes > 0:
		var k := (int(_last_take.get(name, -1)) + 1 + randi() % maxi(takes - 1, 1)) % takes
		_last_take[name] = k
		path = PATH % ("%s_%d" % [name, k])
	if not _streams.has(path):
		_streams[path] = load(path) if ResourceLoader.exists(path) else null
	return _streams[path]
