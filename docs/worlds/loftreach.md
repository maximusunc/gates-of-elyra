# Loftreach: living up there

Loftreach's secret is the nest you can only find by borrowing your companion's eyes: as a bird it goes up, reads the
arrow the high clouds make, and the hidden bridge unspools. These pieces make the islands somewhere to come back to
after that. They all grow from the same things as the secret: up here everything belongs to the wind and the sky. The
kites and the vanes that all point one way, the clouds that only make sense from above, the rope bridges over nothing,
and the long drop under every edge.

From the world kit (`docs/world-kit.md`) there is only plumbing:
- the world's own items;
- two hammocks to lie in;
- the kit's lamps, used as the kite stakes;
- one daily find, used as the lost kite.

There is no fire, no chimes, no garden bed and no gestures. Everything else is Loftreach's own:
- the world director, `scripts/presentation/mechanics/worlds/loftreach.gd`;
- the pure `LrSky`, `scripts/world/lr_sky.gd`, which it reads;
- a server hook for what the server must judge itself (the cloud tuft, your own kite, paper birds),
  `server/lib/server/worlds/loftreach.ex`;
- small additive hooks on the sky's own drawing, `SkyAir`, `SkyLayer` and `SkyView`. Only worlds with a `sky` block
  use these, and their defaults draw the sky exactly as before.

Layout, words and numbers are in `tools/gen_loftreach_world.py`, in the "LIVING IN LOFTREACH" section and the spec's
`loftreach` block. The new trees and props use their own random stream, so nothing that was already there moved. Shots
are in `shots/loftreach/`.

**It is an oil painting** (2027-01-01): the brushstrokes are the wind. `OilGround` paints the land and the clouds, `OilSky`
(a `SkyLayer`) the bridges, `OilAir` (a `SkyAir`) what flies, `OilLoft` everything that stands; the pictures are made by
`gates-of-elyra/tools/oilpaint/` and live in `assets/sprites/oil/`. The plan, what was learned and what it costs are in
`docs/world-mediums-design.md` ("Loftreach as a moving oil painting"). Item icons are still the pixel ones, from
`gen_loftreach.py`.

![Kite Green](shots/loftreach/loftreach_green.jpg)

## Kites on Kite Green

Six kites lie folded on the grass by their stakes on Kite Green. Touch a stake, or Use says "Let out" beside it, and
its kite climbs the way the wind goes. It flies for everyone in the world for eight minutes. Touching it again lets
out more line, so it stays up longer. Then it comes gently down and folds by its stake again.

The stakes are the kit's lamps (`Server.Lamps`, `LampDirector`): the server holds which are up and tells everyone. The
only difference is that the lamp's warmth becomes how far the kite is let out, so one person's kite is up over the
Green for whoever comes by. Your companion watches the first one climb, its head going back and back.

It could only be here because the kites are the island's own: a kite needs the wind and the open sky that Loftreach
is made of.

- Spec:
  - `hangout.lamps` (`type: "lr_kite_stake"`, `verb`, `icon`, `warm_seconds` 480, `lines`);
  - the six `kite_stake_*` props;
  - `sky.kites` (each kite names its `stake`);
  - `loftreach.kites` (`stakes`, `lines.up`).
- Client:
  - `WorldArt.prop_warmth` -> `SkyAir.set_kite_up`;
  - `SkyAir._draw_folded_kite`;
  - `LrSky.kite_tip` (the same as the old fixed kite when the wind is the usual one and the kite is all the way up).

## What the clouds drew

Each UTC day the high clouds draw one picture over one island: a whale, a teapot, a flower, a sailing boat, a snail,
a kite, a key or a fish. Which picture and which island are a pure function of the day (`LrSky.cloud_today` over
`DayClock`), so everyone has the same one. Like the arrow, it only shows from up high.

Once the hidden bridge is down, the bird no longer needs the arrow. Go up then flies it to today's picture instead
(`SkyView.set_vantage`, set while you're on the ground). When it has held the picture in view a moment, a quiet line
says what the clouds over that island have drawn.

Land, and your companion keeps looking toward that island. A tuft of cloudwool has come down into the grass there,
just under where the picture was. It is shown on your screen only from then. The tuft is worth 3 coins and a tuft of
cloudwool, a material, once a UTC day. The server checks that it is today's island by the same rule, that you're
standing by it, and the day's ledger row. If you haven't found the nest yet, the arrow comes first, as it always did.

It could only be here because it is the bird's-eye view, Loftreach's own way of seeing, turned into a daily thing to
go up for.

- Spec:
  - `items` (`lr_cloudwool` 1220);
  - `loftreach.clouds`:
    - `find`: the tuft's spots, one per island; its `rule`, `reach` and pay;
    - `islands`, `centers`, `pictures` (puffs round the centre), `shape_salt`;
    - `see_alt`, `see_secs`, `margin`;
    - `look`, `notice`, `lines`.
- Server: `cloud_gift` `%{spot}` -> `cloud_gift_ok` `%{coins, item, count, balance}` / `cloud_gift_refused` `%{reason}`.
  - The reasons are "not_today", "away", "given", "no_find" and "too_soon".
  - It is parsed and judged with `Server.DailyFinds`' own helpers, so it is paid like a daily find, once a day.
  - The server cannot know whether the bird really read the picture. Like the other worlds' "standing at it" secrets,
    the client only shows the tuft after it has.
- Client:
  - `LrSky.cloud_today`, `in_view`, `see_step`;
  - `SkyAir.set_day_picture` (round `lr_hicloud_puff` puffs, drawn only while the picture fades in at altitude).
- Art: `oil/hicloud@3x.png`, `oil/cloudwool@3x.png`, `items/lr_cloudwool.png`.

## The wind turns

About one UTC day in six, never announced, the wind turns. Every vane on every island swings round to point at one
island's edge, where a kite has come down and is caught in the grass. The kites on the Green stream that way, and the
whole cloud sea drifts with them.

The first time you're near a vane or a stake on such a day, a quiet line says the vanes have swung round. Then your
companion lifts its nose into the new wind and looks the way they point. Follow them and the lost kite is there: 4
coins and the kite (a trinket), once that day.

On ordinary days the vanes point the usual way, each with a little swing of its own. The arrows are drawn by the
director in one small node, turning, about 12 times a second and only while one is on screen.

It could only be here because the vanes that all point the same way are Loftreach's signature, and this is the day
they point at something.

- Spec:
  - `hangout.daily_finds` (`lr_lost_kite`: six edge spots, `rule` shuffle with `occasional` every 6, 4 coins plus
    the kite);
  - `items` (`lr_lost_kite` 1221);
  - `loftreach.wind` (`find`, `normal`, `swing`, `settle`, `notice`, `lines`).
- The day and the spot are the daily find's own rule, so the vanes and the find always agree.
- Client:
  - `LrSky.turned_spot`, `wind_dir`, `vane_angle`, `ease_angle`;
  - `SkyAir.set_wind`;
  - `SkyLayer.set_drift` (the cloud sea eases round slowly).
  - The vane prop lost its baked arrow, which is now drawn turning.
- Dev: `-- --lr-wind=turned` or `--lr-wind=still` forces it on the client, for looking only.
- Art: the vane, its arrow and the lost kite, painted (`OilLoft`), `items/lr_lost_kite.png`.

## Over the drop

Two hammocks are slung at island edges: one on Kite Green and one at the south end of the Lantern Pasture. Lie in one
a few seconds and, on your screen only, the view drifts out past the edge. The cloud sea below thins and parts, and
far, far down there is a whole world the size of your hand: fields and hedgerows, two woods, a river winding to a
lake, a road and a little town round a spire. Nothing is sent; friends just see you lying there. Your companion curls
up against you and looks down too. Get up and it lingers a little, then the clouds close over, softly.

The timing is the pure `DeepNight`, fed "lying in a drop hammock".

It could only be here because only a floating island has a drop to look down into, and what's under the cloud sea has
never been shown before.

- Spec:
  - `seats` (`lr_kite_hammock`, `lr_pasture_hammock`), `sit_lines`;
  - `loftreach.drop` (`seats`, `sit_seconds`, `fade_in`, `linger`, `fade_out`, `look`, `zoom`, `below`, `lines`).
- Client:
  - `LrSky.drop_view` through `CameraRig.hold_view`;
  - `SkyLayer.set_below` (drawn under the islands, with parallax);
  - `LrSky.part_alpha` fades the cloud sea round the gap.
- Art: `oil/below@2x.png`; the clouds' own strokes part round it (`OilGround.part`).

## Bridges that give

Every rope bridge dips a little under each foot on it: yours, your companion's, and a friend's across the gap. It
springs back when they step off. It's worked out on every screen from where everyone already is, so nothing is sent.

It could only be here because rope bridges over open sky are how Loftreach's islands are joined, and they should feel
like rope.

- Spec: `loftreach.bridges` (`depth` 6 px, `sigma`, `reach`).
- Client:
  - `LrSky.along` and `bridge_dip`;
  - `SkyLayer.set_feet`, fed each frame from the world's walkers.
  - The planks and rails are drawn with the dip; collision and walking are unchanged.

## Your own kite

(The owner's yes of 2026-12-06.) A kite-maker's table stands on Kite Green, among the stakes: paper, spars, ribbon
and a tin for coins. Tap it, or Use beside it ("Make a kite"), and a sheet opens. Pick your kite's shape (diamond,
delta, swallow, moon), colour (six, each with its own accent) and tail (bows, a ribbon, streamers, a tassel), with ‹ ›
on short authored lists and a live picture of it. There is no free drawing. Making it puts 5 coins in the tin, once.
After that the table re-dresses it for free, as often as you like. The look is kept on the kite itself on the server,
so it is the same kite every visit.

The kite goes onto the item bar (or into the bag if the bar is full). With it in hand, Use says "Fly". It climbs over
about three seconds on a line from your hand, downwind in the world's shared wind, so on a turned day it streams
toward the lost kite with everything else. Where the ground runs out downwind it takes a longer line, out over the
drop. Use says "Reel in" while it's up, and putting it away or sitting down reels it in too. It can't go up from a
rope bridge, and you get a line saying why. Everyone in the world sees it in its own look, from your hand, and a
newcomer is told who is flying what. Re-dressing a kite while it's up shows the new look to everyone.

Your companion joins in. As a bird it waits a few seconds, then flies up beside your kite and wheels round it, longer
with the bond (10 to 22 s), then glides back down. In any other shape it races about under the kite after the
shadow of its tail, then stops and looks up at it. A Call always brings it home, and then it leaves the kite alone a
while.

It could only be here because the kites are Loftreach's own, and the Green's stake kites belong to everybody. This is
the one that's yours.

- Spec:
  - `items` (`lr_kite` 1222, a trinket, not sellable);
  - the `lr_kite_table` prop;
  - `loftreach.own_kite`: `table`, `reach`, `cost` 5, `shapes`, `colours`, `tails`, `line` (`short`, `long`, `probe`,
    `climb`, `fall`, `size`), `companion` (`bird_after`, `bird_low`, `bird_high`, `circle`, `chase_*`) and `lines`.
- Server, in the world hook (`Server.Worlds.Loftreach`, rules in `Server.Worlds.LrKite`):
  - `kite_make` `%{look: [s, c, t]}`: checks the look against the lists and that you're at the table, by the server's
    own position. Making one sinks the coins and grants the kite with `attributes.look` in one ledgered transaction,
    then puts it on the item bar. Answers `kite_made` `%{look, made, coins, balance}` or `kite_refused` `%{reason}`
    ("away", "bad", "coins", "too_soon").
  - `kite_fly` `%{on}`: broadcasts `kite_flying` `%{by, look}` (the look from the item, never the client's word) or
    `kite_landed` `%{by}`. Who is flying what is kept in `Server.Lamps` (`lr_fly:<user>:<look>`, 20 minutes), so it
    is lost on a server restart. Joining the world puts out a kite you left flying and pushes `kites_up`
    `%{kites, mine}`.
- Client:
  - `mechanics/worlds/loftreach_kites.gd` (run by the director);
  - `loftreach_kite_views.gd` (the sky node that draws every flying kite and paper bird in one redraw, the sheet, and
    the preview);
  - the pure `LrKite` (`scripts/world/lr_kite.gd`): look encoding, let out, line length, the hand, and the tip over
    `LrSky.kite_tip`.
- Art: the painted table, `items/lr_kite.png`. The kites are painted in white and coloured as they're drawn (`OilKites`), so every combination costs
  nothing.

![Your own kite and a friend's over Kite Green](shots/loftreach/loftreach_own_kite.jpg)
![The kite-maker's table](shots/loftreach/loftreach_kite_sheet.jpg)

## A paper bird

At the same table, "Fold a paper bird" folds one from the day's paper, free. You can hold three at most. The paper
colour (cream, sky blue, rose, lemon or mint) is a pure function of the UTC day, the same for everyone, and every
colour comes round in turn. With a bird in hand, Use says "Let it go". The wind takes it from where you stand, and it
drifts, sways and climbs. If it crosses an island's edge it glides down into the cloud sea and fades. If it stays over
land it climbs into the high clouds and is gone. Either way it lasts at most 22 seconds, and then it is gone for good.
Everyone in the world watches the same flight, because it is a pure function of where it was let go, the wind, a seed
from the server and the time. A friend's bird going by gets a quiet line with their name. Your companion bounds after
it (or, as a bird, flies alongside it a little way) and its head follows it all the way.

It could only be here because a paper thing given to the wind needs a wind, and a long drop to fall into.

- Spec: `items` (`lr_paper_bird` 1223, a trinket, not sellable); `loftreach.paper_bird` (`table`, `reach`,
  `max_held` 3, `salt`, `papers`, `flight`, `lines`).
- Server:
  - `bird_fold` grants one (ledger `craft`) and puts it on the bar. Answers `bird_folded` `%{held, paper}` or
    `bird_refused` ("away", "full", "too_soon").
  - `bird_release` consumes one (ledger `release`; the bar's slot frees with the last). It broadcasts `bird_flown`
    `%{by, name, at, seed, paper, t}`, or refuses with "none" or "too_soon".
- Client: `LrKite.paper_today`, `bird_ground`, `bird_edge_time`, `bird_end` and `bird_at`.
- Art: `items/lr_paper_bird.png`. The bird in the air is painted in white and given today's paper (`OilKites`).

![Paper birds let go on the wind](shots/loftreach/loftreach_paper_bird.jpg)

## Cost

Per frame, the director does three cheap things:
- reads six warmths for the kites;
- hands a few walker positions to the sky (the sky layer redraws every frame anyway);
- eases the drop only while you lie there or it is fading.

Your own kite and the paper birds cost almost nothing while none are up. Use is worked out on a quarter-second tick.
While a kite or bird is up, each frame does one position each (a few sines) and one redraw of one node, which is
culled to the view. The open-sky probe that sets the line length runs twice a second per kite.

Everything else is throttled or limited:
- the vanes redraw at about 12 fps, only while one is on screen;
- the picture check runs only while the bird is up;
- the UTC day is looked at every 30 s;
- the world below is one texture, drawn only while the drop is open.

## Tests

- `tests/test_lr_sky.gd`: the day's picture and island, in view, the wind and the vanes, a kite's tip, the bridge
  dip, the drop view and the parting.
- `tests/smoke_loftreach_living.gd`: every piece is up:
  - a kite let out climbs and the companion watches;
  - the vanes swing round on a turned day, and the kites and clouds go that way;
  - the day's picture hangs over its island;
  - once read, the tuft shows, Use says Take, the hook is asked, and the server's word puts it away;
  - the hammock opens the drop and getting up closes it;
  - a bridge gives under a foot and springs back;
  - your own kite:
    - the table's action and sheet;
    - making it (the hook asked, the server's word);
    - on the bar, Use says Fly;
    - it climbs from your hand, downwind;
    - a friend's kite from theirs;
    - the companion chasing, or as a bird flying up beside it;
    - reeling it in;
  - a paper bird: folded, let go, carried off, and gone, and a friend's going by.
- `tests/test_lr_kite.gd`: the look encoding, let out, the line, today's paper, and a paper bird's flight, edge and
  end.
- `tests/smoke_loftreach.gd` (the secret) still passes unchanged.
- `server/test/loftreach_living_test.exs`:
  - the committed seed: items in range, kites as lamps, the lost kite about one day in six, the hammocks, none of
    Dozewood's furniture;
  - the cloud island rule;
  - the channel taking the tuft: only today's island, only standing by it, paced, once a day;
  - your own kite and paper birds: the look vectors (the same as the client's), today's paper, the seed, making,
    re-dressing, flying and landing, folding three at most, letting go, all ledgered and paced.
- To look at it: `tests/shot_loftreach.gd -- <dir> green turned lost_kite vanes picture tuft bridge trees hammock drop`. Put `drop`
  last, because it lingers. The kite and paper-bird stages run in this order:
  `own_kite kite_bird kite_sheet paper_bird`. `way_home` is where you arrive, and `at:<x>,<y>` is anywhere.
