# Hollowsong: living in the canyon

Hollowsong's secret is the cave that answers a howl wrong. These pieces make the canyon somewhere to come back to
after that. One idea runs through all of them: **in Hollowsong every sound comes back.** Most of the pieces are the
world kit (`docs/world-kit.md`) switched on from the spec and given the canyon's own words. The rest live in the
world's director, `mechanics/worlds/hollowsong.gd`, over the pure `HsCanyon` (`scripts/world`, tested). Nothing new
is sent over the network: every screen works its pieces out from what everyone already shares (the harps' state, the
relayed hums and howls, the clock). Layout, words and numbers are in `tools/gen_hollowsong_world.py` ("LIVING IN THE
CANYON"). The art is in `gates-of-elyra/tools/pixelart/hollowsong.py`, baked by `gen_hollowsong.py`; the sounds by
`gen_hollowsong_sounds.py`. Shots are in `shots/hollowsong/`.

**The Choir and the Sounding Stone.** North of the middle of the canyon, under the tallest cliffs, a hollow stone bowl
sits in a ring of six rock ledges. It is the kit's fire with no flames and no smoke: only a light in the bowl that
glows warmer the more people sit round it, and slowly fades after they go. While you sit you can wave, yawn or hum,
and the hum is a low note in E minor pentatonic (the key of the canyon's music). Every hum on the ledges, yours or a
friend's, comes back off the canyon walls as soft gold ripples: the howl's own `EchoField`, with a shorter reach.
There are two more places to sit by the old fire ring at the landing.
- Spec: `hangout.fire` (`hs_sounding_stone`, seat prefix `hs_choir_ledge_`, a `look` with no flames or smoke),
  `seats`, `sit_lines`, `hangout.gestures`, `hangout.hum`, and `hs.echo` (`near`, `path`, `bond`).
- Art: `prop_hs_sounding_stone`, `prop_hs_ledge`, `assets/audio/hs_hum_*.ogg`.

**The wind-harps.** Seven wooden frames strung with gut stand about the canyon, west to east. They are the kit's
lamps: tap one, examine it, or press Use beside it ("Pluck"), and it sings for everyone in the world for eight minutes
(`Server.Lamps`). When one wakes, its note plays where it stands (each harp a different note), its strings shimmer
while it sings, and the walls send it back. When all seven are singing at once, every screen works it out from the
same shared lamp state and the canyon sings: a chord, one line of words, the walls ringing, and your companion lifts
its head and sings along. It's quicker with friends, each waking the harps nearest them. Out walking, your companion now and then notices a quiet harp and goes to look.
- Spec: `hangout.lamps` (type `hs_harp`, `warm_seconds` 480, verb "Pluck"), the art block's `prop_lights.hs_harp`
  (with its `warm` pool), and `hs.harps` (`sounds`, `volume_db`, `max_distance`, `lines`).
- Pure: `HsCanyon.all_singing`. Art: `prop_hs_harp`, `assets/audio/hs_harp_*.ogg`.

**Gathering and the cairn field.** Three things lie about to be picked up, each back for everyone after a while:
flat red stones along the dry riverbed (item 1160, 5 minutes), canyon wrens' feathers under the junipers (1161, 6
minutes) and sprigs of sage (1162, 4 minutes). Each sells to the fishmonger for a coin. In the west, on a sandy shelf
ringed with stones, is the cairn field: the kit's shared bed with nine places. By a free one with two things from the
canyon, Use says "Stack" (the bed names its own verb and icon now, a small shared change). The server takes them and
a little cairn starts at once for everyone. An hour later it is finished as one of five: a feather cairn, a painted
cairn, a balancing cairn, a bell cairn or a sage cairn. It stands most of a day, tumbles, and frees the place. Each
carries the name of whoever stacked it. Your companion sniffs a cairn that was finished lately.
- Spec: `items`, `pickups` (with `regrow_seconds`), `hangout.garden` (`hs_cairn_field`, `verb` "Stack", atlas
  `hs_cairns.png`).
- Server: `Server.Harvest`, `Server.Garden`. Art: `prop_hs_cairn_field`, `hs_cairns.png`, item icons in
  `assets/sprites/items/hs_*.png`.

**What the canyon kept.** Each UTC day the canyon keeps a song-pebble (a pale pebble with a hole worn through it) at
one of eight places round the walls, the same place for everyone (the kit's daily finds). It stays hidden until you
are close. Call out within hearing of it (a howl, a hum, a harp waking) and a small bright answer comes back *from the
ground* where it lies, a beat later than the walls; your companion turns to look, and a line names the way ("away to
the north-east"). Walk there and Use says "Take": 3 coins and the song-pebble (item 1163, a trinket that sells for 2),
once a day.
- Spec: `hangout.daily_finds` (`hs_kept`, `show` "near") and `hs.kept` (`hear`, `speed`, `lines`).
- Pure: `HsCanyon.kept_answer`, `HsCanyon.compass`. Server: `Server.DailyFinds`. Art: `hs_kept_pebble.png`.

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
- `tests/test_hs_canyon.gd`: the Long Echo's calendar, the kept answer, the chord, the voices given back, the swifts
  and the compass.
- `tests/smoke_hollowsong_living.gd`: every piece is up, the stone warms with someone sat by it, a hum comes back and
  is remembered, a harp shimmers and is heard, all seven make one chord, Use says "Stack", the kept pebble answers a
  call with the way named, a Long Echo comes back twice, and the slabs give back a voice. The secret is still the echo
  cave.
- `server/test/hollowsong_living_test.exs`: the committed seed's items, harps, cairn field and find, then the channel
  picking up a stone, plucking a harp, stacking a cairn and taking today's song-pebble.
- To look at it: `tests/shot_hollowsong.gd -- <dir> choir harps cairns cairns_open kept dusk swifts gather`.
