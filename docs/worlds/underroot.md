# Living in Underroot

> **Redrawn in scratchboard (2026-12):** the whole world is now a black board with the light scratched out of it, and it
> redraws you, your companion and your friends the same way. Layout, collision, the secret and everything below are
> unchanged; only the drawing is new. How it works, and the choices open for review: `docs/world-mediums-design.md`.

> **Living in Underroot (2026-12):** the caves beneath the great tree were a secret and a dark maze; now they're
> somewhere to come back to. The idea that holds it together: **people who come down here leave light and company for
> whoever comes after.** Five pieces, all from the world kit (`docs/world-kit.md`) and what the game already does, plus
> the world's own director (`mechanics/worlds/underroot.gd`) for what only a world in the dark needs. Item ids
> 1400-1402. Nothing new on the server: the rewards are the kit's (`Server.DailyFinds`, `Server.GardenBed`,
> `Server.Harvest`, `Server.WorldItems`). Every number and line is in the spec's `ur_life` and `hangout` blocks, written
> by `tools/gen_underroot_world.py` ("LIVING IN UNDERROOT").
>
> **The Lantern Room** (sitting in the dark together): the chamber round the cold lantern has five woollen blankets on
> the floor (`seats`, `ur_lantern_seat_0..4`; props `ur_blanket`, `ur_blanket_b`). Sit on one and you **put your light
> down**: your companion's glow dims (the veil's companion radius, by `dim_companion`) and the dark comes close. After a
> few seconds the **glow-worms** come out on the roots overhead, one, then three, then more than you can count, and
> **more of them the more of you there are** (pure `UrAlmanac.glow_target` / `glow_step`: `base` plus `per_sitter`,
> rising over `rise` s, going back in over `fall` s after everyone stands). Friends sitting there count too (from who is
> drawn seated, so nothing is sent). They're one quad on the dark's own layer (`assets/ur_glowworms.gdshader`, a hashed
> scatter that fills in as the level rises, twinkling, fading at the room's edges). While you sit, **gestures** (wave,
> yawn, hum) sit above Use; a **hum** (yours or a friend's) makes them swell for a few seconds (`swell_hum`), and the hum
> is three low notes (`ur_hum_*.ogg`, `gen_chimes.py --prefix ur`). Your companion curls up beside you and glances up at
> them now and then.
>
> **The small folk's doors:** ten tiny round doors at the maze's dead ends, each with its own household and a line
> about them (Old Mother Burrow, the Twigwhistles, a beetle-keeper, a mender of cups, ...; props `ur_folk_door`). The
> folk are never seen. **One of them is home each day**: its round window is lit (`ur_window_lit`, its light scratched round it) and
> a **seed-cake** sits on the step (a kit daily find, `small_folk`, a `DayClock` shuffle so each door is home once in
> ten days). Take it for **3 coins** and a **seed-cake** (1401, sells for 2), once a UTC day. The lit window **thins the
> dark** round it (a pocket in `MistVeil`), and your companion, from a long way off, **stops and looks into the roots
> toward it** ("something warm a long way off"), more often and from further with bond (the secret's `FollowGuide`
> noticing, reused, pointed at today's window); it stops once you're near or you've had the cake.
>
> **Lamplight nights** (never announced): about one UTC day in seven (exactly one in each block of seven, `DayClock`'s
> `occasional` rule, `UrAlmanac.lamplight`), **every window is lit**: everyone's home. Each door hangs out a **thimble
> lantern** on a twig (a second kit daily find, `lamplight`, live at every door on those days): take one for **4 coins**
> and a **thimble lantern** (1402, sells for 3), once that day. The server reads the same rule, so the windows and the
> lanterns always agree. Force it with `-- --ur-lamplight=on|off` on the client.
>
> **Cairns on Cairn Row** (company for whoever comes after): smooth **cave pebbles** (1400) lie about the tunnels
> (16 `pickups`, back 5 minutes after you take one). A flat stretch east of the Rootfall has nine flat stones
> (`ur_flatstone`). By a free one with two pebbles, Use says **Stack** (the director's `place_action` over the kit's
> "Plant"): the server takes them and a little **cairn** starts for everyone. It's the kit's shared bed, re-skinned
> (`hangout.garden`, `seed_items: ["ur_pebble"]`, the `ur_cairns@3x.png` atlas): it rises stone by stone over the hour,
> and when it's finished a **glow-worm comes to live on top**, so an open cairn is a small light in the dark (the
> director adds a pocket; at most four nearby). Five kinds (river stones, slates, a leaning one, a mossy one, a tall
> one), and each has a mossy tag with its builder's name. One a day each, like the Night Garden; nothing is pressed into
> the Dream-book.
>
> **Way-marks** (delegating, in the world's own mechanic): at 21 turnings, arrows are scratched into flat stones and
> filled with glow-moss, each with a little picture: a root coming down (back to the Rootfall), three stacked dots (Cairn
> Row) or a lantern (the Lantern Room) (props `ur_waymark_n/s/e/w`, lit like glow-moss so they show in the dark; marked
> by a breadth-first search over the maze from each destination). They're readable as a map on their own. Tap one (its
> bubble says **Follow**) and your companion sniffs the scratches and **leads you there**, the same lead as the
> root-heart's (`FollowGuide` over `CompanionView.plan_route`, its light swelling, waiting if you fall behind, letting
> the lead go if you push ahead). A Call ends it, a Pet is enjoyed, and it yields to the secret's own lead if that's on.
>
> Files: `scripts/presentation/mechanics/worlds/underroot.gd` (the director), `scripts/world/ur_almanac.gd` (pure
> rules), `assets/ur_glowworms.gdshader`, art in `tools/scratchart/underroot.py` and the item icons in `tools/pixelart/underroot.py` (baked by `gates-of-elyra/tools/gen_underroot.py`).
> Tests: `test_ur_almanac`, `smoke_underroot_living` (and `smoke_underroot` for the secret, untouched),
> `server/test/underroot_living_test.exs`. Look with
> `tests/shot_underroot.gd -- <dir> room room_empty door door_far lamplight cairns marks lead`; shots in
> `docs/worlds/shots/underroot/`.
