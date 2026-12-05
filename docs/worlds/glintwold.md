# Living in Glintwold

> **Living in the turning light (2026-12):** the low-poly world's secret is the Unfinished, a stone that only closes
> from two places at once; once its offcut is at home, Glintwold is somewhere people come back to. The idea that holds it
> together is the world's one mechanic: a light that turns once every ten minutes (`FacetLight`, a pure function of the
> shared clock), so everyone sees the same faces lit. Each piece is that light read a different way: which quarter it is
> in, whether it stands behind something, whether it bounces off a face toward you, and how far the stone itself has turned
> since yesterday. From the world kit (`docs/world-kit.md`) there are only plain parts: the world's own items, rough shards
> to pick up, sittable benches, and one daily find used as hidden plumbing for the stone's daily reward. There is no fire,
> no chimes, no garden bed, no lamps to light. Everything else is in the world's director
> (`scripts/presentation/mechanics/worlds/glintwold.gd`), over the pure `GwAlmanac` (`scripts/world/gw_almanac.gd`) and the
> secret's own `FacetJoin`, with a server hook for what is shared or takes and gives things
> (`server/lib/server/worlds/glintwold.ex`). Item ids 1120-1124. Layout, words and numbers are the spec's `glintwold` and
> `hangout` blocks, written by `tools/gen_glintwold_world.py` ("LIVING IN THE TURNING LIGHT", on its own seeded random, so
> the rest of the layout is unchanged); art in `gates-of-elyra/tools/lowpoly/glintwold.py`, baked by `gen_glintwold.py`
> (`living`). Shots in `shots/glintwold/`.
>
> **The cutter's stone.** Rough shards, bits the light trimmed off, lie about the Shardfield, up among the Tines and in the
> Brokeback (26 pickups, back for everyone 6 minutes after they're taken; item 1120, sells for a coin). On a pale six-sided
> rock by the Shardfield sits a little dial whose needle follows the light round. Stand by it with a rough shard and Use
> (or tap it) says "Hold up a shard": hold still 1.6 s while the light crosses it, and it cuts a **glint** whose colour is
> the light's quarter right now: gold from the north-west, teal from the north-east, rose from the south-east, violet from
> the south-west (`GwAlmanac.quarter`, with an Elixir twin in `Server.Worlds.Glintwold` held to the same vectors). The
> server decides the colour from its own clock, takes the shard and gives the glint (`w:cut` -> `cut_ok`, one
> transaction). So a glint of each colour takes coming back at different times, or waiting. Your companion sits and looks
> the way the light is while you hold. Moving lowers the shard; nothing is lost.
>
> **The settings round the stone.** Eight empty settings ring the Turning Floor. Set a glint in one ("Set a glint"; the
> director offers the colour the rim is missing first) and for 20 minutes it is there **for everyone in the world**: each
> time the light comes round behind it, it throws a ray of its colour across the floor at the stone (`GwAlmanac.setting_glow`,
> so the rays sweep round the rim with the light, one or two bright at a time), then it fades over its last 4 minutes and
> the setting is free again. Shared and server-held (`w:set` -> `glint_set` to everyone, `settings` on join, `Server.Lamps`
> keyed by setting, colour and setter); examining a lit one says whose it is. With all eight full the rays meet in a rose of
> light over the stone; your companion turns to look whenever a new one lands. The rays are one node drawing a few
> additive lines, redrawn only when a ray's strength changes.
>
> **The stone's two places, by day.** The Unfinished closes from two unmarked places, one for you and one for your
> companion. Before you find it they are fixed; once its offcut is at home, the stone has **turned** each UTC day, and its
> two places are one of seven pairs round the floor (`GwAlmanac.day_pair`, a shuffle per week, so every pair comes up
> once). "The stone has turned a little since you were last here" says so, once. Close it again (you and your companion, or
> friends, standing in for either half, as before) and a sliver drops with the light on it: 4 coins and a rough shard, once
> a UTC day (the hidden daily find `gw_sliver`, server-checked). It makes the secret itself the thing you come back to.
>
> **The singing spires.** Up in the Tines the crystal spires catch the turning light, and when one of a spire's faces sits at
> the mirror angle between the light and you (`GwAlmanac.glint`: its normal lines up with the half-way between light and
> eye), it flashes and rings one soft note (A lydian, six short tones from `gen_chimes.py --prefix gw`, played
> positionally). Every spire's three faces are fixed by a hash of where it stands (`GwAlmanac.spire_faces`), so as the light
> turns the chord moves round the grove; walk and the notes come further apart, sit on the bench in the middle and they
> play. Nothing is sent: each player hears their own, because the angle is to their own eye. Your companion looks up at
> the spire that rang. Cost: about 8 µs a frame among the spires, a few spires gathered only when you move 24 px.
>
> **Benches.** The six benches now seat two each (the spec's `seats`; fence capsules instead of a solid), so you can sit
> by the stone, by the water or among the spires, your companion resting beside you.
>
> Tests: `test_gw_almanac` (shared quarter vectors), `smoke_glintwold_living`, `server/test/glintwold_living_test.exs`;
> look with `tests/shot_glintwold.gd -- <dir> cutter hold rim rose marks spires bench`.
