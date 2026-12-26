# The Bazaar's style samples

What drew `docs/worlds/shots/bazaar/styles/` (see `docs/bazaar-revamp-design.md`). Samples to choose from, not game art.
Needs `pip install bpy OpenEXR scipy numpy pillow opencv-python-headless pycairo`. Each writes into the folder you run it from.

- `python jewel.py`: the jewelled painting (`jewel.png`), drawn flat.
- `python scene.py mini 0.8334 28`: the handmade model (`mini.png`).
- `python scene.py line 1 10`, then `python line.py`: the clear-line comic (`line_out.png`).
- `python scene.py oil 0.8334 28`, then `python paint.py oil.png oil_out.png`: the lamplit oil painting.
- `python souk.py day 0.8334 12`, then `python ink.py day`: the clear line as a souk (`souk_day.png`); `dusk` for the evening.
