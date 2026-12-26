# The Bazaar's pictures

The pictures behind the Bazaar (`docs/bazaar-revamp-design.md`): a 3D scene in Blender, turned into flat colour and one ink line, in
layers the game stacks. Needs `bpy`, `numpy`, `opencv-python`, `Pillow` and `OpenEXR` (tools only).

- `layout.py`: where everything stands. The world generator (`tools/gen_bazaar_world.py`) reads it too, so what you see and what
  stops you agree. Run it and it walks the Bazaar, checking that every shop and corner can be reached. After changing it, run the
  generator and bake again.
- `shops.py`: the inside of each of the 16 shops and what stands in front of it.
- `scene.py`: puts the three terraces together, and marks what belongs to which layer. Anything nobody can walk on is made while `FAR[0]`
  (`kit.py`) is set, which turns every colour a dusky rose: keep to that, so the floor always stands out from the roofs.
- `bake.py`: bakes each layer's colours, normals and depth, and the light on it by day and by evening.
- `ink.py`: draws the lines and writes `assets/sprites/line/` (each layer's picture and its light). `preview` puts it together.
- `people.py`: the crowd, the keepers (at their counter, fetching their board, walking), people sat down, and the boards.
- `kit.py`: the pots, rugs, robes and people they're all made of.
- `bake.sh <work dir> [samples]`: the lot, except the people. About ten minutes on four cores.

Look at it in the game with `tests/shot_bazaar.gd`, which can also catch a keeper at any point of stepping out. The light is mixed
by `assets/line_light.gdshader`, players and companions are redrawn by `assets/line_actor.gdshader`, and `mechanics/worlds/bazaar.gd`
runs it. After a new import, turn mipmaps on for the pictures (their `.import` files have it), except the people's.
