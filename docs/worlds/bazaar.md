# The Bazaar

> **What it is (redrawn 2026-12, in place of the old one since 2026-12-26):** the game's market, as a clear-line comic of a souk: three
> terraces up a hillside, 16 shops with their keepers inside, about 130 things to buy or have made. This page is about *living* in it.
> The look, the layout and every decision: `docs/bazaar-revamp-design.md`. How shops and items work: `docs/shops-kit.md`.
>
> **One idea runs through it: every road ends up here.** So it's where the things and the news of every other world are seen, called
> out, smelled and talked over, and where a day and a week have a rhythm. Spec: `tools/gen_bazaar_world.py`, with the words and numbers
> from `tools/bazaar_living.py` (the spec's `bazaar` block). Code: `mechanics/worlds/bazaar.gd` (the pictures, the light, the people),
> `bazaar_market.gd` (everything below) and `bazaar_views.gd` (bubbles, what's laid out, Nim's window), over the pure `LaneLife`,
> `KeeperRounds` and `BzAlmanac`. Server hook: `server/lib/server/worlds/bazaar.ex`.
>
> ![The Square on a day Nim is here](shots/bazaar/living_square.jpg)
>
> **Market talk.** Keepers, walkers and people sitting about talk as you pass (within 90 px, every 7 to 15 s). Half of it is **the news
> from every other world, and it is true**: `bazaar_living.py` reads each world's own shared-clock rule out of its seed (an odd night in
> Dozewood, Ebbmere's tide right now, tonight's bill at Lanternfold), and `BzAlmanac.rumours_today` says only what is so. The rest is each
> person's own words. **Sit down** (27 seats: the fountain's rim, tea tables, benches, lookouts) and you hear more, from further (170 px).
> Nothing is sent. Spec `bazaar.talk`, `bazaar.people`.
>
> **Fresh in today.** Each UTC day three shops have something fresh in (six on **market day, Saturday**, when no keeper steps out): a heaped basket
> and a chalk board, the same for everyone. **Your companion catches the smell** from 230 px, goes to look, and gets a taste or a sniff.
> Spec `bazaar.fresh`, `bazaar.goods`.
>
> **Calling out wares.** Stand a few steps back from a shop and Use says **Call out** (at the counter it's "Shop"). Shoppers drift over
> **for everyone**, more when friends call too (4, 6, up to 7), and drift off two minutes after the last voice. Once a UTC day the
> keeper gives you **4 coins** for it. Not while the keeper is out. `w:cry` -> `cried`, `cry_paid`; `crowds` on join.
>
> **The travellers' pitches.** Four empty rugs, two in the Square and two on the High Terrace. Use says **Set out**: the server looks in your bag and
> lays out up to four things from other worlds, one per world, under your name, for 15 minutes or until you **Pack up**. It is a display,
> never a sale (decided). `w:pitch_set` / `w:pitch_pack` -> `pitch`; `pitches` on join.
>
> **Keepers stepping out.** On the shared clock a keeper puts up a "back soon" board, walks off somewhere on their own terrace, and comes
> back; the server refuses sales meanwhile (`docs/bazaar-revamp-design.md`, B-4). They have words of their own for in the shop, out and
> about, and coming back.
>
> **Nim the pedlar.** One UTC day in four (`BzAlmanac.pedlar_road`; the server's twin) Nim sets up a barrow in the Square with three
> **curios** from the road she came by: the salt road, the snow road or the sea road (items 1440-1448, 8 to 18 coins, one of each per player,
> never bought back). Use says **Browse**. People mention her the day before. The server checks the day, the road, where you stand and the
> coins (`w:pedlar_open`, `w:pedlar_buy`). Spec `bazaar.pedlar`.
>
> **The secret:** a drop of river-glass at the end of a quiet alley past the carpenter's yard, there to be found by wandering. Whoever
> found it in the old Bazaar still has it.
>
> **Tests:** `test_bz_almanac`, `test_lane_life`; `smoke_bazaar` (`--fixed-fps 60`), `smoke_bazaar_living`, `smoke_shops`, `smoke_carpenter`;
> `server/test/bazaar_living_test.exs`, `shops_test.exs`; `tests/e2e_bazaar.gd` and `e2e_two_players.gd` against a real server. Look with
> `tests/shot_bazaar.gd -- <dir> x,y,hour[,ui][,market]`.
