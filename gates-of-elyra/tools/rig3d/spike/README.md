# Phase 1 spike (throwaway)

Does a 3D model still read when it's shrunk to a sprite, and what does it cost? The results and pictures are in
`docs/3d-character-rigs-plan.md` ("Phase 1 results") and `docs/rig3d-spike/`. Nothing here is used by the game:
this folder has a `.gdignore`, so Godot never imports it and it never reaches the web build.

| File | What |
|---|---|
| `build_spike.py` | Blender: builds and exports the blockouts, `spike_person.glb` (the mannequin plus a sit pose and a painted-face shell) and `spike_fox.glb` (stand, an 8-frame trot, a 16-frame idle), and paints `face.png` |
| `../../../tests/spike_rig3d.gd` | Godot: renders every variant into raw sheets (cel shading, an inverted-hull outline, 1x/2x/3x, three camera heights, both faces, Soft and Pixel) |
| `compose.py` | Python (Pillow, numpy): shrinks the raw sheets as the game would, then lays them out beside today's art at 3x (a 1920x1080 screen), with GIFs and an in-world shot |
| `webbench/` | A tiny Godot project that times whole sheets; export it for the web and run it in headless Chromium (`run_web.js`) |

To run it again (from the repo's `gates-of-elyra/` folder, at the commit that added it: `shot_rig_sheets.gd` drew the 2D
players, and went with them):

```
blender --background --python tools/rig3d/spike/build_spike.py
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tests/spike_rig3d.gd -- /tmp/spike/raw
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tests/shot_rig_sheets.gd -- /tmp/spike/today 1
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 --script res://tests/shot_world.gd -- vale /tmp/spike/vale
python3 tools/rig3d/spike/compose.py /tmp/spike/raw /tmp/spike/today /tmp/spike/out /tmp/spike/vale/vale_0.png
```

The pixel look (Phase 1b): render only the coded sheets, then turn them into pixel art.

```
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tests/spike_rig3d.gd -- /tmp/spike/raw2 pixelart
python3 tools/rig3d/spike/compose.py pixelart /tmp/spike/raw2 /tmp/spike/today /tmp/spike/out2 /tmp/spike/vale/vale_0.png /tmp/spike/raw
```

The web bench: copy `spike_person.glb`, `spike_fox.glb` and `face.png` into `webbench/` as `person.bin`, `fox.bin`
and `face.bin` (so Godot packs them as plain files), export with the Web preset (the 4.6 web templates installed),
serve `build/` on port 8765, and run `node run_web.js`.
