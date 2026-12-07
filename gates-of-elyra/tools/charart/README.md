# Character rig (player revamp)

One parametric drawing of a player that every look is made from: body sliders, a **kind**
(what a skin swaps) and a **style** (how it's drawn). It's the design tool behind the player
revamp in `docs/player-appearance-design.md` ("Player revamp"). The game has its own port of it
(`scripts/presentation/rig/`), checked against this one with `parity.py`; players aren't drawn with
it yet.

- `rig.py`: the front and back views. `person(**kwargs)` returns an SVG.
  - Sliders: `height`, `build`, `head`, `belly`, `legs_len`.
  - Kinds: `person`, `critter`, `dino`, `alien`, `robot`.
  - Layered features: hair, ears, eyes, mouth, beard, glasses, horns, antennae, tail, clothes.
  - `phase` (0..1) poses the walk; `view="back"` draws it from behind.
  - `pose="sit"` sits (the feet stay on the ground); `pose="lie"` shuts the eyes (the upright view,
    for lying along the screen).
- `rig_side.py`: the same arguments in profile, facing right (the game would mirror it for left),
  with a striding walk. `pose="lie"` lies across the screen on a 580 x 580 canvas, head to the left.
- Styles (`rig.STYLES`, `rig.set_style`) are global rendering treatments over the same parts:
  `soft`, `pixel`, `button` (the starters) and `storybook`, `inked` (unlockable).
  - The pixel style is not hand-placed: the drawing is rendered straight at game size with hard
    edges, then outlined, so every slider value and kind gets pixel art for free.
  - A pixel sprite's cell is 40 px tall (the size chosen). A typical player stands about 28 to
    33 px inside it, close to today's 32 px players, leaving room for tall players, horns and antennae.
- `cast.py`: twelve sample players, as `person()` arguments.
- `render.py`: draws them.
- `export_parts.py`: writes the fixed shapes and the styles to `data/rig/` for the game. Run it after
  changing a shape or a style here, then make the same change in `rig_person.gd`.
- `parity.py`: draws the cast with this rig and with the game's (through Godot under `xvfb-run`;
  set `GODOT` to the binary) and compares them, writing side-by-side images.

## Requirements

- Python 3 with Pillow.
- Node with Playwright and its Chromium (`shotmany.js` turns the SVGs into PNGs).

## Running it

```
python render.py stills OUT [names] [--style soft]   # front, side, back
python render.py walk   OUT [names] [--style pixel]  # 8-frame walk, a GIF per player
python render.py pixel  OUT [names] [--tall 40]      # game-size pixel sprites
python render.py kinds  OUT                          # dino, alien, robot, fox in every style
python render.py poses  OUT [names] [--style pixel]  # sitting (front, side, back) and lying
python export_parts.py                               # the shapes and styles, for the game
python parity.py OUT [names] [--styles soft,pixel]   # this rig against the game's
```

Write `OUT` outside the repo: the renders are previews, not game assets.

## Not done yet

- Drawing players in the game with it (sheets built live and cached), and the creator screen.
