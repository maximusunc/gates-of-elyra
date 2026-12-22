# Living in Steamhollow

> **Living in Steamhollow (2026-12, reworked):** the bathhouse village in the fog was a secret and a walk; now it's a
> place to soak, to find each other, and to come back to. Every piece grows out of what Steamhollow already is: hot
> water, a mist that leaves two steps of clear view, and a companion that hears what you can't (the bronze bell). The
> world's own director (`mechanics/worlds/steamhollow.gd`) composes them from things the game already does; one small
> server hook rings the fog bell (`Server.Worlds.Steamhollow`). Only one kit piece is borrowed as it stands (the lamps,
> as way-lights) plus one kit daily find (the lost bell). Item id 1323. Nothing to pick up, no fire, no chimes, no tea.
>
> **The Grand Soak:** the big hot pool in the middle of the village is somewhere to get in now. Ten places round the
> inside of its edge (`seats` `sh_soak_0..9`, in the water, facing the middle; `pose_lift`/`pose_clip` sink you to
> the chin). Walk to one and stand still and you slide in ("up to your chin. Oh."): your **sandals** are left on the
> stones behind you (`sh_sandals.png`), a ring of ripples sits at your chin (`SoakRing`), and your companion lies down
> on the warm stones beside you. The mist over the water lifts while anyone is in it, and **lifts further with each
> person in the water** (pure `SteamVillage.company_radius`, eased slowly up and quickly down): alone you get a small
> clear room over the pool; with friends the whole pool clears so you can see each other across it. Friends in the
> water are counted from where they're drawn seated (`PresenceDirector.remote_seated`), so nothing is sent. Climb out
> after a real soak (20 s or more) and you **steam** a while in the cool air, longer the longer you soaked (up to
> 2 minutes, `SteamVillage.steams`); a friend climbing out steams on your screen too (`BatherSteam`). The bathkeepers'
> board beside the Soak says so. Spec `sh_life.soak`.
>
> **Steam-watching** (just for you, while you soak): now and then (every 10 to 20 s, after a settling moment) the
> steam over the water in front of you gathers into a **shape** and comes apart: a fox, a cat, a rabbit, a bird, a
> wolf, a fish, a teapot, a bell, a moon. The first is your companion's own animal when the steam knows it, and your
> companion watches each one go. They rise between you and the middle of the pool, sharp at the core with a soft halo,
> so they read in the mist, and each one holds a little pocket of clear air while it lasts. Nothing is sent; a friend in
> the water sees their own. Pure `SteamShapes` (when and which, unchanged) over the director; art `ink/steam_shapes@3x.png`.
> Spec `sh_life.steam_watch`.
>
> **Hearing each other:** in the mist you can lose a friend twenty steps away. Your companion can still hear them. When
> someone in the world is out of your sight (further than `sight`, 170 px) but within your companion's hearing (420 to
> 900 px with bond), stand still a moment with your companion beside you and it **turns its head toward them**, ears
> pricked: the same body language as the bronze bell (the same pure `ListenGuide`, worked relative to the moving person,
> so its aim wobbles less with bond). It says so once ("Someone is out there in the mist, and it can hear them."), and
> when you walk that way and meet, it's delighted ("Your companion knew which way all along."). Nearest unseen person
> first (`SteamVillage.unseen_nearest`); the secret's bell, the fog bell and today's lost bell come first. Spec
> `sh_life.hearing`.
>
> **The fog bell:** a big bronze bell under a little tiled roof on the south lane, with a log on ropes to swing at it
> (`sh_bell_frame`, `sh_fog_bell.png`), and a board: "If you are lost in the mist, stand still and listen for it. If
> somebody is lost, ring it." Tap it or Use beside it ("Ring") and the server rings it **for everyone in the world**
> (`w:ring` -> `w:rang`; `Server.Worlds.Steamhollow` checks you're at it and paces each player to once in 6 s; refusals
> `away`, `too_soon`). On every screen the bell swings and its low note carries across the whole village, softer far off
> (`AudioStreamPlayer2D`, `sh_fog_chime_0.ogg`, following the Sound slider), the **mist shivers back** from it in a
> widening ring for a few seconds (`SteamVillage.ripple`), and **every companion turns toward it**. So a friend lost in
> the fog can ring it, and everyone knows where they are. Spec `sh_life.fog_bell`.
>
> **The way-lights:** the fifteen stone lanterns round the Grand Soak, the Old Springs and the cedars rest dark.
> Light one (tap it, or Use: "Light") and it stays lit **for everyone** for 10 minutes (the kit's lamps, `hangout.lamps`,
> `Server.Lamps`). The point here is the fog: a lit one **holds a room of clear air** round it, as big as its warmth
> (`sh_life.lamp_fog`, radius 118, the four nearest), so lighting a few as you go leaves a path of clear rooms for
> whoever comes after you, and a friend's lighting opens the room on your screen too. The bathkeepers' board says it in
> another hand. This is the one kit piece kept: clearing the mist for each other is what the village is about.
>
> **The Lost Bell:** once you've found the bronze bell (the secret), your companion hears smaller sounds too. Each day
> one little **glass wind-bell** lies lost in the moss somewhere in the village (eight spots, one a day; kit daily find
> `lost_bell`, shown only within a few steps). Your companion listens for it as it listened for the bronze one
> (`ListenGuide`: settled beside you, gaze turned, ears pricked; bond shapes its range and aim), and once you're close
> **you can just hear it too**: a faint glass tinkle every few seconds from where it lies (`sh_glass_chime_0/1.ogg`,
> positional). Pick it up for **4 coins** and the **glass bell** (1323), and your companion stops listening, satisfied,
> until tomorrow. Spec `hangout.daily_finds`, `sh_life.lost_bell`.
>
> **The mist's odd days** (never announced): about one UTC day in six the mist is different, the same for everyone
> (pure `SteamAlmanac`, over `DayClock.occasional`). On a **thin** day it draws back and you can see a little further
> all day (`MistVeil.set_reach`). On a **float** day nine little paper lanterns drift slowly round the Grand Soak, where
> each one is a pure function of the shared clock, so friends see them in the same places; each holds a small warm
> pocket in the mist, and your companion glances at them as you pass. Override: `-- --steam-odd=thin|float|none`.

## Spec blocks

All written by `tools/gen_steamhollow_world.py` (seed and fixture), from its "LIVING IN STEAMHOLLOW" section:

- `items` (1323, the glass bell), `seats` (the ten places in the Grand Soak).
- `hangout.lamps` (`types: ["sh_stone_lantern"]`, `warm_seconds: 600`), `hangout.daily_finds` (`lost_bell`).
- `sh_life`, read only by the director (and `fog_bell` by the server hook): `soak`, `steam_watch`, `hearing`,
  `fog_bell`, `lamp_fog`, `lost_bell`, `odd_days`.
- Props: `sh_soak_board`, `sh_fog_bell_frame` (type `sh_bell_frame`), `sh_fog_bell_board`, the stone lanterns.
- The `art` block gains the bell frame and the stone lanterns' light.
- The generator checks the soak places lie in the water, the fog bell can be walked to, and no lost-bell spot sits on
  the Soak's edge.

## Files

- Director: `gates-of-elyra/scripts/presentation/mechanics/worlds/steamhollow.gd` (inner `SteamShapeFx`, `FloatLantern`,
  `SoakRing`, `BatherSteam`).
- Pure rules: `gates-of-elyra/scripts/world/steam_village.gd` (the soak's company, steaming, whom to listen for, the
  bell's ripple), `steam_almanac.gd` (odd days, floating lanterns, nearest lamps), `steam_shapes.gd` (steam-watching).
- Server: `server/lib/server/worlds/steamhollow.ex` (the fog bell).
- Art: **ink wash** (`docs/world-mediums-design.md`), all of it: `gates-of-elyra/tools/gen_steamhollow_ink.py` over
  `tools/inkart/`, into `assets/sprites/ink/`. Only the glass bell's item icon is still pixel art
  (`tools/gen_steamhollow.py`). Sounds:
  `gen_chimes.py --prefix sh_fog --notes 45 --hums none --bell 7.0` (the fog bell) and
  `gen_chimes.py --prefix sh_glass --notes 86,93 --hums none --bell 2.4` (the lost bell's tinkle).
- Shared, additive: `MistVeil.add_pockets` / `set_reach` and `DailyFindDirector.had_today`, so the director uses no
  private members of either.
- Tests: `tests/test_steam_village.gd`, `test_steam_almanac.gd`, `test_steam_shapes.gd`,
  `tests/smoke_steamhollow_living.gd` (and the original `smoke_steamhollow.gd`), `server/test/steamhollow_test.exs`.
- Look at it: `tests/shot_steamhollow.gd -- <dir> soak soak_alone steaming bell hearing lanterns lost_bell floats thin
  arrive secret great maple green vent lantern village`.
  Shots in `docs/worlds/shots/steamhollow/`.

## Open for review

- The soak's mist: 96 px alone, +44 per extra person, at most 250. Steaming lasts as long as you soaked, up to 2 min.
- The fog bell is paced per player (6 s); several people can ring it in turn. Its note is heard everywhere in the world
  (soft far off): it could instead fade out entirely past some distance.
- Hearing each other picks only the nearest unseen person, and only while you're both still; it never points to
  someone you can already see.
- The lost bell (4 coins) is at Dozewood's scale, once a UTC day, only once you've found the secret.
- A float day's lanterns sit on the Grand Soak only; they could spread to the Old Springs.
