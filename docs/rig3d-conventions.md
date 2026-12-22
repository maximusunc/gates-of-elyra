# 3D rigs: the conventions

The contract between a Blender file and the game (`docs/3d-character-rigs-plan.md`, Phase 2). The Blender tool
(`gates-of-elyra/tools/rig3d/blender/elyra_rig3d.py`, **Check**) enforces what it can; the rest is here so
nothing drifts. Each **kind** (person, fox, and later cat, rabbit, wolf, bird) has its own bones, regions and
poses, listed in the tool's `KINDS`; the armature names its kind in the custom property `elyra_kind` (none means a
person).

## Space

- **1 Blender unit = 32 game pixels** at the game's world size. How sharp a sprite is comes later, when it's drawn.
- The character's **feet stand on the origin**, and it's centred on it (the game requires this of every character:
  `CharacterAnchors`, `tests/test_character_feet.gd`).
- It **faces -Y** (Blender's Front view looks at its face). Z is up. The glTF exporter turns that into Godot's Y-up:
  never rotate the model to fix it.
- Objects carry **no transform** of their own (location 0, rotation 0, scale 1). Shape the mesh; pose the bones.

## Bones

- Named as the kind's table lists them, `.L`/`.R` for the two sides (so Blender's mirror tools work).
- A limb bone hangs down -Z with no roll: a **negative X rotation swings it forward**, a knee bends with +X, an elbow
  with -X.
- An animal's limb bones lie along its real joints instead, so their own axes differ; its poses are worked out in
  `elyra_fox.py` from where the paws should be. Its skin is weighted to several bones (at most four a vertex).
- **Sockets** (`socket.top`, `socket.middle`, `socket.hand`, `socket.mouth`, ...) are bones that don't bend the mesh
  (Deform off). They mark places for the game: where a held thing hangs, where an emote floats.
- A bone may be **scaled** in a pose when the kind says so (the fox's `ribs` for its breath, its eyes for a blink).
  Every other bone only turns, and the hips also move.

## Colour regions

Every material is a **region**, named `region.<name>`. The game fills each one with a colour from the look or the
coat, so the colour in Blender is only a preview. The fox's: `coat`, `head`, `brush`, `saddle`, `sock`,
`cream`, `nose`, `eyes`. A
person's: `skin`, `hair`, `top`, `bottom`, `shoes`, `accent`, `eyes`.

## Poses

- One **action** per pose, named as the kind lists it. Frame N is column N of that pose in the sheet.
- A **looping** pose keys one frame past its end, a copy of its first (frame 8 of an 8-frame trot), so it loops
  smoothly.
- Every action has a **fake user** (the shield icon), so Blender keeps it on save.
- An action that leaves every bone at rest is dropped by Blender's exporter (that's how `stand` arrives empty). The
  renderer resets the skeleton before every pose, so that's harmless.

## The pixel look

The game draws every character as simple pixel art rendered from its model (decided 2026-12-20). How a kind is
drawn is data: `gates-of-elyra/data/rig3d/<kind>.json`.

- **The camera** looks down **20 degrees**, orthographic, the light fixed at the screen's upper left. The model
  turns for each facing; the camera and the light never do, so the facings always agree.
- **Tones:** each region names a colour **role** (a coat's `dark`, `base` or `cream`; or `eye`, `outline`), and may
  take a second role on the side away from the light (none of the fox's does now). Most regions are flat, as today's art is.
- **The code:** Godot (`tests/bake_rig3d_codes.gd`) renders at 4x, writing per texel which tone it is, how far it is
  from the camera and how much it counts in the vote.
- **The finish** (`tools/rig3d/bake_pals.py`): each 4x4 block takes the tone with the most votes (eyes count six
  times, the nose three); a lone pixel goes and a hole fills; where a nearer part of another tone covers a farther
  one, the farther pixel takes its region's **line** role (regions with `self_lines` draw lines against their own
  tone too: a leg passing a leg); then a one-pixel outline in the outline colour.
- **Small things need cheating**, as a pixel artist cheats: eyes bigger and further round the head than real ones,
  a snout long enough for the eye to sit behind it in profile. A part much narrower than a pixel disappears.
- **In a true profile the muzzle hides the eye**, so a facing can turn the head a little: the third number of its entry in
  `facings` is the dial `head_yaw` in degrees, given to the bones as in the `live` block below. None of the five uses it
  now: at twice the pixels their eyes show in a strict profile.

## Drawn live

*(Off for now: the new fox's poses aren't tuned yet.)* Your own companion can be drawn from its model as you play (the plan's
"Drawn live"). Its poses then come from rules, not
from actions, so a kind says how its bones answer each **dial** of a pose (`LivePose.DIALS`: `sit`, `head_yaw`, `ears`,
`tail_1` and so on). That's the `live` block of `gates-of-elyra/data/rig3d/<kind>.json`:

- `bones` lists the bones that move, parents before children, and for each what a dial does to it: degrees of `pitch`
  (nose down and tail up are positive), `yaw` and `roll`, turned about the **model's** axes rather than the bone's own, so
  the numbers mean the same thing on every bone; `y` and `z` in model units; and `scale`, `wide` and `tall` as a share of
  its size.
- `walk` names the action its stride is taken from. Everything else is worked out.
- `gaps` is how far its lowest paw is drawn below the ground line for each of the 16 ways it faces. Don't guess it:
  `check_live.py` measures it.
- Every dial has to be answered by some bone, and only real dials named: `tests/test_live_pose.gd` checks.
- Looking to its side, it too is drawn with its head 24 degrees toward us (`face_side`, in the `live_body` block of
  `data/companion.json`). Check that a new kind's eye shows at that turn, and give its sheet the same one:
  `tests/test_live_pose.gd` checks that the two agree.

## Files

| What | Where |
|---|---|
| The Blender file | `art-src/rig3d/<kind>.blend` |
| The exported model | `gates-of-elyra/assets/rig3d/<kind>.glb` (Godot imports the fox's, for drawing your own companion live; the others say `skip`) |
| How it's baked, and drawn live | `gates-of-elyra/data/rig3d/<kind>.json` (its `live` block) |
| An animal's sheets | `gates-of-elyra/assets/pals/<kind>_<coat>.png`, today's layout (`data/pals.json`) |
