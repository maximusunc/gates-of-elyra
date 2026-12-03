# Lingerlong: living there

Lingerlong's secret is the arch in the pool that shows an evening, and the table laid for two on the other side.
Lingerlong was built as the place to meet, everyone ran late, and so it waited. It was already the hangout world, with
benches, loungers and the wishing fountain. These pieces grow out of those things and that story, instead of adding
Dozewood's set-up in pastel: there is no gathering fire, no chimes, no lamps to light, no garden bed and nothing to
pick up. The one world-kit piece (`docs/world-kit.md`) is the daily finds. Everything else is Lingerlong's own, in its
world director (`scripts/presentation/mechanics/worlds/lingerlong.gd`) over the pure `LingerAlmanac`
(`scripts/world`, tested by `test_linger_almanac`). Layout, words and numbers are in `tools/gen_lingerlong_world.py`
(its "LIVING THERE" section). The art is in `gates-of-elyra/tools/softart/lingerlong.py`, baked by
`gen_lingerlong.py life`. Shots are in `shots/lingerlong/`.

**The fountain rises for company.** Fourteen places on the benches ring the wishing fountain. Sit there and the jets
stand a little taller. Every friend who sits down round it with you raises them more: a full ring makes the plume
stand far above the basin, and it settles slowly after people go. A coin tossed in still makes its own swell on top.
Nothing is sent: the director counts who is drawn seated on the ring (you, and friends by where they sit), eases that
into "company" and keeps the jets at `LingerAlmanac.swell_for(company)`. The first time you sit there a line says what
it does, and the first time somebody sits with you another one says so.
- Spec: `lingerlong.fountain` (`seat_prefix` `fountain_bench_`, `per_sitter` 0.25, `rise` 5 s, `fall` 50 s, `swell`).
- Pure: `LingerAlmanac.company_for`, `ease_company`, `swell_for`.

**Waving back.** While you sit anywhere you can wave or yawn. If somebody in the plaza waves within a few seconds of
your wave, in either order, that's waving back. A line says so ("Somebody waved back.") and your companion looks
toward whoever it was. It works across the whole plaza, from a bench by the fountain to a lounger by the pool. It
uses the gestures the server already relays (`gestured`), so nothing new is sent, and it says so at most once every
20 seconds.
- Spec: `hangout.gestures` (`wave`, `yawn`), `lingerlong.wave` (`window` 8 s, `gap` 20 s, `lines`).
- Pure: `LingerAlmanac.waved_back`.

**The saved seat.** Every UTC day one seat in the plaza has been saved: a little folded card on it, RESERVED, "for
whoever gets here next. Take all the time you like." It might be a fountain bench or a lounger by the pool (19
places). It shows only when you and your companion are both close by, and your companion hops up and noses at it.
Take it for 3 coins and "Saved you a seat." It's the same seat for everyone, once a day each.
- Spec: `hangout.daily_finds` `ll_saved_seat` (`show: together`, a `shuffle` rule).
- Server: `Server.DailyFinds`. Art: `ll_reserved.png`, `items/ll_reserved.png`.

**Somebody's birthday.** About one UTC day in eight, never announced, it's somebody's birthday. Nobody knows whose.
Bunting is strung across the promenade and balloons in five pastels are tied at the fountain benches, swaying on
their strings. On a little table by the plaque there's a cake with one candle, and a slice set out on a plate. "The
plaza celebrates anyway, in case it's yours." Your companion is beside itself: it has decided the party is for it,
and now and then it looks up at the nearest balloon. Take the slice for 4 coins and a slice of cake (item 1202, a
`food`). The day comes from the cake find's own rule (`DayClock.occasional`, which has a server twin), so everyone sees
the same party.
- Spec: `hangout.daily_finds` `ll_birthday_cake` (rule `occasional` every 8, salt 120), and `lingerlong.birthday`
  (table, balloons, tints, bunting, lines).
- Pure: `LingerAlmanac.is_birthday`, `LingerAlmanac.bunting`.
- Art: `ll_cake_table@2x.png`, `ll_balloon@2x.png` (white, tinted, swaying in `assets/ll_balloon.gdshader`),
  `ll_cake_slice.png`, `items/ll_cake_slice.png`.

**Letting the afternoon go.** In Lingerlong it is always the same late afternoon. Sit on the pool's edge with your
feet in the ankle-deep water for a few seconds, and on your screen only the plaza lets the evening come. The sky goes
rose and violet, the sun reddens and sinks to the horizon, the first stars come out, and the view drifts out over
the water toward the edge of everything. Your companion leans against you and watches. Get up and the evening holds a
little while, then the afternoon comes back ("It waited for you."). Nothing is sent: friends just see you sitting by
the pool. It's the same evening the secret arch shows, so it's a small taste of it. The timing is the shared
`DeepNight`, fed "sat at the pool's edge" instead of "in a hammock". The ground holds the evening through
`PlazaGround.hold_evening` and the camera holds the view through `CameraRig.hold_view`.
- Spec: `lingerlong.sunset` (`seats` `pool_edge_1..6`, timings, `look`, `zoom`, `lines`).
- Pure: `LingerAlmanac.ease_view`, `LingerAlmanac.view_at`.

Tests: `test_linger_almanac`, `smoke_lingerlong_living` and `server/test/lingerlong_living_test.exs`. The world's own
`smoke_lingerlong`, `smoke_lingerlong_secret` and `smoke_hangout` still pass. To look at it, run
`tests/shot_lingerlong.gd -- <dir> fountain saved birthday sunset`.
