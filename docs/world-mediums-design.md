# Each world in its own medium

> **Owner's direction (2026-12):** pixel art became the default because it was the easy place to start, not because it
> was the plan. The plan was always that **each world is drawn in its own way, one that reflects that world**. What pixel
> art can't give at 32 px is *expression and richness*, so that's what a medium has to add. Bigger characters or a
> closer camera are not the goal.

## Decided

- **Worlds are drawn in different art mediums.**
- **The world redraws you.** Players, companions and creatures are redrawn in the world's medium, keeping their own
  shape, pose, clothes and colours. You're still yourself, as that world would draw you. (Your own companion is drawn from
  its sheet in these worlds, never live from its 3D model, even when that's on: `docs/3d-character-rigs-plan.md`, "Drawn live".)
- **Underroot is scratchboard**, and it's built (below).
- **Steamhollow is ink wash, and bright**, and it's built (below): the bare paper is the mist, "closer to steam anyway".
- **Drifthallow is a woodblock print**, and bright, and it's built (below).
- **Stillglass is a glass painting**, and it's built (below).
- **Ebbmere is watercolour**, and it's built (below).
- **Hollowsong is chalk pastel on sandpaper**, and it's built (below).
- **The Maze is an embroidered tapestry**, and it's built (below).
- **A new rig for the companion is a separate piece of work**, not part of this.

## Proposed (liked as a direction; Underroot, Steamhollow, Drifthallow, Stillglass, Ebbmere, Hollowsong and the Maze were asked for, and are built)

| World | Medium | Why |
|---|---|---|
| The Vale | painted storybook | the home page of the book |
| Steamhollow | **ink wash, bright (built)** | the mist is bare paper |
| Underroot | **scratchboard (built)** | light scratched out of the dark |
| The Ruin | old engraving | a record of something lost |
| The Maze | **embroidered tapestry (built)** | the twine, the hedges |
| Hollowsong | **pastel on sandpaper (built)** | gritty chalk rubbed over dark rough paper; echoes are chalk too (a travel poster was tried first) |
| Thimblewick | an ant's eye, in live 3D | you're the size of one |
| Ebbmere | **watercolour (built)** | water doing the drawing |
| The Riverbank | modelling clay, filmed in stop-motion (chosen 2027-01-02; see below) | everything there is made of the river's own clay |
| Drifthallow | **woodblock print, bright (built)** | snow is the uncut paper |
| Stillglass | **glass painting (built)** | the lake is a second pane behind the first |
| Farmeadow | stays pixel art | on purpose: it's the old game seen from inside |

Your own chosen style would show in the Vale, at home, and in worlds with no strong look of their own. Issue #200 is the
related one.

## Loftreach as a moving oil painting: THE WHOLE WORLD, live (2027-01-01)

The owner chose Loftreach next (2026-12-31) and asked for "a starter image that I can judge". The idea: up there everything belongs to the wind,
and in thick oil paint **the brushstrokes are the wind**. They stream across the sea of cloud and comb the grass; when the wind turns, the whole
painting turns.

- **The sample** is the west end of Kite Green to the world's own plan, at the size the game shows it (`shots/loftreach/oil_sample.jpg`), and close
  up on you and a fox (`oil_sample_close.jpg`). A still: nothing moves yet, and nothing in the game has changed.
- **How:** `gates-of-elyra/tools/oilpaint/`. `scene.py` builds the place in 3D (never seen itself), with the game's own player and fox; `paint.py` lays
  about 27,000 strokes over it (`stroke.c`). A stroke is loaded with two colours, its bristles land and lift in their own time, and it stands up off the
  canvas and is lit. No picture is filtered: everything seen is a stroke.
- **Learned on the way:** open blue below an island reads as the SEA, whatever is painted on it, so the drop must be mostly heaped cloud with small gaps
  of blue, and birds far down say how high it is. Trees need their own blue-green shade or they melt into the lawn.
- **The owner**: "Yes, I love this direction."
- **The clip** (`oil_wind.mp4`, six seconds; `film_scene.py`, `film.py`): about 13,000 of the strokes move, each keeping its place and colours from picture
  to picture. Cloud strokes are born, slide along the wind (17 px a second) and are painted over within 3 s, over cloud that itself stays put; a
  gust (95 px a second) combs grass flat and shows its pale side; leaves flutter slowly; bridges and rock don't move. You, the fox and the kites are painted
  afresh 12 times a second, and your shadow turns the grass strokes under it blue. Painted slowly by a script, NOT by the game: whether a phone
  can lay this many strokes is what a small live piece has to show.
- **The owner**: "I like it. Go ahead with the small walkable piece" (2026-12-31).
- **The small walkable piece** (the west end of Kite Green, no server; `oil_green.jpg`, `oil_green_bridge.jpg`). **The owner**, on their phone: "I like it. The fps was
  fine, 60fps for the most part, but there were some jitters and it would drop down to 50fps. Let's go ahead and put it in the world."

**How the game paints it.** No finished painting of the land is kept, only a small soft picture of its colours and sixteen brushstrokes; the paint is laid as you look.

- `OilGround` (`ground` render `"oil"`): one quad for the cloud and one for the land, made of whole strokes that stay put, then the strokes that move, in two
  drawings (`assets/oil_stroke.gdshader`). They are spread over the VIEW, so a bigger world costs no more, and from high up they are bigger, not more. Grass
  hanging over the edges, flowers and leaves are strokes that belong to a place (`dabs.scn`).
- `OilSky` (bridges: one painted picture each, that gives under feet and unspools), `OilAir` (the mill's sails, kites, the clouds' pictures), `OilLoft` (trees, props,
  lamps, vanes, the nest, and who throws a shadow), `OilKites` (kites in any colours), `OilLeaves`. What's alive is painted afresh 12 times a second.
- **Everyone is redrawn** by the same step as in the other worlds (`actor_look.oil`, `assets/oil_actor.gdshader`).
- **A tree you stand behind** goes see-through but for the foot of its trunk (`TreeView.veil_to`, `stays`), and its leaves come away.
- Nothing about the secret, the kites' rules or where anything stands has changed; only how high you lie in a hammock.
- **Pictures:** `tools/oilpaint/`: `bake_scene.py` (3D), `pack.py` (strokes), `install.py` (into the game). See its README. The old pixel art is
  deleted, all but the item icons, and so is the code that drew with it.

**The jitters.** Two causes, both gone: every frame wrote the wind into more than 200 materials (now one clock the shaders keep themselves), and walking far enough
re-dealt about 33,000 strokes on the main thread in one go (now a stroke works itself out from nothing but its number, so nothing is dealt). If a device still can't
hold 56 frames a second, `_keep_pace` lays fewer strokes by itself. Here a whole frame's scripts take about 5.5 ms, of which the paint is 0.3; Dozewood takes 6 to 7.
In the real web build it holds 239 MB of graphics memory (Stillglass 207, Dozewood 214, the Vale 211), and about 35 more when your companion is a cat or a wolf, whose sheets
are bigger, as in every redrawn world. Thimblewick closed the page at 301.
- **What it weighs:** the pictures are stored lossy (what the shaders read as data is exact), in downloads of 8 MB or less (`packs.json`, `listed`).
  The bridges are 2 texels to a game px, all a phone shows; the country far below is fetched as the clouds part and let go after.
- **Traps:** a picture loaded inside `_draw` is let go again before it's drawn, and shows as a plain box: keep it. `pow(sin(PI * k))` goes a hair under zero at the ends.
- **Open:** how it holds up with a crowd on a phone.

## The Riverbank in modelling clay (CHOSEN from two samples, 2027-01-02; the whole world is built)

Both show the Brook Bridge, to the world's own layout, with the game's own player and fox. Pictures (the renders, brightened a little) in `docs/worlds/shots/riverbank/`;
made by an earlier `tools/riverbank_look/scene.py` (Blender, over `tools/softwood/base.py` and `tools/oilpaint/scene.py`).

- **Modelling clay** (`clay_sample.jpg`, `clay_sample_close.jpg`): grass, path and sand are dabs of clay put down with a thumb, its print
  left in each; the river is long rolled ropes of blue and white that part round the rocks. In the game it would be filmed in stop-motion:
  the ropes pushed along, living things moving in small steps, your feet leaving prints. The risk: staying apart from Dozewood's pillows.
- **River stones** (`stones_sample.jpg`, `stones_sample_close.jpg`): everything is laid in pebbles, speckled, banded and veined. Dry ones
  are pale; wet ones are deep and shiny, so the river is where the mosaic is wet, and you leave a wet trail when you come out of it. The
  risks: a busy floor (small finds on the ground must still be easy to see), and things that move being harder to make out of stones.

**How it moves** (`clay_moving.mp4`): like stop-motion. You and your companion get a new pose 12 times
a second, a touch squashed by the maker's hands each time; the river, the leaves and the ducks move 6 times a second. The river's ropes are
carried along with their marbling, the two-coloured twists showing best how it runs. Footprints stay in the clay. The ground's colours were
calmed after the sample, which looked a little like camouflage.

A walkable piece of it came first (`clay_piece.jpg`; the owner: "FPS is 60, it was fun to walk around, let's build the world!"). Then the whole world:

- **Pictures** (`tools/riverbank_look/`, its README): one Blender scene of the whole bank. `plan.py` is the one place the plan is written, and reads the world's own trees,
  rocks, brook and path. The land is four pictures side by side, with the shadow of everything that never moves already in them; whatever can go away (a tree, a rock, a
  stone you pick up, the elder) has its shadow as a picture of its own. Everything that stands or floats is in one sheet. About 15 MB in the repository, less once it's packed.
- **The river** is one quad (`assets/clay_river.gdshader`): which rope lies where is worked out beforehand into a small map (`bends.exr`; how they part round the rocks
  doesn't change), and each dot then needs one look at the map and one or two at the ropes. `ClayGround` lays it, the brook and the floor. **The ropes begin where the water
  really begins** (`ClayGround.bank`, `clay_actor.gdshader` and `plan.py` say the same line).
- **Stop-motion** is `StopMotion`: people and animals hold a pose for a twelfth of a second; the river, leaves and whatever floats by, for a sixth. Only the pose waits;
  where you are is drawn every frame, and sitting down shows at once.
- **People and animals** are lit in the scene's own light from the sheets Nocthollow uses (`assets/clay_actor.gdshader`, `told_sheet.gdshaderinc`), with fingerprints
  pressed in again as they move, and stand up to their middle in the river. Footprints are `PillowPrints` with a clay stamp.
- **What stands and floats** is `ClayThings`. Trees are still `TreeView`s (chopped, shaken and tapped as anywhere) and pickups still `PickupView`s; they're only told what
  to wear. A rock of the hunt goes up on its edge and over on its side, damp underneath, and in the dent where it lay is whatever was hiding there: a salamander with its
  tail swinging, or the feather, button, snail, glass, fish or beetle the line names.
- **Solid now, since they're big:** the hunt's rocks (a turned one where it lies now: `collision.rock_radius`, `Solids.ROCK_OVER`), the long warm stones, and the bridge's rails.
- **Nearer:** `camera_zoom` 1.4, so the thumbprints show.

## Dozewood: pillows (chosen 2026-12-28; a test view built)

The owner chose Dozewood as the next world and asked to see felt (Claude's idea) "plus one where everything is made of fluffy pillows".
Both are the Hollow Fire to the world's own plan, from `gates-of-elyra/tools/softwood/`; pictures in `docs/worlds/shots/dozewood/`. One tree
south-east of the fire is left out of both, because it hid a log.

- **Felt, as stop-motion** (`sample_felt.jpg`, `sample_felt_close.jpg`, `sample_felt.mp4`): a sheet of wool with mossy shapes cut from others and sewn on in
  blanket stitch, pompom trees, willows of hanging yarn, logs that are rolls of felt. People and animals are the game's own models covered in
  wool, so outfits, hair and coats stay themselves. Things move in held steps, and the wool stirs a little from picture to picture.
- **Pillows** (`sample_pillow.jpg`, `sample_pillow_close.jpg`): the ground is cushions thrown down any old how, plain, spotted, striped and shaggy; trees
  are stacks of them, the fire is satin, its steam is stuffing, and feathers have got out. The creases are a real cloth simulation. People
  and animals are pillow dolls, NOT the game's models.
- **The owner chose pillows**, but not that ground: "with it being small pillows, it makes it very hard to tell what's ground vs everything else."
  So the floor is now ONE thing: an enormous puffy **duvet**, dark and quiet, quilted in big squares, the fire on a lilac blanket of its own
  (`sample_duvet.jpg`, `sample_duvet_close.jpg`). The rule it gives the whole world: the ground is one continuous cloth; anything
  pillow-shaped and pale-edged is a thing. A deep fleece was tried too (`GROUND=fleece`) and only looked flat and dark.
- **The test view, then the whole world** (2026-12-28). A corner to walk about in first; the owner's words after playing it: "I don't like the up and down
  when walking, and I think the footprints are too quick to disappear. But I like the look and feel. Let's go ahead with implementing it in the world."
  So nobody rides up and down the duvet, footprints last a minute and a half, and all of Dozewood is made of pillows. The plan of the world, every
  prop's id and everything that can be done there are as they were.
  - **Everything standing** is two pictures (`tools/softwood/stand.py`, `wood.py`): how it looks by moonlight, and which way each bit of it faces. Lamps,
    fires and the cottages' doors are added as it's drawn (`assets/pillow_warm.gdshaderinc`), so a cushion is warm on the side toward the light, and one
    material does for all of it. `Sewn` finds the pictures; the views (nooks, garden, moon-flowers, chimes, the Sleepwalker, the whale, ...) ask it.
  - **The duvet** is one shader over a tile that repeats (`PillowGround`, `ground` render `"pillow"`). Two small maps are drawn once for the whole wood, not
    each frame: the moon's shadows, and how much lamplight falls where (drawn again only when a light changes). Ponds are satin inside a rope hem.
  - **People** are the game's own model, stuffed by a shader as their sheet is drawn (`PlayerStudio`'s `"pillow"`): every kind, hairstyle and garment works.
  - **Animals** are sewn dolls, all five in every coat. Each kind has ONE undyed sheet (how it's lit, which way it faces, which of four cloths each
    bit is), and `assets/pillow_actor.gdshader` dyes it as it's drawn (`data/pillow_pals.json` has each coat's cloths), so nineteen coats cost no more than
    five. `tone.png` is the baker's own film curve, so they match what stands round them.
  - **What a cottage hides:** its trunk's picture has only the near side, or it would hide you when you walk behind and the crown fades.
  - **Still pixel art there:** the item icons, your companion's portrait, and what people carry in their hands.
  - **Decided (2026-12-29):** chopping these trees gives feathers instead of wood (`Pillow Feather`; the spec's `felled`). Each bite lets a few
    out, and a falling tree a whole drift of them (`TreeView.stuffing`, `tools/softwood/feather.py`). The old pixel art is deleted.
  - **Decided (2026-12-29):** feathers make a **Feather Bed** for your house (`bed_feather`, the carpenter's: 24 feathers, 8 wood, 60 coins;
    the weaver still buys spare ones for a coin). Pillow trees give **no nuts and no syrup** (`"shaking": false`, `"tapping": false`).
  - **From playing it (2026-12-29):** everyone sat too low: each seat's `pose_lift` was set again by eye against the new art. What you carry is
    put by while you sit or lie (every world: `PlayerView.hands_free`). Whittling, knitting and reading are soft pictures that move smoothly
    (`hands@3x.png`, `NookActivityFx`), and the wood turns into the carving as you go.

## Nocthollow: always aglow (built, the whole world)

The owner on the rings below (2026-12-30): "This still seems a little too abrupt. I'm imagining something like a night in Pandora from Avatar." We took the
feeling (a lush night jungle, softly lit by everything living in it) and nothing else: no plant, creature or name from the film. Tried first as a film, then as
a stretch of shore to walk about in on a phone (60 fps), then built everywhere ("Yes, A is good. Let's go ahead with the whole world now."). Pictures:
`world_*.jpg` in `docs/worlds/shots/nocthollow/`. The plan of the world is as it was: every tree, prop and creature stands where it stood, with the same ids.

**What happens there** (settled; the owner: "I like the interaction now"):
- **Everything alive has its own light,** and it comes and goes as slowly as breath. Nothing switches, and nothing leaves a trail.
- **Whoever walks carries a pool of darkness:** all dark to 105 px round them, gone by 230. What lives in it puts its light out, and plants shut and sink as they
  come near. Further off everything shines on. **Friends count too**, each with their own pool. Animals bring no dark; plants only shut right by them.
- **Stop, and the pool closes in** over about five seconds, the light creeping back from outside. Round somebody long still it is brighter than anywhere, which is
  how the world teaches its secret.
- **Creatures** flinch, put their lights out and make off, and drift nearer to somebody who has long been still. Where they go is the server's (ambient pals: the
  spec's `shy` block, `Server.AmbientPals`); how they look about it is each client's (`GlowCreature`).
- **Touching a bloom** still sets it ablaze, in the dark too, and its neighbours answer.

**How it's drawn:**
- **The light:** `GlowCalm` (pure, tested) and its twin `assets/glow_light.gdshaderinc`, from where people are, so nothing is sent.
- **Plants:** `GlowPlanting` (pure) works out what grows where as you come near, a 256 px square a frame, by region (the spec's `grows`); every strip of 11 px is one
  drawing, so people walk among them (`GlowWood`). By somebody's feet, and just in front of them, plants stay low, so you can always be seen.
- **Trees, growths, props and creatures** are pictures too: `things.png`, named in the spec's art block (`pictures`, a tree kind's `picture`).
- **Everything has a shape:** beside each picture is one saying which way each bit of it faces, and `falls_on` lights it by whatever shines round it.
- **Ground and lake:** `GlowGround` (`ground` render `"glow"`), which also keeps the map of how much light there is where; people and animals are lit by it.
- **People, style A, "lit, not glowing"** (`assets/glow_actor.gdshader`): their own 3D model drawn with no shading ("aglow", `PlayerStudio`) and lit by what grows round
  them, with clean colour, violet shade, a thin edge of the plants' light and moss over their feet. They are drawn finer than elsewhere, or they blurred beside the plants.
  The styles tried and turned down are kept as text in `tools/nightlight/styles/` (`styles*_still.jpg`).
- **Insects** a net catches are made of light there (`WingView.glowing`) and keep to the same rule.
- **The way home** is an arch grown out of the ground (`tools/nightlight/portal.py`).
- **Cost:** about the same script time a frame as Dozewood (3.6 ms on the test machine); about 125 drawings. A person's finer sheet
  takes about 8 MB of graphics memory (yours 17), against 2 (5) elsewhere, so with more than eight others there they come from the smaller crowd sheets, 4 MB each
  (the spec's `crowd.crowded`).

**Making the pictures:** `gates-of-elyra/tools/nightlight/`: `night.py` (the first plants), `wild.py` (the rest of the world's), `life.py` (creatures), `pieces.py` with
`pieces_list.py` (bakes them all), `pack.py` (lays out the sheets in `assets/sprites/glow/` and `data/nh_glow.json`). After packing again, run `tools/gen_cover.py`.

**Tests:** `test_glow_calm`, `smoke_nocthollow` (run it with `--fixed-fps 60`), `smoke_nocthollow_living`; look with `tests/shot_nocthollow.gd`.

**Still pixel art there:** item icons, your companion's portrait, what people carry, and whatever they plant or hang.

## Nocthollow: the dark wakes where you touch it (a sample, NOT chosen: "a little too abrupt")

Four ideas followed the long exposure: the deep sea on land (everything see-through), the dark that wakes where you touch it, creatures made only of
dots, and a blacklight poster. The owner (2026-12-30): "I lean more towards 2 than 1", so this is the second. Pictures: `sample_wake.mp4` and
`sample_wake_walking.jpg`, `_still.jpg`, `_moving_again.jpg` in `docs/worlds/shots/nocthollow/`, made by `gates-of-elyra/tools/nightlight/`
(`night.py` the place, `life.py` who is in it, `wake.py` lights and plays it).

- **Move:** the world is dark, with shapes enough to find your way. Every other step sends ONE ring out through the moss, like glowing plankton
  disturbed: the blades it passes light and fade, and each plant it reaches lights whole, in its own colour, and holds it a moment longer. Nothing is
  drawn behind anybody. Creatures near you put their lights out.
- **Be still:** the rings stop, it goes quiet, and one after another the creatures light up and come closer, each lighting the ground round it.
  Move again and those near you go dark. So the whole place teaches its secret.
- **The five native creatures** are modelled here for the first time, in the shapes of their pixel sheets.
- **Its camera is closer** than Nocthollow's today (about 1.35 times, what the Bazaar uses).
- **To settle if it goes ahead:** how dark, how often a ring and how far, what twenty people's rings look like together, how friends' stillness counts
  (it should be each player's own), and how it runs on a phone.

## Nocthollow: a long exposure (a sample, NOT chosen; nothing in the world is changed)

**What the owner said to it (2026-12-30):** "This didn't really land." It looks as if the player is moving really fast; the jellyfish would need trails
too, and with everything trailing it would be messy and hard to navigate. So: **no trails there**. What to start from instead: it's dark, all the
creatures are bioluminescent, and the secret is about movement (you find it by standing still). The rest of this section is the idea as it was tried.

The owner picked Nocthollow next and was "interested by" this idea (2026-12-30). A sample of the shore of the Lumen Mere, by its bench:
`sample_exposure.mp4`, `sample_walking.jpg`, `sample_still.jpg` and `sample_still_close.jpg` in `docs/worlds/shots/nocthollow/`, made by
`gates-of-elyra/tools/nightlight/` (`night.py` renders the pieces, `expose.py` develops them).

- **The idea:** a night photograph taken with the shutter held open. Nothing is lit except by what glows, and one number runs everything: how long the
  shutter has been open.
- **Walking, it is short:** the world is dim and grainy, you and your companion are clear, and your own colours are drawn out behind you.
- **Standing still, it opens:** light fills the ground outward from you, whatever drifts draws longer threads, and the stars lying in the lake turn
  into rings. It suits a world whose secret is standing still by the Mere (though today's secret takes 20 seconds, and the sample about 6).
- **People and animals** are the game's own models, lit by coloured light.
- **What would have been settled had it gone ahead:** how dark it is while you walk (most of the time), how long the streaks are, whether the picture opens at the pace
  shown, and what a phone can carry (the streaks need the last picture kept and faded each frame, which no world does yet).

## The Vale: style samples (2026-12-26, NOT decided)

Four samples of the same clearing (the Gateway, the lantern and its logs, the pond, you and a fox), for the owner to choose from.
Nothing in the Vale is changed until one is chosen. Pictures in `docs/worlds/shots/vale/styles/`, drawn by `tools/vale_styles/`:

1. **Painted storybook:** opaque gouache, leaves put on dab by dab, coloured pencil lines, bare paper at the edge of the page.
2. **Felted wool:** everything a little needle-felted model, with real fibres.
3. **Paper pop-up:** cut sheets standing up in layers, the pond cut down into the page.
4. **Daylight oils:** thick paint in strong sun and cool shade.

**The owner wasn't sold on any of the four.** What they want: "very homey, vale, soft forest feel", since it's the world everyone comes back to
and the game's first impression. Round two (also NOT decided) changed the place as well as the medium: low sun through leaves, a mossy hollow, a
brook and a plank bridge, a low Gateway half taken back by ivy with soft light in place of the spiral, a hearth with a kettle and cushioned logs,
lanterns in the boughs, a round door in the old oak. The new things in it are ideas, to be agreed one by one.

5. **Soft painting, morning**, and 6. **the same at evening:** a hand-painted background, soft brush, wet light, mist at the back of the wood.
7. **Model forest:** the same hollow as a lit miniature.
8. **Coloured pencil:** soft pencils on cream paper, like an old bedtime book.

**What the owner said to those:** they like the softness of the soft painting "for sure", but want enough detail for new players exploring and
finding their companion for the first time, as the model forest has; the coloured pencil is "too washed out". So a middle ground (not decided yet):

9. **Painted detail**, 10. **the same during the search for your companion**, and 11. close-ups: the model's detail, painted by hand. Crisp where
   you walk and look (bark, planks, pebbles, petals, a thin brushed edge in each thing's own colour); soft in the light and the far trees.

The pictures stand about 2.2 times closer than the game's camera does in the Vale today, so how close it stands is part of the choice.

**What the owner said to those (2026-12-26):** "I like the style I think. I like the new things. Yes to move the light." So **decided:** the new
things (the low ivy-covered Gateway, the hearth, the lanterns, the brook and bridge, the round door in the oak) and a light that moves through
the day. **Still open:** the final yes to the style, how close the camera stands, how fast the light moves, and what the round door does.

12. **Golden late afternoon** and 13. **evening**, in the painted-detail style.
14. to 16. **The camera at phone size**, during the search: 1.35 times closer than the Vale today (what the Bazaar uses), 1.7 times, 2.2 times.

Seen in them: a tree standing in front of the clearing hides a good part of it (the bird is lost behind one), so clearings and paths need their
south side kept open, as well as crowns that fade.

**Then (2026-12-26):** "Yes to the style, middle camera, door leads home." So **decided:** painted detail; the camera 1.7 times closer than
today; the round door in the oak leads to your own home. **Not answered, so still open:** how fast the light moves (suggested: the Bazaar's
12-minute day on the shared clock, with a newcomer's first visit always in the morning).

### The plan of the whole Vale (NOT agreed yet; nothing is built)

`docs/worlds/shots/vale/plan/whole_named.jpg`, drawn by `tools/vale_styles/plan.py`.

- **The heart** is the hollow from the samples, and fits on one phone screen: where you wake, the hearth, the Gateway, the round door, the
  bridge. The rod and the fishing pool are just south of it.
- **Three paths** lead out (west to the Hollow, over the bridge to the Overlook, south to the Meadow) and **one round walk** joins every glade:
  the Hollow, the Birchwood, the Spring, the Overlook, the Lake, the Meadow. About half a minute to walk all of it.
- **Smaller:** 1560 x 1200 px against 3200 x 2600 today, a bit under a quarter of the ground, because the camera is closer and a homey wood is a
  small one with something always in sight.
- **Everything there today is kept,** with its id, its words and what each animal can do with it. The common fire becomes the hearth. The warm
  light, the rod and the signpost stay near where you wake.
- **New on the ground:** the plank bridge by the heart, and stepping stones where the round walk crosses the brook in the south.
- **Open sides:** nothing tall stands on the near side of a glade; along the paths it's kept to a few, and crowns fade.

Still to be answered: is the plan right, and the size; the light's pace; what the Gateway looks like before a newcomer has found their companion
(today it isn't there at all until then; suggested: a dark, sleeping, overgrown arch that lights up); whether the round door opens only after that too
(suggested: yes). To measure when building: the Vale is in the first download, so its pictures must stay small (trees are a few pictures used many
times, not one big painting).

**What the owner said (2026-12-26), so decided:** the layout; the light matches the Bazaar's day; before a newcomer has found their companion the
Gateway stands asleep and "more covered up" in overgrowth, and the round door is hidden too. **What they asked:** is it big enough for how many
people will pass through, and should the wake point be somewhere more secluded, "so someone new isn't bombarded with everyone else"?

### The plan, second version (**AGREED 2026-12-26: "Yes to all three"**)

`docs/worlds/shots/vale/plan/2_*.jpg`. The first version's heart was too small: the Vale is meant to hold thousands, with hundreds in one place
(`docs/scaling-design.md`, SC-0), and it got tight at a few dozen.

- **The heart is opened out:** a broad green in front of the Gateway, the hearth with six seats to one side, the oak and its door at the edge.
- **The whole is 2200 x 1700 px** (the first version was 1560 x 1200; today is 3200 x 2600). The round walk takes about 40 seconds.
- **A newcomer wakes in a glade of their own,** in the north-west, with one small path out and the search happening there. The heart is about six
  seconds' walk away, with their companion beside them for the first time.
- **Also agreed** (the first two by name; the last two were part of the plan):
  - other players aren't drawn on a newcomer's screen until they've found their companion (today they are, and somebody else's companion looks just
    like one of the wild flock), then fade in on the walk to the heart;
  - the Gateway wakes, and the door is uncovered, as the two of them walk up to it, in place of today's camera glide;
  - people coming back from other worlds step out spread across the green, not all on one spot;
  - the Vale turns on the crowd settings that Lingerlong has.

Tried and dropped: sheets of thin paper with a lamp behind them (washed out; the ground didn't read).

## How Underroot does it (a pattern for the next)

1. **Art at three texels a game px** (`@3x` files, `HiArt`): one texel a pixel on a 1080p screen. Drawn at a third of its
   size with smooth filtering, so everything keeps its place. The engine is `gates-of-elyra/tools/scratchart/scratch.py`;
   the pieces are `scratchart/underroot.py`, baked by `gen_underroot.py`. All drawn in neutral light.
2. **Light is multiplied, in colour** (`MistVeil`, `"medium": "scratch"`, `assets/scratch_dark.gdshader`). Black stays
   black; only what is scratched out of it takes the light: warm by you, green by moss, violet by glowcaps. No haze.
3. **The floor is one shader** (`ScratchGround`, `assets/scratch_ground.gdshader`): scratches that crowd together where
   the light is stronger, since it reads the same light. Pools are a bright broken edge and contour lines.
4. **Walls are drawn once** (`ScratchWalls`): braided roots over the same collision as before.
5. **Everyone is redrawn once** (`ScratchLook`, `assets/scratch_actor.gdshader`, asked for by `actor_look.scratch`):
   each sprite sheet is redrawn on the graphics card, a row of poses a frame, at three times the detail, then kept.
   Walking costs nothing extra, and the cuts belong to the sheet, so they don't crawl. Faces are kept clean, with the
   eyes and mouth left as ink.
   **The animals' sheets are twice as fine as a game px**, and an ear or an eye is one texel of them, so every medium's
   shader softens by its `fine` (set by `ScratchLook` for a sheet with a `density`): a new medium must do the same.

## How Steamhollow does it (ink wash, built)

The owner judged one view first (the village street), asked for the circle you can see in to stay as it always was, and
said yes to the rest. `docs/worlds/shots/steamhollow/` has the pictures; take them again with
`tests/shot_steamhollow.gd -- <dir> <stages>`.

- **The mist is bare paper** (`MistVeil`, `"medium": "ink"`; `assets/ink_mist.gdshader` measures it small,
  `assets/ink_paper.gdshader` paints it in the paper's grain): things far off are paler, then not drawn at all. Lamps are
  drops of colour bled into it. The circle round you is unchanged (`clear_radius` 40, `fade_radius` 150).
- **Colour is kept for warm things**, the hot water and the people; the rest is grey and a little green.
- **The ground is one shader** (`InkGround`, `assets/ink_ground.gdshader`): paper, pale washes, flicks of grass, hot water.
- **Each bathhouse is one painted picture** (`InkHouseView`), baked from its own spec.
- **Everyone is redrawn** by the same step as Underroot (`ScratchLook`, `actor_look.ink`, `assets/ink_actor.gdshader`):
  washes of their own colours and one brush line, heavier on the shaded side.
- **Small things follow:** the bell's ringing is a ring of thin ink, a soaker's ripples are brush strokes, falling leaves
  are dabs (`ambient_life.leaves.dabs`), a felled tree leaves a painted stump (the tree entity's `stump`).
- **Art:** `gates-of-elyra/tools/gen_steamhollow_ink.py` over `tools/inkart/` (name pieces to bake only those). The old
  pixel art is gone, except the glass bell's item icon (HUD and item icons stay as they are in every world).

## How Drifthallow does it (a woodblock print, built)

The owner judged one view first (the west shore of Glasswater), liked it, brightness included, and said yes to the rest.
`docs/worlds/shots/drifthallow/` has the pictures; take them again with `tests/shot_drifthallow.gd -- <dir> <stages>`.

- **Snow is paper that was never printed.** A drift is a cut edge with one pale blue wiped away below it (*bokashi*). Where
  the snow is steep, crests are left out, or it reads as a contour map.
- **Ice is a plank:** one flat blue with the wood's grain in it, deep under the north bank, its cracks left as paper. All of
  the ground is one quad (`WoodGround`, `assets/wood_ground.gdshader`), nothing per frame.
- **Clear ice and the skating round are a second, darker block printed over it** (`assets/dh_clear_ice.gdshader`).
- **The top of the picture is wiped dark to nothing**, as a print's sky is (the vignette's own pass, `atmosphere.bokashi`).
  The light no longer moves through the day.
- **Everyone is redrawn** by the same step as the other two (`ScratchLook`, `actor_look.wood`, `assets/wood_actor.gdshader`):
  flat blocks of their own colours, a bluer block over the shaded side, one carved indigo line, and a sliver of bare paper
  where the colour missed it.
- **What's pressed into the snow is cut into it** (`SnowCut`): footprints, angels, a fox's dive, the line you look back along.
- **Few inks:** blues, a green-black, a brown, the indigo key, and vermilion for small things. On white paper nothing can
  glow, so the paw-prints a fox reads are solid colour.
- **Art:** `gates-of-elyra/tools/gen_drifthallow_wood.py` over `tools/woodart/` (name pieces to bake only those). The old
  pixel art is gone; the bag's item icons keep it, like the rest of the HUD, and the keepsake at home is unchanged.
- **Cost** (desktop, software rendering, the same five places): about 38 ms a frame against 46 for the pixel version, about
  half the draw calls, and about 60 MB more graphics memory. Not measured on the web build or a phone.

## How Stillglass does it (a glass painting, built)

The owner chose the medium, judged one view first (the north bank), and said yes to the whole world, asking only that the
land never come down to a sharp point at the water. `docs/worlds/shots/stillglass/` has the pictures; take them again with
`tests/shot_stillglass.gd -- <dir> <stages>`.

- **Painted on the back of a sheet of glass:** smooth enamel, lit from inside and deeper at its edges, one fine bottle-dark
  line, small wet touches of light. A soft gleam slants across the picture and stays still while you walk (`atmosphere.pane`).
- **The lake isn't painted, it's silver leaf** laid behind the glass in squares, with a gold thread inside its edge. It holds the
  bank's dark, then warm low sky, then pale blue. All of the ground is one quad (`GlassGround`, `assets/glass_ground.gdshader`).
- **One smooth shore.** The lake was four round ponds that met in points. The spec now carries one outline, `shore`, in which
  they melt together, and everything reads that same line: the painted edge, the reflections, the walls, fishing, the
  undergrowth (`PondShape.outline_in`). Any world with overlapping ponds can have one.
- **What's in the water keeps its colour** (`atmosphere.reflections.grey`), but the trees that stand only in the water are
  indigo and silver, so they still look wrong.
- **The lake's night** has stars in silver and gold leaf, and the moon's path as brush strokes (`assets/sg_lake_night.gdshader`).
- **You keep your own warm colours** (`ScratchLook`, `actor_look.glass`, `assets/glass_actor.gdshader`).
- **Art:** `gates-of-elyra/tools/gen_stillglass_glass.py` over `tools/glassart/` (name pieces to bake only those). The old
  pixel art is gone; the bag's item icons keep it, and the keepsake at home is unchanged.
- **The light no longer moves through the day.**
- **Cost** (desktop, software rendering, the same four places): about 34 ms a frame against 49 for the pixel version, about half the
  draw calls, 45 to 80 MB more graphics memory. Not measured on the web build or a phone.

## How Ebbmere does it (watercolour, built)

The owner chose the medium, judged one view first (the lighthouse, at two states of the tide), and said yes to the whole world,
asking that the painted waterline match where the water really is. `docs/worlds/shots/ebbmere/` has the pictures; take them
again with `tests/shot_ebbmere.gd -- <dir> <stages>`.

- **The sea is wet paint moving over a finished drawing.** The paper never moves; the paint does. Foam is bare paper, with
  pigment gathered behind it; behind the retreating edge the sand is still wet and the sky runs into it; each tide leaves a
  ring where it dried. Nothing has an outline, only a loose pencil line, and white is never painted.
- **The painted edge is the true waterline.** In the one view it wandered up to about 40 px, because the wobble was added to
  the sand's height and the flats are nearly level. Now the shader turns depth into px along the sand and wobbles that, by
  about 3. `tests/check_waterline.gd` measures it against `TideField` at six states of the tide: it is 1 to 3 px off on
  average, and 95% of the edge is within 6. So prints, castles, pools and wading agree with what's drawn.
- **Ground and sea:** one shader each (`WashGround`, `assets/wash_ground.gdshader`; `TideLayer`, `assets/wash_tide.gdshader`).
  Shells, weed and flowers lie by how high the sand is (`WashGround._scatter`), and no bush grows under the tide line.
- **Pool creatures are drawn just over the water**, not under it: this paint is thicker than the old water.
- **You keep your own warm colours** (`ScratchLook`, `actor_look.wash`, `assets/wash_actor.gdshader`).
- **Art:** `gates-of-elyra/tools/gen_ebbmere_wash.py` over `tools/watercolor/` (name pieces to bake only those). The old pixel
  art is gone; the bag's bottle keeps it, and the keepsake at home is unchanged. The stranded rowboat moved 22 px south, off
  the edge of a pool.
- **The light no longer moves through the day.** The bench's private evening still does.
- **Cost** (desktop, software rendering, the same four places): about 38 ms a frame against 31 for the pixel version, less than
  half the draw calls, about 30 to 40 MB more graphics memory. Not measured on the web build or a phone.

## How Hollowsong does it (pastel on sandpaper, built)

A travel poster was painted first (commit 34980938); the owner found it a little too close to the other redrawn worlds and asked for
something grittier, like sandpaper. So: **chalk pastel rubbed over dark sandpaper**, judged in one view (the Great Arch), then a yes
to the whole world. `docs/worlds/shots/hollowsong/` has the pictures; take them again with
`tests/shot_hollowsong.gd -- <dir> <stages>`.

- **Nothing is flat and no edge is cut.** Colour stays on the paper's high grains and the dark shows between them
  (`assets/grit.gdshaderinc`, shared by the ground, the cliffs, the cave and the echoes). Edges crumble along the same grains.
- **You can see which way the stick was dragged:** along the rock's bands, down its shade, in long sweeps over the sand.
- **A low sun in the west:** rock lit on its left, violet on its right, long shadows dragged lightly so the sand glints through. One
  sun for the whole world, so **the light no longer moves through the day.** The slabs' private dusk still does.
- **The cliffs** (`CliffView`, `assets/grit_cliff.gdshader`) keep their footprints, heights, tiers and arches: those are the walls
  you bump into and the walls the echoes come off. Each is one quad, and where its bands of rock start is worked out once.
- **An echo is chalk** rubbed on the picture, wearing away as it goes (`EchoRipples.chalk`, `assets/grit_chalk.gdshader`); the wrong
  one is violet with a dark edge. Harp strings and swifts are the same chalk. The cave is `assets/grit_cave.gdshader`.
- **You** keep your own warm colours, with finer grain than the world and a dark rim so you stay easy to find
  (`actor_look.grit`, `assets/grit_actor.gdshader`).
- **The portal's light is turquoise,** the colour of the seeps; its old gold vanished against the sand.
- **Art:** `gates-of-elyra/tools/gen_hollowsong_grit.py` over `tools/gritart/` (name pieces to bake only those). The old pixel art is
  gone; the bag's pictures keep it, and the keepsake at home is unchanged. The layout and every wall are as they were. The
  falling leaves, dust motes and drifting cloud shadows are gone.
- **Cost** (desktop, software rendering, the same five places): about 39 ms a frame against 44 for the pixel version (one place, the
  tall cliffs of the north rim, 48 against 43), a fifth or so of the draw calls in most places, 25 to 30 MB more graphics
  memory. Not measured on the web build or a phone.

## How the Maze does it (embroidered tapestry, built)

A **mille-fleurs tapestry**, the old kind strewn with little flowers, because the maze is already about thread: judged in one view
(the gate), then a yes to the whole world. `docs/worlds/shots/maze/` has the pictures; take them again with
`tests/shot_maze.gd -- <dir> <scenes>`.

- **The cloth:** blue-green woven wool in the corridors, a madder-red panel at the heart, padded hedges worked all over in leaves.
  Past the last hedge the cloth stops: bare linen, with the rest of the pattern still drawn on it.
- **Everything is stitches** (`tools/threadart/stitch.py`): a length of wool, round, twisted, lit by which way it lies. Satin,
  stem and fishbone stitch and French knots are all built from it. Shapes are never filled with flat colour.
- **Floor and hedges are one shader** (`ThreadGround`, `assets/thread_ground.gdshader`): it is told only which crossings of the
  maze's grid a hedge joins, so nothing is baked for the maze itself. The flowers lie in blocks drawn once.
- **Everyone is re-sewn once** (`ScratchLook`, `actor_look.thread`, `assets/thread_actor.gdshader`): each colour's wool lies its own
  way, and a face is worked finer.
- **The twine is real twine**, held down by small stitches, still in each person's colour.
- **The topiary is new**, not the old outlines: a cat and a fox sitting, a rabbit crouched, a bird perched, a wolf standing. Each is
  built of clipped lumps that catch the light, and goes from neat to ragged as it grows out. They look out at whoever comes.
- **The hedge's week:** shoots, honeysuckle in bud and in flower and dog-roses, bigger than the old ones so you notice them.
- **Butterflies** are stitched too (`AmbientLife`'s butterflies can take a `picture`, dyed per butterfly).
- **Art:** `gates-of-elyra/tools/gen_maze_thread.py` over `tools/threadart/` (name pieces to bake only those), in
  `assets/sprites/thread/`. The old pixel art is gone; the bag's and the Use button's pictures keep it, and the keepsake at home is
  unchanged. Every hedge, the way to the heart and every rule are as they were. The light no longer moves through the day, and the
  drifting pollen, falling leaves and cloud shadows are gone.
- **Cost** (desktop, software rendering, the same four places): 50 to 53 ms a frame against 57 to 61 for the pixel version, an eighth of
  the draw calls, about 40 MB more graphics memory. Not measured on the web build or a phone.

## The Ruin, painted by light: THE WHOLE WORLD, and what players get

The owner turned down the engraving (below): it lost the Ruin's dark, moody grey and green, and it showed a pattern in the worlds so
far: **pixel art with an overlay that changes the texture, not a display of its own**. So a medium now has to decide a world's shapes,
light, space and movement, and you and your companion are made for that world, not filtered into it.

Of three sketches (carved stone, painted by light, a cutaway) the owner picked **painted by light**, with more detail and deeper darks. A
test room, then the real Gallery, ran smoothly on their phone, and they asked for the rest. **All of the Ruin is now built:** the wood, the
broken arch, nine halls and the five side rooms. On 2026-12-24, with the players' 3D model in the
game, the owner said to put it live: **it's what everyone gets**. The pixel Ruin still runs underneath, and is what you see if its pictures
can't be fetched.

To see the pixel one: in Developer mode, Menu, Developer, "The Ruin in pixel art" while you're in the Ruin (or start the game with `-- --pixel`).
Pictures: `docs/worlds/shots/the-ruin/lit_*.jpg`, taken by `tests/shot_lit_ruin.gd -- <dir> [scene ...]`.

- **Nothing is drawn; everything is lit.** Each stone keeps only its colour, which way it faces and how high it stands. What each of a
  room's fixed lights (eight at most: the day, the sky, torches, sconces, the brazier, a Rite's glow) does to it was worked out ahead,
  one picture a light, and the shader adds them up as the WORLD has them now: a sconce anyone lights lights the room, and the
  Cistern stays black until its brazier burns.
- **Two lights move,** and are worked out live: a flame a companion carries (or the mote, or the last Warden's lantern), with real shadows of
  pillars and people, a friend's too; and the daylight that goes round the Grove.
- **Standing water is a true mirror** of the wall, the flames and whoever stands by it.
- **Everyone is a 3D model seen by the same camera**, hidden by whatever stands in front. The animals are the game's own
  (`art-src/rig3d`). Their sheets have no colours in them, only which PART each bit is, so every coat comes out of one sheet. 
- **A person is the players' own model**, in their own look: every kind, slider, hairstyle and outfit, running, sitting, fishing. `PlayerSheets`
  makes them a second sheet in a style called "lit": their plain colours and drawn face in its top half, and in its bottom half which way each
  bit of them faces, seen by a second camera in the same studio (`PlayerStudio`, `rig3d_person_code.gdshader`). `figure.gdshader` lights them
  from the two. They keep the proportions and face of the style they chose, but not its lines or patterns (Pixel is drawn as Soft): here the
  room does the shading. `LitFigure` shows whichever picture `PlayerView` picked. People are drawn 1.3 times their usual size, like the animals.
- **What moves in play is drawn the same way** (`figures.py`, `PIECES`): the wards' doors, which sink into the floor, the Warren's blocked
  gaps, plates that go down, the wedge, the lantern, the lilies, the portals.
- **How it sits in the world:** `LitHalls` (`scripts/presentation/lit_halls.gd`) lies over the whole pixel world, which carries on
  underneath; each room is a `LitRoom`, one picture with tall walls, so neighbours overlap. **Going from room to room** (2026-12-24): they are
  drawn in one order that never changes, each blending into the next halfway through the wall between them (`room.gdshader`, `ours`), so a
  doorway looks the same from both sides and no floor changes as you step through. The room you're in has its back wall drawn once more
  on top (`LitRoom.stand`); in a doorway one room's wall goes and the next one's comes by how far through you are, never by a timer, and
  the light on you and your companion passes from room to room the same way (`LitHalls.next_to`, `LitFigure.lit_too`). Pictures are fetched as you come near (a file every few frames)
  and let go far behind you. `LitFigure` draws each person, companion and thing in place of its own sheet (the `lit_body` meta on their
  node). Positions, walls, prompts, the companion's mind and the server don't know. The Ruin's director says how bright each light is
  (`the-ruin.gd`, `_lit_level`).
- **Making it:** `tools/ruin3d/` (Blender's Python module): `halls.py <out> <room>` and `wood.py <out> <part>` bake a room from the Ruin's own seed
  (add `look` for one quick picture), `figures.py` the people, animals and pieces, `pack.py` writes `assets/ruin_light/`. A full bake
  takes 8 to 15 minutes a room. `tools/ruin3d/demo/` builds a page to try it on a phone with no server.
- **Tests:** `test_lit_room`, `smoke_lit_ruin`.
- **No chopping there** (the owner's decision): the wood is part of the picture, so the spec says `"chopping": false`.
- **Known gaps:** what you hold, emotes and gestures are still
  drawn as elsewhere (a lantern does light the room round you). People's own model is seen from 20 degrees up and the room from 47, so they
  look a little more upright than the animals.
- **Cost** (measured on a desktop, at 640x360, walking through all of it): about 0.6 ms of script a frame (3.7 ms in the worst hundredth,
  as a room's pictures come in); 150 to 180 MB of graphics memory over the pixel Ruin at the worst spot (`GONE` keeps it there: rooms far
  behind you are let go). All its pictures are about 40 MB to download. The Gallery alone ran at 60 frames a second on the owner's phone;
  the whole Ruin has not been measured on one.
- **Alpha is a number in these pictures** (water, a fourth light), so their import must keep `process/fix_alpha_border=false`, or Godot repaints
  the floor; `pack.py` sees to it and `test_lit_room` checks.
- **Its download:** rooms are fetched from disk as you walk, so the build can't measure them all from where you arrive; `packs.json` lists them
  (`listed`), in packs of about 8 MB (`the-ruin-more-1`, ...; 46 MB in all), fetched the first time you go there and kept.

## Thimblewick as an ant sees it: the whole garden in real 3D

The owner's idea: you're the size of an ant in a giant garden, seen the way an ant would see it, and not another 3D world like the Ruin.
A flat trial came first (painted plants in the perspective view). They liked being tiny and the big lenses, but found it "a weird mix of 3D
and 2D" that didn't gel, so **they agreed to live 3D for this world, an exception to "no 3D"**. One spot was tried on their phone
("Yeah, this is solid. FPS was 50-60fps.", 2026-12-24), and the whole garden followed. It isn't the Ruin's way: that is baked rooms seen
from above; this is drawn live, at ground level, in sunlight. The owner asked for it in the game the same day.

- **Turned on by the spec:** the `view` block's `"solid": true` (`tools/gen_thimblewick_world.py`, `VIEW`), with the `camera`, the lenses (`eye`) and
  more little `trails` worn in the ground, so you can find your way through grass taller than you.
- **Only the drawing is 3D.** The flat world runs underneath, unseen: walking, the companion's mind, its errand, seats, taps, the HUD.
  `PerspectiveView` keeps the camera (`ViewProjection`), so what you tap is what you see, and makes an `AntGarden` in place of its painted
  ground. Developer mode's inside view (P) still shows the flat garden.
- **`scripts/presentation/ant3d/`:** `AntGarden` ties it together; `AntLand` (pure) says what grows where from the spec's trees and paths;
  `AntPlants` and `AntThings` make the shapes in code (`AntShapes`); `AntBeing` is a person or animal, from the game's own 3D models (the animals'
  thinned to 7,000 triangles by `tools/antart/lighter_animals.py`); `AntFlies` is the butterflies (from flower to flower, off when you come close; their wings are bent by `butterfly.gdshader`), `AntLife` the ants, tea leaves, seeds and rain. Things lying about come from
  `WorldArt`'s own list, so a new prop needs a shape in `AntThings.make` and nothing else (`smoke_ant_garden` fails if one has none).
- **Made as you go:** in patches 7 units (224 px) across, nearest first, a few milliseconds a frame, and let go behind you.
- **Light without engine lights** (`assets/ant3d/light.gdshaderinc`): this renderer draws everything again for each light with shadows. The sun stands
  still, so what it sees round you is drawn once, as depths, and again only when you've gone a good few steps; only you and your companion are
  drawn afresh each frame. This renderer shows colours as a shader gives them, with no curve added.
- **The eye** (`assets/ant_eye.gdshader`): a hive of round lenses over the finished picture, under the HUD. None round you, growing toward the
  edge; 110 to a ring, the size the owner chose.
- **Growing things part** as you push through and wherever they'd stand between the eye and you: each leans over whole, bending evenly
  (`plant.gdshader`), and never sinks into the ground. The cup stops you at its china: a ring of the spec's `fences` as wide as the 3D cup.
- **The camera** rises over your shoulder when the fence is at its back, and looks down into the tea when you sit on the saucer or fish from it. While your companion is
  through the fence, stand still near the gap and the view crouches down to look after it: it roams from place to place in there, nose down or sitting up. It leaves a trail of scent, and whatever of it is behind something glows gold (`scent_through.gdshader`). A step gives you your own view back.
- **Cost:** about 350 draw calls a frame on the web, all told (the one-spot trial had 470). The engine's extra depth-only pass doubled that, so
  `project.godot` turns it off for the game. If a device can't hold 42 frames a second the 3D is drawn a little softer, step by step, and put back if that doesn't help.
- **Two traps:** a MultiMesh with custom data and no colours is drawn black by this renderer; and in anything drawn in number, never `draw_circle`
  (each is its own draw call: the flat trial's shadows once cost 23,000 a frame, and phones closed the page).
- **To walk about in:** `tools/antart/demo/make_demo.py` builds a page with the garden, no server, buttons for the lens size and the frame rate.
- **Memory** (2026-12-25): the first time it was deployed, the game closed itself on the owner's phone. The page had been drawing at two dots to a point with
  small drawing lists; the game did neither, and held 301 MB of graphics memory there against the page's 135. Now `project.godot` sets
  `gl_compatibility/item_buffer_size` to 2048 (every world holds about 23 MB less) and `AntGarden._dots` asks the browser for no more than two dots to a point
  while you're in the garden: 193 MB, as much as the Vale used to. **Measure the real build, not the page:** `tools/packs/play_build.js`.
- **Shadows and browsers:** a browser refuses to draw into a picture that the same shader could also read, even if it doesn't. So the pictures of what the sun
  sees are drawn with shaders of their own (`cast*.gdshader`) on a second skin of each thing (`AntGarden._seen_by`). On a desktop the old way worked, so only
  the browser's console shows it ("Feedback loop").
- **Tests:** `smoke_ant_garden`, with `smoke_thimblewick` and `smoke_thimblewick_living` over the same view.
- **Friends** are drawn the same way, the eight nearest pairs or so. Everyone's model gets simpler the smaller it is on the screen, and simpler still in the
  shadows' picture (`generate_lods` in `player.glb`'s import, `mesh_lod_threshold` in `AntGarden`): five friends' pairs beside you add about 30,000
  triangles, where they used to add 200,000, and about 140 draw calls. `PlayerStudio`, which draws players' sheets for every other world, always
  uses the whole model (`mesh_lod_threshold` 0).
- **Not known yet:** what a crowd there costs on a phone.

## Lanternfold as a paper theatre: THE WHOLE WORLD, live (2026-12-28)

The owner's idea: *everything is paper, the lantern is the only light source and shadows are cast from it.* Of the two trials (coloured
paper, plain white paper) they chose **white**: only the lantern, the screen, the way home's light, lit windows and living things have a
colour of their own; everything else is whatever colour the light is there, from cream by the lantern to violet at the edges.

- **One lamp** (`assets/paper_lamp.gdshaderinc`, read by every material there): how its light goes with distance and what is left where
  it doesn't reach (`ramp.png`), what stands in its way (`vis.png`), and what is cut in its drum (`drum.png`): birds, leaves, moons
  and stars of light that turn slowly over everything and grow as they go. The small lamps don't shine: they are paper too.
- **Real shadows** (`tools/paperart/cast.py`): every tree, post, house and tuft throws its own outline away from the lantern, traced ray
  by ray beforehand: clear through cut-out windows, softer further off. They fall on the things behind too (`tiles.png`, a small picture
  for each). The ring of trees the server plants round the world is in it (`lanternfold_border.json`). The lantern "hangs" higher for
  things further away, or the far wood would be all dark.
- **Whoever walks** throws one live (`PaperTheatre`, `assets/paper_shadow.gdshader`): the same shade as the others, never darkening one twice.
  Toward the cliff they stop at its foot, where the screen's own shadows (the secret) take over. Nothing about the secret, the plays or
  where anything stands has changed.
- **Paper:** crumpled once and smoothed out, so facets catch the low light; sheets with white cut edges; trees are cards with one fold;
  pools are cut down through two sheets to rows of cut waves that rock.
- **People are paper puppets**, drawn from their own 3D model as flat pieces pinned at shoulder and hip (`PlayerStudio`'s `"paper"`
  sheets). Animals have only sheets, so they are recut from those (`assets/paper_actor.gdshader`), with no pins.
- Art: `tools/gen_lanternfold_paper.py`; how to re-cast the shadows when the layout or a picture changes: `tools/paperart/README.md`.
- **No axe works here** (the owner: you fell a tree for wood to make paper, and these are paper already). It also keeps the baked
  shadows true. Trees still give nuts to a picking pole and syrup to a pail: those are settings of their own (`"shaking"`, `"tapping"`).
- `tools/gen_lanternfold.py` (the pixel art's) is still what makes the world's item icons and `data/lf_cutouts.json`.

## The Ruin as an old engraving: ONE VIEW, turned down by the owner

One room (the Gallery) is drawn this way, behind the shot script only. The live Ruin is unchanged.
Pictures: `docs/worlds/shots/the-ruin/etch_one_view.jpg` and `etch_one_view_dark.jpg` (the same room nearly pitch black).

- **There is never a grey:** every shade is cut lines, which swell, cross, or break into dots. Aged paper, sepia-black ink, thin
  hand-tinted washes a little out of register.
- **The dark is more lines, and a flame wipes them back to bare paper.** This would replace the Ruin's grey gloom
  (`MistVeil`, fog `"medium": "etch"`, `set_gloom`; `assets/etch_dark.gdshader`).
- **Everyone is cut by the same step** (`ScratchLook`, `actor_look.etch`): full warm colour, lines across clothes and fur, a clean face.
- Look with `tests/shot_ruin_living.gd -- <dir> etch gallery` (add `dark`). Art: `tools/gen_ruin_etch.py` over `tools/etchart/`.
- **Cost so far** (desktop, software rendering, four places): 54 to 64 ms a frame against 40 to 48 for the pixel Ruin, and about 53 MB
  more graphics memory. To be brought down before it goes live.
- **Not drawn yet:** the other doors, plates, reliefs, ember, brazier, pool, statue, the wood outside, and the small finds on the floor.
