# Living in Bobbledown

Bobbledown was a world with one secret (ring all seven chime-bubbles in one visit and the Old Burbler's first breath
rises). These pieces make it somewhere to come back to, in its own character: everything is a breath the Burbler let
out in its sleep, so the new things are warm, round, and a little drowsy. All of it is built from the world kit
(`docs/world-kit.md`) and Bobbledown's own director; nothing in the shared code changed. Layout, words and numbers:
`tools/gen_bobbledown_world.py` (writes `server/priv/world_seeds/bobbledown.json` and the test fixture). Art:
`gates-of-elyra/tools/gen_bobbledown.py` (target `life` for the new sprites, the Breathing Bed's atlas and the item
icons) over `tools/softart/bobbledown.py`. Screenshots: `docs/worlds/shots/bobbledown/`, taken with
`tests/shot_bobbledown.gd -- <dir> lawn lullaby gaze sugar stray lamps`.

> **The Warmbreath** (the place to be together): on the Shore Lawn, just south of the Fizzwell (0, 330), a cream cup on a
> marshmallow plinth holds one warm breath the Burbler let go of and never took back. It glows rosy and sends up
> slow sparks, no flame and no smoke (the kit's fire, `hangout.fire`, `node_name: Warmbreath`, re-skinned through its
> `look`; its sprite is a landmark kind, `bd_warmbreath`, so it's y-sorted and nobody can chop it). Five cloud cushions sit
> round it (`seats` `bd_warm_seat_*`), and like Dozewood's fire it glows brighter the more people sit there. The gestures
> (wave, yawn, hum) are offered while you sit, and a hum plays a soft note from Bobbledown's own key (`hangout.gestures`,
> `hangout.hum`, `bd_hum_0..2.ogg`). Your companion settles beside you.
>
> **The lullaby, out loud, and the Lullaby Stand:** the secret's chime-bubbles now *sound*: each rings its note of the
> Burbler's lullaby (Bb major pentatonic, the key of the world's music) for everyone near, wherever the ring came from
> (`bd_chime_0..6.ogg`, played positionally and following the Sound slider). West of the Warmbreath, seven little
> note-bubbles stand in a curve, the Lullaby Stand (`bd_note_0..6`). Tap or examine one and it rings for everyone (a
> flare, relayed by the server). Play the lullaby through, top note down to the bottom, alone or a note each with friends,
> and every bubble on the stand lights at once while the Warmbreath lets go one big, slow bubble that drifts up and pops
> into little ones; a line says the Burbler sighed in its sleep. There's no wrong note: a stray one just means you start
> again. Your companion looks at each note as it rings and is delighted by the big bubble. The director hears rings by
> watching the notes' flares, so local, relayed and tapped rings all sound the same, and nothing new is sent. Spec
> `bobbledown.stand`, `bobbledown.chimes`, `bobbledown.notes`. Pure `LullabyListener` (`scripts/world`).
>
> **Bubble-lamps** (shared, and fading back): sixteen tall candy-striped stalks with a bubble on top stand along the paths
> and round the Shore Lawn, resting dim. Blow into one (Use says "Blow", or tap it) and the light inside wakes up and bobs
> about, a warm pink pool, for everyone for 10 minutes, then eases back (the kit's Lamp Round, `hangout.lamps`, type
> `bubble_lamp`, its `prop_lights.bubble_lamp.warm`). Out walking, your companion now and then notices a sleepy one and
> goes to look.
>
> **The Breathing Bed** (with your hands): fizz-pearls lie by the fizzing springs and tufts of puff-fluff under the
> puff-bushes (26 `pickups`, back 4 minutes after someone takes one; items 1000 and 1001, a coin each at the fishmonger).
> East of the Warmbreath a sugared oval ringed with marshmallow has seven spots. Set two down in an empty one and you blow
> a bubble round them that settles into the ground with your name on a tag; in about an hour it pops into a little
> gumdrop, puffling, baby lollipop, bubble-bloom or jelly-dome, which stays a day, goes soft and sinks back, freeing the
> spot. One a day each (the kit's garden, `hangout.garden`, `bd_breathing_bed`, atlas `bd_bed.png`).
>
> **The stray breath** (a daily rhythm): every UTC day the Burbler breathes out two small warm bubbles that get caught in
> puffs of fluff somewhere round the world (two of ten spots, the same for everyone). They only show when you come by with
> your companion: it noses at the fluff and finds it. Pop it for 3 coins and a fizz-pearl, once a day (the kit's daily
> find `stray_breath`, `show: together`).
>
> **Sugar rain** (occasional, never announced): about one day in nine, sugar falls over Bobbledown. Nothing says so ahead
> of time; you notice the glitter falling round you, a line says "It's raining sugar", the gumdrop hills stand a little
> taller and rounder, and your companion keeps glancing up. Lumps of rock sugar lie in Gumdrop Hills that day (three of
> eight spots): pick one up for 4 coins and the lump (item 1002, a trinket), once that day. The server checks the day
> with the same rule (the kit's daily find `rock_sugar` with an `occasional` rule; spec `bobbledown.sugar_rain` points
> the director at it, so the rain and the sugar always agree).
>
> **Bubble-gazing on the dreaming pillows** (a quiet moment just for you): in the Pillow Dunes, three long cloud pillows
> (`bd_pillow_0..2`, lying seats). Lie on one for a few seconds and the Fizzwell's bubbles start drifting up over you, on
> your screen only, each with something in it: a gumdrop, a lollipop, a bobbling, a wobbler... and now and then your own
> companion, in whatever shape it's wearing. Its eyes follow them. Get up and they drift away. Spec `bobbledown.gaze`;
> pure `BubbleGaze` (`scripts/world`: when it comes on and fades, how often a bubble comes, which picture).

**Files.** Director: `scripts/presentation/mechanics/worlds/bobbledown.gd` (its `BobbleFx` draws the sugar, the gazing
bubbles and the big bubble, and only ticks or redraws while one of them is there). Pure rules: `scripts/world/lullaby_listener.gd`,
`scripts/world/bubble_gaze.gd`. Sounds: `python3 gates-of-elyra/tools/gen_chimes.py --prefix bd --notes 70,72,74,77,79,82,84 --hums 58,62,65`.
Items 1000-1002 (`bd_fizz_pearl`, `bd_puff_fluff`, `bd_rock_sugar`). No server hook: every reward goes through the kit's
server pieces.

**Tests.** Unit: `tests/test_bobbledown.gd` (both pure rules). Smoke: `tests/smoke_bobbledown_life.gd` (each piece) and
the existing `tests/smoke_bobbledown.gd` (the look and the secret, unchanged). Server: `server/test/bobbledown_test.exs`
(the seed's items, pickups, lamps, bed and finds, read by the server's rules).
