# The Vale: a lush, sparse old forest

The Vale is the hub, where you wake and where your companion is found. It used to be a small island of tinted
rectangles with a random mix of trees. As of 2026-12 it is about twice as big each way (3200 x 2600) and drawn
as one forest. Every id, label, lore line and form effect is kept, so the companion's memory, the finding, the
rod and the Gateway work as before. The things and places themselves have been redrawn and moved.

Shots are in `shots/vale/`.

## The place

- **The Threshold.** A round clearing in the middle of the world, with the Gateway at its north side. Seven old
  standing stones, half lost in grass, ring its rim.
- **The grove.** You wake a short walk east of the Gate, so the arch is at the edge of the screen from your
  first moment. The trail to it passes the signpost.
- **The Commons.** The lantern ("the common fire") stands just south-west of the Gate, with three mossy logs to
  sit on round it, off a short spur of the trail.
- **The finding.** The warm crystal is on the way to the Gate.
- **The pond.** The fishing pond is just south-east of where you wake. The rod's post is on its north-west
  bank.
- **The glades.** Round all of that the wood thins into glades:
  - the **Overlook** (north-east, the bench and the leaning pillar)
  - the **Hollow** (west, the hollow log, a still pool and the Old Oak)
  - the **Meadow** (south, the basin, the fallen stone and drifts of flowers)
  - the **Birchwood** (north-west, bluebells and the fairy ring of red mushrooms)
  - the **Pines** along the north edge
  - the **lakeshore** (south-east, a big lake with a path down to the water's edge)
- **The brook.** It rises at a spring in the north and winds south-east to the lake. The trail to the Overlook
  crosses it on a plank footbridge.
- **Great trees.** Four landmarks: the Old Oak over the Hollow, a great beech by the Overlook, an oak you see
  over the Gate from the clearing, and a beech on the Meadow's south rim.
- **The edge.** The world ends in deep wood, not a treeline ring (`border.ring: false`). The wood goes on 150 px
  past the bounds, so the perspective view never looks out onto bare ground.

Nothing is drawn with a straight edge between two kinds of ground:

- no region tints
- paths curve (PathShape)
- water is overlapping organic ponds
- the floor under trees is a mossy kind with a frayed edge (`shade_floor`, `shade_floor_kind: 1`)
- sun flecks fall through the canopy (`dapple`)

The day is warm and sun-dappled for most of its loop and eases into a soft golden dusk, never a heavy purple
one.

## How it's made

- **Layout:** `tools/gen_vale_world.py` writes `server/priv/world_seeds/vale.json` and the test fixture. It is
  seeded, so re-running gives the same world.
  - Trees are thrown at a **density field**: deep wood at the edges, and inside, groves (two scales of noise)
    with open ground between them, so you can see past them. They clear away from each glade and well back from
    every path (about 120 px), so a path is always in view. (The first pass was a near-continuous canopy: easy to
    lose yourself in, and it hid the glades. 2026-12-16: about a third fewer trees inside the world.)
  - The species follow where they grow: birch in the north-west, firs in the north, willows by water,
    hawthorns where a glade meets the wood, oak and beech elsewhere.
  - The understory (ferns, grasses, flower drifts, bushes, mushrooms, stones, logs, reeds) follows the same
    field.
  - The pals keep their ids and looks and get new homes in the glades.
  - Edit the script, not the seed.
- **Art:** `gates-of-elyra/tools/gen_vale.py` over `tools/pixelart/vale.py` (Pillow + numpy). It bakes:
  - the trees, as trunk + canopy pairs
  - the great trees
  - every understory piece (`vale_u_*.png`)
  - the props (`vale_prop_*.png`)
  - the ground's terrain and litter atlases, and the pond tile
  - `--preview <dir>` writes contact sheets.
  - Crowns are height-field leaf clumps lit from the upper left, with ambient occlusion and a cast shadow.
    Trunks taper, with roots, bark furrows and moss.

## Height (for a perspective or 3D view)

Everything that stands up is a **standing sprite** in the y-sorted Scenery layer, never flat ground art. That
covers trees, ferns, flowers, mushrooms, stones, logs, reeds and every prop marked `"upright": true`. So the
perspective view stands it up and you walk behind it. Only true litter lies flat: leaves, twigs, petals,
pebbles, lily pads, and the footbridge, which you walk on.

- A tree kind's art entity can now say:
  - `shadow`: its contact shadow's radius (0 = none)
  - `ground_shade`: how much canopy shade it puts on the ground mask
  - `litter`: whether leaves fall under it
  - `small`: understory, which the perspective view culls near and casts no shadow for
  - `see_through`: while our player or companion stands behind its crown (north of the trunk, inside the
    canopy picture), the crown eases to 38% and the trunk and branches to 50%, so you never lose yourself behind
    a grove (`TreeView.hides` / `set_veiled`, checked by Scenery's cull loop only for trees on screen, top-down
    only). Every Vale tree and great tree has it.
- `collision.kind_radius` gives each kind its own blocking radius. 0 blocks nothing (a fern or a flower). The
  server's pal sim reads the same table.

## Performance

The Vale has about 1,400 trees (900 inside the bounds) and 2,900 understory pieces, so several things that used to walk every item each
frame no longer do:

- **Scenery culling** files trees in a 256 px grid and only visits the cells on screen (about 0.25 ms a frame on
  desktop, with ~270 shown).
- **Still art isn't redrawn.** A TreeView with no sway, glow or hover isn't redrawn every frame
  (`TreeView.animates`).
- **Collision** (`Solids.resolve`) searches a 64 px grid of the solids near you once a list has 160 or more.
  Lists are never edited in place, so the grid is cached per list. A resolve against the Vale's 2,200 solids
  went from about 2 ms to about 11 µs. Every big world benefits.
- **The pal sim** gives each server-side pal only the solids near its home disk (about 0.1 ms a tick for the
  Vale's 30 pals).
- **The perspective view** fades and then drops a tree that comes right up to the lens, so it never fills the
  screen in huge blocky texels. This helps Farmeadow too.

## Not done (open)

- The players and creatures were not part of this pass.
- The Vale has no `view` block, so the perspective view uses the default sky with no backdrop of hills.
- The old shared art the Vale used (the generic trees, `prop_*`, the meadow terrain) is still used by other
  worlds and stays.
