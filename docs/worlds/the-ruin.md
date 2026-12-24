# Keeping the Sanctuary

> **Keeping the Sanctuary (2026-12):** the Ruin is a companion-as-actor puzzle: four wards, the last a great door that
> yields only to two plates held at once, and behind it the last Warden's lantern, the secret. Once the lantern is at
> home, the Ruin should also be somewhere to *be*. The idea that holds it together is what the Ruin was *for*: a
> sanctuary built for pairs, by Wardens who kept its lamps lit, walked its colonnade two by two, and cut two marks in a
> stone for every pair that passed the door, until the lamps went out and the last of them waited alone. Every piece
> picks one of those up again: **keeping the lamps**, **reading the carvings close**, **walking the Procession**, **the
> grove's moving light**, and **the Warden's post and the Tally**. None of the world kit's furniture is used (no fire
> circle, chimes, garden, kettle, gestures, moving daily find or odd days). The wards, the puzzle, the secret and the
> Waking are unchanged and stay the RuinController's; everything new is in the world's director
> (`scripts/presentation/mechanics/worlds/the-ruin.gd`) and its views (`the-ruin_views.gd`), over the pure `RuKeeping`,
> `RuProcession` and `RuGroveLight` (`scripts/world`), with a server hook for what is shared or pays
> (`server/lib/server/worlds/ruin.ex`). The whole seed (and the test fixture, byte for byte) is now written by
> `tools/gen_ruin_world.py`, which also checks every place is still reachable; `tools/ruin_living.py` keeps only the
> living pieces' data (items, carvings, timings, lines). Art by `gates-of-elyra/tools/gen_the_ruin.py` over
> `tools/pixelart/ruin.py` and `tools/pixelart/ruin_halls.py`. Shots in `shots/the-ruin/`.
>
> **The buried halls (2026-12).** The Ruin was redrawn to look like what it is: a sanctuary buried in a hillside. The
> rooms keep their order, beats and puzzles but are bigger; between them is solid rock, not open grass. Walls are
> thick masonry 48 px high, their tops (caps) drawn above and their faces below, so you walk behind them
> (`RuinLipView` overhangs in the y-sorted Scenery). Floors are flagstones (worn, mossy, rubble, the Gallery's slate,
> the Sanctum's pale stone) with scattered pebbles, leaves, puddles and tufts; daylight only where the roof fell in
> (the Grove) and in the Sanctum. Fallen roof lies in mounds inside rooms. **The great falls:** every room also has large pieces of the
> vault that came down (tree kinds, solid, walked behind): whole squared blocks (`ru_block`), great heaps of tumbled
> blocks against the walls (`ru_heap`), a coffered ceiling slab face up and propped on its end (`ru_slab`), a column
> fallen into its drums (`ru_drums`) and lengths of wall lying on their backs (`ru_wallfall`), each in a spill of
> grit (the floor round it turns to rubble) with loose stones by it. Placed by `gen_ruin_world.py` (`FALLS`), clear
> of every passage, puzzle piece, living piece and the wedge's line; drawn by `ruin_halls.py` (`big_block` and on). All of it is ONE shader over one quad
> (`StoneGround`, `assets/ru_stone.gdshader`) reading a 16 px material grid and a distance field baked by the
> generator, so it costs the same however much detail there is. Every puzzle piece (ward doors open and shut, nooks,
> plates held or free, wedges, reliefs, torches, ember bowls, the brazier, the Warden's lantern, the grove pool) is new
> pixel art in one atlas (`ru_pieces.png`, index `data/ru_pieces.json`) drawn by `RuinArt` with the same states as
> before; doors and wall-hung pieces sit on the wall's face. Collision is the spec's `fences` (wall capsules) plus a
> `collision_rect` for a shut door or nook. With the rooms bigger the Rockfall's sconce is beyond every torch: its
> flame comes from the Threshold's, so passing flame along still reaches all seventeen.
>
> **The Cistern's light.** The woken ember glows in its bowl with its mote of light over it, and when your companion
> takes the mote up it carries it at its head to the brazier, lit by it, so you can see it cross the dark; delivered,
> the mote eases into the brazier and goes out as the brazier catches. `EmberGlow` (`mechanics/ember_glow.gd`), made
> and moved by RuinController (`_update_ember_glow`): a halo and flame drawn UNSHADED (so the chamber's CanvasModulate
> dark can't dim them) and a real `PointLight2D` that lights the floor and the companion round it. **Friends see it:**
> a carried light rides your identity as `carry` ("ember", or "flame" for a sconce errand, which now uses the same
> glow; the server lets only those two words through), and a friend's screen hangs an `EmberGlow` on its view of your
> companion (`PresenceDirector.set_carry`, `_apply_remote_carry`). Someone else waking the ember (the server's `found`)
> lights its bowl for everyone, and anyone's companion may then carry it; while a friend's companion has the mote it
> isn't drawn over the bowl. Tests: `smoke_ruin_ember`, `smoke_ruin_living`, `server/test/world_channel_test.exs`.
>
> **The Paired Hall, felt (2026-12).** Examining the loose wedge no longer makes it appear on a plate: your companion
> takes hold of it and drags it across the floor onto the nearer plate (`RuinController._update_wedge_push`; it finishes
> by itself if the way is blocked). Sent to the other plate, the companion walks onto its middle (a settle order's
> `command_meta.stop`), and a plate only counts once its weight has been on it for half a second (`HALL_HOLD`), so the
> door gives way a breath after it's held, not the instant something brushes it. **The wedge is shared:** the server
> keeps one per hall (`Server.RuinMechanisms`' `wedge`: who has it, which plate, whether it's down; the ward intent
> `wedge` with phase `drag` / `set`, `Net.send_ward_wedge`). Friends see it slide: their client trails it behind the
> dragger's companion as already drawn there, so nothing new is sent per frame. Once it's set down (half a second
> after it lands) the server counts its weight on that plate itself, so it keeps holding after its dragger walks off
> or leaves; leaving mid-drag drops it back where it lay. Its setter still counts as one of the Tally's two pairs
> (`World.ward_holders`). **Only a wolf can drag it** (the ward's `wedge_forms`): a smaller shape trots over anyway, tugs (the wedge
> rocks a couple of pixels and settles; nothing is sent) and gives up, looking back at you, and the hint says it's too
> heavy for that shape, a bigger one might manage, without naming one. Shift a dragging wolf into something smaller and
> it lets go: the wedge goes back where it lay and the server forgets the drag (`drop`). While it drags, its shape
> doesn't drift. **It backs up dragging it:** the wolf takes hold; the companion faces the wedge and walks
> backwards toward the plate at a slower pace (`CompanionView.set_backing`, its walk frames played in reverse through
> `PalSprite`'s `reverse`; the order's `speed` meta in `SeekAction`), and a friend's companion does the same on your
> screen. Tests: `smoke_ruin_hall`, `server/test/ruin_mechanisms_test.exs`, `world_ward_test.exs`.
>
> **The Ruin's dark is back.** The Ruin's descent gloom (darker the deeper you go, pitch in the Cistern until its brazier
> is lit) had quietly stopped working: the shared day cycle (`data/art.json`) is on everywhere, and the RuinController
> steps aside for a world that animates its own day. The seed's `art` block now turns the day cycle off for the Ruin
> (`daycycle.enabled: false`), so the gloom works as it was built. Everything below is lit against it.
>
> **Keeping the lamps.** Seventeen iron wall sconces hang cold through the Ruin, a few in each place (the Threshold, the
> Gallery, the Warren, the Rockfall, the Cistern, the Grove, the Paired Hall, the Sanctum and the side niches). By one,
> Use says **Send the flame** (or tap it): your companion goes to the nearest fire that's burning (a torch, a sconce
> someone has lit, or the Cistern's brazier once its ward is open), takes up a mote of flame, and carries it back, its
> little light showing the way. The sconce catches **for everyone** (`lamp` `{id}` -> `sconce` to everyone; all of them
> on join) and burns three hours; in its last ten minutes it burns low, blue at the root, and will take another flame.
> A lit sconce warms a pool round itself (with moths, and a glint on the water in the Grove), lights the carving
> beside it, and eases its region's gloom a little (each lit sconce 0.035, at most 0.14; the Cistern's own dark and the
> Waking still win). Lighting is a chain: far from any torch you light the way one sconce at a time. With no fire in
> reach, it says so gently; a Call lets the mote go. The first flame you carry each UTC day earns 4 coins (once a day,
> ledgered by a fixed correlation id). Now and then your companion, near a cold sconce with a flame burning not far
> off, looks from the flame to the sconce and back to you (more often with bond). Coming into a Ruin where someone has
> kept the lamps: "Someone has been here. The sconces are lit." The server checks the sconce is real, that you are near
> it, and that some fire burns within reach of it; burning state lives in `Server.Lamps` (`ru_sc:<id>`), so it outlasts
> the wards' reset when the world empties, and **a server restart puts them all out**. *Why only here:* the Ruin was
> built to be lit, and only here does your companion already know how to carry a light (the Cistern's ember); this
> turns the puzzle's one-off into a keeping anyone can do. Spec `ru_life.sconces`, `fire`.
>
> **Rubbings.** Sticks of charcoal lie by the old fires (eight, back five minutes after they're picked up: the kit's
> pickups). Holding one, a **lit** carving's bubble (and Use) says **Take a rubbing**: you lay a sheet against the stone
> and work the charcoal over it for a few still seconds while your companion sits to watch; step away and you lift the
> paper off, nothing lost. The server takes one stick of charcoal and gives you a **Carving Rubbing** (item 1361, sells
> for a coin), once per carving per player (the ledger's correlation id remembers which; no new table). A dark carving
> says warmly that it's too dark (and what would light it: a sconce, the brazier, or the grove's light coming round).
> Afterwards the carving reads **closer**: each of the thirteen has a second line, found only under the paper. What
> lights each is in the spec (`lit_by`): torches and daylight always, a named sconce, the Cistern's ward for its murals,
> the grove's light for the last Warden's carving, the Procession for the Rite. The Ruin's carvings were scenery before
> (only the Cistern's murals could be examined); the director now makes every carving examinable, reading what it
> shows. *Why only here:* the Ruin tells its story in stone and never in words; a rubbing is how you carry a stone's
> story away, and it needs the lamps kept to do it. Spec `ru_life.carvings`, `rubbing`.
>
> **The Procession.** The Gallery's long relief shows the Rite of Two: pairs and their companions walking the colonnade
> two by two. Two lanes of worn paired flagstones now run down it. Walk it **abreast with a friend** (side by side,
> one lane each, the same way) and the stones glow under you, the columns light ahead, and your companions fall in
> behind; reach the far end together (having walked at least half of it) and a small warm bloom washes the screen, the
> Rite carving is lit for a minute (long enough to rub it), and a warm line. Worked out from where everyone is drawn
> (`RuProcession.pairs`), so nothing is sent but `rite` (which tells the server you may rub the Rite carving; it checks
> it saw you at the far end). Friends walking it light the stones on your screen too. **Alone**: on a first flagstone,
> Use says **Stand your companion here** (or tap the other lane's first stone): your companion takes the other lane and
> keeps abreast of you, the stones glow faintly, and at the end a gentler line. No bloom, no reward. *Why only here:*
> the Ruin was built for two, and its carvings say how they walked it; this is the only place where simply walking
> beside someone is the whole thing. Spec `ru_life.procession`.
>
> **The light in the grove.** Where the Sunken Grove's roof fell in, the shaft of daylight now **moves**: slowly round
> the still pool, resting three minutes at each of six places (one of them the last Warden's carving), one round every
> 24 minutes, a pure function of the shared clock (`RuGroveLight`, with an Elixir twin held to the same vectors), so
> everyone sees it in the same place and nothing is sent. At each resting place a pale **grove-lily** grows: closed in
> the dark, half open as the light comes, open while it rests there. Pick an open one (**Pick it**; the server checks the
> light is on it, with a few seconds' grace, and that you're beside it): a **Grove-Lily** (item 1362), once per place per
> visit. While the light rests on the carving, it is lit for a rubbing. Your companion stretches out in the patch of sun
> while you're in the grove, and gets up and follows it when it moves on. Two fallen stones by the pool are seats. The
> old static shaft is hidden (the `art` block's `unseen` list). *Why only here:* the grove is the one place daylight
> reaches in the Ruin; letting it move makes it a clock you sit beside, and the lilies are what grows where it falls.
> Spec `ru_life.grove`, `seats`.
>
> **The Warden's post and the Tally.** Once the great door stands open, the foot of the last Warden's lantern says **Lay
> it here** while you carry a lily: the server takes it, and up to nine lilies lie there **for everyone**, each fading
> after a day (`lay` -> `lilies` to everyone; on join). Examining the foot reads how many, and the last few names ("5
> grove-lilies lie at the foot of the lantern. The last left by Mossy Wren, Fern Lark."). Your companion stands a moment
> by the post with its head low, once a visit. By the way home in the Sanctum stands the Wardens' **tally stone**, scored
> in pairs, with a bench facing it. It counts every opening of the great door, **once per opening, not per player**
> (whichever client sees it open says `passed`; the server counts it under a lock, with a marker cleared when the door is
> shut again on a join), and how many were opened **by two pairs**, decided by the server from who it knows was holding
> the plates (`Server.World.ward_holders/2`, a read-only accessor): "The Wardens cut two marks here for every pair that
> passed. Since the lamps went out, the door has been opened 4 times, 2 of them by two pairs." Your own two marks show
> fresh and bright for the visit. The counts are the world's for good (`world_counters`, keys `ru_tally` and
> `ru_tally_two`; no migration); the lilies live in `Server.Lamps` and a restart clears them. *Why only here:* the
> secret is a lantern someone kept alone in front of a door that never opened for them; the lilies say someone came,
> and the tally says how many did, together. Spec `ru_life.lantern`, `tally`.
>
> **Cost.** One 0.25 s tick for nearly everything (Use, the errand, the rubbing, the Procession, the grove, the
> companion's noticing); per frame only the carried flame, and a 10 Hz flicker for lit sconces within 520 px of you.
> Lights are one shared glow texture drawn additive; the flagstones redraw only while something glows; the lilies and
> sconces change their frame only when their stage changes; the shaft is drawn once and moved.
>
> Tests: `test_ru_grove_light` (shared vectors with `Server.Worlds.Ruin.grove_rest/2`), `test_ru_procession`,
> `test_ru_keeping` (shared vectors with `carving_lit?/2`), `smoke_ruin_living` (the clock pinned), and
> `server/test/ruin_living_test.exs`; the existing `smoke_ruin` still passes. Look with
> `tests/shot_ruin_living.gd -- <dir> lamps cold carry rubbing procession cistern grove lantern tally` (needs a
> renderer: `xvfb-run`).

## The Ruin painted by light (2026-12)

The whole Ruin is painted by light: every room baked from 3D, with lights that really light it, and everyone in it lit by them too. Same
walls, wards, sconces, Procession and carvings as the pixel Ruin described above, which still runs underneath: only the drawing changes.
Developer mode's menu shows the pixel one. See "The Ruin, painted by light" in `docs/world-mediums-design.md`.

## Open for review

- **Numbers.** Sconces burn 3 h, low for the last 10 min; a fire counts within 640 px, a route up to 1900 px; 4 coins
  for the first flame of a day; gloom eased 0.035 a sconce, at most 0.14; a rubbing takes 3.2 s; the grove's round is
  24 min with 3 min rests; nine lilies, a day each; the Rite carving lit 60 s. All in the spec.
- **The sun patch uses the nap pose** (`CompanionView.set_resting`), which also dims the companion a little: it reads as
  dozing in the sun more than basking.
- **"Head low" at the Warden's post** is a glance at the foot of the lantern; there's no head-lowering pose of its own.
- **The server trusts the Rite** a little: it checks it saw you at the colonnade's far end, not that two of you walked
  it. It only lights a carving for a rubbing, so it's left at that.
- **The server checks a fire was in reach**, not the companion's actual walk (it can't see the companion's errand).
- **Lit sconces and laid lilies are lost on a server restart** (`Server.Lamps`, like the other worlds' shared marks).
- **The Tally counts openings from now on**; the stone's old marks are drawn into the art.
- **A grove-lily is picked once per place per visit**, so a long visit can gather six. Lilies have no use but the
  lantern.

## Ideas that need the owner's yes

- **Rubbings on show:** a rubbing could be pinned up at home, or the journal could keep the thirteen as a set (a
  change to the home or the journal, shared files).
- **A lit Ruin for the Waking:** if every sconce is burning when the great door opens, the Waking could be bigger for
  everyone there (a change to the Waking, which the brief keeps as it is).
- **Carrying a flame between worlds:** a lantern lit from a Ruin sconce, carried to Underroot or Steamhollow (crosses
  worlds and the lantern item).
- **The Wardens' names:** the tally stone could keep the generated names of the last few pairs who opened the door
  (more personal data on a shared stone; worth deciding first).
