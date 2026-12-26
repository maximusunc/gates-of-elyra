# The Bazaar revamp: working design

A new look, keepers inside their stalls, and shops that really sell things. Every item here is the owner's decision; nothing gets
built until it's confirmed in words.

**Legend:** ✅ decided · 🔶 partly decided · ⬜ open

## Decisions (2026-12-25)

- ✅ **B-1, the look.** The **clear-line comic**, as a souk. The owner saw one lane of it in the game and likes it (2026-12-25).
- ✅ **B-2, fewer stalls.** Down from 49 (about 16 suggested), each a different shop.
- ✅ **B-8, the layout: three terraces** (2026-12-25), as planned in "The layout" below.
- ✅ **B-3, keepers stand behind or inside their stalls,** so it's clear who is selling and who is walking about.
- ✅ **B-4, a keeper sometimes steps out, and then you can't buy from them** for a few minutes, never for too long.
  You see it happen: they put their "back soon" sign up, walk off, and come back and take it down (2026-12-25).
- 🔶 **B-5, what's for sale.** Yes to things for the home, new outfits for the player, different rods and other tools. The buffs below
  are liked (2026-12-25). The owner also wants items that let you **interact with the world in new ways** ("New ways to touch a world"). Outfits for companions: the owner is thinking about it. The catalogue below is a draft to mark up.
- ✅ **B-6, players furnish their own homes, and everything is bought** (2026-12-26). Every house starts with its fixtures (counter, stove,
  fire, cabinet) and what holds your finds, and nothing else. Houses built before this were emptied too: their old furniture was never bought.
  Anything bought and already standing stays where it is.
- ✅ **B-7, players do not sell from the travellers' pitches.** They stay a display.
- ✅ **B-9, it has replaced the old Bazaar** (2026-12-26). The old one is gone, with its separate craft and sell windows.
- ✅ **B-10, only new clothes cost anything** (2026-12-26). Everything you could already wear stays free.
- ⏸ **Nothing new until the owner has played it a while** (2026-12-26).

## B-1: the samples

The same corner of the market four ways: four shops (lanterns and glass, a tailor, things for the home, rods and tools), three
keepers in, one gone for tea and standing by the fountain, shoppers, you and your companion. They are still pictures, not the game.
Made by `tools/bazaar_styles/`.

| | What it does | What to weigh |
|---|---|---|
| **1. Jewelled painting** | Flat, patterned, gold. Every shop is an arch framing its keeper | The most its own thing. Light to download. Draws on a real painting tradition, so its patterns and people need care |
| **2. Handmade model** | Felt, clay and wood on a table top, seen through a close-up lens | Goods look the most touchable. Baked from 3D like the Ruin, so the most work and the biggest download |
| **3. Clear-line comic** | Flat colour, one ink line, hard sunlight | The easiest to read when small and crowded. The least unusual |
| **4. Lamplit oil painting** | Night, thick paint, pools of lamplight | The best mood. Small goods blur, and it is the nearest to "an overlay" |

![1](worlds/shots/bazaar/styles/1_jewelled_painting.jpg)
![2](worlds/shots/bazaar/styles/2_handmade_model.jpg)
![3](worlds/shots/bazaar/styles/3_clear_line_comic.jpg)
![4](worlds/shots/bazaar/styles/4_lamplit_oil.jpg)

### Second round: the clear line, as a bazaar

What changed: the stalls became shops cut into an arcade, with tiled arches and star-tile bands, domes and parapets above; goods spill
into the lane; keepers stand inside behind cloth-covered counters; robes, turbans, headscarves and fezzes in the crowd; rugs, mosaic lamps,
a tiled fountain, floor-sellers' carpets, a juice barrow and orange trees. By evening every shop is a lit box. The owner likes this
style (2026-12-25), but not the striped daylight it first had, so that's gone. Made by `tools/bazaar_styles/souk.py` and `ink.py`.

![5](worlds/shots/bazaar/styles/5_clear_line_souk_day.jpg)
![6](worlds/shots/bazaar/styles/6_clear_line_souk_evening.jpg)

✅ **The light turns** slowly from day to evening and back, on the shared clock (2026-12-25).

### The real view: three terraces, in the game

It began as one lane beside the old Bazaar (✅ liked, 2026-12-25; pictures in `worlds/shots/bazaar/lane/`), grew to all three terraces and
sixteen shops, and took the old one's place on 2026-12-26: keepers inside, people walking about, a tea corner, a well, a music rug and two
lookouts. You, your companion and your friends are redrawn in the same line and lit by where you stand. The light goes day, evening and
back in 12 minutes: 4 of day, 2 turning, 4 of evening, 2 turning. Living in it (talk, what's fresh in, calling out, pitches, Nim):
`docs/worlds/bazaar.md`.

**To see it:** through the Gateway. On a dev server, Developer mode's **Fill my bag** gives you some of everything the shops ask for, and 500 coins.

![the whole hill by day](worlds/shots/bazaar/terraces/whole_day.jpg)
![and by evening](worlds/shots/bazaar/terraces/whole_evening.jpg)
![Fountain Square](worlds/shots/bazaar/terraces/1_square_day.jpg)
![Makers' Row](worlds/shots/bazaar/terraces/2_makers_row_turning.jpg)
![the High Terrace](worlds/shots/bazaar/terraces/3_high_terrace_evening.jpg)

Made by `gates-of-elyra/tools/bazaar_lane/` (its README) and `tools/gen_bazaar_world.py`; run by `mechanics/worlds/bazaar.gd` over the
pure `LaneLife` and `KeeperRounds`. Choices of mine to look at: the camera is a third nearer than elsewhere (`camera_zoom`), and players and
companions are drawn 1.3 times their usual size there, to stand as tall as the people.

## B-8: the layout (✅ three terraces, 2026-12-25)

**Three terraces up a hillside, joined by stairs.** In this style you see into a shop only from its south side, so every shop faces
south, and a row can't stand across a lane from another. Instead the rows climb: each terrace is built on the roofs of the shops below it.

![The plan](worlds/shots/bazaar/plan/whole_named.jpg)

A draft, drawn to scale from the plan's own numbers. The shops from the trial lane are the real ones; the rest are rough. By evening:
[here](worlds/shots/bazaar/plan/whole_evening.jpg).

| Terrace | What it's for | Shops, west to east |
|---|---|---|
| **Fountain Square** | arriving, meeting, eating, and the shops you need most often | Tea and spice (Hessa), Baker (Auntie Sefa), Fishmonger (Oren), Rods and nets (Hob), Tinker (Tamsin) |
| **Makers' Row** | your home, then your clothes | Carpenter (Bryony), Potter (Joss), Glass-blower (Ruthie), Lamp maker (Nell), Weaver (Kasimir), Tailor (Ilse), Hatter (Zahra) |
| **The High Terrace** | quiet, and playful | Music maker (Lio), Toy maker (Pim), Odd things (Emrys), Gardener (Wren) |

That's 16 shops. Every keeper named is somebody already in the Bazaar; matching them to the new shops is a suggestion.

- **Who sells the tools.** The nine gathering tools are split by what they're made of. Tinker (metal): hammer, spade, shears, pan, magnet,
  tap and pail, with the lantern and axe as now. Rods and nets (wood and string): rods, net, picking pole, pots on a line.
- **Odd things** is for the items that touch a world in new ways (the jar, the paintbrush, the pocket door), and the spyglass and compass.
- **Getting about.** Two stairs from the Square to Makers' Row, one on to the High Terrace. You arrive among the shops used most: fishmonger,
  rods and tinker are 1 to 2 seconds' walk, Makers' Row 4 to 5, the furthest shop 8. (Today it's about 18 to the great arch.)
- **The view.** The camera looks a little up the hill from you, so a shop shows whole while you stand in front of it.
- **Where it ends (2026-12-26).** The owner couldn't tell the floor from the roofs beside it: they were the same sand colour, with nothing
  between. Now each terrace has the south wall's twin down both sides (seen from above, so its tiles run along the top), with corner
  posts and a drop to a street in shadow, and every house you can't get to is a dusky rose. **Sunlit sand is floor; rose is only a view.**
  Pictures only: the floor and what stops you are the same.

**Places to be together**

- **The fountain,** its rim now all seats (8), and where the gossip is loudest.
- **Three tea tables** (12 seats) by the tea seller and the baker: sit and share what you bought.
- **Two lookouts** on the High Terrace: cushions along the wall, over the market.
- **A music rug** by the music maker's: instruments lie on it, and all play in one key.
- Benches and a well on Makers' Row. 30 seats in all.

**What the old Bazaar had, and where it went**

| Then | Now |
|---|---|
| Fishmonger, tinker, carpenter | the same trades and keepers, inside shops |
| Ilse, who sold colours | the tailor, beside her dye vats |
| Nim's barrow, one day in four | the Square, between the fountain and the baker's |
| Four travellers' pitches | two in the Square, two on the High Terrace |
| The great arch | the middle of the High Terrace, straight up the last stairs |
| The hidden river-glass | a quiet alley past the carpenter's wood yard, round a corner. Whoever has found it keeps it |
| Market talk, fresh in, crying the wares, market day | kept, with the 16 shops |
| The other stallholders | some become the people walking about; Old Benedek has the orange barrow, Grandmother Ottoline a cushion at a lookout |

**Where a keeper goes when they step out.** Somewhere on their own terrace, so you can spot them: the fountain or the tea tables, the well or
the benches, a lookout. Never more than one away from a terrace at a time.

**Shops with nothing to sell yet.** Suggested: their shutters are down, with a painted sign of what's coming, and they open one by one as
their goods are built. So an open shop always sells something. The first day: fishmonger, tinker, carpenter, and rods and nets as soon as
there are rods.

**What it costs.** Pictures of roughly 15 to 20 MB, fetched the first time you go there (the trial lane is 7). About 24 people walking, on the
shared clock like the lane's. Stairs are ordinary floor to the game, so nothing new is needed for walking or for companions.

The layout is `gates-of-elyra/tools/bazaar_lane/layout.py`; run it and it walks the Bazaar, checking that every shop, seat and corner can be
reached. The world generator and the pictures both read it.

## B-4: stepping out (✅ with the animation, built; the numbers are first guesses)

**What you see.** The keeper looks round, bends down behind the counter, comes up with a board that says BACK SOON and why ("chasing a
rattle", "talking to plants"), stands it on the counter and nods at it. Then they come out past the end of the counter and walk to somewhere
on their own terrace. When they're back they lift the board down and serve again. Every counter was built short at one end to let them out.

![Hessa steps out](worlds/shots/bazaar/terraces/stepping_out.gif)


- On the shared clock, so it is the same for everyone, and the server refuses a sale while the keeper is out.
- Away 1 to 3 minutes, at most once in 20 minutes. Today's longest trip is about two and a half.
- A card on the counter says roughly how long ("Back soon, gone for tea"), and you can go and find them in the lane.
- Never two shops that sell similar things at once, and nobody leaves on market day (already so).
- Today a trade keeper hurries back when you come within 90 px, and trade never waits on them. Both would change.

## B-5: the shops (✅ go ahead with the items and their shops, 2026-12-25; every price and recipe is open for review)

### What was built (2026-12-25)

About 130 things in 16 shops. Every price, recipe and number is in `server/priv/items/` and `server/priv/shops/`; how it works, in
`docs/shops-kit.md`. The tables after this one are the draft it came from.

| | What you do with it |
|---|---|
| **Willow, long and night rods; two baits** | a wider ring; a longer cast, where bigger fish are; rare fish more often in "evening on the water" (every other 8 minutes) |
| **Panning dish, magnet, crab pot** | swirl in the shallows; lower it and feel for the tug; drop it and come back in 10 minutes |
| **Net, hammer, spade** | creep up and swing; tap as each ring fades; dig where your companion scratches |
| **Shears, picking pole, tap and pail, watering can** | one long snip; shake a tree top and catch what falls; hang it for an hour; flowers come up where you pour, in each world's own style |
| **Six brews and bakes with an effect, two to share, two treats for a companion** | one effect at a time, 8 to 10 minutes, shown as a small chip under Menu. A shared pie never replaces a brew somebody chose |
| **Whistle, hand drum, small harp** | a row of notes, all in one key; friends hear it in time |
| **Felt ball, sparklers, bubble pipe, picnic blanket, sky lantern** | your companion fetches it; draw light in the air; it leaps for them; sit four; let it go and everyone sees it rise |
| **Spyglass, friend compass** | look far ahead; it points to a friend who's here |
| **Seven hats, four tops, a skirt and baggy trousers** | pictured on you in the shop window, then yours for good, in any colour (Menu, Look). Everything you could already wear stays free |
| **50 pieces for the home** | furnish your house (below) |

**Furnishing your house (B-6).** 31 spots, each taking one piece that fits it. Every house starts with only its fixtures (counter,
stove, fire, cabinet) and what holds your finds. Two pieces
hold living things: the **great fish tank** (6 fish) and the **glass garden** (3 rare winged things).

**Limits,** from the ledger, that an ordinary day never meets: 60 finds a day for each water tool, 100 for each plant tool, 80 for each land
tool, and 5 paid finishes a day for the hunt and for the maze (which had no limit before).

**Not built:** outfits for companions (the owner is thinking), "new ways to touch a world" (still a brainstorm, except the watering can), and
player selling (decided against).


Everything works in every world unless said, and nothing is ever needed to enjoy one.

| Shop | Sells | Made from, or note |
|---|---|---|
| Fishmonger | bait (one kind of fish bites more often), a net bag | buys fish, as now |
| Rod maker | **willow rod** (a wider ring), **long rod** (casts further), **night rod** (rare fish more often after dusk) | driftwood, wood, feathers, cloudwool line |
| Tinker | lantern and axe as now, a **spyglass** (look far across a world), a **friend compass** (points to a friend who is here) | glints, sea-glass, sparks |
| Gardener | a **watering can**, seeds and pots for a garden at home | hedge clippings, dandelion clocks |
| Carpenter | the house as now, then tables, beds, shelves, chairs | wood |
| Weaver | rugs, curtains, cushions, a **picnic blanket** you can spread anywhere for friends to sit on | cloudwool, hare fur |
| Potter | vases, plant pots, a tea set | river stones, cave pebbles |
| Lantern maker | lamps for the home, a **paper lantern** to let go into the sky | paper offcuts, fireflies |
| Glass-blower | coloured windows, a **bigger fish tank** | sea-glass, shards |
| Tailor | new tops, coats, dresses, scarves | cloudwool, herbs for dye |
| Hatter | **hats**, which the game has none of | feathers, ribbon, straw |
| Tea and spice | brews and spices with a small effect (below) | herbs, sage, rosehips |
| Baker | food to share with a friend, treats for companions | apples, eggs, seed-cake |
| Music maker | a **whistle**, a **hand drum**, a **small harp**; everything in one key, so friends can play together | birch bark, song-pebbles |
| Toy maker | a **ball** your companion fetches, **sparklers**, **bubble pipes** | |
| Curios (Nim) | as now, some days | |

More tools to think about: a **snow globe** that brings a little weather with it, a **chalk stick** to draw on the ground (fades), a
**bell** your companion comes to, a **butterfly net** (look and let go), a **sketchbook** that keeps a picture of where you are.

### Gathering tools, like the rod and the axe (✅ the owner likes all nine, 2026-12-25; details ⬜)

What makes those two work: you carry it on the hotbar, most worlds have something to use it on, there is a short moment of doing with its
own feel, and what you get feeds a shop. Each new one should feel different in the hand.

| Tool | Used on | How it feels | What you get | Who wants it |
|---|---|---|---|---|
| **Net** ★ | butterflies, moths, dragonflies, drifting lights | creep up: walk slowly, stop when it settles, then swing. Run and it's off | winged things, some only in one world, by day or by night. Rare ones live in a **glass garden at home**, as rare fish do in the tank. Let the rest go for a coin | gardener, glass-blower |
| **Hammer** ★ | boulders and rock faces | a rhythm: three or four taps, each as the ring of the last one fades | stone, clay, and now and then a **geode**, which nobody knows the inside of until it's cracked open at a stall | potter, carpenter, lamp maker |
| **Spade** ★ | soft ground, wherever your companion stops and scratches | warmer, colder: follow its nose, then dig | bulbs, old coins, buttons, lost things, bits of a broken pot to put back together | gardener, curios |
| **Shears** | reeds, tall grass, flowers, wool caught on thorns | one long unbroken snip down the stem | fibre, flowers for dye, straw | weaver, tailor, hatter |
| **Picking pole** | the tops of the trees you'd otherwise fell | hook it, shake it, and catch what falls | fruit, nuts, cones, an empty nest. The tree stays standing | baker, tea and spice |
| **Pan** | shallow water and streams | swirl with the stick: too fast and it slops out | gold flecks, beads, small gems | lamp maker, tinker |
| **Tap and pail** | big old trees | hang it, go away, come back in an hour; a friend can empty it into yours | syrup, resin | baker, music maker |
| **Pots on a line** | deeper water | drop it, leave it, haul it up later | crabs, snails, odd bottles | fishmonger |
| **Magnet on a string** | ponds, sand, under floorboards | lower it and feel for the tug | keys, bells, cogs | tinker, lamp maker |

★ = suggested first: air, stone and earth beside the rod's water and the axe's wood.

- **What's already there.** Boulders and rocks stand in Hollowsong (62), Steamhollow (53), Lanternfold (50), Drifthallow (38), Ebbmere (31),
  Stillglass and Loftreach (16 each). Reeds stand in Stillglass (79) and Lanternfold (30). Butterflies drift in some worlds, but as
  decoration only: the net needs new creatures, the same for everyone.
- **Worlds in their own material.** A net in Glyphfall catches loose letters; in Ohmstead, stray sparks. A hammer in Clickton taps a brick free.
- **Better ones,** like better rods: a finer net, a heavier hammer, a longer pole.
- **Kept clear of:** the companion's digging at Ebbmere, which is part of that secret; the native creatures of a world, which are never caught.
- **What it all makes:** clay from the hammer and dye flowers from the shears become a painted vase at the potter's, which stands in your house.

### New ways to touch a world (⬜ a brainstorm)

The idea that ties them together: **each item is a verb, and every world answers it in its own way.** One item then gives something
new to do in twenty-odd worlds, and a reason to carry it back to old ones. Friends see all of it, it fades by itself, and nothing here
opens a world's secret.

| Item | The verb | How worlds might answer |
|---|---|---|
| **Empty jar** ★ | catch a little of a world, let it out in another | Steamhollow's mist, Nocthollow's glow, snow from Drifthallow, an echo from Hollowsong, bubbles from Bobbledown. Open one anywhere and it fills the air round you for a minute, for everyone |
| **Paintbrush** ★ | give a thing another colour for a while | flowers, stones, lamps; bricks in Clickton, letters in Glyphfall, lines of light in Ohmstead |
| **Bellows** ★ | make wind | part the mist, send leaves and seeds flying, push a toy boat, wake a fire, fill a sail, spin a windmill |
| **Tiny cake** ★ | become small for a few minutes, and **ride your companion** | everywhere: grass is tall, puddles are ponds, and it carries you |
| **Pocket door** ★ | stand a door anywhere; it opens on your home | friends step through with you; it folds up after a few minutes |
| Hand mirror | catch light and send it somewhere | a bright spot your companion chases; beams in Glintwold, shadows in Lanternfold |
| Watering can | make things grow | flowers come up where you pour; ice in Drifthallow, mud in Ebbmere |
| Trowel | dig, and bury | leave a small present for a stranger to find; your companion helps |
| Folding boat | go out on the water | ponds, lakes and the river, with a seat for a friend |
| Listening horn | hear what is too quiet | what creatures, stones and old trees are muttering |
| Companion's eyes | see as it sees, low to the ground | which smells and sounds it notices, for a minute |
| Magic lantern | throw a picture on any wall or cloud | shapes you choose from a set |
| Big umbrella | shelter, and float down gently | two fit under it; drifts you off Loftreach's edge to an island below |
| Chalk | leave a mark on the ground | arrows, hopscotch, paw prints, from a set of drawings |

★ = suggested first. The **jar** most of all: it makes every world somewhere to collect from and every other somewhere to bring it.

To settle for each: which worlds don't allow it (small and boats near the Maze, Thimblewick and Stillglass, whose secrets or edges they
could spoil), whether it wears out, and a limit so a crowd can't drown a place in fog or paint.

### Buffs (liked 2026-12-25; numbers ⬜)

Suggested: one at a time, 5 to 10 minutes, from food and drink, better when shared, and never one that gives away a world's secret.

| Buff | What it does |
|---|---|
| Spring in your step | you walk a little faster |
| Steady hands | the fishing ring is a little slower |
| Lucky water | odds and ends come up more often |
| Strong arms | one more wood from a tree |
| Keen eyes | things to pick up glint from further off |
| Warm glow | a soft light about you, in dark worlds and pretty ones |
| Good company | shared with a friend: your companions play together |

## What the code said before any of this (2026-12-25)

- **Outfits.** Everything in the creator is free. Selling a piece people can already wear would take it away from them, so the
  suggestion is to sell only NEW pieces. Each needs modelling in `art-src/rig3d/player.blend`. Unlocks exist on the server
  (`Server.Look`), but the client never hears of them and would draw an owned, locked piece as the default: that comes first.
- **The house's furniture is not stored.** It comes from the template, so an empty template would empty every house already built.
  The suggestion is to give each of those owners today's furniture as items, already in place.
- **Furnishing** can follow the nook: set spots, each with choices, now limited to what you own. Collision has to follow the piece.
- **Rods.** Nothing about a rod is per rod; everything assumes item 10. The numbers to vary are already the server's.
- **Selling.** There is no general "buy this for that many coins". The pedlar's purchase is the closest thing to build on.
- **Only one buff exists** (drowse-tea, which helps your companion nap), and only on the client. The server doesn't check walking speed.
- **Coins.** Fishing pays very roughly 20 coins a minute (an estimate). Most other income is 3 to 5 once a day. **The hunt and the maze
  pay up to 10 each time the client says they were finished, with no limit on the server.** That matters more once coins buy more.
- **Players can't trade with each other yet.** The server has the rules (`Server.TradeSession`), but nothing in the game reaches them.

## Order of work (suggested)

1. ✅ The look, and one real view in the game.
2. ✅ The layout: all three terraces, with keepers inside and stepping out.
3. ✅ A general shop on the server, and the two coin limits.
4. ✅ The shops, the items, furnishing and clothes.
5. ✅ In place of the old Bazaar (2026-12-26).
6. The owner plays it for a while. Then: prices, and whether companions get outfits or worlds get touched in new ways.
