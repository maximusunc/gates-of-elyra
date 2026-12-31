# Living in Nocthollow

Nocthollow was a place to look at: a glowing night planet with no goal but its secret (stand still by the Mere).
These pieces make it somewhere to live in and come back to. They grow from one idea that only this planet has:
**light is how everything here talks.** A star fell here once and everything still glows with it; touching a
glow-plant already made it flare for everyone in the world, your footsteps already left prints of light, and the
creatures already glowed and turned shy or friendly. Every piece below is composed from those, over small pure rules,
with no new mechanic. Layout, words and numbers are in `tools/gen_nocthollow_world.py` (it writes
`server/priv/world_seeds/nocthollow.json` and the test fixture; the director reads the spec's `nh` block). The world
was redrawn on 2026-12-30: how it looks, and the dark that goes with whoever walks, are in `docs/world-mediums-design.md` ("Nocthollow: always
aglow"), and its art is in `gates-of-elyra/tools/nightlight/`. The client is one director,
`scripts/presentation/mechanics/worlds/nocthollow.gd`; the server's part is `Server.Worlds.Nocthollow`. Screenshots
are in `docs/worlds/shots/nocthollow/`.

**The answering blooms.** Touch a lumen-bloom and the blooms round it answer: the flare runs outward a ring at a
time, each bloom lighting as the light reaches it (190 px, at 120 px a second). The planet relays every touch-flare
already, so every screen works the answer out for itself from that and nothing new is sent. Where answers from two
different places meet (two people touching blooms near each other, or you and your companion), the blooms where they
cross turn gold for a few seconds: a quiet "you're here, I'm here" without a word. The first answer of a visit gets
one line. The planet's creatures caught in an answer blink back at it. Spec: `nh.answer`. Pure: `NhRipples`
(`scripts/world/nh_ripples.gd`). The gold is the lumen-bloom's `warm` light (`GlowWood`). Shot: `answer.png`.
*Only here:* only Nocthollow's plants flare at a touch and have that flare relayed to everyone.

**Companions brushing the blooms.** Your companion, and every friend's near you, lights the lumen-blooms it trots
past (each rests a while before it lights again), and those answer a little way too, so you and your companion can
turn blooms gold together. Worked out the same on every screen from where the companions are drawn, so nothing is
sent. Spec: `nh.brush`. Pure: `NhBrush` (`scripts/world/nh_brush.gd`, a 64 px grid, a few cell reads per companion
every 0.3 s). *Only here:* the blooms are the planet's own touch-flare.

**Far lights.** The planet is big (4500 by 3500) and people are often far apart. When somebody touches a glow-plant
out of your sight, a small glint shows at the edge of your view, the way it lies, and your companion turns to look.
The first one a visit says "Somebody's light, away to the north-west. Touch one back, and they'll see yours." It
does nothing else: it's just someone being there. At most one every few seconds. Spec: `nh.far`. Pure:
`NhSky.edge_point`, `NhSky.compass`. Shot: `far.png`. *Only here:* the relayed flares carry across a whole planet at
night, where a light is the only thing you'd see.

**Starfall.** The planet's lore is a fallen star, and stars still fall. Every six minutes, on the shared clock, a
star crosses the sky on everyone's screen at the same moment and comes down at one of ten clearings (a fresh shuffle
every ten falls, so each has its turn), and lies glowing there for five minutes. Your companion watches it come down
and, if it's near, lights the blooms round it. Walk over and take it ("Take"): 3 coins and a pinch of stardust (item
1260), once a UTC day, checked by the server (it works out which star is lying itself, that it still is, with a few
seconds' grace, and that you're standing by it). On a bright night (below) the star comes down on the Mere's shore.
Where and when is a pure function of the clock (`NhSky.star_at`, with an Elixir twin
`Server.Worlds.Nocthollow.star_at/2` held to the same vectors), so nothing is broadcast. Spec: `nh.starfall`. Channel:
`w:star_gift` -> `star_gift_ok` / `star_gift_refused`. Art: `star_0` in the glow sheet, the stardust icon. Shot: `star.png`.
*Only here:* the Starfall is the planet's origin story, and its sky is the only one stars land from.

**Your way, remembered.** Stand still a while (9 s) and the prints you and your companion left this visit light up
again, running back from your feet the way you came, yours pale and your companion's in its own colour, then fade.
The first time a visit there's one line. On your screen only. Spec: `nh.remember`. Pure: `NhTrail`
(`scripts/world/nh_trail.gd`). Shot: `remember.png`. *Only here:* footprints of light, and a planet whose secret is
standing still.

**Bright nights on the Mere.** About one UTC day in six, never announced, the Mere is bright: every lily-light on the
water opens wide and blazes. The first time you come near the water on such a night you get one quiet line, and your
companion turns to look; the day's falling stars come down by its shore. Spec: `nh.bright` (a DayClock rule shared
with `nh.starfall.bright`). Pure: `NhSky.bright`. Shot: `bright.png`. *Only here:* the Mere is the glowing lake the
whole planet rings.

**Lanternsnails' shimmer.** Each lanternsnail leaves a slow ribbon of shimmer on the moss behind it that fades over
a quarter of a minute, so you can tell where one went and follow it. Drawn only near you, and redrawn only while it
shows. Spec: `nh.snails`. Shot: `snails.png`. *Only here:* the lanternsnail is one of the planet's own creatures.

**Benches.** Plain moss benches at the landing, the Mere and the Rise (`nh_landing_bench`, `nh_mere_bench`,
`nh_rise_bench`). The Mere's bench is beside the stillness secret, so you can sit and wait there.

Tests: `tests/test_nh_sky.gd` (the star vectors), `tests/test_nh_light.gd` (ripples, meetings, trails, brushing),
`tests/smoke_nocthollow_living.gd` (the director in a real world), `tests/smoke_nocthollow.gd` (the secret),
`server/test/nocthollow_test.exs` (the seed, the vectors, the channel). Look at it all with
`tests/shot_nocthollow.gd` (stages: answer, far, star_fall, star, remember, bright, snails).
