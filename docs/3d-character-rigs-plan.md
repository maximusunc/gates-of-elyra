# 🔶 Characters from 3D rigs: the plan (2026-12, Phases 0 to 1b done; Phase 3: the fox is in the game, the cat, rabbit, wolf and bird to come; your own companion is drawn live)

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
- **The fox** (`art-src/rig3d/fox.blend`, `assets/rig3d/fox.glb`): sized from today's sheets (about 25 px nose to
  tail, a 12 px wide head and body, a 6 px deep body on 4 px legs), coloured like today's red fox, with a `trot`
  (8 frames) and an `idle` timed like today's (the brush swishes, a blink on frame 11, a breath over frames 5 to 7).
  The breath and the blink are two small bones scaled: `ribs` and the eyes.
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

Checked: with the baked sheets put in the game, the whole test suite passes, `test_character_feet` included (the
feet sit on today's row). They were then taken out again until the owner had seen it.

What the pictures show: the same size and stance, and it turns between facings with no redrawing. It reads as a
**real fox** (red back, cream face, bib and flanks) where today's is **mostly cream**. Its head and brush are less
round than today's, and the diagonal facings are a little busy. Those are the owner's exercise
(`gates-of-elyra/tools/rig3d/README.md`, "Phase 3"): shaping it in Blender and baking.

**In the game (2026-12-22, the owner's yes).** Every fox comes from the model now: yours (drawn live, below), friends'
and wild ones, the first-meeting flock, the pictures in the menus, the loading screens and the app icon.

- **One change since the pictures above.** Seen exactly from the side, the baked fox had no eye, and on the loading
  screen's dark blue its nose came loose from its head. So in that view the sheet now turns its head **24 degrees toward
  us**, as the live fox does. That's the third number of the `right` facing in `data/rig3d/fox.json`; take it out and bake
  again for the strict profile. `test_live_pose` checks that the sheet and the live fox turn by the same amount.
- **The old way of drawing it is out of the way:** `tools/gen_pals.py` leaves alone any animal that has a
  `data/rig3d/<kind>.json`, or it would draw over the baked sheets from the old ASCII art.
- **To change the fox from here on:** `bake_pals.py fox --install`, then `tools/gen_loading.py`, since the web page, the
  splash and the icon carry pictures of it.

Then the cat, rabbit, wolf and bird the same way.

**Payoff here:** the asked-for poses that were never built become cheap: the sniffing pose, A-3's small idle
acts, carrying, lying curled up against you.

#### Drawn live: your own companion (2026-12-21)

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
out of bricks; in the worlds that redraw everyone in their own medium (Underroot, Steamhollow, Drifthallow and Stillglass so
far: `docs/world-mediums-design.md`), because that redraws a sheet once and keeps it, so a live picture would stay as it was
at that moment, a statue sliding about; and wherever something needs a whole sheet (Lanternfold's shadow, the bird up in Loftreach, the figure in
Lingerlong's painting: `form_sheet_info`).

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

**Superseded (owner, 2026-12-20):** the pixel look replaces every style, so this phase becomes the one pixel
treatment of Phase 1b (code render, vote, clean-up, inside lines, outline) done as GPU passes. The table below is
kept as a record of the earlier idea.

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
- Retire `RigPerson` and `RigPainter`, or keep them as a fallback (your choice).

### Phase 9 — Adding a pose later (the payoff)

Once the pipeline exists, a new pose is:

1. In Blender: make a new action (say `wave`), pose it on a few keyframes, run the checker, export.
2. Add one line to `data/rig3d/poses.json` (its column and frames).
3. Re-bake the animals or let the live renderer pick it up for players. The sheet grows one column, and a sheet
   that lacks it falls back, as the 11-column sheets already skip `hold`.
4. The game code that wants it (a gesture, a seat) asks for the column.

Ready to use: the Dozewood gestures (wave, yawn, hum) drawn on the body, the companion's sniff and A-3's idle
acts, carrying something, more seat poses, and, because the camera can turn, **true left-facing** art or **8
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
5. **Which styles move to 3D?** *Decided 2026-12-20: none; the pixel look replaces them all.* All five, or only some, with the others kept on the 2D rig.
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
