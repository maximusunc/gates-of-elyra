# 3D character rigs: tools and first steps

The plan is `docs/3d-character-rigs-plan.md`. This folder holds the tools for its Blender side. You use them on
your own machine, in **Blender 5.3** (the version they're tested on; 4.2 or later should work). Blender is only for making models and animations: the
game renders them itself, in Godot.

- `blender/elyra_rig3d.py`: adds an **Elyra** tab to Blender's 3D view with four buttons: **Build mannequin**,
  **Preview camera**, **Check** and **Export .glb**. Its opening comment lists the conventions it checks.

Where things go:

| What | Where | In git? |
|---|---|---|
| Your Blender files (the sources) | `art-src/rig3d/<name>.blend` at the top of the repo | yes |
| What the game loads | `gates-of-elyra/assets/rig3d/<name>.glb`, written by **Export** | yes |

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
3. Open the Godot project. In the **FileSystem** panel, double-click `assets/rig3d/mannequin.glb`. Godot shows the
   imported scene, with the `walk` and `stand` animations listed under its AnimationPlayer.

### 6. Optional: make a pose of your own

Make a `sit` action. In the Dope Sheet (switch the timeline's editor type to **Dope Sheet > Action Editor**), click
**New** beside the action name, rename it `sit`, and click the shield icon (a "fake user", so Blender keeps the
action even when nothing is playing it). Then pose the bones on frame 0, keyframe them, and **Check**.

When you're done, commit `art-src/rig3d/mannequin.blend` and `gates-of-elyra/assets/rig3d/mannequin.glb`, or just
tell me how it went. Questions are the point of this phase.

## Running it without the interface

That's how it's tested here (Blender's `bpy` Python module, or `blender --background`):

```
blender --background --python tools/rig3d/blender/elyra_rig3d.py -- build out.blend
blender --background art-src/rig3d/mannequin.blend --python tools/rig3d/blender/elyra_rig3d.py -- check
blender --background art-src/rig3d/mannequin.blend --python tools/rig3d/blender/elyra_rig3d.py -- export
```
