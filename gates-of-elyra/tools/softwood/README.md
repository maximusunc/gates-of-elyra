# Dozewood in soft things: two samples

The Hollow Fire, to the world's own plan (`dozewood.json`), made of felt and made of pillows, for the owner to choose between
(`docs/world-mediums-design.md`, "Dozewood: two samples"). Nothing here is in the game.

Needs Blender's Python module: `pip install bpy numpy pillow scipy OpenEXR`.

- `base.py`: camera, light, and the shared makings: cloth, yarn, cut felt with its stitching, and wool (short fibres grown from any surface).
- `felt.py <out> 1920 26`: about 3 minutes. The people and animals are the game's own 3D models, covered in wool.
- `sew.py <shape>.npz <shape>` for `square round leaf drop tri petal bolster`, into a `sewn/` folder here (or set `SEWN`): two flat pieces
  sewn together and blown up by Blender's cloth simulation, which is where the creases come from. About 20 seconds each, once.
- `pillow.py <out> 1920 22`: about 3 minutes, on the duvet (`GROUND=fleece` for the other floor tried). The people and animals there are pillow dolls, not the game's models.
