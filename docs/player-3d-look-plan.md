# 🔶 Everything a player can change, on the 3D player: the plan (2026-12-23: steps 1 to 6 done; step 7, the switch, is in the game and waiting for the owner to play it)

The 3D player's shape and movement are done (`docs/3d-character-rigs-plan.md`, Phase 4), but it has one look: a bob, a sweater and
trousers. This is how it gets the rest of what the creator screen offers, and how it then replaces today's player.

`docs/rig3d-phase4/today_cast.png` shows today's twelve sample players. **They are the checklist:** the new player is ready when all
twelve can be made in 3D and are still themselves.

## What stays and what changes

| | |
|---|---|
| **Stays** | The creator screen, all its tabs and swatches. **All five styles: Soft, Pixel, Button, Storybook and Inked** (owner, 2026-12-23). Every option and its name. Everyone's saved look. The server's rules. Any colour for anything |
| **Changes** | How a look is drawn: from 3D pieces instead of 2D shapes |

## One model, five styles

Every style is drawn from the **same 3D model in the same poses**. The model is first drawn as plain facts, at several times the size:
which part each pixel is, how far away it is, and whether it's in shade. A style is then only **how those facts are finished**, so a new
hairstyle or pose works in all five without being made again.

| Style | How it's finished |
|---|---|
| **Pixel** | Done: what you've been looking at |
| **Soft** | Drawn large and averaged down to smooth edges. Flat colours with one band of shade, a thin warm outline and lines between the parts |
| **Button** | As Soft, with no lines, a bigger head on a shorter body, and a soft sheen |
| **Storybook** | Thin tinted lines that wander a little, muted colours, pencil hatching in the shade, a smaller head on a taller body |
| **Inked** | Heavy black lines, stronger colours, printed dots in the shade |

The numbers are already in `data/rig/styles.json` and stay there. The bigger and smaller heads and bodies use the same bones as the sliders.

**The risk is the four smooth styles.** The first 3D test (2026-12-19) looked "a little too detailed" to the owner, because it was shaded
like a 3D model. These are to look like today's flat drawings, so today's own art is what they're judged against, side by side.

## How each kind of option is made

| Options | How | Why that way |
|---|---|---|
| **Colours** | Each piece writes a number for its colour, and the player's colours are filled in last, as the animals' coats are. The darker line colours are worked out from each colour | Any colour costs nothing extra |
| **Hair (7), tops (5), bottoms (2), ears (5), tails (3), horns, antennae, scarf, beard, glasses** | Each is its own 3D piece on the same skeleton. The game shows the ones a look asks for | A new hairstyle later is one new piece, and it moves in every pose at once |
| **Eyes (5), mouths (5), nose, blush, freckles** | Drawn, and placed where the model's face is: fixed pixels in Pixel, as now, and today's own face drawings in the other four styles | At this size a modelled smile turns to mush. A drawn one stays crisp, and faces keep the character they have |
| **Head shape (4), head size** | The head is stretched or scaled, and the hair and ears go with it | No separate hair for each head |
| **Height, leg length** | The bones get longer | The feet still meet the ground if the whole step is scaled along with the legs |
| **Build** | The bones get thicker: chest, hips, arms and legs each by their own amount | Clothes hang on the same bones, so they widen too |
| **Belly** | The surface is pushed outward by one rule, used on the body and on every piece of clothing (a **shape key**: a second shape stored in the model that blends in by an amount) | Clothes fit every body without fitting each one by hand |
| **Kinds: critter, dino, alien, robot** | A different head, with its own ears, tail and markings, on the same body | Same clothes, same poses |

## What it costs (measured today, or marked as an estimate)

**The model must get lighter.** It was made very fine: 154,000 triangles and 4.3 MB, about three times the fox. Made coarser:

| Triangles | File | Pixels of the figure that change |
|---|---|---|
| 154,000 (now) | 4.3 MB | |
| 58,000 | 1.7 MB | 1.3% |
| **33,000 (suggested)** | **1.0 MB** | **2.6%** |
| 22,000 | 0.7 MB | 4.2% |

Those are for Pixel. The smooth styles may show a coarser model's corners, so step 1 settles the number. At the suggested size, all the pieces together come to roughly 3 to 5 MB of download (an estimate).

**Every different-looking player needs their own sheet of pictures, and the new one can hold far more than today's.** Graphics memory for
one player, worked out from the picture sizes (the same in every style):

| | Pictures | Memory | 50 different players |
|---|---|---|---|
| Today's player | 36 | 0.9 MB | 46 MB |
| **Everything** (walk 8, run 16, idle 16, other poses, five directions) | 212 | 5.4 MB | 271 MB: too much for a phone |
| **Other people** (run 8, walk 4, no idle, five directions) | 77 | 2.0 MB | 99 MB |
| **In a big crowd** (run 8, no walk or idle, three directions) | 35 | 0.9 MB | 45 MB |

So you would get everything, other people the middle set, and a packed Lingerlong the small one.

**How long a sheet takes to draw on a real phone:** measured in step 3, and it's quick enough.

## The steps

The three things that could sink it come first. Each step ends with pictures or something to try, and waits for your yes.

1. **Styles: done** (results below). The one look we have (bob, sweater, trousers) in all five, standing,
   running and sitting, beside today's drawing of the same person.
2. **Bodies: done** (results below). The five sliders: short, tall, slight, sturdy and round-bellied players standing,
   running and sitting, all in the same sweater.
3. **Drawing it in the game's engine: built, and fast enough on the owner's iPhone** (results below). The live version, in all five styles, building sheets a few pictures at a time. Measured in a
   browser here, and **on your own phone** if you can try it. *It could fail if* it's too slow; then sheets are built more slowly with the
   standing picture first, as today, or hold fewer pictures.
4. **Faces and hair: done** (results below). All the eyes, mouths, ears, head shapes and hairstyles.
5. **Clothes: done** (results below). All the tops and bottoms, the scarf, beard and glasses.
6. **Kinds and extras: done** (results below). Critter, dino, alien and robot, with tails, horns, antennae and markings. The twelve sample players in every
   style, old beside new.
7. **The switch: built** (results below). Players, the Bazaar's people, the carpenter and the creator screen all change over together, so the two looks never mix.
   Then checks: held items on short and tall bodies, seats, the worlds that redraw everyone in their own medium, and the crowd.
   *This is when you go and play it.*

## Step 1's results: five styles from one model (2026-12-23)

`docs/rig3d-phase4/player_styles.png` (today's drawings and the new ones, style by style) and `player_styles.mp4` (running and walking, at
the game's speed). Made by `tools/rig3d/styles.py` from what `tests/bake_rig3d_facts.gd` renders; a tool to look with, not game code.

- **All four smooth styles hold up.** Flat colours, one band of shade, today's line widths and colours, today's own eyes, mouths and blush, and
  each style's own head size and height from `styles.json`. They read as the same drawings, not as a 3D model.
- **The face is a drawing set on the head,** and turns and tips with it. On a diagonal it's turned 14 degrees back toward us, or the far eye is
  a sliver on the edge. From the side, today's side-view eye and mouth are used.
- **The far arm and leg are darker from the side,** as today's are.
- **Hatching and dots show more than today's,** mostly on the diagonals, where more of the body is in shade.
- **The lighter model is fine in every style.** At 33,000 triangles instead of 154,000, 3 to 5% of the figure's pixels change by enough to notice,
  and side by side they look the same. Step 2 rebuilds the model at that size.
- **Differences left for the later steps:** the fringe is less ragged than today's and its strands come close to the eye from the side (step 4);
  the sweater has no darker hem, and dips to a point between the legs when sitting (step 5).
- **Not known yet:** what the finishing costs in the game. Every step looks only at a texel's neighbours, so it can be done in shaders (step 3).

## Step 2's results: the body sliders (2026-12-23)

`docs/rig3d-phase4/player_bodies.png` (each body beside today's, in Soft), `player_bodies_styles.png` (three of them in all five styles) and
`player_bodies.mp4` (running and walking).

- **The sweater never pokes through,** even on a sturdy body with a full belly, in every pose looked at.
- **The numbers are the 2D rig's own,** so a saved look is as tall and as wide as it was. `tests/test_player_body.gd` holds its heights to what
  the 2D player's were, within 3%.
- **Nothing was animated again.** The animations only turn bones; the sliders change how long and thick each bone is. In a normal skeleton a
  bone's size is passed on to the next bone down, so a longer thigh would also skew the shin and foot. `PlayerBody`
  (`scripts/presentation/rig3d/player_body.gd`) moves the mesh to a second skeleton whose bones have no parents, and joins them end to end
  itself.
- **Feet stay on the ground** with any legs: the hips ride higher or lower by the same amount the legs grow (within a quarter of a game pixel).
- **The styles' own proportions now go the same way** (Button's bigger head, Storybook's taller body). In step 1 the whole picture was stretched,
  shoes and all.
- **The model is now the lighter one:** 33,000 triangles and 1.2 MB with the belly (it was 154,000 and 4.3 MB).

**Does the tallest fit?** Everything was measured at once: tallest, longest legs, sturdy, biggest head, full belly, in each style.

- Standing, walking, sitting and running fit across with 8 game pixels or more to spare on each side.
- Upward, Storybook's run is 2 game pixels over the top of today's 40 x 40 picture, before any horns or antennae (up to about 5 more).
- So the picture should be **taller and narrower: 32 x 44**, with the feet lower in it and the game, not the picture, lowering a seated player. By these numbers that holds every
  body, with room for horns and antennae, and is 12% **less** memory than 40 x 40. Tails and wide ears are checked when they're made (step 6).
- Lying down, the tallest are up to 7 pixels too long for the picture. Lying gets a wider picture of its own. Both belong to step 3, which lays the sheet out.

**To judge in the game (step 7):** everyone's legs turn over at the same pace, the one the owner approved, whatever their length. A stride
plays over 54 game pixels of ground. The starter's feet really cover 43 of them and slide the rest. The shortest legs cover about 27, so they
slide more; the longest would cover about 70, so they skate a little the other way. Matching the pace to the legs would fix both, but the
shortest player's legs would then turn over about twice as fast.

## Step 3's results: drawn by the game's engine (2026-12-23)

`docs/rig3d-phase4/player_live.png`: three bodies in all five styles, every one drawn live. It's still not in the game.

- **The live pictures match the ones the owner approved.** At most 4 pixels in 1,000 may differ, and the most seen was 3.8 (Inked). In Pixel it's
  about 2. `tools/rig3d/check_player.py` draws very different bodies both ways (three then, five since step 4), in every style, and compares them pixel by pixel.
- **How it works.** One hidden studio (`PlayerStudio`) holds the model five times side by side, each copy turned to one direction, on one
  shared skeleton. So a pose is worked out once and drawn from every direction together: that's a **shot**. Everything after that happens on
  the graphics chip: the facts, the style's finish, and shrinking the result into the player's sheet. Nothing is copied back to the
  processor, which is slow on the web.
- **Making a sheet** (`PlayerSheets`, `PlayerSheetPlan`). One shot a frame. Everyone's standing picture comes first, then each run, walk and the rest. Someone whose
  run isn't ready is shown standing.

| | Shots | Memory | At 60 frames a second, no sooner than |
|---|---|---|---|
| **You** (everything) | 44 | 5.0 MB | 0.7 s |
| **Someone else** (five directions) | 17 | 1.9 MB | 0.3 s |
| **Someone in a packed crowd** (three directions) | 13 | 0.9 MB | 0.2 s |
| **30 new people at once, five directions** | 510 | 57 MB | all standing in 0.5 s, all finished in 8.5 s |
| **30 new people at once, three directions** | 390 | 26 MB | all standing in 0.5 s, all finished in 6.5 s |

**Measured in a browser here:** the game's own script costs **about 0.4 ms a shot**, of the 16.7 ms a frame has. That part isn't a worry.

**Measured on the owner's iPhone** (iOS 18.7, a 2202 x 945 picture, in the Claude app):

| | |
|---|---|
| A shot, script and graphics chip together | 2 ms (Soft, Button), 3 ms (Storybook, Inked), 4 ms (Pixel) |
| A frame while 30 new people are being made | 16.7 ms, the slow ones too: a steady 60 a second |
| You: standing, everything | 0.02 s, 0.73 s |
| 30 new people (three directions each): all standing, everything | 0.5 s, 6.5 s |
| The first shot in a style | 16 to 23 ms: about one frame |

That phone's browser only tells time to the millisecond, so the shots are rounded. One shot a frame stays the pace. An older or cheaper phone hasn't
been tried, and nor has a real world being drawn at the same time (step 7).

This computer has no graphics chip, so its own browser's 27 to 101 ms a shot say nothing about a phone.

**One thing to plan for:** the first picture in a style takes longer, because the browser prepares its shaders then: about one
frame on the iPhone, up to half a second for Pixel on this computer. In the game it should still happen behind the loading screen.

**The try-it page** (`tools/rig3d/try_player.py` makes it) is a small separate program, not the game: about 10 MB. Tap the grass to run,
change style, add up to 60 people, and press **Measure this device** (about 25 seconds) for that phone's numbers.

If a phone is too slow, in this order: a shot every second or third frame (one number, `PlayerSheets.every`), then fewer pictures for other people.

Found on the way: `check_live.py`, which compares the companion drawn live with its baked sheet, no longer works for the fox. It has been
out of date since the fox got its new model, and live drawing of companions is switched off. The fox's live picture is unchanged by this
step (compared before and after).

## Step 4's results: faces and hair (2026-12-23)

All in `docs/rig3d-phase4/`, today's drawing first and then the new one: `player_hair.png` (the seven hairstyles), `player_ears.png` (the five
pairs of ears, bald and with hair), `player_faces.png` (every eye, mouth, cheek, nose and head shape, in all five styles) and
`player_faces_cast.png` (seven made-up people). Everyone still wears the one sweater and trousers: clothes are step 5.

- **Every eye, mouth, ear, head shape and hairstyle today's creator offers is there,** under the same names, so a saved look needs no translating.
  Beards and glasses come with the clothes (step 5), horns and antennae with the kinds (step 6).
- **Each hairstyle and each pair of ears is a model of its own** in the one file, and only what a player wears is drawn. So a new hairstyle makes the
  download bigger, but nobody slower to draw. Clothes will work the same way.
- **How much there is to draw:** 33,000 triangles for the starter, as before, and 47,000 at most (curly hair with floppy ears).
  On the owner's iPhone that costs nothing you'd notice: 30 new people stand after 0.5 s and are whole after 6.5 s, at a steady 60
  frames a second, as in step 3.
- **The file** is 3.8 MB (1.5 MB zipped), from 1.2 MB. Clothes and extras are still to come.
- **Long hair and braids** hang from the head but rest on the back, so they don't swing away stiffly when the head turns or tips.
- **Faces aren't modelled.** The smooth styles set the 2D player's own drawings on the head; Pixel sets a few pixels, laid out by hand as rows
  of letters in `data/rig3d/player.json` (`stamps`). `PlayerFace` says which drawing or pixels a look gets, and where.
- **Different from today, on purpose:**
  - The smallest marks (dot and calm eyes, smiles, shut eyes, brows) are drawn bolder, because shrunk smoothly they nearly vanished.
  - Curly hair covers the side of the head. Today, from the side, it's a bald head with curls behind it.
  - The mohawk has spikes, and every Pixel mouth and eye can be told apart (today several look the same).
- **Head shapes** are only wider or narrower, as today's are. "Square" is 4% wider than round and no squarer, so the two are hard to tell
  apart, today and here.
- **Live and by the scripts still match:** at most 2.6 pixels in 1,000 differ, now with five people who between them wear most of the new
  hair, ears, eyes and mouths.

## Step 5's results: clothes (2026-12-23)

All in `docs/rig3d-phase4/`: `player_clothes.png` (every top and bottom beside today's), `player_extras.png` (scarf, beard and glasses in all
five styles), `player_clothes_cast.png` (six made-up people) and `player_clothes_moving.png` (running and sitting).

- **Every top, bottom and extra today's creator offers is there,** under the same names: sweater, tee, coat, dress and overalls; trousers, shorts
  and bare legs; scarf, beard and glasses. So are the small things: the sweater's darker hem, the coat's buttons and opening, the dress's
  sash, the overalls' bib, straps and yellow buttons.
- **Each is a model of its own,** as hair is. Bare arms and legs are too, and are only there under short sleeves and shorts, where nothing can
  poke through.
- **Cloth follows the legs.** The skirt of a coat or dress lets go of the hips and goes with the thighs, and the front of a shirt rides up onto
  the lap. That's what the point between a sitting player's legs was (step 1). Looked at on slight, sturdy and round bodies, running, sitting and holding.
- **Beards are modelled, glasses are drawn.** A beard changes the outline of the face, so it's a shape. Glasses are thin lines, which would come
  and go at this size if they were a shape, so they're drawn on with the eyes; in Pixel a rim is laid round each eye wherever that landed.
- **Different from today, on purpose:**
  - The beard has a small moustache, so the mouth can be seen in it. Today it's mostly lost along the beard's edge.
  - The scarf goes right round the neck, and its end hangs in front from every side. Today it streams out behind from the side only.
  - Shorts are a little longer, so they still show on someone sitting. The overalls' straps reach the trousers behind.
  - Today's sweater, dress and overalls have a pale neckline, nearly all of it hidden under the head. It's left out.
- **How much there is to draw:** 37,000 triangles for the starter (33,000 before) and 60,000 at the very most (47,000 before). On the owner's
  iPhone that still costs nothing you'd notice: 30 new people stand after 0.5 s and are whole after 6.5 s, at a steady 60 frames a second.
  One thing for step 7: Pixel's **very first** picture took 0.4 s there, once, while the phone got its drawing program ready (the other
  styles' took about 0.02 s). That belongs behind the loading screen.
- **The file** is 5.3 MB (2.3 MB zipped), from 3.8 MB (1.5 MB zipped).
- **Live and by the scripts still match:** at most 2.9 pixels in 1,000 differ, with five people who between them wear every top, every bottom and all
  the extras.

## Step 6's results: kinds and extras (2026-12-23)

All in `docs/rig3d-phase4/`: **`player_cast.png` is the checklist, today's twelve sample players in all five styles, old beside new**.
`player_kinds.png` has the new kinds from all five directions, and `player_kinds_moving.png` has them running and sitting.

- **Every kind and extra today's creator offers is there,** under the same names: critter, dino, alien and robot; the three tails, horns,
  antennae, spots and the belly patch. With this, every option can be made in 3D.
- **A kind is a head.** The body under it is the same one, so every kind has every pose, and wears the same clothes and sizes. Each head has its own beard, cut
  to its shape; hair, ears, glasses, horns and antennae are the same ones on all of them. A robot has no hair or ears, as today.
- **Tails have bones of their own** (three for the dino's, two for the fluffy one), so they sway a little behind the walk and the run, lift when running,
  lie along the ground when you sit, and rest beside you when you lie down.
- **A robot's screen goes round the corners of its head,** so its face can be seen from the front, the diagonal and the side.
- **Different from today, on purpose:**
  - Tails curl to the player's right, not left: that's the side we see on the diagonals, and curled the other way they vanished behind the body.
    From straight in front a dino's tail shows less than today's, which is drawn swung right out to the side.
  - On a very tall, long-legged player a dino's tail stops growing, or it wouldn't fit in the picture.
  - Seen from a little above, the top of a robot's head shows, so its screen sits lower than today's.
  - A critter's muzzle and a dino's snout are a little shorter from the side.
- **Found on the way:** the game draws all five directions side by side in one go, and a long tail reached into the next picture. Each is now kept to
  its own.
- **How much there is to draw:** still 37,000 triangles for the starter, and 80,000 for somebody wearing one of everything (60,000 before). The four new
  kinds cost about what a person does.
- **On the owner's iPhone** (iOS 18.7, thirty different people arriving at once): everybody is standing there after 0.5 s and finished after 6.5 s, with no
  frame slower than normal (16.7 ms). A pose takes 2 to 4 ms; the very first one of each style 16 to 40 ms (Pixel's was 400 ms in step 4). You're
  standing after 24 ms and finished after 0.7 s.
- **The file** is 7.4 MB (3.1 MB zipped), from 5.3 MB (2.3 MB zipped). That's everything there is to wear.
- **Live and by the scripts still match:** at most 3.6 pixels in 1,000 differ, now with nine people, one of each new kind among them. The animals' sheets
  come out as before (checked with the fox).

## Step 7's results: the switch (2026-12-24)

**Everybody in the game is drawn from the 3D model now:** you, other players, the Bazaar's people, the carpenter, the bartenders, the creator
screen's pictures and the welcome card. Look: `docs/rig3d-phase4/player_worlds.png` (one player as every world that redraws people draws
them) and `player_held.png` (the rod, lantern and axe on a short, a normal and a tall body).

- **How you move:** you run as you did, and **walk on a gentle push of the stick** (under 42 px a second, about a third of full speed; it's
  running until you drop under 34). Your legs turn over by the ground you cover. `gaits` in `data/rig3d/player.json`.
- **Five directions,** and three once more than 24 other people are drawn (five again at 18). Yours has every picture; other people's fewer.
- **The game's own people are drawn ahead** (95 sheets, 2.1 MB of PNG in 64 colours each), so walking into the Bazaar draws nobody.
- **In worlds with their own medium** everyone is redrawn a few poses a frame, on the graphics chip. Clickton's bricks are too now, for people;
  companions there are as before.
- **People stand 1 px higher in their pictures** than where the model puts its feet: seen from a little above, the soles show below the
  point between the feet. Seats and beds are where they were, so none needed moving.
- **What it costs:** the same per frame as before with 30 and 100 other people (`tests/perf_crowd.gd`), and 30 people's sheets are done in 390 frames,
  not 550. The model adds 3.7 MB (zipped) to the first download, which is now 12.2 MB beside the engine's own 9.4 MB. The first picture of each
  kind is drawn behind the loading screen, so the wait for the graphics chip's programs is there and not in the world.
- **Checked:** live and by the scripts still match; the fox's sheets come out exactly as before; every world loads the same art from
  the web build's packs.
- **Not tried yet:** playing the web build past the loading screen (there's no game server here), and an older, cheaper phone. If one is slow,
  `PlayerSheets.every` spreads the drawing out over more frames, and other people can have fewer pictures.

**To judge while playing:** the walk and when it starts; whether feet slide on very short or very long legs (everyone's legs turn over at the
same pace); and how other people look when they change direction.

**The 2D drawing is gone** (the owner's yes, 2026-12-24): `RigSheets`, `RigPerson`, `RigPainter` and what only they used, about 3,000 lines. It's in
the git history. Its faces live on as `tests/player_faces/` (`FaceDrawings` and three small helpers): a tool, not part of the game, which
`tests/bake_player_faces.gd` bakes into `assets/rig3d/player_faces.png`. The baked picture came out byte for byte the same.

## Decided and to decide

**Decided (owner, 2026-12-23): all five styles stay.** The rest of the plan the owner likes, with the recommendations below.

1. **The same options, or a chance to add and cut?** Recommended: exactly the same ones first, so every saved look carries over. New ones
   are easy afterwards.
2. **Three directions or five?** Today a player running diagonally is drawn from the side. Recommended: five, as the companions have, with
   three only in a big crowd.
3. **Fewer pictures for other people?** Recommended: yes, as in the table. Your own run stays at 16 pictures; theirs has 8, and
   they stand still rather than breathing.
4. **When is the walk used?** The game always moves at the run's speed except on a gentle push of the stick. Recommended: walk below about a
   third of full speed. It's best judged by trying it, in step 7.
5. **Keep the 2D player as a fallback?** Recommended: no, once every style is as good in 3D. Remove it after the switch (its face drawings live on); it stays in the git history. Two ways of drawing would
   mean making every new hairstyle twice.
6. **Do you want to model any of it?** Recommended: I make every piece, and you judge them. If you'd like to try Blender, a hairstyle is the
   best first piece: it moves with one bone, so there's nothing to rig.
