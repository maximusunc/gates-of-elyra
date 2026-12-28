# Dozewood in soft things: two samples

The Hollow Fire, to the world's own plan (`dozewood.json`), made of felt and made of pillows, for the owner to choose between
(`docs/world-mediums-design.md`, "Dozewood"), and then the pillow one as a corner of the real game to walk about in.

Needs Blender's Python module: `pip install bpy numpy pillow scipy OpenEXR`.

- `base.py`: camera, light, and the shared makings: cloth, yarn, cut felt with its stitching, and wool (short fibres grown from any surface).
- `felt.py <out> 1920 26`: about 3 minutes. The people and animals are the game's own 3D models, covered in wool.
- `sew.py <shape>.npz <shape>` for `square round leaf drop tri petal bolster`, into a `sewn/` folder here (or set `SEWN`): two flat pieces
  sewn together and blown up by Blender's cloth simulation, which is where the creases come from. About 20 seconds each, once.
- `pillow.py <out> 1920 22`: about 3 minutes, on the duvet (`GROUND=fleece` for the other floor tried). The people and animals there are pillow dolls, not the game's models.

## The test view (pillows, in the real game)

- `stand.py <out> [samples] [part/parts]`: every standing thing, by moonlight, with a second picture of which way it faces (`stand_normal.py`). `ONLY=cap,lamp` for some.
- `ground.py <out>`: a square of the duvet that repeats without a seam, and which way it faces.
- `stand_pack.py <things> <duvet>`: both into `assets/sprites/pillow/` and `data/dz_pillow.json`.
- `pals.py <out> <kind> <coat> [samples] [part/parts]`, then `pals_pack.py <out> <kind> <coat>`: an animal as a pillow doll in every pose, into
  `assets/pals/pillow/` and `data/pillow_pals.json`. About 5 minutes a coat in two halves.
- `demo/spec.py` writes the corner as a world; `demo/make_demo.py <work dir>` builds the page. Look with `tests/shot_pillow_fire.gd`, and at the
  people alone with `tests/look_pillow.gd`.
