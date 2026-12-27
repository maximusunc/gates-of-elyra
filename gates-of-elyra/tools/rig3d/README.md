# 3D character rigs: tools and first steps

The plan is `docs/3d-character-rigs-plan.md`. This folder holds the tools for its Blender side. You use them on
your own machine, in **Blender 5.3** (the version they're tested on; 4.2 or later should work). Blender is only for making models and animations: the
game renders them itself, in Godot.

- `blender/elyra_rig3d.py`: adds an **Elyra** tab to Blender's 3D view with its buttons: **Build mannequin**,
  **Build fox**, **Preview camera**, **Check** and **Export .glb**. The conventions it checks are in
  `docs/rig3d-conventions.md`.
- `bake_pals.py`: bakes an animal's sprite sheets from its `.glb`: its shapes and colours from the model, its finish by `soft_pals.py`
  (`--pixel` for the older pixel look). `--install`, re-import, and for the fox run `tools/gen_loading.py` too.
  `gates-of-elyra/data/rig3d/<kind>.json` says how: the sheet's layout, the colour of each region, every coat, and its poses.
- `soft_pals.py`: the animals' finish, the players' Soft look: flat colour, one darker shade, a thin dark-brown line, smooth edges. Used by
  a kind whose description has a `"finish"`; it also cuts each sheet to 96 colours, which keeps the download small.
- `compare_pals.py`: pictures of a bake beside the committed sheets, still and moving.
- `styles.py`: draws the 3D player in the four smooth styles (Soft, Button, Storybook, Inked), as sheets to look at. The game's own renderer
  (`PlayerStudio`) draws the same thing; this is the one that's easy to read and to try things in. See `docs/player-3d-look-plan.md`.
  `python tools/rig3d/styles.py --out DIR [--godot PATH]`, about a minute.
- `check_player.py`: draws nine people (a critter, a dino, an alien and a robot among them) in all five styles both ways, live and by the scripts, and compares them. Run it after changing a
  `rig3d_person_*` shader, `styles.py`, `bake_pals.py` or the model. About five minutes; `--bodies robot,dino` checks only those.
- `fewer_colours.py`: makes the baked sheets of the game's own people smaller (64 colours each). Run it after `tests/bake_npc_sheets.gd`.
- `try_player.py` (and `try_player.html`): packs the live player into a small web page to try, and measure, on a phone.
  The faces the smooth styles wear are drawn in `tests/player_faces/face_drawings.gd` and baked by `tests/bake_player_faces.gd`.
- `check_live.py`: for a companion drawn **live** from its model (the plan's "Drawn live"; off for now). This checks,
  pixel by pixel, that the live picture and the sheet in the pixel look (the live one is still pixel art) are the same animal, and that its feet stand on the ground
  whichever way it faces.

Where things go:

| What | Where | In git? |
|---|---|---|
| Your Blender files (the sources) | `art-src/rig3d/<name>.blend` at the top of the repo | yes |
| The exported model | `gates-of-elyra/assets/rig3d/<name>.glb`, written by **Export** | yes |
| What the game loads, for an animal | `gates-of-elyra/assets/pals/<kind>_<coat>.png` and `..._poses.png` (sitting, asleep...), written by `bake_pals.py --install` | yes |

Godot imports the fox's model and the player's, because drawing them live needs that. Neither is live in the game yet, so the Web
build leaves both out. The other models and the mannequin aren't imported (their `.import` files say `skip`): they are baked into
sheets ahead of time.

## Phase 0: your first evening in Blender

The goal is to get comfortable, not to make anything good. The mannequin is a blockout: a rough stand-in made of
simple shapes, used to test proportions and motion before any detail.

### 1. Load the tools and build the mannequin

1. Open Blender and choose **General** for a new file.
2. Click the **Scripting** tab along the top. In the text editor (the big middle panel), go to **Text > Open** and
   pick `gates-of-elyra/tools/rig3d/blender/elyra_rig3d.py`.
3. Click **Run Script** (the ▶ button), or press **Alt+P** with the mouse over the text.
4. Go back to the **Layout** tab. Hover over the 3D view and press **N** to show the sidebar on its right, then
   click the **Elyra** tab.
5. Click **Build mannequin** and confirm. It replaces the scene with a small person, its armature (the
   skeleton, drawn as sticks), a ground plane, a light and a preview camera.
6. **File > Save As**, into `art-src/rig3d/` in the repo, as `mannequin.blend`.

You need to run the script once each time you start Blender. It isn't installed.

### 2. Look around

| Do | How |
|---|---|
| Orbit the view | Middle mouse drag (no middle button: Edit > Preferences > Input > Emulate 3 Button Mouse, then Alt + left drag) |
| Pan / zoom | Shift + middle drag / mouse wheel |
| Front, side, top views | Numpad 1, 3, 7 (Ctrl for the opposite side). No numpad: the gizmo at the top right of the view |
| Look through the preview camera | **Preview camera** in the Elyra tab, or Numpad 0 |
| Play / stop the walk | Space |
| Step one frame | Left / right arrow |
| Undo | Ctrl+Z |

The character faces you in the **Front** view (it faces -Y). Press Space and watch it walk on the spot.

### 3. The modes (the one idea to hold onto)

Blender does different jobs in different **modes**, picked in the dropdown at the top left of the 3D view (or with
Ctrl+Tab on the armature):

- **Object mode:** move whole objects about. We rarely want this: the game wants objects left where they are.
- **Edit mode** (on the mesh): change the shape itself, its points and faces. This is modelling.
- **Pose mode** (on the armature): turn bones, and the mesh follows. This is animating.

### 4. Change the walk

1. Click the armature's sticks to select it, then switch to **Pose mode**.
2. At the bottom of the screen is the **timeline**: frames 0 to 7 are the walk, one sheet column each. Click
   frame **2** (or step there with the arrow keys).
3. Click a bone, say the left upper arm (`upper_arm.L`: the character's left, which is on *your* right in the
   Front view). Press **R**, then **X**, and move the mouse to swing it. Click to finish.
4. With the mouse over the 3D view press **I** to insert a keyframe (choose **Rotation** if it asks). The
   timeline shows a diamond at that frame.
5. Press Space: the arm now swings differently on frame 2. Change a few more and see how it feels.

A bone turned without pressing **I** snaps back when the frame changes. That's the usual first surprise.

The sidebar's **Playing pose** box switches between the actions (`stand`, `walk`). Each action becomes one pose in
the game.

### 5. Check and export

1. Switch back to **Object mode** and click **Check**. It lists anything the game wouldn't accept, in plain
   words, or says all is well. Try breaking something on purpose (in Object mode, press **G** to move the whole
   armature, then **Check**), read the message, then Ctrl+Z.
2. Save, then click **Export .glb**. It writes `gates-of-elyra/assets/rig3d/mannequin.glb`.
3. (Godot doesn't show the mannequin: it's kept out of the game, see above.)

### 6. Optional: make a pose of your own

Make a `sit` action. In the Dope Sheet (switch the timeline's editor type to **Dope Sheet > Action Editor**), click
**New** beside the action name, rename it `sit`, and click the shield icon (a "fake user", so Blender keeps the
action even when nothing is playing it). Then pose the bones on frame 0, keyframe them, and **Check**.

When you're done, commit `art-src/rig3d/mannequin.blend` and `gates-of-elyra/assets/rig3d/mannequin.glb`, or just
tell me how it went. Questions are the point of this phase.

## Phase 3: the fox

The fox is built, rigged, posed, baked and in the game (2026-12-22): every fox you see comes from this model. You can
still reshape it whenever you like.

**What's there.** `art-src/rig3d/fox.blend` (made with **Build fox**): one continuous skin over a fox's skeleton, and
four actions, `trot`, `walk` and `run` (8 frames each) and `idle` (16). Its colour regions are `coat`, `head`, `brush`,
`saddle` (the stripe down its back), `sock` (stockings and ear backs), `cream`, `nose` and `eyes`. Its measurements are in `blender/elyra_fox.py`, how a dog-like animal
moves (shared with the wolf and, in part, the cat, the rabbit and the bird) in `blender/elyra_quadruped.py`, and the skin is made by `blender/elyra_sculpt.py`. Open
`elyra_rig3d.py` with Text > Open from this folder, so it finds the others.

**Baking it** (the same on Windows; Python needs `pip install numpy pillow`):

```
python gates-of-elyra/tools/rig3d/bake_pals.py fox --godot "C:/path/to/Godot.exe" --out C:/temp/fox
python gates-of-elyra/tools/rig3d/compare_pals.py fox C:/temp/fox C:/temp/fox_compare
```

The first renders the model in Godot (a window opens for a moment) and writes the three coats' sheets into
`C:/temp/fox`; the second lays them beside today's, with GIFs of the trot and the idle. `--install` instead of
`--out` puts them in the game (then re-import: open the project in Godot once, or run it with `--headless --import`). A
new animal needs `cell`, `density` and `stand_col` in its `data/pals.json` entry first, matching its kind file, as the
fox has; it says so if they don't match. Its `gaits` (the ground each stride covers, so the paws don't slide)
come from the rig: `Gait.stride()`. `air` is when in the stride all its paws are off the ground (from the `starts` and
`duty` of its `Gait`; none if they never are): a glad companion's spring rises then. After the fox changes, run `tools/gen_loading.py` too: it's on the loading
screen and the icon.

**Looking at it.** Open `fox.blend`, press **Space** to play the action, and drag with the middle mouse button to go
round it. To see another action, select the armature and pick it in the Action editor. Say what looks wrong and from
where; that's the most useful thing just now.

**If you'd like to shape it.** The skin is one piece, so use the sculpting brushes: select `body`, switch to **Sculpt
Mode**, turn on X symmetry, and try **Grab** (G) with a big brush. It keeps its weights, so it still moves. To change
the movement, select the armature, go to **Pose Mode**, turn a bone (R) and key it (I); frame 8 must stay the same as
frame 0. Then **Check**, **Export** and bake. **Build fox** starts again from the numbers, so it would lose changes made
by hand: tell me what you changed and I'll keep it.

## Running it without the interface

That's how it's tested here (Blender's `bpy` Python module, or `blender --background`):

```
blender --background --python tools/rig3d/blender/elyra_rig3d.py -- build out.blend [person|fox]
blender --background art-src/rig3d/mannequin.blend --python tools/rig3d/blender/elyra_rig3d.py -- check
blender --background art-src/rig3d/mannequin.blend --python tools/rig3d/blender/elyra_rig3d.py -- export
```
