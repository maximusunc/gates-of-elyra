# Ebbmere: living on the flats

Ebbmere's secret is the sand-dollar on the far bar at the lowest tide. These pieces make the flats somewhere to come
back to after that. Every one of them grows out of the thing only Ebbmere has: **the shared tide** over a baked
**seabed**. The tide is a pure function of the clock (`TideClock`, with its Elixir twin `Server.Tide`), so everyone
sees the same water; the seabed (`TideField`) says how high every patch of sand stands. What the water covers and
uncovers, brings and takes, is what there is to do here. None of it is the world kit's furniture: no fire circle,
chimes, garden, lamp trail, pickups or daily finds.

Layout, words and numbers are the spec's `ebbmere` block, written by `tools/gen_ebbmere_world.py`, which also checks
the layout against the seabed (castle spots stand between the low and high water, highest first; the bench stays dry
at high water; nothing sits in the deep sea). The art is watercolour (`gates-of-elyra/tools/watercolor/`,
baked by `gen_ebbmere_wash.py` into `assets/sprites/wash/`; see `docs/world-mediums-design.md`). The rules are the pure `EbbAlmanac` (`scripts/world/ebb_almanac.gd`). The shared parts go through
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
  `lines`). Art: `castles@3x.png` (four designs, four stages each), `prop_eb_spade`.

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
  `margin`, `rare_chance`, `coins`, `see`, `common`, `rare`, `lines`). Art: `pool_life@3x.png` (twelve creatures),
  drawn by `PoolLife` just over the tide layer.

**The old slipway.** At the head of the first creek a flight of worn stone steps goes down into the flats. At high
water, Use there says **Launch** (or tap the steps): you set a little driftwood boat with a scrap of sail on the
water. It rides at the steps while the tide is still rising; once it turns, the ebb carries it down the creek and out
past the bars, faster at half tide, and it's gone before the lowest water. Everyone in the world sees every boat, each
with its own sail and line; your companion watches yours all the way down. One boat each, per tide. *Why only here:*
the boat is carried by the shared ebb, and where it is is a function of the tide since you launched it.
- Server: `boat_launch` checks you're at the steps and the water is up to them, once per tide; broadcasts `boat {id,
  at, by, name}`. Newcomers get the boats still afloat in `flats`.
- Rules: `EbbAlmanac.boat_progress`, `along`.
- Spec: `ebbmere.boats` (`slip {at, elev}`, `reach`, `grace`, `life_s`, `path`, `sails`, `lines`). Art: `boat@3x.png`,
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

**Message bottles.** Every tide the ebb leaves three bottles lying in the wrack along the strandline, just under high
water, at three of ten fixed spots (which three is a hash of the tide's cycle number, so everyone sees the same ones,
and they lie there only while the water is off them). Your companion spots one glinting from a little way off. Beside
one, Use says **Pick up** (or tap it): if somebody else's message has washed in since, you read it as a scrap of
paper, three lines and maybe a little drawing, signed with their generated name. The first you read each UTC day pays
3 coins. Either way you keep the bottle (up to three in the bag). One a tide: the others are left for someone else.
To send one: on the **ebb**, at the **water's edge**, with a bottle in your bag, Use says **Send a bottle**. You pick
one line from each of three authored lists (a hello, some news of the flats, a wish) and one of six little drawings;
there is nowhere to type. You set it on the water and it bobs away down the channel for everyone in the world, and your
companion watches it go. It washes in on a later tide, for one person who isn't you and hasn't blocked you (or been
blocked by you); next time you come to Ebbmere you hear who found yours. *Why only here:* the tide decides it all: when
you can send (only the ebb carries a bottle out), where (the edge of the water, read off the seabed), and when and where
it comes back (the strandline, on a later tide).
- Server: `bottle_take` checks the spot is one of this tide's, the water is off it, you're beside it and haven't had
  one this tide, then hands you the oldest unread message sent on an earlier tide by someone neither side has blocked
  (`Server.Worlds.EbBottles.take`, a guarded update so two finders can't share one); otherwise an empty bottle. The
  coins are once a UTC day, ledgered with a fixed correlation id. `bottle_send` checks the choices against the spec's
  lists (`bottle_valid?`), the ebb, the water's edge under your feet (`EbField`, an Elixir reading of the same seabed)
  and the bottle in your bag, then takes the bottle (a ledgered sink) and stores the message; at most 2 a UTC day and
  4 still at sea each. Broadcasts `bottle_sent {by, name, at}`; replies `bottle_found` / `bottle_refused`; the join
  push `bottle_news` says who found yours.
- Storage: the `eb_bottles` table (migration `20261206120000_create_eb_bottles`), so messages outlive a restart. It
  holds only list indices, the doodle, the sender's generated name and who found it. Capped at 500; the oldest are
  dropped when a new one is sent. Deleting an account deletes its bottles.
- Rules: `EbbAlmanac.bottle_spots`, `bottle_ashore`, `ebbing`, `at_waters_edge`, `bottle_valid`, `bottle_words` (each
  with a twin in `Server.Worlds.Ebbmere`, held to the same vectors).
- Spec: `ebbmere.bottles` (`spots`, `per_tide`, `reach`, `margin`, `notice`, `ebb`, `edge`, `per_day`, `at_sea`,
  `cap`, `max_held`, `coins`, `slots`, `doodles`, `lines`), and the spec's `items` (the bottle, id 1080). Art:
  `bottle@3x.png` (lying, afloat), `doodles@3x.png`, `items/eb_bottle.png`. Client: `ebbmere_bottles.gd` under the
  director; `Bottles`, `ComposeSheet`, `NoteSheet` in `ebbmere_views.gd`.

**Cost.** One cosine a frame for the level; the prints node checks the four or so walkers a frame. Use, the examine
entries, castles' slump, the pools and the companion's noticing run on a quarter-second tick. Castles redraw only when
something changes or animates; pools at 8 fps while one with life is on screen; boats only while one is afloat.
Bottles redraw at 6 fps while one in the wrack is on screen and 15 while one is afloat; a sent bottle's way down the
channel is worked out once, when it's sent.

**Tests.**
- `tests/test_ebb_almanac.gd`: the hash (vectors shared with the server), prints, sparkle days, castles' wash time and
  slump, pools, boats, the bench's view, the bottles (spots per tide, the ebb, the edge, valid choices).
- `tests/smoke_ebbmere_living.gd`: none of the kit's furniture; prints laid on the tide's sand, glowing on wet sand on
  a sparkle day, taken by the high water; Build, a castle for everyone, slumped and gone; a rare pool judged and named;
  Launch at high water only, and the ebb carrying the boat out; this tide's bottles on the strandline, Pick up, a
  message as paper, Send a bottle only on the ebb at the edge with a bottle in the bag, nowhere to type, the bottle
  carried seaward; the bench's evening, view and beam, and home again.
- `server/test/ebbmere_test.exs`: the committed seed, the pure twins (and the seabed reading), then the channel at
  chosen moments of the tide (castles, boats and pools, refusals, the join push, the coins once a day; bottles sent,
  refused, found by someone else on a later tide, never across a block, capped, and the sender's news).
- To look at it: `tests/shot_ebbmere.gd -- <dir> castles castles_tide pools pools_high boats slipway prints sparkle
  bottles bottle_note bottle_write bottle_afloat bench`. Put `bench` last, because its evening lingers.
