# Ebbmere: living on the flats

Ebbmere's secret is the sand-dollar on the far bar at the lowest tide. These pieces make the flats somewhere to come
back to after that. Every one of them grows out of the thing only Ebbmere has: **the shared tide** over a baked
**seabed**. The tide is a pure function of the clock (`TideClock`, with its Elixir twin `Server.Tide`), so everyone
sees the same water; the seabed (`TideField`) says how high every patch of sand stands. What the water covers and
uncovers, brings and takes, is what there is to do here. None of it is the world kit's furniture: no fire circle,
chimes, garden, lamp trail, pickups or daily finds.

Layout, words and numbers are the spec's `ebbmere` block, written by `tools/gen_ebbmere_world.py`, which also checks
the layout against the seabed (castle spots stand between the low and high water, highest first; the bench stays dry
at high water; nothing sits in the deep sea). The art is in `gates-of-elyra/tools/pixelart/ebbmere.py`, baked by
`gen_ebbmere.py`. The rules are the pure `EbbAlmanac` (`scripts/world/ebb_almanac.gd`). The shared parts go through
the world's own server hook, `Server.Worlds.Ebbmere` (`server/lib/server/worlds/ebbmere.ex`, `w:` events). The client
is `mechanics/worlds/ebbmere.gd` (the director) and `ebbmere_views.gd` (its drawing). Shots are in `shots/ebbmere/`.

**Footprints the tide takes.** Walk across the tide's sand and your prints stay there, and so do your companion's
and every friend's, until the water reaches them: the flood comes up the flats and wipes them out from the bottom up,
on everyone's screen at the same moment, because it's the same tide. Up on the dry dunes the wind fills a print in
after a few seconds. Wading leaves none. *Why only here:* nowhere else does the ground know how high the water will
come; a print's life is its elevation against the shared tide (`EbbAlmanac.print_kept`, `tide_sand`).
- Spec: `ebbmere.prints` (`spacing`, `max`, `dry_life`, `high`, colours, the first-time line).
- Client: `Prints` in `ebbmere_views.gd`, one node over the tide layer; it redraws at most ten times a second and only
  while something changed or the view has moved past what it last drew.

**Sea-sparkle.** About one UTC day in five, never announced, the prints on wet sand bloom blue-green as they're made
and fade over a few seconds: you, your companion and friends leave glowing trails along the water's edge. Only the
sand under the water or in the glossy band just behind it sparkles, so the sparkle moves in and out with the tide.
The first time, your companion pounces on its own glowing pawprints. *Why only here:* it is the prints' own glow,
and the wet band is the tide's. Calendar: `DayClock.occasional` (`EbbAlmanac.is_sparkle_day`), the same for everyone.
- Spec: `ebbmere.sparkle` (`every`, `salt`, `band`, `color`, `glow_life`, `lines`).

**The Building Sands.** Twelve patches of firm, damp sand step down the flats south-west of the landing, from high
sand the sea barely reaches to low sand it takes quickly; an old wooden spade stands by the top one. On a dry patch,
Use says **Build** (or tap the patch): a sandcastle rises there for everyone in the world. If your companion is in a
form that can dig (fox, rabbit or wolf, as for the buried spots) and close by, it runs over and digs a moat round it.
The castle stands until the rising water reaches its sand. It's yours meanwhile, examined as "<name>'s sandcastle"
with two of its features and "the tide will have it in about four minutes". As the flood comes up it laps at the
walls, slumps and sinks into a soft mound, then smooth sand again, and your companion watches it go. Build on the
high sand and it lasts the tide; build low and you can sit and watch the sea take it. *Why only here:* the castle's
whole life is set by where it stands on the seabed and when the shared flood crosses that height.
- Server: `castle_build {spot, moat}` checks the spot, that you're beside it and that its sand is dry now, and that
  nothing stands there; it keeps `eb_castle:<spot>` (and the moat) until the water reaches it, in the generic
  "warm until" store of `Server.Lamps` (its public API, unchanged), and broadcasts `castle {spot, left_ms, moat, by,
  name}`. Newcomers get what stands in `flats`.
- Rules: `EbbAlmanac.wash_in_s` (when the flood reaches a height; twin `wash_ms`), `slump`, `castle_design`,
  `castle_features`.
- Spec: `ebbmere.castles` (`spots [{at, elev}]`, `reach`, `margin`, `moat_reach`, `slump`, `mound_s`, `features`,
  `lines`). Art: `eb_castles.png` (four designs, four stages each), `prop_eb_spade`.

**The tide pools.** Every high water leaves something new in each of the fifteen pools: a shrimp, a blenny, a beadlet
anemone, a hermit crab, sometimes nothing. While the sea is under a pool's rim you can see them through the water,
drifting and twitching, and tap the pool to hear what's in it. Once the flood is over the rim, the pool is the sea's;
next tide, something else. About one pool in five holds something rare (a seahorse, a little octopus, a moon jelly or
a pipefish): your companion goes very still and looks into the water as you come by, and finding one pays 4 coins,
once a UTC day. What's in every pool is a hash of the tide's cycle number and the pool, so everyone sees the same
creatures with nothing sent. *Why only here:* the pools only exist as pools between two tides, and each tide restocks
them.
- Server: `pool_look {pool}` checks you're at it, that the water is under its rim (now and a moment ago), and that this
  tide left something rare (`pool_rare`, the twin of the client's); then the coins once a day (ledgered, a fixed
  correlation id per player, world and day). Replies `pool_ok` or `pool_refused`.
- Rules: `EbbAlmanac.pool_cut_off`, `pool_rare`, `pool_commons`, `pool_offset`, `hash01`.
- Spec: `ebbmere.pools` (`list [{at, r, rim}]`, the rim being the seabed's lowest point round the pool; `reach`,
  `margin`, `rare_chance`, `coins`, `see`, `common`, `rare`, `lines`). Art: `eb_pool_life.png` (twelve creatures),
  drawn by `PoolLife` UNDER the tide layer, so you see them through the water.

**The old slipway.** At the head of the first creek a flight of worn stone steps goes down into the flats. At high
water, Use there says **Launch** (or tap the steps): you set a little driftwood boat with a scrap of sail on the
water. It rides at the steps while the tide is still rising; once it turns, the ebb carries it down the creek and out
past the bars, faster at half tide, and it's gone before the lowest water. Everyone in the world sees every boat, each
with its own sail and line; your companion watches yours all the way down. One boat each, per tide. *Why only here:*
the boat is carried by the shared ebb, and where it is is a function of the tide since you launched it.
- Server: `boat_launch` checks you're at the steps and the water is up to them, once per tide; broadcasts `boat {id,
  at, by, name}`. Newcomers get the boats still afloat in `flats`.
- Rules: `EbbAlmanac.boat_progress`, `along`.
- Spec: `ebbmere.boats` (`slip {at, elev}`, `reach`, `grace`, `life_s`, `path`, `sails`, `lines`). Art: `eb_boat.png`,
  `prop_eb_slipway`.

**The Lamplighters' Bench.** On Lantern Point, beside the lighthouse, stands an old bench facing the sea. Sit there a
few seconds and *your* evening comes down: the light goes long and blue, the view drifts out over the water, and up
in the lighthouse the lamp wakes and its beam starts to turn, sweeping slowly across the sand and the water. It's
only on your screen, and nothing is sent: friends just see you sitting. Your companion leans against you and watches
the beam go round. Get up and the evening holds about twenty seconds, then eases back. *Why only here:* it is the
lighthouse's own beam, over the flats it once watched for the lamplighters.
- Timing: the pure `DeepNight`, fed "sat on the bench". The wash is the host's `set_deep_night`; the view is
  `EbbAlmanac.ease_view` / `view_at` through the viewport's `CameraRig.hold_view`; the beam is `EbbAlmanac.beam_angle`
  drawn by `Beam` (additive).
- Spec: `ebbmere.watch` (`seats`, `sit_seconds`, `fade_in`, `linger`, `fade_out`, `look`, `zoom`, `tint`, `beam`,
  `lines`). Art: `prop_eb_watch_bench`.

**Cost.** One cosine a frame for the level; the prints node checks the four or so walkers a frame. Use, the examine
entries, castles' slump, the pools and the companion's noticing run on a quarter-second tick. Castles redraw only when
something changes or animates; pools at 8 fps while one with life is on screen; boats only while one is afloat.

**Tests.**
- `tests/test_ebb_almanac.gd`: the hash (vectors shared with the server), prints, sparkle days, castles' wash time and
  slump, pools, boats, the bench's view.
- `tests/smoke_ebbmere_living.gd`: none of the kit's furniture; prints laid on the tide's sand, glowing on wet sand on
  a sparkle day, taken by the high water; Build, a castle for everyone, slumped and gone; a rare pool judged and named;
  Launch at high water only, and the ebb carrying the boat out; the bench's evening, view and beam, and home again.
- `server/test/ebbmere_test.exs`: the committed seed, the pure twins, then the channel at chosen moments of the tide
  (castles, boats and pools, refusals, the join push, the coins once a day).
- To look at it: `tests/shot_ebbmere.gd -- <dir> castles castles_tide pools pools_high boats slipway prints sparkle
  bench`. Put `bench` last, because its evening lingers.
