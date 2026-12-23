# The Ruin, painted by light: one test room

A prototype of the Ruin's Gallery to walk round in and judge. Nothing in the game uses it, and real builds leave it out
(`exclude_filter` in `export_presets.cfg`). Why it exists: `docs/world-mediums-design.md`.

- **Play it:** open `gallery_test.tscn` in Godot and press F6 (runs just that scene). No server needed.
- **Pictures:** `xvfb-run godot --path . --resolution 1920x1080 --script res://tests/shot_ruin_light.gd -- <dir>`
- **Rules:** `gallery_room.gd` (pure; `tests/test_ruin_light.gd`). **Scene:** `gallery_test.gd`. **Light:** `room.gdshader`,
  `figure.gdshader`, both over `light.gdshaderinc`.
- **Art:** baked by `tools/ruin3d/` (Blender's Python module, `pip install bpy`, plus OpenEXR and scipy):
  `python gallery.py <out>`, `python figures.py <out>`, `python pack.py <out>`. Add `draft` for a quick rough one, or
  `crop=left,top,right,bottom` (0 to 1) to look closely at a part.
- **In a browser:** export only this folder with the Web preset, gzip `index.wasm`, and put `web/play.html` beside it as `index.html`.

`art/room_colour.png`: colour, and water in its alpha. `room_shape.png`: which way a face looks (r, g) and its height (b).
`room_light_a/b.png`: one light a channel (day, sky, four alcoves, brazier, lamp), square-rooted. `floor_light_*`: the same from
above, for whoever walks there.
