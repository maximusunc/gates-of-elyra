# Thimblewick: living in the garden

Thimblewick's secret is the lost silver thimble, brought back through a gap in the picket fence by a companion in
rabbit form. These pieces make the garden somewhere to come back to after that. One idea runs through all of them:
**you are beetle-sized in a garden that belongs to a house, and the house's everyday life goes on over your head.**
Things from the house fall over the fence, somebody's teacup holds leaves you can read, somebody comes round with the
watering can, and the dandelions are as tall as trees.

There is no fire, no chimes, no garden bed, no lamp trail and no visible "daily find" here, on purpose. From the world
kit (`docs/world-kit.md`) there are only plain parts: the world's own items, `pickups`, six `seats`, the kit's lamp
state (`hangout.lamps`, used for one thing only: the teaspoon) and `DayClock`. Everything else is Thimblewick's own, in
its world director (`scripts/presentation/mechanics/worlds/thimblewick.gd`) over the pure `TwGarden`
(`scripts/world/tw_garden.gd`), with a server hook for the things that pay or are seen by everyone
(`server/lib/server/worlds/thimblewick.ex`). Every number and line is in `tools/gen_thimblewick_world.py` (the spec's
`thimblewick` block, `items`, `pickups`, `seats`, `sit_lines`, `hangout`). Art is in
`gates-of-elyra/tools/pixelart/thimblewick.py` (baked by `gen_thimblewick.py`). Shots are in `shots/thimblewick/`.

**Over the fence.** Every UTC day something from the house has come over the fence and lies behind one of four ordinary
gaps (the Old Gap, the Leaning Pickets, the Fallen Picket, the Corner Gap; never the thimble's red-cotton gap): a
sequin, a sewing needle, a safety pin, a glass marble, a doll's teacup, a little brass key or a curl of ribbon. Which
thing and which gap is the same for everyone (`TwGarden.lost_today`, two `DayClock` shuffles). Near that stretch of the
fence your companion's nose goes, and it keeps looking along it toward the gap. Send it through the way you send it for
the thimble: tap it, **Go look**, in rabbit form. At today's gap it comes back with today's thing instead of the gap's
usual pebble or button, and sets it at your feet with a line of its own ("It comes back with a little brass key and sits
on it until you look."). Use (or tap it) says "Take": the server pays 3 coins and the thing itself, once a UTC day. It
belongs here because it is the secret's own mechanic, the rabbit through the too-small gap, turned into a reason to come
back each morning; and the things are the house's small lost things, the size of furniture to you.
- Spec: `items` (1380 `tw_sequin`, 1381 `tw_needle`, 1382 `tw_safety_pin`, 1383 `tw_marble`, 1384 `tw_doll_cup`, 1385
  `tw_brass_key`, 1386 `tw_ribbon`; trinkets, sell 2), `thimblewick.lost` (`gaps`, `gap_names`, `things` with `label`,
  `lore`, `drop` and a small `picture`, `salt_gap`, `salt_thing`, `coins`, `reach`, `take_reach`, `notice`, `lines`).
- Server: on join `w:lost_state` `{given, day}`; `w:lost_take` -> `lost_ok` `{coins, item, balance}` then the bag, or
  `lost_refused` (`none`, `too_soon`, `away`, `given`). It works out today's gap and thing (the twin of the client's rule,
  held to the same vectors), checks you stand within `reach` of that gap's mouth, and pays through a fixed correlation id.
- Client: the director arms the secret's `FetchDirector`: today's gap's `finds` become today's thing while it's armed
  (put back when it isn't), and `FetchDirector.kept_items` / `world_find_dropped` hand the drop back to the director,
  which lays it (`FindDraw` draws any item by its icon) and offers Take.
- Art: `items/tw_{sequin,needle,safety_pin,marble,doll_cup,brass_key,ribbon}.png`.

**The teaspoon and the leaves.** The teacup pond has a saucer round it, and a teaspoon lies on the saucer. Walk up to it
and Use says "Stir": you lean on the spoon and walk it round, and for everyone in the world the tea goes round, slow and
heavy, with thirty leaves in it, slowing over the first few seconds. Then the leaves settle, and they settle into a
picture: today's lost thing (a key, a needle, a marble, drawn in leaves), lying toward today's gap. Sit on the saucer's
edge (six seats round the rim) once they've settled and the leaves are read to you: "The leaves have settled into a
little brass key, lying toward the fence: the gap between the two leaning pickets, west of the middle." After two and a
half minutes the leaves loosen and drift again until somebody stirs it. Your companion comes to the rim and peers in when
it's stirred, and looks where the picture points when you read it. It belongs here because the teacup is Thimblewick's
own pond: at beetle size a teaspoon is a great oar, and reading the leaves is how a garden this small would tell you
where the house's things have gone. It is the morning's clue for Over the fence, for anyone who wants one.
- Spec: `hangout.lamps` (`types: ["tw_teaspoon"]`, `verb: "Stir"`, `warm_seconds: 150`): the stir IS the kit's lamp
  state, so the server holds it and tells everyone (`light_lamp` -> `lamp_lit`). `seats` (`tw_saucer_0..5`, round the
  cup at r 142, facing in), `thimblewick.tea` (`center`, `radius`, `leaves`, `cell`, `offset`, `spin_seconds`, `spin`,
  `settle_from`, `settle_to`, `loosen`, `watch`, `lines`).
- Pure: `TwGarden.tea_state` (angle and settle from seconds since the stir), `leaf_homes`, `picture_center`,
  `leaf_positions`. The leaves are one small node drawn on the flat layer, redrawn at 15 fps only while they move and
  only when you're near the cup.
- Art: `prop_tw_teaspoon_base.png`.

**The watering.** Every ten minutes somebody comes round with the watering can, over one of five beds (Clover Commons,
the Dew Run, Button Meadow, the Doorstep, Peg Corner; which one is a pure function of the shared clock,
`TwGarden.shower_at`, so everyone sees the same shower at the same moment and nothing is sent). First a great soft
shadow slides over the flowers; then forty seconds of rain, drops as big as your head, each one a splash; then the clover
leaves drip and the dewdrops on the leaves glint. Out in it you get splashes round your feet ("You're soaked through, and
it's warm, and it doesn't matter at all."); under a clover leaf you keep dry, and if a friend is under it with you, the
rain drums on the leaf over both of you. When the rain starts on you your companion runs to you, out of the wet, and
when it stops it shakes itself off, all over you. It belongs here because rain at beetle size is an event, and a clover
leaf is an umbrella: it's the garden's own weather, made by the house.
- Spec: `thimblewick.shower` (`period_s`, `start_s`, `shadow_s`, `rain_s`, `drip_s`, `salt`, `beds` with `name` and
  `rect`, `shelter`, `drops`, `fall`, `lines`). Every bed is checked to have at least four clovers to shelter under.
- Pure: `TwGarden.shower_at`, `in_bed`, `sheltered`, `drop_at`. Drawn by one node in the scenery, only while a shower is
  on and only the drops inside the view (the count scales with how much of the bed is on screen).

**Dandelion wishes.** Under the dandelions that have gone to seed lie dandelion clocks, fourteen of them, picked up like
the Riverbank's stones and back for everyone ten minutes later. Carry one and Use says "Blow": the server takes the clock
and tells everyone in the world, and twenty-two seeds lift off, turn and sail away downwind over the flowers for every
player who can see them. Your companion watches them go, ears up. A friend's wish sails past you too. Nothing is paid
and nothing is kept: it's a small shared gesture, the garden's own, that says "I'm here". It belongs here because a
dandelion clock is a tree to you, and blowing one is the most garden thing there is.
- Spec: `items` (1387 `tw_clock`, a material, sells for 1), `pickups` (`tw_clock_*`, beside the dandelions, `regrow`
  600), `thimblewick.wishes` (`item`, `gap_ms`, `seeds`, `drift_s`, `wind`, `speed`, `lines`).
- Server: `w:blow` -> `w:blown` `{by, x, y}` to everyone and the bag, or `blow_refused` (`no_clock`, `too_soon`). The
  clock is taken through `Economy.consume`.
- Pure: `TwGarden.seed_at`. Art: `items/tw_clock.png`.

**Tests.** `test_tw_garden` (the lost-thing vectors, shared with the server; tea, pictures, shower, seeds),
`smoke_thimblewick_living` (the four pieces in the real world scene), `smoke_thimblewick` (the secret, unchanged), and
`server/test/thimblewick_living_test.exs` (the seed, the twin's vectors, taking today's thing, blowing a clock, the
stir). Look at it with `tests/shot_thimblewick.gd -- <dir> leaves spin shadow rain shelter drip lost carry wish clocks`.

**Shared files touched.** `tests/run_tests.gd` (one line), and, for the secret's own fetch (only Thimblewick uses it):
`FetchDirector` gained `kept_items` and the `world_find_dropped` signal, and `FindDraw` draws any other item by its icon.
