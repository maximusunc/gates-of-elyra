class_name PlantKit
extends RefCounted
## What the plant tools' directors and held pictures share: whether Use is being held down, and their one sound each.


## Whether the player is holding Use (the button, or F) rather than having just tapped it.
static func holding(tree: SceneTree) -> bool:
	if Input.is_physical_key_pressed(KEY_F):
		return true
	var b := tree.get_first_node_in_group("use_button")
	return b != null and (b as UseButton).is_held()


## A looping sound that goes where `on` goes (quiet, and it follows the Sound slider).
static func voice(on: Node2D, path: String) -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.max_distance = 420.0
	if ResourceLoader.exists(path):
		var s: AudioStreamOggVorbis = load(path)
		s.loop = true
		p.stream = s
	on.add_child(p)
	return p


static func sound(p: AudioStreamPlayer2D, on: bool) -> void:
	if p.stream == null or not p.is_inside_tree():
		return
	var db := -16.0 + Music.sound_offset_db()
	if on and db > -60.0:
		if not p.playing:
			p.volume_db = db
			p.play()
	elif p.playing:
		p.stop()
