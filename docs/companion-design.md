# Expressive Companion AI — Working Design (Cozy Stage)

A living record of the companion-logic decisions we make as we walk through the
full *Expressive Companion AI* spec (the north-star / MMO+UGC vision). This file
captures **what we've resolved for the cozy single-player stage (Rung 1–2)** so it
can be implemented directly. The full spec remains the long-range destination; this
doc is the slice we build now, plus the rationale.

**Status legend:** ✅ Resolved (ready to build) · 🔶 In progress · ⬜ Open / not yet
discussed · ⚠️ Flagged issue in current code.

---

## Guiding principle — cozy now, danger as a pressure-test ✅ (Decision A)

Cozy curiosity/attachment is the companion's core **now**. Fear / danger / adventure
is a **later content layer**, not something we build yet. We use the spec's danger
scenarios only as a **pressure test**: every cozy-stage mechanism must extend cleanly
to its danger version later, so we don't wall off the endgame. (This is just the
existing CLAUDE.md "keep the door open" discipline applied to the companion mind.)

**Corollary:** the danger mechanics are not separate systems — they're the same
handful of mechanisms running on scarier inputs. Build the *mechanisms* cozy now; the
danger layer is later mostly new **content/tags**, not new **architecture**.

### The four mechanisms (cozy ↔ danger)

| Mechanism | Danger version (later) | Cozy version (now) | Status |
|---|---|---|---|
| **Social referencing** | Borrow courage from a calm, advancing player | Glance at / drift toward what *you're* attending to | ✅ built |
| **In-character gating / refusal** | Balk at the scary place; every "no" points to its remedy | Errand-readiness: hesitate when not bonded, go readily once bonded | ✅ designed (cozy) |
| **Salience interruption** | A sudden threat overrides a committed plan | A player interaction overrides a wander | ✅ graded commitment inertia (within-band continuous; cross-band gradation deferred to danger era) |
| **Variety-based bond** | Bond deepens by surviving danger together | Bond deepens via shared novelty / new places / time alongside — not grindable repetition | ✅ built (prop-novelty + shared-attention + new-area + trickle) |

---

## ✅ Mechanism #1 — Social referencing

The companion takes *your* behavior as a reference frame for ambiguous situations.
Cozy version: it notices what you're paying attention to. Built only from what the
companion already perceives + one small dwell timer; no new input channels.

### Signal read
`attended_object` + `attention_strength (0..1)`, derived per nearby POI from a small
**kinematic vocabulary** about the player relative to a candidate object X:

- **Proximity** — are you near X? (necessary, not sufficient)
- **Slowness** — moving slowly / stopped (key on *slowing*, not a full dead stop)
- **Approach vs. retreat** — sign of `velocity · (X − player)` (one dot product)
- **Dwell** — how long you've been slow-and-near X (the one new piece of state: a
  small per-candidate timer)

"You're attending to X" ≈ **near + slow + (approaching or dwelling)**. Explicit
interaction stays the top of this same scale (already feeds `Investigate`); social
referencing fills the quieter band *below* an interaction.

### Response — decomposes, doesn't scale uniformly
Two dials: **bond** (how much it cares about your cue) × **attention_strength** (how
hard you're signaling). The response splits in two:

- **Glance** toward `attended_object` — has a **low bond floor**: rare but possible
  even when fresh (an animal flicks its eyes to what you peer at). Partly
  curiosity-driven. Lives in `look_at` (Idle/Wander).
- **Acting on it** (drift a step closer → come over to *share/investigate alongside*)
  — **bond-gated**, scales with `bond × strength`. Lives as a player-cue bias in
  `WanderAction`'s target pick (alongside the existing `curiosity` POI bias).

Net effect: as you bond, **your attention gradually steers where it explores** — the
cozy version of "leading it through content," with no UI and no command.

### Deliberate imperfection (believability + cheaper)
- A **beat of latency** — it catches your attention just *after* you do.
- **Hysteresis** — once locked on X, hold briefly so it doesn't flicker between props.
- **Occasionally wrong** — may glance at the wrong rock, then self-correct. A feature;
  don't over-engineer precision.

### Anti-mirroring guard
Term-1 independent curiosity never switches off; response is stochastic (sometimes
just a glance even when it could come over); it still gets caught by things you
ignored. The moments it *doesn't* follow your lead are what prove it has a self.

### Code touchpoints (for implementation)
- New perception facts in `companion_perception.gd`: `attended_object`,
  `attention_strength` (+ per-candidate dwell state — note: perception is currently
  stateless, so the dwell timer needs a home — likely a small state object or moved
  into the brain/self).
- New consideration input(s) consumed by `WanderAction` target pick and Idle/Wander
  `look_at`, with a **bond-scaled weight**.
- Reuses existing `points_of_interest`, `player_velocity`, `bond`, `curiosity` trait.

### Danger pressure-test
Same `trust × signal` product later gates whether it borrows your courage (barely
bonded won't, bonded will). Same shape — door stays open.

### Implementation status
- ✅ **Built.** New stateful `CompanionAttention` (owned by the brain, since the dwell
  timer needs cross-frame memory; perception stays pure) infers `attended_object` +
  `attention_strength` from near + slow + (approaching ∨ dwelling), with hysteresis and a
  dwell-driven latency beat. The **glance** lives in `IdleAction` (low bond floor,
  curiosity-tinted); the bond-gated **approach cue** lives in `WanderAction._pick_target`,
  layered on top of the independent target logic (anti-mirroring preserved). Glance/approach
  dice are pre-rolled in the brain on a **dedicated `_ref_rng`** and passed via perception,
  so the action RNG stream — and every seeded test — is byte-for-byte unchanged. On the
  debug overlay as "attending to you". Unit-tested in `TestCompanionAttention`.
- ✅ **Payoffs wired.** Shared-attention now feeds **bond** (`grow_per_shared_attention`,
  novelty-gated in the familiarity map — co-attending the same spot fades) and **mood**
  (a warming valence lift). Added a **being-noticed** read (`noticed_strength`: the player
  turning toward and easing up to the companion) that also lifts valence. A shared moment
  is counted when attention is strong enough *and* the companion is beside what you're
  focused on; suppressed on a frame you actually examined something (that moment counts
  once). Tested in `TestCompanionSelf` (+ being-noticed reads in `TestCompanionAttention`).

---

## ✅ Mechanism #4 — Variety-based ("un-farmable") bond

Bond growth should track genuine play — variety + meaningful events — not repetition
or idle time. Replaces the grindable model in current code.

### Source changes (rewrite `CompanionSelf._grow_bond`)
- **Raw presence — dropped.** No more passive growth just from the game running.
- **Proximity time — kept, but only as a slow trickle.** The gentle long-tail
  finisher; deliberately slow so parking next to the companion isn't the optimal play.
- **Interactions — novelty-weighted** (see habituation), not flat-per-poke.

### Meaningful-event sources (all novelty-gated unless noted)
- **New-prop interaction** — first real encounter with a prop.
- **New-area discovery** ✅ — reaching a new region. Area id = `world_id:region_id`
  (`WorldAreas.resolve`), resolved from the companion's position against rectangles authored
  in `world.json`; a position in no region is the world default ("wilds"). **Binary**, not
  decayed: a place you've been earns nothing on return (also makes it immune to
  boundary-jitter farming). The spawn area is recorded as "home" — known, no bump. Because
  ids are **world-namespaced** and familiarity persists, this scales straight to the
  world-of-worlds north star: a brand-new world is all-novel, a revisited one is silent. A
  discovery also feeds the mood discovery spike.
- **Shared-attention moment** (from #1) — you and it attended to the same thing;
  novelty-gated per object (sharing the same rock twice doesn't keep paying).
- **Proximity trickle** — the only non-novelty, time-based source; small.

**Rough priority (tuning, not code):** shared-attention ≈ new-area > new-prop >
proximity-trickle. Doing/discovering *together* matters most; passive proximity least.

### Habituation (the un-grindable mechanism + a memory seed)
- **Granularity:** per-**individual-object id** (start). A weak per-type component is a
  possible later refinement.
- **Discount:** each meaningful encounter bumps `familiarity[id]`; bond gain *and*
  reaction strength scale by a novelty factor that decays from ~1 to a **hard floor of
  0**.
- **No fade:** familiarity never decays — a familiar prop goes (and stays) quiet.
- This is the cozy seed of the spec's memory system: kills the grind *and* makes the
  companion stop reacting to repeated stimuli (reads as presence; the next novel thing
  pops harder).

### No decay
Bond is **monotonic** in the cozy stage. Trust-damage / regression is a danger-era
mechanic, deferred.

### Consequences (accepted)
- **Mood (#2) is now load-bearing for freshness.** With object-novelty at a zero floor
  and no fade, day-to-day variety must come from the mood layer + stochastic
  expression, not from the (small, fixed) world.
- **Bond curve front-loads on discovery, then tapers to the proximity trickle**, and how
  far novelty can carry bond is gated by world content. Fine for the current slice
  (proving the early fresh→bonding arc). The real game will need enough novel content +
  non-object shared experiences for bond to *complete* without a stand-around grind.
  Later tuning dependency.

### Code touchpoints
- Rewrite `CompanionSelf._grow_bond`; add a persistent `familiarity` map to
  `CompanionSelf` (part of the saved mind), keyed by stable prop/area ids.
- **World must hand props/areas stable ids** (POIs are currently bare `Vector2`s).
- New `companion.json` tunables for per-source weights + the novelty curve; retire
  `grow_per_sec` (raw presence).

---

## ✅ Personality model — identity / disposition / mood (structure)

Three layers of the **same** personality dimensions (curiosity, energy, clinginess, …),
distinguished by **job**, not just timescale. Behavior reads **disposition**; mood
modulates the *how*; identity is the slow anchor disposition orbits.

### Identity (slow core / anchor)
- Starts **somewhat randomized** (birth seed).
- **Learns toward the player's long-run play style, paced by bond**, and **crystallizes**
  (drift rate tapers) as bond → 1, so a deeply bonded companion's core is stable.
- Converges to **within a threshold** of play style but **retains a slight variance toward
  its birth inclination** — never an exact match, so two identically-playing players still
  get faintly distinct companions. (Fixes "stuck timid by bad luck" without erasing
  individuality.)
- Preserves the spec's "never feels lost": movement is slow, directed toward you, and
  locks in when bond is deepest. Deliberately shifts the fantasy toward "**raise a creature
  that grows into a reflection of you**" — consistent with the "companion as self" pillar.

### Disposition (live personality / medium-term, reversible)
- The value behavior actually reads. **Orbits identity**, nudged by recent events/play,
  **regresses toward identity** over time, **bounded to identity ± band**.
- Home for **lingering states like "upset"** — too meaningful for mood, not deep enough to
  rewrite identity. Reversible.
- **Separate from bond** (key architectural point): bond (attachment) is monotonic;
  disposition holds the *current* relational state incl. wariness. Separation is what
  produces **"wounded but loyal"** — deeply bonded *and* currently wary. The spec's later
  "damaged-trust → mild, recoverable regression" is a disposition-layer effect.
- Our existing drifting `traits` become this layer (now regressing toward identity +
  bounded near it, rather than toward play-style directly / the wide global min-max).

### Mood (fast affective overlay) — ✅
- **Representation:** 2D — **valence** (withdrawn ↔ warm) + **arousal** (calm ↔ energized).
  Dominance (confidence) reserved for the danger era.
- **Baseline:** decays toward a **disposition-derived** resting point (energetic disposition
  → higher resting arousal; warm → higher resting valence), not flat neutral — so each
  companion's moods orbit a different center (different emotional "weather").
- **Drivers** (all reuse existing signals; no new perception):
  - *Event spikes:* novel discovery (valence + arousal ↑; habituated props barely move it),
    shared-attention (valence ↑), being-noticed by the player (valence ↑), separation
    (valence ↓, **bond-scaled** — a fresh companion likes its independence).
  - *Continuous couplings:* **arousal contagion** (your movement energy nudges its arousal;
    light, slightly bond-scaled), **boredom** (a stretch without novelty drifts arousal
    down — mild, so the next novel thing pops).
  - *Autonomous random walk:* small per-tick nudges relaxing toward the disposition
    baseline. **The primary variety source** — makes "today" differ from "yesterday" even
    with no events (essential since object-novelty no longer refreshes). Events are spikes
    on top.
  - *Cozy asymmetry:* mood leans positive (calm-content ↔ excited-delight, only mild
    listless/lonely dips). Strong negatives (fear, hurt) arrive with danger/upset later.
- **Expression / integration:** each mood axis is the transient overlay of a disposition
  trait — **arousal ↔ energy**, **valence ↔ warmth (clinginess)**; curiosity has no mood
  axis. Integrate as a **bounded additive overlay in `CompanionTraits`**:
  `effective_energy = clamp(disposition.energy + arousal_overlay)`, likewise warmth. Every
  action already reading those traits (Wander pauses, Idle hop/look, CheckIn eagerness,
  Follow keenness) then responds **for free**; `companion_view` reads mood for animation
  polish. Mood thus biases the **decision**, not just the look. Variety stays stochastic
  (mood shifts probabilities; existing RNG picks the beat) and smooth (continuous/decaying
  → behavior reads as weather, not switches).
- **Full chain:** identity → disposition → (+ mood overlay) → effective trait → arbiter +
  animation.

### Scope note
No "upset-the-companion" interactions are built in the cozy slice yet — we only establish
disposition as the layer so such states slot in later without restructuring.

### Code touchpoints
- `CompanionSelf`: split current `traits` into `identity` (slow) + `disposition` (the live,
  drifting/regressing value); give `mood` real dynamics. Persist all.
- Drift rewrite: identity learns slowly + bond-crystallizes + keeps a birth residual;
  disposition regresses toward identity, bounded to identity ± band, bumped by events.

### Implementation status
- ✅ **Mood dynamics built.** 2D `mood_valence`/`mood_arousal` on `CompanionSelf`
  (`update_mood`, called from the brain on its own RNG so action decisions stay
  reproducible): trait-derived resting point, novel-discovery spike (novelty-weighted via
  the habituation map), bond-scaled separation dip, arousal contagion, boredom, random
  walk, cozy negative floor — all data-tuned in `companion.json` `"mood"`. Integrated as a
  bounded additive overlay in `CompanionTraits.value` (arousal→energy, valence→clinginess),
  so every action that reads those traits responds for free. Mood is on the debug overlay
  (signed valence/arousal bars + effective-vs-raw traits). Tests cover resting derivation,
  discovery spike, habituation dampening, and the effective-trait overlay.
- ✅ **Identity/disposition split built.** `CompanionSelf` now carries three layers:
  `birth` (fixed inclination, set at creation), `identity` (slow anchor — learns toward
  play style, target pulled slightly back toward birth via `birth_residual`, learning rate
  crystallizes as `(1-bond)^crystallize_exp` so a bonded core locks), and `traits` (the
  live **disposition** behavior reads, which regresses toward identity bounded to
  `identity ± band`). Mood overlays the disposition. In the cozy slice disposition simply
  tracks identity (no events push it yet) — the machinery is in place so a later "upset"
  push relaxes back on its own, and bond stays separate so "wounded but loyal" is possible.
  Old saves seed identity/birth from their saved disposition (no snap). Both layers shown
  on the debug overlay; tested in `TestCompanionSelf` (crystallization, birth individuality,
  disposition relaxation, round-trip, migration).
- ⬜ **Deferred mood drivers:** the "being-noticed by the player" valence bump and the
  shared-attention valence lift both wait on Mechanism #1 (social referencing); only the
  discovery spike is wired now (it doubles as the shared-examine moment).

---

## ✅ Mechanism #2 — In-character gating / refusal

The *capability* this gates (errands / commands) is a **future** feature — we have nothing
to command yet. This beat locks the **principle** and the **shape of how it will use the
reserved `command`/`task` band**, and confirms our affect stack can already render it.
Two of the spec's four refusal causes are expressible with current state (bond, mood); two
need the danger/upset layer.

### The principle (locked)
- Capabilities are gated on **hidden state** (bond), **never a meter or a grayed-out
  button** — consistent with our implicit-state ethos.
- An unmet gate is shown **in character**: hesitation, looking between you and the task,
  reluctant body language. The player **infers** the cause — that inference *is* the
  storytelling.
- **Partial states are the teacher.** Just-below-threshold = goes a short way and hurries
  back, or does it nervously. The gradient teaches the mechanic with no UI.
- **Every "no" points to its remedy**, and always includes an **acknowledgment beat**
  ("I heard you, and… no") — a refusal *without* acknowledgment reads as a bug, not a
  feeling.

### The mechanism (reuses the affect stack)
A refusal is **not** a dedicated "refuse" animation. It is: *don't execute the task, and
let current affect show, so the emotional **temperature** communicates why.* Sequence:
1. **Acknowledge** — perk / look at you ("heard you").
2. **Hesitate** — the beat of delay (same believability lever as social referencing).
3. **Decline + express** — doesn't go; body language colored by the **dominant blocking
   emotion**, read straight off mood / disposition / bond.

Same base beat, different temperature → different cause. Plus **stochastic surface
variation** so it's never the identical shuffle twice.

### The seam
Rides the reserved **`command`/`task` band**: a commanded task whose gate is unmet
**routes to this decline beat at command-band priority** instead of running the task; the
decline reads the affect stack for its temperature; near-threshold → partial compliance.
No new arbitration — it's the seam we already left open.

### Causes (resolved for cozy)

**Bond gates; mood only modulates manner.** Bond decides *whether* it goes; mood decides
*how willingly*. This keeps cozy cozy — a bad-mood day never hard-blocks the player.

- **Not-bonded-enough** — the one true cozy refusal cause. Bond below the gate → a genuine
  decline, temperature **warm / hopeful / bashful**: attention keeps **returning to you**
  (looks between you and the task, half-step toward it then back, leans *in* not away —
  approaching, never retreating). Near-threshold → **partial compliance** (goes a short way
  and hurries back). Points to its remedy (*more time together*), which arrives on its own
  as bond grows over a normal playthrough.
- **Wrong-mood** — **not a gate**; a **manner modifier**. Low arousal/valence → it still
  goes, just **reluctantly**: longer hesitation beat, slower, less zest. Reads off the mood
  overlay → effective energy/warmth, which **already** biases eagerness across every action,
  so this is nearly free. Never a flat "no" in the cozy stage.

**Priority when both apply:** bond-reluctance is **dominant** (it's the real gate); mood
colors the *manner* of that decline. Express the dominant cause purely.

**Forward-compat:** build *not-bonded* unmistakably **warm/approaching** now, so the
deferred **cool/guarded/withdrawing** *damaged-trust* cause can never be confused with it —
both are "wary of you," opposite temperatures by construction.

**Deferred (need danger/upset):** *afraid-of-target* (directional fear at the world) and
*damaged-trust* (withdrawal with edge — a disposition-layer effect). **Mood escalating to a
true refusal** (fear, hurt overriding willingness) also belongs to this strong-negative
layer; cozy mood dips only dampen.

---

## ⬜ Open threads (walkthrough queue)

In rough priority order for the cozy stage:

1. **One mind: feelings, motives, prediction and a model of you** — the direction agreed
   2026-12 (M-1 to M-4); all four are built (M-4 as logic only, with no new art). See the section below.
2. **A companion that knows you and has its own mind** — eleven proposed items (L-1 to
   L-11, and A-1 to A-5 of "Being alive"); L-1 to L-3, L-6, L-7, A-1 to A-5 are built, the rest are open
   (L-4 and L-5 are now part of M-3).
3. **Memory consolidation, networking split, UGC tooling** — deferred infrastructure;
   context only until feel is proven. (Memory is built as L-7.)

---

## ⬜ One mind: feelings, motives, prediction and a model of you (direction agreed 2026-12)

**Status: direction agreed with the owner. M-1 to M-4 are built (M-4 as logic only, with
no new art); all of it is waiting to be tuned by playtest.**

**Why this section exists.** After L-6 the owner stepped back from choosing single behaviours
and asked what would make the companion feel alive, with general intelligence as the far
goal. Every L and A item is a behaviour somebody wrote: the companion picks well among them
but can never do anything that wasn't authored, and its inner state is scattered across
separate pieces (a mood, four needs, a feeling that picks its shape, wants, memory) that
mostly don't talk to each other. This section turns those pieces into one mind. The L and A
items stay as they are: they become what that mind expresses itself through.

### What the owner decided

- **Wanted:** feelings, motives, moods and spontaneous actions; a prediction engine;
  behaviour that is composed, not authored whole; a model of the player.
- **Not wanted:** a companion with limited senses and beliefs that can be wrong about the
  world. "That just sounds frustrating for the player."
- **Not wanted:** a companion that seems dumb, or that the player has to work around.

### The rule that follows: always competent

**Its feelings change HOW it does things, and WHAT it does when you haven't asked for
anything. They never change WHETHER it gets things right.**

- An order is carried out exactly, in any mood. Mood may show in the manner (eager, slow to
  get up), never in the result or by more than a moment's delay.
- It always knows where you are and what is in the world. It never loses you, never searches
  for something that is in plain view, never goes to the wrong place.
- The only thing it predicts is YOU, and being surprised by you shows as delight, curiosity
  or a double-take, never as a mistake. A guess about you may be wrong (it glances at the
  bench and you walk past); that must look like a guess and cost you nothing. This narrows
  the older "Imperfect on purpose" rule below to guesses about the player.
- Nothing here adds a fail state, blocks a secret, or has to be managed. A low mood is
  mild, has a visible cause, and is mended by ordinary company (cozy asymmetry, as today).

### What exists today, and what is thin

| Piece | Today | The gap |
|---|---|---|
| Feeling | `mood_valence` / `mood_arousal` on the self, pushed by six things (a discovery, being apart, your pace, boredom, shared attention, being noticed) | Needs, wants, memory and anticipation don't feed it. A want you turned down, a guess that came true, a need going unmet: none of these is felt. |
| Mood | The same two numbers | They relax in a few seconds, so this is a feeling, not a mood. Nothing lasts minutes; minute 40 feels like minute 2 except through needs. |
| Expression | A quarter-strength nudge to two traits (energy, clinginess), two roll chances, and Dozewood's doze | Almost nothing in the body reads it. It is on the debug readout and hardly anywhere else. |
| Motives | Four needs (A-1) and two wants (L-6) | They bend behaviour directly, each by its own rules; they aren't "what it is trying to get", and how well they are going isn't felt. |
| Prediction | Habits and the intent guess (L-2, L-3) | It predicts one thing (the place you're heading for) and only acts when right. Being wrong, or surprised, means nothing to it. |
| Model of you | Where you go, in what order | Not what you have noticed, what you linger on, what you like it doing, or how you seem right now. |
| Spontaneity | Dice on timers inside each action | Unpredictable but without a cause, so it reads as random, not as a creature with reasons. |

### The shape

```
what happens ─┐
              ├─> APPRAISAL ──> FEELINGS (seconds) ──> MOOD (minutes) ──> shown in everything it does
what it       │   (was it       named, with           the slow average
expected ─────┤    expected?     a cause
(prediction)  │    was it
              │    wanted?)                └──────────> chooses among small pieces (composed behaviour)
what it wants ┘
(motives)

temperament (weeks: identity and disposition, built) sets where its moods rest
the model of you feeds expectation, and lets its feelings answer yours
```

Three timescales, one chain: **temperament** (built) -> **mood** (new, minutes) ->
**feelings** (seconds; today's "mood" numbers, fed by much more). All pure logic in
`scripts/world`, no learning that needs a model at play time, nothing per frame that isn't
a handful of floats.

### M-1 ✅ The emotional core (built 2026-12; tune by playtest)

**Idea:** one place where everything that happens to it is felt, and one place every
behaviour reads how it feels.

**What you see**

- **A mood that lasts.** A good stretch (a find it led you to, a reunion, pets) leaves it
  buoyant for minutes: it steps out a little quicker, with a spring in its step, standing a
  little taller, and its idle sway is livelier. A flat stretch (you turned down what it
  wanted, three times) leaves it a little slower, lower and stiller for a while. A pet or
  two mends it.
- **Reunions sized by the absence.** Come back to it after a minute apart and it hops, glad.
  Get up after a long sit or a long fish and it hops. Log in after hours away and it hops
  with a sparkle, and may dash round you. A two-second turn-around, a portal or a quick
  re-join gets nothing.
- **Security.** Apart from you for a while, on new ground, in a dark world, or beside a
  stranger's companion, it is less sure of things: it keeps nearer, roams less and its eyes
  come to you more often. Standing with you settles it. Sure of things, it ranges a bit
  further. It is never fear, only wanting to be near.
- **It looks at what it has a feeling about**, for a second, when the feeling begins.
- **Glad enough to run it off.** Being strongly glad to have you back (a reunion, you
  getting up) comes out as the dash round you (the frisk), now with a reason instead of
  only a timer. Not after a find: that has its own beat, and a dash then got in the way of
  worlds that need it settled (Steamhollow's listening).
- **Its shape leans with it.** Stirred up it leans to its lively shapes, settled to its calm
  ones, unsure to its guarding one (added to what L-1 already reads; the place still wins).
- **Friends see the same carriage.** Two companions on the same afternoon are in different
  moods, and each looks it on everyone's screen.
- **Leave and come straight back and it is in the same mood.** Come back tomorrow and it
  starts fresh.

**The rules** (pure `CompanionFeelings`, `scripts/world/companion_feelings.gd`)

- **Three numbers**, each about -1..1: valence (good or bad), arousal (stirred or calm),
  security (sure or unsure).
- **Appraisal** (`feel(kind, facts)` over the config's `events` table): each event has how
  much it was *wanted* and how far it was *expected*. A surprise lands harder and stirs
  more; a bad thing it saw coming lets the air out instead. The result gets a name:

  | | unexpected | expected |
  |---|---|---|
  | wanted | delight | content |
  | not wanted | startled | resigned |
  | neither | curious | nothing is felt |

  An event can rename its feeling ("glad" for a reunion, "let down" for a first no, "wary"
  for a stranger). The caller can pass its own `expected` (a third no is more expected than
  the first, so it stings less).
- **Events wired in:** a find, looking at something together, a pet (welcomed or too soon), a
  call, a place it led you to (these five are the older spikes, now routed through the
  core); arriving in a world; a reunion; you getting up after a long sit; a guess about you
  coming true ("it knew") or not (curiosity, never a mistake); a companion it knows; a
  stranger's companion; a sour spot; arriving at its favourite place; a want you turned
  down; a fish landed.
- **Two timescales.** An event pushes the fast feelings (the older `mood_valence` /
  `mood_arousal`, which relax in seconds) and leaves a trace that fades by half every 12 s.
  Half of it also goes into the **mood**, which fades by half every 8 minutes of play and
  every 20 minutes away. Unmet needs lean on the mood (missing you, worn out, curiosity
  pent up, your company), written as where the mood would settle if things stayed so. A
  little weather drifts it (about a tenth either way over an hour). Lows are bounded at
  -0.35; highs at 0.6.
- **The fast feelings now rest at temperament plus mood**, so everything that already read
  them (check-ins, how readily it comes, Dozewood's doze) follows the mood too.
- **What shows** is `shown()`: the mood, plus the recent trace, plus how far its security is
  from where its temperament rests it, less a small dead zone. Its usual self is taken out,
  so **a companion in its ordinary mood moves exactly as it did before M-1** (every scale is
  1), and the tuned closeness of a bonded companion is the baseline. The fast feelings' own
  flutter is left out, so its pace and distance never jiggle.
- **Carriage** (`carriage_of`, static, the same on a friend's screen): pace, how near it
  keeps, how far it roams, the pause between roams, how soon it lies down, the chance its
  idle eyes come to you, spring, posture, liveliness, looseness of its walk. All bounded.
- **Always competent:** carriage is applied only to its own behaviours (the autonomous and
  social bands), never to the catch-up run, never to an order. A test calls it in its best
  and its lowest mood and gets the same pace to the same place.

**How it is built**

- `CompanionSelf.feelings`; `mood_valence` / `mood_arousal` are now properties onto it. The
  mood and security are saved in the self (`feelings`: three numbers, security, the time),
  faded on load by the time since. `CompanionSelf.clock` is the wall clock (tests pin it).
- `CompanionBrain._update_feelings`: the continuous update, reunions and "up again"; its own
  RNG stream (seed + 9). The brain scales how near it keeps and its own walking pace;
  `WanderAction`, `RestAction` and `FriskAction` read range, pause, rest and the urge.
- `CompanionView`: `_carry` (refreshed every 0.15 s) feeds posture and spring into every rig
  and looseness into `GaitRough` (the spring is 3 px at its very gladdest and rises only while its
  paws are off the ground, `StrideClock.lift`; it was up to 9 px on a clock of its own, which the owner found too bouncy); `place_guard` (from the world's `form_mood`) goes to the
  brain; `FormFeeling.set_lean` takes the shape's lean.
- **Friends:** `mood_payload()` rides the identity as `companion_mood` (the slow mood only),
  re-sent when a number has moved 0.12 and at most every 20 s (`mood_changed`). The server
  passes three numbers through, clamped to -1..1 (`world_channel.ex`, `companion_mood/1`).
  `apply_remote_mood` clamps again and ignores anything else.
- Tuned by `feelings` in `data/companion.json` (`enabled: false` restores the older feeling
  alone); `mood.rest_security`, `pet.security`. Debug readout: a "mood:" line with the mood,
  the feelings now, and the named feeling with its cause.
- Tests: `test_companion_feelings`, `smoke_feelings`; `server/test/look_test.exs` gained the
  mood (not run here: no Elixir in this container).

**Not built, or differs from the plan**

- **Ears and tail.** The animal sheets can only show posture, spring and sway; the older
  procedural rig still shows ears and tail from the fast feelings. Real ear and tail
  carriage needs art (with A-3). *(A companion drawn live from its 3D
  model has both, but that's off for now: see A-3.)*
- **The shape reads the core as an addition**, not instead of L-1's own measures.
- **Needs as motives** is only the four leans on the mood; wants are felt only when turned
  down or carried through.
- **Spontaneous acts** are one: the dash. Pressing close is only "keeps nearer".
- **Your pace no longer rubs off on what shows** (it still moves the fast feelings). Reading
  how you seem is M-3.
- **A low companion walks a little slower than you**, then catches up at its run. Worth
  feeling: it may read as the trailing the closeness tuning removed.
- Not seen by eye in a running game; every number is a first guess.

### M-2 ✅ Prediction as one engine (built 2026-12; tune by playtest)

**Idea:** it always expects something of you, and surprise is a signal the whole mind uses.

**What you see**

- **A double-take when you break a habit.** Its ears go up and its eyes come to you, and it
  is the more curious for a while. Two things set it off so far: you go somewhere else
  when habit was sure where you'd go next, and you get up from a place much sooner than you
  usually do.
- **It settles in before you do.** At a place where you usually stay half a minute or more
  it lies down within a few seconds of you stopping (in a test, 14 s against 46 s). Where
  you never stay long it stays on its feet.
- **It doesn't start something when you're usually about to go.** Near the time you usually
  leave a world, it asks you along to nothing.
- **Coming along when it didn't expect you to is felt more.** A companion you have often
  turned down is the more delighted when you do come; one you always follow takes it as
  read. Being turned down stings less the less it expected you.

**Rules**

- **It predicts you, never the world** (always competent). A wrong guess costs you nothing:
  the worst case is a companion that lies down a little early or looks at you for a second.
- **Nothing is a surprise until it has seen enough.** It needs about four times to be sure,
  is less sure the more you vary, and a surprise is measured in units of how much you
  usually vary. At most one double-take every 8 seconds.

**How it is built**

- Pure `Expectations` (`scripts/world/expectations.gd`), on the self as `expects`, saved. One
  kind of entry for every question: a running average, how much you vary, and how often it
  has been seen. Keys: `stay:<world>:<place>` and `stay:kind:<kind>` (seconds you stay),
  `pause` (seconds you stand in the open), `visit:<world>` (seconds in a world),
  `come:show` / `come:rest` / `come:lead` (whether you come, as a chance). 80 keys at most.
- `CompanionBrain` times your stays, pauses and visits (`_begin_stay`, `_end_stay`,
  `_update_expectations`) and puts two plain facts in perception: `expect_rest` (read by
  `RestAction`) and `expect_ask` (read by `WantAction`). `_surprise` is the one place a
  surprise becomes a feeling (the new `surprise` event), a "perk", and curiosity.
- `WantAction` and `LeadAction` record whether you came, and the `came` and `declined`
  feelings take how expected that was from it.
- The existing place guess (`PlayerHabits` + `IntentGuess`) is kept as it is and feeds the
  broken-habit surprise.
- Tuned by `expect` in `data/companion.json` (`enabled: false` turns it off). The debug
  readout has an "expects:" line.
- Tests: `test_expectations`.

**Not built, or differs from the plan**

- **It adds to the existing timers; it does not replace them.** The plan said surprise would
  replace several separate timers with one cause. The rest wait, the want's timing and the
  gaze still run on their own clocks, now scaled by what it expects.
- **"When you usually stop"** is only how long you stand once you have stopped. Because that
  varies a great deal for most people, it will rarely be sure enough to act on.
- **Surprise does not mark memory** (L-7). It feeds the feeling, the eyes and curiosity.
- **A stay much LONGER than usual** does nothing: there is no moment to show it at.
- **Leaving a world early or late** is counted but never shown (you have already gone).
- Not seen by eye in a running game; every number is a first guess.

### M-3 ✅ A model of you (built 2026-12; tune by playtest)

**Idea:** it tracks you as someone with attention, tastes and a state of your own. This is
the "understands you" half of the goal. L-4 (reading your mood) and L-5 (learning what you
like) are folded in here. Everything in it is a guess about YOU, the one thing the
always-competent rule lets it be wrong about.

**What you see**

- **It reads how you seem.** From how you move it has one word for you: settled, idle,
  ambling, walking, exploring, restless or hurried.
  - **Hurried** (a long, straight walk at full pace): it keeps with you, roams less, and
    does not ask you along anywhere.
  - **Exploring** (walking about, tapping things): it ranges wider and gets curious sooner.
  - **Restless** (circling, stopping and starting): its wish to play builds faster, so a
    dash round you comes sooner.
  - **Ambling** (a slow walk): its own pace is gentler.
  - **Settled** (sat down, fishing, or stood a long while): it lies down by you sooner.
- **Its mood answers yours, by temperament.** An energetic companion is carried along:
  your hurry stirs it up and your stillness calms it, over minutes (through M-1's mood, so
  it shows in its whole carriage). A calm one keeps level instead, and keeps nearer while
  you hurry or dither.
- **It knows what you walked past.** When it wants to show you something, a thing you came
  close to and went on from is over twice as likely as any other new thing, and more so if
  its own eyes went to it. The debug readout's "wants:" line then says "which it saw you pass".
- **It learns your tastes.** The kinds of thing you examine, sit at and linger by (their
  tags: water, flower, stone, rest...) count for more when it picks where to take you.
- **It learns what you answer warmly.** Six of its own behaviours keep a weight: asking you
  along to see something, asking to rest, the dash, going ahead to where it guesses you're
  headed, leading you to a find, and roaming off. Coming along, arriving where it waited,
  or a pet during or just after is a yes; turning a want down, or a Call while it is at it,
  is a no. A companion always turned down asks about a third as often (never never); one
  you often call back from roaming potters closer.

**Rules**

- **Always competent:** none of it touches an order, a lead, a route or a secret's
  mechanic. It bends only what the companion does by itself.
- **A shade, not a mirror.** Each learned weight maps into a narrow band (0.7 to 1.3 by
  default; asking to show 0.35 to 1.3), learned weights fade a little each time you arrive
  somewhere, and how you seem reaches its mood only as a lean the temperament scales.
- **Plain walking changes nothing:** every scale is exactly 1, so the tuned closeness is
  still the baseline.

**How it is built**

- Pure `PlayerModel` (`scripts/world/player_model.gd`), on the self as `you`. Tastes and
  learned weights are saved; how you seem and what you noticed are not (noticed is per
  visit).
- `CompanionBrain` feeds it each frame (your speed, turning, taps, whether you are busy)
  and five times a second looks over the places near you. `CompanionAction.liking_key()`
  says which learnable behaviour is running; `_learn_liking` handles pets and Calls; wants,
  leads and going ahead report their own endings.
- Where it is read: `WanderAction` (range, pause), `RestAction`, `FriskAction`,
  `LeadAction`, `AnticipateAction`, `WantAction` / `CompanionWants.candidates` (regard and
  taste), `CompanionNeeds.update` (curiosity and play build), `CompanionFeelings.update`
  (`you_stir`), and the follow distance and own pace in the brain.
- The places the body hands the brain now carry their tags (seats are tagged `rest`).
- Tuned by `you` in `data/companion.json` (`enabled: false` turns it off) and
  `feelings.you_arousal`. The debug readout has a "you:" line.
- Tests: `test_player_model`, `smoke_you`.

**Not built, or differs from the plan**

- **A Call counts as a no** only while one of those six behaviours is running (for a roam,
  only once it is 150 px off). L-5 left this open; say if a Call should never count.
- **"Hurried" is any long straight walk at full pace** (10 s), since on a keyboard you
  always walk at full pace. So crossing a big world reads as hurried, and it will not ask
  you along until you slow or stop. Worth feeling.
- **What it has noticed is only where its eyes went** (A-2's gaze), and only raises the odds
  of showing you a thing you passed. It does not yet lead you to something only it saw.
- **Session gap** (a bigger greeting after a long time away) was already built in M-1.
- **Your taps** are only things you examine, not every press.
- Not seen by eye in a running game; every number is a first guess.

### M-4 ✅ Composed behaviour (logic built 2026-12; no new art; tune by playtest)

**Built as logic only**, at the owner's request ("hold off on the art and put the logic in
place"). It uses the poses and cues the body already has.

**What it is:** eight small pieces and a chooser that chains two or three of them toward
what the companion wants right now. Nobody writes the chains. Orders, leading, fetching and
the secrets' mechanics are untouched and walked exactly as authored; this is for its own
time, while you stand about.

- **The pieces** (each on a target: you, a thing near you, a creature, or a warm place it
  remembers): go to, look at, sniff, circle, call (look to you: come and see), wait (for you
  to come), show (look from the thing to you and back), lie down.
- **What you'd see:** stood about with a bonded companion, every minute or so it does a
  short thing of its own: looks at the well, walks over and noses at it; trots a loop round
  you and looks off at something; goes to a place it likes, noses about and looks back at
  you to show you; when tired, comes to you and lies down. In tests, 40 minutes of standing
  about gave 55 chains, 35 of them different, taking 14% of the time.
- **How:** pure `CompanionComposer` (`scripts/world`). Each piece says when it can be done,
  how long it takes and which needs it eases (curiosity, closeness, play, energy). A beam
  search (3 steps, 5 wide) scores a chain by how much it eases what is pressing, times the
  mood's liking for each piece, less the time it takes. It picks among the best three, so
  it isn't the same each time. A thing it has already been to this visit is worth less.
- **One mind:** needs (A-1) decide what a chain is about; the mood (M-1) weights the pieces
  (lively: loops; low: lying down) and is exactly neutral in its ordinary mood; your tastes
  (M-3) lean which thing it goes to; whether you usually come when it calls (M-2,
  `come:compose`) decides whether it plans anything that needs you there; whether you come
  is felt, and learned as a liking for `compose`.
- **Fences:** only while you stand still and it is near you; never for a fresh companion,
  while a want is active, or when you seem hurried; dropped at once on any order, when you
  walk on for 1.5 s, or 340 px from you; 25 s between chains; a chain must do something
  (not only look) and end on something (never on a walk, a call or a wait). You not coming
  when it calls is let go with no fuss, not even a sigh.
- **Cost:** it plans only when a need is pressing, at most every 6 s, about 3 ms on desktop
  for the fullest case. Not yet measured in the web build.
- **Tuned by** `compose` in `data/companion.json` (`enabled: false` turns it off). The debug
  readout has a "doing:" line. Tests: `test_companion_composer`.

**Not built, and open:**
- **Carry** and **touch**: nothing in a world can be picked up by it, and both need art.
- **The play want.** *(A-3 has since given it a sniffing pose, which Sniff now shows, and its small idle acts.)*
- The eight pieces and their numbers were my choice; they are open to review.
- Go, call, wait, show is four pieces and chains are three at most, so "fetches you to see
  a thing" only happens for a thing already near you. Raising `max_steps` to 4 would allow
  it, at more planning cost.
- Not seen by eye in a running game.

### Order

1. **M-1.** ✅ Built. Cheapest, and it shows in everything the companion already does.
2. **M-3** ✅, then **M-2** ✅ (the owner's "model of me", then prediction; they share state and
   could be built together).
3. **M-4** ✅ (logic only; art later).

L-8 (opinions) largely falls out of M-1 plus memory: a place it has sour feelings about is
approached reluctantly. L-9 to L-11 are unchanged and still experimental.

### Questions for the owner

1. ~~Go ahead with M-1?~~ Built. ~~M-3?~~ Built. ~~M-2?~~ Built. ~~M-4?~~ Built as logic only.
6. M-4: are the eight pieces the right ones, and should chains be allowed four steps (so it can fetch you to a thing that is not near you)?
5. M-3: should a Call ever count as a "no" to what it was doing? (It does now, mildly.)
2. ~~Should its mood carry over between sessions?~~ It fades with the time away, so a quick
   re-join keeps it and a new day starts fresh.
3. ~~Should friends see its mood?~~ Yes.
4. ~~Two numbers or three?~~ Three: security is added.

---

## ⬜ A companion that knows you and has its own mind (proposed 2026-12)

**Status: L-1, L-2, L-3, L-6, L-7, L-12, L-13 and L-14 are built, and so are A-1 to A-5 of "Being alive"
(below, after L-15); every other item is open.** The owner chooses which to take, one at a time, before any of it is
designed in detail. Liked by the owner, not yet asked for: L-9 and L-15.

**The goal:** a companion that understands you and is still its own creature. Today it
reacts well, moment to moment. What it lacks is a memory of specific moments, a model of
*you*, and wants of its own that last longer than a few seconds.

**How, in general:** no LLM at play time (it doesn't scale), and no decision trees (the
utility loop we have is already more flexible). Each item adds a small piece of state or
learning that feeds the existing loop: new facts for perception, new considerations in
`companion.json`, sometimes a new action.

### Rules every item must keep

- **It must be seen.** The Rung 2 lesson: a change in the mind only counts if the player
  can read it in the body. Each item names its visible beat. If we can't name one, we
  don't build it.
- **Never a meter, never a message.** What it knows about you is shown through behaviour,
  as with bond.
- **Never a failure.** An opinion is eagerness or reluctance. It never blocks the core,
  a secret, or an order (Mechanism #2's principle).
- **It is not a mirror.** Anything learned from the player is bounded around the birth
  temperament, like identity drift, so two companions played alike still differ.
- **Imperfect on purpose.** It guesses wrong sometimes, by bond (see "Deliberate
  imperfection" under Mechanism #1). A wrong guess must look like a guess, never like a bug.
  (Narrowed 2026-12: only guesses about the PLAYER may be wrong. It is never wrong about
  the world or in carrying out an order; see "always competent" under "One mind".)
- **Pure and tested.** New logic is pure modules in `scripts/world`, each learner on its
  own RNG stream so existing seeded tests don't move.
- **Cheap.** Counters and small tables, updated on events or a slow timer, never per
  frame. Saved inside the companion self (jsonb), capped in size.
- **Private.** What it learns about one player stays in that player's companion. Friends
  see only the behaviour that results.

### L-1 ✅ Form as feeling (built 2026-12; tune by playtest)

(Changed since by L-13: its own animal is now what it is nearly all the time, and a feeling's shape is a visit of a
minute or two. What follows is L-1 as it was built.)

**Idea:** its shape says how it feels. Before, the autonomous drift fired on a random timer
and, as bond grew, leaned toward one signature species nearest its temperament. Now the
*moment* chooses.

**Decided by the owner (2026-12-10):**

1. **When:** it shifts at a change of feeling, never within 40 s of its last shift. If
   nothing changes for a long time the slow random drift still happens.
2. **Which animal:** calm and close (you've stopped, or sat down) is a cat or rabbit;
   lively (you've just arrived, or set off after a rest) is a bird or fox; guarding (a dark
   or foggy place, or it has been apart from you) is the wolf.
3. **The signature is its resting shape:** when the feeling is neutral it goes back to its
   signature animal, more surely with bond; a clear feeling overrides it while it lasts.
4. **Worlds:** a world may add a mood, and never nudges toward the shape its secret needs.

**How it works:**

- **`FormFeeling`** (`scripts/world`, pure) turns a few plain facts (your speed, how far
  apart the pair is, whether you're sitting) into three strengths, calm, lively and
  guarding. The strongest over a threshold wins; a rival must beat it by a margin, and a
  change must last 3 s before it counts. Lively is an impulse that fades (about 35 s from an
  arrival), so a long steady walk comes back to neutral.
- **`CompanionForm.update`** takes the feeling. A clear feeling the worn animal doesn't
  answer shifts it to one that does. Neutral for 20 s, it returns to its signature with a
  chance of 20% (fresh) to 90% (fully bonded). The old 45 to 120 s drift still fires: within
  the feeling's animals while one holds, as before while neutral.
- **What always wins:** a shape you asked for (its hold, plus 40 s after), and any world
  beat that holds the shape (`postpone_drift`).
- **A world's say:** the spec's `form_mood` block. `feelings` adds to a strength
  (Underroot and Steamhollow add 0.5 to guarding, so it is a wolf while you walk and
  something small when you stop to rest). `avoid` keeps species out of a feeling's choice
  there: fox in Drifthallow, wolf in Hollowsong, bird in Loftreach and Lanternfold, rabbit
  in Thimblewick. The signature and the plain drift are untouched by it, as before.
- **Tuning:** `daemon_form.feeling` in `data/companion.json` (`enabled: false` restores the
  old clock alone). The debug readout (F3 in developer mode) shows the feeling and the
  three strengths.
- **Tests:** `test_form_feeling` (the feeling, and the form answering it).

**Not done, left for tuning after play:**

- A moment of discovery doesn't yet count as lively.
- Only Underroot and Steamhollow carry a mood. Nocthollow and the Ruin's descent could.
- Friends see the shifts (the form is already relayed), but with no new cue for *why*.

### L-2 ✅ A model of you, and L-3 ✅ Reading your intent (built together 2026-12; tune by playtest)

**Idea:** it learns what you tend to go to, where, and in what order (L-2), and reads from
your path which nearby thing you are walking to (L-3). Habit is the starting belief and the
path is the evidence, so they are one mechanism: **anticipation**.

**Decided by the owner (2026-12-10):**

1. **What it does:** it often looks at the thing you're heading for; with bond it more and
   more often trots ahead, waits there looking back, and gives a pleased hop when you
   arrive. If you go elsewhere it just comes along.
2. **What it learns:** things you examine, where you sit, where you fish, and the way out.
3. **Scope:** per world, plus general tendencies that carry to worlds it doesn't know.
4. **Low bond:** a fresh companion glances from the start; going ahead and acting on
   habits appear and grow with bond.

**How it works:**

- **Places.** A place is "<kind>:<id>": `examine:<prop id>`, `sit:<seat id>`,
  `fish:<cell>` (where you stood to cast; casts within 96 px are one spot),
  `leave:<portal id>`. Two contexts come before places without being one: `arrive` and
  `rod` (you took the rod in hand).
- **`PlayerHabits`** (`scripts/world`, pure; saved in the companion's self as `habits`).
  Per world it counts how often you go to each place and what followed what. Across all
  worlds it counts which *kind* follows which kind ("you usually sit after arriving").
  `habit()` gives each place a number 0..1. Once is not a habit; three times is. Counts
  fade 5% each time you arrive in that world, and the table is capped (16 places and 24
  sequences a world, 24 worlds), so the save stays small.
- **`IntentGuess`** (`scripts/world`, pure), run five times a second, not per frame. A
  place ahead of you gets a path fit from how squarely you're heading at it, raised by
  habit, and judged against its strongest rival. The two ends of one bench are one guess,
  and of two things in one line it picks the nearer. A strong habit is a guess before you
  move at all, and is dropped if you walk the other way.
- **`AnticipateAction`** (social band, like a check-in). Once per new guess it rolls once:
  **go ahead** with chance 0 (fresh) to 70% (fully bonded) times its confidence, else
  **glance** with chance 35% to 90%. A guess from habit alone is trusted from 0 to fully
  with bond. Going ahead: it trots on at 165 px/s, stops just short on your side, waits
  looking back, and hops when you come within 70 px. It lets go after 2.5 s of the guess
  being something else, or 8 s of waiting, and then doesn't go ahead again for 30 s (18 s
  if you came). Any order ends it. It only goes ahead to the way out when habit says so.
- **Wiring.** `CompanionView` gathers the places (points of interest, `PlayerView.seats`,
  the portals) and hands the brain only those within 700 px of you plus any it has a
  habit about; it notes sitting down and examining itself. `FishingDirector` notes the rod
  and each cast; `world_controller` notes leaving.
- **Cost.** One guess with a whole big world's 300 places measured 0.46 ms on desktop,
  which is why only nearby places are sent (typically 10 to 30).
- **Tuning:** `anticipate` in `data/companion.json` (`enabled: false` turns it off; learned
  habits are kept). The debug readout shows "thinks you're going to: ..." with its
  confidence, whether that came from your path or from habit, and what you did last.
- **Tests:** `test_anticipate` (33 checks), `smoke_anticipate` (the real world scene).

**Not done, or weaker than the idea:**

- **How long you usually stay** is not modelled. It learns that you leave after sitting
  on a certain log, not that you leave after ten minutes.
- **General tendencies rarely act alone.** They need about a dozen consistent
  observations and one clear nearest place of that kind; mostly they tip a close guess.
- **Chopping and gathering** are not learned.
- **Each home is its own world** to it (yours and each friend's), and counts toward the
  24 it remembers; the least recently visited drops out first.
- **Friends see it trot ahead** (its position is relayed), with no cue for why.

### L-4 ⬜ Reading your mood

**Idea:** it reads how you are from how you play, and answers in kind. Mechanism #1
(social referencing) already reads what you attend to; this reads your tempo.

- **What you'd see:** you rush and it runs ahead, keen. You stop and stay a while and it
  settles against you. You circle and dither and it gets playful, inviting a game. You
  come back after a long time away and the greeting is bigger.
- **How:** a few rolling measures (speed and its variance, turn rate, time still, taps
  per minute, session gap) map to two numbers, your pace and your restlessness. They feed
  mood contagion (which today reads only your speed) and become considerations.
- **Fits:** `CompanionPerception` and `CompanionSelf.update_mood`; the anti-mirroring
  guard from Mechanism #1 applies. Nothing new saved except last-seen time.
- **Open:** how far it should *counter* your mood (calm you when you rush) versus match
  it. Probably by temperament.

### L-5 ⬜ Learning what you like

**Idea:** your reactions teach it which of its own behaviours you enjoy.

- **What you'd see:** over weeks, one companion leads its player to things constantly
  because they always follow; another has learned its player likes it close and quiet.
- **How:** a bandit learner. Each autonomous action (lead, check-in, wander far, play
  invitation) keeps a small weight. A reward follows the action: you followed its lead,
  petted it soon after, shared its attention (yes); you called it back or walked away
  (a mild no). The weight scales that action's desire, clamped to a narrow band so it
  shades the temperament and never replaces it.
- **Fits:** weights saved in the self; applied as one more consideration input, so the
  rest is data. Own RNG stream for exploration.
- **Risks:** this is the item most likely to make a mirror, and the hardest to see. It
  should come after the items that create more behaviours worth learning over.
- **Open:** does a Call count as a "no"? It is also just a normal order.

### L-6 ✅ Wants of its own (built 2026-12; tune by playtest)

*(Its drives were built as A-1, under "Being alive". This is the projects.)*

**Idea:** a need that has built opens a *want*: a small project, a minute or two long, that
it asks you along on. It only ever asks.

**What you see**

- **Show.** You have stood about and its curiosity has built. It looks at you, takes a few
  steps toward somewhere, looks back, up to three times. Walk its way and it leads you
  there, at your pace, waiting with a look back if you fall behind. On arriving it is
  delighted, and the place warms in its memory (so it can become a favourite).
- **Where to.** Somewhere it likes (a warm place it remembers) or something it has noticed
  that you have never been to (a thing to examine, a seat), 160 to 620 px away. Never the
  way out.
- **Rest.** It is tired and you are still walking. It lies down where it is and watches you
  go. Stop near it and it comes over and lies down by you; walk on and it gets up and comes.
- **A no.** Not coming is never a failure. It lets out a breath (the body sinks a moment)
  and comes along. Then it asks nothing for 3 minutes, 6 after a second no, up to 10. A
  place turned down twice is not asked for again that visit.

**Rules**

- A fresh companion never asks (it roams by itself); the chance grows with bond (25% to
  85% each time it weighs one up, every 20 s while the need is high).
- A Call is a no. A pet is enjoyed and the want carries on. Any other order drops the want
  without counting against it.
- A look at something you did (a higher band) only pauses it: the want is picked back up if
  that took under 20 s, and quietly dropped if not. This is the "project" part.
- It never asks while you are sat down or have a fishing line out, nor in the first 45 s
  of a visit.

**How it is built**

- Pure `CompanionWants` (`scripts/world`, on the self as `wants`, not saved) holds every
  rule: when a want opens, which place, the ask, the way, the no and the back-off.
- `WantAction` (social band) is its body: it hands the facts in and the intent out. On
  arriving it calls `record_led_discovery`, so the place is remembered and the bond grows
  as for any find it led you to (novelty-gated).
- The brain hands it the places about, the world, a `player_busy` flag (from
  `CompanionView`) and its own RNG stream. A new `sigh` cue reaches the body.
- Tuned by `wants` in `data/companion.json` (`enabled: false` turns it off); the debug
  readout has a "wants:" line. Tests: `test_companion_wants`, `smoke_wants`.

**Not built / open**

- A want to **play** (a chase, a stick). Play still only comes out as a frisk.
- "After a long sit it wants to move" with nowhere particular to go: today it needs a place.
- Wants are not saved, so one never carries over a portal or a session.
- Tuning is a first guess: how often it asks, how long the tug lasts, the back-off.

### L-7 ✅ Remembering moments and places (built 2026-12; tune by playtest)

It remembers where things were felt, which worlds it knows, and which other companions it
has met. This is also the deferred **favourite-place memory**.

**Decided by the owner:**
- It remembers **long quiet rests**, **good pets and catches**, and **first arrivals in a
  world**. It does **not** remember where a secret was found (not chosen).
- **Sour moments too, mild and fading:** a pet it shied from, and being left far behind.
- **Other players' companions:** the server's opaque player id and a count, nothing else.
  A blocked player is never remembered, and is forgotten when you block them.
- **A favourite place shows by drifting there and settling.** It never leads you to it.

**What you see:**
- **A favourite place.** Stand or sit still with it for a couple of minutes and the spot
  becomes a place it remembers; the warmest one in a world is its favourite. Later, when
  you've stopped for a few seconds within about 320 px of it, it sometimes walks over,
  lies down and looks back at you (15% of chances when fresh, 70% fully bonded; at most
  about once every 2.5 minutes). Walk away and it gets up and comes along.
- **Small warm moments.** A pet it welcomed, a fish you landed and a find it led you to
  each warm the spot a little. A bank you keep fishing from becomes a favourite.
- **Sour spots.** Stepping into one, it sometimes stops and looks at it for a second and
  a half, then carries on. Half the sourness is gone by your next visit and all of it in
  a few; a welcomed pet there clears it at once. A sour place is never the favourite.
- **New ground and old ground.** In a world it hasn't been to, it roams 1.3 times as far
  and sets off sooner, and arriving is a lively moment for its shape (L-1). After four
  visits a world is old ground: it potters as usual and no longer changes shape just for
  arriving.
- **Other pairs.** A companion it has met three times or more: it trots over, stops a
  little short, hops, and comes back. A stranger's: it sometimes tucks in on your far
  side and watches for a few seconds. In between, nothing. Once per companion per visit.

**How it works:**
- Pure `CompanionMemory` (`scripts/world`), saved in the self as `memory`. Per world: a
  visit count and up to 8 places `[x, y, warm, sour]`; moments within 80 px are one
  place. Up to 24 worlds and 20 pairs; the weakest or oldest drop out. A full save is a
  few kilobytes at most.
- Resting: once you have stood still 20 s, the spot where the companion is gains 1 per
  60 s for as long as it is within 110 px of you. Favourite: warmest place at 1.0 or more.
- Fading happens on arrival in that world (warm x 0.92, sour x 0.5), so time away from
  the game costs nothing.
- A meeting is 6 s within 150 px of another pair's companion, counted once per visit.
- The brain recalls four times a second (never per frame) and puts plain facts in
  perception: `memory_favourite`, `memory_sour`, `memory_meet`, `world_newness`.
  `RecallAction` (social band) decides once per chance on its own pre-rolled die. Any
  order ends it.
- `CompanionView` asks `PresenceDirector.companions_near` twice a second for the other
  companions being drawn near it; `FishingDirector` notes a catch (`note_moment`).
- `familiarity` stays the habituation store.

**Tuning:** the `memory` block in `data/companion.json` (`enabled: false` lays nothing
down and shows nothing; what is already remembered is kept). The debug readout has a
"remembers:" line.

**Tests:** `test_companion_memory`, `smoke_memory`.

**Not done, or weaker than the idea:**
- Nobody has watched it in a running game. The numbers are first guesses.
- A companion saved before this has no visits recorded, so every world is new ground the
  first time back.
- The favourite spot is where the companion was standing, not where you sat. It may be
  a step or two from your seat.
- "Settles" uses the lying-down pose made for Dozewood's nap. It has no pose of its own.
- Being wary is only a look. It does not keep further off or refuse anything.
- Friends only see the result (your companion walking to a spot, lying down); nothing
  new is sent.
- Memories are not yet used by Lead, Visit or L-6. The facts are in perception for them.
- In a crowd, only companions being drawn count (the crowd budget hides far ones), and
  at most six are looked at.

### L-8 ⬜ Opinions

**Idea:** it has likes and dislikes of its own about worlds, activities and forms, and
shows them.

- **What you'd see:** it bounds through the portal to a world it loves and dawdles into
  one it doesn't. It watches your fishing float intently, or wanders off bored. It holds
  a form it likes longer than one it doesn't when asked.
- **How:** tastes are already authored per tag (`appraisal.affinities`). Give each
  companion its own offsets, seeded at birth and nudged by experience (good moments in a
  place raise its tags). Worlds and activities carry tags; the appraisal answers "how do
  I feel about this", which scales eagerness, pace and the directed-form hold.
- **Fits:** `CompanionAppraisal`, per-companion offsets saved in the self; world specs
  gain a few tags. Leans on L-7 for "good moments here".
- **Risks:** reluctance must read as character and cost the player nothing but a moment.
- **Open:** may it ever *decline* something small (a pet, a form) more than it does
  today? Mechanism #2 already allows a bond-gated "no"; this would add a taste-gated one.

### L-9 ⬜ A private language (experimental; the owner likes it)

**Idea:** the pair develops signals only they share.

- **What you'd see:** it has its own way of saying "come and see", different from every
  other companion's (a spin, two hops, a particular look). You learn it. And it learns
  yours: you always walk a small circle before you sit, and one day it sits first.
- **How:** two halves. *Its signals:* a handful of meanings (come see, I'm tired, play,
  I like this), each assigned at birth a short phrase built from existing body cues
  (perk, hop, look, spin), seeded per companion. *Your signals:* watch for short movement
  or tap patterns that reliably precede one of your activities (L-2's table, with
  patterns as extra states) and act on them once confident.
- **Fits:** the brain's `reactions` cues; L-2. Phrases come from the birth seed, so
  nothing extra is saved for its half.
- **Or it could learn which to use:** try out a few signals, and keep the ones you answer.
- **Risks:** the most likely to be invisible or confusing. It needs L-2 and L-6 first,
  since without wants it has nothing to say.

### L-10 ⬜ A life while you're away (experimental)

**Idea:** it lives on the server, so it can have been somewhere while you were gone.

- **What you'd see:** you arrive and it is not at the landing but at its favourite spot,
  and runs to you. At home there is something small it brought back. Its Dozewood dreams
  are of places from its own memory. After a long absence it is clingy for a while.
- **How:** nothing is simulated. What it "did" is a pure function of the time away, its
  temperament and its memory (L-7), worked out once at login, like the tide and the
  dream almanac. Anything it brings is granted by the server, once a day at most.
- **Fits:** a pure module with an Elixir twin if it grants anything; L-7 for where it
  goes. Friends visiting your home while you're away already see it napping there.
- **Risks:** must never read as a punishment for not logging in. Warm, never needy.
- **Open:** is a small daily find acceptable, or is that too close to a login reward?

### L-11 ⬜ Behaviour written offline (experimental)

**Idea:** use an LLM at authoring time only, to write far more behaviour data than we
would by hand: reaction tables per tag and mood, per-world notes on what a companion
would care about, phrase sets for L-9, taste profiles for L-8.

- **What you'd see:** breadth. It reacts to a windmill differently from a kettle, in
  every world, without each being hand-written.
- **How:** a tools script generates JSON, a person reviews it, it is committed like the
  pixel art. The running game never calls a model.
- **Fits:** `gates-of-elyra/tools/`; outputs to `data/`. No runtime or server change.
- **Risks:** generic or off-tone content; review is the real cost. It multiplies the
  other items and gives nothing without them.

### L-12 ✅ Ways of its own (built 2026-12; tune by playtest)

**The idea, and the owner's go-ahead:** small habits that this companion has and yours alone. A test with
made-up players had shown that two companions played alike could be told apart no better than by a coin toss:
it learned about you, but had no character of its own to know it by. ("Yes, let's start with ways of its own.")

**What you see:**
- **Five it was born with, one of each kind:**
  - how it walks with you (at your left hand, a few steps in front glancing back, weaving behind you);
  - how it lies down (turns round twice first, across your feet, its back to you keeping watch);
  - what it does as you stop or set off (once round you, a last sniff at where you stood);
  - something growing or living that it can't pass (smells flowers, runs round trees, starts back from water);
  - something made (says hello to lamps, reads every sign, looks through every doorway).
- **A few more it picks up**, at about 1, 4, 10, 20 and 40 hours together, each from whatever the two of you have
  done most of since the last. Fish a lot and it takes to lying down when you cast. Sit a lot and it walks once
  round you before it settles.
- **The same each time, and nearly every time its moment comes.** The first two times, a habit ends with a look at
  you, to see that you saw. As a session goes on its moments come a little less often, so you don't tire of one.
- **Sit down and it lies down its own way** beside you, once it has come. (Up on a chair or a table it doesn't.)
- **How it walks shows once it walks close with you**, so a fresh companion's is something you find out later.

**Rules it keeps:**
- It never starts over anything else: a want, a chain of its own, a rest, an order, a line you have out. Any order
  ends it at once, and it lets go when you walk off, or hurry.
- It changes what it does with its own time, never whether it does what you ask.
- Nothing tells you. The debug readout (Developer mode) lists its habits in plain words, for us.

**How it works:**
- **The list is `data/ways.json`**: 77 habits in five lists. Each is a sentence ("says hello to lamps") and a few
  plain steps (go to, look at, circle, hop, wait, start back, lie down). A new one needs no code.
- **`CompanionWays`** (`scripts/world`, pure, on the self as `ways`, saved) holds every rule. **`WayRunner`** plays the
  steps from wherever the pair really is; every step ends by itself. **`WayThings`** knows what stands about in a
  world by kind (lamp, seat, sign, doorway, tree, stone, water...), worked out once from its spec.
- **Which five** comes from the temperament it was born with, picked once per list and saved. A companion from
  before there were any finds the ones it would always have had, the first time it is loaded.
- **Who plays them:** `WayAction` (social band) for moments and things; `RestAction` for lying down; `ComeAction` for a
  habit about being called, or about you sitting down; the brain itself for how it walks, which moves the place it
  follows to. That place is kept exactly (`GaitRough` leaves it alone), or it would swing wide at every turn.
- `SeatDirector` lets it finish, then holds it at rest as before.
- **Cost:** about 15 microseconds a frame on a desktop, some 7% of its mind's work. The debug readout's facts are now
  gathered only when someone is looking, which saves about as much.

**Measured** (made-up players, the real mind, no screen):

| | before | with its habits |
|---|---|---|
| Two companions told apart from outside after 4 to 5 minutes, bonded, a player who walks about | 52% | 98% |
| The same, a player who stays put | 39% | 88% |
| The same, less bonded (0.3), a player who walks about | 55% | 78% |
| Within 120 px of you, bonded: walks about / stays put / ranges far | 82 / 92 / 72% | 83 / 93 / 74% |
| Changes of what it's doing, a minute, bonded | 22.1 / 14.5 / 21.7 | 24.3 / 15.0 / 23.3 |

50% is a coin toss. In about 18 minutes with a bonded companion you see three or four of its five habits at least
three times each.

**Tuning:** the `ways` block in `data/companion.json` (`enabled: false` is exactly as before).
**Tests:** `test_companion_ways`, `smoke_ways`. Look with `tests/film_companion.gd -- ... ways=light_hello`.

**Not done, or weaker than the idea:**
- **No poses of their own.** A sniff is standing beside the thing with its nose to it. They will read better as the
  rig gets poses.
- **How it lies down shows least** to a player who never sits or stops for long.
- Friends see them (your companion really moves that way), but their companions don't pick them up yet.
- Nothing in the game says which habits it has. A page about your companion in the journal would be one place.

### L-13 ✅ Its own animal (built 2026-12; tune by playtest)

**Why:** "I've played a lot and don't know which animal my own companion prefers, so that is not coming across well
in the game." (The owner, 2026-12-22.) It couldn't have come across. A companion arrived in every world as a random
animal in a random coat, wore its favourite between 1% and 44% of the time depending on how you play, and changed up to
70 times an hour. And its favourite moved: it followed how you play, so nearly every grown companion ended up a rabbit
or a cat.

**What you see:**
- **It is one animal, in one coat**, from the moment it appears. The first meeting ends with it as that animal, and
  says so.
- **Over many hours that leans toward how you play** (below). When it has become another animal it shows you: it trots
  right up to you, looks up, runs through its shapes and comes to rest as what it is now, and one line says which and
  why ("Your companion has grown into a cat. You know how to sit still, and now so does it.").
- **Every other shape is a visit.** A feeling (L-1) still takes it into another shape, but only as the feeling begins,
  only once it has been itself for a while, and only for a minute or two. In the hours before it becomes another animal,
  its visits lean to that one.
- **Tap its picture:** its own animal comes first in the row of shapes, with a small heart, and every shape is shown in
  the coat this companion has as it.
- A shape you ask for is held as before; then it goes back to its own.
- **One you had before all this** shows you which it is, the same way, the first time you stand still with it a while.

**Decided by the owner (2026-12-22):** it should not be fixed for life. "It should lean towards how you play, but should
be long term playing style, not how I'm acting from moment to moment." Short visits are right. A secret that is easier
with that animal is fine.

**Which animal.** It is born as one, by which way its temperament leans, all five about as likely. Then pure `PlayStyle`
(`scripts/world`, on the self as `style`, saved) keeps five averages over many hours of play, and each animal goes with
one of them:

| How you play | Animal |
|---|---|
| Stood still, or sat down | cat |
| Round the same ground | rabbit |
| Always on new ground | bird |
| Looks into things | fox |
| Pets it, calls it, goes along with it; is near other people | wolf |

- **It's how you differ from most people that counts.** Everyone stands still most of the time; measured any other way
  nearly every companion would be a cat again. The middle player is a guess, from 200 made-up ones (`usual`, `spread`).
- **It is slow.** An hour of play counts half as much 20 hours of play later. Nothing changes in the first 8 hours. After
  that another animal has to have fitted clearly better for 5 hours, in which you were still playing that way, and then
  at least 12 hours go by before the next.
- **Asking for the same shape, day after day, counts a little** toward its being that.
- **A game left open counts for nothing** (3 minutes with no sign of you), nor does tapping away at one thing.
- **Someone who plays like most people keeps the animal they found.** About half do.

| Made-up players | |
|---|---|
| Five clear ways of playing, 20 of each, 40 hours | 95 of 100 have the animal that goes with it; none changed more than once |
| One like most people, 20 of them, 40 hours | none changed |
| 200 of every kind, 25 hours | cat 54, fox 40, rabbit 39, wolf 38, bird 29; about half are what they were born as |
| Five hours of playing some other way, then back | a clear way of playing: 0 of 60 changed; no way in particular: 5 of 60 |
| Playing another way from then on (after 30 hours) | it changes 5 to 42 hours of play later, sooner the clearer the new way is; 7 of 72 hadn't after 45 |

**How often it is itself** (made-up players, bonded):

| | before: its own animal, changes an hour | now |
|---|---|---|
| stays put | 44%, 51 | 91%, 8 |
| walks about | 13%, 63 | 91%, 9 |
| ranges far | 28%, 60 | 92%, 9 |

A fresh companion is itself 60 to 75% of the time.

**What it changes in older decisions:** F-1 leaned the signature toward how you play, minute by minute; now it is born,
and leans over many hours. L-1's "a clear feeling overrides it while it lasts" is now "as it begins, for a minute or
two". A world's `form_mood.avoid` still keeps the shape its secret needs out of a feeling's choice, but a companion whose
own animal IS that shape arrives as it.

**How it works:** `CompanionForm.set_own` / `set_lean` / `_come_home`; `CompanionSelf.find_own`, `next_own`, `be_own`
(saved as `own`); `CompanionView._be_its_own_animal`, `_update_own_animal` (asks every 5 s, then waits for a moment
you'd see: you standing near, nothing over the world, nothing on its mind) and `_step_becoming`. An order comes first:
before it has begun, it leaves it for another time; after that it is what it was going to be at once.
**Tuning:** `daemon_form.own` (`enabled: false` restores the older rules) and `play_style` (`enabled: false`: it stays
what it was born as) in `data/companion.json`. The debug readout has two lines on how you play and what that leans to.
**Tests:** `test_own_animal`, `test_play_style`, `smoke_own_animal`; look with
`tests/film_companion.gd -- vale fox <dir> -1150,420 become=cat w1.2,become6,w1`.

**Not done, or weaker than the idea:**
- **The middle player is made up.** Once a fair number of people have played, take `usual` and `spread` from their saved
  `style`, or one animal will come up more than the others.
- For an older companion, how you've played is worked out from the little it remembers (hours, distance walked, things
  looked into, pets, worlds seen), so its first animal is a rougher guess.

### L-14 ✅ It tries things on you (built 2026-12; tune by playtest)

**The idea, and the owner's go-ahead:** it does small cheeky things to see what you do, and keeps whatever gets a
reaction. So what the two of you end up playing is yours, and nobody chose it. ("Build 'it tries things on you' next.")

**What you see:** twelve tricks so far, each a few seconds long.

| You are | It | You join in by |
|---|---|---|
| standing about | hides behind a tree, and peeps out now and then | going to look for it, or a Call |
| | bows, dashes off and looks back | running after it |
| | chases its own tail, then looks to see if you saw | going over to it |
| | pounces at your feet and jumps back | going to it |
| | creeps up behind you, and freezes if you turn round | turning to it, or going to it |
| | keeps behind your back as you turn | turning about to look for it |
| | comes right up and stares at you, and bounces when that does nothing | a pet |
| | goes behind a tree and comes out as another animal, as if it didn't know you | going up to it |
| | slips in among the wandering animals as one of them | going up to it |
| walking along | runs ahead, hides, and leaps out as you pass | stopping |
| | sits down in your path, looking up at you | stopping |
| walking up to it | skips back just as you reach it, then lets you have it | catching it |

- **Join in and it's delighted**, and does it again. The first time you like one, it does it twice more straight away.
- **What you like, it does more of:** about seven times in ten it picks one you've joined in with before, though not the
  same one twice in a quarter of an hour. What never gets anywhere it drops for a couple of hours, then for longer.
- **One you've liked twice is the two of you's own game**, and one of the first things it does in a world you come to.
- **How often:** the first about a minute after you arrive, then one every three or four minutes; every two or three
  once you've joined in; up to ten minutes apart if you don't.
- **It has to trust you first.** A brand-new companion does none. The gentle ones begin at a bond of 0.1, the cheekiest
  (nose to nose, in your path, another animal) at 0.35 to 0.4.
- **A pet is always a yes**, and while it's playing it can be petted from further off: it runs in for it.

**What counts as enjoying it** (the question this item left open). It goes by what you do from the moment it begins to
a few seconds after:
- **Yes:** going most of the way to it and stopping there; stopping for it, right in front of it; turning about on the
  spot; catching it; calling it out of hiding; a pet.
- **No:** walking off, or on past it; calling it away from one of the in-your-face ones.
- **Nothing at all:** it wasn't noticed, or wasn't funny. That counts against it a little less than a no.
- **Doesn't count:** you weren't there (no sign of you for a minute), or you asked it for something else.

It has to be sure of a yes. People stop and turn for reasons of their own, and the first version took nearly two in
three of those for a yes.

**Rules it keeps:**
- **Never in the way.** Any order ends it at once, and it hops aside rather than be walked into. It never starts one
  while you're in a hurry, sitting, fishing or have something open, or while it's in the middle of anything else.
- **Nothing tells you, and ignoring it is never a failure:** it looks at you a moment and carries on.
- **It's never silly about the world.** It hides only behind a tree that really hides it, that hasn't been felled and
  that it can get to. It stands with its nose to the trunk, so that no tail sticks out.
- **Nothing gives it away while it's hidden.** The tree's crown stays solid, no hearts or marks show, and a lamp
  catching its eye doesn't draw it out. It points nothing out for a world until it's done (a "!" would show over the tree).
  While it's pretending to be another animal, its portrait still shows its own.
- Friends see all of it, the disguise too.

**How it works:**
- **The list is `data/tries.json`.** Each is a sentence ("hides behind a tree, to see whether you'll look for it"), what
  you must be doing, what counts as a yes, and a few steps. A new one made of these steps needs no code.
- **`CompanionTries`** (`scripts/world`, pure, on the self as `tries`, saved) holds every rule: when, which, what you did
  and what it makes of it (one running guess per trick, which moves most in the first few tries). **`TryRunner`** plays
  the steps: L-12's `WayRunner`, and a few more that watch what you do (hide, tease, block, stalk, pretend).
- **`HidingPlaces`** knows where it can't be seen, from `data/cover.json`: how far behind each kind of tree it has to
  stand, and how far to lean out for its face to show. `tools/gen_cover.py` measures that from the tree pictures; **run
  it again when a world's trees change, or for a new world.**
- **`TryAction`** (social band) gives it the body; `CompanionBrain._update_tries` gathers what it goes by. The disguise
  is `CompanionForm.pretend`.
- **Cost:** about 6 microseconds a frame on a desktop, some 3% of its mind's work. Looking for a tree takes under a tenth
  of a millisecond, a few times a minute at most.

**Measured** (made-up players, the real mind, no screen; 40 hours in all, fully bonded):

| A player who... | joins in with the ones they like | joins in one time in three | never joins in |
|---|---|---|---|
| Tricks an hour, going again included: walks about / stays put | 21 to 25 / 13 to 15 | 17 / 9 | 13 / 5 |
| Of its time spent in one | 2 to 3% | 2 to 3% | 1 to 2% |

- Joining in was read as joining in 96% of the time (of 270), and not joining in was taken for it 13% (of 295).
- After an hour, 18 of the 19 that had a game of their own had one that player likes. For someone who likes being run
  from and hidden from, those were 41% of its tricks in the first quarter of an hour and 84% in the last.
- Hidden, 1 to 2% of it shows (all five animals, every tree it uses in every world; the worst of them 13 to 18%).
- With and without the tricks, for a player who never answers: within 120 px of you, bonded, 83 against 83% (walks
  about), 93 against 90% (stays put), 75 against 78% (ranges far); changes of what it's doing, a minute, 25 against 24,
  15 against 15 and 25 against 25. Neither has moved by more than chance.

**Tuning:** the `tries` block in `data/companion.json` (`enabled: false` has it do none of them).
**Tests:** `test_companion_tries`, `smoke_tries`. **To look:** Developer mode's menu has "Try a trick on me (dev)", which
plays the next in the list and says what it waits for; or film one with
`tests/film_companion.gd -- vale fox <dir> -660,960 try=in_the_way skip3,w1,r1.8,try,r2.3,w3.5`.

**Not done, or weaker than the idea:**
- **It can only guess that you enjoyed it.** It sees you walk, stop, turn, call and pet. It can't see you smile.
- **Nowhere to hide in five worlds:** the Bazaar, the Maze, Lingerlong, Glyphfall and Farmeadow have no tree that would
  do (or you're among them). The tricks that need one stay out of those; the rest don't.
- **Playing together doesn't grow the bond** by itself, though it lifts its mood and warms the place in its memory.
- A favourite doesn't become a habit (L-12) yet, and friends' companions don't join in.
- They all crouch for a bow. (Drawn live, the fox bows with its whole body; that's off for now.)

### L-15 ⬜ Games it makes up (experimental; the owner likes it)

**Idea:** a small game with a rule, that it starts and you work out.

- **What you'd see:** it creeps up only while you're looking the other way, and freezes when you turn round. It runs to
  a tree, waits, and runs back when you get there.
- **How:** a few rules it can pick from and combine (when it may move, where home is, what ends it), a watch on whether
  you're playing along, and an ending it is happy with either way. The ones you play again it remembers.
  L-14 has the parts: its steps that watch you, and how it reads what you do. (Creeping up is one of its tricks now, once
  through and with no rule.)
- **Rules:** no score and no failing. Walking off is an answer, and it takes it well.
- **Open:** how it lets you know a game has begun without telling you.

### Being alive (added 2026-12, owner's direction)

**The worry, raised by the owner after L-7:** the L items make the companion more
*autonomous* but not necessarily more *lifelike*. Each one is the same shape: a rule
notices a condition, rolls a die and plays one distinct beat. Between beats it is still
just following or pottering. A creature reads as alive from the continuous things
underneath its decisions, so those come before most of the remaining L items:

- It never fully stops (small acts: sniffing, scratching, stretching, lying down).
- Its attention is always somewhere.
- Its state leaks into *how* it moves, not only what it does.
- It has rhythms over a session, so minute 40 isn't minute 2.
- It changes its mind: hesitates, gives up halfway, gets distracted and resumes.
- It is imperfect in how it moves: curved paths, uneven pace, inexact stopping points.

Five items. A-1 and A-2 are built; the rest are open.

#### A-1 ✅ Needs that build and are spent (built 2026-12; tune by playtest)

This is the core of L-6's drives, pulled forward. L-6 keeps the *projects* (wanting to go
somewhere and asking you along).

**What you see:**
- **Energy.** It runs down while the companion is up and about (roughly eight to ten
  minutes of walking together) and comes back standing still, much faster lying down. A
  tired companion ambles (down to 0.8 of its walking pace; it still runs to keep up),
  roams less far, and pauses longer.
- **Lying down.** Stand still and it comes over and lies down by you: within about 8 s
  when tired, only after about 90 s when fresh. It is up the moment you move or call,
  and gets up by itself once rested. Lying there warms the spot (L-7).
- **Curiosity.** It builds while nothing is going on, faster on new ground, and is spent
  by roaming and looking into things. Built up, it sets off sooner, goes further and
  looks about more; spent, it stays by you longer.
- **Closeness.** It builds while it is apart from you, more the deeper the bond, and
  eases beside you. Having missed you, it keeps up to 30% nearer for a while.
- **Play.** It builds over a few minutes while it is fresh and in decent spirits. When
  it is full, it tears once round you in a loop with a hop at each end (a **frisk**),
  and is itself again. Never when tired.

**How it works:** pure `CompanionNeeds` (`scripts/world`), held on the self as `needs`
and **not saved** (it is how it feels today). Every scale is exactly 1 at the starting
values, so a session begins as before and drifts. The brain updates the needs each frame
from plain facts, scales the comfortable distance and the pace (never under an order);
`WanderAction` reads the range and pause scales; `RestAction` and `FriskAction`
(autonomous band) are the two new beats. The view lies the body down for `at_rest`.

#### A-2 ✅ Always-on attention (built 2026-12; tune by playtest)

**What you see:** while it follows, potters, stands or lies about, its eyes go every
second or few to whatever nearby is most worth a look, hold a moment and come away:
someone walking past, another companion, one of the world's creatures, a thing coming
into view. A curious companion looks about more, a tired one less. Something striking
(a person arriving close by) also pricks its ears.

**How it works:** pure `CompanionGaze`. A few times a second the brain hands it what is
within 260 px (other players and their companions from `PresenceDirector.companions_near`,
creatures from `AmbientPalDirector.creatures_near`, the world's places). Worth = kind x
nearness x movement x "only just turned up" x "not looked at lately", with a little
noise. The brain lets it move the eyes only during follow, wander, idle and rest: a beat
that needs its eyes keeps them.

**Tuning (A-1 and A-2):** the `alive` block in `data/companion.json` (`enabled: false`
turns all of it off). The debug readout has a "feels:" line with the four needs and
what its eyes are on. **Tests:** `test_companion_alive`.

**Not done, or weaker than the idea:**
- Nobody has watched it in a running game. Every number is a first guess.
- An animal's sprite faces the way it walks, so the wandering gaze only shows while it
  is standing or lying (or in the classic rig's eyes). Turning its head while walking
  needs art (A-3). *(Drawn live from its 3D model, it does: see A-3.)*
- Lying down reused the pose made for Dozewood's nap. *(It has its own now: A-3.)*
- A frisk is the only outlet for play.
- Needs are not saved: every session starts fresh, and a portal hop only tops energy up
  a little.
- Friends see the results (lying down, the frisk) because they see where the companion
  is, but not its gaze: where it looks is already sent, at the usual rate.
- The needs don't yet feed its shape (L-1) or its mood.

**Finer choices, open for review:** eight to ten minutes to tire; 8 s / 90 s before lying
down; the frisk at all, and its size (1.25 turns, 50 to 110 px); 30% nearer after being
apart; that needs are not saved.

#### A-3 ✅ How it holds itself, and small idle acts (built 2026-12-24)

What it does when it isn't going anywhere, in new pictures for all five animals (seven poses each, baked from
their 3D models; `docs/3d-character-rigs-plan.md`, "Adding a pose later"):

- **It sits** once it has stood about for 2.5 to 5 s, if it means to stay. It turns round only for something it
  goes on looking at.
- **It lies down to rest**, by way of sitting. This replaces the squashed, dimmed standing picture. On a chair or a
  table it sits; under one it lies.
- **It curls up when it's asleep**: napping in Dozewood, and against your side while you read, knit or watch the
  night in your nook.
- **Now and then:** a stretch on getting up from a rest of 14 s or more; a sniff at whatever it has come to look at;
  and every 30 to 80 s of standing about, scratching its ear (if it's sitting) or a shake. A tired one does those
  half as often.
- **The bow** (come and play) is the front-down stretch, done quickly, instead of a crouch.

**The rule:** a pose is only ever a picture. It never moves or delays the companion: the moment it sets off, points,
listens, or is asked anything, it is on its feet. Going up to it, petting it and its walk to your side are unchanged.

**Friends see it:** which pose it's in goes with where it is (`cp` in the `state` packet, one small number, sent only
while it isn't on its feet), so there's no new message.

**How it's built:** pure `RestPose` (`scripts/world`) decides from plain facts; `CompanionView._hold` gives it them;
`PalView.posed` finds the sheet and `PalSprite.draw` shows it. Tuned by `rest_pose` in `data/companion.json`
(`enabled: false`: it stands and sinks a little, as before). Tests: `test_rest_pose`, `smoke_rest_pose`; look with
`tests/film_companion.gd -- <world> <animal> <out> <x,y> only=sheet on=it w9,rest16,up,w5`.

**Not done:**

- **A yawn**: the models have no jaw.
- **The lit Ruin** draws its companions from sheets of its own, which have no such poses: it still sinks a little there.
- **Shadows on Lanternfold's screen** always show it standing, since the puzzle is read by its shape.
- Its head doesn't turn by itself, and its ears and tail don't show its mood: only drawing it live does that (off for
  now: `docs/3d-character-rigs-plan.md`, "Drawn live").
- The place doesn't choose the act yet (a shake after wading, say).

**Finer choices, open for review:** all the times above; that a bird and a rabbit do the same things as the others;
that it scratches about twice as often as it shakes.

#### A-4 ✅ Steadier, and a look before it goes (built 2026-12)

**What the owner asked for.** The item was proposed as "changing its mind": hesitation, giving
up halfway, getting distracted. The owner's answer was that it already seems distracted,
because its actions switch so often. So this was built the other way round: **it holds a
choice longer**, and the only thing kept from the proposal is a short look before a
deliberate beat. Giving up halfway and getting distracted were **not built**.

**What it does** (the `steady` block in `data/companion.json`; `enabled: false` restores the
old behaviour):

- **A choice just made is held.** For its first 2.5 s (`min_dwell`) the running action cannot
  be outbid by another in the same band (`CompanionArbiter`). A higher band (an order, a
  startle) still breaks in at once, and it lets go at once if it stops wanting it. Standing
  idle is exempt, so it never stands rooted while you walk off.
- **It keeps pace while you walk.** Before, Follow stopped bidding the moment it caught up, so
  a walk was follow, stand, follow, stand. Now Follow keeps a bid while you are moving
  (`keep_pace`, scaled by bond), so it stays in "follow" for the whole walk.
- **It roams less while you walk, and never straight after a roam.** The pause between roams
  runs at a tenth of its speed for a fully bonded companion while you are walking
  (`walking_roam_rate`), does not run at all while it is still on its way back to you, and is
  up to 4 times longer with bond (`bonded_pause`; these two were 0.25 and 2.5 before the closeness tuning below).
- **A look before it goes.** Before walking to its favourite place or over to a companion it
  knows, it stands about 0.7 s (`look_first`), looking at the place and then at you
  (`RecallAction`). **Not** before going ahead of you (L-3): there the pause cost it the head
  start, so it arrived after you and the beat was lost. Open for review.

**Measured** (six seeds, ten simulated minutes each, you walking 20 s and standing 20 s):

| Bond | Switches a minute, before | after | Roams a minute, before | after |
|---|---|---|---|---|
| 0.3 | 3.5 | 4.8 | 1.6 | 1.8 |
| 0.7 | 7.9 | 6.0 | 3.3 | 2.0 |
| 1.0 | 11.7 | 9.0 | 5.0 | 3.0 |

So a fully bonded companion roams off 40% less often. A fresh one is about the same (the
changes scale with bond; a fresh companion was already slow to switch). Each roam is still
three switches (off, back, stand), which is why the switch count falls less than the roams.

**Closeness (tuned 2026-12, owner's decision).** The measurement showed that even fully
bonded it was within 120 px of you only about 30% of the time. The owner: "a bonded companion
should stick closer to the player most of the time"; ranging far is what a *fresh* one looks
like. A bonded companion's independence shows in what it does (looking, going ahead, its
favourite place, a short potter and back), not in how far it goes. Three things kept it away,
and each was changed:

- **It trailed you when you walked.** Follow walked at 64 px/s until it was 160 px behind, then
  sprinted, so beside a walking player (118 px/s) it sat 120 to 170 px back, yo-yoing. This was
  most of the distance. With bond it now **matches your pace**
  (`CompanionActions.follow_speed`: your speed, plus a little for each px it is behind its
  place, up to `steady.catch_up_speed` 170).
- **Its potters went too far.** `wander_min_radius` 300 -> 150, so a fully bonded potter stays
  on screen.
- **It was slow to drift back.** The comfort bubble past its follow distance was 220 px at every
  bond; it now shrinks to 90 with bond (`follow_deadzone_bonded`,
  `CompanionActions.comfort_bubble`).

Being nearer made the pause between potters run down faster, so `bonded_pause` went 2.5 -> 4
and `walking_roam_rate` 0.25 -> 0.1 to keep A-4's steadiness.

| Fully bonded | Before A-4 | After A-4 | After closeness |
|---|---|---|---|
| Within 120 px of you | 18% | 31% | 87% |
| Off screen | | 29% | 4% |
| Switches a minute | 11.7 | 9.2 | 9.2 |
| Potters a minute | 5.0 | 3.0 | 2.6 |

A fresh companion is unchanged (within 120 px 2 to 3% of the time).

**Open: the middle of the bond.** This only tuned the bonded end. Closeness still arrives late
and all at once: at bond 0.85 it is within 120 px about 11% of the time and off screen 28%; at
0.7, off screen about 60%; at 0.5, over 80%. That is the older follow-distance curve
(`follow_near_low` 1200 shrinking to `follow_near` 44, and the roam range 2400 shrinking to
150), not anything built here. Whether a half-bonded companion should already be mostly on
screen is the owner's call.

**Tests:** `test_companion_steady` (the hold and its exceptions, keeping pace, fewer roams,
the look, staying close, matching your pace).

#### A-5 ✅ Rougher movement (built 2026-12)

It used to walk like a cursor: a ruler-straight line at an exact speed, starting the instant
you did. Pure `GaitRough` (`scripts/world`) now sits at the body's one steering point
(`CompanionView._apply_movement`) and changes how it gets somewhere, never where:

- **A beat late.** After standing a while it sets off 0.08 to 0.3 s after it decides to, a
  different beat each time, longer when tired. Only when following or roaming.
- **Uneven pace.** Its speed drifts by up to 9% either way over a few seconds (less when
  running).
- **A shallow curve.** It leans a little to one side and back, and turns at a limited rate
  instead of snapping round. Both fade out over the last 60 px, so it always arrives on the
  spot.
- **It eases in** over the last 36 px instead of stopping dead.

**What it leaves alone:** anything under an order (come, a pet, go look, a lead, a guide), and
any stretch where it is routing round a wall, are walked exactly as before, so no puzzle or
route can be broken by it. Other players' companions on your screen are unchanged (they
already follow the positions sent). The seed is the companion's own, so each walks its own
way. Cost: a few sines per frame for your own companion only.

Tuned by the `gait` block in `data/companion.json` (`enabled: false` restores the straight
line). **Tests:** `test_companion_steady` (forty walks all arrive, by a road at most a little
longer; pace within bounds; orders and routes exact; the late start).

**Not done:** stopping a little short or long of where it meant to (it would shift where it
stands relative to seats and marks). Neither item has been seen in a running game by anyone
but the tests: the numbers are first guesses to be felt.

### Suggested order

1. **L-1 Form as feeling.** ✅ Built. Smallest change, most visible, no new saved state.
2. **L-2 and L-3 together.** ✅ Built. Habit plus heading is what most reads as "it knows me".
3. **L-7 Memory.** ✅ Built. Favourite places; feeds L-6, L-8 and L-10.
4. **Being alive: A-1 to A-5.** ✅ Built.
5. **L-6 Wants** ✅ Built (show and rest; a play want is not).
6. **L-13 Its own animal** and **L-12 Ways of its own.** ✅ Built.
7. **L-14 It tries things on you.** ✅ Built. Then **L-9 and L-15**, the other two experiments the owner likes. L-9 needs
   something to say, which wants (L-6) now give it. L-15 can use L-14's steps and its reading of whether you're playing.
8. **L-4, L-8**, then **L-5**.

Each is a playtest: build one, go and feel it, then choose the next.

### Questions for the owner

1. ~~Which item first?~~ L-1, L-2, L-3 and L-7 are built. A-1 to A-5, L-6 and L-12 to L-14 are built too.
   Which next?
2. Is in-character reluctance welcome beyond what Mechanism #2 allows today (L-8)?
3. ~~May it remember sour moments as well as good ones (L-7)?~~ Yes: mild and fading.
4. Is a small find from its time away acceptable, or too like a login reward (L-10)?
5. ~~Is it acceptable for it to remember other players' companions by opaque id (L-7)?~~ Yes: id and a count.
6. ~~Should a deeply bonded companion stay nearer?~~ Yes: tuned (A-4, "Closeness").
7. ~~Should closeness arrive earlier in the bond?~~ No: the owner likes it as a curve (played 2026-12, "feels more alive").
8. ~~L-12: are five habits at birth the right number?~~ Yes. Is there any in the list you'd take out or add?
9. ~~L-13: one animal for good?~~ No: it leans toward how you play, over the long run (built).
10. ~~L-13: a companion whose own animal is the shape a world's secret needs arrives as it. Fine?~~ Yes.
11. L-14: is this what "enjoying it" should mean? Is there a trick you'd drop, or one you'd add? Are they too often, or
    too seldom?
12. L-14: should playing together grow the bond?

---

## ✅ Appraisal model + tag vocabulary (locked small)

The architecture the spec wants: the **world** describes things with NEUTRAL tags; the
**companion** decides how it feels. Authors tag a prop `shiny`/`water`/`made` without
knowing any companion's psychology — the danger-era version (a `predator` tag + a timid
companion → fear) is the same shape, just scarier inputs.

**Built (small):**
- **Schema:** `tags: [String]` on each interactable in `world.json` (neutral descriptors).
- **Pure appraisal:** `CompanionAppraisal.appeal(tags, cfg, curiosity)` → 0..1, from
  data-driven per-tag **affinities** (the creature's tastes, in `companion.json`
  `"appraisal"`) modulated by curiosity. Unknown/absent tags read neutral. Computed once in
  `perception` (as `interaction_appeal`) so consumers share it.
- **Two felt wirings:** the **mood** discovery spike on examine scales by appeal (lights up
  for a loved find, barely stirs for a plain one — composes as `novelty × appeal`); and
  `InvestigateAction` **lingers longer** admiring liked things. On the debug overlay as
  "last appeal".
- Tested: `TestCompanionAppraisal` + a delight-scaling test in `TestCompanionSelf`.

**Deferred (noted, not needed to lock the schema):**
- **Per-companion taste individuality** — tastes are species-shared for now (only curiosity
  varies appeal per companion). Born-jittered + persisted affinities (like birth traits) are
  a small fast-follow for "my companion loves crystals, yours loves water."
- **Appraisal-biased wandering** — being drawn to *roam toward* high-appeal props needs POI
  tags threaded through perception (a bigger perception change); examine-time appraisal only
  for now.
- **Affinity drift** — coming to love what you engage with together.

---

## ✅ Salience interruption — graded commitment inertia

The spec asked to refine fixed-band preemption toward a continuous salience *score*. The
load-bearing idea turned out to be **commitment inertia**, not "make priority continuous":
a continuous score that's still a function of the same signals would just re-cross and
dither (this is what the wander↔follow limit cycle was — `commit_bonus`, a temporal
id-hysteresis, couldn't damp a feedback loop where the decision drives the deciding signal).

**Resolution.** The arbiter's two ad-hoc within-band mechanisms — the fixed `commit_bonus`
and the binary `interruptible()` flag — are unified into one continuous quantity,
`CompanionAction.commitment(cfg)`: the desire-units resistance the running action adds to
its own desire. A same-band rival must clear `desire + commitment` to take over. Default is
the small universal nudge (`commit_bonus`); a committed beat (a roam underway, a visit, a
look) returns `commit_bonus + committed_inertia`, a value deliberately larger than any
same-band rival's plausible desire — so a committed beat is released only by its **own
state** (e.g. a roam giving up its target → bids 0 → ineligible), never by a desire
crossover, which is what stops the cycle from re-forming at a higher threshold. Preemption
*within* a band is now one smooth comparison; the binary flag is gone.

**Bands stay as structure.** Band is still compared before desire, so a higher band always
preempts — commitment is within-band only. Grading preemption *across* bands (a mild vs a
sudden threat) is a **danger-era** concern, deferred: in the cozy slice the cross-band beats
are the sacred "it noticed me" moments (a look, a check-in), which *should* hard-preempt.
`commitment()` is also the natural seam where a future graded danger salience generalizes.

---

## ⚠️ Flagged issues in current code

- **Bond is grindable.** `CompanionSelf._grow_bond` grew bond from raw presence
  (`grow_per_sec`), proximity time, and a flat per-interaction bump — all farmable by
  standing still or poking one prop.
  → **✅ Resolved in code.** Raw presence dropped; per-examine bump is now
  **novelty-weighted** via a persistent per-prop `familiarity` map (geometric decay to
  ~0, never fades); proximity kept only as a slow trickle. Stable prop ids now flow
  world → view → perception → self. Tests cover idle-presence-flat, per-prop habituation,
  and round-trip. **Still deferred** (need their prerequisites): new-area discovery
  (needs area ids) and shared-attention (needs Mechanism #1). Reaction-strength scaling by
  novelty also deferred to a later increment.

---

## Notes / conventions

- Keep Layers 1–2 (the "mind": drives, affect, intentions) presentation-agnostic and
  headless-safe, per CLAUDE.md — no `SceneTree`/render/`AnimationPlayer` deps.
- All companion state stays **implicit** — communicated through behavior, never a
  player-facing meter. (Dev debug overlay is fine.)
- Tunables live in `data/companion.json`; behavior logic stays data-driven.
