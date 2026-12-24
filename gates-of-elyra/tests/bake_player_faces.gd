extends SceneTree
## Bakes the faces the 3D player wears in the smooth styles, from their drawings (tests/player_faces/face_drawings.gd), into
## assets/rig3d/player_faces.png (PlayerStudio reads it):
##
##   godot --path gates-of-elyra --script res://tests/bake_player_faces.gd [-- <out.png>]
## (it needs a real renderer: on Linux without a screen, wrap it in xvfb-run -a -s "-screen 0 1280x720x24")
##
## Two rows a style (soft, button, storybook, inked): seen from the front, from the side. The columns are PlayerFace's: every
## eye, mouth and blush a look may ask for, and the freckles, the nose and the glasses, drawn black: the shader gives them their
## colour, which depends on the look. A tile is 64 head units, one pixel each (the head's radius is 100), with the
## drawing's own middle in the tile's. Colours are multiplied by their alpha, so they blend smoothly when shrunk; the import
## settings leave them alone.

const FACTS := preload("res://tests/bake_rig3d_facts.gd")
const TILE := PlayerFace.TILE
const ROOM := FACTS.TILE * FACTS.TILE_PX * 2      # a tile as that script draws it


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else ProjectSettings.globalize_path("res://assets/rig3d/player_faces.png")
	var styles: Array = PlayerFace.STYLES
	var sheet := Image.create(TILE * PlayerFace.COLUMNS, TILE * 2 * styles.size(), false, Image.FORMAT_RGBA8)
	var drawn: Dictionary = await FACTS.draw_faces(root, styles)
	for i in styles.size():
		var big: Image = drawn[styles[i]]
		var k := ROOM / FACTS.TILE                 # its pixels a head unit
		for row in 2:
			for col in PlayerFace.COLUMNS:
				var mid := Vector2i(col * ROOM + ROOM / 2, row * ROOM + ROOM / 2)
				for y in TILE:
					for x in TILE:
						var sum := Color(0, 0, 0, 0)
						for v in k:
							for u in k:
								sum += big.get_pixelv(mid + Vector2i((x - TILE / 2) * k + u, (y - TILE / 2) * k + v))
						sheet.set_pixel(col * TILE + x, (i * 2 + row) * TILE + y, sum / float(k * k))
	sheet.save_png(out)
	print("wrote ", out)
	quit(0)
