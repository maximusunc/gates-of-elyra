# The Vale's pictures

The pictures behind the Vale (`docs/worlds/vale.md`): every tree, plant and thing is built in 3D, lit once by the morning sun and once by
the evening's lamps, and then laid down again in brush strokes. Needs `bpy`, `numpy`, `opencv-python` and `OpenEXR` (tools only).

- `layout.py`: where everything stands, the one place the plan is written. Run it and it writes `layout.json`, which the world
  generator (`tools/gen_vale_world.py`) and `ground.py` both read. After changing it: run it, bake the ground again, run the generator,
  and then `gates-of-elyra/tools/gen_cover.py` (where a companion can hide).
- `things.py`: everything that stands or lies in the Vale, each built round (0, 0). `kit.py`: the bark, leaves, moss and stone they're made of.
- `bake.py`: each thing in both lights. `brush.py`: the brushwork (the agreed look, `tools/vale_styles/looks.py`, "middle"). `paint.py`: paints
  and cuts them out: `<name>@3x.png` as it is by day, `<name>_eve.png` how that changes by evening, and `sizes.json`, where each one's foot is.
- `ground.py tiles | light | paint`: the four squares of floor, how sun and lamps fall on the whole Vale from the very trees that
  stand in it, and the map of what lies where. Its light takes a while: run it in the background.
- `bake.sh <work dir> [samples]`: every standing picture. About six minutes on four cores. For one thing: `T=1 python3 bake.py <work> 12 <name>`,
  then `python3 paint.py <work> <out> <name>`.

In the game: `assets/vale_light.gdshader` (what stands), `assets/vale_ground.gdshader` (the floor and water) and
`mechanics/worlds/vale.gd`, which runs them. Look at it with `tests/shot_vale.gd`. After a new import, set the pictures' `.import` files to lossy (mode 1,
quality 0.86; not `map.png` or `light.png`, which are data): it cuts the download from 12 MB to about 4.
