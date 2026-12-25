# The Bazaar's new lane

The pictures behind the trial lane of the new Bazaar (`docs/bazaar-revamp-design.md`): a small 3D scene in Blender, turned into flat
colour and one ink line, in layers the game stacks. Needs `bpy`, `numpy`, `opencv-python` and `OpenEXR` (tools only).

- `layout.py`: where everything stands. The world generator (`tools/gen_bazaar_lane_world.py`) reads it too, so what you see and what
  stops you agree. Run that again after changing it.
- `lane.py`: the scene. Bakes each layer's colours, normals and depth, and the light on it by day and by evening.
- `ink.py`: draws the lines and writes `assets/sprites/line/` (each layer's picture and its light). `preview` puts it together.
- `people.py`: the crowd and the keepers, in the same line.
- `kit.py`: the pots, rugs, robes and people they're all made of.
- `plan.py`: the whole Bazaar's layout, not built yet; run it to check that everything can be reached. `plan_model.py <work dir>` (about four
  minutes) and `plan_draw.py <work dir> <out dir>` draw it.
- `bake.sh <work dir> [samples]`: the lot, except the people. About four minutes on four cores.

Look at it in the game with `tests/shot_bazaar_lane.gd`. The light is mixed by `assets/line_light.gdshader`, players and companions are
redrawn by `assets/line_actor.gdshader`, and `mechanics/worlds/bazaar_lane.gd` runs it. After a new import, turn mipmaps on for the
layers' pictures (their `.import` files have it).
