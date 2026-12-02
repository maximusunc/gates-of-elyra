# Living in Steamhollow

> **Living in Steamhollow (2026-12):** the bathhouse village in the fog was a secret and a walk; now it's somewhere to
> come back to and sit a while. Six pieces, all from the world kit (`docs/world-kit.md`) and what the game already
> does, plus the world's own director (`mechanics/worlds/steamhollow.gd`) for what only a world in fog needs. Item ids
> 1320-1323. Nothing new on the server: the rewards are the kit's (`Server.DailyFinds`, `Server.Lamps`, `Server.Tea`,
> `Server.Harvest`, `Server.WorldItems`).
>
> **The Foot Bath** (on Kettle Row, south-east of the landing): a little stone-ringed hot pool with five low stools round
> it and a clay **brazier** at its head, ticking, a kettle on an iron crook over it. Sit on a stool and you put your feet
> in ("Oh. Oh, that's nice."). It's the kit's fire, re-skinned (`hangout.fire`, `FootBathBrazier`: smaller, warmer,
> steam for smoke), so it burns brighter the more people sit round it and slowly back down after they go. While you sit,
> **gestures** (wave, yawn, hum) sit above Use; the hum is three low notes in the village's key. Beside it hang six
> **glass chimes** on red thread (`hangout.chimes`), tuned to D minor pentatonic like Steamhollow's music
> (`sh_chime_*.ogg`, `sh_hum_*.ogg`, from `gen_chimes.py --prefix sh`). The **kettle** brews a cup from two things
> picked up round the village: a fallen **yuzu** (1320) under the citrus trees and a sprig of **wild tea** (1321) along
> the boardwalk edges (`pickups`, back in 4 minutes; `hangout.tea.ingredients`). The cup is drowse-tea, the kit's drink.
>
> **The Stone Lanterns:** ten stone lanterns round the Grand Soak and the Old Springs, plus the five by the cedars,
> rest dim. Light one (tap it, or Use: "Light") and it stays lit **for everyone** for 10 minutes (`hangout.lamps`,
> the kit's Lamp Round). In Steamhollow a lit lantern does more than glow: **the mist steps back from it**, holding a
> warm room of clear air round it (the director adds a pocket to `MistVeil`, its size following the lamp's own
> warmth, so a friend's lighting opens the room on your screen too). Light a few on your way and you leave a path of
> clear rooms for whoever comes next.
>
> **Spring eggs:** every morning a little bamboo basket of eggs sits cooking in the breath of one of six steam vents, a
> different vent each day (a kit daily find, `spring_eggs`, `DayClock` shuffle). Take one for **3 coins** and a **spring
> egg** (1322, sells for 2), once a UTC day. Today's finds glint through the mist as you come near.
>
> **The Lost Bell:** once you've found the bronze bell (the secret), your companion hears smaller sounds too. Each day
> one little **glass wind-bell** lies lost in the moss somewhere in the village (eight spots, one a day; daily find
> `lost_bell`, shown only within a few steps). Your companion listens for it exactly as it listened for the bronze one
> (the same `ListenGuide`: settled beside you, gaze turned, ears pricked; bond shapes its range and aim), and says so
> once ("Another faint ringing, somewhere near: not the bronze bell. Something smaller."). Pick it up for **4 coins** and
> the **glass bell** (1323), and it stops listening, satisfied, until tomorrow.
>
> **Steam-watching** (just for you): the Grand Soak has four benches along its south boardwalk. Sit on one a while and
> the mist thins over the water, and now and then (every 10 to 20 s) the steam gathers into a **shape** and comes apart:
> a fox, a cat, a fish, a teapot, a moon. The first is always your companion's own animal (if the steam knows it), and
> your companion watches each one go. Nothing is sent; a friend on the next bench sees their own. Pure `SteamShapes`
> (when and which) over the director; art `sh_steam_shapes.png`.
>
> **The mist's odd days** (never announced): about one UTC day in six the mist is different, the same for everyone (pure
> `SteamAlmanac`, over `DayClock.occasional`). On a **thin** day it draws back and you can see a little further all day.
> On a **float** day nine little paper lanterns drift slowly round the Grand Soak, where each one is a pure function of
> the shared clock, so friends see them in the same places; each holds a small warm pocket in the mist, and your
> companion glances at them as you pass. Override: `-- --steam-odd=thin|float|none` on the client.

## Spec blocks

All written by `tools/gen_steamhollow_world.py` (seed and fixture), from its "LIVING IN STEAMHOLLOW" section:

- `items` (1320-1323), `pickups` (yuzu, wild tea), `seats` (the five stools and four soak benches), `sit_lines`.
- `hangout.fire` (the brazier, `seat_prefix: "sh_footbath_"`), `gestures`, `hum`, `chimes`, `lamps`
  (`types: ["sh_stone_lantern"]`, `warm_seconds: 600`), `tea`, `daily_finds` (`spring_eggs`, `lost_bell`).
- `sh_life`, read only by the director: `lamp_fog`, `find_fog`, `lost_bell` (its `listen` config and lines),
  `steam_watch` (seat prefix, centre, rhythm, atlas), `odd_days` (`thin`, `float`).
- The `art` block gains the brazier prop, the stone lanterns' warm light and the brazier as a fog light.

## Files

- Director: `gates-of-elyra/scripts/presentation/mechanics/worlds/steamhollow.gd`.
- Pure rules: `gates-of-elyra/scripts/world/steam_almanac.gd` (odd days, floating lanterns, today's spot, nearest
  lamps), `gates-of-elyra/scripts/world/steam_shapes.gd` (steam-watching).
- Art: `gates-of-elyra/tools/gen_steamhollow.py` over `tools/pixelart/steamhollow.py` (the brazier, the egg basket, the
  glass bell, the floating lantern, the steam shapes, the four item icons). Sounds: `gen_chimes.py --prefix sh --notes
  74,77,79,81,84,86 --hums 50,53,57 --bell 4.0`.
- Tests: `tests/test_steam_almanac.gd`, `tests/test_steam_shapes.gd`, `tests/smoke_steamhollow_living.gd` (and the
  original `smoke_steamhollow.gd`), `server/test/steamhollow_test.exs`.
- Look at it: `tests/shot_steamhollow.gd -- <dir> footbath footbath_empty lanterns eggs lost_bell steam floats thin`.
  Shots in `docs/worlds/shots/steamhollow/`.

## Open for review

- The eggs (3 coins) and the lost bell (4) are at Dozewood's scale, each once a UTC day; the bell only once you've
  found the secret.
- A float day's lanterns sit on the Grand Soak only; they could spread to the Old Springs.
- The steam's shapes are a fixed list of nine; the companion's own animal comes first only for the five it knows.
