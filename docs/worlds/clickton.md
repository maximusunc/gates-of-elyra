# Living in Clickton

> **Living in the city of bricks (2026-12):** Clickton is a city made entirely of small colourful bricks, you and your
> companion included. Once its rainbow brick is at home, it should also be somewhere to *be*. The idea that holds it
> together is what a city of bricks is *for* when people live in it: things get built up and taken apart, a brick at a
> time, by whoever is there; every brick has a colour; and everything clicks. Nothing here is free building: every model
> is an authored booklet of steps on a fixed plot, and every brick in the wall goes where the server puts it, in one of
> eight stock colours. None of the world kit's furniture is used (no fire, chimes, lamps, garden, kettle, pickups or
> daily finds) and no items are added. Everything is in the world's director
> (`scripts/presentation/mechanics/worlds/clickton.gd`) and its views (`clickton_views.gd`), over the pure `CkAlmanac`
> (`scripts/world/ck_almanac.gd`), with a server hook for what is shared (`server/lib/server/worlds/clickton.ex`). Layout,
> words and numbers are the spec's `clickton` block, written by `tools/gen_clickton_world.py`; the art and the click
> sounds by `gates-of-elyra/tools/gen_clickton.py` over `tools/brickart/clickton_living.py` (the models' steps are
> baked into one atlas per model and indexed in `data/ck_models.json`). Shots in `shots/clickton/`.
>
> **The Lot.** Two shops at the west end of the Quay Lane were never built; their plot is now a studded green build
> plate with a brick bin beside it and the plan on a little stand. One model at a time stands there, from the plan's
> pages: a windmill, a rocket, a sailing boat, a castle tower, a hot-air balloon, a little steam engine (10 to 12 numbered
> steps each). By the plate, Use says **Build** and the next step's bricks drop in with a click, **for everyone in
> Clickton** (`yard_add` -> `yard` to everyone; `yard` on join). The last step finishes it, and everyone who clicked a
> step on is thanked with 4 coins once a UTC day (`yard_claim` -> `yard_paid`, a fixed correlation id per day and
> player). Finished, it stands to be looked at: examine it and it says who built it. After a 30 s breather anyone can
> **Take apart** a step at a time, the top step first, back into the bin; when it is bare the plan turns to the next
> page. Left alone it comes apart by itself (a step every 20 s after 6 minutes untouched, or every 12 s once a finished
> one has stood 10 minutes), worked out from each step's own time, so nothing is sent as it does. Better together (two
> builders, twice as fast) and never a failure: an unfinished model just comes apart. Your companion trots to the bin and
> fetches while you build, and is delighted when one is finished. *Why only here:* in a city where everything is built of
> bricks, the one empty plot is where the city is still being built, by whoever happens to be there; the steps are the
> same studs and plates every building is made of. Spec `clickton.yard`; the server keeps the steps in `Server.Lamps`
> (`ck_step:<model>:<n>` and friends), so a restart leaves an empty plate.
>
> **The Harbour Wall.** Along the water west of where you arrive stands a low wall of pale single bricks (57 x 3), and
> beside it the **Pick-a-Brick counter**: eight bins of loose bricks (red, orange, yellow, lime, green, sky blue, blue,
> pink). Tap a bin (or examine it) to pick a brick; you carry it in your hand. By the wall, Use says **Set brick**: the
> server sets it in a slot it picks (yours again if you have one, else a free one found by a hash of you, else the
> oldest), kept for a week, one brick each (`wall_set` -> `wall_brick` to everyone; `wall` on join). It clicks in and
> gleams a moment. Setting again recolours your own brick in the same place. Examine the wall and it tells you whose brick
> is beside you ("Pebble Kettle's brick, in orange", or how long ago you set yours). Over time the wall turns into a
> speckled record of who has been here. Your companion finds your brick when you come back and sits under it, once a visit.
> *Why only here:* everything in Clickton is a brick of a stock colour, so the way to leave a mark is a single brick in a
> wall, chosen by colour, not drawn or written. Spec `clickton.harbour`; held in `Server.Lamps` with a week's life
> (`ck_wall:<slot>:<colour>:<user>:<name>`), so it does not survive a server restart (see the ideas below).
>
> **Rebuilt overnight.** Every UTC day a few of the city's buildings (about 6 in 100) have been taken down and rebuilt in
> another colour from their street's palette (bright or plain), and stay that way until they are rebuilt again: a pure
> function of the building and the day (`CkAlmanac.rebuilt_color`), so everyone sees the same city and nothing is sent or
> announced. The secret's crooked cottage, the clock tower and the lighthouse are never rebuilt. The day you were last
> here is kept on the device (`user://settings.json`, `ck_last_day`); come back after a while and your companion notices
> a building that has changed, stops, stares up at it and points ("Your companion stares up at the pink building. It's
> quite sure it was blue."), up to three a visit. *Why only here:* only a city of bricks can be quietly rebuilt in a
> night; the recolour is the same course-and-stud drawing every building already uses (`BuildingView`'s wall colour).
> Spec `clickton.rebuild` (`rate`, `look_back`, `palettes`, `buildings`).
>
> **The companion rebuilds itself.** Here everyone is made of bricks, so when a companion shifts into another animal
> (yours, or a friend's: their species is watched from their identity) it comes apart in a little burst of bricks in the
> world's stock colours and clicks back together as the new one (`Burst`, `CkAlmanac.burst_offset`). *Why only here:* in
> other worlds a shape-shift is a shimmer; in Clickton the companion is literally a pile of bricks, so changing is
> rebuilding. Spec `clickton.rebuild_burst`.
>
> **The click.** Every step, every brick set and every rebuild clicks: four small clicks and two pops rendered with numpy
> (`ck_click_*.ogg`, `ck_pop_*.ogg`), played positionally from a pool of three players at the Sound slider's level. The
> first world sounds that are the material itself. Spec `clickton.click`.
>
> **Cost.** One 0.25 s tick (the Lot's steps against the clock, Use, the wall's nearest point, the companion's noticing,
> friends' companions' species); the model and the wall redraw only when something changes or while a step drops in;
> the overnight recolour is done once on arrival.
>
> Tests: `test_ck_almanac` (with Elixir twins held to the same vectors), `smoke_clickton_living`,
> `server/test/clickton_living_test.exs`; the existing `smoke_clickton` still passes. Look with
> `tests/shot_clickton_living.gd -- <dir> lot finished wall counter burst street`.
