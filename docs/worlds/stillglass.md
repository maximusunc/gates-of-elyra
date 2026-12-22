# Stillglass: living by the lake

Stillglass's secret is the stone that only exists in the reflection. These pieces make the lake somewhere to come back
to after that. They all grow from the same idea as the secret: the lake keeps a second copy of everything, and the
copy is not always faithful. From the world kit (`docs/world-kit.md`) there are only plain parts: the lake's own
items, skipping stones to pick up along the shore, places to sit, and a hum while you sit. There is no fire, no
chimes, no garden bed, no lamps and no daily find. Everything else is the lake's own, in its world director
(`scripts/presentation/mechanics/worlds/stillglass.gd`), over the pure `StillLake` (`scripts/world/still_lake.gd`),
with a server hook for what the server must decide (`server/lib/server/worlds/stillglass.ex`). The director draws
through the reflections' own water bitmap (`ReflectionLayer.mask()`) and shader (`assets/reflect.gdshader`), so
everything it adds is clipped to the water you see. Layout, words and numbers are in `tools/gen_stillglass_world.py`
(the "LIVING BY THE LAKE" section and the spec's `stillglass` block). The art is in
`gates-of-elyra/tools/glassart/stillglass.py`, baked by `gen_stillglass_glass.py` (the world is a glass painting: see
`docs/world-mediums-design.md`); the items' bag pictures are `gen_stillglass.py`. The lake's edge is one smooth line, the
spec's `shore`. Shots are in `shots/stillglass/`.

**Skipping stones.** Flat stones lie along the shore (18 of them, south, west and north; each is back for everyone
five minutes after it's picked up). Three old stone ledges stand at the water's edge. By one, with a stone in your bag,
Use says "Skip" (or tap the ledge). The server takes the stone, decides how many times it skips, and tells everyone
in the world, so friends watch it cross their lake too. Each touch rings the water, the last one biggest, and under
the stone its reflection skips too, upside down. About one skip in four is **odd**: the stone sinks, and its
reflection doesn't. It skips on alone, a few more times, evenly, a little too neatly. The first odd skip of a UTC day
sends something back across the water to your feet: a mirror pebble (a trinket) and 3 coins, once a day. From your
third skip in a visit every skip is odd until today's pebble has come back, so nobody waits long. Your companion
watches every stone, and is delighted by the odd one. It could only be here because the wonder is the reflection
leaving the thing it reflects, which needs a mirror lake.
- Spec: `items` (`sg_skip_stone` 1340, `sg_mirror_pebble` 1341), `pickups`, `stillglass.skip` (`ledges`, `reach`,
  `gap_ms`, `odd_every`, `sure_after`, `gift`, `flight`, `lines`).
- Server: `skip` -> `skipped` to everyone, `skip_gift`, `skip_refused` ("away", "too_soon", "no_stone",
  "no_ledge"). Pure `skip_outcome/3`. The stone is a ledgered sink; the gift is a reward with a fixed correlation id.
- Client: `StillLake.skip_path` / `skip_at` (real hops shrink; the lone reflection's hops are even and slower).
- Art: `prop_sg_ledge`, item icons `items/sg_skip_stone.png`, `items/sg_mirror_pebble.png`.

**The lake hums back.** On a point of the north shore, five flat stones step down to the water: the listening
steps. Sit on one and the one thing to do is hum. A hum sends rings out on the water from where your reflection sits.
When two or more people hum on the steps within five seconds, the lake answers: one low glass note and slow rings from
the water in front of the steps (at most every fourteen seconds). It's worked out on every screen from the hums the
server already relays, so nothing new is sent. Alone, the lake only listens; it is better with friends. It belongs here
because it is the still water giving back what it's given, the same way it gives back your face.
- Spec: `seats` (`sg_step_0`..`4`), `sit_lines`, `hangout.gestures` (`["hum"]`), `hangout.hum`, `stillglass.steps`
  (`seats`, `center`, `window`, `cooldown`, `sounds`, `lines`).
- Client: `StillLake.chorus` / `prune_hums`. Your own hum comes from the gesture bar's `gestured` signal (the server
  relays gestures only to everyone else).
- Sounds, in E like the world's music: `python3 gates-of-elyra/tools/gen_chimes.py --prefix sg --notes 59,64 --hums
  52,56,59 --bell 5.0` (`assets/audio/sg_chime_0/1.ogg` are the lake's answer, `sg_hum_*.ogg` the hums).
- Art: `prop_sg_step`.

**The reflected boat.** A little rowing boat, with a lantern at the stern and nobody in it, rows itself between the two
old posts. It is only ever in the water: there is no boat on the lake, only its reflection. Where it is, is a pure
function of the shared clock (it lies at one post for two and a half minutes, crosses in just under two, lies at the
other, crosses back), so everyone sees it in the same place and nothing is sent. Its wake ripples behind it. While it
lies in at a post, a dry white water-lily waits on the bank there (there are no lilies on this lake). Take it (Use
says "Take") for 4 coins and the lily itself, once a day; the server checks the boat is in at that post right now, by
the same rule. Your companion watches it pass. It belongs here because it is a reflection with nothing above it.
- Spec: `items` (`sg_lily` 1342), `stillglass.boat` (`posts`, `route`, `moor_s`, `cross_s`, `offset_s`, `sprite`,
  `foot`, `gift`, `notice`, `lines`).
- Server: `boat_gift` -> `boat_gift_ok` / `boat_gift_refused` ("gone", "away", "given", "too_soon"). Pure
  `boat_state/2`, held to the client's vectors.
- Client: `StillLake.boat_state` / `boat_pos`. The boat is drawn flipped through the reflections' shader.
- Art: `glass/boat@3x.png`, `glass/lily@3x.png`, `items/sg_lily.png`.

**A kept night.** About one UTC day in five, never announced, the lake keeps last night's stars all day. The water,
and only the water, is a deep blue full of stars, with a moon in it and its broken path of light, while the sky and
the land stay the same. It is the same for everyone (`DayClock.occasional`). The first time you come to
the water on one, a quiet line says so, and your companion stands at the edge and looks down into it. It belongs here
because it is the reflection being wrong about the time.
- Spec: `stillglass.kept_night` (`every`, `salt`, `level`, `lines`), `stillglass.night` (the moon and colours).
- Client: `StillLake.kept_night`; one quad of `assets/sg_lake_night.gdshader` over the lake, clipped by
  the ground's own map of the shore, hidden (and free) when it's off.

**The looking stone.** At the Quiet End, a low flat stone faces out over the lake. Sit on it a few seconds and, on
your screen only, the lake forgets it is day: the view drifts out over the water, the stars come out round your
reflection and your companion's, and a moon rises in the water. Nothing is sent; friends just see you sitting. Your
companion lays its head against you, and in the water its reflection does the same. Get up and it lingers a little,
then the day comes back. The timing is the pure `DeepNight`, fed "sat on the stone". It belongs here because the night
is only in the reflection; the sky above you never changes.
- Spec: `seats` (`sg_looking_stone`), `stillglass.looking` (`seats`, `sit_seconds`, `fade_in`, `linger`,
  `fade_out`, `look`, `zoom`, `lines`).
- Client: the same night shader at full, `StillLake.look_view` / `ease_toward` through `CameraRig.hold_view`.
- Art: `prop_sg_looking_stone`.

**Tests.**
- `tests/test_still_lake.gd`: the boat's vectors (the same as the server's), skip paths, the chorus, kept nights and
  the view.
- `tests/smoke_stillglass_living.gd`: every piece is up; a skip flies, rings the water and sinks; an odd one's
  reflection skips on alone and its gift line shows; two hums on the steps get one answer; the boat is where the clock
  says and its lily shows only while it's in; a kept night and the looking stone come and go.
- `server/test/stillglass_living_test.exs`: the committed seed, the boat's vectors, how skips go, then the channel
  skipping stones (a stone taken each time, the first odd skip paid once) and taking the lily.
- To look at it: `tests/shot_stillglass.gd -- <dir> steps skip odd boat boat_cross pickups kept looking`, and `bank landing
  great_oak great_willow stone` for the world itself. Put
  `looking` last, because its night lingers.
