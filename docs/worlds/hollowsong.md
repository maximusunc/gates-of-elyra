# Hollowsong: living in the canyon

Hollowsong's secret is the cave that answers a howl wrong. These pieces make the canyon somewhere to come back to
after that. One idea runs through all of them: **in Hollowsong every sound comes back.** Most of the pieces are the
world kit (`docs/world-kit.md`) switched on from the spec and given the canyon's own words. The rest live in the
world's director, `mechanics/worlds/hollowsong.gd`, over the pure `HsCanyon` (`scripts/world`, tested). Nothing new
is sent over the network: every screen works its pieces out from what everyone already shares (the harps' state, the
relayed hums and howls, the clock). Layout, words and numbers are in `tools/gen_hollowsong_world.py` ("LIVING IN THE
CANYON"). The art is in `gates-of-elyra/tools/gritart/` (chalk pastel on sandpaper), baked by `gen_hollowsong_grit.py`; the sounds by
`gen_hollowsong_sounds.py`. Shots are in `shots/hollowsong/`.

There is no fire to sit round, no chimes and no garden bed here, on purpose: the owner doesn't want worlds that read
as Dozewood's set-up re-skinned. The one kit piece that is recognisably Dozewood's (the lamps) became the wind-harps,
which only make sense in a canyon of echoes.

**The Answering Wall.** In the Choir, north of the middle of the canyon, six flat sandstone ledges sit in a shallow
arc facing the tallest cliff face, like seats facing a stage that is a wall. There is nothing in the middle: the wall
is the thing. While you sit you can wave, yawn or hum, and the hum is a low note in E minor pentatonic (the key of the
canyon's music). Every hum, yours or a friend's, comes back off the canyon walls as soft gold ripples: the howl's own
`EchoField`, with a shorter reach. When two or more people hum within three seconds of each other, the wall gives
their voices back *together*: a moment later their notes sound as one chord, the face ripples, and your companion
looks up at it. Once per breath, so a round of humming makes one answer. Swifts wheel along the top of the same wall.
There are two more places to sit by the old fire ring at the landing.
- Spec: `seats` (`hs_choir_ledge_*`, all facing the wall), `sit_lines`, `hangout.gestures`, `hangout.hum`,
  `hs.echo` (`near`, `path`, `bond`) and `hs.wall` (`seat_prefix`, `face`, `reach`, `window`, `delay`, `lines`).
- Pure: `HsCanyon.together`. Art: `prop_hs_ledge`, `assets/audio/hs_hum_*.ogg`.

**The wind-harps.** Seven wooden frames strung with gut stand about the canyon, west to east. They are the kit's
lamps: tap one, examine it, or press Use beside it ("Pluck"), and it sings for everyone in the world for eight minutes
(`Server.Lamps`). When one wakes, its note plays where it stands (each harp a different note), its strings shimmer
while it sings, and the walls send it back. When all seven are singing at once, every screen works it out from the
same shared lamp state and the canyon sings: a chord, one line of words, the walls ringing, and your companion lifts
its head and sings along. It's quicker with friends, each waking the harps nearest them. Out walking, your companion now and then notices a quiet harp and goes to look.
- Spec: `hangout.lamps` (type `hs_harp`, `warm_seconds` 480, verb "Pluck"), and `hs.harps` (`sounds`, `volume_db`, `max_distance`, `lines`).
- Pure: `HsCanyon.all_singing`. Art: `prop_hs_harp`, `assets/audio/hs_harp_*.ogg`.

**Gathering.** Three things lie about to be picked up, each back for everyone after a while: flat red stones along
the dry riverbed (item 1160, 5 minutes), canyon wrens' feathers under the junipers (1161, 6 minutes) and sprigs of
sage (1162, 4 minutes). Each sells to the fishmonger for a coin. Nothing in the canyon uses them yet (a cairn people
add to was the idea; it needs a new mechanic, so it waits for the owner).
- Spec: `items`, `pickups` (with `regrow_seconds`). Server: `Server.Harvest`. Art: item icons in
  `assets/sprites/items/hs_*.png`.

**What the canyon kept.** Each UTC day the canyon keeps a song-pebble (a pale pebble with a hole worn through it) at
one of eight places round the walls, the same place for everyone (the kit's daily finds). It stays hidden until you
are close. Call out within hearing of it (a howl, a hum, a harp waking) and a small bright answer comes back *from the
ground* where it lies, a beat later than the walls; your companion turns to look, and a line names the way ("away to
the north-east"). Walk there and Use says "Take": 3 coins and the song-pebble (item 1163, a trinket that sells for 2),
once a day.
- Spec: `hangout.daily_finds` (`hs_kept`, `show` "near") and `hs.kept` (`hear`, `speed`, `lines`).
- Pure: `HsCanyon.kept_answer`, `HsCanyon.compass`. Server: `Server.DailyFinds`. Art: `grit/kept_pebble@3x.png`.

**The Long Echo.** About one UTC day in five, never announced, the canyon is slow: everything comes back twice, the
second time fainter and later. The first time you notice, a quiet line says so. The calendar is
`DayClock.occasional`, the same on every screen.
- Spec: `hs.long_echo` (`rule`, `delay`, `lines`). Pure: `HsCanyon.long_echo`.

**The sunset slabs.** Three flat slabs of warm rock lie in the north-west, facing the sunset. Lie back on one for a
few seconds and *your* dusk comes down: the sky goes violet, only on your screen (Deep Night's timing, fed by the
slabs). Then the canyon starts giving you back your day: the voices it heard while you were here (your hums, the
harps that woke, a friend's howl), one at a time, each a faint ripple from where it was made, a harp's note if it was
a harp. When it has given those back it moves on to older voices from before you came. Your companion's ears follow
each one. Get up and the dusk holds a little, then the canyon is gold again.
- Spec: `seats` (`hs_sunset_slab_*`, pose "lie"), `hangout.deep_night`, and `hs.recall` (`at_level`, `every`,
  `keep`, `old_voices`, `lines`).
- Pure: `HsCanyon.remember`, `HsCanyon.recall`. Art: `prop_hs_slab`.

**Swifts.** Three small flocks of swifts wheel over the tallest cliffs. Where each bird is, is a pure function of the
shared clock, so everyone sees the same flock in the same place. They are drawn at about 15 frames a second, and only
while a flock is near the view.
- Spec: `hs.swifts`. Pure: `HsCanyon.swift_at`.

**Cost.** The director runs one timer a frame and looks at things every quarter second. Each sound is one
`EchoField` pass over the walls, on the event. The harp strings and the swifts redraw at about 15 fps, and only while
something of theirs is on screen.

**Tests.**
- `tests/test_hs_canyon.gd`: the Long Echo's calendar, the kept answer, the chord, the wall's voices together, the
  voices given back, the swifts and the compass.
- `tests/smoke_hollowsong_living.gd`: every piece is up, no fire and no bed, the ledges face the wall, a hum comes
  back and is remembered, two voices close together come back as one (once per window, and not from far off), a harp
  shimmers and is heard, all seven make one chord, the kept pebble answers a call with the way named, a Long Echo
  comes back twice, and the slabs give back a voice. The secret is still the echo cave.
- `server/test/hollowsong_living_test.exs`: the committed seed's items, harps, ledges and find (and no fire, chimes or
  bed), then the channel picking up a stone, plucking a harp and taking today's song-pebble.
- To look at it: `tests/shot_hollowsong.gd -- <dir> landing arch howl wrong cave bend choir harps kept dusk
  swifts gather` (also `flats slabs stair pools`).

