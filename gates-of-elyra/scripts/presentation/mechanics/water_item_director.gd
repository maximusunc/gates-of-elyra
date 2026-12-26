class_name WaterItemDirector
extends ItemDirector
## What the water tools' directors share (the pan, the crab pot, the magnet): this world's water and whether it's
## fished, the Use button, finding the bank you're stood at, the little sounds, and the words for a "no".

const SOUND := "res://assets/audio/water_%s.ogg"
const BANK := 40.0           # px from the water's edge you may stand
const WALK_OFF := 14.0       # px you can shuffle before you stop what you're doing
const REFUSALS := {
	"no_water": "Find some water.",
	"not_here": "Not in this water.",
	"panned_out": "This bit's been panned. Try a little way along the bank.",
	"worked_over": "Nothing left to pull up just here. Try a little way along.",
	"enough": "That's plenty for one day. The water will still be here tomorrow.",
	"no_tool": "You haven't got that just now.",
}

var _players := {}           # sound name -> AudioStreamPlayer2D, on the player


func _fishing() -> FishingDirector:
	return kit.host.get("_fishing_dir")


func _button() -> UseButton:
	return kit.host.get("_use_button")


## Is the Use button (or F) held down?
func _held_down() -> bool:
	var b := _button()
	return (b != null and b.held()) or Input.is_physical_key_pressed(KEY_F)


func _water() -> FishingWater:
	return _fishing().water()


func _allowed() -> bool:
	return _fishing().fishing_allowed()


## Where you'd reach into the water from here: a little way in from the nearest bank (or just ahead, if you're
## stood in it), or null.
func _bank_point() -> Variant:
	var w := _water()
	if w == null or not w.has_water():
		return null
	var pos := kit.player.position
	if w.is_water(pos):
		return pos + kit.player.facing() * 12.0
	var edge: Variant = w.nearest_edge(pos, BANK)
	if not (edge is Vector2):
		return null
	return (edge as Vector2) + ((edge as Vector2) - pos).normalized() * 9.0


func _refusal(reason: String) -> void:
	kit.hint(String(REFUSALS.get(reason, "")))


## A short sound where you are (or on `on`, a friend), following the Sound slider.
func _sound(name: String, pitch := 1.0, db := -10.0, on: Node2D = null) -> void:
	var at: Node2D = on if on != null else kit.player
	var key := "%s_%d" % [name, at.get_instance_id()]
	var p: Variant = _players.get(key)
	if not is_instance_valid(p):
		if not ResourceLoader.exists(SOUND % name):
			return
		p = AudioStreamPlayer2D.new()
		p.stream = load(SOUND % name)
		p.max_distance = 600.0
		at.add_child(p)
		_players[key] = p
	p.volume_db = db + Music.sound_offset_db()
	p.pitch_scale = pitch
	p.play()
