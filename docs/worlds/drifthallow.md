# Drifthallow: living in the snow

Drifthallow's secret is the frost-flower in the snow-hare's den, found by a fox reading tracks you can't see. These
pieces make the snowfield somewhere to come back to after that. One idea runs through all of them: **the snow keeps a
record of who passed, for a little while, and then fills it back in.** Your footprints already did that; now the night
creatures' lines, your angels, your companion's play and your own long walk do too, and the frozen lake has a voice.

There is no fire, no chimes, no lamps, no garden bed and no visible "daily find" here, on purpose. From the world kit
(`docs/world-kit.md`) there are only plain parts: the world's own items, five places to lie down (`seats`), `DayClock`,
and the daily finds' payout code (`Server.DailyFinds.correlation/claim`), reused by the world's own server hook.
Everything else is Drifthallow's own, in its world director (`scripts/presentation/mechanics/worlds/drifthallow.gd`)
over the pure `DhSnow` (`scripts/world/dh_snow.gd`), with a server hook for the one thing that pays
(`server/lib/server/worlds/drifthallow.ex`). Every number and line is in `tools/drifthallow_living.py` (the spec's
`dh_life` block, `items`, `seats`), written into the seed by `tools/gen_drifthallow_world.py`. The world is
drawn as a **woodblock print** (2026-12, `docs/world-mediums-design.md`): art in `gates-of-elyra/tools/woodart/drifthallow.py`
(baked by `gen_drifthallow_wood.py` into `assets/sprites/wood/`, names below are those files; only the bag's item icons are
still pixel art, `gen_drifthallow.py`); anything pressed into the snow is drawn by `SnowCut`. The ice's song is made by
`gen_drifthallow_sounds.py`. Shots are in `shots/drifthallow/`.

**Last night's tracks.** Five creatures crossed the snow in the night: a hare (South Drifts), a red squirrel (Pine
Hollow), an owl (North Fields), a deer (Whitebole Wood) and a stoat (Rimestone Rise). Each UTC day one of their lines is
fresh, the same one for everyone (`DhSnow.today_trail`, a `DayClock` shuffle). Where it starts there is a little
scuffle of prints you can examine ("Small paired prints, hop, hop, from tree to tree..."), and your companion, in any
shape, stops and stares at it from a long way off, further and more often with bond. Only a **fox** can read the rest:
near the prints it puts its nose down and leads you along the line, laying prints in that creature's own colour, waiting
if you fall behind (a second `TrailGuide`, the secret's own lead, with its own numbers). In any other shape it snuffles
along the prints and loses them in a tumble of snow. At the end is what the creature left: the hare's form with a tuft of
white fur caught on it, the squirrel's table of stripped cone scales and one whole cone, an owl's wing-print with a
feather in it (the mouse got away), a deer's bed with a curl of birch bark, a stoat's door with three rosehips laid by
it. Use says "Take": the server pays 3 coins and the thing itself, once a UTC day. It belongs here because it is the
secret's own mechanic, the fox reading what the snow remembers, turned into a reason to come back each morning.
- Spec: `items` (1060 `dh_owl_feather`, 1061 `dh_pinecone`, 1062 `dh_hare_tuft`, 1063 `dh_birch_curl`, 1064
  `dh_rosehips`), `dh_life.tracks` (`rule`, `reach`, `coins`, `guide`, `print_life`, `trails`, `lines`).
- Server: `w:track_find` `{trail}` -> `track_find_ok` `{trail, coins, item, count, balance}` then the bag, or
  `track_find_refused` (`no_trail`, `not_today`, `away`, `given`, `too_soon`). It checks today's line (the twin of the
  client's rule, held to the same vectors), that you stand at its end, and the day's ledger row.
- Art: `track_sign`, `end_{hare,squirrel,owl,deer,stoat}`, `items/dh_*.png`. The paw-prints are solid colour (`tint`), so they
  read on white snow.
- The trails are kept clear of trees and props by the generator, and more than 140 px from the hare's own trail.
  Force one for a look: `-- --dh-trail=<0..4>`.

**The Lying Field.** East of where you arrive is a smooth stretch of untouched snow with a long soft bank along its top.
Lie back on one of its five places and after a moment you sweep an angel into the snow (the wings fan out as your arms
go). It stays pressed there after you get up, filling slowly back in over seven minutes, and your companion, who curled
up beside you, leaves its own small shape (a bird leaves a little wing-print). A friend lying there presses theirs on
your screen too, worked out from who is drawn lying, so nothing is sent. Lie down in a row and the line says so. It
belongs here because the snow holding your shape and then forgetting it is the world's own idea.
- Spec: `seats` (`dh_angel_0..4`, `pose: lie`, head up the screen), `sit_lines`, `dh_life.angels` (`press_after`,
  `sweep`, `life`, `companion_life`, `row_gap`, `row_window`, `lines`). Art: `prop_dh_snow_bank`.
- Pure: `DhSnow.row`, `DhSnow.depth`, `DhSnow.mark_alpha`. The angels are drawn by the director's `SnowMarks` in the
  footprints' own colours.

**Shapes in the snow.** Every half a minute or so, while you wander, your companion plays in the deep snow its own
shape's way: a fox stops with its head cocked, listening to something under the snow, then jumps and dives in nose
first (a dive hole); a bird drops and flaps, leaving both wings printed; a rabbit bounds off in zigzags (hop prints); a
wolf flops and rolls (a body-shaped dent); a cat lifts each paw and shakes it, offended. When a friend's companion is
close, the two go tumbling about together. The marks fill in after a minute and a half. It belongs here because deep
snow is what makes each shape's play visible and different.
- Spec: `dh_life.play` (`gap`, `near_player`, `mark_life`, `together`, `lines`). Pure: `DhSnow.play_kind`.

**Glasswater sings.** About every four minutes, at a moment the shared clock decides, the lake ice sings: the long
falling whistle real lake ice makes when the cold tightens it, with a soft thud and a ringing tail, while a pale crack
races across the ice and fades. Everyone in the world hears it at the same moment, nothing sent. Your companion's ears
go straight up and it stares out at the ice. **Clear-ice days** (one UTC day in five, never announced): the wind has
swept Glasswater clean, and the ice is black and clear, with bubbles frozen in it, pale stress lines, and slow fish
gliding under it (their paths a function of the shared clock, so friends see the same fish). The first time you come
to the shore on one, a quiet line, and your companion goes right to the edge and peers down. It belongs here because
it is a frozen lake: the voice and the window are both the ice's.
- Spec: `dh_life.ice` (`ponds`, `sing`: `every_s`, `dur_s`, `salt`, `cracks`, `hear`, `sounds`, `volume_db`, `lines`;
  `clear`: `every`, `salt`, `near`, `color`, `alpha`, `lines`).
- Pure: `DhSnow.ice_song`, `DhSnow.clear_ice`. Shader: `assets/dh_clear_ice.gdshader` (one quad, hidden away from the
  lake; it reads the ground's own maps, `WoodGround.lend_maps`, so it ends at the shore you see). Sounds: `assets/audio/dh_ice_sing_{0,1,2}.ogg`. Force it: `-- --dh-clear-ice=on|off`.

**Looking back.** Walk a long way across the snow (800 px or more in the last two and a half minutes), then stop. After
a few seconds the view drifts out to show your line of prints behind you all the way back, and your companion's beside
it, wandering off and back, the far end filled in most. Your companion looks back along it too. A step and the view
comes home. On your screen only. It belongs here because the world's first line is "Walk, and look back at where
you've been", and here the snow keeps the answer.
- Spec: `dh_life.look_back` (`window`, `min_walk`, `min_far`, `still`, `cooldown`, `min_zoom`, `margin`, `ease`,
  `lines`). Pure: `DhSnow.record`, `DhSnow.look_back`. Camera: `CameraRig.hold_view` / `end_hold`.

## The owner's three yeses (2026-12-06)

The owner said yes to three more: a snowman to build, skating, and ice fishing. They live in their own file beside
the director, `scripts/presentation/mechanics/worlds/drifthallow_winter.gd`, which the director makes, feeds every
frame and hands taps, Use and the world's events. Not built, on purpose: snow angels that stay (beyond the Lying
Field's fading ones) and visiting the hare's den.

![A snowman with fox ears, and one half built](shots/drifthallow/dh_snowmen.png)

**A snowman to build.** Four patches of deep, sticky, untouched snow: two by where you arrive, one between there and
the lake, one on the way east. Walk up to one and Use says what's next: "Roll a snowball", "Roll it bigger", "Lift
the middle on", "Add a head", "Give it a face". You push snow about for a moment, puffs flying, while your companion
comes over and noses the snowball along, then the server adds the step for everyone in the world. Anyone can add the
next step, so two people can build one a step each ("Two of you at it: it goes up twice as fast, and it's twice as
lopsided"), and someone further off hears that someone is building a snowman. Whoever gives it its face, their
companion gives it something of its own shape on its head: fox ears, long rabbit ears, a cat's or a wolf's, or, a bird,
a little twig crest. The finished snowman stands about 25 minutes (an unfinished one 10) and in its last four minutes
slumps softly back into the snow until the patch is untouched again; a pat brings a slumping one back into shape, and
carrying on with an unfinished one gives it its full time again. Everyone who helped build it is paid 3 coins, once a
UTC day (the finisher at once; a helper's screen asks when it hears it's finished, and the server checks they helped).
It belongs here because the snow is the world's material, and everything made of it fills back in.
- Spec: `dh_life.snowmen` (`spots`, `reach`, `idle_s`, `stand_s`, `fade_s`, `gap_s`, `coins`, `roll_s`, `help_near`,
  the sprites, `verbs`, `labels`, `lore`, `lines`, `toppers`, `topper_lines`).
- Pure: `DhSnowman` (`scripts/world/dh_snowman.gd`) with its twin `Server.Worlds.DhSnowman`, held to the same vectors.
- Server: the hook's `snowman` / `snowman_paid` (pushes `snowmen` on join, `snowman` to everyone, `snowman_paid`,
  `snowman_refused`). The snowmen are kept in `Server.Lamps`' warm-until table, so a server restart melts them all.
- Art: `snowman` (six frames: the patch, a snowball, a big one, two, three, the finished snowman with stone
  eyes, a cone nose, birch-twig arms and a scarf), `snowman_toppers`, and `items/dh_snowball.png` (the Use
  button's picture).

![Skating hand in hand on the swept round](shots/drifthallow/dh_skating.png)

**Skating.** Somebody sweeps a round of Glasswater clear every night (nobody has seen who; their birch broom is stuck in
the snow by the shore). On the swept ice your feet glide: slow to get going, slow to stop, and your stride slows to a
push and a coast. The blades cut thin pale lines that fade over a couple of minutes; you leave no footprints on the ice.
A sharp turn at speed is a wobble, arms out, and you stay up ("Nobody saw. Your companion saw."); a hard turn straight
back is a stop in a spray of ice. Skate close to a friend for a second and you take hands: a short line between you,
"You and Name skate hand in hand", and a gentle pull keeps your speeds together (each screen pulls its own skater, so it
holds on both). Your companion comes too, its own shape's way: a fox or a wolf runs out ahead, skids and comes back for
more; a rabbit slides on its belly; a bird skims beside you; a cat puts one paw on the ice, takes it back and sits at the
edge to watch you. On a clear-ice day all of Glasswater is for skating. All on your own screen; nothing is sent.
- Spec: `dh_life.skate` (`rink`, `lake_inset`, `rink_alpha`, `glide`, `mark_life`, `mark_step`, `pair`, `wobble`,
  `companion`, `broom`, `lines`).
- Pure: `DhSkate` (`scripts/world/dh_skate.gd`: on the ice, wobble, pair, the pull, each shape's way, where it dashes).
- Drawing: the round is the clear-ice quad over one circle (`make_rink`), with a bank of swept snow round it
  (`RinkRim`, drawn once); `BladeLines` redraws at 4 fps while there are any. Shared code: `PlayerView.glide` (speed,
  acceleration and stride rate on slippery ground) and `GlowTrail.skip` (where no print is left).

![Fishing through the ice, a friend at the next hole](shots/drifthallow/dh_icefish.png)

**Ice fishing.** Four holes are cut through Glasswater's ice, each with a little stool on its west side. Sit on one
with the rod in hand and Use says Cast; the rest is the game's own fishing (the line, the bite, the timing ring), with
your companion settled beside you staring into the hole. Here you can only fish at the holes (the frozen lake is not
water to cast into), and what bites is the lake's own: the **glass char** (1065, pale as ice, sells for 4) and, rarely,
the **starfin** (1066, deep blue and freckled with lights, a rare fish for your tank), with some of the usual small
fish and odds and ends. Each of the lake's own gets its own word as it comes up.
- Spec: `fishing` (`holes`, `hole_radius`, `reach`, `keep`, `catches` with `weight` and `ring`), read by the shared
  `FishingWater` (only the holes are water) and `Server.Fishing` (`catches_for/1`, `at_hole?/2`); `dh_life.ice_fishing`
  (`seat_prefix`, `lines`); the stools are `seats` (`dh_hole_stool_*`). Every other world's fishing is unchanged.

**Choices to revisit.** All of Drifthallow's ponds are now walkable ice (`collision.pond_blocks: false`), so you can
walk out to the holes and the round; the round's place and size, and that it's there every day; the snowmen's times
(10 and 25 minutes, 4 to slump) and that they melt on a server restart; that the topper is the finisher's companion's;
3 coins a day for helping; the char's and starfin's odds and prices; and no new sounds yet (the snow and ice are quiet).

**Cost.** One 0.25 s timer for the angels, clear ice and the walked line; per frame only the fresh trail's guide while
you're within 900 px of it, the crack while the ice sings, a few seconds of play, and the view while you look back. The
marks redraw at 4 fps (every frame only while one is being made). The clear ice is one quad, hidden away from the lake.

**Tests.**
- `tests/test_dh_snow.gd`: today's line (vectors shared with the server), clear-ice days, the song's schedule, marks
  filling in, play kinds, rows of angels, the walked line and looking back.
- `tests/smoke_drifthallow_living.gd`: the director by name, the items' pictures, no kit fire or bed, the five places to
  lie; today's line, a cat only snuffling, a fox leading to the end with prints, Take and the server's yes; an angel
  pressed and the companion's shape on getting up, filled in later; a fox's dive; the ice singing and the companion
  listening; clear ice near the lake only; looking back and coming home. `smoke_drifthallow` (the secret) is unchanged.
- `server/test/drifthallow_living_test.exs`: the seed's items, seats and trails, no kit fire/bed/find, today's line held
  to the client's vectors, and the channel paying today's find once (not another night's, not from afar).
- `tests/test_dh_snowman.gd`: a snowman's life, slump and what a touch does (vectors shared with the server), what's
  drawn and the topper; skating ice, wobbles, holding hands and each shape's way.
- The living smoke also covers: rolling a snowball after a moment, everyone seeing it, a friend finishing it with fox
  ears and our asking for our share, slumping and the pat, gone again; gliding on the round, blade lines, no prints on
  the ice, a wobble and a stop, holding a friend's hand, walking again off the ice, the whole lake on a clear day; fishing
  only at the holes, a quiet stool, Use casting from it, the starfin's word. `smoke_fishing` is unchanged.
- The server test also covers: the new items and the stools, the snowman vectors, building one by two on the channel
  (away, too soon, steps, the topper, paid once, standing, not yours), and ice fishing's catches and holes.
- To look at it: `tests/shot_drifthallow.gd -- <dir> angels tracks find play song clear lookback snowmen skating
  icefish`.
