# Living in the Bazaar

> **Living in the market (2026-12):** the Bazaar is the game's working marketplace: the fishmonger, the tinker, the
> carpenter and the colour merchant trade here, and players trade with each other. That trade is left exactly as it was
> (no price, recipe, stock or stall position changed; no new shop panel or item effect). What it gains is the idea that
> holds a real market together: **every road ends up here**, so it is where the things and the news of every other world
> are seen, cried, smelled and talked over, and where a day and a week have their rhythm. None of the world kit's
> furniture is used (no fire, chimes, lamps, garden, kettle or daily find); the only kit piece is the plain seat, on the
> fountain's rim. Everything is in the world's director (`scripts/presentation/mechanics/worlds/bazaar.gd`) and its views
> (`bazaar_views.gd`: the goods layer and the speech bubbles), over the pure `BzAlmanac` (`scripts/world/bz_almanac.gd`),
> with a server hook for what is shared (`server/lib/server/worlds/bazaar.ex`, `Server.Worlds.Bazaar`). Words and numbers
> are the spec's `bazaar` block, written by `tools/bazaar_living.py` (called from `tools/gen_bazaar.py`). No new art or
> items: goods are drawn from rects and the game's own item icons. Shots in `shots/bazaar/`.
>
> **Market talk.** The people in the lanes talk as you pass: a stallholder or a walker near you says something in a
> small speech bubble every 7 to 15 s (only within 70 px; nobody near, nobody talks). Half of it is **the news from every
> other world, and it is true**: `tools/bazaar_living.py` reads each world's own shared-clock rule out of its seed (an odd
> night in Dozewood and which kind, Steamhollow's thin or floating days, Nocthollow's bright nights, Ebbmere's tide right
> now, tonight's bill at Lanternfold, ...), and `BzAlmanac.rumours_today` says only what is so today, through the same
> `DayClock` / `TideClock` those worlds use. So "they say the Sleepwalker's out in Dozewood tonight" is a reason to go.
> The rest is the market's own small talk and a line about wherever else you could be. Lines are dealt so none repeats
> before all have been said. **Sit on the fountain's rim** (four seats, `bz_rim_*`; your companion rests beside you) and
> you hear more, from further (150 px, every 3.5 to 7 s): the square is where the gossip is. Spec `bazaar.talk`,
> `seats`, `sit_lines`. Nothing is sent.
>
> **Fresh in today.** Every plain stall now shows what it sells on its counter (pots, bottles, bolts of silk, rolled rugs,
> lanterns), drawn once into the flat layer. Each UTC day **three stalls have something fresh in** (six on **market day,
> Saturday**, said only once, by somebody in the lane): a heaped basket beside the counter and a chalk board, the same
> stalls for everyone (`BzAlmanac.fresh_today`, a pure shuffle of the day). **Your companion catches the smell** from
> down the lane (230 px): it says so ("Your companion has caught a smell: rose water, new-made."), glances that way and
> goes to look; by the stall with you it gets a taste or a sniff and delights in it. Examine the stallholder and they tell
> you what's fresh in. Thirteen kinds of goods (spice, saffron, figs, sweets, perfume, glass, brass, ...), each with what
> it smells or tastes of. Spec `bazaar.goods`, `bazaar.fresh`. Nothing is sent.
>
> **Crying the wares.** Beside any minded stall, Use says **Call out** and you cry its wares. Shoppers drift over to that
> counter **for everyone in the Bazaar** (drawn as people in the lane, with a call bubble over you), and the more voices
> crying the same stall, the bigger the crowd; your companion is delighted by the fuss (4, then 6, up to 7: `BzAlmanac.crowd_size`, an Elixir twin held to the
> same vector). It fades two minutes after the last voice; anyone arriving finds the crowd already there. Once a UTC day
> the stallholder presses **4 coins** into your hand "for your voice" (`w:cry` -> `cried` to everyone and `cry_paid`
> to you; a fixed correlation id per day and player). Spec `bazaar.cry`; server `crowds` on join.
>
> **The travellers' pitches.** Four of the market's empty stalls (never anyone's shop; they stand where they always did)
> are now **empty pitches** with nothing on the counter. Beside one, Use says **Set out**: the server looks in your bag
> and lays out up to four things you've brought from other worlds, **one per world** (a paper moth from Lanternfold, an
> owl's feather from Drifthallow, a golden carp...), on a cloth in your colour with a little slate. Nothing is taken
> from you or sold: it is a display. It is yours for 15 minutes or until you **Pack up**, for everyone, and your companion settles in front of it like a shop cat. Examine it and it
> reads "Juniper Comet's pitch: ...", and the stallholders nearby remark on where your things came from. One pitch each.
> `w:pitch_set` / `w:pitch_pack` -> `pitch` to everyone, `pitches` on join; pure `BzAlmanac.world_of` and
> `describe_wares`, with the server's twin `Server.Worlds.Bazaar.world_of` / `pick_wares`. Spec `bazaar.pitches`.
>
> **The stallholders watch you.** Walk past a stall and its keeper turns to look at you, and back to the lane when
> you've gone (worked out only after you move). Spec `bazaar.turn`.
>
> **Tests:** `test_bz_almanac` (unit: market day, fresh stalls, rumours against each world's clock, talk dealing,
> crowd sizes and spots, a thing's world); `smoke_bazaar_living` (the director in the real world: the trade stalls
> untouched, goods, talk, the smell, a cry and its crowd, a pitch and its remarks, turning to watch); the server's
> `server/test/bazaar_living_test.exs`. `smoke_bazaar`, `smoke_carpenter`, `smoke_crafting`, `smoke_fish_buyer` and
> `smoke_fishing` still pass. Look with `tests/shot_bazaar.gd -- <dir> [arrive lane square fresh talk cry pitch rim]`.
