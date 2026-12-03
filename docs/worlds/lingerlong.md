# Lingerlong: living there

Lingerlong's secret is the arch in the pool that shows an evening, and the table laid for two on the other side.
Lingerlong was already the hangout world: benches, loungers and the wishing fountain. These pieces build on those
rather than adding new ones beside them, so the plaza feels like somewhere people have been expecting you. Most of
them are the world kit (`docs/world-kit.md`) switched on from the spec. Three are Lingerlong's own, in its world
director (`scripts/presentation/mechanics/worlds/lingerlong.gd`) over the pure `LingerAlmanac` (`scripts/world`,
tested by `test_linger_almanac`). Layout, words and numbers are in `tools/gen_lingerlong_world.py` (its "LIVING THERE"
section). The art is in `gates-of-elyra/tools/softart/lingerlong.py`, baked by `gen_lingerlong.py life`. Shots are
in `shots/lingerlong/`.

**The fountain lights up for company.** The fountain benches are the plaza's gathering place, with fourteen places
in a ring round the wishing fountain. Sit there and a soft gold glow comes up on the marble round the basin. It gets
brighter the more people sit round it and fades slowly after they go, and the jets stand taller with it, so friends
sitting together make the fountain rise. A coin tossed in still makes its own swell on top. No new message is sent:
the kit's gathering fire counts who is drawn seated, and here it is only a pool of light on the floor (no flames, no
smoke, `embers` 0). The director moves that glow onto the flat layer and keeps the jets at
`LingerAlmanac.swell_for(warmth)`. While you sit you can wave, yawn or hum (a low D major hum,
`gen_chimes.py --prefix ll --notes none --hums 50,54,57`).
- Spec: `hangout.fire` (`ll_fountain_glow`, seat prefix `fountain_bench_`, a glow-only `look`), `hangout.gestures`,
  `hangout.hum`, and `lingerlong.fountain.swell`.
- Art: `assets/audio/ll_hum_*.ogg`.

**Waving back.** If somebody in the plaza waves within a few seconds of your wave, in either order, that's waving
back. A line says so ("Somebody waved back.") and your companion looks toward whoever it was. It works across the
whole plaza, so a wave from the fountain to someone on a lounger by the pool gets an answer. It uses the gestures the
server already relays (`gestured`), so nothing new is sent. At most one line every 20 seconds.
- Spec: `lingerlong.wave` (`window` 8 s, `gap` 20 s, `lines`). Pure: `LingerAlmanac.waved_back`.

**The prisms.** Eleven prisms of cut glass stand on brass stands round the edges of things: along the court's north
edge facing the pool, by the Gallery of Nobodies and at the south gate. Each is rose, mint, lilac or gold. They rest
with a faint glint. Turn one (tap it, examine it, or Use beside it: "Turn") and it throws a pool of its colour across
the marble for everyone in the world for ten minutes, then eases back. Touching a turned one keeps it going longer.
Someone across the plaza can see that you're here. Your companion now and then notices one that hasn't been turned
and goes to look.
- Spec: `hangout.lamps` (types `ll_prism_rose/mint/lilac/gold`, `warm_seconds` 600, verb "Turn"), and the art
  block's `prop_lights` per prism (a glint at rest, a coloured `warm` pool).
- Server: `Server.Lamps`. Art: `ll_prism_<colour>_{base,gloss}@2x.png`, `items/ll_prism.png`.

**Blossoms and the Nobodies' vases.** Frangipani blossoms lie fallen under the palms (item 1200, back for everyone
after 5 minutes) and sprigs of jasmine grow by the planters (1201, 6 minutes). Each sells to the fishmonger for a
coin. In the Gallery of Nobodies every bust has an empty vase at its feet, eight in all. By an empty one with two
blossoms or sprigs, Use says "Plant": the server takes them and, an hour later, the vase is full of one of five
flowers for everyone: peonies, sweet peas, ranunculus, a hydrangea or freesias. Until then it fills up a little at a
time, the same way the Night Garden's flowers grow. It stays full most of a day, wilts, and is empty again. Each vase
has the name of whoever filled it. The Nobodies were sculpted for people who never came; now somebody brings them flowers.
- Spec: `items`, `pickups` (with `regrow_seconds`), `hangout.garden` (`ll_nobody_vases`, `seed_items` the two,
  `kinds` the five, the vase atlas `ll_vase_flowers.png`, framed to sit in each vase's mouth).
- Server: `Server.Harvest`, `Server.Garden`. Art: `ll_vase_{base,tint,gloss}@2x.png`, `items/ll_frangipani.png`,
  `items/ll_jasmine.png`.

**The saved seat.** Every UTC day one seat in the plaza has been saved: a little folded card on it, RESERVED, "for
whoever gets here next". It might be a fountain bench or one of the loungers by the pool (19 places), and it shows
only when you and your companion are both close by. Your companion hops up and noses at it. Take it for 3 coins and
"Saved you a seat." It's the same seat for everyone, once a day each.
- Spec: `hangout.daily_finds` `ll_saved_seat` (`show: together`, a `shuffle` rule). Server: `Server.DailyFinds`.
- Art: `ll_reserved.png`.

**Somebody's birthday.** About one UTC day in eight, never announced, it's somebody's birthday. Nobody knows whose.
Bunting is strung across the promenade, balloons in five pastels are tied at the fountain benches and sway on their
strings, and on a little table by the plaque there's a cake with one candle and a slice set out on a plate. "The
plaza celebrates anyway, in case it's yours." Your companion is beside itself: it has decided the party is for it,
and now and then looks up at the nearest balloon. Take the slice for 4 coins and a slice of cake (item 1202, a
`food`). The day comes from the cake find's own rule (`DayClock.occasional`, the server's twin), so everyone sees the
same party.
- Spec: `hangout.daily_finds` `ll_birthday_cake` (rule `occasional` every 8, salt 120), `lingerlong.birthday`
  (table, balloons, tints, bunting, lines). Pure: `LingerAlmanac.is_birthday`, `LingerAlmanac.bunting`.
- Art: `ll_cake_table@2x.png`, `ll_balloon@2x.png` (white, tinted, swaying in `assets/ll_balloon.gdshader`),
  `ll_cake_slice.png`, `items/ll_cake_slice.png`.

**Letting the afternoon go.** It is always the same late afternoon in Lingerlong. Sit on the pool's edge with your
feet in the water for a few seconds and, on your screen only, the plaza lets the evening come: the sky goes rose and
violet, the sun reddens and sinks toward the horizon, the first stars come out, and the view drifts out over the
water toward the edge of everything. Your companion leans against you and watches. Get up and the evening holds a
little while, then the afternoon comes back ("It waited for you."). Nothing is sent: friends just see you sitting by
the pool. It's the same evening the secret arch shows, so it's a small taste of it. The timing is the shared
`DeepNight`, fed "sat at the pool's edge" instead of "in a hammock". The ground holds the evening through
`PlazaGround.hold_evening` and the camera through `CameraRig.hold_view`.
- Spec: `lingerlong.sunset` (`seats` `pool_edge_1..6`, timings, `look`, `zoom`, `lines`). Pure:
  `LingerAlmanac.ease_view`, `LingerAlmanac.view_at`.

Tests: `test_linger_almanac`, `smoke_lingerlong_living`, `server/test/lingerlong_living_test.exs`; the world's own
`smoke_lingerlong`, `smoke_lingerlong_secret` and `smoke_hangout` still pass. Look with
`tests/shot_lingerlong.gd -- <dir> fountain prisms vases vases_open saved birthday pickups sunset`.
