# Ebbmere: living on the flats

Ebbmere's secret is the sand-dollar on the far bar at the lowest tide. These pieces make the flats somewhere to come
back to after that. Most of them are the world kit (`docs/world-kit.md`) switched on from the spec. Three are
Ebbmere's own, in its world director. Everything lives on the land the highest tide never reaches, or goes out onto
the flats with the tide. The generator checks both: nothing sits in the deep sea, and the fire, the dune bed, the
chime and the bench all stay dry at high water. Layout, words and numbers are in `tools/gen_ebbmere_world.py`. The
art is in `gates-of-elyra/tools/pixelart/ebbmere.py`, baked by `gen_ebbmere.py`. Shots are in `shots/ebbmere/`.

**The Driftwood Fire and the shell chime.** Just south-east of where you arrive, among the dune pines, a driftwood
fire burns in a ring of beach stones. Three bleached logs stand round it, with two places on each. Sit down and the
salt in the wood turns the flames blue at the tips. The fire burns brighter the more people sit round it, and slowly
back down after they go. While you sit you can wave, yawn or hum, and the hum is a soft note. West of
the fire hang five shells and bits of sea-glass on cords. Tap one, examine it, or press Use near them and it rings for
everyone in the world. The notes are A major pentatonic, rendered by
`gen_chimes.py --prefix eb --notes 69,71,73,76,78 --hums 57,61,64 --bell 2.6`.
- Spec: `hangout.fire` (`eb_fire`, seat prefix `eb_fire_log_`), `seats`, `fences`, `sit_lines`, `hangout.gestures`,
  `hangout.hum`, `hangout.chimes` (`eb_shell_chime`).
- Art: `prop_eb_fire_ring`, `prop_eb_fire_log`, `assets/audio/eb_chime_*.ogg`, `eb_hum_*.ogg`.

**The Lamplighters' Way.** Thirteen old waymark posts mark a way from the dunes by the landing out across the flats
to Lantern Point. Each post has a little lantern. They stand dim until somebody touches one: tap it, examine it, or
press Use beside it ("Light"). It then burns warm for everyone in the world for six minutes, then eases back. At high
tide the outer posts stand in the water and their lights lie on it. The server checks the post and that you're beside
it (`Server.Lamps`). Out walking, your companion now and then notices a dim one and goes to look.
- Spec: `hangout.lamps` (types `["eb_waymark"]`, `warm_seconds` 360, label "a waymark lantern"), and the art block's
  `prop_lights.eb_waymark` (dim, plus its `warm` pool).
- Art: `prop_eb_waymark`.

**Beachcombing and the Dune Bed.** Three things lie about to be picked up, and each grows back for everyone after a
while:
- cockle shells on the shell ridges (item 1080, back after 6 minutes);
- sea pinks on the dunes (1081, 10 minutes);
- samphire along the creek and pool edges (1082, 8 minutes).

Every one sells to the fishmonger for a coin. A ring of stones by the fire holds the Dune Bed, nine spots in the sand.
By a free spot with two things from the flats, Use says "Plant". The server takes them as the seed and something
sprouts at once for everyone. An hour later it opens into one of five dune flowers: thrift, sea holly, horned poppy,
sea kale or bindweed. It stays open for most of a day, wilts, and frees the spot. Each planting carries the planter's
name. Your companion sniffs a flower that opened lately.
- Spec: `items`, `pickups` (with `regrow_seconds`), and `hangout.garden` (`eb_dune_bed`, `seed_items` of the three,
  atlas `eb_garden.png`).
- Server: `Server.Harvest`, `Server.Garden`.
- Art: `prop_eb_dune_bed`, `eb_garden.png`, item icons in `assets/sprites/items/eb_*.png`.

**The Strand Bottle and the sea-glass.** Each UTC day a bottle washes up at one of nine places along the strand line.
It is the same place for everyone, chosen by the world kit's daily finds, and you see it once you come near. Use says
"Open": it's 3 coins, once a day. A moment later the day's **note** is read out. There are fourteen short notes from
the lamplighters, sailors and children who left them. They come round in turn, one a day, the same for everyone
(`EbbAlmanac.note_index`). Somewhere by the pools lies a piece of sea-glass that only shows when you and your
companion come by together. It's 2 coins and the sea-glass itself (item 1083, a trinket that sells for 2).
- Spec: `hangout.daily_finds` (`eb_bottle`, `eb_glass`) and `ebbmere.notes`.
- Server: `Server.DailyFinds`.
- Client: the kit's daily-find director, plus `mechanics/worlds/ebbmere.gd` for the note.
- Art: `eb_bottle.png`.

**Sea-sparkle.** About one UTC day in five, never announced, the wet sand lights up where anyone steps on it. Teal
glowing prints follow you, your companion and friends across the flats and along the water's edge, then fade. They
show only on wet sand: under the water, or in the glossy band just behind it. That comes from the tide's own seabed
field and level, so the sparkle moves in and out with the tide. The first time you walk out onto it, your companion
pounces on its own glowing prints. The sparkle calendar is `DayClock.occasional`, the same on every screen
(`EbbAlmanac.is_sparkle_day`). The trail is the shared `GlowTrail`, fed only the walkers on wet sand. It exists only on
a sparkle day.
- Spec: `ebbmere.sparkle` (`every`, `salt`, `band`, `footprints`, `lines`).

**The Lamplighters' Bench.** On Lantern Point, beside the lighthouse, stands an old bench facing the sea. Sit there
for a few seconds and *your* evening comes down slowly. It's only on your screen, and nothing is sent: friends just
see you sitting. The light goes lilac-blue, the view drifts out over the water, and any waymark somebody lit shines
across the sand. Your companion leans against you and watches the lighthouse lamp. Get up and the evening holds about
twenty seconds, then eases back. The timing is the pure `DeepNight`, fed "sat on the bench" instead of "in a
hammock". The wash is the host's `set_deep_night`, and the view is `EbbAlmanac.ease_view` / `view_at` through
`CameraRig.hold_view`.
- Spec: `ebbmere.watch` (`seats`, `sit_seconds`, `fade_in`, `linger`, `fade_out`, `look`, `zoom`, `tint`, `lines`).
- Art: `prop_eb_watch_bench`.

**Tests.**
- `tests/test_ebb_almanac.gd` (sparkle days, notes, wet sand, the bench's view).
- `tests/smoke_ebbmere_living.gd`: every piece is up, the bench's evening comes and goes, only walkers on wet sand
  sparkle, and the bottle reads its note.
- `server/test/ebbmere_living_test.exs`: the committed seed's items, lamps, bed and finds, then the channel picking a
  cockle, lighting a waymark, planting and opening today's bottle.
- To look at it: `tests/shot_ebbmere.gd -- <dir> fire embers garden garden_open waymarks waymarks_high sparkle bottle
  glass pickups bench`. Put `bench` last, because its evening lingers.
