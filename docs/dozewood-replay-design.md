# Dozewood — Replayability (proposal, every item OPEN)

**Its look (2026-12-28):** everything here is now made of pillows ("Dozewood" in `world-mediums-design.md`); the `dz_*` pixel pictures and
`tools/pixelart/dozewood.py` named below were the old look, and are deleted. What each thing does is unchanged, but for one: chopping a tree
here gives **Pillow Feathers** (item 1040), not wood; the carpenter makes a **Feather Bed**
of them, and the weaver buys spares for a coin. Nothing falls when these trees are shaken or tapped.

**Status:** a proposal for the owner's review. Nothing here is built or decided (CLAUDE.md: confirm in words
before building). Every item below is ⬜ Open. It extends the built Dozewood in
`home-world-and-secrets-design.md` ("Dozewood") and follows the replay loop in `usable-items-design.md`
(earn in replayable worlds, spend everywhere, never gate the core).

## Why Dozewood

Dozewood's secret is already a *companion-led* one (nap, dream, walk there together), and it already left
the right hooks lying around:

- Naps and dreams still work after the find, "as a quiet toy" (decision 10), but they pay nothing and show the
  same picture each time, so there is no reason to do them twice.
- Five landmark pictures are already baked (`dz_dream_*.png`); only the Crooked Arch is ever used. The design
  note says a later variation is "data only".
- Four nap spots, three of them in other regions, and a drowsy-by-design pace that suits a place you
  *return to* rather than finish.

The pitch: **the forest dreams something different every night, and the best dreams need company.**

## The three layers

### 1. The Nightly Dream (the reason to come back tomorrow)

Each UTC day the wood picks which landmark the companions are dreaming of, per nap spot. Same day, same
dream for everyone (like Ebbmere's tide and Ohmstead's "today's board": a pure function of the date, so
nothing is simulated or broadcast).

- The four nap spots dream **four different landmarks** on a given day, chosen from the five pictures
  (so one landmark is "resting" each day). Dream at the nearest hollow and you learn where today's
  landmark is; the Crooked Arch is one of them most days, so the secret still reads the same.
- Walk there with your companion and a small **dream-lantern** rises, as now. Taking it pays a little:
  a few coins and one **dream-mote** (a new material, see "What it pays").
- One claim per landmark per day. Five landmarks, so at most five small payouts a day, and the
  first one of the day is the easy one.
- Finding the day's landmarks is a small walk-and-recognise loop, not a chore: a player who just wants to
  doze gets the dream and the bubble and nothing is owed.
- **Never a failure:** an unclaimed dream just fades at midnight UTC. No streaks, no missed-day penalty.

**Companion as self (cheap, expressive):** the dreamer in the bubble is drawn wearing whatever animal your
companion currently wears (the `PalSprite` core already draws the companion's form), so a fox dreams
of a fox. Bond decides how clearly it dreams: a fresh companion dreams a hazy picture (more soft-edged,
a smaller bubble), a deeply bonded one a crisp one. Data in `reveal`.

### 2. Shared Dreams (the reason to come back with someone)

If two (or more) players' companions are asleep in the **same nap spot** together, they dream **one shared
dream**: a longer, richer picture, and a sixth landmark that never appears solo, the **Moon-Hollow**, a hidden
glade reached by following the shared dream. Togetherness is the long game (CLAUDE.md pillar).

- Asleep-and-near-each-other is a pure function the client can already derive from presence (position plus
  still), the way Lingerlong's `SeatLogic` seats friends with no new message. The one small gap: friends see a
  *lying-down* companion today only as a still one, so a tiny `resting` flag on the identity packet may be
  needed. Flagged as the one wire change (open question 3).
- The shared dream pays both players, more than a solo one, but still small, and only once per pair per
  day, so it rewards hanging out, not farming.
- Solo players are never locked out: the five solo landmarks are always there. The Moon-Hollow is a
  *bonus place*, a reason to ask a friend, not a gate.

### 3. Deep Night (the reason to stay a while)

A **hammock** (several already stand in the wood) lets you lie down. Resting in one for a few seconds
slides *your own* sky, on your own screen only, on to a deep-blue night: lamps brighter, motes thicker, and
the **night garden** comes out: moon-flowers that only open after dark.

- Each day (same UTC seed) **four of twelve** night flowers are open, scattered round the wood. Pressing one
  (examine) adds it to your **Dream-book**, a per-player collection like the journal. Twelve flowers, four
  a day, so completing the book takes many visits without ever being a chore.
- Your companion curls up beside the hammock, using the existing `set_resting`.
- Collection is its own reward (a journal page and a keepsake at the twelfth); a flower also pays one
  dream-mote. Waking (or walking off) returns your sky to dusk.
- Opt-in: you never need the night for the secret. It is a second, slower way of being in the same place.

## What it pays (and how it plugs into the item loop)

- **Dream-mote** (new material, id TBD): one from a dream-lantern or a night flower, two from a shared dream.
  Small coins alongside.
- Uses, so it is not a dead currency (per `usable-items-design.md` U-2): the tinker could craft a
  **night-light** (a small glow carried with you, a cousin of the lantern) from motes plus a firefly, and motes
  trade between players. Whether motes feed that, or something else, is an open question.
- **Guard-rail:** nothing here is required to visit, to find the secret, or to be with your companion.

## How it would be built (so the cost is visible)

Same patterns as shipped worlds; no new engine ideas.

| Piece | Pattern it copies | Note |
|---|---|---|
| `DreamAlmanac` (pure, `scripts/world`) + `Server.DreamAlmanac` twin | `TideClock` / `Server.Tide`, same test vectors | Day number -> which landmark each spot dreams, which four flowers are open |
| Daily claim `dream_claim` in the channel | `circuit` / `hunt_complete` payout, ledgered through `Economy` | Server checks "this world, standing at it" and one claim per landmark per UTC day (a small `dream_claims` table) |
| Spot dream picture from the almanac | `DozeDirector` already shows a picture per spot | Data change in the spec: `reveal.landmarks[]` instead of one |
| Night garden + Dream-book | `Server.Harvest` pickups; journal page | Flowers as props shown by the day's seed; book is a per-player list |
| Hammock rest, local night sky | `SeatLogic` + `PlazaGround`'s per-viewer sky turn | Personal and display-only |
| Shared dream | presence positions; maybe one `resting` flag | The one wire-format question |

**Performance (CLAUDE.md discipline 3):** the day's picks are computed once on join and on the UTC rollover,
never per frame; night-flower props are a short static list; the night sky is a single colour/uniform
change. No new per-frame cost in the web build.

## Second pass: less drowsy (owner feedback: "maybe too cozy")

The owner asked for **opt-in challenge**, **surprise and mystery**, and **more to actually do**. The
layers above stay as the calm base. This pass adds a deeper, stranger side you can choose to go down.
The pillar still holds ("cozy by default, challenge by choice"): the only "fail" is *waking up*, which
costs nothing, and the surface of Dozewood stays as sleepy as ever. All of it is ⬜ Open.

> **Parked after the owner's third round ("move away from short puzzles"):** sections 4 and 6 below, the dream
> rooms with puzzles, are set aside. Odd Nights (5) stay as optional texture. The direction is now
> "Living in the wood", the **Third pass** further down. Section 4 is kept only so the thinking isn't lost.

### 4. (Parked) Depths: follow the dream down (opt-in challenge, something to do)

Every dream-lantern now has three depths. The surface is what layer 1 already is; the others are chosen.

- **Surface:** walk to the landmark, take the lantern (as above).
- **Deep:** instead of taking the lantern, **Follow it down.** The screen softens and you and your
  companion step into a small **dream room**: a pocket scene for that landmark, set off in an unreachable corner
  of the world (the way Lingerlong's evening terrace is, entered through the doorway with the companion
  leading). It holds one puzzle where **your companion's form matters** (the directed-and-delegated system, used
  for real: you tap to direct it, or say **Go look** and let it work out the rest).
- **Lucid:** the same room, deeper: a three-step chain, and the dream *thins* as you go (the room slowly
  fades at the edges over a minute or so).
- **Waking is never a loss.** If the dream thins out, or a Call ends it, you simply wake at the landmark.
  Nothing is lost; the lantern is still there; ask again. No timers that punish, no health, no fail screen.

One idea per landmark, for the owner to react to (all open, none designed in detail):

| Landmark | Deep dream | What it asks of you |
|---|---|---|
| Pond with three stones | Stepping stones that sink when stood on twice | Remember a route; a **rabbit** can hop the gaps you can't |
| Lantern log | A row of lamps that hum a short phrase | Echo the phrase back by tapping the lamps (a gentle pattern game, with the world's music score) |
| Ring of toadstools | A ring that turns when something stands in it | You and your companion on opposite caps at once (two bodies, like Glintwold's facets) |
| Sleeping boulder | A boulder dreaming over a hidden door | A **bird** sees over it, a **fox** digs under it: pick the form |
| Crooked Arch | An arch whose path folds back on itself | Send your companion through first (**Go look**) and follow its light |

**Pay for depth:** Deep gives two motes; Lucid gives a rare keepsake for that landmark (a **dream-glass**, on
display at home, with a journal line). Small numbers, no ranking. A player who never goes below the surface
loses nothing.

**Honesty about the server:** as with most worlds here, the server can only check "this world, standing at the
lantern" and a per-day claim; whether you solved the puzzle runs on your screen. So payouts stay small and
capped per day, and a cheat gains a few motes at most. If a co-op depth is wanted (below), its state would go
server-side, the way the Ohmstead boards do.

### 5. Odd Nights (surprise and mystery)

About one night in six (chosen by the same UTC date seed, so everyone shares it) is an **Odd Night**. It is
never announced. You notice it, or a friend says "did you see that?". That is the point.

- **The Sleepwalker:** a vast, slow, gentle creature crosses the wood, drifting along a route set by the shared clock
  (the way Ohmstead's runners are, so everyone sees it in the same place with nothing sent). Follow it to where it stops;
  something has been left there.
- **Upside-down night:** the lamps hang from the ground, the sky pools below, and every dream picture is inverted.
  Landmarks are the same places, wrong-way-up.
- **The Wrong Dream:** your companion dreams of a place that is not there. Walk to where it points and nothing is
  there, until the next Odd Night, when something is.
- **A dream that stays:** finish a **shared** dream (layer 2) and the forest keeps a trace for about ten minutes for
  *everyone in the world*: a drifting whale of lanterns, a path of glowing steps. A reason to look up.
- **A quiet thread:** each Odd Night adds one line to the Dream-book about whose dream the wood is. Twelve lines
  in all, no deadline, and the answer lands softly (the owner decides what it is).

**Tone guard:** strange, never frightening. No jump scares, no chasing, nothing that hurts. The wood is dreaming, it
is not haunted. (Also matters if this ever has a young audience, per CLAUDE.md.)

### 6. A shared deep dream (optional, the "stakes between players" idea)

Not chosen by the owner this round, parked here: a Lucid dream that needs **two people's companions at once**
(the toadstool ring is the natural one), with shared server-side state. It is the biggest piece, so it waits.

### Build order, revised

1. Nightly Dream (layer 1): small, and makes the existing quiet toy pay.
2. **One Deep dream** as a pilot (the Crooked Arch or the boulder: the most form-driven), to find out whether a
   dream room *feels* right before making five.
3. Odd Nights, one event at a time, starting with the Sleepwalker (pure function of the clock, cheap, memorable).
4. Deep Night / Dream-book (layer 3), then Shared Dreams (layer 2), then the rest of the Deep dreams.

> **Decided (owner, 2026-11-28):** the third pass ("living in the wood") is the right direction, and all of A to F are
> liked. **Proximity chat stays a separate effort** (not part of this); the fire uses gestures for now. Still open:
> build order and the finer choices below. **A (the Hollow Fire) is built** (owner's go-ahead, 2026-11-28); see "A, as
> built" below. B to F are not.

## Third pass: living in the wood (owner feedback: "not short puzzles; something to live in, or hang out")

The change of aim: people don't return to a place for a task, they return because **it has things to do in it
that are pleasant to do for a while, alone or with others**, and because it is a little different each time. So
this pass is about **verbs for dwelling** (sit, brew, tend, hum, make a corner your own), not goals. Nothing
has a score, a timer or a win. The Nightly Dream (layer 1) stays, but as the day's flavour and a thing to talk about,
not a quest. All ⬜ Open. Order is roughly smallest to biggest.

### A. The Hollow Fire (somewhere to gather)

A ring of logs and a low fire in the middle of the wood (a lit prop, like the Vale's lamps). It's the world's
**hangout spot**, the way Lingerlong's fountain and seats are.

- **Sitting:** Use near a log says "Sit", and you sit; friends see you seated with no new message (the existing
  `SeatLogic`: standing still on a seat's anchor). Your companion curls up beside you.
- **Dream-telling:** when several people are seated round the fire, each companion that has dreamed today lets
  its dream drift up into the smoke as a little picture. Everyone seated sees the day's dreams side by side:
  "Yours was the pond? Mine was the arch." It is the social payoff of the Nightly Dream, with no walking and no
  reward attached.
- **The fire is shared and slow:** it burns lower the longer nobody is there and builds when people arrive. Pure
  function of how many are seated (presence), nothing stored.
- **Communicating:** proximity chat is deferred (CLAUDE.md), so for now a small set of gestures near the fire
  (a wave, a yawn, a hum) which friends see. Open question below.

### B. Drowse-tea (a thing to make, carry and share)

A kettle hangs over the fire. **Gather** herbs and petals as you wander (little pickups that regrow, the way
the Riverbank's stones do), **brew** at the kettle, and carry the cup on your hotbar.

- **Use** a cup while sitting: you sip (a short, warm animation, steam rising), and your companion gets a
  small saucer. Friends see it.
- **Pour for someone:** tap a friend's card to give them a cup. Gifting rather than selling, though cups also
  trade, which suits the item loop (`usable-items-design.md`).
- **What it does** (gently, never required): a cup makes your companion **drowsy faster** for the next while
  (the nap meter fills quicker) and wraps the cup in the day's flavour (a different tea each day by the date, so the
  same kettle is never quite the same).
- Ingredients can be sold or traded, so a Dozewood-grown herb is a thing other worlds' players come for.

### C. The Lamp Round (tending, a ritual not a chore)

The wood's hanging lamps run slow and burn lower over the evening. **Lighting them is an act you can do**, not
a duty: walk the paths with a taper and each lamp you touch glows warmer, and stays that way for the world for a
while (shared, decays back over ~10 minutes, like the felled-tree state). A few regulars keep it lit; nobody must.
- Lamps you've lit and their warmth leave the wood visibly *tended* when people are about, and quiet when they
  are not.
- Your companion trots a pace ahead, stopping at the dark ones.

### D. The Night Garden (grow something together)

A small bed beside the fire, and the existing Deep Night flowers (layer 3) become something you can **plant and
tend** rather than only find. Each visitor can plant one seed in a shared bed; it takes **real hours** to open;
by day's end the bed shows who has been (a little mossy tag per planter, anonymous names only). Everything
flowers, wilts and gets replanted, so the bed is never the same twice. A bloom pressed into your Dream-book
is a keepsake, as before. Server-side shared state (like `Server.Harvest`), small.

### E. Hum (play something together)

A rope of **hanging chimes** (and later one soft instrument, matching the "Instruments" idea in
`usable-items-design.md`). Touch a chime and it rings a slow note from a fixed scale, so any notes sound good
together. Friends nearby hear and see yours ring. No song to get right, no rhythm to hit; two people tapping
at random make something pleasant. The point is that *being there together* sounds like something.

### F. Your Nook (a corner that is yours)

The bigger, more personal one, and the one closest to the north-star UGC line (so it is kept deliberately small
and authored): a few **hollows** on the edge of the wood can be **claimed**, one per player, and furnished from a short
authored list: a cushion, a hanging lamp, a hammock, a shelf for a keepsake, a pot of moss. Slots are fixed,
nothing free-form, no building tools. Claimed nooks are visible to everyone and visitable; yours persists
server-side. The wood becomes a village of corners over time, which is the strongest reason of all to come
back (it is *yours*, and you see other people's).
- Distinct from your **home** (a private place that reflects your finds): a nook is public, in the wood, and a place
  to be seen, not to hide.
- Capped (say 16 per world) with a plain release rule (a nook unvisited for a month is freed), open question below.

### What this does to the earlier layers

- **Nightly Dream** stays, minus "reward you for finding it": it feeds the fire's dream-telling and the day's flavour.
- **Shared Dreams** (layer 2) are now naturally *the fire plus a hammock*: companions asleep together in a hollow
  is a thing friends do, and the extra hidden glade becomes a mild surprise.
- **Deep Night** (layer 3) is what the Night Garden and Lamp Round are for.
- **Odd Nights** (5) become the nights the wood does something unexpected while you are all sitting there, a
  reason to be present rather than a thing to chase.

### Cost, honestly

| Piece | Cost | Note |
|---|---|---|
| A. Fire and seats | Small | `SeatLogic` and a lit prop; the dream-in-the-smoke is a drawing of data you already have |
| B. Tea | Medium | Pickups, one recipe, a use-while-seated item, a gift action |
| C. Lamp Round | Small to medium | Shared decaying per-lamp state, like felled trees |
| D. Night Garden | Medium | Shared per-bed state with real-time growth, server side |
| E. Hum | Small | A fixed scale and a relayed note, like the wish fountain's relay |
| F. Nooks | Large | Per-player persisted placements on fixed slots, a visiting rule; the biggest |

Performance (CLAUDE.md discipline 3): all of it is presence- or event-driven, nothing needs a per-frame
cost beyond what lamps and seats already have.

### A, as built (2026-11-28): every choice below OPEN for the owner's review

The owner said go on A (the fire, log seats, hammocks, your companion curling up beside you, dreams in the smoke,
a few gestures). Everything finer was decided by the builder and is listed here.

**Code.** Pure `FireCircle` (`scripts/world`, 17 tests: warmth from the number of sitters, dreams taking turns);
`HangoutDirector` (`mechanics/`) ties it to the world; `FireView` (flames, sparks, light, smoke, dreams rising);
`GestureBar` (the buttons), `GestureFx` (the glyph over an avatar), new glyphs in `EmoteGlyphs` and icons in
`HudIcons`. Server: `Server.Gestures` (pure, standalone test passes) and the channel's `gesture` -> `gestured` relay.
Spec: a `hangout` block (`fire`, `gestures`), `seats`, `fences` and `sit_lines` in `tools/gen_dozewood_world.py`.
Art: `dz_fire_pit` and `dz_fire_log` in `tools/pixelart/dozewood.py`.

**Judgment calls (all open):**
1. **Where.** At (250, 790), about 270 px north-east of where you arrive, so a newcomer walks past whoever is
   sitting there. A clearing of 92 px was cut by dropping the 3 trees and 2 props that stood in it, after the scatter,
   so the rest of the forest is exactly as it was.
2. **Seats.** Three logs (north, south-west, south-east), two seats each, all facing the flames; the south is open
   to walk up. Logs block as short capsules (like Lingerlong's benches) so you only sit by choosing to. Every
   toadstool seat (14) and both hammocks are seats too; they don't collide, so stopping exactly on one sits you
   (like Lingerlong's pool edge). A hammock's lore no longer says it's too small for you.
   *Since (#191):* seated people are drawn with real sitting poses, and a hammock lies you down (head on its
   pillow). Each seat's height was tuned by eye: the north log's sitters face you and sit a little low, so the
   log is behind their hips; the south logs' sitters have their backs to you.
   *Since (2026-11-29):* you lie IN a hammock, not on top of it: the sling's front (lower) edge is baked as its own
   sprite (`prop_dz_hammock_front.png`, the prop's own lower cloth rows, outline and rope knots, clear of the posts
   and the pillow) and stood in the scenery just in front of the sleeper (the art block's `props.front`,
   `Scenery.add_prop_fronts`), and the sleeper lies 3 px lower (`HAMMOCK_LIFT` -3), so the edge wraps over the
   lower torso and legs while the head, face and feet show. The lip is shown only while someone (you or a friend)
   lies there (`SeatDirector.bind_fronts`, a look every 0.25 s and at once when you lie down or get up): the game
   filters sprites smoothly, so the same edge drawn twice reads a shade darker, and hidden the empty hammock is
   exactly the prop. Open: the lift and how many rows the lip keeps (`HAMMOCK_FRONT_ROWS`) were set by eye.
3. **Warmth.** Embers 0.22 with nobody there, +0.26 per sitter up to 1.0; it builds in about 6 s and burns down
   over about 45 s, so a short absence doesn't put it out. It's never out. Only the six log seats count. Every
   screen works it out from who is drawn sitting, so two screens can differ a little; nothing is stored or sent.
4. **Dreams in the smoke.** The Nightly Dream (layer 1) isn't built, so "what it dreamed" is **this visit's nap**
   (today, always the Crooked Arch). Your dream is published in your identity (`dream`, a short key, the one
   identity field added; the server keeps only a string of up to 24 bytes) so friends round the fire see it. Every
   7 s (the first 2.5 s after someone with a dream sits) one sitter's dream rises, taking turns. All five landmark
   pictures are listed, so the Nightly Dream drops in as data.
5. **Words.** Sitting at the fire says one thing per visit: if your companion has dreamed, "You sit down by the
   fire..."; if not, a nudge toward the nap ("If it had napped somewhere safe and dreamed, you might see the dream
   drift up in it"). Then "Your companion watches the smoke..." when your dream first rises, or "somebody's companion
   has been dreaming" for a friend's. Seats elsewhere in the wood use Dozewood's own `sit_lines` (SeatDirector used
   to say Lingerlong's "the marble is warm" everywhere).
6. **Gestures:** wave, yawn and hum, as round line icons in a pale pill just above the Use button, shown **only while
   you sit** (anywhere in Dozewood, not just at the fire). Shown over your avatar for about 2 s; relayed to everyone
   in the world, at most one per 0.9 s (server) / 1.2 s (client). Only kinds the world's spec offers are relayed.
   No sound yet.
7. **A yawn is catching:** if anyone (you or a friend) yawns within 160 px of your companion, it yawns too a moment
   later (not more than once every 6 s). Waves and hums don't make it do anything yet.
8. **Look.** Pixel flames drawn live at 15 fps (a low rate suits pixel flames), more tongues and taller as it warms;
   sparks; a warm pool of light; lilac-grey smoke; a dream rises as a faint bubble from above the heads of whoever
   sits behind the fire. Everything is hidden and idle while the fire is off screen.

**Verified:** Godot unit suite (new `TestFireCircle`), new `smoke_hollow_fire` (seats, sitting shows the gestures,
the fire builds and burns down, your dream is published and both dreams rise, a gesture over you and over a friend,
a caught yawn, standing hides the gestures), every other smoke test, screenshots under Xvfb checked by eye
(`tests/shot_hollow_fire.gd`). Elixir: `Server.Gestures`' own test passes standalone; the channel tests (relay,
refusals) are written but unrun here (the project needs Elixir 1.15+, and only 1.14 could be installed). *Not
checked:* two real clients, the web build's frame rate, the world-pack build, and the feel.

### E (Hum) and the Nightly Dream, as built (2026-11-29)

The owner chose (2026-11-29): the arch stays the landing hollow's dream every day and the other hollows rotate; a dream's
landmark pays **a few coins, once per landmark per day**; the chimes hang **beside the fire**; the hum gesture plays **a soft
note**. Everything finer was the builder's and is open for review:

1. **Rotation.** Spot k (1 to 3) dreams `rotating[(day + k - 1) mod 4]`, day = UTC days since 1970: a plain shift by one
   each day, so the three other hollows always dream three different places and one rests. Predictable over days, but you
   only see it by napping.
2. **The gift.** Arriving together at today's dream (the same rule as the secret: you and it within reach of it, awake)
   lays a small dream-lantern beside the landmark (personal, only on your screen). Examining it asks the server, which pays
   **3 coins** once per landmark per UTC day. It checks it's one of today's rotating dreams (never the arch), that you stand
   within 150 px of it, and finds the day's ledger row by a fixed correlation id (no new table). Words: "found", "given",
   "already", "faded" in `reveal.daily.lines`.
3. **The secret now needs the landing's hollow.** Before, any hollow dreamed the arch. Now only spot 0 does.
4. **A new dream is a new place.** After you arrive at one dream, napping again (anywhere) dreams again and can be walked to
   again, so one visit can collect several of the day's gifts.
5. **Chimes.** Six tubes on a small wooden frame west of the fire (at 172, 762), Ab4 to Ab5 in Ab major pentatonic (the key
   of Dozewood's lullaby). Tap a tube or examine it to ring it; standing within 40 px, Use says "Ring" and rings them in
   turn, low to high and back. Not while sitting (Use stays "Stand up"; a tap still rings). Relayed to everyone in the
   world, at most one per 0.1 s per player. A struck tube swings and nudges its neighbours.
6. **Hum's note.** A short closed-mouth hum, one of three low notes (Ab3, C4, Eb4) at random, at whoever hummed.
7. **Sound.** The first world sounds in the game. Positional (fades over about 600 to 700 px), and they follow the Sound
   slider through the same curve as the music. Chimes at -14 dB, hums at -16 dB (spec). No separate sound-effects slider.

*Not checked:* how loud it really sounds against the music on a phone, two real clients, the server's channel tests
(written, but the project needs Elixir 1.15+; the pure modules' tests pass standalone).

### C. The Lamp Round, as built (2026-11-29)

The owner chose (2026-11-29): a lamp is lit by **just a touch** (walk up and tap or examine a dim one, nothing needed in
hand), and a lit lamp stays warm **for everyone in the world for about 10 minutes**, then dims. Everything finer was the
builder's and is open for review:

1. **Which lamps.** All 51 hanging lamps (`dz_hanging_lamp`), the landing's own one included: the spec's `hangout.lamps`
   block names the prop type, so a lamp's id and place are its prop's and nothing else had to move. The lantern log (a
   landmark) and the fire are not lamps.
2. **Dim and warm.** Resting, a lamp glows faintly (its halo is now smaller and fainter than before: radius 28, alpha 0.20,
   was 40 / 0.40), so the wood is dusky but never dark. Lit, its light eases up in under a second to a bigger, warmer amber
   pool (radius 66, alpha 0.62) that flickers a little, and the paper glows amber from inside (a small core that flutters
   like a flame). When its time is up it eases back over about 20 s. All of it is the art block's `prop_lights` (`warm`).
3. **A touch.** Tap or Examine a lamp, or Use beside a dim one ("Light", a little paper-lamp icon; within 44 px). From
   further off a tap only says "Walk up to the lamp to light it." Touching a lamp that's already warm tops it back up to the
   full 10 minutes ("It's warm already. Your touch keeps it so a while longer."). The first lamp you light in a visit says a
   little more; after that one of four short lines.
4. **The server decides.** A touch sends `light_lamp`; the lamp lights on every screen, yours included, only when the server
   answers `lamp_lit` (no guess first), so nobody ever sees a lamp warm that the server doesn't. The server checks it's one of
   this world's lamps, that you stand within 80 px of it, and paces each player to one touch per 0.4 s. A newcomer is told
   which lamps are warm and for how long (`lamps`, on joining). State is ETS in `Server.Lamps` (like felled trees): forgotten
   on a server restart, which only means every lamp has dimmed. `LAMP_WARM_SECONDS` sets the time at boot.
5. **Use's place.** "Light" ranks with "Ring" (1), below "Sit" (2), and never while you sit (Use is "Stand up" then).
6. **Your companion.** Out walking (moving at least 20 px/s, not sitting), about once a second it may notice the nearest dim
   lamp within 150 px of you: it looks over and perks up, and its ordinary curiosity often takes it trotting over to sniff it
   (`glance_toward` + `notify_interaction`, tags `light`, which it likes). At most once every 18 s, at a 45% chance each look,
   and not the same lamp again for 4 minutes, so it reads as now and then, not a guide. It never lights one itself.
7. **Nothing about who lit it.** No name over a lamp, no count, no reward: the wood just looks tended when people have been
   about. A tally (or a quiet thanks from the wood) would be easy to add later.

*Verified:* `TestLampRound` (pure state, 20 checks), `smoke_lamps` (27 checks: lamps start dim, a touch sends, the server's
`lamp_lit` lights it and its light eases warm, it dims when its time is up, the join's push restores exactly what's warm,
the companion notices), `Server.Lamps`'s standalone tests (12), and screenshots of a warm lamp beside a dim one
(`shot_hollow_fire.gd -- <dir> lamps`). *Not checked:* the channel tests (written, `world_channel_test.exs` "the lamp round",
but they need Elixir 1.15+), two real clients, how it reads on a phone at real dusk.

### B. Drowse-tea, as built (2026-11-29)

The owner chose (2026-11-29): tea is a **real item** (server inventory like fish, wood and driftwood: in your bag, giftable,
tradeable through the existing trade system, and carried to other worlds). Everything finer was the builder's and is open
for review:

1. **Herbs.** Three kinds, new item definitions (materials, stackable): **Drowsy Blossom** (245), **Moss-mint** (246) and
   **Lilac Sleepbud** (247). They are ordinary `pickups` (Server.Harvest's, like the Riverbank's stones): examine one and
   it's yours, gone for everyone in the world until it grows back (the shared `pickup_regrow_ms`, 3 minutes). 29 in all,
   each region growing the one that suits it (blossoms by the water and in Burrow Banks, moss-mint in the Moss Hollows and
   Hammock Wood, sleepbuds in Lampwick Reach, the Quiet End and Yawning Rise), and four (one of each, two blossoms) between
   where you arrive and the fire, so a newcomer finds a cup's worth on the way. Placed after the forest's scatter with
   their own random stream (not a tree moved), at least 22 px off any tree, prop, seat or other herb's 60 px, out of the
   ponds and the fire's clearing. Drawn as two little sprigs with a faint pale glow (so they read as something to pick,
   not the moss's own litter); the first one of a visit says what it's for.
2. **The kettle.** A round iron kettle on a crook of three poles over the flames (FireView, pixel rects like the flames),
   breathing a thread of steam; it "sings" (thicker steam, a rattling lid) for 3 s when you brew a cup. Only on your own
   screen: a friend's brew isn't relayed (nothing about the kettle is shared). Its examine entry sits just above the fire's.
   The fire's lore now mentions it.
3. **Brewing.** Any **two** herbs make **one cup** (`hangout.tea.herbs`), taken from your biggest stacks first (ties to the
   lower id), so a brew never strips a kind you have little of. No coins. "Brew" on Use (rank 3, above Sit) within 72 px of
   the kettle or sitting on a log round the fire, only with enough herbs; a tap or Examine on the kettle brews too, or says
   two herbs make a cup. The server checks the world has a kettle, that you stand within 90 px of it, a 0.8 s pace, and
   does it in one transaction (herbs consumed, cup granted, ledger rows under one correlation id, txn "craft"); the cup goes
   into the first free hotbar slot. The last cup sipped or poured leaves the hotbar (`Hotbar.remove`, new), so the slot is
   free for the next thing.
4. **The cup.** Item 248, "Cup of Drowse-tea", category `drink` (a new "To drink" group in the bag), stackable, not sold
   (herbs sell to the fishmonger for 1 coin each: just their `sell` price, since the buyer takes materials).
5. **The day's tea.** Seven flavours, one a day by the UTC date (`TeaAlmanac.flavour`, `data/tea.json`): Lilac Hush, Moss
   and Honey, Slow Clover, Lamplight Amber, Pillow Mint, Dusk Rose, Old Owl Blend. Purely the name in the words and the
   colour of the tea in the cup and saucer: a cup is a cup, and its flavour is *today's* when you sip it, not the day it was
   brewed (no per-cup attributes, so cups always stack and trade simply). No server twin: nothing on the server depends on it.
6. **Sipping.** With the cup selected: standing, Use says "Sit to sip" (and a tap says to find a seat); sitting anywhere (a
   log, a toadstool, a hammock, Lingerlong's benches) it says "Sip", over "Stand up" and "Brew". The server takes the cup
   (txn "consume", the sink) at most once per 2.5 s, answers you and tells everyone else in the world (`sipped`, by id; the
   only relay added). Everyone sees, for 4.5 s, a little china cup in the sipper's lap with steam curling up, lifted to the
   lips twice, and a saucer of tea set on the ground just in front of their companion (fades after 45 s; a slow ripple
   on it). The sip is shown when the server answers, not before. Seated-ness is the client's (the server only checks you
   have a cup), so a modified client could sip standing; it costs only its own cup.
7. **What it does.** For 5 minutes after a sip (a second cup never shortens a first; `Net.tea_until_ms`, so it carries
   across a portal), your companion drifts off at a nap spot in **half** the time (`DreamGate.set_fill_scale(0.5)`, clamped
   to 0.1..4; draining, settling and waking unchanged). In Dozewood the sip line adds "A nap spot would be very welcome
   just now"; elsewhere it says nothing about naps. Never needed for the secret or the Nightly Dream.
8. **Pour for someone.** There is no direct give in the game (trading has no UI yet), so a player's card gains **Pour them
   a cup** while you carry one (not for someone you've blocked). The server checks they're in this world, not blocked
   either way, within 180 px of you, and a 0.8 s pace, then moves one cup in one transaction (txn "gift", ledgered both
   ways under one correlation id) onto their hotbar, and tells them ("Mossy Wren pours you a cup of ..."). Anyone nearby
   can be poured a cup, friend or not: a gift can't hurt, and a block stops it.
9. **Words.** In `data/tea.json` (sipping, pouring, refusals: everywhere) and the spec's `hangout.tea.lines` (by the
   kettle). A friend's sip is told only if they're within 420 px, at most once per 20 s.

*Verified:* `TestTeaAlmanac` (29 checks: the daily flavour, the drowsy window, the multiplier, the real data), the new
`TestDreamGate` case (5 checks: half the fill time, draining unchanged, clamped), `smoke_tea` (49 checks: herbs laid out,
drawn and picked, the kettle and "Brew" only with two herbs and near, the server's answers making the kettle sing and the
cup land, "Sit to sip" standing and "Sip" seated, steam and a saucer, the half-time drowse and its wearing off, a friend's
sip with their saucer, the card's pour and its words, and a sip in Lingerlong), `Server.Tea`'s standalone tests (12), and
screenshots under Xvfb (`shot_hollow_fire.gd -- <dir> tea kettle herbs`). After looking: the cup sat on the sipper's head
(moved to the lap and lips, raised with the seat), herbs carried a stone's big dark shadow and looked like the ground's
litter (a smaller shadow and a faint glow), and a friend's line began "a wanderer" (capitalised). *Not checked:* the
channel tests (written, `world_channel_test.exs` "drowse-tea (Dozewood)", but they need Elixir 1.15+), two real clients,
the trade window (none exists yet; cups are ordinary stackable items to it), and how it feels.

### D. The Night Garden, as built (2026-11-29)

The owner chose (2026-11-29): **a seed costs some gathered herbs** (the drowse-tea herbs), and **a planted seed opens after about
an hour** (real time). Everything finer was the builder's and is open for review:

1. **Where.** A bed of nine spots (five behind, four in front, staggered) centred at (366, 776), just east of the fire's clearing
   (about 110 px from the flames, clear of the logs, the kettle and the chimes on the west side). Its clearing was cut after
   everything else was placed: three trees that stood in it were dropped (the forest's scatter and the herbs are otherwise exactly
   as they were). The bed is walkable, not solid: a low border of moss lumps round dark turned soil, a ring of loose earth at
   each spot so the spots read as places to plant.
2. **The seed's cost.** Any **two** herbs (the same rule and picking as a cup of tea: biggest stacks first), the spec's
   `hangout.garden.herbs`. Ledgered as a sink (`txn_type` "plant", the world, spot and kind in its context). No coins.
3. **One seed each a UTC day** per player, in that bed. Gentle: the bed is never filled by one person, and a newcomer can
   always plant once. Use simply doesn't offer "Plant" once you have; examining an empty spot says "plant another tomorrow".
4. **Planting.** Use says "Plant" (a seedling icon, rank 2 with Sit) within 30 px of a free spot, carrying two herbs, not
   sitting, not planted today. A tap or Examine on an empty spot plants it too (or says what the spot is for, without herbs).
   The server checks the world has a garden, the spot, that you stand within 64 px of it (its own last-known position), a 1 s
   pace, that the spot is free and that you haven't planted today; then takes the herbs and writes the row in one transaction.
   The sprout shows on every screen (yours too) when the server's `garden` delta arrives, springing up; nothing is guessed first.
5. **What it becomes.** One of five night-flowers, picked at random by the server when planted (a surprise until it opens; the
   bud shows a hint of its colour): **moonbell** (pale blue-white bells), **lilac starcup**, **lampflower** (amber, glowing from
   inside), **hushrose** (dusky pink) and **sleepwort** (a spray of tiny mint-white florets). Each open flower has a soft light
   of its colour under it and its own line when examined.
6. **Timing.** Sprout for the first quarter of the hour, leafy to 60%, a bud to the hour, **open 20 hours**, **wilted 1 hour**,
   then gone and the spot free (about a day in all, so a daily planter's flower is just going over when they come back).
   Server config (`GARDEN_GROW_SECONDS`, `GARDEN_OPEN_SECONDS`, `GARDEN_WILT_SECONDS`). The stage is a pure function of the
   planting time and the server's clock (`NightGarden` on the client, `Server.Garden` on the server, the same fractions), so
   nothing is broadcast as it grows; the bed is pushed whole on join (`garden`, `full: true`, with the timings) and as one
   planting per change.
7. **Who has been.** Each planting has a little pale wooden tag on a twig, mossy on top, beside it. Examining any planting
   reads it: "A sprout, with a little mossy tag beside it: Mossy Wren. It will open in about 40 minutes." The name is the
   server's generated name for the planter **as it was when they planted** (stored on the row; a later reroll doesn't change
   an old tag). Never anything typed.
8. **Pressing.** Examining an open flower reads its tag and its line, and adds "It would press beautifully into a dream-book,
   if you had one." (Since built: see "Deep Night and the Dream-book, as built".) `GardenDirector.on_press` (a Callable) is its hook: when set, it is handed the
   bloom (`{ kind, name, by, at, spot }`) and the dream-book line is left out. Nothing is taken from the bed by pressing.
9. **Small words.** A friend's planting within 420 px says "Mossy Wren plants a seed in the Night Garden."; a flower opening
   within 320 px of you says "A flower has opened in the Night Garden." Planting says so (the first time in a visit, a little
   more: come back in about an hour).
10. **Your companion.** About once a second it may notice a flower that opened within the last 30 minutes, within 160 px of you
    (not while you sit): it looks and goes to sniff it (`glance_toward` + `notify_interaction`). At most once every 25 s, a 40%
    chance each time, the same flower not again for 10 minutes.
11. **Persistence.** A small table, `garden_plantings` (one row per world and spot, replaced on replanting; a new migration),
    read lazily into `Server.GardenBed` (a GenServer that also serialises planting so two players can't take one spot) and
    swept of wilted-away rows every 10 minutes. So a bed survives a server restart.
12. **Look.** The bed is a WorldArt prop (flat, under everyone). Each spot is one `Sprite2D` in the depth-sorted Scenery
    (you walk in front of or behind a flower) showing one frame of `dz_garden.png` (rows: kinds; columns: sprout, leafy, bud,
    open, wilted), touched only when its stage changes (looked at once a second). Pixel art in `tools/pixelart/dozewood.py`.

*Verified:* `TestNightGarden` (31 checks: the stages from the clock, restore and deltas, one a day, nearest free spot, gone and
newly open), `smoke_garden` (43 checks: the bed by the fire, no "Plant" and nothing sent without herbs, "Plant" with two, the
server's delta making the sprout spring up with its tag, one a day, leafy / bud / open (glowing) / wilted / gone from the clock,
the open flower's tag and the dream-book hook, a friend's planting and its tag, the join's whole bed and a rebuilt world, a
refusal's words, the companion's sniff), `Server.Garden`'s standalone tests (11), the unit suite and the Dozewood smokes, and
screenshots under Xvfb (`shot_hollow_fire.gd -- <dir> garden garden_open garden_empty`). After looking: the tag's stake was a
heavy dark post that drew the eye (now a small pale label on a short twig), a wilted head was cut off at the frame's edge, and
the empty bed's spots didn't read (now each has a ring of turned earth). *Not checked:* the channel tests and
`Server.GardenBed` (written, `world_channel_test.exs` "the night garden (Dozewood)", but they need Elixir 1.15+ and a
database), the migration against a real database, two real clients, the web build's frame rate, and the feel of waiting an hour.

### Deep Night and the Dream-book, as built (2026-11-29)

The owner chose (2026-11-29): the night is **only on your own screen** (friends just see you lying in the hammock), and the
**Dream-book is a section of the existing journal**, not its own book. Everything finer was the builder's and is open for review:

1. **What brings the night.** Lying in a hammock (a seat whose pose is "lie"; both of the wood's hammocks), sat there on purpose
   or stopped right on its anchor, for **4 s**. Toadstools and fire logs don't. Then the night comes down over **6 s**. Getting up
   part way through the 4 s starts the wait again; once the night has begun, it finishes coming down even if you get up.
2. **It lingers.** Up again (or walked off), the night **holds 90 s**, then eases back to dusk over **20 s**: about two minutes
   to walk to a flower (you walk ~118 px/s; the nearest flower to each hammock is 180 px and ~450 px away). Lying down again
   in the meantime brings it straight back. Leaving the world ends it. All four numbers are the spec's `hangout.deep_night`.
3. **What the night looks like.** The wood's wash (CanvasModulate) eases to a deep blue `[0.50, 0.55, 0.86]` and the vignette
   to a near-black blue at strength 0.66, layered over the day cycle (which keeps running underneath); every lamp glows at
   least half lit (the Lamp Round's warm look at 55%, its paper glowing too) and every prop light 45% bigger and a little
   stronger; up to three times the fireflies, a little brighter. A line when it comes ("The dusk deepens into night, just for
   you. Somewhere in the wood, moon-flowers are opening.", shorter after the first time in a visit) and when it goes.
4. **Your companion** curls up beside the hammock (SeatDirector already rests it beside any seat). At night, out walking with
   you, it now and then (at most every 20 s, half the time, the same flower not again for 5 minutes) looks toward an open
   moon-flower within 220 px and often goes to sniff it: a hint, not a guide.
5. **The twelve.** Moonpenny, owl's lantern, hushbell, silver yawn, starmoss, dreamthistle, lullaby lily, night-candle,
   mothwing, sleepy-eye, drift poppy, pillowcap: each a small pixel-art picture (18x26, `tools/pixelart/dozewood.py`,
   `MOON_KINDS`), its own glow colour and a line when you find it. One fixed spot per kind, spread by region (one or two per
   region), placed after everything else with their own random stream, at least 24 px off any tree, prop, seat, herb or garden
   spot, out of the ponds, the fire's and the garden's clearings and the landmarks', and at least 260 px from each other (not one
   existing thing moved).
6. **Which four.** Days run in **cycles of three**; each cycle shuffles the twelve by a small integer hash of its number and
   each day takes the next four. So every kind opens once in every three-day cycle, in different company each time: a daily
   visitor could fill the book in three days, an occasional one over a few weeks, and nobody waits long for the last one.
   `MoonAlmanac` (client) and `Server.MoonFlowers` (server) are held to the same test vectors.
7. **Showing.** The four open flowers fade in late in the coming night (from about half-way) and close early in the going; in
   between they are drawn brighter than white so they stay luminous under the dark wash, with a soft light of their colour
   under them, rising a little as they open. While hidden they can't be examined or tapped (the examine bubble skips them),
   so the day gives nothing away.
8. **Pressing.** Examine or tap an open one within 60 px (the server's reach; a tap may start 14 px further and then says to
   walk up): its line, then `press_flower`. The server checks it is one of **today's four** and that you stand by its spot;
   it can't see the night (that's your screen only), so a modified client could press a flower by day if standing at today's
   spot: harmless. Pressing takes nothing from the wood (it stays open for others). One row per flower in a new small table
   `dream_book_pages` (user, page, when; a migration), `Server.DreamBook`. A second press of a kind you have says it's there
   already. A 0.5 s pace.
9. **The Night Garden.** An open garden flower presses into the same book (`GardenDirector.on_press` -> `press_garden`): the
   server checks an open planting of that kind in this world's bed, within the garden's reach. Its dream-book line is said only
   the first time; after that the garden's own line stands alone.
10. **The Dream-book page.** The journal now has two tabs, **Finds** and **Dream-book**. The book comes with the journal
    (`dream_book: { pages, lines }` on the `journal` push), so a friend's journal shows their book too. Moon-flowers as a 4x3
    grid with "N / 12" (pressed: the picture and its name; not yet: a faint outline and "?"), then "From the Night Garden" (the
    five kinds, the same way), then **Odd nights**: `lines` from the server (`Server.DreamBook.lines/1`), shown as quoted lines
    when there are any. Nothing writes them yet; that is Odd Nights' job. Pictures from `assets/sprites/dream_book.png` (its own
    small file, used only by the journal, so it ships in the base download rather than Dozewood's world pack); names from
    `data/dream_book.json`, both written by the generators.
11. **All twelve.** The twelfth press says "That's all twelve. Your Dream-book is full of the wood's night, pressed and quietly
    glowing." and the page shows a gold line under the grid. No reward, no keepsake at home (a home keepsake would be a
    discovery, which would put a Dozewood find in the Gateway's "found" marks): open for review.
12. **No dream-motes.** Layer 3's "a flower also pays one dream-mote" isn't built (the mote material was never decided);
    pressing pays nothing.

*Verified:* `TestMoonAlmanac` (24 checks: the shared vectors, every kind once a cycle, an uneven cycle, the night's timing:
the wait, the fall, the hold, lying again, the rise back, reset; the spec), `smoke_deep_night` (47 checks: twelve flowers laid
out hidden and unexaminable, today's four; lying: dusk for 4 s, then the night with its line, the deep wash, lamps and motes
lifted, today's four and only those showing and examinable; up: the night holds, walk-up, the press asked, the server's new /
already / twelfth / refusal words, the garden hook; then dusk again, the flowers closed and unexaminable, the wash restored;
the journal's Dream-book tab drawing pressed and unpressed, the garden row, the odd-nights place), `Server.MoonFlowers`'s
standalone tests (8), the unit suite and the Dozewood smokes, and screenshots under Xvfb (`shot_hollow_fire.gd -- <dir>
deep_night moon_flower dream_book`). After looking: the lamps hardly showed at night (the dark wash ate their faint halo, so
every lamp is now at least half lit at night), the flowers' light was too faint to find them by (a bigger, brighter glow), the
hushbell's bells ran together and the starmoss was a green lozenge (redrawn). *Not checked:* the channel tests (written,
`world_channel_test.exs` "the dream-book (Dozewood)", but they need Elixir 1.15+ and a database), the migration against a real
database, two real clients, the web build's frame rate at night (the extra fireflies are the only per-frame addition), and how
long the walk feels.

### Shared Dreams and the Moon-Hollow, as built (2026-11-29)

The owner chose (2026-11-29): the **Moon-Hollow is a real hidden glade** you can walk to in Dozewood; it lights up and lets you
in only after a shared dream; walking there together leaves **a gift for each** of you. Everything finer was the builder's and is
open for review:

1. **The one wire change.** Your identity carries `rest`, the index of the nap spot your companion sleeps in, only while it is
   asleep (not while drowsy). Published by `SharedDreamDirector` from the nap's state (polled 4 times a second, sent only when it
   changes), not from inside DozeDirector, so the nap stays free of networking. The server lets through a whole number 0 to 63
   (`Server.MoonHollow.rest/1`, in `activity/1`).
2. **A friend's sleeping companion.** Their puppet lies down (`CompanionView.set_resting` now works on a puppet: pose only) with
   z's over it (its own `DreamBubble`, "SharedDreamBubble"). No dream picture for a friend's solo nap; only a shared one shows.
3. **When it's shared.** Your companion asleep in spot k, a friend's identity saying spot k, and (if this screen has their
   companion's position) their companion within 1.5 x the spot's radius of it, for **2 s** together (`hold`). It stays shared while
   anyone is still asleep there and **6 s** after the last one wakes (`linger`); it ends at once when your own companion wakes.
   Pure `SharedDream` (`scripts/world`, 22 checks). Three or more companions in one hollow share one dream.
4. **What it looks like.** ONE bubble per shared dream: it grows by a third, rides higher, floats over the middle of the dreamers'
   companions, its rim turns moon-silver and doubled, with eight motes (some little stars) instead of four. Your companion's bubble
   draws it; each friend's companion only sends its trail of thought-circles to it (on their screen it's the other way round). The
   picture is the Moon-Hollow at night (`dz_dream_moon_hollow.png`: a big moon, stars, the glade full of moonlight, its seven stones
   lit, two small companions curled up in it), baked in the other dream pictures' style. While shared it replaces your own dream's
   picture; when it ends your own dream comes back (and your own dream's walk to its landmark still works).
5. **Words.** "Your companion and <name>'s are dreaming the same dream: a round glade under a moon, somewhere quiet where the wood
   rises, far to the north-east." (or a nameless version for three or more), "Another companion has joined the dream.", and when it
   ends, "...Somewhere in the wood, a glade is still glowing." The direction is the only guide: no marker, no arrow.
6. **The glade.** At (1300, -1000), the north-east corner of Yawning Rise, behind the trees; a natural gap in the scatter, cut to a
   70 px clearing after everything else was placed (one oak dropped; nothing else moved). A flat prop, `dz_moon_hollow` (a wide dip
   in the moss with seven pale stones half sunk in its rim), examinable on an ordinary night ("Something about it makes you look up,
   though there's no moon in Dozewood."). Bushes and stumps are kept out of it by a new spec list, `understory_clear` (the client's
   understory is scattered at load).
7. **Lit.** After a shared dream (this visit, on your own screen only) `MoonHollowView` eases in: a soft shaft of moonlight, a pale
   pool filling the dip, the seven stones glowing in slow turns, motes rising. Drawn at 12 fps, only while lit and on screen. It
   stays lit for the rest of the visit, whatever happens to the dream.
8. **The gift.** You within 70 px of the glade's centre and your companion within 110 px, after a shared dream this visit: a
   moon-lantern is laid in the moss (on your screen; the dream-lantern drawing, tinted moon-blue) and your companion looks toward the
   glade as you come within 320 px. Examine it: **5 coins** (the Nightly Dream's gift is 3), **once per UTC day** (a fixed ledger
   correlation id per player and day, no new table), and the Moon-Hollow goes into your Dream-book. Each dreamer takes their own;
   nobody has to arrive together, and a friend who never walks there loses nothing.
9. **What the server checks.** `shared_dream` (with: the partners' ids): honoured only for partners in this world now whose identity
   says the same spot as ours (Presence), at most 4, at most once a second; it notes "together:<their name>" pages in our Dream-book
   (`shared_dream_noted` names the new ones) and remembers, for this channel join (this visit), that we shared a dream. `moon_gift`:
   that remembered shared dream, standing in the glade (our own last-known position), the day's cap. It can't see the dream itself:
   two players who both claim the same spot index in their identities, standing anywhere, could have it noted. Harmless (their own
   books, 5 coins a day).
10. **The Dream-book.** A new section, **Dreamed together**: "Dreamed together with <name>." once per person (kept by name), and a gold
    line once you've found the glade. Pages are `together:<name>` and `hollow:moon` in the existing `dream_book_pages` table (no
    migration).
11. **The fire.** The Moon-Hollow's picture is in the fire's `dreams`; your companion's latest dream, if it was shared, is
    `moon_hollow`, so it drifts up in the smoke for whoever sits round the fire.
12. **Pays nothing else:** no dream-motes, no keepsake. "Once per pair per day" from layer 2 became once per player per day (simpler,
    and the same for a pair of friends).

*Verified:* `TestSharedDream` (22 checks: partners, the hold and the linger, a third joining, waking, different spots never sharing,
reset; standing together at the glade), `smoke_shared_dream` (38 checks: the glade in the world, dark and idle; a friend's flag lays
their puppet down with z's; different hollows: published, not shared, glade dark; the same hollow: shared after the hold, both
bubbles, the server told who with, the line, the glade lit; waking ends it, the fire's dream is the Moon-Hollow, the friend waking
gets their puppet up; near the glade no gift, in it the gift, taking it asks, the server's yes pays and says so, not laid again; the
book's new line; the Dream-book page), `Server.MoonHollow`'s standalone tests (5 tests), the unit suite and the Dozewood smokes;
screenshots under Xvfb (`shot_hollow_fire.gd -- <dir> shared_dream moon_hollow moon_hollow_dark dream_book_together`). After
looking: the two companions each drew their own big bubble, overlapping (now one bubble between them, the other sending its trail
to it); the glade's light was drawn under the ground (it now stands in the y-sorted scenery at the dip's north rim) and was too faint
(brighter, with a softer three-layer moonbeam); bushes grew in the glade (`understory_clear`); the dream picture's glade sat too low.
*Not checked:* the channel tests (written, `world_channel_test.exs` "shared dreams and the Moon-Hollow (Dozewood)", but they need
Elixir 1.15+ and a database), two real clients, the web build's frame rate, and how far the walk to the corner feels.

### Odd Nights, as built (2026-11-29)

The owner chose (2026-11-29) to build **all four**: the Sleepwalker, upside-down nights, the quiet thread and a dream that stays
(the Wrong Dream is not built). Tone guard kept: strange, never frightening; nothing chases, nothing hurts, nothing jumps out.
Everything finer was the builder's and is open for review:

1. **Which nights.** Exactly **one UTC day in every block of six** is odd (a small integer hash of the block's number picks which),
   so it's never more than ten days between two and occasionally two fall close together across a block edge. The same hash picks
   the kind, Sleepwalker or upside-down, about half each. Pure `OddNights.kind` (client) and `Server.OddNights.kind/1` (server),
   held to the same test vectors. Nothing is announced; the lines below are what you get for *noticing*.
2. **The Sleepwalker.** A great round hill of soft lilac-grey fur, a blanket of moss on its back with ferns and a few small
   glowing night-flowers in it, a big drowsy head held low, long soft ears, eyes shut in two curves, a pale snout and a blush, a
   striped nightcap flopped forward with a glowing pom-pom, four stumpy legs and a puff of a tail (`dz_sleepwalker.png`, 184x124
   a frame, bigger than the great trees' 132x128; four frames of a slow heavy walk at 1.5 fps, one resting frame with its legs
   folded and its head on its paws, a slow breath). A few z's drift up from its cap. Original, and meant to read as sleepy and
   a bit silly rather than huge and looming.
3. **Its route.** A loop of twelve points through all eight regions, passing just north of the landing (so a newcomer may meet it
   on arrival), never across water (asserted by the generator and the tests), at 15 px/s, resting **150 s** at four places: about
   **18 minutes a round**, so it rests somewhere in the wood several times an hour. Its place is a pure function of the shared
   clock (`SleepwalkerPath`, `Net.server_unix_ms`), so everyone sees it in the same spot with nothing sent. The resting places are
   the nearest open moss (no tree within 46 px, clear of ponds, the fire and the garden) to where it would like to rest, found
   after everything else was placed: not one tree, prop, herb or flower moved; bushes are kept out of them (`understory_clear`).
4. **Through the trees.** It stands in the y-sorted Scenery and collides with nothing: trees in front of it hide it, it covers the
   ones behind. No fading, no special casing.
5. **Its gift.** When it moves on from a resting place, something lies where it lay (a curl of warm moss with a tuft of its fur
   and one small glowing flower, `dz_sleeper_gift`) until it **leaves the next resting place** (about five minutes), so on a
   Sleepwalker night exactly one is always lying somewhere and it only appears once it has gone. It's the same for everyone (the
   path decides), not "only if you followed it". Examine it within 90 px: **4 coins, once per UTC day** (`sleepwalker_gift`; the
   server checks tonight is a Sleepwalker night, that you stand at one of its resting places, and the day's ledger row by a fixed
   correlation id). The server has no twin of the route, so it can't check that the creature has *left* that place: a modified
   client could take the day's 4 coins at a resting place while it still rests there. Harmless. If you watched it go, a line says
   so ("It gets up and wanders on. Where it lay, something has been left in the moss.").
6. **Your companion** is curious: while the creature is within 320 px of it (and you), at most every 18 s and half the time, it
   looks up at it, and more often than not trots to a spot alongside it, a little ahead, on your side ("Your companion watches it,
   ears up, and trots a few steps alongside.", once a visit). It never follows for long.
7. **Upside-down night.** Presentation only, cheap flags read by the existing views: every hanging lamp's sprite and light are
   mirrored about its foot line (`WorldArt.set_upside_down`), so it hangs down from the moss; each pond holds an opaque night sky
   (deep blue, forty-odd twinkling stars, a pale glow toward the near shore, a thin upturned moon in the biggest; `UpsideSky`, a
   child of WorldArt, redrawn 8 times a second while on screen); every dream picture is drawn upside-down: a companion's bubble,
   a shared dream's, a friend's, and the fire's smoke (`DreamBubble.upside_down`, a static flag, and `DreamBubble.draw_picture`).
   The moon-flowers, the Moon-Hollow and the landmarks are untouched (the same places).
8. **Noticing** (the quiet thread's trigger): on a Sleepwalker night, the creature within 360 px of you; on an upside-down night,
   standing within 70 px of a lamp. Either says a line the first time in a visit ("Something vast is walking through the trees,
   slowly, with its eyes shut. It is fast asleep." / "The lamp is hanging from the ground. You look up. The sky is where it should
   be. Mostly.") and tells the server once a day (`odd_night_seen`). Taking the gift counts too.
9. **The quiet thread.** The server writes an `odd:<day>` page in the Dream-book (the existing `dream_book_pages` table, no
   migration), so one line per odd UTC day at most, and the book's `lines` are the first N of twelve (`Server.OddNights.thread/0`).
   The new line is shown 4.5 s later (so the line about what you noticed is read first): "A line writes itself in your
   Dream-book: “...”". The answer (owner to confirm): **the wood is the dream of the very first companion**, who came here with
   nobody and lay down to wait, dreaming of everyone who would one day come with a companion of their own. Lines 1-12:
   "The wood is dreaming..." / "Somebody fell asleep here, long before the moss..." / "...small, and they slept curled up..." /
   "Nobody hung the lamps..." / "...never once woken..." / "...waiting for someone. Not worried..." / "The hollows are the shape of
   where they curled up..." / "They dream of footsteps on the moss. Yours sound right to them." / "The Sleepwalker isn't someone
   else. It's the dreamer, out for a walk inside their own dream." / "Every companion who naps here dreams a little of the
   dreamer's dream..." / "The dreamer was a companion once: the very first..." / "The wood is the first companion's dream, of
   everyone who would one day come here with a companion of their own. Tonight it dreamed of you."
10. **The Dream-book page.** A section "Odd nights N / 12" with a one-line note, the lines quoted, the twelfth in gold. The
    `odd:` pages themselves are left out of the journal's `pages`.
11. **A dream that stays.** It comes when a shared dream **ends** (`SharedDreamDirector`'s "end" sends `dream_ended`). The server
    honours it only after a `shared_dream` it noted this visit, once per such dream (`dream_pending`); if a whale is already
    swimming in that world, nothing changes (not restarted, not extended). It lasts **10 minutes** (`Server.DreamStays`, ETS,
    `DREAM_STAYS_SECONDS`), is broadcast to the world (`dream_stays` {start, until}, the server's wall clock) and pushed on join while
    it lasts. It isn't tied to an odd night.
12. **The whale.** One great paper lantern in the shape of a whale, lit from inside with its ribs showing, a sleepy shut eye and a
    smile, two lanterns for its tail fluke, one for a fin, three dangling from its belly, motes falling (`LanternWhaleView`, drawn,
    not baked). It is **high above**, so it swims across the *sky of the screen* the way high clouds would (a pure function of the
    time since it began, `OddNights.whale_at`): everyone sees it at the same moment, wherever they are in the wood, crossing every
    90 s, turning back at a different height each time, fading in over 8 s and out over the last 25 s. Drawn over the scenery
    (absolute z 60), under the HUD. A line the first time ("High over the wood, something made of lanterns is swimming slowly
    through the air. A dream, staying a while.").
13. **Midnight.** The day is looked at again every 5 s, so a night that turns odd (or ordinary) at 00:00 UTC changes while you're
    there: the creature walks in (or is simply gone), the lamps turn over.
14. **Override.** Server `ODD_NIGHT=sleepwalker|upside_down` (`config :server, Server.OddNights, force:`); client
    `-- --odd-night=<kind>` (or `OddNightDirector.force` in tests). No visible UI.
15. **Pays nothing else:** no dream-motes, no keepsake, nothing at twelve lines but the gold line.

*Verified:* `TestOddNights` (48 checks: the hash and the shared vectors, one odd night in every block of six, both kinds, the
override; the route: period, walking, resting, heading, how long until, the repeat, the shared clock's big numbers; the gift: not
while it rests, there once it leaves, there until it leaves the next, always exactly one; the whale's flight; Dozewood's spec: four
rests, an 18-minute round, never in a pond, resting in open moss), `smoke_odd_nights` (44 checks: an ordinary night is ordinary; a
Sleepwalker night: in the scenery, where the clock says, walking 150 px in 10 s as the path says, resting with its resting frame;
the gift not while it rests, laid at the resting place once it leaves, on the examine list, the line when you watched; too far says
walk up, close asks the server, the yes removes it and says the coins and the thread's line; no second gift tonight; noticing once a
day, again on the next odd night, the line waits then shows; an upside-down night: the creature gone, lamps flipped, sky in all five
ponds, dreams flipped, a lamp noticed with its line; back to ordinary; a finished shared dream tells the server, `dream_stays`
brings the whale, it swims, it's gone after ten minutes; the Dream-book page), `Server.OddNights`'s standalone tests (7 tests) and
`Server.DreamStays`'s (2 tests), the unit suite and the Dozewood smokes; screenshots under Xvfb (`shot_hollow_fire.gd -- <dir>
sleepwalker sleepwalker_rest upside_down whale dream_book_thread`). After looking: the nightcap first read as a strap across its back
(redrawn as a proper cone flopping forward), its ears were hidden under its head (now drawn over it, inked by their edge), the
resting z's stacked in a column (now drift off diagonally), a flipped dream picture was drawn below its bubble (a negative-size
rect: now a mirrored transform), the ponds' sky read as plain dark water and showed seams where ponds overlap (opaque, more and
brighter stars), and the whale first read as a caterpillar of lanterns (now one whale-shaped lantern with a round nose). *Not
checked:* the channel tests (written, `world_channel_test.exs` "odd nights (Dozewood)", but they need Elixir 1.15+ and a database),
two real clients seeing the creature in the same place and the whale at the same moment, the web build's frame rate (the creature
moves one transform a frame; the whale is ~60 draw calls a frame while it swims), and how the creature feels at real walking pace.

### F. Your Nook, as built (2026-11-29)

*(Reshaped the same day into tree-hollow cottages, with one spot per job and a first-person night watch: see "Nook
cottages, as built" below. Items 1, 2, 3 (where you stand), 7 (where you stand), 8 and 13 below describe the first build.)*

The owner chose (2026-11-29): **furniture is a free set to choose from**: each slot offers a few authored choices, free; a
place to make yours, not a shop. Kept deliberately small and authored (no free placement, no building tools: not UGC).
Everything finer was the builder's and is open for review:

1. **Where.** Fourteen nooks, one near each of fourteen hand-picked spots round the edge of the wood (about 250 px in from
   the border: three along the north, four down each side, three along the south). Each moves (rings outward) to the
   nearest place clear of every landmark and nap spot (+30 px on their clearings), the ponds, the Moon-Hollow (220 px),
   the fire and the garden, every seat, lamp, log and other prop (70 px), the herbs, moon-flowers and the Sleepwalker's
   resting places (60 px) and its route (70 px), and 300 px from each other. Placed after everything else: the trees (7),
   ferns and moss mounds (3) within 50 px of a nook were dropped afterwards; nothing else moved. No bushes in them
   (`understory_clear`).
2. **The look of a nook.** A wide shallow dip in the moss (88 x 30 px, `dz_nook`, a flat prop), a shade deeper in its
   bowl, moss lumps round its lip (inked only along the back, so it doesn't read as a pond), three sleepy flowers. Its
   **free marker** is a bent crook pushed into the moss on its right, with an **empty hook**. Claimed, a small wooden
   **tag** is tied to the crook (the owner's), and the lamp slot hangs its lamp from the same hook. The name is not drawn
   in the world (the game has no in-world text anywhere); examining reads it.
3. **Claiming.** Standing within 30 px of a free nook's middle, Use says "Make it yours" (rank 3, so it beats Sit there);
   a tap or Examine within 46 px does the same, and from further off examining says it's free. The server checks you
   stand within 64 px (its own last-known position), a 1 s pace, and that it's free. The first time, it comes **at its
   defaults: a moss cushion and nothing else** (so a claimed nook already looks lived in); after that, laid out the way you
   last had one (14 below). The tag appears when the server answers, on every screen at once; your companion is delighted.
   *(Changed 2026-11-29, owner's decision: no "lapsed" claims any more; see 11.)*
4. **One each, and moving.** If you have a nook in this world already, the first ask says "You've a nook already. Make
   this one yours instead, and let the other go? Ask again to move." and Use says "Move here" for 10 s; the second ask
   moves you, your furniture coming with you (14). The old nook goes back to an empty hook for everyone (`freed`). Per
   world, as the brief said (only Dozewood has nooks). *(Revisited 2026-11-29: kept. Claims are short now, but one each
   still matters in a shared space, and the second ask costs nothing.)*
5. **The slots and choices** (all free, `hangout.nooks.slots`): **Cushion** lilac / moss / amber / none; **Lamp** paper lamp
   / lantern in a jar / none; **Somewhere to rest** hammock / log bench / none; **Shelf** a shelf for a find / none; **Pot**
   moss / sleepbuds / fern / none. Five slots, so a nook can hold up to six pieces (the lamp hangs on the crook).
6. **The shelf.** Shows **one find**, chosen by the server when you put the shelf out: your **favourite keepsake** (the first
   your companion chose for home), else your **newest find**, else a pale pebble ("kept for later"). It is drawn as a small
   curio in a glass bell-jar, tinted with the find's keepsake colour, and named when examined ("On its shelf, under a little
   bell-jar: a hedge seed."). It doesn't draw the find's own keepsake art (that is many different home props). It is picked
   again whenever you choose the shelf, not every visit.
7. **Arranging.** In your own nook, within 18 px of its middle, Use says "Arrange" (at its edge, by a seat, Sit has the
   button); a tap or Examine anywhere in it opens the sheet too. `NookPanel` (a CozySheet: "Your nook", "Make it yours", a row
   of pills per slot, the chosen one lit, "Done"). A tap changes the choice in the sheet; 0.35 s after the last tap (or on
   closing) the whole arrangement is sent once. The world changes when the server's `nooks` delta arrives; new pieces spring
   up. Both sides check the arrangement against the spec's list (`NookRules.arrange`, `Server.Nooks.arrange`: unknown slot
   or choice refused; a slot left out keeps its choice). Server: 250 ms pace, within 120 px of the nook.
8. **Seats for anyone.** The hammock (the wood's own hammock art, its front lip shown over whoever lies in it, as at the
   wood's own hammocks), the log bench (sit facing you) and the cushion (sit facing you) are real seats. `SeatLogic` now
   takes **added seats** (`add`, appended after the world's own so no index moves) and **off seats** (`set_enabled`; an off
   seat is never sat on or offered). Every nook's three possible seats are added once when the world is built and switched
   on as furnished; friends are drawn sitting or lying there with no new message (the usual rule). The nook's furniture
   doesn't collide (like the wood's hammocks and toadstools): stopping right on a seat's anchor sits you down.
9. **Your companion.** Walking into your own nook it is pleased (a delight and "Your companion pads round your nook once,
   then settles, pleased to be back."), at most every 90 s. Nothing else: no resting there when idle.
10. **Friends.** A nook claimed within 420 px of you says "<Name> has made a nook theirs." (the claim's broadcast carries
    `claimed: true`, so a rearrangement, or a claim laid out from memory, isn't mistaken for one or the other); examining
    someone else's reads "<Name>'s nook, for now. Anyone may sit a while." plus its shelf. The name is the owner's current
    generated name (refreshed on their visits).
11. **While you're here, plus 3 minutes** *(2026-11-29, owner's decision, replacing the 30-day rule: "the claimed nook should
    be for much shorter... only stay claimed for 3 minutes after the player leaves... This is a shared space and people can
    be courteous.")*. A claim lasts while its owner is in Dozewood, plus 180 s after they leave by any route (a portal,
    closing the game, a dropped connection). `Server.NookWood` **monitors each world channel process** that joins
    (`visit/3` is called from it), so a crash or a socket that just vanishes counts the same as a clean leave, with no
    reliance on `terminate`. A player may have more than one session for a moment (a newer device taking over overlaps the
    old one); the grace starts only when the **last** of their sessions in that world goes (`Server.Nooks.arrive/depart`,
    a list of pids per world and player). Coming back within the grace cancels it. When it ends, a timer
    (`Process.send_after` to the soonest deadline, +50 ms) frees the nook and broadcasts `nooks` with it in `freed` to the
    world; just before freeing, Presence is asked once more, and an owner it still lists (a session NookWood lost track of,
    say after NookWood itself restarted) is given another grace rather than losing the nook. `NOOK_GRACE_SECONDS` at boot
    (`grace_ms`, default 180 000). `NOOK_RELEASE_DAYS` and the visit stamping are gone.
12. **Persistence** *(reshaped 2026-11-29)*. The `nooks` table is now **one row per world and player**: `nook` (the one they
    hold now, or NULL), their name, and the arrangement and shelf they last had (jsonb); unique on (world, player) and on
    (world, nook) (Postgres lets the NULLs repeat). No `visited_at`. The migration (`20261129180000_create_nooks.exs`) was
    edited in place rather than followed by a second one: it was committed today on this unmerged branch and has never run
    against a shared database. Claims could have lived in memory only, like the lamps, but then a deploy would free every
    nook at once and the arrangement memory would be lost; one small row per player keeps both. On boot (and on the first
    call if the database wasn't ready), every stored claim is loaded and given a **fresh 3-minute grace** (nobody is here
    yet), so a claim whose owner doesn't come back is freed 3 minutes after the restart. A claim (any other row naming the
    nook cleared, ours upserted) is one transaction; a release or a lapsed grace sets `nook` to NULL and keeps the rest.
13. **Cost.** Nothing per frame: every 0.25 s, only if you've moved, "which nook am I in?" (fourteen distances). A nook's
    sprites (Sprite2Ds in the Scenery, cut from one atlas) are rebuilt only when its claim changes. The lamps' glow is the
    garden's GlowDot (drawn once). Server: one monitor per world session in a world with nooks, one timer per soonest
    grace, no sweep while nobody is graced.
14. **Arrangement memory** *(2026-11-29, recommended in the brief, taken)*. Your last arrangement and shelf are kept per
    player per world (in the table, cached in NookWood), and **any** nook you make yours again (or move to) is laid out the
    same way, checked against today's list (a choice since taken off it goes back to its default). The shelf comes back
    as it was (it is still re-picked whenever you choose the shelf in the sheet). The claim line then says "You hang your
    tag on the crook and set it out just the way you had it."
15. **Let it go** *(2026-11-29, owner's decision)*. The arrange sheet has a quiet **"Let it go"** pill beside "Done" (the
    secondary pill style, not the coral of Leave: it isn't leaving the world). **One tap, no question**: since the
    arrangement is remembered nothing is lost, so a confirm would only nag. A last change still waiting in the sheet is
    sent first, so it's remembered too. Examining your own nook from further off now opens the same sheet with just the
    note and "Let it go" (heading "Your nook, for now"; "Walk over to it to change what stands in it, or let it go, so
    someone else can curl up in it."), so you can let it go from across the glade on your way out; standing in it, Use
    still says "Arrange". The server (`nook_release`, any position in the world, 250 ms pace) frees it and tells everyone
    (`freed`); the answer says "You take your tag from the crook. The nook's free for someone else to curl up in." Refused:
    `nook_refused` with nook -1 ("none", "too_soon", "no_nooks"). There is no Use verb for it: a button that frees your
    nook shouldn't sit where "Arrange" was a moment ago.
16. **Wording** *(2026-11-29)*. Nothing implies long ownership any more: free nooks read "Nobody's for now"; someone's reads
    "<Name>'s nook, for now"; the sheet's note: "Everything here is free. It's yours while you're in the wood, and a little
    after; let it go when you're done." (one note, so the sheet still fits a 360 px-tall screen with its new footer). The
    **first claim each session** adds the courtesy line "It's yours while you're here. Let it go when you leave, so someone
    else can curl up in it." (a static flag in NookDirector, so it isn't said on every claim). The old "claim" and "yours"
    lines, unused, are gone.

*Verified (2026-11-29, the shorter claims):* `TestNookRules` (34 checks, now also: a nook let go is free again, claimed again
laid out as it was), `smoke_nooks` (62 checks, now also: the courtesy line on the first claim only, a move laid out as before,
the far sheet with only "Let it go", "Let it go" sending once and the freed nook drawn bare and offered again, a friend's nook
freed and drawn bare with its bench no longer a seat), `Server.Nooks`' standalone tests (21: the grace, rejoining, two
sessions, a restart's fresh grace, release, the remembered layout), and `Server.NookWood` itself run with stubbed
Repo/Endpoint/Presence (claim, two sessions, leave and come back within the grace, freed by its timer with the broadcast,
release, a second claim laid out from memory). Screenshots: the sheet with its new footer (the first version, with a second
note at the foot, ran off the bottom of a 720 px screen: now one note at the top) and the far sheet (`nook_far`). *Not
checked:* the channel tests ("nooks (Dozewood)": leaving and coming back, the grace freeing it for whoever is still there, two
sessions, letting go and the remembered layout; they need Elixir 1.15+ and a database), the reshaped migration against a
real database, and two real clients.

*Verified (first build):* `TestNookRules` (31 checks: the spec, arranging against the list, one each, the seats, the real Dozewood spec),
`TestSeatLogic`'s added and off seats (10 more), `smoke_nooks` (44 checks: fourteen free nooks round the edge with empty hooks;
"Make it yours" taking the button and asking; the server's answer hanging the tag and a cushion that's a seat; "Arrange"
opening the sheet; quick taps sent once as a whole arrangement; a choice off the list not sent; the echo furnishing it; lying in
your own hammock under its front lip; a hammock swapped for a bench switching seats; a friend's nook arriving furnished, read by
name and shelf, sat on; moving asking first then letting the old one go; a refusal; the join's list and a rebuilt world),
`Server.Nooks`' standalone tests (15), the unit suite and the Dozewood smokes, and screenshots under Xvfb
(`shot_hollow_fire.gd -- <dir> nook_bare nook nook_bench nook_sheet`). After looking: the bare dip was a dark, heavily inked
ring that read as a pond (now a lighter bowl, inked only along its back). *Not checked:* the channel tests (written,
`world_channel_test.exs` "nooks (Dozewood)", but they need Elixir 1.15+ and a database), `Server.NookWood` and the migration
against a real database, two real clients, the web build's frame rate, and the pack build picking up `dz_nook.png`.

### Nook activities, as built (2026-11-29)

The owner asked (2026-11-29): *"I want reading, knitting, whittling, and watching the night. You should be able to sit in
your nook and then choose which activity you want to do. Knitting and whittling should take a few minutes and then maybe
you get a piece of knit clothing or a little statue thing that you can then place in your nook for people to see."*
Decided with it: done **sitting in your own nook**; Use offers **"Settle in"** and a small sheet lists the activities;
standing up (or Stop) ends one, never a failure; your companion settles against you; friends see what you're doing (one
short `activity` string in your identity, whitelisted server-side). Built one activity at a time. Everything finer was the
builder's and is open for review:

**Reading** (the first commit, with the sheet):

1. **When "Settle in" is offered.** Only sat on one of **your own** nook's seats (its cushion, its bench or in its
   hammock: `NookActivities.settled_on`, from NookDirector's seat indices and the seat PlayerView says you're on). Sat in
   someone else's nook, or standing in your own, nothing is offered. Use says "Settle in" at rank 4, so it takes the button
   from the seat's "Stand up" (rank 0); stand up with the stick. The first time each visit you sit in your own nook, a word
   says so ("Your own nook. Settle in, if you'd like to stay a while."). The sheet doesn't open by itself when you sit:
   sitting is still just sitting.
2. **The sheet** (`NookActivityPanel`, a CozySheet like the arrange sheet): "Settle in", one row per activity the seat
   allows (a name, a short line, a button), and "Not now". Which seats allow which activity is the spec's (`kinds[].seats`;
   reading is allowed everywhere, the hammock included).
3. **The shelf.** "Read" turns the same sheet into "The little shelf": six books, two to a row, each a small drawn cover
   (`NookBookCover`: a cloth cover in the book's colour, a pale panel, a simple emblem drawn once) and its title, with
   "page 3 of 6" or "read to the end" under the ones you've opened.
4. **The six storybooks** (`data/nook_books.json`, hand-written, 5-6 pages of 1-3 sentences each): *The Boulder Who Kept One
   Eye Shut* (the Sleeping Boulder), *Who Lights the Lamps* (the Lamp Round: nobody hung them, they want visiting, so it
   agrees with the quiet thread's "Nobody hung the lamps"), *Why the Fire Never Goes Out* (the Hollow Fire lives on company),
   *The Arch That Leaned* (the Crooked Arch leaned to keep the dew off a small sleeper), *The Walker in the Nightcap* (the
   Sleepwalker: gentle, never says who it is, only "It might even be dreaming of you", so the Dream-book's thread keeps its
   reveal), *The Hollow Under the Moon* (the Moon-Hollow is lit by two dreaming together). The books are the base's data,
   not Dozewood's pack (a few KB of text).
5. **The reading panel** (`NookReadingPanel`): the cover and title, then the page in dark print on warm paper, "Back" /
   "page 2 of 6" / "On" (the arrow keys turn pages too), and "Close the book". It sits in the **right half** of the
   screen with a light backdrop, so you (in the middle) and your companion stay in view while you read; the first version
   was centred and hid you. At the last page "On" reads "From the start". Closing it (the button, the backdrop, Esc)
   ends reading at once and **you stay sitting**; Use says "Settle in" again.
6. **Bookmarks are kept on the device** (`user://settings.json`, `nook_bookmarks`: book -> page), saved on every page
   turn: a reading place is a device preference like the volume, and nothing about it needs the server. Opening a book
   again goes back to its page ("You find your place in ..."). Marks for books no longer on the shelf are dropped.
7. **In your hands:** a small open book in your lap (`NookActivityFx`, a child of the avatar, drawn like the tea cup;
   lifted with the seat's pose, nudged toward the side you face), a page lifting over every 5-13 s. It is redrawn only
   while a page turns.
8. **Friends see it:** your identity carries `activity: "read:<book>"` (only while you read); the server relays it only
   if it's a known kind with at most two `[a-z0-9_]` parts, 40 bytes at most (`Server.NookActivities.activity/1`, the
   client's `NookActivities.valid` is the same rule). Their screen draws the book (in that book's colour) and lays your
   companion down beside you (`CompanionView.set_resting`, unless your identity says it's asleep in a nap spot). Drawn
   only for FULL pairs (a LITE pair has nothing in its hands, as with the rod). Which book isn't shown in words anywhere.
9. **Your companion:** it already comes and lies down near you when you sit (SeatDirector). While you're at an activity,
   once it's resting within 60 px it creeps in the last bit and curls up against your side (beside you on a cushion, at
   your feet before the bench, under the hammock), a 0.9 s slide of the resting body, and glances at you. Looking at the
   screenshots showed it never lay down at all in Dozewood: the nap (DozeDirector) re-asserted "not resting" every frame,
   undoing SeatDirector's. **Changed:** DozeDirector now calls `set_resting` only when the nap's own say changes, so a
   seat (or an activity) can lay it down between naps. The nap's behaviour is otherwise unchanged (smoke_dozewood,
   smoke_shared_dream, smoke_odd_nights pass).
10. **Ending.** Standing up ends whatever you're doing and closes the book; so does the nook stopping being yours (let go,
    or freed). Never a failure, and your place is kept.

*Verified (reading):* `TestNookActivities` (44 checks: the books' data and bookmarks, the spec's activities and which seats
allow them, the relayed string and its rule, the real `nook_books.json` and Dozewood spec), `smoke_nook_activities` (40
checks: nothing offered standing or sat in a friend's nook; "Settle in" on our cushion taking the button and its first-time
word; the sheet, the shelf of six; a book opening at its start with the book in our hands and the activity in our identity;
page turns bookmarked; closing keeps our place and leaves us sitting; reopening resumes; standing up ends it; a friend
reading drawn with their book and their companion lying down, a junk activity ignored, their companion getting up when they
stop), `Server.NookActivities`' standalone tests (2 tests), the unit suite and the Dozewood smokes, and screenshots
(`shot_hollow_fire.gd -- <dir> nook_settle nook_shelf nook_read nook_reading`). After looking: the reading panel moved to
the right half (it hid you); the book moved down into the lap (it covered the face); the companion fix above. *Not
checked:* the channel test (written, "nook activities: what you're doing in your nook rides your identity"; needs Elixir
1.15+ and a database), two real clients.

**Knitting** (the second commit):

11. **What, and in which yarn.** "Knit" (cushion or bench, not the hammock: you'd need to sit up) turns the sheet into
    "Knitting": four pieces (**scarf, beanie, mittens, a little throw**) and five yarns, the wardrobe's own dye names and
    swatches (**river, clay, moss, violet, gold**, the old wardrobe's `top_color` names), each pill with a swatch. A line
    says what it is and how long ("A moss scarf. About 3 minutes of knitting; stop whenever you like, it keeps.").
    Whatever is furthest along is chosen when the sheet opens, and "Carry on" replaces "Start knitting" for a piece on
    your needles already ("about half done").
12. **How long.** **3 minutes** of sitting at it (`knit.seconds`, data). The **server counts the time**: `nook_work`
    `start` stamps when you began (its own clock), `stop` adds the stretch in, `finish` is honoured only once the time
    is in (3 s of slack for latency; else `not_yet` with what's left, and the client simply carries on for that long).
    The client counts too, to grow the piece and to know when to ask. Starting or finishing needs your own nook,
    standing (sitting) within 120 px of it, at a 250 ms pace; stopping needs nothing.
13. **Progress is kept per piece**, not per kind: every piece you've started has its own time (`wip`: key -> ms), so
    you can put a beanie down and start a scarf and lose nothing. At most 12 pieces on the go (the least done is let
    go to make room, which nobody should ever reach). Stopping happens on Stop, standing up, the nook stopping being
    yours, or your session going (NookWood already watches each world session; the running stretch is added in then).
    A server restart mid-stretch loses only that stretch (the running stamp is kept in memory; `wip` in the table).
14. **Use says "Stop"** while you knit (rank 4); the needles go into the yarn ("It'll keep till you're back.").
15. **In your lap:** two needles crossed, their tips clicking (since 2026-12-29 soft pictures moved every frame, never redrawn: `hands@3x.png`), the
    piece hanging from them in its yarn with darker rows, 2 px long at the start and 6 px when it's done, and a ball of
    the same yarn beside you. A friend's knitting is drawn in its yarn too (`activity: "knit:<piece>:<colour>"`), its
    length growing from when we first saw them start (nothing about progress is sent). No clicking sound: the brief made
    it optional, and a sound that loops for three minutes needs care (it stays a later idea).
16. **Finishing:** "You cast off: a moss scarf, soft as moss. You could put it on show in your nook (Arrange)." Your
    companion is delighted. You stay sitting.
17. **What you make is a thing you own, kept with your nook** (`made`: key -> how many, a new column on the `nooks` row,
    with `wip` and `show`; migration `20261129200000_add_nook_making.exs`), **not an inventory item**. Inventory items
    would have meant 20 knitted item definitions (and more for carvings), bag icons for each, and trading/selling rules
    to decide; kept with the nook, they are what the owner asked for (made in your nook, shown in your nook) and touch no
    economy. They are per world (only Dozewood has nooks). Making the same piece again counts up ("Clay beanie ×2").
18. **On show.** The arrange sheet gains an **"On show (up to 3)"** row: a pill per thing you've made, lit when it's out
    (toggle; at most `show.spots`, 3). Sent once with the sheet's other changes (`nook_show`; checked on both sides:
    only things you've made, once each, as many as there are spots), and everyone gets `nooks` with the claim's new
    `show`. Each stands on a **small flat mossy stone** along the front of the nook (`show.at`: left, middle, right), the
    piece drawn in pale greys in the made-things atlas (`dz_nook_made.png`) and tinted with its yarn. What's on show is
    remembered with the arrangement, so a nook you make yours again shows it too. Examining a friend's nook names it
    ("Set out on little stones: a little gold throw and a pair of river mittens.").
    **Since 2026-12-29:** a finished piece is **set out by the door by itself** if there's room and none like it is out already (`put_out` in the
    server's `nook_work`; everyone gets `nooks`), and says so. "On show" is the arrange sheet's **first** row once you've made anything. If the
    connection drops while you work (a phone's screen going off), the server keeps your time but stops counting: the client asks it to carry
    on when it's back, where before the piece was lost.
19. **The arrange sheet scrolls** now: with "On show" it ran off a 360 px-tall screen (seen in the screenshot), so its
    slots sit in a scroll box as tall as the screen has room for, with "Let it go" and "Done" always showing. Closing it
    sends a waiting change at once (it used to wait for the sheet to fade).

*Verified (knitting):* `TestNookActivities` (66 checks: now also the pieces, yarns, keys, words, tints and frames, the
fraction, on-show checks and toggling, a claim's `show`, and the real spec's knitting and atlas), `smoke_nook_activities`
(72 checks: now also the knitting sheet's choices and words, starting at once with needles and the activity relayed and
the server asked, "Stop" on Use, growing to half, asking to finish once it's in, a "not yet" carried on, the finished
scarf ours with a word, Stop and standing up putting a piece down, carrying on from where it was; the arrange sheet's "On
show" sending once, the scarf set out on a stone in its yarn, a friend's nook's things named, a friend knitting in gold),
`Server.NookActivities`' standalone tests (9: the crafts from a spec, start/stop/carry on, another piece, finishing with
slack, the 12-piece cap, on-show checks), `Server.Nooks`' (22: a claim's `show` from memory), `Server.NookWood` run with
stubbed Repo/Endpoint/Presence (13 checks: no nook, start, too soon, stop keeping the time, another piece, a fox finished,
mine, show checks, the snapshot, a session gone mid-knit keeping its time, a new nook showing what was on show), the unit
suite and the Dozewood smokes, and screenshots (`nook_knit_sheet`, `nook_knitting`, `nook_show_sheet`, `nook_on_show`).
After looking: the needles crossed the face (moved into the lap), the arrange sheet ran off the screen (it scrolls), a
large companion lay across your legs (it now curls up just behind your side on the cushion). *Not checked:* the channel
tests (written: "knit something, sitting in your nook, and put it on show"), the migration against a real database, two
real clients.

**Whittling** (the third commit):

20. **What to carve.** "Whittle" (cushion or bench) offers **your companion as it is right now** ("Your companion
    (wolf)": whichever of fox, cat, rabbit, bird or wolf it's wearing; `companion: true` subjects), then an **owl**, a
    **toadstool** and **the Sleepwalker**, then any carving you have on the go already (so a fox begun before your
    companion became a cat can still be finished). Not every animal at once: the owner's words were "of your
    companion's current animal", which makes a carving a little record of a day. The server accepts any of the eight
    (it doesn't know which animal your companion wears: a cosmetic it never sees).
21. **The same pattern as knitting:** 3 minutes (`whittle.seconds`), counted by the server, kept per carving, Use says
    "Stop" ("You fold the knife away and pocket the carving. It'll keep."), and the finished figure is yours ("There: a
    little carved owl. You blow the last shavings off it.") and joins what you've made, for "On show" ("Carved owl").
    The words per activity are the spec's `<kind>`, `<kind>_again`, `<kind>_stop`, `<kind>_done`.
22. **In your lap:** a block of pale wood, square at first and rounding into a body with a head as it goes, the knife
    drawing toward you in strokes, and curls of shaving dropping into your lap (three at a time, redrawn about three times
    a second). A friend's whittling is drawn the same way.
23. **On show:** carvings are their own small pixel figures (the made-things atlas, `carve_<subject>`), drawn as carved
    (pale fresh wood, not tinted), each on a stone like the knitting. Three spots in all (`show.spots`), shared between
    knitting and carving: a scarf and a carving can stand side by side.

*Verified (whittling):* `TestNookActivities` (73 checks: now also the subjects, carving keys and words, the companion's
animal, the frames, and the real spec's eight subjects with every companion animal), `smoke_nook_activities` (85 checks:
now also the whittling sheet offering the companion's animal first and not the others, an owl begun with a knife in our
lap and Stop on Use, finished with a word, and put on show beside the scarf, untinted), `Server.NookActivities`' tests
(the whittle keys were in from the start), and screenshots (`nook_whittle_sheet`, `nook_whittling`, `nook_on_show` with a
carved fox). After looking: the block was held at the chin (moved down into the lap). *Not checked:* the channel test
covers whittling only as "not yet" (written), two real clients.

**Watching the night** (the fourth commit; *replaced by the first-person watch, "Nook cottages, as built", 21-30*):

24. **Where.** On the cushion, the bench **or in the hammock** (lying back and looking up is the natural way to do it).
    "Watch the night" starts straight away: no sheet of its own. Use says **"Stop"**; a touch of the stick (standing up)
    ends it too.
25. **The view** (`NookWatch`, pure): over **6 s** it eases up and out: the camera looks **56 px above you** and widens to
    **zoom 0.72** (`CameraRig.hold_view`, as Loftreach's flight does), so the treetops, the lamps and the fireflies round
    the nook come into view and you lie small at the bottom of it. Stopping brings it home over **2.5 s**, and then the
    camera is the player's again (`end_hold`). Only your screen: friends see you sitting or lying there (and your
    companion lying beside you, from the relayed `activity: "watch"`; nothing in your hands). At the wood's edge the
    camera stops at the world's edge as everywhere (a nook on the north edge is looked at from a little south of you).
26. **The sky deepens a little:** 40% of the way to Deep Night (the wash, the vignette, the lamps' glow and the motes:
    `DeepNightDirector.set_sky_floor`, which holds the sky at least that deep without opening the moon-flowers or saying
    anything). If you're lying in a hammock, the real Deep Night comes down after its 4 s as it always does, and then
    the moon-flowers open too; the two don't fight (the sky shows the deeper of the two).
27. **What's out tonight:** starting to watch says so on an odd night: the Sleepwalker ("Far off between the trees,
    something very big is walking in its sleep."), an upside-down night (the lamps and the stars in the ponds), or the
    lantern-whale while it swims. They were already there to be seen; the wider view and the word point you at them.
28. **Your companion** lies beside you as for the other activities, and every 6 s looks up at the sky somewhere above
    you (`glance_toward`).
29. **Cost:** while the view is up or easing, one `hold_view` a frame (a position and a zoom) and one sky-floor push only
    when it changes; nothing when you're not watching. The wider view draws more of the wood (about 1.9 times the area)
    for as long as you watch; the web build's frame rate at that zoom isn't measured (open).

*Verified (watching):* `TestNookActivities` (84 checks: now also `NookWatch`: home, half way, fully up lifted and
widened, the sky's share, on its way home, home, reset, silly numbers; and the real spec's watching, in the hammock too),
`smoke_nook_activities` (101 checks: now also lying in our own hammock offered watch and read but not knitting, starting
with the Sleepwalker's word and nothing in our hands, the view lifted and widened with the camera held at the lifted
(clamped) point, the dusk a little deeper, Stop on Use, on its way home, home with the camera ours and the dusk as it was,
standing up doing the same, a friend watching drawn with nothing in their hands and their companion lying down),
`smoke_deep_night` and the other Dozewood smokes, and a screenshot (`nook_watch`). *Not checked:* the web build's frame
rate with the wider view, a real odd night (the word was checked with a stand-in), two real clients.

### Nook cottages, as built (2026-11-29)

The owner played the nooks and said: *"I was imagining the nook as being more like a person's house, not a little circle
in the middle of the woods. I also found it a little hard to figure out where to stand to arrange vs sit vs lay in the
hammock. And for watching the night, what if we go FPV so the person is really watching the night."* Decided with it:
**each nook becomes a tree-hollow cottage** (a great old tree, a round door and small windows, one cosy room; walk in and
the roof lifts away; walls collide with a doorway gap; still 14, still fixed slots, all free, not UGC; friends see every
claimed one furnished and can walk in and sit; the tag hangs by the door); **the claim rules stay as they were**; **one
spot per job** (claim on the doorstep from outside, arrange on a doormat inside, a marked outline for every seat);
**the hammock moves outside**, slung to a neighbouring tree; **watching the night goes first person**, looking up at a
starry sky with the treetops leaning in, the whale or the Sleepwalker overhead on an odd night, only on your own screen;
reading, knitting and whittling stay as built, from the inside seat. Everything finer was the builder's and is open for
review:

**The cottage**

1. **Size and shape.** The room is an ellipse round the nook's point (the wall's middle line 120 x 72 px; the art's inner
   wall 112 x 64, its bark 128 x 80). The trunk stands 50 px before a big crown takes over (176 x 204 px in all, a little
   bigger than the wood's great oak), so a cottage reads as the oldest tree about, with a person a third of its trunk's
   height. One shape for all fourteen; only the crown's moss differs (three, in turn).
2. **The look.** The grove's own bark and moss ramps and sphere-lit crown clumps (`trees._sphere_canopy`), a few strands of
   hanging moss, short thick roots spreading into the moss, moss creeping up the bark. A round doorway in a pale heartwood
   frame with the plum door standing open against the trunk, a flat stepping stone, two little round cross-paned windows
   with mossy sills, a peg by the door. **Free:** the doorway dark inside, the windows dark, the peg empty. **Claimed:** the
   windows glow warm and lamplight fills the doorway (a `lit` overlay, unoutlined), and the owner's pale tag hangs on the
   peg. The name is not drawn in the world (examining reads it), as before.
3. **The cutaway.** Stepping into the doorway or the room (`NookRules.inside`: the room's ellipse, or the doorway's 30 px
   gap), over about a third of a second the trunk fades, the crown fades and rises 16 px, and the room shows: its **back**
   (the inside of the trunk's back half in warm heartwood, cut on a slant: 36 px tall at the back, down to 7 at the sides,
   a pale ring of fresh wood on the cut, a round window with a star in it) and a low **front strip** (the front half cut to
   7 px, the doorway a gap with a wooden threshold). The **floor** is a flat prop (`dz_cottage_floor`: honey planks, darker
   toward the walls, a lilac rug, a straw doormat). Only your own screen opens up: from outside, friends inside are hidden
   by the trunk, like the home house.
4. **Walking behind it.** Behind the trunk under the crown (`NookRules.behind`), only the crown fades (to 45%) so you can
   see yourself. The trunk's top under the crown is dark moss, split at the room's back wall: the far part fades with the
   crown (so it never hides you), the near part stays with the trunk (so the room's floor never shows through). (A first
   version faded the whole tree and showed the floor through the bark: it looked wrong.)
5. **Walls.** Fourteen segment fences per cottage round the ellipse (8 px thick), stopping 19 px each side of the doorway, so
   the opening is 30 px clear. The point is snapped to the companion's 24 px route grid (a cell's middle on the doorway's
   line and on the room's middle row), so the companion's routing always sees a way in through the door (`test_nook_rules`
   walks every cottage: in through the door from the doorstep, kept out everywhere else, every spot standable).
6. **Where.** The same fourteen hand-picked spots round the edge, but each now needs its whole footprint clear (circles for
   the trunk and crown, the stones by the door, the doorstep, the hammock and its tree): the nearest grid point to its spot
   with every landmark, nap spot, pond, seat, lamp, portal and prop 22 px clear of it, herbs, moon-flowers and the
   Sleepwalker's resting places 10 px, its route 40 px, the Moon-Hollow 260, the landing 300, the fire 300, the garden 260,
   and 340 px between cottages. Most moved a little (one, by the north-west, about 200 px). Trees, ferns and moss mounds in
   a footprint are dropped (the scatter itself is unchanged); no bushes in one (`understory_clear`).
7. **The neighbouring tree** is a real spec tree (an oak), 122 px east and 16 south of the room's middle, added after the
   scatter; the hammock is slung between it and the trunk.
8. **Inside the room, by default.** Claimed fresh, a cottage has a **moss armchair inside and the hammock outside** (the
   hammock is now the default for "Outside", so a new owner finds the night watch). Before, it was a cushion only.
9. **The slots** (keys unchanged, so stored arrangements read): **A seat** (`cushion`): a lilac, moss or amber armchair, a
   log bench, or none, all on the same spot by the west wall. **A light** (`lamp`): a paper lamp on a bracket or a lantern
   in a jar on a little wall shelf, on the back wall, east of the window, glowing. **Outside** (`rest`): the hammock, or
   none. A nook's old "log bench" for `rest` is no longer a choice there, so it reads as the default (the hammock):
   **that is the whole migration**; no server change. **Shelf**: a wall shelf west of the window with the bell-jar (the
   curio tinted with your find) and three tiny books. **A plant** (`pot`): moss, sleepbuds or a fern, on the floor by the
   east wall. Sheet heading "Make it home"; the slot names are the spec's.
10. **Things on show** stand on their little stones **outside, west of the door**, so passers-by see them without walking
    in (the owner offered a windowsill inside or stones by the door; chosen for being seen). Examining reads "Set out on
    little stones by the door: ...".
11. **Furnishings are drawn only while the room is open** (or opening); shut, the trunk hides them, so they're hidden.
12. **Words.** Free: "An old tree with a round door, and nobody home: an empty peg by the door, the windows dark. Nobody's
    for now. Stand on the doorstep to make it yours." Claimed: "You hang your tag by the door, and the windows warm. This
    little house is yours: stand on the doormat inside to arrange it." Home: "Your companion trots in through the round
    door, has a good sniff round, and settles, pleased to be home." (now when you step inside your own). The far sheet:
    "Stand on the doormat inside to change what's in it, or let it go, so someone else can make it home." The examine
    label is "a little house in a tree"; the Use button's icon is a little tree with a lit door.
13. **Examine inside.** The cottage's own examine entry (at its door) doesn't prompt while you're in its room, so the
    "Examine" bubble doesn't sit over the room; a tap still works.

**One spot per job**

14. **The spots**, each a soft pale outline (24 x 11 px) with a 7 x 5 px glyph: a **heart** on a free cottage's doorstep
    (make it yours), a little **house** on your own doormat (arrange), a **chair** on each inside seat's spot (sit), a
    **hammock** on the hammock's (lie down). Faint (38%) while you're at the cottage, bright (95%) under your feet; hidden
    while you sit. Which show: a free cottage, its doorstep within 120 px; inside a claimed one, its seat's outline (and
    the doormat, in yours only); outside, the hammock's within 120 px.
15. **Standing on one** is within 9 px of it (`spot_r`). Use offers: the doorstep "Make it yours" (or "Move here"); the
    doormat "Arrange" (your own only); a seat's outline "Sit", or **"Lie down"** for a hammock (SeatDirector now says "Lie
    down" for any lying seat, the wood's hammocks and Lingerlong's loungers too). Nothing anywhere else: the old
    ambiguity (Arrange within 18 px of the middle, Sit within 30 of any seat, all in the same small dip) is gone.
16. **Seats with a spot** (`SeatLogic`'s `spot`/`spot_r`): offered only standing on their spot (the step-off point in front
    of the seat), not anywhere within reach of the anchor. Getting up puts you back on the spot. The world's other seats
    are unchanged.
17. **Examining** a free cottage on its doorstep claims it; anywhere else it describes it. Your own: on the doormat the full
    sheet, anywhere else just "Let it go". Someone else's: read, as before.
18. **The server is unchanged**: its reaches (claim within 64 px of the room's middle, arrange and making within 120) all
    cover the new spots (the doorstep is 50 px out, the hammock 90).

**Watching the night, first person**

19. **Where.** The hammock only (lying back and looking up); not the armchair (under a roof) or the bench. Reading is still
    offered in the hammock.
20. **The camera** (`NookWatch`, pure, over `ViewProjection.project3`, new: a point above the ground, for any tilt): the eye
    11 units over where you lie, tilting from 24 deg to 84 deg up over **2.2 s** (eased), a fixed lens (118); back over
    **1.6 s**. Facing so that what's past your head is at the top of the view. The sky has covered the ordinary view by 55%
    of the way, and from then the world under it isn't drawn (WorldArt and the Scenery hidden; back the moment it starts to
    go).
21. **The sky** (`assets/dz_night_sky.gdshader`, one quad): deep blue going lilac at the edges, two layers of twinkling stars
    (more in the band), a soft milky band on a slant, the moon up and to the right with a halo, slow clouds drifting over it
    all and lit at their edges near the moon, a soft dark round the edge. While the look tilts up, the sky slides down into
    view. Colours in the spec (`watch.sky`).
22. **The trees** within 320 px (at most 28, nearest first): the wood's own, its great trees and the cottages' crowns
    (yours looms over one side), each a dark trunk rising from the edge of the view to a crown of leafy clumps with a faint
    moonlit rim. Seen from below they stand taller than their pictures on the moss (a round tree 118, an oak 130, a great
    tree 190, a cottage 150 units), so the ones round about lean in over the edges; at their sprite heights only the two
    beside the hammock showed. Drawn once per camera change (only during the tilt), then swaying by a transform.
23. **Fireflies:** fourteen, drifting slowly and blinking, warm green, additive.
24. **Odd nights.** The lantern-whale, if it's swimming, swims over (its own LanternWhaleView on the same clock, behind the
    trees' crowns). On a Sleepwalker night, if it's within about 500 px, its sprite passes over the treetops as a vast dark
    shape (its current frame, 150 units up, turned to lean in like the trees). The word on starting still says what's out.
25. **The words.** Start: "Lie back and look up. The treetops lean in round a sky full of stars. Your companion curls up under
    the hammock." Stop: "You bring your eyes back down from the stars." Lying 4 s still brings Deep Night as ever (its line may
    follow).
26. **What's gone:** the lift-and-widen view (`CameraRig.hold_view`) and the 40% deeper dusk (`DeepNightDirector`'s sky floor,
    removed: nothing else used it). The world's camera is left alone.
27. **Friends** see you lying in the hammock with your companion under it (activity "watch", as before); nothing else is sent.
28. **Cost:** nothing when not watching (the view is made the first time, then hidden). While watching: one sky quad, at most
    28 trees (two dozen circles each) redrawn only during the 2 s tilt, fourteen fireflies redrawn each frame, and the
    world not drawn at all once covered, which should make watching cheaper than the ordinary view. Not measured on the web
    build.

*Verified:* the unit suite (`TestNookRules`: the cottage's spots, room and crown, a seat's spot, the real spec's fourteen
cottages walked through by Solids: in by the door, kept out elsewhere, every spot standable; `TestSeatLogic`: seats with a
spot; `TestViewProjection`: `project3` on the ground, above it and tilted up; `TestNookActivities`: `NookWatch`'s ease,
camera, tree picking and silhouettes), `smoke_nooks` (rewritten: the doorstep only, the cutaway, the doormat only, Sit and
Lie down only on their outlines, the crown fading behind, a friend's cottage walked into, move, let go, the join),
`smoke_nook_activities` (the knitting and whittling from the inside seat, the bench in the armchair's place, the first-person
watch with the whale and the Sleepwalker, the world hidden and shown, Stop and standing up), the Dozewood smokes, and
screenshots under Xvfb, every stage looked at (`shot_hollow_fire.gd -- <dir> nook_bare nook_doorstep nook nook_pair
nook_inside nook_mat nook_sit nook_bench nook_hammock nook_behind nook_sheet nook_far nook_settle nook_reading nook_knitting
nook_on_show nook_show_sheet nook_whittling nook_watch nook_watch_whale nook_watch_sleepwalker`). After looking: roots that
read as spider legs (now short and spreading), things on show inside the room (moved outside), the "Examine" bubble over
the room (skipped inside), the whole tree fading when you're behind it (only the crown now), a narrow bench hidden by its
sitter (wider), outlines lingering while seated (refreshed on sitting down), crowns as flat black blobs with dark-ringed
fireflies (leafy clumps, additive fireflies), only two trees in the sky (taller trees). *Not checked:* the web build's frame
rate (the cutaway, the sky), two real clients, the server's channel tests (unchanged rules; they need Elixir 1.15+), the
pack build picking up `dz_cottage.png` and `prop_dz_cottage_floor_base.png`.

**Fixes, 2026-11-30** (the owner played it; open for review)

1. **"The trees spin fast when moving into and out of the first-person view."** The main cause: each crown's leafy clumps
   were laid out from a number worked out from where the crown landed *on the screen*, so every frame of the tilt dealt the
   clumps out afresh and the crowns seemed to churn and spin. Now the layout comes from where the tree stands in the world
   (`NookWatch.seed_of`, `clumps`), the same at every tilt. Also: the ease is gentler, **3 s** up and **2.4 s** back (was 2.2
   and 1.6), and trees fade in and out (at most a twentieth a frame) instead of appearing and vanishing in one frame. The
   look-up camera itself was sound (a fixed bearing, the pitch eased the short way; no singularity): its trunks turn at most
   about a third of a degree a frame.
2. **"Some of the tree tops don't connect to their trunks."** Two causes. A crown at the very edge of the view had its trunk
   running off the screen hidden under the crown itself, so it floated; and a crown just in front of the eye was drawn vast,
   racing across the screen with its trunk still behind you. Now a tree is drawn only as much as its trunk shows beyond its
   crown on the screen (`NookWatch.shown`: from 3 px of trunk showing, wholly from 14), only once its crown is 24 units in
   front of the eye (wholly from 48), and every trunk runs up to its crown's middle (it stopped at the crown's underside).
   The result: fewer crowns hang at the very edges, and every one on the screen sits on its trunk.
3. **A crown fading in or out** is one shape (its clumps merged once per tree, `NookWatch.crown_outline`, kept), drawn
   evenly see-through with its trunk clipped out from under it; overlapping see-through circles showed rings. Solid crowns
   are drawn the same way (one polygon each rather than a dozen circles), with the rim as before.
4. **Cost:** the trees are worked out only while the camera tilts or one is still fading (`NookWatch.settling`, a flag
   kept from the last pass, nothing computed per frame while the look is held).
5. **The test that would have caught it** (`TestNookActivities._test_watch_ease`): forty trees round the hammock, eight
   bearings, every sixtieth of a second up and back down: an on-screen crown moves under 8 px a frame and its trunk turns
   under 1 deg, nothing pops, clumps never reshuffle, and every crown has its own trunk showing. Look at it with
   `shot_hollow_fire.gd -- <dir> nook_watch_ease` run with `--fixed-fps 60`.

6. **"When knitting or whittling, can we show a progress bar?"** A small sea-blue pill just above the item bar, only on
   your own screen (`NookProgressView`): the piece's short name and roughly how long is left ("Moss scarf, about 3 min to
   go", then "about 2 min", "about a minute to go" from 90 s, "nearly done" in the last 30 s, "finishing off" while the
   server is asked to finish it; whole minutes rounded; reworded in the spec's `lines`: `left_min`, `left_one`,
   `left_soon`, `left_done`; pure `NookActivities.progress_words`), over a thin track filling in sea-glass teal. Laid out
   once per piece as wide as its longest wording, so it doesn't change size as the minutes count down. The hint pill moves
   up above it while it shows (`world_controller.set_hint_lift`), so neither covers the other, your avatar or the Use button.
7. **Where its time comes from:** what the server already sends: the piece's `wip` (picking a piece up again starts the bar
   where it was) and each `nook_work` reply's `done_ms` and `need_ms`, plus the client's own count since (the same
   `making_fraction` that grows the piece in your lap). Nothing was added to the server.
8. **Its cost:** refreshed with the director's quarter-second step, redrawn only when its words change or the fill moves a
   whole pixel (about once a second for a 3-minute piece). Friends don't see it.

**Changes, 2026-11-30 (second pass)** (the owner played the fixes: "That works better", and asked for four changes; open
for review)

1. **"I think there are too many trees."** The sky now shows only the few trees that **frame** it
   (`NookWatch.frame_trees`): of the trees within 320 px (the wood's, the great trees, the cottages' crowns), only those
   drawn whole (the old rules: crown well in front of the eye, a good stub of trunk showing, every trunk running up into
   its crown) whose crown's middle sits out toward the edge (at least **60%** of the way from the middle to the edge, and no
   more than 115%); the view is cut into **5** directions round its middle and each keeps one, the one sitting nearest **85%**
   of the way out (the nearer tree on a tie). In the real wood that is **1 to 4** trees (mostly 2) per cottage, against up
   to 28 before. A crown in the middle of the view (your own cottage's, the hammock's tree) is never drawn now, so the sky is
   the picture. The camera no longer moves, so they're worked out **once a look**, under the shut lids, and drawn once.
2. **"Instead of tilting into FPV, it's an opening your eyes kind of animation."** There is no tilt any more: the camera is
   the full look-up pose from the start. **Starting:** the eyelids close over the wood (0.7 s), stay shut 0.45 s (the
   moment the lids are fully shut the sky takes over and the wood stops being drawn), then a **slow first blink**: open to
   about half (0.9 s), hold (0.35 s), shut again (0.5 s), a beat (0.25 s), then open fully (1.5 s): about 4.6 s in all.
   **Stopping** (Stop, the stick, or getting up): they close over the sky (0.8 s), the wood is back while they're shut
   (0.3 s), and they open on it (1 s). Changing your mind half way works both ways (stopping before the lids have shut
   opens them on the wood, the sky never came; watching again while they close on the sky opens them on it again).
   - **The lids** are one shader quad (`assets/dz_eyelids.gdshader`, in `NightWatchView`): an upper lid coming further down
     than the lower comes up, an almond while half shut, the corners pulling back past the view's edges as they open (so
     nothing pops when the quad is hidden); a soft edge, a faint plum warmth just inside it (light through the lids; a
     first, redder try read like an alarm and was toned down after looking). Hidden once the eyes are open and the sky is
     sharp: nothing per frame then.
   - **Out of focus:** for 4.5 s after the sky comes in (it eases sharp over that time) the stars and the moon swim larger
     and dimmer (`soft` in the sky shader) and the lids' quad lays a faint haze over the open part. The trees aren't
     blurred (no screen read); under the half-open blink they barely show anyway.
   - **The timing is pure** (`NookWatch`: keys of [seconds, lid] eased between; `lid`, `sky_on`, `blur`, `full`), tuned
     by the spec's `watch` block (`close`, `dark`, `blink`, `close_out`, `dark_out`, `open_out`, `focus`). The ease test
     from the last fix is replaced (`TestNookActivities._test_watch_eyes`, every sixtieth of a second): the lids never
     jump (under 0.05 a frame), turn only at the keys (5 turns: shut, half open, shut, open, then shut and open on the
     wood), the sky comes and goes only while they're fully shut, the blink only half opens, the blur only clears.
   - The words: start "Lie back and close your eyes a moment. When you open them, the sky is full of stars. Your companion
     curls up under the hammock."; stop "You close your eyes for a moment, and open them on the wood again."
3. **"In the sky, can we do the occasional shooting star?"** Once your eyes are fully open, the first comes **2.5 to 6 s**
   later and then one every **15 to 40 s** (random in each range, seeded per look), each crossing in **0.55 to 0.85 s**: a
   thin bright head with a glow, a tail up to 60% of its run fading behind it, the whole streak brightening in and fading
   out, starting in the upper sky and running down and across away from the side it starts on, about a third of the view.
   It's drawn by the sky shader from two uniforms (`star_line`, `star_t`) set only while one crosses; behind the trees'
   crowns. Only on your screen; nothing is sent. **The first one each visit** gets a quiet word ("A shooting star.", the
   spec's `watch_star`) and your companion's eyes follow it up (`glance_toward`), every one. (Deep Night's word, 4 s into
   lying in a hammock, can arrive just after it and replace it in the hint pill; left so.)
4. **"In front of the nook, let's put a small fire pit that lights when the nook is claimed."**
   - **Where:** 44 px east and 66 px south of the room's middle (`layout.pit`): south-east of the round door, in front of
     the trunk's roots, 47 px from the doorstep, 50 from the hammock's spot, 44 east of the walking line up to the door,
     inside the cottage's footprint (so it was clear already). The few trees within 24 px of a pit would be dropped (none
     were: the forest scatter and every cottage are unchanged), and bushes kept out of it (`understory_clear`).
   - **The pit** is a prop (`dz_nook_pit`, `nook_pit_1..14`, `tools/pixelart/dozewood.py` `_p_nook_pit`, 26 x 14): ten mossy
     stones round a bed of grey ash with two half-burnt sticks crossed in it; **solid**, radius 9 (`collision_radius`).
     `TestNookRules` checks each cottage has one, that it blocks, and that the companion's routing (the NavGrid, 24 px
     cells) still finds its way from the south in through the door.
   - **Lit** (`NookFireView`, in the Scenery on the pit, y-sorted at its foot): three small pixel tongues of flame (the Hollow
     Fire's, smaller: up to about 18 px), the ash glowing under them, a warm pool of light on the moss (58 px, squashed),
     a spark now and then and a thin thread of smoke. It **follows the claim** everyone already gets (`NookView.show_nook`):
     it catches over about a second when a claim lands, dies down over about 4.5 s when it's let go (embers glowing in the
     ash as it goes), and is simply burning for a cottage already held when you arrive. A first look had the light pool
     too faint against the dusk; it was made bigger and warmer.
   - **Cost:** cold, nothing runs and nothing is drawn (the prop is the picture). Lit, a dozen 1-px rects and three soft
     glows redrawn 12 times a second, and only while it's on screen (it hides and stops off screen, as FireView does).
     Fourteen at most, usually a few.
5. Not changed: the claim rules, the server (the pit follows the claim it already sends), the trees' look (leafy clumps,
   moonlit rim), the fireflies, the odd nights' whale and Sleepwalker over the sky.

*Verified:* the unit suite (1915 checks; `TestNookActivities` 123: the eyes frame by frame, the shooting stars over five
minutes, the framing trees round a wood at eight facings; `TestNookRules` 54: the pits), `smoke_nooks` (95: cold pits,
one catching on a claim, dying down on a move, burning on a join), `smoke_nook_activities` (119: the eyes closing on the
wood, the sky in behind the shut lids, open with 1 to 5 trees, a shooting star with its word, closing on the sky and the
wood back), `smoke_dozewood`, `smoke_hollow_fire`, `smoke_hangout`, `smoke_deep_night`, `smoke_odd_nights`, and
screenshots under Xvfb (`shot_hollow_fire.gd -- <dir> nook_watch nook_watch_star nook_watch_whale nook_pair
nook_watch_eyes`, the last with `--fixed-fps 60`). *Fixed after looking:* the lids' red rim (toned to a faint plum), dark
corners left on screen until the quad hid (the corners now pull back as the lids open), a crown in the middle of the
sky and a big one at its top (the edge rule), a flame and light pool too small to read at dusk. *Not checked:* the web
build's frame rate, two real clients.

**Changes, 2026-12-01 (third pass)** (the owner played the second pass: "This is pretty good", and asked for two
changes; open for review)

1. **"Can you make the shooting stars go across the whole screen please?"** Each shooting star now crosses the **whole**
   sky view: it starts just off the left or the right side (either, at random), in the upper half of the sky, and runs
   to just past the other side, so the head enters and the tail leaves off screen (`NookWatch._step_star`, which now knows
   the view's shape, `aspect`, set by the director from the sky's size). A **gentle diagonal**: 6 to 15 degrees below
   level (`star_slant`), and started high enough that it leaves the far side still in the upper sky, never down behind
   the item bar or the hint pill. Each takes **1 to 1.4 s** (`star_dur`; was 0.55 to 0.85 for a third of the sky); the
   head runs a touch quicker at first and eases a little toward the end. The **tail** is a fixed length now, about a
   third of the sky's height (`star_tail` 0.32, a new shader uniform; it was 60% of a short run, which on a full-width
   run would have been half the screen), growing in over the first few hundredths and the whole streak fading out over
   its last fifth (mostly off screen by then). The line is a hair thicker (it reads across a wide view). Unchanged: the
   timing (the first 2.5 to 6 s after the eyes open, then every 15 to 40 s), the quiet word for the first one each visit,
   your companion's eyes following each one, behind the trees' crowns, nothing sent. *Verified:* `TestNookActivities`
   (five minutes of stars: each starts off one side and its tail ends off the other, slants 6 to 15 degrees, ends in the
   upper sky, takes 1 to 1.4 s, both sides used), `smoke_nook_activities`, and screenshots of a real one a quarter, half
   and three quarters of the way across (`shot_hollow_fire.gd -- <dir> nook_watch_star`, saved as `_25`, `_50`, `_75`).

2. **"I want to go back on how to interact with the nook. I don't want the spots you stand in, I want the same kind of
   examine button you can click, but they describe the action."** The floor outlines and their glyphs are gone, and so is
   the standing-on-a-spot Use logic. Every job at a cottage is now an **examine bubble naming the action** (the game's usual
   bubble, `ExaminePrompt`, which now takes an optional text: an interactable's `prompt`, "Examine" when it has none):
   - **The plan.** A new small pixel-art **layout plan** pinned to the back wall of every claimed cottage, east of the lamp
     (`layout.plan`, 42 px east of the room's middle on the back wall; `dz_nook.png`'s new `plan` frame, 15 x 13 px):
     cream paper with a curled corner and a red pin, the room drawn on it in faded plum ink as an oval with a gap for the
     door, the chair coloured in at the left, a green dot for the pot, a dotted way out of the door to a lilac dash for the
     hammock. In your own cottage, from inside the room, its bubble says **"Arrange"** and a tap opens the arrange sheet
     (NookPanel, all slots). **Someone else's plan is only a picture**: it doesn't prompt; tapped anyway (a tap on the
     world picks it), it reads "<Name>'s plan for the little house, pinned up neatly. Somebody likes things just so."
     Free cottages have no plan.
   - **The chair** (armchair or bench, the same place): from inside the room, in your own its bubble says **"Settle in"**:
     a tap sits you down and opens the settle sheet for that seat at once (Read, Knit, Whittle; the first-visit "settle
     in" hint is skipped, the sheet says it). In someone else's it says **"Sit"** and only sits you.
   - **The hammock** follows the same pattern: from nearby outside (never from inside the room), in your own it says
     **"Settle in"**, lies you down and opens the sheet with **Read and Watch the night** (confirmed: the existing set
     for the hammock, `activities.kinds[].seats`); anywhere else **"Lie down"**.
   - **Claiming**: the bubble is on the **door itself** (the cottage's existing examine point, at the doorway): a free
     cottage's says **"Make it yours"**, and a tap claims it; after the "you've a nook already" question it says **"Move
     here"** until the question lapses (10 s). It prompts only within 30 px of the door's point (`reach`, a new optional
     per-interactable range in the world's nearest-thing scan), so wherever it shows, the claim is within the server's
     reach (64 px; the client checks 60, `NookRules.CLAIM_NEAR`). A tap from further off reads "...Come up to the door to
     make it yours." Your own cottage's door from outside says **"Examine"** and opens the sheet with just **"Let it go"**,
     as before; someone else's reads their name and shelf, as before. (The peg was the other option: the door is bigger to
     aim at and was already the cottage's examine point.)
   - **One bubble at a time**, for whichever thing is nearest, as everywhere: in the room, nearest the chair you see
     "Settle in", step toward the plan and it becomes "Arrange". The door doesn't prompt from inside its room, the plan and
     chair only from inside, the hammock only from outside near its cottage, and **nothing prompts while you sit** (a
     cheap `NookDirector.skip_entry`, asked by the world's cached scan, which is asked again when you go in or out, sit or
     stand, or a claim changes). The bubbles sit **above** the things: the plan's over the back wall, the chair's caret
     pointing into the chair's back (moved down 8 px after looking, so it covers less of the shelf above it), so none
     covers your avatar standing in the room.
   - **The use button mirrors the bubble**: whatever the nearest cottage thing's bubble says ("Make it yours", "Move here",
     "Arrange", "Settle in", "Sit", "Lie down"), Use offers too, and does the same thing (`NookDirector.place_action`
     reads the world's nearest entry). This matches the wood's other things, where Use offers the place's action (the
     kettle's "Brew", the chimes' "Ring"), and Use never names something other than what the bubble points at. A plain
     "Examine" (your own door, someone else's door) puts nothing on Use; nor does anything while the arrange sheet is open.
     While you sit: SeatDirector's "Stand up", or in your own seat NookActivityDirector's "Settle in" (to open the sheet
     again after closing it) and **"Stop"** while knitting, whittling or watching, as before.
   - **Seats** carry `offer: false` (SeatLogic; replaces `spot` / `spot_r`, now gone): SeatDirector's ordinary "Sit" never
     offers them, so a nook seat is sat on only through its bubble (no second "Sit" in the room). A seat tapped from more
     than 70 px away says "Come a little closer to sit."; one somebody is on says "Somebody's sitting there already."
     (`SeatDirector.is_taken`). Getting up still puts you on the seat's step-off point. Lingerlong's and the Hollow Fire's
     seats are unchanged (`offer` defaults to true).
   - **Removed:** `NookRules.spot_at`, `doorstep`, `doormat`, `spot_r` (the doorway is on the room's middle line);
     `NookView.show_spots` / `spots_shown`; the spot glyph frames in `dz_nook.png` (`spot_sit`, `spot_lie`, `spot_mat`,
     `spot_claim`; their slot is now `plan`); the spec's `doorstep`, `doormat`, `spot_r` and every seat's `spot`. The server
     is unchanged (its reaches cover the bubbles: claim 64, arrange 120).
   - **Words** (spec `lines`): free "...Come up to the door to make it yours."; claimed "...This little house is yours: its
     plan is pinned up inside, to arrange it."; far sheet "...The plan pinned up inside changes what's in it; or let it go,
     so someone else can make it home."; new `plan_theirs`, `plan_far` ("The little plan is pinned up inside. Step in to
     arrange things."), `closer`, `seat_taken`.
   - *Verified:* the unit suite (1911 checks: `TestNookRules` the plan's place, the claim reach, the real spec's seats all
     `offer: false` with clear step-off points and a plan each; `TestSeatLogic` `offer: false` and `taken`), `smoke_nooks`
     (102: no bubble a little off, "Make it yours" by the door and on screen, Use the same, a tap claims; the plan drawn,
     "Settle in" nearest the chair and "Arrange" nearest the plan, the use button's Sit leaving the chair be; a tap on the
     plan opens the sheet; a tap on the chair sits us with the sheet open on Read/Knit/Whittle; no bubbles while sitting;
     the hammock's "Settle in" lies us down with Read/Watch; a friend's chair "Sit" with no sheet, their plan silent and
     read as theirs, their hammock "Lie down", a far tap "come closer"; "Move here"; Let it go from the plan's sheet),
     `smoke_nook_activities` (119: a friend's chair only sits us; our own chair's tap opens the sheet; our hammock's tap
     opens it on Read and Watch), `smoke_dozewood`, `smoke_hollow_fire`, `smoke_hangout`, `smoke_lingerlong`,
     `smoke_deep_night`, `smoke_odd_nights` (and `smoke_garden`, `smoke_tea`), and screenshots under Xvfb
     (`shot_hollow_fire.gd -- <dir> nook_doorstep nook_inside nook_plan nook_chair_tap nook_hammock_near nook_friend_chair
     nook_sheet nook_sit nook_hammock nook_far nook_watch_star`). *Fixed after looking:* the plan touched the wall's cut rim
     at the right (moved 3 px in and 1 down), the chair's bubble hid most of the shelf (pointed lower), and the use button
     still said "Arrange" behind the open arrange sheet (now nothing while it's open). *Not checked:* the web build, two
     real clients, the server's channel tests (unchanged; they need Elixir 1.15+), the pack build picking up the changed
     `dz_nook.png` (same file, same pack).

### Suggested first slice

**A + a handful of gestures**: the Hollow Fire with logs and hammocks, and the day's dreams in the smoke. It's the
smallest thing that makes Dozewood a place you can *be* in, with nothing to complete, and it tells us fast
whether "hanging out" has legs here before we invest in tea, the garden or nooks.

## Open questions for the owner

00. **Third-pass questions:** Which of A to F appeal, and in what order? Is the fire the right first slice? Are
   gestures enough near the fire, or is proximity chat now worth un-deferring? Is Nooks (F) too close to
   "players building" for now, or fine as authored furniture on fixed slots? Should tea be a real item that
   crosses worlds, or stay a Dozewood-only pleasure?
0. **(Superseded by the third pass) Second-pass questions:** Is "the only fail is waking" far enough from cozy, or do you want real
   (still opt-in) difficulty, such as scored Lucid runs? Is the Sleepwalker the right first surprise? Is a quiet
   mystery thread (12 lines) welcome, or should Odd Nights stay purely in the moment? Which landmark should pilot a
   Deep dream?

1. **Which layers?** All three, or start with the Nightly Dream alone (smallest, and it makes the existing quiet
   toy pay)? Recommended order: 1, then 3, then 2 (the shared dream is the biggest and wants friends to
   playtest with).
2. **Payouts.** Is "a few coins and a dream-mote" the right scale, and should the mote exist at all or
   should dreams just pay coins for now?
3. **The `resting` flag** on the identity packet for shared dreams: acceptable as the one wire change?
4. **Moon-Hollow:** a real new walk-in place within Dozewood's 3200x2400, or only a picture shown in the shared
   dream bubble (a much cheaper version)?
5. **The Crooked Arch:** keep it as today's landmark most days (so the secret stays learnable), or fully
   rotate it with the others?
6. **Dream-book as its own thing** or as a section of the existing journal?
7. **Do hazy and crisp dreams (bond) stay,** or is a dream always crisp for everyone?
8. **Is the night-light craft** in scope, or park the mote's use?

## Not proposed

Streaks, daily-login bonuses, leaderboards, or anything that punishes a skipped day. The surface of Dozewood
stays slow; the strangeness and the challenge are things you go down into, not things that happen to you.
