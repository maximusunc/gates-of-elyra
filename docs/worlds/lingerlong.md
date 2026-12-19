# Lingerlong: living there

**Redrawn as a lounge (2026-12).** The owner found the marble plaza "too clinical and drab as a place to hang out" and
asked for something like a bar: tables with chairs round them, a little darker, calm. Lingerlong is now a candlelit
LOUNGE floating in the sky at dusk, with a night terrace out of its back door. The story is unchanged (built as the
place to meet, everyone ran late, so it waited), only now it waits with the candles lit.
- **The lounge** (`lounge` floor, wood): wood floors and panelled walls, rugs, round tables with chairs, booths down
  the east wall, a long bar along the north-west with shelves of glowing bottles behind it, tall windows onto the
  dusk, sconces and floor lamps, and a small three-tier fountain in the middle ringed by settees. The light is a baked
  light map (`ll_lightmap.png`, from the generator) under a dark tint, with warm pools round every candle and lamp.
  The walls and the bar block with the spec's `fences`; their sprites have `kind_radius` 0 so they don't block twice
  (the back door is a 52 px gap the companion's route grid can use).
- **The porch** (south, where you arrive): lamps either side of the doors, the way home.
- **The night terrace** (`night_terrace` floor, `pavers`): out of the back door, laid in pale travertine pavers in a
  running bond with sanded joints, and a rounded coping where it meets the pool (the floor shader's `floor_style` 2,
  `paver_floor`). Loungers, a few little tables, string lights to posts at the water's edge, lamp posts. All the palms
  stand outside now: in the terrace's corners and on the decks by the pool (none in the lounge).
- **The pool** (2026-12, the owner's tweaks): stone **decks** run down either side of it (`pool_deck_w`, `pool_deck_e`),
  so the water has a coping all round but its far edge, and a low stone **parapet** (a floor's `parapet`: its width)
  runs along every edge of the terrace and the decks that meets the sky, with a fence along it (the plaza's own fence
  is outside it, at the slab's edge). Its north edge is an **infinity edge** (`pool.infinity: "north"`): the water
  runs to a crisp brim, holding more of the sky as it nears it, and beyond is only sky. It is waist deep past the
  steps (`pool.depth` 10 px of a person under the water, reached `pool.ramp` 56 px in from a stone edge; pure
  `PlazaRealm.wade_depth`), and everyone in it **wades**: `PlazaGround` eases each actor's `wade` on its
  `otherworld_actor` material (drawn faint and water-tinted below the waterline, with a bright line where the
  water meets them) and draws a ring round their legs on the water (`waders`). Visitors carry a faint candle-coloured glow
  (the actor_look's `aura`), and no circling motes: those are Nocthollow's alone now (`OtherworldLook`'s `motes` default to 0). A companion goes in a little less
  deep, and a bird on the wing not at all (`CompanionView.is_airborne`). Shots: `shots/lingerlong/pool/`.
  The six rim seats (`pool_edge_1..6`, on the south coping at x = ±720, ±560, ±120; two used to sit past the water's
  end, phantom seats with nothing there) each have a **folded towel** beside them (`pool_towel_*`, the `ll_towel` prop,
  `p_towel` in `tools/softart/lingerlong.py`: three folded layers, a terry weave, a hem, cream bands and a fringe).
- **The secret** works as before, but its doorway is now a **painting** in the north wall, just west of the back door
  (the owner's choice: the arch stood alone in the pool and looked out of place). It shows the terrace at a deep
  starry midnight with a table laid for two (`ll_painting_midnight@2x.png` under the gilt frame `ll_wall_painting@2x.png`,
  both from `lounge.py`). It is full length, standing on the floor like a door. Your companion trots up to it, sniffs,
  and walks in, and waits there small on the painted floor, looking back at you; walk in after it and you are both on
  the far terrace, where the table for two sits under the stars. On
  your own it's only paint. The way back is a painting too: the lounge at dusk, full length on a wooden easel on the
  terrace (`ll_easel@2x.png` over `ll_painting_lounge@2x.png`); step into it and you're back in front of the first. The pool is open water again. Spec: `doorway` (`arch: midnight_painting`, `line` -12, `back_line`,
  `middle`, `figure_from`, `hop`), the buildings `midnight_painting` (`"art": "painting"`) and `lounge_painting`
  (`"art": "easel"`). Shots: `tests/shot_doorway.gd`,
  saved in `shots/lingerlong/painting/`.

**The bar and its drinks.** Three bartenders (rig people in Soft, `rig_people.BARTENDER`, `BARTENDER_2` and
`BARTENDER_3`, baked into `assets/sprites/rig_baked/`) stand spread along the counter (the spec's `bar.bartenders`);
whoever is nearest you serves you. Within reach of the counter Use says "Order" (or examine any of them): a sheet
lists six invented drinks (Moonfruit Spritz, Dusk Cordial, Starfizz, Velvet Cocoa, Lilac Tonic, Ember Cider; items
1203-1208, category `drink`), a coin or two each, and one of them is **today's special**, a coin less (a pure function
of the UTC day, `DayClock.shuffle`, the same on both sides). If you can't pay, it's on the house. The nearest bartender turns to you, a
glass slides along the counter, and the drink lands on your hotbar. Sit anywhere (a chair, a booth, a settee, the
pool's edge) and Use says "Sip": the server takes it, and everyone sees the glass in your hands (its own vessel:
flute, coupe, tumbler, mug or goblet, with bubbles, sparkles or steam) and hears your sip line. It is the drowse-tea
pattern, generalised: `sip_tea` now takes an optional `item` key.
- Server: `Server.Worlds.Lingerlong` (`order` -> `order_ok` / `order_refused`, `ordered` to others, `bar_state` on
  join; one ledgered transaction: pay what you can of the price, grant, place on the hotbar), `Server.Tea.sip/2`.
- Client: `LingerlongBar` (`mechanics/worlds/lingerlong_bar.gd`: the Order action, the sheet, the glass, the
  bartender turning), `TeaDirector` (any drink), `ItemIcon.draw_drink`; looks and sip lines in `data/drinks.json`.
- Pure: `LoungeBar` (`scripts/world`, tested by `test_lounge_bar`); server vectors in `lingerlong_bar_test.exs`.
- Spec: `lingerlong.bar` (`at`, `reach`, `counter`, `salt`, `drinks`, `lines`).

**Your companion at the table.** When you sit at a table or in a booth, where your companion settles depends on the
shape it's wearing: a cat takes a free chair (or hops onto the table), a bird perches on the table, a rabbit takes the
seat beside you, and a wolf or fox lies under the table. In any other case it rests beside you as before. Seats know
their table (`seat.table`: where it stands and how high its top is), `SeatLogic.at_table` lists the others there, pure
`TablePerch.choose` picks the spot, and `CompanionView.perch` hops it up (an arc, no collision) and keeps it drawn
raised until you get up or give it an order. Friends see it too: how high it sits rides your identity as `perch`
(a whole number of pixels, 0 to 48, checked by the server; its position already goes with your updates), and their
screen hops their view of it up and lays it down (`CompanionView.apply_remote_perch`). Tests: `test_table_perch`,
`smoke_lounge_bar`, and the identity check in `world_channel_test.exs`.

To look at the bar and the perches: `tests/shot_lounge.gd -- <dir> bar staff menu pour sip cat bird rabbit wolf fox friend`.
Shots: `shots/lingerlong/lounge/`.

## The living pieces

The secret is the painting by the back door and the table laid for two on the other side. These pieces grow out of the
lounge's things and its story, instead of adding Dozewood's set-up: there is no gathering fire, no chimes, no lamps
to light, no garden bed and nothing to pick up. The one world-kit piece (`docs/world-kit.md`) is the daily finds.
Everything else is Lingerlong's own, in its world director (`scripts/presentation/mechanics/worlds/lingerlong.gd`)
over the pure `LingerAlmanac` (`scripts/world`, tested by `test_linger_almanac`). Layout, words and numbers are in
`tools/gen_lingerlong_world.py` (its "LIVING THERE" section). The art is in `gates-of-elyra/tools/softart/lingerlong.py`
and `lounge.py`. Shots are in `shots/lingerlong/`.

**The fountain rises for company.** Fourteen places on the settees ring the little wishing fountain. Sit there and the jets
stand a little taller. Every friend who sits down round it with you raises them more: a full ring makes the plume
stand far above the basin, and it settles slowly after people go. A coin tossed in still makes its own swell on top.
Nothing is sent: the director counts who is drawn seated on the ring (you, and friends by where they sit), eases that
into "company" and keeps the jets at `LingerAlmanac.swell_for(company)`. The first time you sit there a line says what
it does, and the first time somebody sits with you another one says so.
- Spec: `lingerlong.fountain` (`seat_prefix` `fountain_bench_`, `per_sitter` 0.25, `rise` 5 s, `fall` 50 s, `swell`).
- Pure: `LingerAlmanac.company_for`, `ease_company`, `swell_for`.

**Waving back.** While you sit anywhere you can wave or yawn. If somebody in the lounge waves within a few seconds of
your wave, in either order, that's waving back. A line says so ("Somebody waved back.") and your companion looks
toward whoever it was. It works across the whole lounge, from a settee by the fountain to a lounger by the pool. It
uses the gestures the server already relays (`gestured`), so nothing new is sent, and it says so at most once every
20 seconds.
- Spec: `hangout.gestures` (`wave`, `yawn`), `lingerlong.wave` (`window` 8 s, `gap` 20 s, `lines`).
- Pure: `LingerAlmanac.waved_back`.

**The saved seat.** Every UTC day the lounge saves somebody a table: a little folded card on it, RESERVED, "for
whoever gets here next. Take all the time you like." It might be any of the round tables or the booths (31 places). It shows only when you and your companion are both close by, and your companion hops up and noses at it.
Take it for 3 coins and "Saved you a seat." It's the same seat for everyone, once a day each.
- Spec: `hangout.daily_finds` `ll_saved_seat` (`show: together`, a `shuffle` rule).
- Server: `Server.DailyFinds`. Art: `ll_reserved.png`, `items/ll_reserved.png`.

**Somebody's birthday.** About one UTC day in eight, never announced, it's somebody's birthday. Nobody knows whose.
Bunting is strung across the room and balloons in five pastels are tied at the fountain's settees, swaying on
their strings. On a little table by the fountain there's a cake with one candle, and a slice set out on a plate. "The
lounge celebrates anyway, in case it's yours." Your companion is beside itself: it has decided the party is for it,
and now and then it looks up at the nearest balloon. Take the slice for 4 coins and a slice of cake (item 1202, a
`food`). The day comes from the cake find's own rule (`DayClock.occasional`, which has a server twin), so everyone sees
the same party.
- Spec: `hangout.daily_finds` `ll_birthday_cake` (rule `occasional` every 8, salt 120), and `lingerlong.birthday`
  (table, balloons, tints, bunting, lines).
- Pure: `LingerAlmanac.is_birthday`, `LingerAlmanac.bunting`.
- Art: `ll_cake_table@2x.png`, `ll_balloon@2x.png` (white, tinted, swaying in `assets/ll_balloon.gdshader`),
  `ll_cake_slice.png`, `items/ll_cake_slice.png`.

**Letting the night deepen.** (Was "letting the afternoon go" on the old plaza.) Sit on the pool's edge with your
feet in the water for a few seconds, and on your screen only the night deepens: the sky over the water goes
to midnight and the stars come out, and the view drifts a little out over the pool (you stay in view above the item
bar). Your companion leans against you and watches. Get up and it holds a little while, then the dusk comes back.
Nothing is sent: friends just see you sitting by the pool. It's the same midnight the secret painting shows, so it's a
small taste of it. The timing is the shared `DeepNight`, fed "sat at the pool's edge" instead of "in a hammock". The
ground holds the night through `PlazaGround.hold_evening` and the camera holds the view through `CameraRig.hold_view`.
- Spec: `lingerlong.sunset` (`seats` `pool_edge_1..6`, timings, `look`, `zoom`, `lines`).
- Pure: `LingerAlmanac.ease_view`, `LingerAlmanac.view_at`.

Tests: `test_linger_almanac`, `test_lounge_bar`, `test_table_perch`, `smoke_lingerlong_living`, `smoke_lounge_bar`,
`server/test/lingerlong_living_test.exs` and `lingerlong_bar_test.exs`. The world's own
`smoke_lingerlong`, `smoke_lingerlong_secret` and `smoke_hangout` still pass. To look at it, run
`tests/shot_lingerlong.gd -- <dir> fountain saved birthday sunset`.
