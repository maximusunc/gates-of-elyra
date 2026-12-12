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

1. **A companion that knows you and has its own mind** — eleven proposed items (L-1 to
   L-11, and A-1 to A-5 of "Being alive"); L-1 to L-3, L-7, A-1, A-2, A-4 and A-5 are built, the rest are open; see the section below.
2. **Memory consolidation, networking split, UGC tooling** — deferred infrastructure;
   context only until feel is proven. (Memory is built as L-7.)

---

## ⬜ A companion that knows you and has its own mind (proposed 2026-12)

**Status: L-1, L-2, L-3 and L-7 are built, and so are A-1, A-2, A-4 and A-5 of "Being alive" (below, after L-11); every other item is open.** The owner chooses which to take, one
at a time, before any of it is designed in detail.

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
- **Pure and tested.** New logic is pure modules in `scripts/world`, each learner on its
  own RNG stream so existing seeded tests don't move.
- **Cheap.** Counters and small tables, updated on events or a slow timer, never per
  frame. Saved inside the companion self (jsonb), capped in size.
- **Private.** What it learns about one player stays in that player's companion. Friends
  see only the behaviour that results.

### L-1 ✅ Form as feeling (built 2026-12; tune by playtest)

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

### L-6 ⬜ Wants of its own

*(Its drives are now built as A-1, under "Being alive". What is left here is the projects.)*

**Idea:** slow drives that build, and small projects that last minutes, so it sometimes
has somewhere it wants to go.

- **What you'd see:** it has been quiet, then it tugs: looks at you, takes a few steps,
  looks back. Follow and it takes you somewhere it likes or to something it noticed.
  Don't, and it sighs and comes along, and may ask again later. After a long walk it
  wants to rest; after a long sit it wants to move.
- **How:** four drives (curiosity, play, rest, closeness) rise over time at rates set by
  temperament and fall when satisfied. A drive over its threshold opens a *project*: a
  goal with a few steps that survives interruption and is picked back up. The arbiter
  still decides each frame; a project only adds a steady desire to its actions. Player
  orders and the "it noticed me" beats still preempt.
- **Fits:** new pure `CompanionDrives`; `LeadAction` and `VisitAction` already do the
  walking. Drive levels saved in `short_term`.
- **Risks:** nagging. A declined want must back off for a good while.
- **Open:** whether the play drive needs new play behaviours first (a chase, a stick).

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

### L-9 ⬜ A private language (experimental)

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
  needs art (A-3).
- Lying down reuses the pose made for Dozewood's nap.
- A frisk is the only outlet for play.
- Needs are not saved: every session starts fresh, and a portal hop only tops energy up
  a little.
- Friends see the results (lying down, the frisk) because they see where the companion
  is, but not its gaze: where it looks is already sent, at the usual rate.
- The needs don't yet feed its shape (L-1) or its mood.

**Finer choices, open for review:** eight to ten minutes to tire; 8 s / 90 s before lying
down; the frisk at all, and its size (1.25 turns, 50 to 110 px); 30% nearer after being
apart; that needs are not saved.

#### A-3 ✅ Small idle acts, and finer animals (first pass built 2026-12)

**What it does.** When the companion stops it does something small instead of standing:
it **sits** after about 3 s still (sooner when tired), **sniffs** the ground once where it
stopped to look at something, **lies down** when it settles to rest, and **stretches** once
as it gets up. Pure `CompanionPose` (`scripts/world`, tested) chooses; the `poses` block in
`data/companion.json` tunes it (`enabled: false` turns it off). Scratch, shake and yawn are
not built.

**How the art is made (owner's decisions).** The first try redrew poses on the 32 px
sprites; the owner found the sniff unreadable, and the cause was size (an 8 px head). The
owner chose **finer pixel art at twice the detail, the same size on screen** ("B"), and
that the companion's look will **follow the player's own style**, with no separate setting.
A smooth version for the Soft style and a chunky one are **not built yet**; every style
shows the fine-pixel animals for now.

- Each animal is a small **3D puppet** (spheres and tapered tubes, legs solved from where
  the feet stand): `tools/pixelart/animal_rig.py` and one `rig_<species>.py` each for cat,
  wolf, rabbit and bird (the fox is in the main file). A pose is a few numbers, so a new
  act is one more pose for all five facings.
- It is rendered from five angles into 64 px cells and reduced to flat shades with an
  outline, so it is pixel art and not a blurred render. `tools/gen_pals.py` bakes
  `assets/pals/<species>_<v>@2x.png`; `data/pals.json` marks them `hd` + `crisp` and says
  where each act's columns are (`poses`). The old 32 px sheets are kept (the loading fox
  uses one).
- The rabbit hops; the bird's motion columns are its wing beat, in every facing
  (`fly_all`), with the old side-on row kept for Lanternfold's shadow.
- Look at them: `python3 tools/pixelart/animal_rig.py <dir> [species]` (it also says if a
  frame doesn't fit its cell), and in the game `tests/shot_poses.gd`.

**Known weak spots.** Sitting seen from the side is a plain column for the cat and wolf (no
haunch); front and back views are narrow; the black coats hide their eyes; the wolf's
stretch snaps its tail up. Checked in the worlds that redraw visitors (Clickton, Glintwold,
Ohmstead, Glyphfall, Nocthollow) with the fox only.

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
4. **Being alive: A-1 to A-5.** ✅ Built (A-3 as a first pass: see its known weak spots).
5. **L-6 Wants** (the projects; its drives are A-1).
6. **L-4, L-8**, then **L-5**. Then the experimental three, if the earlier ones land.

Each is a playtest: build one, go and feel it, then choose the next.

### Questions for the owner

1. ~~Which item first?~~ L-1, L-2, L-3 and L-7 are built. A-1, A-2, A-4 and A-5 are built too. Which next? (Suggested: A-3.)
2. Is in-character reluctance welcome beyond what Mechanism #2 allows today (L-8)?
3. ~~May it remember sour moments as well as good ones (L-7)?~~ Yes: mild and fading.
4. Is a small find from its time away acceptable, or too like a login reward (L-10)?
5. ~~Is it acceptable for it to remember other players' companions by opaque id (L-7)?~~ Yes: id and a count.
6. ~~Should a deeply bonded companion stay nearer?~~ Yes: tuned (A-4, "Closeness").
7. ~~Should closeness arrive earlier in the bond?~~ No: the owner likes it as a curve (played 2026-12, "feels more alive").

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
