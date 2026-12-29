# The world kit

Dozewood is the bar for every world (CLAUDE.md, "The bar for every world"). Its "living in the wood" pieces were
built for Dozewood alone. This kit makes the ones that generalise cheaply switchable from **any** world's spec, so
deepening a world is mostly:

1. writing blocks into the world's spec (`tools/gen_<world>_world.py`, which writes both
   `server/priv/world_seeds/<world>.json` and `gates-of-elyra/tests/world_fixtures/<world>.json`);
2. making that world's own art and sounds (its `gates-of-elyra/tools/gen_<world>.py` and `tools/pixelart/<world>.py`);
3. if the world needs something of its own, adding **one new file** on each side (a world director and a server
   hook), found by name. No shared file grows a line per world.

Nothing here is a new mechanic. Every piece is one Dozewood already had, and Dozewood behaves exactly as before:
every new key has a default that is Dozewood's.

The throwaway test world `kit_test` switches every piece on at once. Read it as a worked example:

- spec: `gates-of-elyra/tests/world_fixtures/kit_test.json`
- client test: `gates-of-elyra/tests/smoke_world_kit.gd`
- example world director: `gates-of-elyra/scripts/presentation/mechanics/worlds/kit_test.gd`
- server tests: `server/test/world_kit_test.exs`
- example server hook: `server/test/support/kit_test_hook.ex`

Contents:

- [At a glance](#at-a-glance)
- [Items a world adds](#items-a-world-adds)
- [Pickups that grow back](#pickups-that-grow-back)
- [Sitting and gestures](#sitting-and-gestures)
- [A gathering fire](#a-gathering-fire)
- [Chimes](#chimes)
- [Lamps anyone can light](#lamps-anyone-can-light)
- [A shared bed (the garden)](#a-shared-bed-the-garden)
- [Brewing at a kettle](#brewing-at-a-kettle)
- [A daily find](#a-daily-find)
- [Day rules (DayClock)](#day-rules-dayclock)
- [What stays Dozewood's, and why](#what-stays-dozewoods-and-why)
- [Your own world director](#your-own-world-director)
- [How to run things here](#how-to-run-things-here)
- [Warnings](#warnings)

---

## At a glance

| Piece | Spec block | Server | Client | Per-frame cost |
|---|---|---|---|---|
| A world's own items | `items` | `Server.WorldItems` | `ItemIcon` (sprite fallback) | none |
| Pickups that grow back | `pickups` (+ `regrow_seconds`) | `Server.Harvest` | `HarvestDirector` | none (static nodes) |
| Sitting | `seats`, `sit_lines` | none (pure position) | `SeatDirector`, `SeatLogic` | cached; a grid lookup on move |
| Gestures while seated | `hangout.gestures`, `hangout.hum` | `Server.Gestures` | `HangoutDirector`, `GestureBar` | none |
| A gathering fire | `hangout.fire` (+ `look`) | none (pure, from who is seated) | `FireCircle`, `FireView` | ~40 rects at 15 fps, on screen only |
| Chimes | `hangout.chimes` (+ `look`) | `Server.Gestures` (`chime`) | `ChimesView` | redraw at 8 fps while one swings |
| Lamps | `hangout.lamps` | `Server.Lamps` | `LampRound`, `LampDirector` | a pass over the lamps every 0.25 s |
| A shared bed | `hangout.garden` | `Server.Garden`, `Server.GardenBed` | `NightGarden`, `GardenDirector`, `GardenView` | a sprite touched only when a stage changes |
| Brewing | `hangout.tea` | `Server.Tea` | `TeaDirector` | none |
| A daily find | `hangout.daily_finds` | `Server.DailyFinds` | `DailyFindDirector` | a look every 0.5 s, only after you've moved |
| Day rules | inside the blocks (`rule`) | `Server.DayClock` | `DayClock` | none (pure) |
| Your own director and hook | none | `Server.WorldHook` | `WorldKitDirector`, `WorldKit` | yours |

Every piece is optional and independent. A missing block means the piece is off.

---

## Items a world adds

**What:** a world's small things of its own (a petal, a shell, a pebble), declared in its spec instead of a new item
module per world. They are seeded as item definitions with the worlds (`Server.Seeds` -> `Server.WorldItems.seed/1`).
The fishmonger buys them for `sell` coins each. They can be picked up (`pickup`), brewed (`hangout.tea.ingredients`),
planted (`hangout.garden.seed_items`) or paid by a daily find (`item`).

```json
"items": [
  {"id": 1080, "key": "eb_cockle", "name": "Cockle Shell", "category": "material",
   "color": [0.92, 0.84, 0.74], "sell": 1, "pickup": "a cockle shell"},
  {"id": 1081, "key": "eb_sea_pink", "name": "Sea Pink", "category": "material",
   "color": [0.95, 0.62, 0.74], "sell": 1, "pickup": "a tuft of sea pinks"}
]
```

- `id`: from your world's block (table below). It must be 1000..9999 and never a built-in's. `key`:
  lower_snake_case, starting with your world's two letters. Both must be unique across every world: the server
  refuses to boot if two worlds claim one (`Server.WorldItems.check_unique/1`), and
  `world_kit_test.exs` checks the committed seeds.
- `category`: `material`, `trinket`, `food` or `drink` (a drink goes on the hotbar and is sipped while seated, by
  `TeaDirector` and `sip_tea` with its key, like drowse-tea; its look is in `data/drinks.json`). `color`: the tint of its fallback icon and its pickup.
- At most 32 items per world. Bad entries are dropped silently (`from_core/1`), so test yours.

**Art:** `gates-of-elyra/assets/sprites/items/<key>.png`, a small (16 to 24 px) icon. `ItemIcon` draws it in the bag,
on the hotbar and on the ground, scaled to fit. Without one you get a tinted circle. The whole folder is pinned in
the base download (`tools/packs/packs.json`, `pin_base`), because items show in the bag in every world. Keep them
tiny. Make them with your world's pixel-art generator (save into `assets/sprites/items/`), then run
`godot --headless --path gates-of-elyra --import`.

**What a felled tree gives:** wood, unless your world says it's one of its own items: `"felled": {"gives": "dz_feather", "says": "Feathers
everywhere!"}` (`Server.Harvest.felled_item/1`; Dozewood). A tree given a `stuffing` picture lets it out as it's chopped (`TreeView`).
Give it a buyer (`server/priv/shops/`). Fences, stalks and crystals still can't be chopped at all.

**Item id blocks** (20 each; ask before going past yours):

| World | Prefix | Ids | World | Prefix | Ids |
|---|---|---|---|---|---|
| bobbledown | `bd_` | 1000-1019 | loftreach | `lr_` | 1220-1239 |
| clickton | `ck_` | 1020-1039 | maze | `mz_` | 1240-1259 |
| dozewood | `dz_` | 1040-1059 | nocthollow | `nh_` | 1260-1279 |
| drifthallow | `dh_` | 1060-1079 | ohmstead | `oh_` | 1280-1299 |
| ebbmere | `eb_` | 1080-1099 | riverbank | `rb_` | 1300-1319 |
| farmeadow | `hz_` | 1100-1119 | steamhollow | `sh_` | 1320-1339 |
| glintwold | `gw_` | 1120-1139 | stillglass | `sg_` | 1340-1359 |
| glyphfall | `gf_` | 1140-1159 | the-ruin | `ru_` | 1360-1379 |
| hollowsong | `hs_` | 1160-1179 | thimblewick | `tw_` | 1380-1399 |
| lanternfold | `lf_` | 1180-1199 | underroot | `ur_` | 1400-1419 |
| lingerlong | `ll_` | 1200-1219 | vale | `va_` | 1420-1439 |
| | | | bazaar | `bz_` | 1440-1459 |

The test world uses 9901 and 9902. Dozewood's herbs (245-248) and the other built-ins stay where they are.

**Tests to copy:** `world_kit_test.exs` ("a world's items: validated, ...", "two worlds can't claim one item id or key").

---

## Pickups that grow back

**What:** things lying about that anyone can pick up (examine or tap one). They are gone for everyone, then back
after a while. This was already general (the Riverbank's stones, Dozewood's herbs). Now it takes a world's own items
and a per-pickup regrow time.

```json
"pickups": [
  {"id": "eb_cockle_1", "kind": "eb_cockle", "position": [420, 180], "regrow_seconds": 240},
  {"id": "eb_cockle_2", "kind": "eb_cockle", "position": [460, 210]},
  {"id": "eb_stone_1", "kind": "stone", "position": [500, 160]}
]
```

- `kind`: a built-in (`stone`, `driftwood`, Dozewood's three herbs), or one of your `items` that has a `pickup`.
- `regrow_seconds` (5 .. 86400): this one's time away. Without it, the shared `PICKUP_REGROW_SECONDS` (3 min).
- The label in the examine bubble is the item's `pickup`. Picking one up says "You pick up <pickup> (you have N)",
  plus `hangout.tea.lines.first_herb` once a visit if your world has a kettle.
- The server checks it's a pickup of this world, that you're beside it and that it's there (`Server.Harvest`).

**Art:** on the ground, the item's sprite (`assets/sprites/items/<key>.png`) over a faint pale glow, or a tinted
circle. **Cost:** one static node per pickup in Scenery, redrawn only while it fades.

**Tests:** `world_kit_test.exs` ("pick up a world's own item; it grows back on its own time"), `smoke_harvest.gd`,
`smoke_world_kit.gd`.

---

## Sitting and gestures

**What:** seats anywhere (benches, logs, stones, hammocks). Use near a free one says "Sit". Being seated is a pure
function of standing still on the seat's anchor (`SeatLogic`), so friends see you sitting with no message sent. While
seated, the gesture bar offers the world's gestures, seen by everyone over your avatar. This was already general
(Lingerlong and Dozewood both use it).

```json
"seats": [
  {"id": "eb_fire_log_a", "at": [300, 400], "face": [0, -1], "off": [300, 414]},
  {"id": "eb_fire_log_b", "at": [330, 400], "face": [0, -1], "off": [330, 414], "pose_lift": -4},
  {"id": "eb_hammock", "at": [600, 200], "face": [1, 0], "off": [600, 220], "pose": "lie"}
],
"sit_lines": ["You sit down on the warm sand.", "You sit a while and watch the water come and go."],
"hangout": {
  "gestures": ["wave", "yawn", "hum"],
  "hum": {"sounds": ["res://assets/audio/eb_hum_0.ogg"], "volume_db": -16}
}
```

- `at`: where you sit; `face`: the way you face; `off`: where you step off to. `pose` is `"sit"` (default) or
  `"lie"`. `pose_lift` and `pose_clip` tune where the body sits on the art (see `SeatLogic`).
- `hangout.gestures`: any of `wave`, `yawn`, `hum`. The server relays only the kinds the spec offers. A new kind would
  need new glyph art (`GestureFx`, `EmoteGlyphs`, `HudIcons`, `GestureBar.LABELS`), so it isn't in the kit.
- A yawn near your companion is catching. A hum plays one of `hum.sounds` (see [Chimes](#chimes) for making them).

**Tests to copy:** `smoke_hangout.gd`, `test_seat_logic.gd`.

---

## A gathering fire

**What:** a fire ringed by seats. It burns brighter the more people sit round it, then slowly back down after they
go (`FireCircle`, pure, worked out from who is drawn seated, so nothing is sent). The dreams of the sitters'
companions drift up in its smoke. That last part only happens in a world where companions dream (Dozewood's naps);
anywhere else the smoke is just smoke. `look` re-skins it: a blue spirit-fire, a brazier of embers with no smoke,
a glowing stone with no flames.

```json
"hangout": {
  "fire": {
    "id": "eb_driftwood_fire", "center": [315, 380], "seat_prefix": "eb_fire_log_",
    "embers": 0.22, "per_sitter": 0.26, "rise_seconds": 6.0, "fall_seconds": 45.0,
    "node_name": "DriftwoodFire",
    "look": {
      "colors": {"core": [1.0, 0.95, 0.8], "mid": [1.0, 0.7, 0.4], "outer": [0.9, 0.45, 0.3],
                 "tip": [0.6, 0.3, 0.4], "glow": [1.0, 0.7, 0.45], "smoke": [0.75, 0.78, 0.85]},
      "flames": true, "sparks": true, "smoke": true, "scale": 1.0, "glow_scale": 1.0
    },
    "lines": {"sit": "You sit by the driftwood fire. The sea is loud and the fire is louder."}
  }
}
```

- The seats whose ids start with `seat_prefix` are the fire's (define them in `seats`).
- `lines.sit` is said once a visit when you first sit at it. Dozewood's `no_dream` nudge is used only when present.
- `look`: any colour missing keeps Dozewood's. `flames` / `sparks` / `smoke`: `false` leaves that part out.
  `scale` (0.3..3) sizes the flames, `glow_scale` (0.3..3) the pool of light.
- **Art:** the pit or brazier under it is an ordinary prop (your world's art, with a `prop_lights` entry if it should
  glow when cold). The flames, sparks, smoke and light are procedural.
- **Hooks:** `kit.hangout.fire_view()` (the `FireView`), `kit.hangout.fire_seats()`.
- **Cost:** a few dozen 1 px rects at 15 fps, and nothing at all while off screen (`ViewCull`).

**Tests to copy:** `test_fire_circle.gd`, `smoke_hollow_fire.gd`, `smoke_world_kit.gd` ("re-skinned").

---

## Chimes

**What:** hanging tubes. Tap one, examine it, or Use near them ("Ring"), and it rings for everyone in the world
(`chime` -> `chimed`, `Server.Gestures`). Pick every note from your world's music's key (pentatonic is safest), so
anything played together sounds right.

```json
"hangout": {
  "chimes": {
    "at": [240, 360], "count": 5, "spacing": 8, "reach": 40, "label": "a shell chime",
    "sounds": ["res://assets/audio/eb_chime_0.ogg", "res://assets/audio/eb_chime_1.ogg",
               "res://assets/audio/eb_chime_2.ogg", "res://assets/audio/eb_chime_3.ogg",
               "res://assets/audio/eb_chime_4.ogg"],
    "volume_db": -14,
    "look": {"wood": [0.5, 0.45, 0.4], "wood_lit": [0.7, 0.62, 0.55], "metal": [0.95, 0.9, 0.85],
             "metal_dark": [0.7, 0.62, 0.6], "gleam": [1.0, 0.95, 0.85], "thread": [0.9, 0.88, 0.8, 0.8]}
  }
}
```

**Sounds:** `gates-of-elyra/tools/gen_chimes.py` now takes a prefix and notes (MIDI numbers). Its defaults are still
Dozewood's, so running it with no options rewrites Dozewood's files unchanged. Give your own prefix:

```
python3 gates-of-elyra/tools/gen_chimes.py --prefix eb --notes 62,64,66,69,71 --hums 50,54,57
```

This writes `assets/audio/eb_chime_<i>.ogg` and `eb_hum_<i>.ogg`. It needs numpy and ffmpeg with libvorbis. Commit
the `.ogg` files, then run `--import`. **Cost:** nothing until one swings, then a redraw at 8 fps.

**Tests to copy:** `smoke_hollow_fire.gd` (chimes section), `smoke_world_kit.gd`.

---

## Lamps anyone can light

**What:** props that rest dim. A touch lights one (tap, examine, or Use beside it), and it stays warm **for everyone
in the world** for a while, then eases back. Touching a warm one tops it up. The server decides
(`light_lamp` -> `lamp_lit`, `Server.Lamps`, ETS). Your companion notices a dim one now and then. Now any prop types,
any words.

```json
"hangout": {
  "lamps": {
    "types": ["eb_tide_lantern", "eb_glow_buoy"], "reach": 44, "notice": 150, "warm_seconds": 300,
    "label": "a tide lantern", "verb": "Light", "icon": "paper_lamp",
    "lines": {"first": "The lantern catches. It will burn a while, for anyone on the flats.",
              "lit": ["It glows warm.", "Someone will be glad of it."],
              "warm": "It's warm already. Your touch keeps it so a while longer.",
              "far": "Walk up to it to light it."}
  }
}
```

- `type` (one) and/or `types` (several): the prop types that are lamps. Every prop of those types in `props` is one.
- `warm_seconds` (30..3600): how long one stays warm. Without it, the shared `LAMP_WARM_SECONDS` (10 min).
- `label`: the examine bubble's name, unless the prop has its own `label` and `lore` (then that entry is tagged
  instead). `verb` is Use's word and `icon` an `ItemIcon` key.
- **Art:** the lamp is your prop's sprite. Its light comes from your art block's `prop_lights.<type>`: `radius`, `y`
  and `alpha` for the dim glow, plus a `warm` block (`radius`, `alpha`, `color`, `flicker`, and optionally `core`
  and `core_radius` for a glow inside the paper). Copy Dozewood's from `tools/gen_dozewood_world.py`.
- **Hooks:** `kit.world_art.set_prop_warm(...)`, `prop_warmth(index)`.
- **Cost:** every 0.25 s, a pass over the lamps (to dim what ran out, and only after you've moved, to find one in
  reach). The light eases only for lamps that are changing.

**Tests to copy:** `test_lamp_round.gd`, `smoke_lamps.gd`, `lamps_test.exs`, `world_kit_test.exs` ("lamps: ...", "lamps of the world's types, ...").

---

## A shared bed (the garden)

**What:** a small shared bed. By an empty spot with two of the seed items, Use says "Plant". The server takes them
(a ledgered sink) and records the planting (`Server.GardenBed`, persisted in `garden_plantings`). A sprout shows for
everyone, grows, **opens after an hour** into one of the bed's kinds, stays open 20 hours, wilts, and the spot frees.
One seed a player a UTC day. Each planting has a tag with the planter's name. The stage is a pure function of the
planting time and the server's clock (`NightGarden`, `Server.Garden`), so nothing is sent as it grows.

```json
"hangout": {
  "garden": {
    "id": "eb_dune_bed", "center": [-120, 160], "label": "the dune bed",
    "spots": [[-140, 160], [-120, 160], [-100, 160], [-130, 172], [-110, 172]],
    "herbs": 2, "seed_items": ["eb_sea_pink", "eb_cockle"], "reach": 30, "notice": 160,
    "kinds": ["thrift", "sea_holly", "samphire"],
    "atlas": "res://assets/sprites/eb_garden.png", "frame": [16, 24], "foot": [9, 21],
    "names": {"thrift": "sea thrift", "sea_holly": "sea holly", "samphire": "samphire"},
    "lore": {"thrift": "Pink pompoms on wiry stems, nodding in the wind."},
    "glows": {"thrift": [1.0, 0.8, 0.9]},
    "lines": {"empty": "An empty spot in the dune bed. Two things from the flats make a seed.",
              "need": "Bring two things from the flats (sea pinks, cockles) and plant one here.",
              "planted": "You press the seed into the sand and push a little tag in beside it.",
              "today": "You've planted one today."}
  }
}
```

- `seed_items`: the item keys a seed is made of (any mix, `herbs` of them). Without it, Dozewood's herbs.
- `kinds`: the server picks one per planting. `names` and `lore` are what examine says. The full set of `lines` keys
  is in `tools/gen_dozewood_world.py` (`HANGOUT["garden"]`).
- **Art:** an atlas with **a row per kind, a column per stage** (sprout, leafy, bud, open, wilted), each `frame` px,
  with the plant's foot at `foot`. Dozewood's is `assets/sprites/pillow/blooms@3x.png`; `garden_frame()` in `tools/pixelart/dream_book.py` draws one in code. The bed under it (soil, a
  border) is an ordinary prop.
- Dozewood also presses an open flower into the Dream-book. That stays Dozewood's.
- **Cost:** one `Sprite2D` per spot, touched only when its stage changes.

**Tests to copy:** `test_night_garden.gd`, `smoke_garden.gd`, `garden_test.exs`, `world_kit_test.exs` ("the garden and the kettle take the world's own items").

---

## Brewing at a kettle

**What:** a kettle over the fire. With two ingredients, Use says "Brew" and the server makes a cup onto your hotbar
(`brew_tea`, one ledgered transaction). The kettle is drawn by `FireView` (`set_kettle`), so the world needs a
[gathering fire](#a-gathering-fire). Only **what goes in the pot** generalises:

```json
"hangout": {
  "tea": {"kettle": [315, 360], "reach": 72, "herbs": 2, "ingredients": ["eb_sea_pink"],
          "lines": {"brewed": "The kettle sings. You pour a cup of %s.", "need": "Bring it two sea pinks.",
                    "first_herb": "Two of these would brew a cup at the kettle."}}
}
```

**The product is still drowse-tea** (item 248). Its sip (sitting anywhere), its steam and saucer, its flavour of the
day (`TeaAlmanac`) and its effect (your companion naps sooner, which only matters in Dozewood) are all drowse-tea's.
A different drink would be a new item with its own effect, art and almanac. That is a new mechanic, so it is **not
in the kit**. Use brewing in another world only if a cup of drowse-tea fits there. Otherwise, make the brewing
part of your world director (gather, then a daily find or a world hook that pays).

**Tests to copy:** `smoke_tea.gd`, `tea_test.exs`, `world_kit_test.exs` (the same test as the garden's).

---

## A daily find

**What:** a small something waiting at a few places, worth a few coins (and maybe one of your items) **once a UTC
day** per player. It generalises Dozewood's dream-lantern and the Sleepwalker's gift, which keep their own messages.
The server checks everything it honestly can:

- the world has this find, and the spot is one of today's (`rule`, from `DayClock`);
- you're standing at it, by the server's own last-known position;
- the day's ledger row isn't there yet. The correlation id is fixed per player, world, find, day (and spot), so no
  new table is needed.

```json
"hangout": {
  "daily_finds": [
    {"key": "tide_glass", "spots": [[400, 120], [900, -300], [-200, 640], [60, 900]],
     "rule": {"mode": "shuffle", "per_day": 1, "salt": 14},
     "reach": 60, "coins": 3, "item": "eb_cockle", "count": 1, "per": "day",
     "label": "a glint of sea-glass", "lore": "Smoothed by the tide, and left just where you'd look.",
     "item_name": "a cockle shell",
     "look": {"sprite": "res://assets/sprites/eb_tide_glass.png", "foot": [6, 10]},
     "show": "always", "notice": 180,
     "lines": {"given": "You pocket the sea-glass. %d coins{item}.",
               "already": "You've had today's. The tide will leave another tomorrow."}},
    {"key": "fox_cache", "spots": [[-600, 300]], "coins": 2,
     "rule": {"occasional": {"every": 5, "salt": 3}},
     "show": "together", "show_within": 120, "companion_within": 160,
     "label": "a little cache", "look": {"icon": "coin", "size": 14, "glow": [1.0, 0.9, 0.6]},
     "lines": {"found": "Your companion paws at the sand: something is buried here."}}
  ]
}
```

**Server keys:**

- `key`: lower_snake_case, unique in the world. `spots`: up to 32.
- `rule`: which spots are live today ([Day rules](#day-rules-dayclock)). Without one, every spot is live.
- `reach`: how near you must stand (default 70, at most 200).
- `coins` (0..20), `item` (an item key, built-in or yours) and `count` (1..5): the payout. Keep it small, like
  Dozewood's 3 to 5 coins. A find that pays nothing writes no row.
- `per`: `"day"` (once per find a day, whichever spot) or `"spot"` (once per spot a day).

**Client-only keys:**

- `label` and `lore`: the examine bubble's name, and what Examine says.
- `look`: either `sprite` (a res path) and `foot`, or `icon` (an `ItemIcon` key; default the item's key, else `coin`),
  plus optional `size` and `glow`.
- `show`:
  - `"always"` (default): there while it's live;
  - `"near"`: appears when you come within `show_within`;
  - `"together"`: appears when you **and** your companion come by. This is the delegation-friendly one: put it
    where your companion leads you.
- `verb` and `icon`: what Use says (default "Take").
- `notice`: your companion notices a shown one this near you, now and then (0 turns it off).
- `lines`: `found` (when a hidden one appears), `given` (`%d` is the coins, `{item}` becomes " and <item_name>"),
  `already`, `not_today`, `away`.

**Channel:** `daily_find` `{key, spot}` -> `daily_find_ok` `{key, spot, coins, item, count, balance}` (then
`inventory` if an item came) or `daily_find_refused` `{key, spot, reason}`. The reason is one of `no_find`,
`not_today`, `away`, `given` or `too_soon`.

**What only your screen knows** (a companion led you there, a night only you see) is not checked. That's why payouts
stay small.

**Art:** a small sprite (or nothing: the icon fallback). **Cost:** every 0.5 s, only after you've moved 6 px, a pass
over today's live spots. Every 30 s, a check for a new UTC day. The views are static.

**Tests to copy:** `world_kit_test.exs` ("daily finds: parsed, today's spots, judged", "a daily find: paid once a
day, ..."), `smoke_world_kit.gd` (`_daily_checks` onward).

---

## Day rules (DayClock)

Everyone sees the same thing because it's a pure function of the UTC day. `DayClock` (GDScript,
`scripts/world/day_clock.gd`) and `Server.DayClock` (Elixir) are twins held to the same vectors
(`tests/test_day_clock.gd`, `server/test/day_clock_test.exs`). Odd Nights now runs on it
(`occasional(day, 6, 2, 0)`), unchanged.

- `day_of(unix_ms)`: the UTC day number.
- `occasional(day, every, kinds, salt)`: exactly one day in each block of `every` is odd, with a hashed kind. Returns
  -1 or a kind index. Different `salt`s give unrelated calendars.
- `rotate(day, n, per_day)`: `per_day` of `n` in turn.
- `shuffle(day, n, per_day, salt)`: `per_day` of `n`, freshly shuffled each day.
- `pick(day, n, rule)`: what a `rule` block means. `{"mode": "every"|"rotate"|"shuffle", "per_day": k, "salt": s}`,
  optionally with `"occasional": {"every": e, "salt": s2}` (only on odd days; nothing otherwise).

Use it in your own director for anything that should be "today's": which pool is warm, which creature visits, whether
tonight is strange. Never announce an occasional day.

---

## What stays Dozewood's, and why

Each of these is woven into Dozewood's own story or needs art and data that only make sense there. Generalising them
would mean inventing a new mechanic per world, which the kit doesn't do. Build your world's own version in its
director, reusing the kit's pieces:

- **Nooks and their activities** (claiming a cottage, arranging it, reading, knitting, whittling, watching the night).
  The claim is held by the channel's process lifetime and grace (`Server.NookWood`), the layout and choices are
  authored for the tree-hollow cottages, and the activities have their own books, yarns, carvings, first-person sky
  and server-counted work. Each world's "place of your own" should be its own idea.
- **The Nightly Dream, Shared Dreams and the Moon-Hollow:** these come from the companion's naps (`DreamGate`),
  which are Dozewood's secret. Use a daily find (with `"show": "together"`) for "go there together and something is
  waiting".
- **Odd Nights' creatures, the Sleepwalker and the lantern-whale:** bespoke art and paths. The clock rule is
  generalised (`DayClock.occasional`); the creatures are not.
- **Deep Night and moon-flowers:** a per-screen sky shift tied to the hammocks, plus the Dream-book. The book is
  Dozewood's journal tab.
- **Drowse-tea as a drink:** see [Brewing](#brewing-at-a-kettle).
- **New gesture kinds:** these need glyph art in four places.

---

## Your own world director

For whatever your world needs beyond the kit, add **one file per side**. No shared file changes.

### Client: `scripts/presentation/mechanics/worlds/<world_id>.gd`

`<world_id>` is the spec's short name ("ebbmere", "the-ruin"). `world_controller` loads that file by name when you
enter the world (`_configure_kit`), after every shared piece is configured, and drops it on the next hop.

```gdscript
extends WorldKitDirector

var send_ring: Callable = func() -> void: Net.send_world("ring")   # a test swaps in its own

func kit_setup(k: WorldKit) -> void:
	super.kit_setup(k)
	Net.world_event.connect(_on_world_event)    # dropped with the node on a hop

func configure(data: Dictionary) -> void:
	# read your own spec block, lay out views in kit.scenery, append entries to kit.interactables
	pass

func update(delta: float) -> void:
	pass   # cheap! a timer, then real work only when something changed

func on_entry(entry: Dictionary) -> bool:
	return false   # true when a tap/Examine was yours

func place_action() -> Dictionary:
	return {}      # { verb, icon, rank } when Use should be yours here (answer from a cache); add `last: true` if anything
	               # usable in the player's hand should come first, toys and instruments too

func place_look() -> void:
	pass           # work that answer out again now: asked as you walk while Use is yours, so it lets go when you leave

func place_use() -> void:
	pass

func _on_world_event(event: String, payload: Dictionary) -> void:
	pass   # your hook's pushes, "w:" stripped
```

`WorldKit` (the `kit`) gives you:

- the scene: `host`, `player`, `companion`, `presence` (friends' avatars), `scenery` (the y-sorted layer),
  `world_art` (the flat layer, its props and their lights), `style`, `seats`, `hangout`, and `interactables` (the
  examine list itself);
- helpers: `hint(text)`, `wallet(balance)`, `invalidate_nearest()` (after flipping an entry's `_taken`), `now_ms()`
  and `today()` (the server's clock, the UTC day).

The kit's own `DailyFindDirector` is written the same way: read it as a second example.

**Interactable entries** are dictionaries: `pos`, `label`, `id`, `tags`, `kind`, `render_index` (-1 for none),
`lore`, `affordances`, `form_effects`, `flare`, plus a key of your own to recognise in `on_entry`. Optional keys:

- `reach`, and `prompt` (the bubble names an action);
- `_taken: true` hides the entry from the bubble and taps.

**Pure rules** go in `scripts/world/<name>.gd` (no nodes, state in and out) with a test in `tests/test_<name>.gd`,
registered in `tests/run_tests.gd`. That one line in `run_tests.gd` is the only shared line you need. Anything the
server also checks gets an Elixir twin held to the same vectors, like `DayClock`.

### Server: `server/lib/server/worlds/<world>.ex`

```elixir
defmodule Server.Worlds.Ebbmere do
  use Server.WorldHook, world: "ebbmere"

  @bell {400, 120}

  @impl true
  def handle("ring", _payload, ctx) do
    last = Map.get(ctx.state, :last)
    cond do
      last && ctx.now - last < 500 -> [{:push, "ring_refused", %{reason: "too_soon"}}]
      not Server.WorldHook.near?(ctx.pos, @bell, 60) -> [{:push, "ring_refused", %{reason: "away"}}]
      true -> [{:broadcast, "rung", %{by: ctx.user_id}}, {:state, Map.put(ctx.state, :last, ctx.now)}]
    end
  end

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(_ctx), do: []   # optional: what a newcomer is told on joining
end
```

- The channel finds the module by the spec core's `world_id` (`Server.WorldHook.registry/0`), and hands it every
  `"w:<event>"` the client sends (`Net.send_world(event, payload)`).
- `ctx`: `user_id`, `world_id` (the live UUID), `core`, `name`, `pos` (the **server's** last-known position, never
  the client's word), `state` (your per-player map for this visit), `now` (monotonic ms).
- Actions: `{:push, e, map}`, `{:broadcast, e, map}`, `{:broadcast_from, e, map}`, `{:state, map}`. Events go out as
  `"w:<e>"`, and the client gets them on `Net.world_event`.
- Event names are lower_snake_case, up to 32 characters. The payload is untrusted: check everything, and pace
  every handler.
- **Anything that pays** goes through `Server.Economy` with a fixed correlation id, so it's ledgered and paid once.
  Copy `Server.DailyFinds.correlation/5` and `claim/5`.
- **Shared state** that must outlive a player's visit: an ETS table owned by a process you start under the
  application, like `Server.Lamps`. That means one line in `application.ex`; say so in your report. Or use a table:
  a migration is fine (copy `garden_plantings`).
- **Pure rules** in their own module with a test, as on the client.

**Tests:** copy `server/test/world_kit_test.exs` ("a world hook is found ...", "a world hook: its own events, ..."). A test-only hook lives in `server/test/support/`;
see `kit_test_hook.ex`.

---

## How to run things here

All verified in this container on 2026-12-02.

### Godot (client)

```
cd gates-of-elyra
godot --headless --path . --import                        # after adding any class_name, PNG or .ogg
godot --headless --path . --script res://tests/run_tests.gd   # pure tests; ends "ALL TESTS PASSED"
godot --headless --path . --script res://tests/smoke_world_kit.gd   # one smoke; exit code 1 on failure
for f in tests/smoke_*.gd; do godot --headless --path . --script res://$f >/dev/null 2>&1 || echo "FAIL $f"; done
```

- A **new `class_name` is invisible** to the test runner until `--import` has run.
- A smoke test script must not name a class whose script uses an autoload (`Net`, ...) at compile time. Check with
  `has_method` instead of `is MyDirector`: the test script compiles before autoloads exist.
- The whole smoke suite takes about 4 minutes. Run it in the background.
- **A new world, or one whose trees have changed:** run `python3 tools/gen_cover.py` in `gates-of-elyra/`. It measures
  which trees the companion can hide behind (`docs/companion-design.md`, L-14); a test fails while that's out of date.

### Screenshots

Screenshots **work here**: Xvfb with Mesa's llvmpipe (software OpenGL 4.5). Run Godot without `--headless`:

```
cd gates-of-elyra
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 \
  --script res://tests/shot_world.gd -- <fixture> <out_dir> [x,y ...]
```

For example, `-- kit_test /tmp/shots 200,60` writes `/tmp/shots/kit_test_0.png` in about 20 s. Then look at the
PNG with your image viewer (Claude: the Read tool). The ALSA "cannot find card" errors are harmless: audio falls
back to a dummy driver. Other shot scripts work the same way (`shot_hollow_fire.gd`, `shot_hangout.gd`,
`shot_hud.gd`). See each one's header for its arguments.

### Server

```
cd server
export LC_ALL=C.UTF-8 ELIXIR_ERL_OPTIONS="+fnu"
export DATABASE_URL=ecto://postgres:postgres@localhost/gates_of_elyra_test_<world>   # one per worktree!
MIX_ENV=test mix test                       # creates and migrates the DB itself (the test alias)
MIX_ENV=test mix test test/world_kit_test.exs
```

- Postgres runs locally as `postgres`/`postgres`. **Parallel worktrees must each use their own `DATABASE_URL`**
  (the test alias creates and migrates it), so two runs at once never share one database.
- **The nine failures** that every run used to show were test bugs, not flakes. They failed the same way on every
  seed and when run alone, and are now fixed (commit "Server tests: fix the nine that failed on every run"). The fixes:
  - `lamps_test.exs` started a second `Server.Lamps` under the app's own;
  - `world_channel_test.exs` matched a join push instead of the reply it wanted (hotbar, inventory, dream_stays),
    stood out of a lamp's reach, and expected the wrong herb counts.

  Today it's 0 failures. If you see failures, suspect a shared database first.
- `assert_push` takes the first matching message in the mailbox. A join pushes a lot (`inventory`, `hotbar`,
  `lamps`, ...), so match on content (`%{items: [_ | _]}`). After `assert_broadcast`, the socket's own copy is still
  waiting, so `assert_push` it too.

---

## Warnings

- **Touch shared files only when you must, and say which in your report.** The kit means a world normally changes:
  its generator, its seed and fixture, its art and sound files, `mechanics/worlds/<world_id>.gd`,
  `server/lib/server/worlds/<world>.ex`, its own tests, and one line in `tests/run_tests.gd`. Other agents are
  editing the same shared files in parallel worktrees, and every shared edit is a merge conflict waiting to happen.
- **Ids and keys:** stay in your item block, and prefix every key, entry id, node name and asset name with your
  world's letters.
- **Commit generated assets** (PNG, OGG) and re-run `--import`. The `.import` files are committed, `.gd.uid` files
  are not.
- **Performance:** the web build is several times slower. Nothing per frame that only changes on an event. Cull
  before searching. No `queue_redraw()` every frame unless it animates. Measure with `Time.get_ticks_usec()` if
  unsure.
- **Rewards are the server's.** Never pay on the client's word. Keep anything only the client can know (a lead, a
  companion's noticing) to small, once-a-day payouts.
- **Cozy, no fail states.** Nothing that rushes. A refusal is a gentle line ("Walk up to it").
- **Dozewood's own blocks** are the defaults. If you change a default in a shared director, Dozewood changes too.
  Don't.
- Don't re-run `gen_chimes.py` without `--prefix`. It rewrites Dozewood's notes (identically, but it's noise in a
  diff).
