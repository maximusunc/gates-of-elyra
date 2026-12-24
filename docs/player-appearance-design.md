# Player Appearance & Wardrobe — Working Design

A living record of how player customization works and where it's headed, in the same
spirit as `companion-design.md`: capture what's **resolved and built now**, and keep the
door open to the MMO destination without building it yet.

**Status legend:** ✅ Resolved / built · 🔶 In progress · ⬜ Open / deferred · ⚠️ Flagged.

> **Scope honesty.** Rungs 1–2 (the offline single-player core) are complete; the full
> inventory + acquisition + wardrobe UI is still **future-rung content**. What's built now
> is only the **architectural seam** — the part that's cheap today and expensive to
> retrofit later (the CLAUDE.md "keep the door open" discipline). Renders identically to
> before; opens the door to everything below.

---

## ✅ Core idea — appearance is portable *self*, not scene state

The player's look is the visual mirror of the companion's mind:

| Persistent "you" | What it is | Class | Save file |
|---|---|---|---|
| **`PlayerAppearance`** | the *look* you carry through worlds | `scripts/world/player_appearance.gd` | `user://player_appearance.json` |
| **`CompanionSelf`** | the *mind* that travels with you | `scripts/world/companion_self.gd` | `user://companion_self.json` |

Both are **pure data** — no scene tree, no texture loading, no render references — so they
stay portable (local save now, authoritative server later, untouched) and are testable
headless. This is the "companion as self" pillar applied to the avatar: the two together
are the whole portable *you*.

---

## ✅ Two perspectives, two fields

The request had two halves; they're two different concerns, kept separate:

| Perspective | Means | Lives in |
|---|---|---|
| **Inventory** | *what you own* — the wardrobe, grown by visiting worlds | `PlayerAppearance.owned` + the catalog (`data/cosmetics.json`) |
| **Customization** | *what you're wearing* — the assembled loadout | `PlayerAppearance.equipped` → `AvatarCompositor` |

`colors` (palette choices like skin tone / hair color) is the third field — the cheap
"palette" half of the chosen art approach.

---

## ✅ Art approach — paper-doll layers + palette (decided)

The avatar is a **paper-doll**: a stack of transparent, directional sprite layers drawn
back-to-front by ascending `z` (body → outfit → footwear → hair → headwear → held). Each
layer follows the **existing sheet convention** (rows = facing, cols = walk cycle; see
`SpriteActor`), so the renderer is the per-layer logic we already had, looped.

- **Shape** comes from layers (mix any hat + any outfit; a world can also grant a one-piece
  costume — that's just the degenerate single-big-layer case).
- **Color** comes from **palette-swap** ramps on color slots (skin tone, hair color) — tiny
  data, no new art per variant. *(Landed as a CPU recolor bake — see the pixel-art pipeline section.)*

A single base body layer drawn through the compositor is **byte-for-byte the old
single-sheet render**, so this is a pure seam, not a visual change.

---

## ✅ Inventory side — the catalog & owning things

**`data/cosmetics.json`** is the shared dictionary of every wearable, defined as data (add
one without code changes), loaded by **`CosmeticsCatalog`** (pure). Each item:

```jsonc
"riverbank:reed_hat": {                       // WORLD-NAMESPACED id ("origin:name")
  "slot": "headwear", "name": "Woven Reed Hat", "origin": "riverbank",
  "sheet": "res://assets/cosmetics/reed_hat.png", "z": 60,
  "frame": [32,32], "fps": 10, "walk_frames": 8, "idle_frame": 0,
  "dirs": { "down":0, "side":1, "up":2 }
}
```

- **World-namespaced ids** mirror the companion's area ids (`world:region`): a world's drops
  are self-contained and a server can grant them by id without collision. Straight path to
  the world-of-worlds north star.
- **Base set:** `origin:"base"` items are owned by every player from the start and are the
  slot defaults (`default_for`), so a fresh player has a complete, valid look with zero saved
  data.
- **Acquisition** is one idempotent call — `PlayerAppearance.grant(catalog, id)` — returning
  whether it was *newly* granted (for a "you found something to wear!" beat). Local on a
  pickup today; an authoritative server event later, same call.
- **Silent fallback:** an item whose `sheet` doesn't exist is skipped at draw time, so items
  can be **declared before their art is drawn** (`riverbank:reed_hat` is such a placeholder).

---

## ✅ Customization side — wearing & rendering

`PlayerAppearance` holds `equipped` (slot → item id) and validates every change:

- `equip` refuses an item you don't own or that doesn't fit the slot.
- `unequip` refuses to bare a **required** slot.
- **Invariant — never renders empty/broken:** `resolved_layers()` falls back to a required
  slot's base default for anything missing/unknown; `from_dict` drops stale equips/colors a
  growing catalog no longer supports. The avatar can't render naked.

**Rendering** (`AvatarCompositor`, presentation): `PlayerAppearance.resolved_layers()` →
ordered **data** layers (pure); the compositor loads each `sheet` and draws it via
`SpriteActor`. `PlayerView` resolves once into `_avatar_layers` (cached; refresh on loadout
change, not per frame) and composites in `_draw`, keeping the **procedural `VectorActor`
fallback** for when no art resolves.

### Logic/presentation split (held)
- **Logic** (`/scripts/world`): `PlayerAppearance`, `CosmeticsCatalog` — pure, headless,
  server-ready.
- **Presentation** (`/scripts/presentation`): `AvatarCompositor`, `PlayerView` — the only
  side that touches textures/the GPU.

---

## ✅ The companion mirror — same compositor, different source of truth

Companions are **not player-customizable**; their look is **derived**, not chosen:

| | Player | Companion |
|---|---|---|
| Source of truth | **chosen** — the wardrobe `equipped` map | **derived** — a pure function of `CompanionSelf` |
| Resolver | `PlayerAppearance.resolved_layers()` | ⬜ a future `CompanionLook.layers_for(self, cfg)` |
| Renderer | `AvatarCompositor` | the **same** compositor |

This already has a seed: `companion_view.gd` maps eased `mood_valence`/`mood_arousal` to
tail wag, ear posture, and idle bounce. `CompanionLook` extends that same idea from
"animation params" to "which asset *layers*" — birth/identity → base form & markings,
disposition → variant, mood → expression overlay. Deterministic, no player input, reuses the
player's compositor.

---

## ✅ Pixel-art pipeline — creation, wardrobe, recolor (built)

The paper-doll seam is now a working, playable loop:

- **Component art (2026-07: re-sourced)** — the art is now hand-authored ASCII pixel maps in
  `tools/pixelart/` (see its README), exported per wardrobe layer by `tools/gen_wardrobe.py`:
  32×32 / 3-dir / **8-frame** sheets (fps 10), ALL grayscale dye layers except the ink glasses.
  The exporter bridges composite art to stacked layers with mannequin-based outline ownership
  and a side-view arm carve (the same registration trick as the old face carve). The previous
  `gen_cosmetics.py` procedural art is retired.
  Run `godot --headless --path gates-of-elyra --import` after regenerating so Godot imports the new PNGs.
- **Catalog** — `data/cosmetics.json` ships one body, a new required `legwear` slot (the pixelart
  body map is head+arms only, so legwear/outfit/footwear are required), tee/tank tops, pants, shoes,
  three hairs, headband, glasses — with color slots for skin, hair, top, legwear, footwear and
  headwear whose swatches come from the pixelart ramps. The fresh loadout is a clothed starter
  (tee + pants + shoes + short hair + default dyes).
- **Recolor (landed)** — color slots carry `swatches` ([r,g,b] per ramp). `resolved_layers()` carries a
  `palette_color`, and `AvatarCompositor` CPU-bakes a recolored copy of each grayscale dye layer
  (luminance → swatch shadow/highlight, outline preserved), cached by (sheet, ramp). Skin tone and hair
  color now actually show. `assets/palette_swap.gdshader` is shipped as the alternative for a future
  Sprite2D-node path. (This also unblocks the color shop's "deferred recolor step".)
- **Creation** — a brand-new player (no server appearance yet) is routed through the `AvatarCustomizer`
  in "create" mode before the world seeds their save: `PresenceDirector` raises `needs_creation` (instead
  of silently seeding the default), the world opens the overlay paused, and on confirm
  `PresenceDirector.apply_local_look()` performs the first `push_save`.
- **Wardrobe** — the same overlay reopens from the gear menu ("Wardrobe") to restyle mid-play; Done runs
  the same `apply_local_look` (refresh + re-broadcast identity + save), so friends re-render the new look
  live via the existing identity relay. `AvatarPreview` mirrors the real render path so the portrait is
  exactly what you become in the world.

## 🔶 Player revamp — one rig, many looks (2026-12, design)

The player art is being redesigned. Since step 4 every player is drawn with the rig (the paper-doll wardrobe
described in the sections above is retired, kept here as history). The rounds of options are on the "Player Character Revamp" design canvas (artifact). The rig was
designed in a Python tool (`tools/charart/`, retired once the game's port matched it; it's in the
git history). It drew players in 2D until 2026-12-24, when a 3D model took over (`docs/player-3d-look-plan.md`),
and has been removed: steps 2 and 4 below are kept as history.

**Decided:**
- **No single look.** Players should look however they want, more freely than picking stock people.
  Every look is drawn from **one rig**:
  - **sliders** for the body (height, build, head size, belly, leg length);
  - **layered features** (hair, ears, eyes, mouth, beard, glasses, horns, antennae, tails, clothes);
  - a **kind**, which swaps the head, ears, tail and markings: person, critter, dino, alien, robot.
- **Everyone starts as a person.** Other kinds and skins are unlocked or bought later.
- **Players choose their style too.** A style is how the same parts are drawn. There are five so far:
  - **Starters**, which anyone can pick: **Soft** (warm outlines, cel shading), **Pixel** (today's
    look, grown up) and **Button** (no outlines, a big round head, toylike).
  - **Unlockable:** **Storybook** (thin sketchy lines, pencil hatching) and **Inked** (heavy comic
    lines, halftone).
- **A kind works in every style.** A dino bought once is a dino whichever style you wear (checked
  for the dino, alien, robot and critter in all five).
- **Pixel sprites use a 40-pixel cell.** A typical player stands about 28 to 33 pixels inside it,
  close to today's 32-pixel players. The extra room is for tall players, horns and antennae.
  - The pixel style is generated, not hand-placed: the rig is drawn at game size with hard edges
    and outlined. Every slider value and kind gets pixel art for free, and an artist touches up
    parts rather than every player.
- **Turnaround and poses:** front, side (mirrored for the other way) and back, the same three rows as
  today's sheets, each with an 8-frame walk, plus **sitting** and **lying** as today's seats expect:
  - sitting lowers the upper body (0.4 of the leg) and gives the legs their own drawing: a lap and two
    knees from the front, just the seat of the trousers from behind, thigh out and shin down in profile;
  - lying is the profile given a quarter turn (face and toes to the sky, head left, eyes shut) for
    the front and side rows, and the front view with eyes shut for the back row.
- **The rig itself goes into the game, drawn live** (not baked sheets): the game isn't live, so it's
  done the right way for the end vision rather than in steps that would be thrown away. In order:
  1. ✅ A spike: can Godot draw the rig well and fast enough? (Yes; below.)
  2. ✅ The rig's definition as data, ported to GDScript, with sitting and lying. The Python tool is
     retired: the game's rig is the only one (owner's decision, 2026-12).
  3. ✅ The look as data: stored and checked by the server, with ownership of kinds and styles.
  4. ✅ Drawing players in the game: sheets built when a look is first seen and cached, time-sliced;
     then retuning seats, held items and the worlds that restyle visitors. The old paper-doll
     wardrobe and the dye shop go here (owner's decision, 2026-12: buying comes back in step 6 as
     kinds, styles and items).
  5. ✅ The creator screen.
  6. Unlocking and buying kinds and styles.

**The spike (2026-12):** a throwaway Godot project drew the rig's shapes as triangles (one draw call
per sheet), from 27 poses a sheet (3 facings x 9 poses):

| A whole sheet | Desktop | Web (headless Chromium) |
|---|---|---|
| Pixel | 20 to 28 ms | 35 to 48 ms |
| Soft (drawn at 2x, averaged down) | 42 to 56 ms | 57 to 83 ms |
| Reading the sheet back to an image | under 1 ms | 13 to 23 ms (software graphics) |

A crowd averaged 45 ms of CPU per new look on the web, so sheets are built a few poses a frame rather
than all at once. Godot's output matched the Python renders closely. Not yet measured on a real phone.

**Step 2, built (2026-12; since replaced by the 3D model and removed, in the git history):** `scripts/presentation/rig/`.
- `data/rig/parts.json` (the fixed head-space shapes), `data/rig/styles.json` (the five styles, and
  which are starters) and `data/rig/cast.json` (twelve sample players). Edited by hand.
- `RigPerson` is a line-by-line port of the Python rig: `front(look, style, phase, back, pose)` and
  `side(look, style, phase, pose)` return a `RigCanvas` (the shapes in drawing order, with the style's
  treatment). Shapes that move with the sliders are built as numbers (`RigPath`); text is parsed only
  for the data file's shapes, once.
- `RigPainter` turns a canvas into one triangle list: curves flattened, shading clipped to its shape,
  lines widened, Storybook's hatching and Inked's dots laid as geometry.
- Before the Python tool was retired, a parity check drew the cast both ways (600 poses: every style,
  view, walk, sit and lie): 0.7% of pixels differed on average, 2.5% at worst (pencil hatching), all
  at edges. `TestRig` checks paths, colours, and that every kind and feature draws in every style and
  pose. `tests/shot_rig.gd` draws the cast as a sheet per style (Pixel at its real 40 px, outlined).

**Step 3, built (2026-12):** the look is one flat map (kind, style, the five sliders, features,
clothes, colours), the same one the game draws players from.
- **The rules are data:** `data/rig/options.json` lists each field's choices, the sliders' ranges,
  which fields are colours (any `#rrggbb`; owner's decision, 2026-12: a free picker with suggested
  swatches, the server only checks it is a colour), which colours may be none, the flags, the
  defaults (the rig's own) and the kinds and styles that need an unlock. That list is empty:
  **everything is free for now** (owner's decision, 2026-12), the checks are built for step 6.
- **Cleaned the same way on both sides:** the client's `PlayerLook` (`scripts/world`) and the
  server's `Server.Look` turn any look into a valid one: an unknown choice, a bad colour or a missing
  field takes its default, sliders clamp, a locked kind or style needs its unlock, unknown fields are
  dropped. Both are held to the same vectors (`tests/world_fixtures/look_vectors.json`); the server
  keeps an identical copy of the rules (`server/priv/rig/options.json`), held equal by a test.
- **Stored by the server:** `player_looks` (one cleaned look per player) and `look_unlocks` (one row
  per owned kind or style, "kind:dino"; empty until step 6). The old appearance blob stays until
  step 4 switches drawing over; nothing carries over from it.
- **On the wire:** `load` carries `look`; `set_look` sends one, and the server cleans and stores it
  and answers `look` with what it kept (`Net.set_look`, `Net.look()`, `look_received`). The look in
  everyone's identity is the server's stored one, never the client's word for it.
- Tests: `TestPlayerLook` (the vectors), `TestPlayerBody` and `TestPlayerSheets` (every choice is in the model, every face
  has its drawing) and `server/test/look_test.exs`.

**Since 2026-12-24 a look is drawn from a 3D model, not this 2D rig** (`docs/player-3d-look-plan.md`, step 7): the looks, the options, the
styles, the server and the creator screen are as described here, but wherever it says `RigSheets`, the game now uses `PlayerSheets`
(`scripts/presentation/rig3d/`): five directions, a walk and a run, and different sheets for you, other people, a crowd and the game's own people. The 2D
drawing described below was removed the same day (it's in the git history); only its faces live on, as `tests/player_faces/`.

**Step 4, built (2026-12):** players are drawn from the rig; the paper-doll wardrobe and the dye shop are gone.
- **Owner's choices for this step:** until the creator screen (step 5, since built) everyone is the starter look in Soft, and the
  menu's Wardrobe tile and onboarding's wardrobe step are gone (the welcome card no longer offers to change your
  look). The game's own people are drawn in **Soft**, from sheets **baked ahead**. Ilse, the colour merchant, keeps
  her stall, her round and her lines, with no shop: examining her reads one of her own lines.
- **One sheet per look and style** (`RigSheets`, `scripts/presentation/rig/`), shared by everyone who looks the
  same, in the layout every character sheet uses (`SpriteActor`): rows front, side, back; columns 0-7 the walk, 8
  standing, 9 sitting, 10 lying. A 40 px cell, the feet 3 px above its bottom; smooth styles are drawn at 2x and
  shown at half with filtering, Pixel at 1x, hard-edged.
- **Built for the web build** (GDScript several times slower, no threads):
  - built a step at a time within ~3 ms a frame, each pose in two steps (its shapes, then its triangles), so a slow
    frame is never handed more than half a pose; every waiting sheet gets its three standing poses before any
    sheet gets its walk, so a crowd appears quickly (walking shows the standing pose until the walk is built,
    `still`) and fills in;
  - patterns (Storybook's hatching, Inked's dots) are drawn per pixel by a shader (`assets/rig_bake.gdshader`), not
    as geometry; curves are flattened coarser at sheet size; together a pose went from ~2-6 ms to ~1-2.7 ms on desktop
    (`tests/bench_rig.gd`);
  - drawn by the GPU into a viewport, then copied once through a finishing shader into a plain viewport that keeps
    the picture (Pixel's outline, `rig_pixel_outline.gdshader`; for smooth styles, taking the coverage back out so
    the sheet blends with no dark rim, `rig_unpremul.gdshader`). Nothing is read back to the CPU. Once whole, the
    poses' triangles and the drawing viewport are freed: a sheet in use is one texture (~0.85 MB for a smooth one,
    ~0.2 MB for Pixel); up to 12 unused ones are kept for whoever comes back;
  - the game's own people (the Bazaar's walkers, keepers, shoppers and pedlar, the carpenter; `tools/rig_people.py`)
    are baked into PNGs ahead (`tests/bake_npc_sheets.gd` writes `assets/sprites/rig_baked/`, ~1.1 MB for 92 sheets)
    and loaded, never built, so the Bazaar costs nothing to dress.
  - Measured (`tests/perf_crowd.gd`, every bot its own look, desktop under a software renderer): once the sheets are
    built, a crowd of 50 costs the same script time as the old wardrobe did (~4.6 ms a frame).
- **Seats** needed no retuning: the sitting and lying columns are placed where the old sheets had them (a seated
  figure 3 px lower than standing; lying centred 3.5 px left of the cell and 8.5 px above the feet' line), and
  every seat's `pose_lift` was tuned against those.
- **Held items** (the rod, slung and in hand, the lantern, the axe) hang off the body's own anchors,
  `PlayerView.anchor_y("hand" | "shoulder" | "top")`, worked out from the look (`RigPerson.anchors`), so they
  follow tall and short bodies and drop when seated. Look with `tests/shot_held.gd`.
- **Worlds that restyle visitors** work on the rig sheet unchanged (Nocthollow's glow, Ohmstead's wire, Glyphfall's
  print, Glintwold's facets, shadows and reflections). Clickton's bricks are built from a 1x copy of a smooth sheet,
  so they're the same size as everyone's and cost a quarter of the work.
- **Retired:** `PlayerAppearance`, `CosmeticsCatalog`, `AvatarCompositor`, `AvatarCustomizer`, `AvatarPreview`,
  `data/cosmetics.json`, the wardrobe art and its generator, the old `player.png`, the shop window and
  `ShopDirector` (the wallet it held is `MerchantDirector`'s now, with the colour merchant's companion). On the server:
  `Server.Appearance` and the `player_appearances` table, `Server.Wardrobe` and its table, the colours' item
  definitions, `Economy.purchase` and the channel's `buy` (`RetireWardrobe` migration). `load` no longer carries an
  appearance and `save` stores only the companion.

**Step 5, built (2026-12):** the creator screen.
- **Owner's choices for this step:** you on the left, large, and **tabs on the right** (the round-5 mock's layout,
  fitted to the game's 640x360); option tiles are **little pictures of you** wearing each choice; colours are
  **suggested swatches plus a "+"** that opens a picker for any colour. The extras offered (a Surprise me button,
  turning and walking the preview, undo and cancel, your companion beside you) were not chosen, so none is built.
- **Where it opens:** a newcomer meets it after the welcome card (whose button is now "Make yourself"), and the search
  for their companion waits until Done; New Companion replays it. After that, the menu's **Look** tile. It sits over
  everything; you stand still while it's up. Done draws you with the look at once and sends it to the server
  (`PresenceDirector.apply_local_look` -> `Net.set_look`), which cleans and keeps it and shows it to everyone. Done
  with no change sends nothing. There is no way to back out without keeping your changes (cancel wasn't chosen).
- **The layout is data:** `data/rig/creator.json` lists the tabs (Style, Body, Face, Hair, Clothes, Extras), each
  tab's sections (tiles, a colour row, a slider, switches), their words, each tile row's crop (the whole figure, the
  head, or hips down) and each colour's suggested swatches. Every field of the look can be changed from somewhere
  (`TestLookEditor` holds that, and that its words name real choices).
- **Code:** `LookEditor` (`scripts/world`, pure: the working look, always clean; what each field may be) under
  `CreatorScreen` (`scripts/presentation`); `ColourPickerSheet` (a saturation/brightness square and a hue strip, one
  small shader, `assets/ui_hsv.gdshader`); `RigThumb` (`scripts/presentation/rig`) draws one picture.
- **Every picture is a STILL** (`PlayerSheets.acquire_still`): one standing pose, facing you, drawn at as many texels a
  game pixel as its place on screen needs through the screen's own stretch (so the big preview is sharp on a big
  monitor; Pixel is always drawn at 1 and shown crisp). Built for the web build:
  - stills are built in the sheets' queue and budget (half a pose a step), ahead of everyone's walks, the preview
    ahead of the tiles; about 3.4 ms of desktop CPU each, whatever its resolution;
  - a still nobody holds any more is dropped before it's built, and its viewports are only made at its first step,
    so dragging a slider never piles up work or GPU textures; while dragging, the preview follows at most ten times
    a second;
  - only the open tab's tiles are drawn, and a change only re-points their pictures (no nodes rebuilt); spare
    stills are kept up to 6 MB of VRAM, so flicking between tabs is instant;
  - measured headless on desktop: a tab's pictures are all built in 2 to 16 frames.
- **Known gaps:** the stills face you, so a stub tail can't be seen on its tile or on the preview (only in the world,
  from the side); Storybook and Inked are offered like the starters, as everything is free for now
  (the mock's UNLOCK badges come with step 6).
- Tests: `TestLookEditor`, `smoke_creator`; look with `tests/shot_creator.gd -- <dir> [pixel]`.

**Open:**
- What unlocks or costs what (before step 6).
- How a world's own art style meets a player's chosen style: issue #200, which plans an art style
  for each world.

## ⬜ Deferred (future rungs — the architecture above means none force a rewrite)

- **Server-economy cosmetics** — buying *new* clothing/accessories (not just colors) still needs the
  integer `item_def_id` ↔ string catalog reconciliation + an `equip` wire message hitting `Economy.equip`.
  Today the wardrobe only offers items the player already owns (the base set); the shop path is separate.
- **Acquisition in worlds** — wire `grant()` to actual pickups/rewards; a "new!" beat.
- **`CompanionLook` resolver** — the derived-companion-appearance function above (companions still use
  their own separate rig, not this pipeline).
- **More art + polish** — per-world cosmetic drops, item thumbnails in the grid, a real 4th (left) row.

---

## Code touchpoints (built now)

- `data/rig/` — the look's rules (`options.json`), the styles and the creator screen's layout; `data/rig3d/player.json` — how the model is drawn.
- `scripts/world/player_look.gd` — `PlayerLook` (clean a look; the server's `Server.Look` is its twin).
- `scripts/presentation/rig3d/` — `PlayerSheets` (sheets per look and style, and stills), `PlayerSheetPlan` (what's on one), `PlayerStudio`
  (draws the 3D model), `PlayerBody` (the sliders), `PlayerFace`, `PlayerStyles`.
- `scripts/presentation/rig/` — `RigPortrait` (a look in a panel), `RigThumb` (a still).
- `tests/player_faces/` — the drawings the smooth styles' faces are baked from (`tests/bake_player_faces.gd`).
- `data/rig/creator.json`, `scripts/world/look_editor.gd`, `scripts/presentation/creator_screen.gd`,
  `scripts/presentation/colour_picker_sheet.gd` — the creator screen.
- `scripts/presentation/player_controller.gd` — `PlayerView.apply_look`, `anchor_y`.
- `tools/rig_people.py`, `tests/bake_npc_sheets.gd`, `assets/sprites/rig_baked/` — the game's own people.
- Tests and tools: `test_player_look`, `test_player_body`, `test_player_sheets`, `test_player_faces`, `shot_held`, `shot_world_looks`,
  `shot_creator`, `perf_crowd`, `tools/rig3d/check_player.py`.

## Notes / conventions
- Keep `PlayerLook` presentation-agnostic and headless-safe (no `SceneTree`/render deps), per CLAUDE.md — only
  `scripts/presentation/rig3d/`, `rig/` and `PlayerView` touch art.
- Data-driven: the look's rules and styles live in `data/rig/`; adding a choice is a data edit, and a new shape is a mesh in the
  player's model (`tools/rig3d/blender/elyra_player.py`), or a drawing in `FaceDrawings` for a face.
