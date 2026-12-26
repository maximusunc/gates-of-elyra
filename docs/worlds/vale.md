# The Vale: a homely painted wood

The Vale is the hub: where you wake, where your companion is found, and what everyone passes through again and again. As of 2026-12-26 it is a
detailed painting of a soft forest valley, in place of the pixel-art forest (2026-12). The owner chose the look, the new things and
the layout; the pictures they agreed are in `shots/vale/plan/`. Every prop's id, label, lore line and form effect is kept.

## The place (2200 x 1700 px, seen a little nearer than other worlds: `camera_zoom` 1.7)

- **The green.** A broad open lawn before the Gateway, a low arch of old stone under ivy with warm light in it. People arriving from other worlds
  are set down all over it (`arrival_spread`), so nobody lands on anybody.
- **The hearth.** A fire with a kettle and six log seats, just south-west of the green. Lanterns and a string of lights hang from the trees.
- **The round door** in the old oak leads to your own home, and coming back you step out of it again. Friends' homes stay in the Gateway.
- **The brook** comes down from a spring in the Pines, under a plank bridge, to the lake.
- **The glades:** the Overlook (its bench seats two), the Hollow, the Meadow (kept open for gatherings), the Birchwood, the Pines, the fishing pond and
  the lakeshore.
- **The waking glade**, in the north-west: a newcomer's own, with one small path out.

## The light

It turns from morning to evening and back on the shared clock, by the same rules and in step with the Bazaar (`LaneLife`; `wood.hours`). Everything has a
day and an evening picture, and one shader mixes them with the sun and the lamps that reach each spot (`light.png`). People and creatures take
their colour from where they stand. `-- --lane-hour=0.5` holds it for a picture.

## A newcomer's first visit

1. It is always morning, for the whole of that visit.
2. The search for their companion happens in the waking glade. **Nobody else is drawn** on their screen (`PresenceDirector.set_alone`).
3. The Gateway is asleep under thick overgrowth, and ivy hides the round door.
4. Once they've met, a line sends the two of them down the path. Others fade in as they go (110 px, or 25 s).
5. As they walk up to the Gateway it **wakes**: the leaves draw back, the light comes up, and the welcome cards follow. This replaces the old
   camera glide.

It is all on their own screen: everybody else sees the Gateway awake. Whether it has woken is kept on the device
(`user://settings.json`, `gate_asleep`), so somebody who leaves before they get there finds it asleep. New Companion starts it over from the glade.

## How it's made

- **Pictures:** `gates-of-elyra/tools/vale_wood/` (its README).
- **Layout:** `tools/vale_wood/layout.py`, then `tools/gen_vale_world.py`, which writes the spec and the test fixture. Edit the scripts, not the seed.
- **In the game:** `mechanics/worlds/vale.gd` (the spec's `wood` block), `PaintGround`, `assets/vale_light.gdshader`, `assets/vale_ground.gdshader`.
- **For a crowd:** the spec's `crowd` block, like Lingerlong's.
- **Tests:** `smoke_vale_newcomer`, `smoke_gateway`, and `e2e_newcomer` (the whole first visit on a real dev server). Look with `tests/shot_vale.gd`.

## Measured (2026-12-26, desktop, one machine)

- **A frame's own work:** 2.5 ms standing or walking (`tests/perf_worlds.gd`); the Bazaar is about 3. With 100 other players 4.1 ms, with 300, 5.2
  (`tests/perf_crowd.gd`, cell 480). Scenery now looks over what's on screen every other frame, which helps every world with trees.
- **Download:** the base went from 26.6 to 30.9 MB. The Vale is in the base, so there is nothing to wait for after that.

The old pixel-art trees still grow in the Ruin (`tools/ruin_wood.json`, `gates-of-elyra/tools/gen_vale.py`).
