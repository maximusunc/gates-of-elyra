# The shops kit

The plumbing under the Bazaar's 16 shops and everything they sell (`docs/bazaar-revamp-design.md`). It works in every world.
What an item *is* lives in data; what it *does* lives in one file on each side, found by name, so adding one never touches a
shared list.

## An item (data)

`server/priv/items/<group>.json`, read by `Server.Catalog` when the server compiles, seeded with the rest.

| field | |
|---|---|
| `id` | 2000 to 3999, never reused |
| `key` | lower_snake_case, 24 letters at most. Its icon is `assets/sprites/items/<key>.png` |
| `name`, `desc` | what the bag says |
| `category` | `tool`, `toy`, `bait`, `food`, `fish`, `material`, `wing`, `rare_wing`, `trinket`, `furniture`. The bag groups by it (`BagPanel.GROUPS`) |
| `color` | `[r, g, b]`, 0 to 1 |
| `use` | what Use does with it: the name of its code on both sides |
| `sell` | what a shop that buys its whole category pays |
| `source` | where it's found, if no shop makes it (a test checks that everything can be come by) |
| `attrs` | whatever its own code needs. The client is sent all of it (`item["attrs"]`), so **the client keeps no copy of a number** |

## A shop (data)

`server/priv/shops/<id>.json` (`Server.Shops`): `entries` (what it makes or sells), `buys` (`prices` by key, whole `categories`).
Where it stands is its world's spec: `"shops": [{"id", "at": [x, y], "name", "keeper", "gone"}]`. One window serves them all
(`ShopPanel`, a grid of pictures with one big button), one director opens it (`ShopDirector`). Events: `shop_open` -> `shop`; `shop_buy` -> `shop_done` or `shop_refused`;
`shop_sell` -> `sold` or `shop_refused`. Every deal is one ledgered transaction, at the counter, with the keeper in. A test checks
that no shop makes anything that sells for more than it cost.

**Keepers step out** by the shared clock (`KeeperRounds`, `Server.KeeperRounds`, one set of vectors): nothing is sent, the server
refuses while they're gone, the client leaves their sign to read.

## An item that does something

**Client:** `gates-of-elyra/scripts/presentation/mechanics/items/<use>.gd`, extending `ItemDirector` (read its header: it lists every
call). `ItemsDirector` finds it, gives it the Use button while its item is in the hand, and shares:

- `items.held_view()`: what's drawn in your hand (`HeldItemView`; `.play("swing" | "poke" | "lift" | "shake")`, `.tip()`).
- `ItemsDirector.count(key)`: how many you carry.
- `items.is_down(id)`: whether a thing in this world is used up until it grows back.
- `items.using(key, phase, at, n, color)`: tells friends what you're doing. Theirs arrive at `on_peer(peer_id, avatar, using)`;
  `items.view_of(avatar)` is what's in their hand. Bump `n` to say "again". Call `items.show_using({})` when you stop.
- `kit`: the world (`WorldKit`: player, companion, scenery, `hint`, `now_ms`, ...). Things people walk round go in `kit.scenery`.

The picture in the hand is `assets/sprites/items/held/<key>.png`: 2 picture pixels to a game pixel, pointing up, gripped at the
middle of its bottom edge. If a picture isn't enough, extend `HeldItemView` at `scripts/presentation/held/<key>.gd`.

**Server:** `server/lib/server/items/<use>.ex` with `use Server.ItemHook, use: "<use>"`. The client's
`Net.send_item("<use>", "strike", {...})` arrives at `handle("strike", payload, ctx)`; what it pushes arrives at
`Net.item_event("<use>", event, payload)`. Actions are `Server.WorldHook`'s, plus `{:harvested, id, left_ms}`.

The server decides everything that gives anybody anything. Check, every time: they own the item (`holds?/2`), the world allows it
(`allowed?/2`; a spec opts out with `"items_off": ["<use>"]`), they're standing where it happens (`ctx.pos`, never the payload), it
isn't used up (`Server.Harvest.down?/2`, then `take/3`), and they aren't sending faster than the thing can be done (`paced/3`).
Then `give/4`, with `:inventory` among the actions.

**Where things are to be found** must come out the same for the server and every screen. Either it's in the world's spec (trees,
ponds, props), or it's a pure function of the spec and the shared clock or a node's name, written on both sides and held to one file
of test vectors in `gates-of-elyra/tests/world_fixtures/`.

**Effects** (`Server.Effects`): one small effect at a time per player (`start/3`, `active?/2`). Whoever's rules an effect touches asks.

## Rules for all of it

- Cosy. Nothing is lost by failing, nothing hurries, nothing is needed to finish anything.
- A tool shows it's useful: `ready_to` says a plain word ("Strike"), and when it can't, what to look for ("Find a rock").
- Friends see it, and your companion takes an interest (`companion.glance_toward`, `delight_at`, `note_moment`).
- Pure rules in `scripts/world` with a test; a server test for every reward; one smoke test of the whole thing.
- Cheap: nothing per frame but what's in the hand; look around on a slow timer or when you've moved; redraw only what moves.
- Trying it: a local server with `dev_tools` (on in dev, or `DEV_TOOLS=1` for a player who may use Developer mode) lets Developer mode's **Fill my bag** give the makings of
  everything, and 500 coins.
