# The Vale's style samples

What drew `docs/worlds/shots/vale/styles/` (see "The Vale: style samples" in `docs/world-mediums-design.md`). Samples to choose from, not game art.
Needs `pip install bpy OpenEXR scipy numpy pillow opencv-python-headless`. Each writes into the folder you run it from.

- `python scene.py page 0.8334 6`, then `python gouache.py`: the painted storybook (`gouache.png`).
- `python scene.py felt 0.8334 16`: felted wool (`felt.png`).
- `python scene.py paper 0.8334 16`: the paper pop-up (`paper.png`).
- `python scene.py oil 0.8334 16`, then `python ../bazaar_styles/paint.py oil.png oil_out.png`: thick daylight oils (`oil_out.png`).

Round two, the homey hollow:

- `python hollow.py 0.8334 12`, then `python looks.py morning`, `diorama` or `pencil`.
- `python hollow.py 0.8334 14 eve`, then `python looks.py evening`.
- The middle ground: `python hollow.py 1.0 10`, then `python looks.py middle`; `python hollow.py 1.0 10 find`, then `python looks.py finding`.
- The light: `python hollow.py 1.0 8 gold`, then `python looks.py golden`; `python hollow.py 1.0 8 eve`, then `python looks.py dusk`.
- The camera at phone size: `python hollow.py 1.0 8 find tall=12` (12 units high; 20.5 is the Vale's camera today), then `python looks.py phone_12`.
- The plan of the whole Vale: `python plan.py .85 5`, `python looks.py plan`, then `python plan_names.py plan.png plan_marks.json out.jpg`.
- One spot of the plan on a phone: `python plan.py 1.0 5 wake` (or `asleep`, `busy`), then `python looks.py phone_wake`.
