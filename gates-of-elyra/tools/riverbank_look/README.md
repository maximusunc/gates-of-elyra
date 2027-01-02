# The Riverbank's modelling clay

Every picture of the clay Riverbank is made here. Where things are in the world (its trees, rocks, brook, path, stones and pickups) is `tools/gen_riverbank_world.py`'s and
the seed's own; `plan.py` reads that and adds what only the pictures need (the plants, the trail, the gravel, where the grass ends).

1. **Photograph** it in 3D (Blender's Python, `bpy`): `bake.py <dir> 2100 <samples> 790,-30,700 floor:<0..3> | things[:names] | ropes`. `scene.py` has the models. The floor
   is four pictures (72 samples, about 10 minutes each on two cores), everything else one each (40 samples, 8 minutes in all). Each thing is taken three times: as it is,
   once more for how much of its foot the ground hides, and, if it can go away, its shadow alone.
2. **Develop and pack**: `pack.py <dir>` (the same Python: it needs `numpy`, `opencv-python`, `Pillow` and `OpenEXR`) writes `assets/sprites/clay/` and `data/rb_clay.json`:
   where each thing is in the sheet, where its foot is, where everything goes, and how the river's ropes bend round the rocks (`bends.exr`).
3. Run `tools/gen_riverbank_world.py` (it reads where the gate's foot is), `godot --headless --import`, and `tools/gen_cover.py` (where the companion can hide).

A new picture's `.import` should say `mipmaps/generate=true`, and `compress/mode=1` with `lossy_quality=0.85` for the big ones (the floor, `things`, the gate).

The packed dir isn't committed, so a fresh machine has to bake everything once. Look at the world with `tests/shot_riverbank.gd`.
