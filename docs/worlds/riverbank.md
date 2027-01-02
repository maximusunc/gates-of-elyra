# Riverbank: living by the river

The Riverbank is one of the oldest worlds: a long meadow beside a wide river, the companion-led salamander hunt under
its rocks, river stones and driftwood to pick up for the axe and a house, fishing water, and the hunt's perfect run as
its secret. All of that is kept exactly as it was. These pieces make it somewhere to come back to, and they all grow
from the one thing the river has that nothing else does: it never stops going past. From the world kit
(`docs/world-kit.md`) there are only plain parts: the river's own items, and seats on the sunning stones. There is no
fire, no chimes, no garden bed, no lamps and no daily find. Everything else is the river's own, in its world director
(`scripts/presentation/mechanics/worlds/riverbank.gd`), over the pure `RbRiver` (`scripts/world/rb_river.gd`), with a
server hook for what the server must decide (`server/lib/server/worlds/riverbank.ex`). The Riverbank had no generator
script; `tools/gen_riverbank_world.py` now loads the hand-authored seed, replaces only the keys it owns (`items`,
`props`, `seats`, `sit_lines`, `riverbank`, and how it looks: `art`, `atmosphere`, `collision`, `fences`,
`camera_zoom`) and writes the seed and the test fixture. Shots are in `shots/riverbank/`.

**It is made of modelling clay, filmed in stop-motion** (2027-01-02): see "The Riverbank in modelling clay" in
`docs/world-mediums-design.md`. Everything below is unchanged by it except how it is drawn: `ClayThings` stands and
floats all of it (the director only says what is where), and its pictures are made by `gates-of-elyra/tools/riverbank_look/`.
**Move a tree, a rock, the brook or the path and they must be baked again** (its README).

**The current.** Things come down the river, all day, for everyone at once: a branch, a leaf, a tuft of foam, a duck
and her ducklings, a dragonfly on a twig, a frog on a lily pad, and now and then a windfall apple, a heron's feather or
an angler's lost red float. Each comes in past the east end on its own line of the water, at its own pace, and drifts
west, bobbing, to the Wash at the west end (about four minutes). What comes, and where it is, is a pure function of the
shared clock (one launch every 40 s, its kind, line and pace hashed from its number), so everyone sees the same river
and nothing is sent. Out walking, your companion notices something worth catching coming down upstream of you: it
turns to look (a line says so), and with a deeper bond trots along the bank to meet it. Ducks delight it. Wade in and
meet a catchable one as it passes (Use says "Catch", or tap it): the server checks it is really there now, by the same
rule, and that nobody got to it first, then it is yours (a branch is **driftwood**, so the river feeds the axe and the
house too) and gone from everyone's river. Your first catch of a UTC day is 3 coins. It could only be here because it
is the river being a river: everything it carries is somebody else's, passing, and you have to be there when it comes.
- Spec: `items` (`rb_windfall_apple` 1300, `rb_heron_feather` 1301, `rb_red_float` 1302), `riverbank.current`
  (`period_s`, `salt`, `from_x`, `to_x`, `lanes`, `speed`, `reach`, `slack`, `sway`, `notice`, `visit_bond`,
  `kinds` with `weight`, `item`, `watch`, `lore`; `gift`, `lines`).
- Server: `catch` -> `taken` to everyone, `take_ok` to you (with the coins), `take_refused` ("away", "gone",
  "taken", "too_soon"); `taken_list` on join. Pure twins `floater/2`, `floater_pos/3`, `washed?/3`, held to the
  client's vectors. Taken things are remembered in the shared `Server.Lamps` table (key `rb_take:<n>`) until they'd
  be long gone anyway. The coins are a reward with a fixed correlation id per player and day.
- Client: `RbRiver.floater` / `floater_pos` / `live_slots` / `catchable` / `sway`; six pooled examine entries follow
  whatever can be caught. Drawn by `ClayThings.float_by`, each with a small
  wake, carried round the rocks as the ropes are.

**The Wash.** At the west end of the bank, where the river bends, a gravel bar keeps what nobody caught: driftwood,
apples, feathers and floats lie at their own places on it for six minutes after they come ashore, then the river takes
them back. Walk over and pick them up (Use says "Take"); taken is taken for everyone. No coins: the Wash is for the
slow ones. The first time you walk onto it a quiet line says what it is. It belongs here because a river delivers
things somewhere, and this is where this one does.
- Spec: `riverbank.current.wash` (`spots`, `life_s`, `reach`), `lines.first_wash`, `lines.washed`.
- Server: the same `catch`, judged at the wash spot instead of on the water (`where: "wash"`, never coins).
- Client: `RbRiver.washed` / `washed_slots`; ten pooled examine entries.

**Stick races at the Brook Bridge.** A little brook runs down from the woods into the river, with a plank bridge over
it on the path. Stand on the bridge and drop a stick off the upstream side (Use says "Drop a stick", or tap the bridge).
The server stamps the moment and a seed and tells everyone in the world, so every screen floats the same stick down the
same brook: it bobs under the bridge, may catch on a stone for a moment or two, and comes out at the mouth into the
river, where it joins the current downstream and drifts off. Sticks dropped within six seconds of each other race, and
whoever's comes out of the mouth first is named. Alone it is just a nice thing to watch. Your companion runs down to
the bank by the mouth to see it come out. It could only be here because it needs running water that goes under
something and out the other side, into a bigger river that carries it on.
- Spec: `riverbank.brook` (`bridge`, `path`, `drop`, `race`, `tail`, `tail_speed`, `speed`, `window_s`, `reach`,
  `watch`, `label`, `lore`, `lines`).
- Server: `stick` -> `stick` to everyone (`by`, `name`, `at`, `seed`), `stick_refused` ("away", "too_soon").
  Stateless: it only stamps and relays.
- Client: `RbRiver.stick_run` (pace and up to two snags from the seed) / `stick_dist` / `exit_s` / `races` /
  `race_winner`. The bridge's front rail is drawn over whoever stands on it, and sticks go under its planks.

**The warm stone.** Five long flat stones lie along the top of the bank. The sun lingers on one at a time, moving
downstream every three minutes (a pure function of the shared clock), and on the warm one two to four of the river's
salamanders, the same ones the hunt finds under the rocks, creep up and bask, one by one. They are shy: anyone (you,
your companion, a friend) moving close sends them slipping into the water, and they only come back after it has been
still nearby for a while. Sit on the stone's edge and stay, and they come back up beside you; your companion lies down
against you and watches them, very still. Examining a stone tells you whether the sun is on it. It belongs here because
the salamanders are the Riverbank's own creature: the hunt finds them hiding, and this is them in the open, if you are
quiet enough.
- Spec: `props` (`rb_sun_stone_0`..`4`, type `rb_sun_stone`), `seats` (`rb_sun_seat_0`..`4`), `art.entities.props.extra_types`,
  `riverbank.sun` (`stones`, `stone_s`, `salt`, `count`, `shy`, `return_s`, `every_s`, `glow`, `lines`).
- Client only (nothing to decide): `RbRiver.warm_stone` / `basking_count` / `basking_out`. Movement is watched from
  positions the world already has (the player, the companion, friends' presence), every quarter second.

**Windfall days.** About one UTC day in six, never announced, an orchard somewhere upstream lets its apples go, and
most of what comes down the river all day is apples (and leaves). The first time you come near the water on one, a
quiet line says so and your companion is delighted. Catching them is the same as any day. It is the same for everyone
(`DayClock.occasional`, held to the same vectors on the server, which judges what each launch is). It belongs here
because it is news from upstream: something happened somewhere you can't see, and the river brings it.
- Spec: `riverbank.current.windfall` (`every`, `salt`, `weights`), `lines.windfall`.
- Client and server: `RbRiver.is_windfall` / `kind_weights`, `Riverbank.windfall?/2`.

**Cost.** Nothing is simulated or sent as the river runs: every screen computes the same floaters from the clock. The
director looks for what's near four times a second, and the river and what it carries take a new picture six times a
second, only what is near the view. Six and ten pooled examine entries, never rebuilt.

**Tests.**
- `tests/test_rb_river.gd`: the current's vectors (the same as the server's), drift and the Wash, stick runs and
  races, the warm stone, windfall days.
- `tests/smoke_riverbank_living.gd`: every piece is up; the companion notices and a catch is made, paid and taken
  for everyone; something is picked up at the Wash; two sticks race and the winner is named; the salamanders bask,
  flee, and come back to a sitter; a windfall day fills the river with apples. The old `smoke_riverbank` and
  `smoke_harvest` still pass.
- `server/test/riverbank_living_test.exs`: the committed seed (what was there is kept), the vectors, the Wash, then
  the channel catching (once for everyone, the first of the day paid, refusals), taking from the Wash, and dropping
  sticks.
- To look at it: `tests/shot_riverbank.gd -- <dir> current ducks wash sticks windfall turned elder sun`, or any
  `<x>,<y>`. Put `sun` last, because it sits you down.
