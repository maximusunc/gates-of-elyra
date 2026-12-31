# Dozewood in soft things: two samples

The Hollow Fire, to the world's own plan (`dozewood.json`), made of felt and made of pillows, for the owner to choose between
(`docs/world-mediums-design.md`, "Dozewood"), and then everything in the live Dozewood, which is made of the pillows.

Needs Blender's Python module: `pip install bpy numpy pillow scipy OpenEXR`.

- `base.py`: camera, light, and the shared makings: cloth, yarn, cut felt with its stitching, and wool (short fibres grown from any surface).
- `felt.py <out> 1920 26`: about 3 minutes. The people and animals are the game's own 3D models, covered in wool.
- `sew.py <shape>.npz <shape>` for `square round leaf drop tri petal bolster`, into a `sewn/` folder here (or set `SEWN`): two flat pieces
  sewn together and blown up by Blender's cloth simulation, which is where the creases come from. About 20 seconds each, once.
- `pillow.py <out> 1920 22`: about 3 minutes, on the duvet (`GROUND=fleece` for the other floor tried). The people and animals there are pillow dolls, not the game's models.

## The live wood (pillows)

Bake into work folders, then pack. Only the packing writes into the game.

- `stand.py <things> [samples] [part/parts]`: every standing thing, by moonlight, with a second picture of which way it faces (`stand_normal.py`); what each
  one is made of is in `wood.py`. `ONLY=cap,lamp` for some.
- `ground.py <duvet>`: a square of the duvet that repeats without a seam, and which way it faces.
- `stand_pack.py <things> <duvet>`: both into `assets/sprites/pillow/` and `data/dz_pillow.json` (how far below its foot each goes, and its shadow).
- `dreams.py <things>`: the pictures inside dream bubbles, put together from the same things. Run it after `stand_pack.py`.
- `pals.py <dolls> <kind> [samples] [part/parts]`: an animal as an undyed pillow doll in every pose. `pals_pack.py <dolls> [kind...]` makes its sheets
  (`assets/pals/pillow/`) and writes every coat's four cloths (`data/pillow_pals.json`); a new coat needs only that. How each doll is sewn: `data/rig3d/pillow_dolls.json`.
- `feather.py`: the feathers the trees are stuffed with (chop one), and the one in your bag. No Blender.
- `tone.py`: the film curve the dyed animals go through (`tone.png`), only if the light in `base.py` changes.

Then have Godot import the pictures (`--headless --import`), run `python3 tools/gen_cover.py` if a tree changed, and look with
`tests/shot_hollow_fire.gd -- <dir> <stage> ...` (`pals` lines up every coat; `at,<x>,<y>` stands you anywhere).
