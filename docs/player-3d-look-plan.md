# 🔶 Everything a player can change, on the 3D player: the plan (2026-12-23, for the owner to agree; nothing is built)

The 3D player's shape and movement are done (`docs/3d-character-rigs-plan.md`, Phase 4), but it has one look: a bob, a sweater and
trousers. This is how it gets the rest of what the creator screen offers, and how it then replaces today's player.

`docs/rig3d-phase4/today_cast.png` shows today's twelve sample players. **They are the checklist:** the new player is ready when all
twelve can be made in 3D and are still themselves.

## What stays and what changes

| | |
|---|---|
| **Stays** | The creator screen, its tabs and swatches. Every option and its name. Everyone's saved look. The server's rules. Any colour for anything |
| **Changes** | How a look is drawn: from 3D pieces instead of 2D shapes |
| **Goes** | The Style tab and its five styles (decided 2026-12-20: the pixel look replaces them). A saved style is simply ignored |

## How each kind of option is made

| Options | How | Why that way |
|---|---|---|
| **Colours** | Each piece writes a number for its colour, and the player's colours are filled in last, as the animals' coats are. The darker line colours are worked out from each colour | Any colour costs nothing extra |
| **Hair (7), tops (5), bottoms (2), ears (5), tails (3), horns, antennae, scarf, beard, glasses** | Each is its own 3D piece on the same skeleton. The game shows the ones a look asks for | A new hairstyle later is one new piece, and it moves in every pose at once |
| **Eyes (5), mouths (5), nose, blush, freckles** | Small fixed pixel drawings, placed where the model's face is, as the eyes and mouth are now | At this size a modelled smile turns to mush. A drawn one stays crisp |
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

At the suggested size, all the pieces together come to roughly 3 to 5 MB of download (an estimate).

**Every different-looking player needs their own sheet of pictures, and the new one can hold far more than today's.** Graphics memory for
one player, worked out from the picture sizes:

| | Pictures | Memory | 50 different players |
|---|---|---|---|
| Today's player | 36 | 0.9 MB | 46 MB |
| **Everything** (walk 8, run 16, idle 16, other poses, five directions) | 212 | 5.4 MB | 271 MB: too much for a phone |
| **Other people** (run 8, walk 4, no idle, five directions) | 77 | 2.0 MB | 99 MB |
| **In a big crowd** (run 8, no walk or idle, three directions) | 35 | 0.9 MB | 45 MB |

So you would get everything, other people the middle set, and a packed Lingerlong the small one.

**Not known yet:** how long a sheet takes to draw on the web build and on a phone. Step 2 finds out before any wardrobe is made.

## The steps

The two things that could sink it come first. Each step ends with pictures or something to try, and waits for your yes.

1. **Bodies.** Make the model lighter, and build the five sliders. *You see:* short, tall, slight, sturdy and round-bellied players
   standing, running and sitting, all in the same sweater. *It could fail if* the sweater pokes through a big belly, or the tallest player
   with horns doesn't fit the picture (it would then have to be bigger, which costs memory).
2. **Drawing it in the game's engine.** The live version of the baker, with the small face drawings, building sheets a few pictures at a
   time. Measured in a browser here, and **on your own phone** if you can try it. *It could fail if* it's too slow; then sheets are
   built more slowly with the standing picture first, as today, or hold fewer pictures.
3. **Faces and hair.** All the eyes, mouths, ears, head shapes and hairstyles.
4. **Clothes.** All the tops and bottoms, the scarf, beard and glasses.
5. **Kinds and extras.** Critter, dino, alien and robot, with tails, horns, antennae and markings. The twelve sample players, old beside new.
6. **The switch.** Players, the Bazaar's people, the carpenter and the creator screen all change over together, so the two looks never mix.
   Then checks: held items on short and tall bodies, seats, the worlds that redraw everyone in their own medium, and the crowd.
   *This is when you go and play it.*

## For the owner to decide

1. **The same options, or a chance to add and cut?** Recommended: exactly the same ones first, so every saved look carries over. New ones
   are easy afterwards.
2. **Three directions or five?** Today a player running diagonally is drawn from the side. Recommended: five, as the companions have, with
   three only in a big crowd.
3. **Fewer pictures for other people?** Recommended: yes, as in the table. Your own run stays at 16 pictures; theirs has 8, and
   they stand still rather than breathing.
4. **When is the walk used?** The game always moves at the run's speed except on a gentle push of the stick. Recommended: walk below about a
   third of full speed. It's best judged by trying it, in step 6.
5. **Keep the 2D player as a fallback?** Recommended: no. Remove it after the switch; it stays in the git history. Two ways of drawing would
   mean making every new hairstyle twice.
6. **Do you want to model any of it?** Recommended: I make every piece, and you judge them. If you'd like to try Blender, a hairstyle is the
   best first piece: it moves with one bone, so there's nothing to rig.
