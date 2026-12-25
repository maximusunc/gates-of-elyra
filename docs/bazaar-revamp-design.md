# The Bazaar revamp: working design

A new look, keepers inside their stalls, and shops that really sell things. Every item here is the owner's decision; nothing gets
built until it's confirmed in words.

**Legend:** ✅ decided · 🔶 partly decided · ⬜ open

## Decisions (2026-12-25)

- 🔶 **B-1, the look.** Redrawn like the other worlds. The owner asked to see samples before committing to anything (below).
- ✅ **B-2, fewer stalls.** Down from 49 (about 16 suggested), each a different shop.
- ✅ **B-3, keepers stand behind or inside their stalls,** so it's clear who is selling and who is walking about.
- ✅ **B-4, a keeper sometimes steps out, and then you can't buy from them** for a few minutes, never for too long.
- 🔶 **B-5, what's for sale.** Yes to things for the home, new outfits for the player, different rods and other tools. Maybe player
  buffs. Outfits for companions: the owner is thinking about it. The catalogue below is a draft to mark up.
- ✅ **B-6, players furnish their own homes.** Suggested by the owner ("maybe"): the house starts empty except for what holds
  your secrets, and you furnish the rest. ⬜ How that treats a house somebody already has.
- ✅ **B-7, players do not sell from the travellers' pitches.** They stay a display.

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

## B-4: stepping out (suggested rules)

- On the shared clock, so it is the same for everyone, and the server refuses a sale while the keeper is out.
- Away 1 to 3 minutes, at most once in 20 minutes. Today's longest trip is about two and a half.
- A card on the counter says roughly how long ("Back soon, gone for tea"), and you can go and find them in the lane.
- Never two shops that sell similar things at once, and nobody leaves on market day (already so).
- Today a trade keeper hurries back when you come within 90 px, and trade never waits on them. Both would change.

## B-5: a first draft of the shops (⬜ all of it)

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

### Buffs (⬜)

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

## What the code says today (checked 2026-12-25)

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

1. The look: choose one, then one real view in the game, to judge.
2. The layout: fewer stalls, keepers inside, stepping out.
3. A general shop on the server, and the two coin limits.
4. The shops, a few at a time: rods first, then the home (with furnishing), then outfits, then tools and buffs.
