# Character rig (player revamp)

One parametric drawing of a player that every look is made from: body sliders, a **kind**
(what a skin swaps) and a **style** (how it's drawn). It's the design tool behind the player
revamp in `docs/player-appearance-design.md` ("Player revamp"). Nothing in the game uses
its output yet.

- `rig.py`: the front and back views. `person(**kwargs)` returns an SVG.
  - Sliders: `height`, `build`, `head`, `belly`, `legs_len`.
  - Kinds: `person`, `critter`, `dino`, `alien`, `robot`.
  - Layered features: hair, ears, eyes, mouth, beard, glasses, horns, antennae, tail, clothes.
  - `phase` (0..1) poses the walk; `view="back"` draws it from behind.
- `rig_side.py`: the same arguments in profile, facing right (the game would mirror it for left),
  with a striding walk.
- Styles (`rig.STYLES`, `rig.set_style`) are global rendering treatments over the same parts:
  `soft`, `pixel`, `button` (the starters) and `storybook`, `inked` (unlockable).
  - The pixel style is not hand-placed: the drawing is rendered straight at game size with hard
    edges, then outlined, so every slider value and kind gets pixel art for free.
  - A pixel sprite's cell is 40 px tall (the size chosen). A typical player stands about 28 to
    33 px inside it, close to today's 32 px players, leaving room for tall players, horns and antennae.
- `cast.py`: twelve sample players, as `person()` arguments.
- `render.py`: draws them.

## Requirements

- Python 3 with Pillow.
- Node with Playwright and its Chromium (`shotmany.js` turns the SVGs into PNGs).

## Running it

```
python render.py stills OUT [names] [--style soft]   # front, side, back
python render.py walk   OUT [names] [--style pixel]  # 8-frame walk, a GIF per player
python render.py pixel  OUT [names] [--tall 40]      # game-size pixel sprites
python render.py kinds  OUT                          # dino, alien, robot, fox in every style
```

Write `OUT` outside the repo: the renders are previews, not game assets.

## Not done yet

- The diagonal facings (the game has five rows today).
- Sheets in the wardrobe's layout, and wiring into `PlayerAppearance` and the paper-doll renderer.
