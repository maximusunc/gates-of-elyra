# 🔶 Everything a player can change, on the 3D player: the plan (2026-12-23: step 1 done, to look at; nothing is in the game)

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
| **Build, belly** | The surface is pushed outward from the bones by one rule, used on the body and on every piece of clothing (a **shape key**: a second shape stored in the model that blends in by an amount) | Clothes fit every body without fitting each one by hand |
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

**Not known yet:** how long a sheet takes to draw on the web build and on a phone. Step 2 finds out before any wardrobe is made.

## The steps

The three things that could sink it come first. Each step ends with pictures or something to try, and waits for your yes.

1. **Styles: done, for the owner to look at** (results below). The one look we have (bob, sweater, trousers) in all five, standing,
   running and sitting, beside today's drawing of the same person.
2. **Bodies.** The five sliders. *You see:* short, tall, slight, sturdy and round-bellied players standing, running and sitting, all in the
   same sweater. *It could fail if* the sweater pokes through a big belly, or the tallest player with horns doesn't fit the picture (it
   would then have to be bigger, which costs memory).
3. **Drawing it in the game's engine.** The live version, in all five styles, building sheets a few pictures at a time. Measured in a
   browser here, and **on your own phone** if you can try it. *It could fail if* it's too slow; then sheets are built more slowly with the
   standing picture first, as today, or hold fewer pictures.
4. **Faces and hair.** All the eyes, mouths, ears, head shapes and hairstyles.
5. **Clothes.** All the tops and bottoms, the scarf, beard and glasses.
6. **Kinds and extras.** Critter, dino, alien and robot, with tails, horns, antennae and markings. The twelve sample players in every
   style, old beside new.
7. **The switch.** Players, the Bazaar's people, the carpenter and the creator screen all change over together, so the two looks never mix.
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
