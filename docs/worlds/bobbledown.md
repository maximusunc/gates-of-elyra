# Living in Bobbledown

Bobbledown was a world with one secret (ring all seven chime-bubbles in one visit and the Old Burbler's first breath
rises). These pieces make it somewhere to come back to, and every one of them grows out of the world's own idea: the Old
Burbler sleeps under the Fizzwell, and everything here is something it breathed out, round, soft and a little drowsy.
Nothing here is a fire, a lamp round or a garden bed borrowed from another world. Layout, words and numbers:
`tools/gen_bobbledown_world.py` (writes `server/priv/world_seeds/bobbledown.json` and the test fixture). Art:
`gates-of-elyra/tools/gen_bobbledown.py` (target `life` for the breaths' atlas, the dune pillows, the rock sugar and the
gazing bubble) over `tools/softart/bobbledown.py`. Screenshots: `docs/worlds/shots/bobbledown/`, taken with
`tests/shot_bobbledown.gd -- <dir> together rise drift settled popped lullaby gaze bench sugar`.

> **Double bubbles** (the place to be together is each other): every visitor already walks about in a soap bubble of their
> own (`VisitorBubble`). Now two that come close **join the way real soap bubbles do**: the curved walls where they meet
> give way to one flat shared wall between them, the film and glints inside the other bubble fade out, and when you walk
> apart they let go with a little plip and a jiggle (only if you'd been together a moment). You and your companion, a
> friend and theirs, a crowd: a little foam that moves when anyone moves. It is drawn on every screen from where everyone
> is, so nothing is sent. Pure `BubbleJoin` (`scripts/world`: who's joined, with a little hysteresis so a pair walking side
> by side doesn't flicker, and where the shared wall runs); spec `bobbledown.join` (`join`, `part`, `plip_after`).
>
> **The Burbler's breathing** (a rhythm everyone sees, and a shared thing to touch): every four minutes the Fizzwell heaves
> and lets out one big breath. It rises out of the water, drifts out over the world on a gentle bend, bobbing, with its
> shadow sliding over the ground and something faint inside it, and comes down at one of twelve spots (never the same spot
> twice running). There it rests in its bubble, breathing slowly, until somebody **pops** it or the next breath comes
> down; then it's the little thing it became (a gumdrop, a puffling, a baby lollipop, a bubble-bloom or a jelly-dome, and
> about one breath in twenty-four a brand-new bobbling) for five more breaths before it softens back into the ground. So the
> world keeps a little trail of the last few breaths, and where they came down is the same for everyone: all of it is a
> pure function of the shared clock (`BurblerBreath`, with an Elixir twin `Server.Worlds.Bobbledown.Breath` held to the same
> vectors). A pop is an ordinary relayed flare (the spots are `unseen` flare props, `bd_breath_0..11`), so everyone near sees
> it go. Popping the newest one pays **3 coins once a UTC day**: the world's own hook judges it by the server's clock and
> where you stand (`w:pop_breath` -> `breath_ok` / `breath_refused`, `Server.Worlds.Bobbledown`, a ledgered daily claim).
> Examining an older one tells you what it became and when. Your companion looks up at a breath going over and shows you
> where one came down. Spec `bobbledown.breath`; atlas `bd_breath@2x.png` (settled, popped and softening, per kind).
>
> **The lullaby, out loud, and the Lullaby Stand:** the secret's chime-bubbles *sound*: each rings its note of the
> Burbler's lullaby (Bb major pentatonic, the key of the world's music) for everyone near, wherever the ring came from
> (`bd_chime_0..6.ogg`, played positionally and following the Sound slider). On the south shore of the Fizzwell seven
> little note-bubbles stand in a curve, the Lullaby Stand (`bd_note_0..6`, a sign beside them). Tap or examine one and it
> rings for everyone (a flare, relayed by the server). Play the lullaby through, top note down to the bottom, alone or a
> note each with friends, and every bubble on the stand lights at once while, out on the water, the Burbler sighs in its
> sleep and one big slow bubble rises and pops into little ones. No wrong notes: a stray one just means you start again.
> Your companion looks at each note as it rings. The director hears rings by watching the notes' flares, so local, relayed
> and tapped rings all sound the same and nothing new is sent. Spec `bobbledown.stand`, `bobbledown.chimes`,
> `bobbledown.notes`. Pure `LullabyListener` (`scripts/world`).
>
> **Sugar rain** (occasional, never announced): about one day in nine, sugar falls over Bobbledown, the leftover sweetness
> of the Burbler's dreams. Nothing says so ahead of time; you notice the glitter falling round you, a line says "It's
> raining sugar", the gumdrop hills stand a little taller and rounder, and your companion keeps glancing up. Lumps of rock
> sugar lie in Gumdrop Hills that day (three of eight spots): pick one up for 4 coins and the lump (item 1002, a trinket),
> once that day. The server checks the day with the same rule (the kit's daily find `rock_sugar` with an `occasional`
> rule; spec `bobbledown.sugar_rain` points the director at it, so the rain and the sugar always agree).
>
> **Bubble-gazing on the dune pillows** (a quiet moment just for you): in the Pillow Dunes, three long, low cushions lie on
> the sand like dozing clouds (`bd_pillow_0..2`, lying seats, head to the west). Lie on one for a few seconds and the
> Fizzwell's bubbles start drifting up over you, on your screen only, each with something in it: a gumdrop, a lollipop, a
> bobbling, a wobbler... and now and then your own companion, in whatever shape it's wearing. Its eyes follow them. Get up
> and they drift away. Spec `bobbledown.gaze`; pure `BubbleGaze` (`scripts/world`).
>
> **Somewhere to sit:** the four candy benches (on the Green, facing the Fizzwell, on the hush and in the Puffwood) take two
> each now (`seats` `<bench>_a/_b`), so you can sit and watch the breaths go over side by side, your bubbles joined.

**Files.** Director: `scripts/presentation/mechanics/worlds/bobbledown.gd` (its `BreathView` draws each breath lying about,
y-sorted in the scenery and redrawn only when its look changes; its `BobbleFx` draws the breath aloft, pops and plips, the
sugar, the gazing bubbles and the sigh, and only ticks or redraws while one of them is there). Pure rules:
`scripts/world/burbler_breath.gd`, `scripts/world/bubble_join.gd`, `scripts/world/lullaby_listener.gd`,
`scripts/world/bubble_gaze.gd`. The joined walls are drawn by `scripts/presentation/visitor_bubble.gd` (its `joins`, set by
the director; Bobbledown is the only world with visitor bubbles). Server hook: `server/lib/server/worlds/bobbledown.ex`.
Sounds: `python3 gates-of-elyra/tools/gen_chimes.py --prefix bd --notes 70,72,74,77,79,82,84 --hums none`. One item of
its own, 1002 (`bd_rock_sugar`).

**Tests.** Unit: `tests/test_bobbledown.gd` (the breath's vectors, flight and trail; the joins; the lullaby; the gaze).
Smoke: `tests/smoke_bobbledown_life.gd` (each piece, the breath's pay pushed through `Net`) and the existing
`tests/smoke_bobbledown.gd` (the look and the secret, unchanged). Server: `server/test/bobbledown_test.exs` (the seed's
one item and finds, no kit furniture, the breath's vectors and judging, and the hook paying once a day over a channel).
