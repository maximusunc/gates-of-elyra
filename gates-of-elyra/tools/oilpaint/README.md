# Loftreach's oil paint

Every picture of Loftreach is made here, in three steps. The layout itself is `tools/gen_loftreach_world.py`'s (the world's seed and its test fixture).

1. **Bake** the soft colours from 3D (Blender's Python, `bpy`): `bake_scene.py <dir> <width> <samples> <x,y,w> ground | sky | things [names]`. Each thing has its model in
   `scene.py`. The 3D is never seen: it only says what colour the paint is and which way a surface faces.
2. **Paint** it: `pack.py <what> <baked dir> <out dir> [name]` lays the strokes of each thing (`paint.py`, `stroke.c`, needs a C compiler), and packs the brushes, the land's
   colours and the clouds that the game's own shaders paint from.
3. **Install** it: `install.py <out dir> --godot <path>` puts everything into `assets/sprites/oil/` and `data/lr_oil.json`, and builds `dabs.scn` (leaves, hanging grass,
   flowers). Then run `godot --headless --import` and `tools/gen_cover.py` (where the companion can hide).

A new picture's `.import` should say `compress/mode=1`, `lossy_quality=0.88` and `mipmaps/generate=true`, like the others; but never for one the shaders read as data
(`brushes`, `flow`, `flowers`, `ground`, `gusts`, `skyc`, `under`, `way`). Before it goes live, build the web version and play it (`tools/packs/play_build.js`): that is
where too much graphics memory shows.

Steps 2 and 3 need `numpy` and `opencv-python`. To change one thing, bake and pack it by name, into the same packed dir as the rest: that dir isn't committed, so a fresh
machine has to bake everything once.

`film_scene.py` and `film.py` made the first clip, before the game could do it. Look at the world with `tests/shot_loftreach.gd`.
