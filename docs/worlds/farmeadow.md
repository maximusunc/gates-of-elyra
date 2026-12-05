# Farmeadow: living in the meadow

Farmeadow's secret is the skylark painted across a farmyard, which only joins up from one spot on the road, looking back
south. These pieces make the meadow somewhere to come back to after that. One idea runs through all of them: **Farmeadow
is the world seen from inside, so everything here grows out of where you are looking.** What is far off, and what you
can see of it from down the road. What stands between you and something. What turns to face the way the wind blows. And
the one long road north to the keep you could see from the moment you arrived.

There is no fire, no chimes, no garden bed, no lamp trail and no daily find at a changing spot here, on purpose. From
the world kit (`docs/world-kit.md`) there are only plain parts: the world's own items, three `seats`, `DayClock` and the
server's shared "warm until" state (`Server.Lamps`, used as a store for kites and the door frame's names, with no lamps
in the world). Everything else is Farmeadow's own, in its world director
(`scripts/presentation/mechanics/worlds/farmeadow.gd`, with its drawing in `farmeadow_views.gd`) over the pure
`HzMeadow` (`scripts/world/hz_meadow.gd`), with a server hook for the things that pay or that everyone sees
(`server/lib/server/worlds/farmeadow.ex`). Every number and line is in `tools/gen_farmeadow_world.py` (the spec's
`farmeadow` block, `items`, `seats`, `sit_lines`, the art block's `hz_step_stone`). Art is in
`gates-of-elyra/tools/pixelart/horizon.py` (baked by `gen_horizon.py`). Shots are in `shots/farmeadow/`.

**The wind and the mills.** There is one wind over the meadow, the same for everyone: where it blows from swings slowly
through the day and veers back and forth over an hour and a half, it gusts and eases every few minutes, and every
fifteen minutes or so it drops to almost nothing for a couple of minutes (a pure function of the shared clock,
`HzMeadow.wind_at`, so nothing is sent). The four windmills live in it. Each one turns its cap to face the wind, a few
degrees a second, so when the wind backs round you can stand and watch a mill come round through its eight views. Their
sails go round as fast as the wind is strong, and in a lull every sail in the meadow slows and stops ("The wind drops.
Every sail in the meadow slows, and stops."). Except one thing: a mill nobody is looking at still creeps its sails round,
so when you turn back to it the sails are never quite where you left them. When the wind gets up your companion lifts
its nose into it. It belongs here because the mills are drawn from eight bearings, so only in Farmeadow can a building
turn to face something, and "the one behind your back moved" only means anything in a world seen from inside.
- Spec: `farmeadow.wind` (`base_deg`, `day_swing`, `veer_deg`, `veer_period_s`, `gust_period_s`, `lull_every_s`,
  `lull_s`, `lull_floor`, `still_below`, `salt`, `lines`), `farmeadow.mills` (`kind`, `turn_deg_per_s`, `sail_rate`,
  `unseen_rate`, `frames`: four sail positions, each eight bearings).
- Pure: `HzMeadow.wind_at`, `lull_factor`, `is_lull`, `downwind`, `turn_cap`, `sail_step`, `sail_frame`.
- Client: the director finds the world's windmill trees (`Scenery.spec_tree`), snaps them to the wind on arrival, then
  steps them twelve times a second. It swaps a mill's `angle_frames` and redraws it only when its sail position or its
  cap's heading changes.
- Art: `hz_windmill_<bearing>_s<1..3>.png` (the same mill with the sails a quarter, half and three quarters of the way
  round; `horizon.windmill_frames(sail_phase)`; phase 0 is the original set, unchanged).

**Kite Hill.** Up on the rise east of the road stand five weathered kite posts with a reel of line on each. Walk up to
a free one and Use says "Fly a kite": the line runs out, and the kite climbs and leans out over the meadow down the
wind. It stays up for ten minutes **for everyone in the world**, and it is drawn as a landmark, so from far down the road
you can see specks of colour over the hill and know somebody is up there ("Kites over Kite Hill, away to the east:
somebody's up there."). Kites fly higher and further out the stronger the wind; in a lull they hang low and lazy. Two
or more up at once sway together, as if on one breath. Tap a post with somebody's kite on it and it reads as theirs.
Flying yours again tops it up. Your companion runs out under your kite, then keeps looking up at it now and then while
you stay. It belongs here because Farmeadow is the world where you can see to the horizon, and a kite is the thing you
look up and see from far away; the wind it rides is the same one turning the mills.
- Spec: `farmeadow.kites` (`posts`, `reach`, `warm_seconds`, `gap_ms`, `line`, `height`, `sway`, `sway_period_s`,
  `colors`, `label`, `verb`, `lore`, `lines`). The generator keeps every tree at least 40 units from a post.
- Server: `w:kite` `{post}` -> `w:kite` `{post, left_ms, by, name, fresh}` to everyone, or `kite_refused` (`no_post`,
  `too_soon`, `away`, `taken`). It checks the post, your pace and that you stand within `reach` of it, and a post someone
  else is flying is theirs until it comes down. Join pushes `w:meadow` with every kite up.
- Pure: `HzMeadow.kite_pose` (the ground point under the kite, its height and tilt, from the post, the wind and the
  clock). Drawn by `KiteView` (a `TreeView` marked as a landmark, which projects the kite's place relative to its post,
  so it stands in the sky the right size for its own distance; a far kite is drawn a little larger so it still reads).
  It is redrawn about twelve times a second, only while a kite is up.
- Art: `hz_kite_post.png`, `items/hz_kite.png` (the Use button's icon).

**Hide and seek.** The haystack paddock west of the road has seven stacks. Stand in it and Use says "Hide and seek":
your companion bounds off into the hay ("Give it a moment, then go and find it.") and hides behind a stack, on the side
away from where you are looking from, so the stack stands between you. Walk round and find it, and it comes tumbling out
of the hay, delighted with itself. If you take too long it can't keep still: it shuffles out round the side of its stack
and the hay rustles. A Call ends the game at once. Every round it picks a different stack. The first time you find it
each UTC day it has turned something up in the hay: a hen's egg, an old horseshoe, a corn dolly or a skylark's feather
(which one is the day's, the same for everyone), with 3 coins. After that it still loves the game. It belongs here
because only in the inside view can a haystack stand between you and your companion: from above there is nowhere to
hide.
- Spec: `items` (1100 `hz_egg`, a food; 1101 `hz_horseshoe`, 1102 `hz_corn_dolly`, 1103 `hz_feather`, trinkets; each sells
  for 2), `farmeadow.hay` (`rect`, `stacks`, `off`, `near`, `far`, `found_reach`, `peek_after_s`, `coins`, `salt`,
  `finds` with `item` and `line`, `verb`, `lines`).
- Server: `w:hay_find` -> `hay_ok` `{coins, item, balance}` then the bag, or `hay_refused` (`too_soon`, `away`, `given`, `none`).
  It checks you are in the paddock, works out the day's find (`DayClock.shuffle`, the twin of the client's rule) and
  pays through a fixed correlation id, once a UTC day. Join tells the client whether today's is taken.
- Pure: `HzMeadow.hide_spot` (a stack between `near` and `far`, never the last one, with the spot on its far side from
  the camera's eye), `found`, `hay_find`.
- Client: a "visit" then a "guide" order with `hold`, re-sent four times a second; a "come" ends it. Art:
  `items/hz_{egg,horseshoe,corn_dolly,feather}.png`.

**The long walk.** The world is one long road, from where you arrive in the south to the keep in the north, which you
can see from the very first step. Walk it. Set out from the road's end, walk it all, and as you come up the last of the
road your companion runs on ahead to the keep and waits for you there. Reach the keep's door and your name is
scratched into the door frame with everyone else's who has walked it today ("You've walked the whole road. You scratch
your name into the door frame with the others. 4 coins."), once a UTC day; when someone else gets there, everyone in the
world hears it. Tap the door frame to read today's names. Then sit on one of the keep's three steps, and the view turns
round and looks back through your own eyes, down the whole road toward where you came in, into the haze ("It's further
than it felt."). Stand up and it lets go. It belongs here because Farmeadow is a road you can see the end of from the
beginning, and only the inside view can show you, from the top, how far you came. (The look back is this world's one use
of "sit and your own screen changes".)
- Spec: `farmeadow.walk` (`start`, `start_reach`, `keep`, `keep_reach`, `min_seconds`, `coins`, `ahead`, `seats`, `door`,
  `look_back` with `back` and `ahead`, `lines`), `seats` (`hz_keep_step_0..2`), `sit_lines`; the three steps are tree kind
  `hz_step_stone`.
- Server: `w:set_out` (stored in the hook's state, only near the road's end) and `w:arrived` -> `walk_ok`
  `{coins, balance, names}` and `walked` `{by, name, names}` to everyone, or `walk_refused` (`too_soon`, `away`,
  `not_set_out`, `too_quick`, `given`, `none`). It checks you set out from the start, are at the keep, and took at least `min_seconds`.
  Today's names are kept in the shared state until the end of the UTC day and pushed on join.
- Pure: `HzMeadow.walk_counts`. The look back is `PerspectiveView.set_magnet` with the view's eye a step in front of you,
  heading south, so neither you nor the keep is in the way.
- Art: `hz_step_stone_0..2.png`.

**Tests.** `test_hz_meadow` (the wind, the mills, kites, hiding, the day's find, the walk), `smoke_farmeadow_living` (the
four pieces in the real world scene, perspective view on), `smoke_farmeadow` (the secret, unchanged), and
`server/test/farmeadow_living_test.exs` (the seed, the pure rules, kites through the channel, the walk, the hay). Look at
it with `tests/shot_farmeadow.gd -- <dir> kites kites_far mills mills_lull hay hay_found keep door` (under xvfb, not
headless).

**Cost.** The mills step twelve times a second (four of them, a few multiplications each) and redraw only when a sail
frame or a cap's heading changes. Kites redraw only while one is up. Everything else runs four times a second. Nothing is
sent for the wind or the mills.

**Shared files touched.** `tests/run_tests.gd` (one line).
