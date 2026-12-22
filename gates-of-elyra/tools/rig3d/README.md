# 3D character rigs: tools and first steps

The plan is `docs/3d-character-rigs-plan.md`. This folder holds the tools for its Blender side. You use them on
your own machine, in **Blender 5.3** (the version they're tested on; 4.2 or later should work). Blender is only for making models and animations: the
game renders them itself, in Godot.

- `blender/elyra_rig3d.py`: adds an **Elyra** tab to Blender's 3D view with its buttons: **Build mannequin**,
  **Build fox**, **Preview camera**, **Check** and **Export .glb**. The conventions it checks are in
  `docs/rig3d-conventions.md`.
- `bake_pals.py`: bakes an animal's sprite sheets from its `.glb`, in the pixel look (Phase 3).
  `gates-of-elyra/data/rig3d/<kind>.json` says how: the sheet's layout, the colour of each region, every coat.
- `compare_pals.py`: pictures of a bake beside today's sheets, still and moving.
- `check_live.py`: your own companion can also be drawn **live** from its model (the plan's "Drawn live"). This checks,
  pixel by pixel, that the live picture and the baked sheet are the same animal, and that its feet stand on the ground
  whichever way it faces.

Where things go:

| What | Where | In git? |
|---|---|---|
| Your Blender files (the sources) | `art-src/rig3d/<name>.blend` at the top of the repo | yes |
| The exported model | `gates-of-elyra/assets/rig3d/<name>.glb`, written by **Export** | yes |
| What the game loads, for an animal | `gates-of-elyra/assets/pals/<kind>_<coat>.png`, written by `bake_pals.py --install` | yes |

Godot imports the animals' models, because your own companion can be drawn live from one: the fox adds about 50 KB to the
web download. The mannequin isn't imported (its `.import` file says `skip`), so it adds nothing. Everyone else's animals
are baked into sheets ahead of time.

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

**What's there.** `art-src/rig3d/fox.blend` (made with **Build fox**): one mesh of simple shapes, each piece bound
to one bone, and two actions, `trot` (8 frames) and `idle` (16: the brush swishes, it blinks on frame 11, it breathes
over frames 5 to 7). Its colour regions are `coat`, `leg` (the base, with a dark side), `dark` (inner ears),
`cream` (face, bib, flanks, belly, tail tip), `nose` and `eyes`. Two small bones do no bending of their own:
`ribs` carries the chest's shapes, so the breath swells it without moving the legs, and `eye.L`/`eye.R` carry the
eyes, so a blink is those bones scaled to nothing.

**Baking it** (the same on Windows; Python needs `pip install numpy pillow`):

```
python gates-of-elyra/tools/rig3d/bake_pals.py fox --godot "C:/path/to/Godot.exe" --out C:/temp/fox
python gates-of-elyra/tools/rig3d/compare_pals.py fox C:/temp/fox C:/temp/fox_compare
```

The first renders the model in Godot (a window opens for a moment) and writes the three coats' sheets into
`C:/temp/fox`; the second lays them beside today's, with GIFs of the trot and the idle. `--install` instead of
`--out` puts them in the game. Then run `gates-of-elyra/tools/gen_loading.py` too: the loading page, the splash and the
app icon carry pictures of the fox. Your own companion needs no baking, only the exported `.glb`; `check_live.py fox`
says whether it still matches its sheet and stands on the ground.

**Your exercise: shape the fox.** Open `fox.blend`, then:

1. **Reshape a part.** Select the mesh (`body`), press **Tab** for Edit mode, hover over a part (the head, say)
   and press **L** to select just that piece. **S** scales it, **G** moves it, and **S** then **Z** (or X, Y)
   scales along one axis. Try a bigger head, a fuller brush, longer ears. Tab back to Object mode.
2. **Look through the preview camera** (Numpad 0) often: that's the angle the bake uses. Then **Export** and run
   the bake: it takes a few seconds, and the picture tells you more than the 3D view does, because a part narrower
   than about a pixel disappears.
3. **Change the trot.** In Pose mode, step through frames 0 to 7 and adjust the leg bones (`front_leg.L` and so
   on: R, X to swing one, I to key it). Frame 8 must stay the same as frame 0 so it loops.
4. **Check**, **Export**, bake, look. Commit the `.blend` and the `.glb` when you like it, and tell me, or tell me
   what isn't working.

Things to know: a piece moves with the bone its vertices belong to (Object Data properties > Vertex Groups); a new
piece you add (Shift+A) must be put in a group, or **Check** says it has vertices no bone moves. Its colour comes
from its material: pick one of the `region.` materials in the Material properties. Its proportions came from the
hand-drawn fox the game had before, which was much creamier than a real one.

## Running it without the interface

That's how it's tested here (Blender's `bpy` Python module, or `blender --background`):

```
blender --background --python tools/rig3d/blender/elyra_rig3d.py -- build out.blend [person|fox]
blender --background art-src/rig3d/mannequin.blend --python tools/rig3d/blender/elyra_rig3d.py -- check
blender --background art-src/rig3d/mannequin.blend --python tools/rig3d/blender/elyra_rig3d.py -- export
```
