# 🔶 Characters from 3D rigs: the plan (2026-12, Phases 0 to 1b done; Phase 3: all five animals are in the game; the players are too, `docs/player-3d-look-plan.md`; drawing your own companion live is off until the new fox's poses are tuned)

**The ask (owner, 2026-12-19):** make the players and the companion from **3D rigs**, so every character is
consistent and new poses are easy to add. This doc covers the whole path: new rigs, then poses, then the sprite
sheets the game needs. It's also meant to teach, so every 3D idea is explained the first time it comes up
(the glossary is at the end). The owner has a Windows machine with Blender and a GPU, and expects to do some of
the 3D work.

**Owner's go-ahead (2026-12-19):** the recommendations below are accepted (see "Decisions for the owner" for
which ones, and what's still open), plus one change: **the sprites needn't stay 32 px**; doubling them or more
may make everything look better (see "Sprite size" below). **Phase 0 is built** (`tools/rig3d/`), and the **Phase 1 spike is done** (see "Phase 1 results"). The plan
continues with a small **spike** (a throwaway experiment) whose only job is to show whether it looks and feels
right at our size, the same way the 2D rig began.

-----

## 1. What we have today, and the one thing that must not change

| | How it's drawn now | What the game gets |
|---|---|---|
| **Companion** (cat, fox, rabbit, bird, wolf) | Hand-written ASCII pixel maps (`tools/pixelart/animals.py`), facings (`directions.py`), leg cycles (`gait.py`), baked by `tools/gen_pals.py` | `assets/pals/<species>_<variant>.png`: 32x32 cells, 8 motion columns + 16 idle columns, 5 right-handed facings (left mirrored), a fly row for the bird |
| **Players and the game's people** | A parametric **2D** vector rig (`scripts/presentation/rig/`, `RigPerson` + `RigPainter`) drawn **live** from a look (`data/rig/options.json`) in one of five styles | One sheet per look and style (`RigSheets`): 40 px cells, 12 columns (walk 0-7, stand 8, sit 9, lie 10, hold 11) x 3 rows (front, side, back) |

**The sheet is the contract.** Everything downstream reads these sheets and nothing else: `SpriteActor`,
`PalSprite`, seats, shadows, reflections, wading, the world restylers (Nocthollow's glow, Ohmstead's wire,
Glyphfall's print, Glintwold's facets, Clickton's bricks), the creator screen's stills, `CharacterAnchors`,
and `test_character_feet`. **If the 3D pipeline produces the same sheets, the rest of the game doesn't notice.**
That's the main reason this is doable. The plan swaps only *how a sheet gets made*.

The same goes for the **look**: `options.json`, `PlayerLook`, `Server.Look`, `LookEditor` and the creator screen
are the interface. A 3D player is just a new drawer of the same look map. The server doesn't change.

**The important difference:**
- **Companions are a finite set**, so they can be **baked offline** into PNGs and committed, exactly like today.
  The game's runtime doesn't change at all. (Since 2026-12-21 there's one exception, your **own** companion: see "Drawn
  live" under Phase 3.)
- **Players are effectively unlimited** (any colour, any slider, kinds, features, five styles), so they can't be
  baked ahead. Godot has to **render the 3D model into the sheet while the game runs**, the way `RigSheets`
  already draws the 2D rig into an offscreen viewport. Godot is a 3D engine too, so it can do this: a
  `SubViewport` with a `Camera3D` and the model in it, captured pose by pose.

-----

## 2. The shape of the pipeline

```
   Blender (Windows, you)            repo                    Godot
 ┌──────────────────────┐     ┌──────────────────┐     ┌──────────────────────────────┐
 │ model + armature     │     │ art-src/*.blend  │     │ import .glb → a 3D scene     │
 │ shape keys (sliders) │ ──▶ │ (the sources)    │ ──▶ │                              │
 │ actions (poses)      │     │ assets/rig3d/    │     │ COMPANIONS: headless bake →  │
 │ export .glb          │     │   *.glb          │     │   assets/pals/*.png (offline)│
 └──────────────────────┘     └──────────────────┘     │ PLAYERS: Rig3DSheets renders │
        ▲   helper scripts (bpy) I write:              │   the look live into a sheet │
        └── setup, naming check, one-click export      └──────────────────────────────┘
```

**Recommendation: one renderer, Godot's.** Blender is for authoring only. Companions *and* players are rendered
by the same Godot camera, lights and style shaders: the companions in a headless bake (like
`tests/bake_npc_sheets.gd`), the players live. If companions were rendered in Blender and players in Godot,
they'd never quite match, and matching was the point.

Why `.glb` (glTF): it's the standard, open format that carries a mesh, its armature, skin weights, shape keys,
materials and animations in one file. Blender exports it out of the box and Godot imports it natively.

-----

## 3. Who does what

**You (Blender):** the parts that need a human eye. Shaping the meshes, placing bones, painting weights where the
automatic ones look wrong, and above all **posing and timing the animations**, because that's where the feel is.
You don't need to be an expert first. Each phase below starts with a small, specific exercise.

**Me:**
- the conventions (scale, axes, names) and a **checker** that runs inside Blender and tells you what's wrong
  before you export;
- Blender helper scripts (Blender runs Python, `bpy`): set up a correctly configured scene, build blockouts
  (rough stand-in shapes) so you start from something, one-click export;
- everything on the Godot side: import settings, the bakers, the live renderer, the style shaders, tests,
  perf measurements and docs;
- side-by-side comparison sheets (old vs new) at every step.

I can't run Blender from this cloud container. You run my scripts on your machine and commit the `.blend` and
`.glb` files. (A `bpy` package exists for Linux, so a headless check could run here later if we want.)

-----

## 4. The phases

Each phase ends with something to **look at and feel**, and moves on only with your yes.

### Phase 0 — Decide, and get comfortable in Blender

**Built (2026-12-19):** `tools/rig3d/blender/elyra_rig3d.py`, run once per Blender session, adds an **Elyra**
tab to the 3D view's sidebar: **Build mannequin** (a blockout person in the starter look's colours, its armature
with socket bones, colour regions, a `stand` and an 8-frame `walk` action, a ground plane, a light and an
orthographic preview camera), **Preview camera**, **Check** (the draft conventions, in plain words) and **Export
.glb** (to `gates-of-elyra/assets/rig3d/<name>.glb`). The first evening's walkthrough is `tools/rig3d/README.md`:
moving the view, Object, Edit and Pose mode, turning a bone and keyframing it, checking and exporting, and seeing it
in Godot. Tested here with Blender 5.3's `bpy` module: the walk rendered from the front and side, the `.glb`
carries both actions, the socket bones and the regions, and the checker catches a moved armature, a stray
material and an unknown action.

### Phase 1 — The spike: does 3D read at our size? (the gate for everything else)

The biggest risk isn't technical. It's whether a 3D model, shrunk to a sprite, still looks *charming and
readable*. Faces are the hardest part: at today's 1x an eye is a pixel or two. The spike renders at 1x, 2x and
3x (see "Sprite size") so you can see what more texels buy.

- **Build:** one blockout person and one blockout fox, each with a stand, a walk and (for the person) a sit.
  A throwaway Godot scene renders them into cells in **Soft** and **Pixel**, at two or three camera heights.
- **Compare:** side by side with today's sheets, in a world, at real size, on a phone if possible.
- **Measure** (as the 2D spike did): the cost per pose in the web build (WebGL2, `gl_compatibility`), the first
  frame's shader compile hitch, and memory. A posed small mesh should be *cheaper* in CPU than today's 1-2.7 ms
  per pose of GDScript triangulation, but it has to be measured, not assumed.
- **Try the face both ways:** modelled eyes and mouth vs a **face texture** (a small painted image on the head,
  swapped for expressions and eyes shut). My guess: the face texture wins at this size.
- **Outcome:** a yes / no / adjust from you. If 3D doesn't read well, we stop here having spent little.

#### Phase 1 results (2026-12-19)

Built in `tools/rig3d/spike/` (a folder Godot ignores) and `tests/spike_rig3d.gd`; how to run it again is in the
spike's README. Two **blockouts** (rough stand-ins, not designs): the Phase 0 mannequin with a sit pose and a
painted face, and a fox at today's fox's size and build with a trot and an idle loop. Godot loads each `.glb`,
fills every colour region from a palette (as the game would fill in a look), and renders each facing and frame with
an orthographic camera, three flat light bands (cel shading) and an inverted-hull outline. Smooth styles are drawn
4x larger and averaged down. Pixel is drawn at its size and given today's outline.

The pictures, all as a 1920x1080 screen shows the game (3 screen pixels a game pixel), are in `docs/rig3d-spike/`:

| Picture | Shows |
|---|---|
| `person_compare.png` | Today's Soft and Pixel players beside the 3D person at 1x, 2x and 3x, with the modelled and the painted face |
| `fox_compare.png` | Today's fox beside the 3D fox at 1x, 2x, 3x and as Pixel, in all five facings |
| `person_angles.png`, `fox_angles.png` | The camera looking down 0, 20 and 35 degrees |
| `walk.gif`, `fox.gif` | Today's walk, trot and idle beside the 3D ones, moving |
| `in_the_vale.png` | Both pairs set down in a real Vale screenshot |

**What it showed:**
- **2x and 3x read well; 1x doesn't.** At 1x a smooth 3D figure is blurred on a 1080p screen. At 2x it's clean, and
  at 3x it's crisp (the eyes and smile are plain). That agrees with the sharper-at-the-same-size decision. A 3x
  companion is a visible step up from 2x.
- **The painted face reads better than the modelled one.** Modelled eyes become two dots. The painted face keeps
  eyes with a highlight, blush and a smile, and it can swap for expressions and closed eyes for free. **Neither
  shows an eye in profile.** At this size a face has to be designed for the side view too (2D art cheats by
  placing the eye further round), so the face image needs a profile eye, or the head a second, side-facing face.
- **The camera angle:** at 0 degrees it looks like today's flat front, side and back. 20 degrees shows a little of
  the top of the head and gives depth without changing how the figure reads. At 35 degrees heads crowd the body
  and the fox's back view turns into a blob. 20 degrees, or a little under, looks right for this game.
- **Motion and turning are where 3D wins.** The trot and the walk move legs, arms and tail together, and the five
  facings always agree, because the model turns rather than being redrawn. The idle loop (a breath, a tail swish,
  an ear flick) came from a few lines of keyframes.
- **Pixel from 3D isn't solved.** At 1x the cel bands break into specks and the outline doubles up. At 2x it looks
  good, but a 2x pixel sheet shown on a 1080p screen is scaled by 1.5, so its pixels come out uneven. Pixel needs a
  treatment of its own (fewer bands on small parts, a clean-up pass), or it can stay on the 2D rig.
- **Next to the world, the blockouts look softer and darker than the pixel art round them.** Today's fox has a big
  cream face and chest and a strong outline. The 3D fox has neither yet. That's design and shading work (Phase 3),
  but it's the thing to watch: the rigs have to look like they belong in these worlds.
- **A gotcha for the real pipeline:** Blender's glTF exporter leaves out a pose whose bones never leave their rest
  pose (so `stand` arrived empty), and a pose only sets the bones it moves. The renderer must reset the skeleton to
  rest before every pose. The checker should also warn about an action that will be dropped.

**What it costs** (one frame per pose, as a real renderer would draw it):

| | Desktop (software OpenGL) | Web (headless Chromium, software WebGL) | Today's 2D rig, web (step 1's spike) |
|---|---|---|---|
| CPU to set one pose | about 0.05 ms | about 0.1 ms (the browser timer's resolution) | 1 to 2.7 ms on desktop |
| CPU for a whole person sheet (30 poses) | 1.5 to 1.9 ms | 3 to 9 ms | 35 to 83 ms |
| CPU for a whole fox sheet (125 poses) | 6 to 7 ms | 13 to 14 ms | (baked offline today) |
| Frame time while building | 4 to 8 ms | 16.5 ms: held at 60 fps throughout | |
| First frame (shaders compiling) | 0.1 to 0.5 s | 0.34 s | |
| Loading a `.glb` | 5 to 7 ms | 6 to 41 ms | |

So setting poses costs about a tenth of today's 2D rig, and the drawing fits in a frame even on software WebGL. The
one real cost is the **first frame, when the shaders compile**: up to half a second, so they must be warmed up on the
loading screen. Antialiasing by 4x MSAA or by drawing 4x larger cost about the same here. **Not measured:** a real
phone's GPU (software rendering here says little about it), and memory, which follows the sprite-size table.

**The owner's look (2026-12-19):** the 3D 1x is just blurry, and the 2x and 3x look **a little too detailed**:
the owner prefers the **simpler form of the pixel art**. 3D is still wanted, as the way to make poses easy, but its
output should look like today's simple pixel art rather than like a smooth render. So the open problem the spike
found (Pixel from 3D, below) becomes the main question for the next step.

**No longer so (owner, 2026-12-23): all five styles stay**, each drawn from the 3D model (`docs/player-3d-look-plan.md`). What follows is
the record of the earlier decision.

**Decided (owner, 2026-12-20): the pixel look is for players too, and replaces every style.** Soft, Button,
Storybook and Inked go; everyone (players, the game's people and the companion) is drawn as simple pixel art
rendered from the 3D rigs. Nothing in the game changes until the switchover (Phase 8), which will then also need:
the `style` field in the look rules (`options.json`, `PlayerLook`, `Server.Look`) reduced to one or dropped, the
creator screen's Style tab removed, step 6's style unlocks dropped, and the world restylers checked on the new
sheets. Pixel art is crisp at 1x (it's shown with hard edges, each pixel a 3x3 block on a 1080p screen), so the
"2x players, 3x companion" density idea gives way to 1x, unless the next test shows otherwise. **Next: a second
test (Phase 1b)** of turning the 3D render into clean pixel art.

#### Phase 1b results: the pixel look from 3D (2026-12-20)

The same blockouts, rendered so that the result is pixel art rather than a shrunken picture. Instead of colours the
renderer writes a **code** for each pixel, drawn at 4x: which tone it is (a fixed list of flat colours per region,
today's own for the fox), how far from the camera it is, and how much it matters (eyes and nose count most). Then:

1. **Vote down to 1x.** Each 4x4 block becomes the tone most of it holds, with the eyes and nose counting six times,
   so a small eye survives instead of being outvoted by the skin round it.
2. **Clean up.** A lone pixel of a tone becomes its neighbours' tone; a hole inside the figure is filled.
3. **Inside lines.** Where one part overlaps another (an arm over the body, the far legs behind the near ones), the
   farther pixel gets the line colour, so the parts stay apart.
4. **Outline,** by today's Pixel rule (the darkest neighbour, darkened).

There is no lighting at all: the tones are flat, as today's pixel art is.

| Picture | What it shows |
|---|---|
| `docs/rig3d-spike/pixel_fox_compare.png` | Today's fox beside the 3D pixel fox (camera at 20 and 0 degrees) and the first try |
| `docs/rig3d-spike/pixel_person_compare.png` | The same for the person, today's Pixel style first |
| `docs/rig3d-spike/pixel_how_its_made.png` | The four steps, one frame each |
| `docs/rig3d-spike/pixel_walk.gif`, `pixel_fox.gif` | Walking and trotting through the facings |
| `docs/rig3d-spike/pixel_in_the_vale.png` | Today's pair and the 3D pair standing in the Vale |

What it shows:
- **It reads as pixel art.** Clean single-colour areas, a one-pixel outline, no specks and no blur: the first try's
  problems are gone. The person sits next to today's Pixel style without looking out of place, and walks and sits with
  no extra drawing.
- **The fox's shape is right; its markings aren't yet.** The blockout has only a small cream muzzle, so it reads as
  all orange next to today's cream-faced fox. That's modelling (Phase 3: cream face, chest and belly regions), not the
  pipeline.
- **Small details need cheating, as a pixel artist cheats.** The eyes had to be made bigger and set further round the
  head than a real eye to show at all. In profile the eye still sits as a notch on the edge of the face; the real head
  will need its eye placed for that view. The vote's weights are the knob for this.
- **Camera 0 or 20 degrees:** both read. 20 degrees shows a little of the top of the head and the fox's back; 0 is
  closer to today's straight-on drawings. Recommended: 20, as before, but it's a matter of taste.
- **In the game** the four steps would be a shader pass or two on the GPU (each looks only at a pixel's neighbours),
  after the same 3D draw the cost table measured. Not built or timed yet.

**A correction to the Phase 1 pictures:** the first spike's colours came out darker than they should, because of a
colour-space mistake in its shaders (a "source colour" hint that converted the colours once and never back, under the
renderer the web build uses). It's fixed, and the Phase 1 pictures have been re-rendered. Part of "softer and darker
than the pixel art round them" was that bug.

**For the owner to look at and decide:** whether the pixel look from 3D is good enough to go on to Phase 3 (the real
fox), and the camera angle (20 degrees recommended). The face and density questions from Phase 1 fall away with the
pixel look: the eyes are pixels, and it's 1x.

### Phase 2 — The contract (written once, so nothing drifts)

`docs/rig3d-conventions.md`, plus the Blender checker that enforces it:

- **Scale and origin:** 1 Blender unit = a fixed number of game pixels. The **feet stand on the origin**, as the
  game already requires (`CharacterAnchors`, `test_character_feet`). Forward is one fixed axis. Blender is Z-up
  and Godot is Y-up; the glTF exporter converts that, and the checker makes sure nothing is rotated by hand.
- **Bone names**, including **socket bones** that aren't part of the body but mark places: `hand.R`, `grip`,
  `shoulder`, `head_top`, `middle`. Then `CharacterAnchors` and `PlayerView.anchor_y` read real positions from the
  pose instead of hand-tuned numbers.
- **Actions** (Blender's name for an animation clip) with fixed names and frame counts: `walk` (8),
  `idle` (16 for animals), `stand`, `sit`, `lie`, `hold`, `trot`/`hop`/`fly` for the animals.
- **Colour regions:** every part that a look can colour (skin, hair, top, bottom, shoes, accent, belly, coat) is a
  named **material slot**. Godot fills each slot with the look's colour, so any colour works with no new art.
- **A pose manifest** (`data/rig3d/poses.json`): which action becomes which sheet column, at which frames. Adding
  a pose later means a new action and one line here.

### Phase 3 — The companion animals first

Why first: it's a **finite set**, baked **offline**, with **no runtime cost change** and **no server change**.
It tests the whole pipeline on something small before players, which are harder.

1. **Fox** first (it's on the loading screen and the icon). Mesh, armature, weights, coat as colour regions
   (base, dark, cream chest and tail tip, eyes).
2. **Poses:** an 8-frame walk or trot, the 16-frame idle loop (a breath, a tail swish, a blink), standing.
   These replace `gait.py`'s hand-coded shears with real leg cycles.
3. **Bake:** `tests/bake_pal_sheets.gd` (headless Godot) loads the `.glb`, turns it to each of the five facings
   (the camera turns, not the art, so all facings always agree), renders every column and writes
   `assets/pals/fox_<variant>.png` in **today's exact layout**. Coat variants are colour sets, so one model gives
   every variant.
4. **Check:** `test_character_feet`, the size order (a wolf over a fox over a cat, ~1.0 / 0.85 / 0.75 / 0.7 /
   0.6), and the first-meeting flock (`EncounterPal`) and the daemon shifts all use the same sheets.
5. Then the cat, rabbit, wolf and bird (with its fly row). The native creatures of the other worlds stay as
   they are unless you want otherwise.

#### Phase 3 progress (2026-12-20)

The owner approved going ahead, with the camera at 20 degrees, and had run the Phase 0 evening (the mannequin is
in `art-src/rig3d/`). Built:

- **The contract** (most of Phase 2, written as the fox needed it): `docs/rig3d-conventions.md`. The pose manifest
  is a kind's bake description, `gates-of-elyra/data/rig3d/<kind>.json`, rather than one shared file.
- **Kinds in the Blender tool:** **Build fox** beside Build mannequin; **Check** reads the armature's kind and checks
  that kind's bones, regions and poses.
- **The fox** (`art-src/rig3d/fox.blend`, `assets/rig3d/fox.glb`): see "The fox, second pass" below. (The first was
  sized from today's sheets and built of separate balls and cylinders, each stuck to one bone.)
- **The baker:** `tests/bake_rig3d_codes.gd` renders the code sheet, `tools/rig3d/bake_pals.py` finishes it into
  today's exact layout, once per coat (red, arctic, grey: today's colours). About 3 seconds for all three.
- **Two fixes to the Phase 1b finish:** no shading on the body (today's fox has none); and an inside line only
  where two different tones meet, unless a region asks for its own (the legs), because a pixel artist doesn't draw
  a line where the crown passes behind the ears.
- **The comparison tool:** `tools/rig3d/compare_pals.py`.

("Today's" fox, here and in the pictures, is the one the game had before 2026-12-22.)

| Picture | What it shows |
|---|---|
| `docs/rig3d-phase3/fox_compare.png` | Every coat: today's sheet above the baked one |
| `docs/rig3d-phase3/fox_trot.gif`, `fox_idle.gif` | The five facings moving, today's above the new |
| `docs/rig3d-phase3/fox_in_world.png` | Both standing in the Vale |

Checked with the first fox: with the baked sheets put in the game, the whole test suite passes, `test_character_feet` included (the
feet sit on today's row). They were then taken out again until the owner said the fox was right (it went in for good later: "In the game", below).

**The fox, second pass.** The owner asked for realistic proportions and movement first, colour later. The body was
started again:

- **One continuous skin** (`tools/rig3d/blender/elyra_sculpt.py`): the body is described as measurements (how wide
  and deep it is at points along the trunk, neck, legs, brush), melted together and wrapped in one mesh of about
  23,000 quads, so it bends instead of coming apart. The other animals can use it too.
- **A real fox's measurements** (`elyra_fox.py`, in metres): 0.40 m at the shoulder, a deep narrow chest, slim legs, the
  hock high and back, a 0.4 m brush.
- **A skeleton like a fox's:** three spine bones, a shoulder blade that swings, four bones to a leg down to the toes, five in
  the tail. Weights are Blender's automatic ones, evened out (`even_weights`), so a left leg never pulls the right side.
- **Movement solved from the paws up:** each paw's path is set (down, it moves back at the ground's own speed; up,
  it folds and reaches) and the leg's joints are worked out to meet it. A `trot` (diagonal pairs, 8 frames), a new
  `walk` (four beats, 8 frames; not baked yet) and the `idle` (breath, a look aside, an ear flick, a blink).

| Picture | What it shows |
|---|---|
| `docs/rig3d-phase3/fox2_angles.png`, `fox2_skeleton.png` | Six angles in clay; the bones inside it |
| `fox2_trot.png`, `fox2_walk.png` | Every frame, from the side |
| `fox2_trot_side.gif`, `fox2_trot_front.gif`, `fox2_walk_side.gif`, `fox2_idle.gif` | Moving |

Measured: planted paws never slide or sink.

**Third pass (the owner's notes: the back legs, and double the pixels).**

- **The back legs** were steered by the paw alone, which let the thigh swing up level (86 degrees from hanging) and the hock go
  straight (a 0 to 11 degree bend) as the leg came forward. Their swing is now steered by the joints (`HindSwing`): the thigh
  stops at about 54 degrees and the hock stays bent 30 to 65 all the way round. The walk had the same fault and got the
  same cure.
- **Twice the pixels:** a kind's `density` is sheet pixels per game pixel (2 for the fox), and `cell` is in game pixels,
  now 40 wide so the brush isn't cut off. Cells are 80x64 sheet pixels. The fox is the same size in the world.
- **Before it can go in, the game needs two things:** to read a cell size and density per species (`PalSprite` has the
  pieces: `frame`, `scale`; `TrottingFox` and `data/pals.json` assume 32), and a way to draw 2 sheet pixels to the game pixel
  evenly: on a 1080p screen each is 1.5 screen pixels, so plain nearest sampling makes some fatter than others. A small
  shader that blends only the edge pixels fixes that; the pictures here are drawn that way. (Built since: "In the game", below.)
- **The owner's look (2026-12-22):** the legs are right. **The front and back views stay straight on**: turning the model
  25 degrees for them, to show some flank, was previewed and turned down.
- **Then: markings, with the shape left alone** (the owner's choice over a wider body). A red fox's: white cheeks, throat,
  chest, belly and tail tip, dark stockings and ear backs, a deeper stripe down the back (`regions_of`). The head and the
  brush are the coat's colour but regions of their own, so the baker draws a line where one passes in front of the body;
  `line_step` in the kind's tones sets how small a gap counts. The eyes and nose are a touch bigger, so both eyes survive at
  this size whenever the face is toward you. The arctic and grey coats fill the same areas from their own colours.
  Pictures: `docs/rig3d-phase3/fox2_front_back.png`, `fox2_colour_angles.png`, `fox2_coats.png`. The owner is happy with these, and with the back view as it is.

**In the game (2026-12-22).** Everywhere a fox is drawn it's this one: your companion, friends' companions, the wild
ones in the Vale, the first meeting, the loading screen, the icon. `docs/rig3d-phase3/fox_in_game.png` shows it in seven worlds.

- **A species says how its sheet is laid out** (`data/pals.json`): `cell` (game px), `density` (sheet pixels to a game
  pixel) and `stand_col` (the column it stands still in; a rig's motion frames are all mid-stride). `PalView` turns
  those into the frame and draw scale everything else already used, so most of the game needed no change. The other
  four animals have none of them and are drawn exactly as before.
- **Even pixels:** `CrispPixels` + `assets/crisp_pixels.gdshader`, one material shared by every such animal, one
  texture read. A world with its own way of drawing visitors (bricks, linework, facets, fine print) still wins.
- **Read by hand, so fixed by hand:** the HUD's and menu's portraits and Bobbledown's bubbles
  (`PalView.portrait_rect`), Lanternfold's silhouettes (read at game size), Clickton's bricks (built at game size).
- **The loading screen's three stages** (`gen_loading.py`, `TrottingFox`) use the new fox, at 2x, so each sheet pixel is
  one canvas pixel.
- **In a world with its own medium** (Underroot, Steamhollow, Drifthallow, Stillglass, Ebbmere, Hollowsong) the finer sheet is
  redrawn like any other: `ScratchLook` reads its `density`, and `CrispPixels` leaves those worlds' actors alone. The wolf's
  and the cat's sheets came out wider than a phone's textures can be, so a wide one is folded into two bands
  (`ScratchLook.layout`, `PalSprite.cell_at`). `docs/rig3d-phase3/in_the_mediums.png` shows all five in all six.
- **All five were baked once more when this met main,** whose baker poses the model at Blender's own 24 frames a second (30
  before, which blurred the in-between ones). About 5% of the pixels moved; the animals and their coats are the same.
- **`gen_pals.py` leaves any species with a `density` alone**; `bake_pals.py --install` refuses if the registry's
  layout and the kind's disagree.

**Drawn smooth, like the players (2026-12-27).** The owner asked for animals that "don't look as pixel-y, similar to how the
player looks". All five now have the players' **Soft** finish, from the same models, poses, coats and cells: flat colour,
one darker shade, a thin dark-brown line, smooth edges (`tools/rig3d/soft_pals.py`; a kind asks for it with `"finish"`).

- **How it's made:** the baker renders two facts for each of 4x4 points in a sheet pixel (which colour it is, and how far it is
  turned from the light and how deep), and the finish draws from those and averages them. Lines fall round the outside and
  where one part passes in front of another, never between two markings on one skin.
- **The eyes are drawn nearly twice as big** as the model's, or they'd be lost. No glints: at this size they looked like frowns.
- **In the game** a species is marked `"smooth": true` in `data/pals.json` and is simply filtered; `CrispPixels`' shader is now only for a
  person in Pixel. Worlds that redraw everyone do it from these sheets.
- **The loading screen's fox** is baked finer (`"big"` in `data/rig3d/fox.json`, `assets/loading/fox_trot.png`), because it's shown large.
- **Download:** smooth edges cost about 0.75 MB more for all five (1.2 MB against 0.5), even at 96 colours a sheet.
- Everyone's animals look like this whatever style their player wears. The native creatures of other worlds are as they were.
- **The cats' walk:** a wandering cat's legs went about four strides a second and changed gait 20 times a second, because the server
  moves it in ten small steps a second and its speed was read between them. `PalView` now goes by its average pace, and a cat
  trots from 20 px/s instead of 40. Under two strides a second, like the others (`test_stride_clock`).

**No more sliding paws (2026-12-22).** The legs used to keep their own time (10 frames a second) whatever the speed, so
the ground slid by under them: a stride of the trot covers 17 px and your companion walks beside you at 118 px/s.

- **The legs follow the ground covered,** not a clock. While a paw is down it goes back exactly as fast as the animal
  goes forward, so a gait's stride is its paw's travel over the share of the stride it is down (`Gait.stride()`); the
  game is told each one (`gaits` in `data/pals.json`) and pure `StrideClock` (`scripts/world`) turns the legs over by
  distance. `bake_pals.py --install` refuses if the two disagree.
- **A run.** At 118 px/s the trot would need seven strides a second, a blur; a real fox changes gait instead. So the rig
  has a gallop, 39 px a stride (three a second beside you), taken up at 72 px/s and dropped under 60. It's 8 more
  columns at the end of the sheet; the trot and idle are unchanged. The hand-drawn animals keep their clock until
  they're rigged.
- `docs/rig3d-phase3/fox_stride.gif`: before and after, at half speed. Tests: `test_stride_clock`.

### The wolf (2026-12-22): approved, and in the game

The fox's skeleton, gaits and poses moved into `blender/elyra_quadruped.py`, so the wolf (`blender/elyra_wolf.py`) is mostly
measurements: a grey wolf's, at about 1.4 times the fox's height at the shoulder. Long legs, a deep narrow chest, a full
ruff, a broad head with a blunt muzzle and short ears, and a tail that hangs. It trots, walks, runs (53 px a stride) and idles.

- Its cell is 44x36 game pixels (the fox's is 40x32).
- Today's four coats (grey, black, brown, white) are spread over a wolf's markings: a dark cape, pale cheeks, throat and
  belly, paler legs. The black one has amber eyes, because dark ones vanish on it.
- The mask and the ears are regions of their own, so the baker can draw a line between the muzzle and a chest of the same
  colour. Without it the face disappears from the front.
- Pictures in `docs/rig3d-phase3/`: `wolf_facings.png` (beside today's wolf and the fox), `wolf_coats.png`,
  `wolf_shape.png`, `wolf_moving.gif` (about half speed), `wolf_idle.gif`.

**In the game.** Everywhere a wolf is drawn it's this one, in all four coats; `docs/rig3d-phase3/wolf_in_game.png` shows it.
It trots, then runs from 80 px/s (back under 68). What it needed beyond its entry in `data/pals.json`:

- **Emotes over its head:** `CompanionView._head_y` assumed a 32 px cell; it now asks `CharacterAnchors` where the head is.
- **Under a table** (Lingerlong): face on, the new wolf and fox are so narrow that the table's leg hid them. Tucked
  under, they now stand side on (`CompanionView.is_tucked_under`, `_side_on`), your friends' too.
- Lanternfold's puzzle still only takes a bird's shadow, and the wolf fills its part on the night the bill asks for one
  (checked for all four of its plays). The Maze's topiary is its own art, so it hasn't changed.

### The cat (2026-12-22): approved with tabby markings, and in the game

`blender/elyra_cat.py`, from a house cat's measurements: a wide round head with a flat face, a long low back, folded legs,
a slim tail. It shares the skeleton, the way a paw reaches its place and the trot with the fox and wolf, and has poses of
its own for the rest:

- **Walk:** four soft beats, the shoulder blades sliding, the head level as if carried on a string, the tail straight up
  with its tip hooked over (how a cat greets someone). The fox and wolf only trot and run in the game; the cat walks
  when slow, then trots, then runs. `StrideClock` already took any number of gaits; strides 8.9, 15.0 and 39.1 px.
- **Run:** a bound, the hind paws landing nearly together, the back bending far more than a dog's.
- **Idle:** the tail low with only the end curled up, swinging slowly and flicking once; a look aside, one ear turned
  back, and a slow blink.
- The head is about 15% bigger than life, or the face has too few pixels to read. The tail is modelled straight out behind
  (`tail_out`), since it is mostly held up.
- `kinds/cat.json`: a 40x36 cell, 40 columns (walk, idle, run, trot), today's four coats. The black one has yellow-green eyes.
- Pictures in `docs/rig3d-phase3/`: `cat_facings.png` (beside today's cat, the fox and the wolf), `cat_coats.png`
  (tabby markings beside plain coats), `cat_shape.png`, `cat_moving.gif` (about half speed), `cat_idle.gif`.

**Second pass (owner's feedback):** the body showing behind the hind legs is gone (the rump ends where the thighs do, and the
tail leaves from there; the legs didn't move), and the neck and throat are slimmer. `cat_before_after.png` compares the two.

**In the game.** Everywhere a cat is drawn it's this one, in all four coats; `docs/rig3d-phase3/cat_in_game.png` shows it.
It walks, trots from 40 px/s (back under 32) and runs from 70 (back under 58). What it needed beyond its entry in
`data/pals.json`:

- **How high its head is:** the game measured that from the front view, where this cat's tail stands over its head, so
  hearts floated too high. A species can now name the facing to measure from (`"head_row"`, read by `PalView.head_top`).
- On a chair at Lingerlong it fits as it is. Lanternfold's puzzle still only takes a bird's shadow, and the cat fills its
  part on the night the bill asks for one.

### The rabbit (2026-12-22): approved, and in the game

`blender/elyra_rabbit.py`, from a wild rabbit's measurements: a round arched body, heavy folded haunches, long hind feet
that lie flat, small front legs, tall ears, a puff of a tail. Same skeleton as the others, but none of their gaits: a rabbit
neither walks nor trots.

- **Size (2026-12-23, owner: it was about as big as the cat):** about three quarters of what it was, by `SCALE` in
  `elyra_rabbit.py`: 17.5 px nose to tail beside the cat's 26. Everything else follows from that number except its strides and
  speeds in `data/pals.json`; the baker refuses to install a sheet whose strides don't match.
  `docs/rig3d-phase3/smaller_rabbit_and_bird.png` shows both before and after.
- **Hop** (12.0 px a hop) when it's slow: both hind feet land and push together, the front paws catch it, the ears nod a beat
  late. **Run** (29.8 px a bound) to keep up: the same leap, long and low, the ears laid back. In the game it takes up
  the run at 44 px/s and drops it under 36.
- **Idle:** quick breaths, a twitching nose, one ear turning to listen and then the other, a look aside, a blink.
- The head is about 13% bigger than life, so the face reads. A 36x32 cell (its longest bound needs the width), today's four coats with a white tail, pale ear
  linings, chin and belly, and dark backs to the ears.
- **Skin by part (2026-12-22, after the owner's feedback that the stomach and back legs looked wrong in the run).** Blender's
  automatic weights go by the nearest bone. A crouching rabbit's shins lie right under its belly, so the shins owned most of
  the back of the belly and dragged it along with the feet. The rabbit now says which bones move which of the shapes it is
  sculpted from (`PARTS` in `elyra_rabbit.py`, `elyra_sculpt.part_weights`): the belly follows the trunk, and the haunch
  slides over it. Its thighs also swing through hanging lower, and its feet clear the ground all the way. The fox, wolf and
  cat keep Blender's weights and rebuild exactly the same.
- Pictures in `docs/rig3d-phase3/`: `rabbit_facings.png`, `rabbit_coats.png`, `rabbit_shape.png`, `rabbit_moving.gif` (about
  half speed), `rabbit_idle.gif`.

**In the game.** Everywhere a rabbit is drawn it's this one, in all four coats (`rabbit_in_game.png`): beside you, wild in the
Vale, slipping through Thimblewick's fence, on a chair at Lingerlong, rebuilt in Clickton's bricks. Its head is measured from
the side (`"head_row"`), where its ears stand tallest. Lanternfold's puzzle still only takes a bird's shadow, and the rabbit
fills its part on the night the bill asks for one.

### The bird (2026-12-22): approved, and in the game

`blender/elyra_bird.py`, from a bluebird's measurements: an egg of a body, a big round head, a thin beak, a long narrow
tail and thin legs. First about as big as the bird it replaced, then made smaller (2026-12-23, owner: it was about as big as
the cat): 70% of that, 14 px beak to tail, the smallest of the five and still far larger than life. It shares the posing
tools with the four-legged animals (`Animal` in `elyra_quadruped.py`) but has its own skeleton.

- **Two pairs of wings.** Folded and open wings are different shapes (the feathers slide over each other), and one mesh
  bending between them crumples. So the bird wears both, and every pose shrinks one pair to nothing inside the body, the
  same trick as a blink. In Blender's rest pose you see both at once. That is on purpose.
- **An open wing is two bones,** the arm and the hand. Coming down they are flat and broad; going up the wrist folds and
  the hand lags behind.
- **Three movements:** a **hop** (8 frames, the head level, the tail pumping), a **wingbeat** (8, feet tucked away) and an
  **idle** (16: it looks aside and cocks its head in quick jerks, as birds do, flicks its tail, blinks).
- **It flies in all five directions.** Today's bird has one flying picture, seen from the front, whichever way it goes.
- **Four coats,** today's four birds with real markings: raven, sparrow, dove (pink legs), bluebird (orange breast).
- The cell is 40x40 game pixels, for the spread wings.
- Pictures in `docs/rig3d-phase3/`: `bird_facings.png`, `bird_coats.png`, `bird_shape.png`, `bird_moving.gif`,
  `bird_idle.gif`.

**In the game** (`bird_in_game.png`). Flying is one of its gaits (`"gaits"` in `data/pals.json`), so it uses the same five
facings as everything else and the old one-off `fly_row` is gone:

- **It flies at any real pace** (from 13 px a second) and hops only when pottering slower than that.
- **Its wings beat by time,** 2.5 beats a second (`"beat"`), not by the ground it covers: nothing touches the ground, so
  nothing can slide, and a slow bird mustn't flap in slow motion.
- **It takes off and lands** over about a fifth of a second (`"rise"`, `StrideClock.height`) instead of jumping up 5 px.
- **Lanternfold's mural** is a flock in profile now, cut from the new flying bird, and the gap is where the shadow really
  falls: the mural used to place its birds by the bottom of their cell, a little above the shadow that fills it. No other
  animal's shadow comes near fitting (the rabbit is closest at 0.30; it needs far more).
- **Emotes** sit over the companion's head wherever it is: in the air, or perched on a table or chair (they used to be drawn
  over a perched animal's body).

**Payoff here:** the asked-for poses that were never built become cheap: the sniffing pose, A-3's small idle
acts, carrying, lying curled up against you.

#### Drawn live: your own companion (2026-12-21; off for now)

**Off since the new fox came in (2026-12-22, the owner's yes).** This was built for the first, rounder fox. When the two
pieces of work met, the owner chose to keep the realistic fox and to bring drawing it live back afterwards. Until then
your own fox is drawn from its sheet, like everyone else's (`live_body.enabled: false` in `data/companion.json`).
Everything below describes how it works when it's on. Everything it needs is still there and still tested, and Developer
mode can still switch it on to look at. To bring it back:

1. **Tune the poses** (the `live` block of `data/rig3d/fox.json`). The new skeleton has every bone the old one had, but
   its legs have two more joints each, its back three, and its tail five, so sitting, lying and bowing need new numbers.
2. **Draw it at the sheet's detail:** `LiveRig` draws one picture pixel to a game pixel; the sheet now has two.
3. **Measure `gaps` again** and compare with the sheet (`tools/rig3d/check_live.py`).
4. **Agree on the side view:** live, its head turns 24 degrees toward us; the new sheet is a strict profile.
   `test_live_pose` compares the two again as soon as `enabled` is true.
5. **Put its model back in the web download:** `export_presets.cfg` leaves `assets/rig3d` out of the Web build while
   nothing draws from it (the new fox's is about 870 KB).


**Owner's decision (2026-12-21):** your own companion is drawn **live** from its 3D model while you play. Everyone else's
companion, the ambient animals and the first-meeting flock stay on sheets. **On since 2026-12-22**, when the owner had
seen the fox and said yes.

**Why.** A sheet only holds poses made ahead of time, and they multiply: every turn of the head, times every tail, times
every facing. The companion's mind already decides things no sheet could show: what its eyes are on while it walks, how
glad or unsure it is, that it's listening. Drawn live, its pose is worked out from those as they happen, so they show in
its body. It's worth it for the one companion you spend the whole game beside, and one is cheap.

**How it works.** Three parts, and none knows the inside of the next:

| Part | What it does | Where |
|---|---|---|
| **The pose** (`LivePose`) | Plain facts in (its speed, where its eyes are, its mood, what it's doing), twenty **dials** out (how far it's sitting, which way its head is turned, where its tail is). Pure logic, tested without a screen | `scripts/world/live_pose.gd` |
| **The bones and the picture** (`LiveRig`) | Turns the dials into bones, the way `data/rig3d/<kind>.json` says, and draws the model by the baker's own steps (tones at 4x, the vote, the clean-up and outline), on the graphics chip, in three tiny offscreen pictures | `scripts/presentation/rig3d/live_rig.gd`, `assets/rig3d_code.gdshader`, `rig3d_vote.gdshader`, `rig3d_finish.gdshader` |
| **The hook** (`LiveBody`) | Asks for a new pose when one is due and gives `CompanionView` the picture in place of its sheet | `scripts/presentation/rig3d/live_body.gd` |

Two rules it keeps. A pose is **only ever a picture**: called while it's lying down, it is walking in the same moment,
whatever it looked like before. And it's drawn like **pixel animation, not film**: a dozen poses a second, every dial moving
in steps, so nothing shimmers and a companion standing still is hardly redrawn.

**What shows now**

- Its head follows its eyes while its body walks on: it checks on you, minds the road, then looks again, and looks up at
  you when you're close. Standing, a glance is only its head; if it keeps looking, its body comes round to stand easily.
- When it means to stay it sits down. Its mind knows when it next plans to potter off (`CompanionBrain.staying_for`), so it
  doesn't sit only to get up again. Resting, it lies down by way of sitting, and has a good stretch after a long rest.
- Its tail and ears carry its mood: up and wagging when it's glad, low when it isn't, ears back when it's unsure or a pet
  wasn't welcome.
- A dash round you ends in a play bow. On point it lifts a paw and holds its tail out. Listening, it cocks its head.
- Small life of its own: breath, blinks, an ear flicked now and then, a slow blink at you when all is well.
- It keeps its face to us where it can. It doesn't settle with its back square to the viewer. And looking at something
  to its side, its head is drawn 24 degrees toward us, as anyone draws a profile, because a true one hides its eye (its
  sheet does the same, so a friend sees the same fox). What's really behind it, it really looks at, and pointing or
  listening it hardly bends the truth, since there the direction is the message.

**Finer choices, open for review:** all of the above, and every number in the `live_body` block of `data/companion.json`
(1 to 3 s of standing before it sits, if it means to stay 3 s more; a neck that reaches 78 degrees; how far its tail
answers its mood). Drawn live it also isn't dimmed or squashed when it's low, sighs or hops, since its pose says that now.

**When it uses its sheet anyway:** in a shape with no model yet (only the fox has one); in Clickton, which rebuilds the sheet
out of bricks; in every world that redraws everyone in its own medium (`docs/world-mediums-design.md` lists them), because
that redraws a sheet once and keeps it, so a live picture would stay as it was at that moment, a statue sliding about; and
wherever something needs a whole sheet (Lanternfold's shadow, the bird up in Loftreach, the figure in Lingerlong's painting:
`form_sheet_info`).

**If a device can't draw it,** nobody may be left with an invisible companion. So a second into the first world of a session
one picture is read back and looked at (`LiveRig.is_a_picture`: enough of it drawn, in the coat's own colours). If it isn't
one, your companion is drawn from its sheet from then on. No device has been seen to need this; it's there because the game
can't be tried on every phone.

**To see the difference:** ask your companion for a fox. In Developer mode, "Companion from its sheet (dev)" in the menu's
Developer row puts yours back on its sheet, and the debug readout's "body:" line says how it's being drawn. `live_body.enabled`
in `data/companion.json` switches it off for everybody.

**Checked (2026-12-22):**

- **Against the baked sheet,** pixel by pixel, in all three coats and every way it faces: the same picture, with its feet on
  the ground.
- **In a browser** (the project's own Web preset in Chromium, WebGL2 in software): it works. 31 of 11,313 pixels come out
  differently, all along edges. In the Vale, played the same way, the game looked at its picture once and kept it live. **Not
  tried on a real phone.**
- **What it costs:** 5 ms to make ready on a desktop and 40 ms in the browser, and there about a quarter of a second more,
  once, for the first picture. After that a pose takes under 0.1 ms, at most 16 times a second, and a new picture is only
  drawn when the pose has changed: about 14 a second walking, one or two standing.
- **In play:** filmed beside its sheet in every world and at home. In four two-minute runs it sat for 3 to 22% of the time,
  and never stood with its neck craned round for more than about 3.5 s.

**Adding the next animal:** once its model is built and baked, give its `data/rig3d/<kind>.json` a `live` block
(`docs/rig3d-conventions.md`, "Drawn live"), copying the fox's as a start, and run `tools/rig3d/check_live.py <kind>`, which
measures its `gaps` and compares the live picture with the baked one. `tests/shot_live_pose.gd` draws every pose in a strip,
and `tests/film_companion.gd` films it in a real world beside its sheet.

**Not done:** a sniffing pose, scratching, shaking itself, carrying, and curling up against you (A-3 and M-4 in
`docs/companion-design.md`); anything a friend could see, since theirs is a sheet on your screen and yours on theirs; and
being drawn live in a world with its own medium. For that, the medium's shader would have to go over each new live picture
as it's made, as one more small step. As more worlds get a medium of their own, that matters more.

### Phase 4 — The player's base body (the person kind)

- **One body, one armature.** Clothes (each `top`, `bottom` and shoes), hair styles, ears and so on are
  **separate meshes skinned to the same armature**, so they move with the body. Godot shows the ones the look
  asks for and hides the rest.
- **Sliders as shape keys and bone scales:** `height` and `legs_len` scale bones; `build`, `belly` and `head`
  are **shape keys** (stored alternate shapes of the mesh that blend in by an amount, here 0.8-1.3). Clothes get
  matching shape keys so a sweater fits a big belly.
- **The face:** whatever Phase 1 chose. With a face texture: a small atlas holding each `eyes_style`,
  `mouth_style`, blush, freckles and the eyes-shut frame for lying.
- **Poses:** walk (8), stand, sit, lie, hold. Sitting and lying must land where the current columns do (seats
  were tuned against them: `SIT_DROP`, `LIE_SHIFT`), or we retune the seats once.

#### Phase 4 progress: the player (2026-12-23; in the game since 2026-12-24)

`blender/elyra_player.py` (**Build player** in the Blender panel) makes the player the way the animals were made: sculpted as
continuous skins and moved by a real gait. `art-src/rig3d/player.blend`, `assets/rig3d/player.glb`,
`data/rig3d/player.json`. The mannequin files are untouched.

**Decided (owner, 2026-12-23): the proportions of the game's own player, not a real person's.** The first pass was built from
a real person's measurements, at 3.5, 4.3 and 5.5 heads tall; it didn't fit the game. The second is built from the 2D rig's
own numbers (`RigPerson`): the same head, torso, legs and narrow body, so the two can be compared number by number.

- **Skins, one inside another:** head, hands, hair, top, trousers and shoes are separate closed surfaces on one skeleton, so
  another haircut or coat is another skin. Same bone names and sockets as the mannequin, plus `toes`.
- **The camera:** today's player is drawn straight on and this one from 20 degrees above, so the body is stretched 6% and the
  face sits 9 degrees higher round the head (`STRETCH`, `LIFT`).
- **Eyes, mouth and blush are stamps:** drawn as a set number of pixels where the model has them, instead of being shrunk down
  with the rest, so they hold their shape in every frame ("stamp" in `player.json`, `bake_pals.place_stamps`). Only the
  player asks for it. The live renderer (Phase 5) will need the same step.
- **Poses:** walk (8), run (16), a 16-frame idle (breathing, a shift of weight, a look aside, a blink; frame 0 is standing),
  sit, lie, lie_up, hold. A foot on the ground moves back exactly as fast as they go forward.
- **Pace:** the game moves a player 118 px a second, about 4.5 of these bodies' heights: a sprint. The walk covers 11.5 px a
  stride, 10 strides a second at that speed, and the owner ruled it out there (2026-12-23: "a blur"); the first run covered 25
  px, 4.7 strides a second, still too fast. The run is now a bound, a short push and a long time in the air, covering 43 px.
  **Decided (owner, 2026-12-23): played slower still**, a stride every 54 px, 2.2 a second (`Step.covers`). A foot is down for
  13% of a stride, so it slides about 1.5 px each step.
- **Smooth between the keys (2026-12-23):** the owner saw the legs dart to each key, wait, and dart on. Blender's default handles
  ease to a stop wherever a bone turns round, so loops now flow through their keys (`_flow` in `elyra_rig3d.py`; the poses at
  the keys don't change). The run's legs had corners of their own, from steering the foot and letting the knee snap to its
  limit: now a foot is only held in place while it's down, and in the air the hip and knee swing on smooth curves (`RUN_SWING`).
- **The run lands on its heels (owner, 2026-12-23):** the toes come up as the leg reaches forward (30 degrees), the heel touches
  first, and the foot rolls flat and off the ball.
- **The run's arms (owner, 2026-12-23):** each arm is furthest forward just as the opposite leg is, which is well before that
  foot lands (`RUN_REACH`). The elbow is square (88 degrees) with the hand fully forward and nearly straight (12)
  with it fully back.
- **The walk's knee (2026-12-23):** the hips rose so high in the middle of a step that the knee was pulled to its limit and
  jerked. They now rise a little less, and the leg swings the way the run's does (`WALK_SWING`; both gaits share `_go`).
- **Hair like today's (2026-12-23):** a whole face from the side, a ragged fringe, strands beside the cheeks and a strip of nape
  behind. From 20 degrees above, hair at the side of the head looks lower than it is, so the temples are cut higher
  (`SIDE_CUT`); a lock over an eye reads as a frown, so the long ones fall between and outside them.
- **Sitting and lying fit the game's seats (2026-12-23):** `place` in `player.json` puts each pose where today's sheets have it
  (`RigSheets.SIT_DROP`, `LIE_SHIFT`), so no seat needs retuning: looked at in the game on chairs from three sides, a booth, a
  pool's edge, a lounger, logs, a toadstool and a hammock (`player_seats.png`). Seated with their back to us, the legs are cut
  off, as the seat hides them. Lying has two pictures: across the screen (`lie`), and up it (`lie_up`), drawn as from above.

Pictures in `docs/rig3d-phase4/`: `player_beside_today.png`, `player_shape.png`, `player_poses.png`, `player_seats.png` (today's
player above the new one), `player_walk.mp4` (before and after), `player_run_pace.mp4` (three paces of the earlier run) and
`player_run_smooth.mp4` (the run smoothed, landing on its heels, and with its arms in time), at the game's speed.

The run is baked at 16 pictures a stride (owner, 2026-12-23).

**Next:** hairstyles, clothes, sliders, kinds and the switchover are planned in `docs/player-3d-look-plan.md` (waiting for the
owner's yes). It replaces the outlines of Phases 5 to 8 below where they differ.

### Phase 5 — The live renderer in Godot

`Rig3DSheets` behind the **same interface as `RigSheets`** (acquire a sheet or a still, the same queue, budget,
spares and layout), so `PlayerView`, the creator screen and the bakers don't change.

- One offscreen `SubViewport` with an **orthographic** `Camera3D` (no perspective shrink, so every pose is the
  same size) at the chosen angle, and the character scene in it.
- For each pose: apply the look (meshes on or off, shape keys, colours), set the armature to the action's frame,
  let the GPU draw, and place the result in the sheet's cell. It's the same "draw on the GPU, never read back"
  path that `RigSheets` uses now.
- **Web budget:** a viewport draws once a frame, so this is roughly one pose a frame per viewport. Several small
  viewports can work in parallel if a crowd needs it. **Warm up** each style's shaders on the loading screen so
  the first new player doesn't cause a stutter.

### Phase 6 — The five styles as shaders

**Back in (owner, 2026-12-23): all five styles stay.** (For a few days, from 2026-12-20, the pixel look was to replace them.) The current
plan for them is in `docs/player-3d-look-plan.md`: every style finishes the same code render its own way.

A style becomes **how the same 3D model is lit and outlined**:

| Style | 3D version |
|---|---|
| **Soft** | Cel shading (2-3 flat tones from a light ramp) plus a warm outline (an "inverted hull": a slightly bigger copy of the mesh, drawn inside-out in the line colour) |
| **Pixel** | Rendered at 1x with no smoothing, then the existing `rig_pixel_outline.gdshader` |
| **Button** | No outline, bigger head (`headk` 1.24 becomes a head-bone scale), a soft sheen |
| **Storybook** | Thin lines plus the hatching already in `rig_bake.gdshader`, driven by the light |
| **Inked** | Heavy lines plus halftone dots, also already in `rig_bake.gdshader` |

`styles.json` stays the source of the numbers. A parity sheet (old 2D vs new 3D, the twelve-player cast in
every style and pose) is the check, as it was for the port from Python.

### Phase 7 — The other kinds and the extras

Critter, dino, alien and robot swap the **head, ears, tail and markings** (kind meshes on the same armature, as
the 2D rig does). Then horns, antennae, glasses, beard, scarf and spots. The rule that "a kind works in every
style" stays a test.

### Phase 8 — The switchover

- Re-bake the game's own people (`tests/bake_npc_sheets.gd`, the Bazaar's crowd and the carpenter).
- Anchors from the socket bones; held items (rod, lantern, axe) checked with `tests/shot_held.gd`.
- Seats, the world restylers, Clickton's bricks, the creator screen's stills, reflections and shadows: each looked
  at with its existing `shot_*` test.
- Measure the crowd (`tests/perf_crowd.gd`) on the web build and a real phone.
- Retire `RigPerson` and `RigPainter`, or keep them as a fallback (your choice). *Retired, 2026-12-24.* `docs/player-3d-look-plan.md` says how
  players were done in the end; where this plan names the 2D rig's own scripts, they're in the git history.

### Phase 9 — Adding a pose later (the payoff)

Once the pipeline exists, a new pose is:

1. In Blender: make a new action (say `wave`), pose it on a few keyframes, run the checker, export.
2. Add one line to `data/rig3d/poses.json` (its column and frames).
3. Re-bake the animals or let the live renderer pick it up for players. The sheet grows one column, and a sheet
   that lacks it falls back, as the 11-column sheets already skip `hold`.
4. The game code that wants it (a gesture, a seat) asks for the column.

**The companions' resting poses (2026-12-24, on all five models, and in the game):** each sits,
lies down, sleeps, stretches, sniffs the ground, scratches its ear and shakes itself (`docs/rig3d-phase9/`). For the
four-legged ones a pose is a list of numbers in `blender/elyra_rests.py` (how far each part is turned, where each paw
stands). They are the fox's; an animal's own file (`rests`) holds only what it does differently: the cat sits with its tail
round its paws and lies as a loaf, the rabbit sits up on its haunches and sleeps where it lies. The bird's are its own
(`elyra_bird.py`): perched, settled like a hen, asleep with its bill in its back, one wing and leg stretched out, pecking. All
seven are actions in each `.blend`; every sheet the game has bakes exactly as before. A pose can be seen from its own best
side (`"turns"` in the kind's json, read by `tests/bake_rig3d_codes.gd`): curled up, a fox always shows its sleeping face. A
yawn needs a jaw, which the models don't have. They have a sheet of their own (`<animal>_<coat>_poses.png`, about 45 KB): beside
the fox's 32 columns, 52 more would be wider (6,720 px) than the 4,096 px many phones allow. It's folded into two bands of 28
columns, so that it still fits when a world redraws it at half as much again. `"poses"` in the kind's json says what's on it,
`"poses"` in `data/pals.json` how fast each plays, and `bake_pals.py --install` measures where each sits in its cell
(`data/pal_poses.json`). When it does what is `RestPose` (A-3 in `docs/companion-design.md`).

**Soft parts (2026-12-27, the cat):** the owner saw that the sitting cat's stomach was far too sucked in. Its back folded
sharply behind the ribs, and nothing filled the fold, as a real cat's belly and haunches do. It sits more upright now, its
knees folded forward to its elbows (knees pointing up left a hollow behind the front legs), and it has three small bones that only ever swell (`soft` in `elyra_quadruped.py`: a belly and two haunches). Each
borrows its skin from the bone it goes with, so the walk is as it was; a pose says how full they are (`full` in
`elyra_rests.py`). Lying down and scratching use them too. Watch for the builder's "a leg falls ... short of its paw": that
paw is hanging in the air.

Ready to use: the Dozewood gestures (wave, yawn, hum) drawn on the body, carrying something, more seat poses, and, because the camera can turn, **true left-facing** art or **8
bearings** for Farmeadow's perspective view without new drawing.

-----

## 4b. Sprite size (owner, 2026-12-19: "they don't need to stay 32 pixels")

"Bigger" can mean two quite different things, and they cost very different amounts:

- **Sharper, at the same size in the world.** The game's canvas is 640x360, stretched to fit the real screen
  (`canvas_items` stretch), so a texture with more texels than its size in game pixels is drawn with the extra
  detail on a phone or monitor. The smooth player styles already do this: drawn at 2x and shown at half. Rendering
  the 3D characters at 2x (64 px animal cells, 80 px player cells) or 3x changes **only the textures**. Everything
  else stays as it is: trees, doors, seats, collision, the camera's framing, the held items' anchors. A 3D model
  can be rendered at any density for the same work, so this is mostly a memory question:

  | GPU memory | 1x | 2x | 3x |
  |---|---|---|---|
  | An animal sheet (24 x 6 cells of 32 px) | 0.56 MB | 2.25 MB | 5.1 MB |
  | A player sheet (12 x 3 cells of 40 px) | 0.22 MB | 0.88 MB (today's smooth styles) | 2.0 MB |
  | A crowd of 50 different players | 11 MB | 44 MB | 99 MB |

  2x looks like the safe step. 3x might suit the companion (there's only one each, and it's the heart of the
  game), and the creator screen's big preview already picks its own resolution. Pixel is a style *about*
  1x pixels, so it stays crisp at 1x unless we decide it should be finer pixel art.
- **Bigger in the world** (characters take up more of the view). This changes the game's whole scale: every world
  is laid out round today's character size, so doorways, seats, paths, collision radii and the camera's framing
  would all move. That's a much larger job, and the textures could be sharper without it.

**Decided (owner, 2026-12-19): sharper at the same size.** The world's scale doesn't change. Start at 2x, and
the spike also tries 3x on the companion; the density for each is picked from the spike.

## 5. Risks, and what each phase does about them

| Risk | What we do |
|---|---|
| 3D at 32-40 px looks generic or mushy | Phase 1 tests exactly this, before any real work. A face texture, strong silhouettes, a low camera, Pixel's outline |
| "Boiling" (pixels flicker between frames as the model moves) | An orthographic camera, render at exact pixel scale, snap the origin to whole pixels |
| Storybook / Inked lose their hand-drawn charm | The parity sheet in Phase 6; if one doesn't survive, that style can stay on the 2D rig |
| Web build too slow, or stutters on first use | Measured in Phase 1 and Phase 5; time-sliced like today; shaders warmed on the loading screen |
| Scale or axis mistakes between Blender and Godot | The conventions doc and the Blender checker in Phase 2; `test_character_feet` |
| Big binary files in git | `.blend` sources in `art-src/` (a few MB each). Git LFS only if they grow (your call) |
| It replaces work that was just finished (the 2D rig is new) | The look, server, creator screen and sheet layout are all kept. Only the drawer changes, and it can be switched per style |

-----

## 6. Decisions for the owner

**2026-12-19:** the owner accepted the recommendations. Decided: **1** (companions first), **6** (native creatures
stay as they are), **7** (plain git in `art-src/`). Sprite size: sharper at the same size (4b). From the spike, the
owner picks: **2** (camera angle), **4** (face) and the density (2x or 3x). The owner works in **Blender 5.3**, the
version the tools are tested on. Still open, with no recommendation given: **3**, **5**, **8**.

1. **Players and companions, or companions first?** Recommended: companions first (Phase 3), then decide on
   players with that experience in hand.
2. *Decided 2026-12-20: 20 degrees.* **Camera angle.** Today's players are drawn nearly straight-on (front, side and back views). 3D lets the camera
   look down a bit (Glintwold's low-poly art uses 40°). The spike will show two or three heights for you to pick.
3. **How many facings for players?** Today it's 3 rows (front, side, back). 3D makes 5 (with diagonals, like the
   animals) nearly free to draw, but the sheet gets 5/3 bigger and `SpriteActor` would learn the diagonals.
4. **Face:** modelled, or a painted face texture (the spike shows both).
5. **Which styles move to 3D?** *Decided 2026-12-23: all five.* All five, or only some, with the others kept on the 2D rig.
6. **The other worlds' native creatures** (Nocthollow, Bobbledown, Glintwold's): keep them as they are (recommended),
   or bring them in later.
7. **Where the `.blend` files live:** plain git in `art-src/` (recommended to start) or Git LFS.
8. **How much modelling you want to do** vs me scripting blockouts that you then refine. Either works. The more
   you shape and animate yourself, the more the feel is yours.

-----

## 7. Glossary (the 3D words used above)

- **Mesh:** the 3D shape itself, a surface made of points (vertices) joined into small flat faces.
- **Armature / skeleton / bones:** an invisible set of bones inside the mesh. You pose the bones, and the mesh
  follows. **Rigging** is building the armature and connecting it to the mesh.
- **Skinning / weights:** how much each bone pulls each vertex. Blender can guess them automatically ("with
  automatic weights"), and **weight painting** fixes the spots where the guess is wrong (armpits, hips).
- **Pose mode:** Blender's mode for rotating bones without changing the mesh's rest shape.
- **Keyframe:** a pose saved at a moment in time. Blender fills in the frames between keyframes.
- **Action:** one named animation clip (walk, sit), made of keyframes. Godot imports each one as an animation.
- **Shape key** (Godot calls it a **blend shape**): an alternate version of the mesh's shape, blended in by an
  amount. That's how a slider like `belly` changes the body.
- **Socket bone:** a bone that marks a place (the hand's grip, the top of the head) for attaching things.
- **Material slot:** a named part of a mesh's surface that gets one material. We use them as colour regions.
- **glTF / .glb:** the file format that carries all of the above from Blender to Godot.
- **Orthographic camera:** a camera with no perspective. Things don't get smaller with distance, like a technical
  drawing. Right for sprites.
- **Cel / toon shading:** lighting cut into a few flat tones instead of smooth gradients, so it looks drawn.
- **Inverted hull:** a common outline trick. Draw a slightly inflated copy of the mesh inside-out in the line
  colour, so it shows only round the silhouette.
- **SubViewport / render to texture:** Godot drawing a scene into an offscreen image instead of the screen. It's
  how the sheets are made now, and how the 3D ones would be made.
- **Blockout:** a rough stand-in model made of simple shapes, used to test proportions and motion before detail.
