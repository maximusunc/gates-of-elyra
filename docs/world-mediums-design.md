# Each world in its own medium

> **Owner's direction (2026-12):** pixel art became the default because it was the easy place to start, not because it
> was the plan. The plan was always that **each world is drawn in its own way, one that reflects that world**. What pixel
> art can't give at 32 px is *expression and richness*, so that's what a medium has to add. Bigger characters or a
> closer camera are not the goal.

## Decided

- **Worlds are drawn in different art mediums.**
- **The world redraws you.** Players, companions and creatures are redrawn in the world's medium, keeping their own
  shape, pose, clothes and colours. You're still yourself, as that world would draw you.
- **Underroot is scratchboard**, and it's built (below).
- **Steamhollow stays bright** when it's redrawn as ink wash: the bare paper is the mist, "closer to steam anyway".
- **A new rig for the companion is a separate piece of work**, not part of this.

## Proposed (liked as a direction; only Underroot was asked for)

| World | Medium | Why |
|---|---|---|
| The Vale | painted storybook | the home page of the book |
| Steamhollow | ink wash, bright | the mist is bare paper |
| Underroot | **scratchboard (built)** | light scratched out of the dark |
| The Ruin | old engraving | a record of something lost |
| The Maze | embroidered tapestry | the twine, the hedges |
| Hollowsong | screen-print travel poster | flat bands of cliff and sunset |
| Thimblewick | botanical illustration | a garden seen very close |
| Ebbmere, the Riverbank | watercolour | water doing the drawing |
| Drifthallow | woodblock print | snow is the uncut paper |
| Farmeadow | stays pixel art | on purpose: it's the old game seen from inside |

Your own chosen style would show in the Vale, at home, and in worlds with no strong look of their own. Issue #200 is the
related one.

## How Underroot does it (a pattern for the next)

1. **Art at three texels a game px** (`@3x` files, `HiArt`): one texel a pixel on a 1080p screen. Drawn at a third of its
   size with smooth filtering, so everything keeps its place. The engine is `gates-of-elyra/tools/scratchart/scratch.py`;
   the pieces are `scratchart/underroot.py`, baked by `gen_underroot.py`. All drawn in neutral light.
2. **Light is multiplied, in colour** (`MistVeil`, `"medium": "scratch"`, `assets/scratch_dark.gdshader`). Black stays
   black; only what is scratched out of it takes the light: warm by you, green by moss, violet by glowcaps. No haze.
3. **The floor is one shader** (`ScratchGround`, `assets/scratch_ground.gdshader`): scratches that crowd together where
   the light is stronger, since it reads the same light. Pools are a bright broken edge and contour lines.
4. **Walls are drawn once** (`ScratchWalls`): braided roots over the same collision as before.
5. **Everyone is redrawn once** (`ScratchLook`, `assets/scratch_actor.gdshader`, asked for by `actor_look.scratch`):
   each sprite sheet is redrawn on the graphics card, a row of poses a frame, at three times the detail, then kept.
   Walking costs nothing extra, and the cuts belong to the sheet, so they don't crawl. Faces are kept clean, with the
   eyes and mouth left as ink.

The HUD, panels and item icons are unchanged in every world.

## Open for review (choices made while building)

- How dark it is: `clear_radius` 78, `fade_radius` 205, `ambient` in `atmosphere.fog` (`tools/gen_underroot_world.py`).
  It is a little more open than the pixel version, so the drawing can be seen.
- Where walls meet, the roots pile into an arched knot.
- Companions keep today's 32 px shapes, smoothed. Their detail is limited until they have a rig.
- What you hold (rod, axe, lantern) and small effects (hearts, sparkles) are still drawn the old way.
