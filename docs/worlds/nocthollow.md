# Living in Nocthollow

Nocthollow was a place to look at: a glowing night planet with no goal but its secret (stand still by the Mere).
These pieces make it somewhere to live in and come back to. They are built from the world kit
(`docs/world-kit.md`) and what the game already does, with no new mechanic, in the planet's own character: a star
fell here once, and everything still glows with it. Layout, words and numbers are in `tools/gen_nocthollow_world.py`
(it writes `server/priv/world_seeds/nocthollow.json` and the test fixture). The art is in
`gates-of-elyra/tools/gen_nocthollow.py` over `tools/pixelart/nocthollow.py`. The sounds were made with
`gen_chimes.py --prefix nh` in E-flat lydian. Screenshots are in `docs/worlds/shots/nocthollow/`.

**The Starfall circle.** The Starfall used to be just a landmark. It is now a little fallen star still burning in its
crater just north of where you arrive, with six moss tuffets round it. Sit on one and the star burns brighter, a little
more for every person sitting there, then slowly settles after you all go. Sitting opens the wave / yawn / hum gesture
row, and the hum plays one of three soft Eb notes. Your companion settles beside you. Spec: `hangout.fire` (the
`nh_starfall` prop, seats `nh_star_seat_0..5`, a pale-gold `look` with no smoke) and `hangout.gestures` / `hangout.hum`,
with `sit_lines` for sitting anywhere else. Art: `prop_nh_starfall`, `prop_nh_tuffet`. Tests:
`tests/smoke_nocthollow_living.gd`. Shot: `circle.png`.

**The singing crystals.** Five hanging crystal tubes stand west of the circle. Tap one, examine it, or Use beside it
("Ring") and it rings for everyone in the world. The notes are Eb lydian, the key of Nocthollow's music, so anything
played together sounds right. Spec: `hangout.chimes` (`nh_crystals`). Sounds: `assets/audio/nh_chime_0..4.ogg`.

**The waylights.** Twenty-four small glowing stalks stand along the veins of light, one every 300 px. Each rests dim.
Touch one (Use says "Wake") and its cap glows gold for everyone for ten minutes, lighting the way for whoever walks it
next, then eases back. Touching a warm one tops it up. Out walking, your companion now and then goes to look at a dim
one. Spec: `hangout.lamps` (type `nh_waylight`, verb "Wake"), with its `warm` light in the art block's `prop_lights`.
Server: `Server.Lamps`. Art: `prop_nh_waylight`. Tests: the smoke test and `server/test/nocthollow_test.exs`.
Shot: `waylights.png`.

**Gathering and the star-bed.** Things grow wild on the planet and are back for everyone four minutes after you take
them:
- starmoss in the landing, by the Mere and in Glowcap Wood;
- glowspores in the fen;
- crystal slivers on the steppe and the Rise.

All three are real items (1260-1262, sold to the fishmonger for a coin). The star-bed is east of the circle: nine
spots in a ring of moonstones, in soil still warm from the star. Plant any two gathered things as a seed. A sprout
shows for everyone at once and opens after an hour into one of five night-blooms (starbell, glass orchid, moonwhorl,
lantern-pod, skyfoam), each with its own glow. It stays open for most of a day, with a little moonstone tag carrying
the planter's name. One seed each a UTC day. Spec: `items`, `pickups` and
`hangout.garden` (`nh_starbed`, its atlas `assets/sprites/nh_starbed.png`). Server: `Server.Harvest`,
`Server.GardenBed`. Tests: the smoke test and the server test. Shots: `gather.png`, `bed_open.png`.

**Today's star-mote, and the Mere's bright nights.** The planet catches one star-mote a day, at one of ten places
round the world. It is the same place for everyone, and a new one each UTC day. Your companion notices it as you come
near. Take it for 3 coins and a pinch of stardust (item 1263), once a day.

About one night in six, never announced, the Mere is bright: every lily-light on the water opens wide and blazes. The
first time you come near the water on such a night you get one quiet line, and your companion turns to look. Only on a
bright night, a mere-drop (4 coins and item 1264) waits on the shore, shown only while you're there with your
companion. The two come together because the director's bright night and the daily find read the same DayClock rule.

Spec: `hangout.daily_finds` (`star_mote`, `mere_drop`) and `nh.bright`. Server: `Server.DailyFinds`. Pure: `NhSky.bright`
(`scripts/world/nh_sky.gd`). Client: `scripts/presentation/mechanics/worlds/nocthollow.gd`. Tests: `tests/test_nh_sky.gd`,
the smoke test, and the server test. Shots: `mote.png`, `bright.png`.

**Lying back on the Rise.** Three moss beds lie on the Rise in the north-east. Lie on one and your own sky comes down
close over a few seconds: the light deepens, every waylight glows at least half lit, and the motes thicken. Nothing is
sent: friends just see you lying there. While the sky is close, a star falls now and then. The first one each visit
falls toward where today's star-mote landed and says which way ("away to the south-east"). Your companion's eyes
follow every one. Get up and the far night lingers a little, then eases back. Spec: `seats` (`nh_rise_bed_0..2`, pose
"lie"), `hangout.deep_night` and `nh.stars`. Pure: `NhSky.compass`, `NhSky.streak`. Client: the director's
`FallingStar`. Tests: `test_nh_sky`, the smoke test. Shot: `far_night.png`.

**Companions brushing the blooms.** Your companion, and every friend's near you, lights the lumen-blooms it trots
past, each bloom resting a while before it lights again. The light comes from the touch-flare the blooms already
had. It is worked out the same way on every screen from where the companions are drawn, so nothing is sent. Spec:
`nh.brush`. Pure: `NhBrush` (`scripts/world/nh_brush.gd`, a 64 px grid, so a few cell reads per companion every 0.3 s).
Tests: `test_nh_sky`, the smoke test.

**Benches.** There are also plain moss benches at the landing, the Mere and the Rise (`nh_landing_bench`,
`nh_mere_bench`, `nh_rise_bench`). The Mere's bench is beside the stillness secret, so you can sit and wait there.

Look at it all with `tests/shot_nocthollow.gd` (stages: circle, circle_empty, bed, bed_open, waylights, mote, bright,
far_night, gather).
