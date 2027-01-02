# CLAUDE.md

## Project: Gates of Elyra

A cozy, 2D, companion-centered world game, built in **Godot 4** with **GDScript**,
designed mobile-friendly from the start.

### The soul of it

Every player has a single **bonded companion creature** — not a collection, but one
partner that is an extension of *you*: it travels with you everywhere, has a personality,
and over time reflects who you are and how you play. The game is a warm, living world you
inhabit *beside* that companion. The deepest appeal is companionship, discovery, and being
together with other people — not combat or completion.

### The long-term north star

Eventually this could grow into a world-of-worlds people build and visit together: a place
where the companion is the constant self you carry through many player-made worlds, and
where worlds might be experienced in 2D, 3D, or even VR. That is the destination, years
out. **Do not build the platform, multiplayer, UGC tools, 3D, or VR.** We reach it the way
Roblox and Minecraft did: by first making one small, beautiful, authored thing that proves
the core feeling is real.

-----

## Phase status — Rung 4 complete ✅ · now exploring the next direction: cozy shared *mini-worlds* + a directed-and-delegated, shape-shifting companion

**Where we are (2026-06):** the single-player core (Rungs 1–2) is proven and locked in, and
first two-player shared presence (Rung 3) proved out. The bar for every rung is *feel*,
validated by playtest — never a feature checklist.

**What proved out:**
- **Rung 1 ✅** — walking a small 2D world beside one living-feeling companion feels like
  *something*; it’s a place you want to linger in, not a tech demo.
- **Rung 2 ✅** — the companion subtly evolves to reflect how you play *and that evolution is
  now perceptible*: its resting look (ear/posture, idle liveliness, gaze, coat warmth, body
  size) mirrors its grown identity + bond, so the bond is felt, not just simulated. Cozy
  world interactions (examine, pet, call, shared-attention, companion-led discovery, the
  riverbank hunt) and local save (companion self + player appearance in `user://`) are in.
- **Rung 3 ✅** — two players share a space for the first time: each sees the other’s avatar
  *and* their bonded companion move through the world, with the right worn appearance and
  resting-look. Built behind a single transport seam (`scripts/net/net.gd`) over Godot’s
  built-in multiplayer (ENet listen-server), Solo play untouched.

**Deliberately deferred (not blockers):** persistent coat *mark*, favorite-place memory,
deeper behavioral legibility — pickup-able whenever we deepen the single-player loop again.

**Rung 4 ✅ — a small persistent shared world — is done.** We took it one step at a time.
**Step 1 ✅:** swapped the transport for raw WebSockets and stood up a *minimal authoritative
server* (Elixir/Phoenix, Bandit + WebSock) that assigns ids and relays presence. **Step 2 ✅:**
the roster now runs on **Phoenix.Presence** (a CRDT — robust crash/disconnect detection, multi-node
ready); the server adapts Presence diffs into the unchanged client wire protocol, so the Godot
client was untouched. **Step 3 ✅ (a deliberate pivot):** the game is now **online-only** — the
companion's grown self and the player's look live **server-side** (PostgreSQL via Ecto), keyed by a local
identity *token* (`user://player_id.json`); there is **no local game save and no solo/offline mode**.
Connecting to a server is required to play. Since then the shared world has *grown* well past the
original "minimal server" scope: **several worlds** (the Vale plus authored destinations), the
**Ruin** — a companion-as-actor co-op puzzle world with server-authoritative shared state — a
**bazaar/economy with player trading**, server-side **inventory**, and
**server-authoritative ambient pals**. The FEEL-first philosophy still governs.

**Next — an exploratory direction (not yet a locked rung):** author more **cozy shared
mini-worlds** people drop into and enjoy, *like the Ruin*, and give the companion a **directed,
shape-shifting form system** — it shifts into functional forms, and you both **direct** it (tap an
object = an order via its current form) *and* **delegate** to it ("Go look," never steer); the two
coexist. Still **cozy, online-only, no fail states** — challenge is opt-in, a place-not-a-task. The
design is being broken into one-at-a-time action items in
[`docs/companion-direction-design.md`](docs/companion-direction-design.md); nothing there is built
yet. **Proximity text chat** was the last-named Rung-4 step; it was never built and is **deferred,
not a blocker** — pick it up if/when a shared world wants it.

> **Usable items (2026-11, design in progress):** the answer to "once I've found the secret, why come
> back?" Items that **do things and work across worlds** (Oasis-style, no fighting): you earn coins and
> materials in replayable worlds, buy, craft or trade for items, and use them in other worlds, which each
> declare what they allow. Items open up more play and **never gate the core**. The pilot is a **fishing
> rod**, broken into one-at-a-time items in [`docs/usable-items-design.md`](docs/usable-items-design.md).
> **Step 1 (fishing itself) is built:** take the starter rod off its post by a small pond in the Vale; it
> lands on a 5-slot **hotbar** (bottom centre, keys 1-5) and the **use button** beside the companion chip
> (or F) casts into any water in any world (`FishingWater`; a world opts out with `"fishing": false`). A bite
> brings up a **timing ring** (`FishingRing`); land it and the server grants the catch into your inventory
> (`Server.Fishing`, `Server.Hotbar`). Your companion keeps you company; friends see your rod, cast and catch
> (`RodView`, relayed with your identity). Client: `FishingDirector`. **Step 2 is built too:** a **bag**
> (gear menu, `BagPanel`) lists what you carry, and the **fishmonger** in the Bazaar buys common fish and odds and ends, never
> rare fish (`Server.Shops`). **Step 3 is built:** a glass **tank** by the journal at
> home holds 3 rare fish you choose (`Server.Tank`, `TankView`, `TankPanel`, `TankDirector`); they swim, friends
> can look in, your companion wanders over to watch. **Crafting and the lantern are built:** the **tinker** in
> the Bazaar (her shop, `Server.Shops`) makes a **lantern** from a sea-glass, a
> **firefly** (examine the glass jar in the `firefly_glades` beside the secret at the end of Steamhollow or Underroot,
> so you find your way through the dark once before a lantern makes the second pass easier; one drifts down into it,
> a short cutscene; one at a time, `FireflyDirector`) and a piece
> of **driftwood** (a new fishing catch), plus 10 coins. Carried (`LanternView`), it pushes Underroot's dark and
> Steamhollow's fog back round you (`MistVeil.set_lantern` widens your clear circle; friends' lanterns are big
> pockets, `world_controller._mist_pockets`) and glows everywhere else. The hotbar's selected slot survives
> portals (`Net.hotbar_selected`).

> **The HUD (2026-11):** one job per corner, tap only. **Top-left:** the Menu button and a chip naming where
> you are ("The Vale · 2 here"); the menu is a sheet that slides in from the right (your name and friend code,
> Bag / Look / Journal as the big tiles, Friends / Sound / Guide, Return where offered, Leave set apart, and
> a folded **Developer** row for the Developer mode switch, New Companion, the inside view and the debug readout) (`GearMenu`). **Developer mode** (`DevMode` autoload, saved in `user://settings.json`) grows the bond at `bond.dev_time_scale` instead of the real `time_scale` (1), and keeps the debug readout and inside view up across worlds. The inside view (P) and the debug readout (F3), keys and menu items, only answer while it's on, and switching it off puts them away. **Who may use it is the server's to say** (#205): nobody, until `Server.Admin.developer("<name>", true)` on its console (`accounts.developer`; everyone on a dev server); nobody else has a Developer row, `DevMode.allowed` is never saved, and the server refuses their New Companion and Fill my bag. Server timings (the 3 s chop etc.) are untouched. **Right
> edge:** the companion column (`CompanionRadial`): its portrait, then Call, Pet and Go look as icons, then a
> world's own trick lit sea-glass (Howl, Go up); tapping the portrait slides the shapes out along the top. **Bottom
> centre:** the item bar (`Hotbar`), with the Bag at its end and the selected item's name above; an empty slot has a small plus: one tap
> selects it (puts away what you hold), a second opens the bag to fill it. **Bottom-right:**
> the Use button alone, with what a tap does beside it ("Cast", "Find water") (`UseButton`). A place that lends it an action and only looks round now and then needs `place_look()`, so it lets go as you walk off (`FishingDirector.places`). **Bottom-left:** the
> joystick, a faint ring that comes to your thumb (`VirtualJoystick`). Messages show in a dark pill above the item
> bar, which fades once it has been up long enough to read (`_show_hint`: about 18 characters a second, 3.5 to 14 s;
> `HINT_STICKY` keeps a line, like Reconnecting…, until another replaces it). No bond readout anywhere: the bond is felt, not shown. Built from `HudTile` + `HudIcons` (line icons). **One-time names** (pure `HudTips`): once the companion is met and nothing is over the world, the column
> names its portrait ("Tap its picture to ask for a shape.", 8 s or until tapped) and each icon beside it (4 s), once per
> device (`user://settings.json`, `hud_tips_seen`); an icon that turns up later (Howl, Go up) is named the first time. A newcomer
> in a private browser window is told on the welcome card that it will forget them (`WelcomePanel.browser_forgets`), and the web
> shell asks the browser to keep the site's storage (`navigator.storage.persist`). Tests: `test_hud_tips`, `smoke_hud_tips`, `test_hotbar_plan`, `smoke_bag`.

> **Big enough for a thumb (2026-12-28):** anything you can tap is at least `UiStyle.TOUCH` (48) canvas units on both sides, on every device
> (a unit is about a point on a phone held sideways). Build windows from `CozySheet`: its X (top right) is the way out, so no Close or Done
> button (a `modal` card keeps its buttons), `foot_button` pins an action to the bottom, `header_side` puts one beside the X, `columns` splits
> it in two, and it scrolls by itself when it's taller than the screen (by dragging anywhere: `TouchScroll`, so a hand-made button in one needs
> `mouse_filter = PASS`). Sizes and text sizes are `UiStyle`'s (`touchable`, `BODY`, `BUTTON_TEXT`, `slider`, `tab_button`). **The shop and
> the bag** are picture grids (`GridSheet`): tap a picture, and what it is and one big button are on the right. **What goes on the item bar** is
> chosen by tapping one of its five slots, shown in the bag (`SlotPicker` over the pure `HotbarPlan`: something already there swaps); buying a
> tool with the bar full asks where it should go. `tests/smoke_touch_sizes.gd` opens every window and the HUD and fails on anything under 44 or
> off the screen: **add a new window to its list**. With a renderer it saves a picture of each.

> **Colours: Sea Glass** (`UiStyle`, 2026-11): deep sea-blue panels and HUD tiles, foam text, sea-glass teal for
> the one primary action, soft coral for Leave, gold kept only for treasure (coins, "Secret found", a bite). The
> loading screens share its deep blue (`UiStyle.DEEP`, `tools/gen_loading.py`), and so does the rotate-your-device overlay.

> **Home building (2026-11):** chop wood, then have a house built at home (docs/usable-items-design.md, "Home
> building"; issue #141). **Pick up** river stones and driftwood on the Riverbank (the spec's `pickups`; examine one).
> The tinker makes an **axe** from 3 driftwood + 2 stones. With it selected, **Use** beside a tree fells it: +2 **wood**,
> and a stump everyone in that world sees until it grows back (5 min). Not in the Vale, the Ruin, Lanternfold or homes (`"chopping": false`; shaking for nuts and tapping for syrup are their own, `"shaking"` / `"tapping"`),
> and only trees that are wood. Dozewood's stuffed trees give **feathers** instead (the spec's `felled`, `Server.Harvest.felled_item`), which make a feather bed, and no nuts or syrup. A chop takes 3 s (`chop_ms`; several swings). The **carpenter** in the Bazaar (her shop;
> `CarpenterPanel`) builds you a **house** for 100 wood + 300 coins. At home, just north of the pond (in line with the way
> in), she works on it, a frame rising for 10 min (`build_ms`), then it's finished in front of you. Walk in and the roof lifts
> away (a cutaway): a kitchen, a living room with a fire, a bedroom, all bare until you furnish them. Your keepsakes stand on display plinths
> and the newest of the other finds on curio shelves (a curio cabinet lists every find); the fish tank moves in too. Every number is server config, overridable from the environment at boot
> (`CHOP_SECONDS`, `TREE_REGROW_SECONDS`, `HOUSE_BUILD_SECONDS`, ...).
> - **Server:** `Server.Harvest` (items, rules, the shared felled state in ETS); `Server.House` (`homes.house`);
>   `Server.HomeWorld` (places the house, its walls, floors, furniture solids and your finds); channel `chop` /
>   `gather` / `commission_house`, pushes `harvest` and `house` on join.
> - **Client:** `HarvestDirector`, `AxeView`, `TreeView` (fell / stump / regrow), `HouseView` (a `BuildingView`,
>   `"view": "house"`), `HouseBackWall`, `HouseFurniture`, `HouseDirector`, and the house's floor plates in `WorldArt`.
> - **Layout:** `tools/gen_home_house.py` writes the template's `house` block.

> **Background music (2026-11):** each world can have one looping track, written as a text score
> (`gates-of-elyra/tools/music/scores/<world>.score`) and rendered by `gates-of-elyra/tools/gen_music.py`. The synth is
> numpy only (no samples): `tools/music/palette.py` is the shared instruments, `fx.py` the rooms and effects, and a world's own
> instruments and sounds are in `tools/music/kits/<world>.py`. `tools/music/listen.py --compare` says how alike any two tracks are. The `.ogg` files are committed, like the pixel art. A world asks for its track with
> a `music` block in its spec (`track`, `volume_db`), and the `Music` autoload (`music_player.gd`) crossfades
> as you travel. A world with no block is quiet. Every file is rendered to -16 LUFS, and `volume_db: -22` plays it at
> about -44 LUFS (with `TRIM_DB` in `music_player.gd`, the one number that turns all the music up or down), quiet background. The gear menu's **Sound** sheet (`SoundPanel`) has a volume slider whose middle is
> that level; it's saved in `user://settings.json`. Every world has its own track (and homes share one), each
> with its own instruments; the scores say what each is for. See `gates-of-elyra/tools/music/README.md`.

> **The sounds of what you do (2026-12-30):** chopping, a tree going over, the whir of a cast, the bobber, a bite's bell, the reel, a
> catch (a rare one has its own tune), picking things up, digging, shaking a tree, coins in a shop. As the timing ring closes, notes
> **climb** and the top one sounds as it meets the circle, so a fish can be landed by ear (`FishingRing.cue`). Friends' are heard
> softer, from where they are (never their bell: you'd reach for your own rod). Play one with
> `ActionSounds.play(on, "chop", at)`: one table of them all, with their levels. The files are `assets/audio/act_*.ogg`, made by
> `gates-of-elyra/tools/gen_action_sounds.py`, all equally loud. They follow the Sound slider. Tests: `test_fishing`, `smoke_fishing`,
> `smoke_harvest`.

> **Ambient pals (2026-06):** the Vale now has **server-authoritative ambient pals** — set-dressing
> creatures that wander as shared atmosphere so the world reads as alive at low population. This is the
> server's *first* bit of world *simulation* (a per-world `Server.AmbientPals` sim ticked by
> `Server.World`, broadcast like presence), a small, deliberate step past the earlier "id assignment +
> relay only" scope. The sim also does **server-side obstacle avoidance** — an Elixir port of the
> client's `Solids` circle collision, so pals steer around trees/props/ponds authoritatively. The
> **border treeline is now generated server-side too** (`Server.WorldBorder`, baked into each spec as
> `border_trees`) and consumed by the client for drawing + its avatar collision — one source of truth,
> no client-side ring generation. It's atmosphere only: no bonding, no interaction. The companion
> "finding" beat (bonding to one of them) remains out of scope.

> **Pixel-art pipeline (2026-07):** ambient-pal sprites are generated
> from the hand-authored ASCII pixel maps in `gates-of-elyra/tools/pixelart/` (see its README — Pillow is a
> tools-only dependency; PNGs stay committed). (The players' paper-doll wardrobe sheets were made here too,
> until the rig replaced them; see "Player revamp".) `tools/gen_pals.py` baked the real animal species (cat/fox/rabbit/
> bird/wolf; all five now come from 3D models instead, see "Animals from 3D rigs") for ambient pals, rendered client-side by `PalView` when a seed pal names a `species`
> (companion-puppet fallback otherwise). Motion: `tools/pixelart/gait.py` poses the animals' real
> leg cycles (walk/trot/lope/hop) plus a 16-frame idle loop PalSprite plays at rest. **Sitting and lying
> (2026-11, #191):** a player's sheet (see "Player revamp") has a seated pose per facing, and lying on your back, face up with eyes shut (across the screen in
> profile, face and toes to the sky, mirrored for a head to the right; or seen from above for a lounger running up the screen). A seat chooses `pose` ("sit"/"lie") and `pose_lift`/`pose_clip` (`SeatLogic`); art with no pose
> columns falls back to the old standing-frame-with-the-legs-cut fake (`lift`/`clip`). What someone carries is put by while they sit or lie (`PlayerView.hands_free`; back out while it's used: `HeldItemView.keep_out`).

> **Animals from 3D rigs (2026-12, in progress):** the companion animals are moving, one at a time, from hand-drawn
> maps to sheets baked from a rigged 3D model, for consistent bodies and cheap new poses. **All five are
> done** (fox, wolf, cat, rabbit, bird), and the native creatures stay as they are. Plan and decisions:
> `docs/3d-character-rigs-plan.md`; tools: `gates-of-elyra/tools/rig3d/` (its README); models in `art-src/rig3d/`, how each is
> baked in `data/rig3d/<species>.json`. A baked
> species has its own `cell`, `density` (2 sheet pixels to a game pixel, same size in the world) and `stand_col` in
> `data/pals.json`; read a sheet through `PalView.sheet_info` / `portrait_rect`, never as 32x32. They are drawn in
> the players' Soft look (`"finish"` in the kind's file, `tools/rig3d/soft_pals.py`; `"smooth"` in `data/pals.json`: filtered); call
> `CrispPixels.dress` when a node changes which sheet it draws. A wandering animal's legs go by its average pace (`PalView`), since the server moves it in steps.
> Its legs turn over by the ground it covers (`gaits` in `data/pals.json`: each gait's stride; pure `StrideClock`), trotting
> then running (a rabbit hops, then bounds), so its paws don't slide; the bird hops, then flies, in every direction, its wings beating by time (a gait with a `beat`); pass a drawer's own `stride` to `PalSprite.draw`.
> Tests: `test_pal_sheets`, `test_stride_clock`, `test_character_feet`.
>
> **Its resting poses (2026-12-24, A-3 in `docs/companion-design.md`):** when it isn't going anywhere your companion sits, lies down
> to rest and curls up asleep (a nap in Dozewood, beside you in your nook), and now and then stretches after a rest, sniffs at
> something it has come to look at, scratches an ear or shakes itself. **A pose is only ever a picture:** it never moves or delays
> the companion, and setting off or an order puts it on its feet at once. Pure `RestPose` decides (`CompanionView._hold` feeds it
> facts; `rest_pose()` says which; `show_act(name)` asks for a small one). The pictures are a second sheet per coat
> (`<species>_<v>_poses.png`, folded; `poses` in `data/pals.json` and in `data/rig3d/<species>.json`, `data/pal_poses.json` written by
> `bake_pals.py --install`), found by `PalView.posed` and drawn by `PalSprite.draw`'s `pose`. Friends see it (`cp`, one number in the
> `state` packet, only while it isn't on its feet; only add to the end of `RestPose.CODES`). The lit Ruin has no such pictures: it sinks
> a little there, as before. Tuned by `rest_pose` in `data/companion.json` (`enabled: false`). Tests: `test_rest_pose`,
> `smoke_rest_pose`; look with `tests/film_companion.gd -- ... only=sheet`.

> **Player revamp (2026-12, in progress):** players are drawn from one 3D model (body sliders, layered
> features, a **kind**: person, critter, dino, alien, robot) in a **style** the player chooses. Soft, Pixel and Button
> are starters; Storybook and Inked unlock. Everyone starts as a person, and other kinds are unlocked or bought.
> Decisions and open questions are in `docs/player-appearance-design.md` ("Player revamp"). World art styles are
> planned separately (#200).
> - **The model** (2026-12-24, `docs/player-3d-look-plan.md`): `art-src/rig3d/player.blend`, built by script (`tools/rig3d/`), exported to
>   `assets/rig3d/player.glb`; it holds every hairstyle, garment, head and extra. The game draws it live, in all five styles (`scripts/presentation/rig3d/`):
>   `PlayerBody` (the sliders move bones), `PlayerFace`, `PlayerStudio` (a hidden studio: one pose from every direction in one shot, finished by
>   the style's shader). How it's coloured, sized and paced is `data/rig3d/player.json`. After changing the model or a style, run
>   `tools/rig3d/check_player.py` (live against the scripts). The faces the smooth styles wear are drawn in
>   `tests/player_faces/face_drawings.gd` and baked by `tests/bake_player_faces.gd`.
> - **The look** is one flat map, cleaned by the rules in `data/rig/options.json` on both sides (`PlayerLook`,
>   `Server.Look`, the same vectors; the server's copy in `server/priv/rig/`), kept in `player_looks`, sent with `load`
>   and `set_look`, and in everyone's identity as the server's own copy. Any colour; what the first build had
>   is free, and the Bazaar's tailor and hatter sell 13 more (hats, a robe, a cape, ...: `locked` in the rules, `look_unlocks` per player). The
>   server alone judges the locks: to draw anyone, use `PlayerLook.drawable`, never `clean`.
> - **Drawing:** `PlayerSheets` builds ONE sheet per look and style, shared by everyone who looks the same, one shot a frame (everyone's
>   standing picture first). `PlayerSheetPlan` (pure) says what a sheet holds: `full` (yours: five directions, run 16, walk 8, breathing 16), `others`, `crowd`
>   (three directions, once more than 24 others are drawn: `CrowdBudget.sheet_size`), `people` (the game's own, baked ahead), `still` (one picture for a
>   panel). Drawn by the GPU, never read back. `SpriteActor.pick` says which picture shows someone; legs turn over by the ground covered (`StrideClock`): a walk
>   under about 42 px/s, a run above. `PlayerView.apply_look(look, style)`; held items follow the hand in every picture (`PlayerView.hand`, `grip`), other
>   attachments ask `anchor_y`. A world with its own medium redraws a sheet a few poses a frame (`ScratchLook`, Clickton's bricks included).
> - **The game's own people** (the carpenter at home, Lingerlong's bartenders) wear looks in Soft
>   (`tools/rig_people.py`, through `gen_home_house.py` and `gen_lingerlong_world.py`), baked ahead into
>   `assets/sprites/rig_baked/` and `data/rig_people.json` by `tests/bake_npc_sheets.gd`, then `tools/rig3d/fewer_colours.py` (re-run both when the model, Soft or those looks change).
> - **The creator screen (step 5, built):** `CreatorScreen` over the pure `LookEditor`, laid out by
>   `data/rig/creator.json` (tabs Style, Body, Face, Hair, Clothes, Extras; their sections, words and suggested
>   swatches). You stand large on the left; the tabs on the right hold little pictures of you with each choice,
>   colour dots with a "+" for any colour (`ColourPickerSheet`, one HSV shader), sliders and switches. Done draws you
>   at once and sends the look (`PresenceDirector.apply_local_look` -> `Net.set_look`). A newcomer meets it after
>   the welcome card (the search for their companion waits); after that it's the menu's **Look** tile. Every picture
>   is a STILL (`PlayerSheets.acquire_still`: one standing pose at the resolution its place on screen needs, drawn by
>   `RigThumb`); stills are drawn before any sheet, the preview first, dropped unbuilt when a slider has
>   moved on, and kept as spares up to 6 MB. Look with `tests/shot_creator.gd`.
> - **Retired:** the paper-doll wardrobe (catalog, compositor, customizer, its art) and the Bazaar's dye shop (Ilse
>   is the tailor now).
> - Look at held items with `tests/shot_held.gd`, and one player in every world's look with `tests/shot_world_looks.gd`; `tests/perf_crowd.gd` gives every bot its own look and says how long the sheets took.

> **Companion path planning (2026-07):** the companion can now route AROUND walls instead of only
> sliding along them (the maze was the acid test). Two pure-logic `scripts/world` modules in the
> `Solids` mold — `NavGrid` (a walkability grid rasterized per world from the same solid list,
> plus grid A* and an exact clearance line-of-sight test) and `NavAgent` (a small stateful
> route-keeper: throttled replanning, waypoint string-pulling, a stuck fallback) — consumed at the
> body's one steering choke point (`CompanionView._apply_movement`). The brain stays geometry-blind;
> direct steering remains the default whenever the straight line is clear, so open-field feel is
> untouched, and every behavior (follow, come, lead, wander) gains routing for free. Tuned by the
> `nav` block in `data/companion.json` (`enabled:false` restores pure wall-sliding); the debug
> overlay draws the live route as a polyline.

> **Its shape (2026-07):** the bonded companion WEARS one of those real animals and now and then shifts
> into a different one. The species is cosmetic (it never touches the brain/bond/grown self), decided by a
> small presentation-agnostic `CompanionForm` (`scripts/world`) and drawn by `CompanionView` through the shared `PalSprite` core (refactored out of `PalView`, so pals and the
> companion draw identically). It IS relayed over the identity packet so a shared world stays coherent
> (friends see the same animal). Tuned by `daemon_form` in `data/companion.json` (`enabled:false`
> restores the classic procedural rig, which is still the fallback when no pal art is present).
>
> **Its own animal (2026-12, L-13 in `docs/companion-design.md`):** the owner had played a lot and couldn't tell which
> animal theirs preferred, so every companion is now ONE animal, in one coat (`own` in its self), from the moment it
> appears and 80 to 90% of the time once bonded; every other shape is a visit of a minute or two, as a feeling begins. In
> the row of shapes (tap its picture) its own comes first with a small heart, and each shape is shown in this companion's
> coat as it. The first meeting ends with it as its own animal and says which. A shape you ask for is held as before.
> **It is born as one and leans toward how you PLAY, over the long run, never how you're acting just now** (the owner's
> rule). Pure `PlayStyle` (on the self as `style`, saved) keeps five averages over many hours (20 h half-life), each set
> against a middle player: still or sat = cat, the same ground = rabbit, new ground = bird, looking into things = fox,
> company (pets, calls, other people) = wolf. Nothing changes in the first 8 hours of play; then another has to have
> fitted clearly better for 5 more, and 12 h go by before the next. When it changes it trots up to you, runs through its
> shapes and comes to rest as what it is now, and one line says which and why (`CompanionView._update_own_animal`,
> `became_itself`); one from before all this shows you which it is, once. The middle player (`usual`, `spread`) is made up:
> re-centre it from saved styles when there are enough. Tuned by `daemon_form.own` (`enabled: false` restores the older
> rules) and `play_style` (`enabled: false`: it stays what it was born as). Tests: `test_own_animal`, `test_play_style`,
> `smoke_own_animal`.
>
> **Form as feeling (2026-12, L-1 in `docs/companion-design.md`):** the shape answers the moment, not only a
> clock. Pure `FormFeeling` (`scripts/world`) reads calm (you've stopped or sat down: cat, rabbit), lively (you've
> just arrived, or set off after a rest: bird, fox; it fades) and guarding (apart from you a while, or a dark place:
> wolf); `CompanionForm.update` takes the feeling, shifts to an animal that answers it (never within 40 s of its last
> shift; with its own animal on, only as the feeling begins and only for a visit), then goes back to its own. A shape you asked
> for and a world's `postpone_form_drift` still win. A world's spec can carry `form_mood`: `feelings` adds to a
> strength there (Underroot and Steamhollow add to guarding), and `avoid` keeps the shape its secret needs out of a
> feeling's choice, so the place never gives it away. Tuned by `daemon_form.feeling` (`enabled: false` restores the
> old clock alone); the debug readout shows the feeling. Tests: `test_form_feeling`.
>
> **Anticipation (2026-12, L-2 and L-3 in `docs/companion-design.md`):** the companion guesses which **place** you're
> going to and shows it. Places are things you examine, seats, fishing spots and the way out (`examine:<id>`,
> `sit:<id>`, `fish:<cell>`, `leave:<id>`). Pure `PlayerHabits` (saved in the companion's self as `habits`) counts, per
> world, where you go and what followed what, and across worlds which kind follows which; pure `IntentGuess` (five
> times a second) weighs that against the way you're walking. `AnticipateAction` (social band) then either **glances**
> at the place while keeping pace (even a fresh companion, sometimes) or **goes ahead**, waits looking back, and hops
> when you arrive (never when fresh, up to 70% of sure guesses when fully bonded). A habit alone can be a guess before
> you move ("with the rod out you go to that bank"). It never steers: go elsewhere and it lets go; any order ends it.
> `CompanionView` gathers the places and sends the brain only those near you; `note_player_event` is how a director
> tells it what you did. Tuned by `anticipate` in `data/companion.json` (`enabled: false` turns it off); the debug
> readout shows the guess. Tests: `test_anticipate`, `smoke_anticipate`.
>
> **Memory (2026-12, L-7 in `docs/companion-design.md`):** the companion remembers where things were felt. Pure
> `CompanionMemory` (saved in its self as `memory`) keeps, per world, a visit count and up to 8 places with a warm and a
> sour strength: resting still together warms a spot (the warmest is its **favourite place**), as do a welcomed pet, a
> landed fish and a find it led you to; a pet it shied from or being left far behind sours one mildly (half gone by the
> next visit, healed by a warm moment). It also keeps other players' companions it has met as an opaque id and a count
> (20 at most, never a blocked player). `RecallAction` (social band) shows it: when you've stopped near its favourite
> place it sometimes walks there, lies down and looks back at you (more with bond; walk off and it comes along); it
> hesitates at a sour spot; it trots over to a companion it knows and is shy of a stranger's; on new ground it roams
> wider, and on old ground it no longer changes shape just for arriving. `CompanionView` asks
> `PresenceDirector.companions_near` for the others; `note_moment` is how a director tells it what was felt. Tuned by
> `memory` in `data/companion.json` (`enabled: false` turns it off); the debug readout has a "remembers:" line. Tests:
> `test_companion_memory`, `smoke_memory`.
>
> **Being alive (2026-12, A-1 and A-2 in `docs/companion-design.md`):** the owner's worry was a companion that is
> autonomous but not lifelike, so the continuous things come before more one-off beats. **Needs** (pure `CompanionNeeds`,
> on the self as `needs`, not saved): energy, curiosity, closeness and play build and are spent over minutes, and bend
> what it already does: a tired companion ambles, roams less and lies down by you seconds after you stop (`RestAction`,
> `at_rest`; a fresh one only after about 90 s); built-up curiosity sends it off sooner and further; having been apart it
> keeps nearer; play that has built up comes out as one **frisk**, a dash round you (`FriskAction`). Every scale is 1 at
> the start of a session. **Always-on attention** (pure `CompanionGaze`): while it follows, potters, stands or lies
> about, its eyes go every second or few to what is near, moving and new (people, other companions, creatures from
> `AmbientPalDirector.creatures_near`, places), then away again. Tuned by `alive` in `data/companion.json` (`enabled:
> false` turns it off); the debug readout has a "feels:" line. Tests: `test_companion_alive`.
>
> **Steadier, and rougher movement (2026-12, A-4 and A-5):** the owner found it switched actions too often, so A-4 was
> built as the opposite of "changing its mind". A choice just made is held 2.5 s against others in its band
> (`CompanionArbiter`; higher bands still break in, idle is exempt); Follow keeps bidding while you walk, so it keeps
> pace; the pause between roams runs slower while you walk and not at all on its way back, longer with bond; and before
> walking to its favourite place or a companion it knows it stands a moment, looking there and then at you. Tuned by
> `steady`. **Closeness** (owner: a bonded companion sticks close; distance is a fresh one's look): with bond it matches
> your walking pace instead of trailing and sprinting (`CompanionActions.follow_speed`), potters within 150 px
> (`wander_min_radius`) and drifts back sooner (`follow_deadzone_bonded`, `comfort_bubble`); fully bonded it is within
> 120 px about 87% of the time (was 31%). Pure `GaitRough` (A-5), at `CompanionView._apply_movement`, makes its own movement less exact: a beat late
> off the mark, a pace that drifts, a shallow curve, easing in. Orders and routes round walls are walked exactly. Tuned
> by `gait`. Both have `enabled: false`. Tests: `test_companion_steady`.

> **Wants of its own (2026-12, L-6 in `docs/companion-design.md`):** a need that has built opens a **want**, a small
> project it ASKS you along on. **Show:** you have stood about and its curiosity has built; it looks at you, takes a few
> steps toward a place, looks back (up to three tugs). Walk its way and it leads you there, waiting if you fall behind,
> and is delighted on arriving; the place warms in its memory. The place is one it likes (a warm place it remembers) or
> a thing you have never been to. **Rest:** tired while you walk on, it lies down and watches you; stop and it comes to
> lie by you. Not coming is never a failure: it lets out a breath (the `sigh` cue) and comes along, then asks nothing
> for 3 minutes, longer after each no. A Call is a no, a pet changes nothing, another order drops it; a brief look
> elsewhere only pauses it. A fresh companion never asks; never while you sit or fish. Pure `CompanionWants` (on the
> self as `wants`, not saved) under `WantAction` (social band). Tuned by `wants` in `data/companion.json` (`enabled:
> false` turns it off); the debug readout has a "wants:" line. Tests: `test_companion_wants`, `smoke_wants`.

> **Ways of its own (2026-12, L-12 in `docs/companion-design.md`):** small habits that this companion has and yours alone,
> so you come to know it by them. Five from birth, one of each kind: how it **walks** with you (at your left hand, in front
> glancing back), how it **lies down** (turns round twice, across your feet), what it does as you **stop or set off**,
> something growing or living it can't pass (smells flowers, runs round trees), something **made** (says hello to lamps,
> reads every sign). It picks up a few more over many hours, each from what you do together most (fish, sit, pets, what you
> look into). The same each time, nearly every time its moment comes; never over anything else it is doing, never in the
> way of an order. The list is data: `data/ways.json`, 77 habits, each a sentence and a few plain steps, so a new one needs
> no code. Pure `CompanionWays` (on the self as `ways`, saved) has every rule, `WayRunner` plays the steps, `WayThings`
> knows what stands about in a world by kind; `WayAction`, `RestAction` and `ComeAction` give them the body, and the brain
> moves its follow point for how it walks (`exact`, so `GaitRough` leaves it alone). `SeatDirector` lets it lie down its own
> way before holding it at rest (`lie_down_by_you`). A world names nothing: a new prop type is recognised by the words in
> its name (`kinds` in `data/ways.json`), and `test_companion_ways` fails if a world has fewer than four kinds of thing.
> Tuned by `ways` in `data/companion.json` (`enabled: false` turns them off); the debug readout lists its habits in plain
> words. Tests: `test_companion_ways`, `smoke_ways`; look with `tests/film_companion.gd -- ... ways=<id>`.

> **It tries things on you (2026-12, L-14 in `docs/companion-design.md`):** now and then it does some small cheeky thing to see
> what you'll do, and what gets a reaction it does again. Twelve so far: standing about, it hides behind a tree and peeps out,
> dashes off and looks back, pounces at your feet, creeps up behind you, goes behind a tree and comes out as another animal;
> walking, it leaps out as you pass or sits down in your path; as you walk up to it, it skips back out of reach. **What you did**
> is read from the next few seconds: going over to it, stopping for it, turning to look, catching it and always a pet are a yes;
> walking off, or calling it away from the in-your-face ones, a no; nothing at all a mild no; you not being there doesn't count.
> The ones you like it does more, the ones that get nowhere it drops for hours, and one you've liked twice is the two of
> you's own game, among the first things it does in a world. The first is about a minute after you arrive, then every few
> minutes. Never on you while you're hurried, seated, fishing or have something open; any order ends it at once; ignoring it is
> never a failure; the player is never told. The list is data (`data/tries.json`). Pure `CompanionTries` (on the self as
> `tries`, saved) has every rule, `TryRunner` plays the steps (a `WayRunner` that watches you), `HidingPlaces` knows where it
> can't be seen; `TryAction` (social band) gives it the body. **Where it can hide** is `data/cover.json`, measured from the tree
> pictures by `gates-of-elyra/tools/gen_cover.py`: run that again when a world's trees change or for a new world. While it's
> hidden nothing gives it away (`CompanionView.is_hiding`: the crown stays solid, no marks), and while it's another animal
> (`CompanionForm.pretend`) its portrait keeps its own (`portrait_form`). While it plays, a pet reaches it from further off
> (`pet_reach`). Tuned by `tries` in `data/companion.json` (`enabled: false` turns them off); the debug readout has a "tries on
> you:" line, and Developer mode offers "Try a trick on me (dev)". Tests: `test_companion_tries`, `smoke_tries`; look with
> `tests/film_companion.gd -- ... try=<id> ...`.

> **One mind, and the emotional core (2026-12, M-1 in `docs/companion-design.md`, "One mind"):** the owner's direction
> for the companion is now feelings, motives, prediction and a model of you as ONE mind (M-1 to M-4), under an **always
> competent** rule: its feelings change HOW it does things and what it does unasked, never WHETHER it gets things right
> (no wrong beliefs about the world, nothing the player has to work around; only a guess about YOU may be wrong).
> **M-1 is built.** Pure `CompanionFeelings` (on the self as `feelings`): three numbers (valence, arousal, security) on
> two timescales. Every event is **appraised** by whether it was wanted and expected (`feel(kind, facts)` over the config's
> `events` table: delight, content, resigned, startled, curious) and leaves half of itself in a **mood** that lasts
> minutes; needs going unmet lean on the mood. The mood is saved with the time and fades by the time away, so re-joining
> keeps it and tomorrow starts fresh. What shows is the mood and recent events with its usual self taken out
> (`shown()`), so a companion in its ordinary mood moves exactly as before. `carriage_of` turns that into pace, how near
> it keeps, range, pauses, posture, a spring in its step, how often its eyes come to you; applied only to its own
> behaviours, never an order. Reunions are sized by the absence (apart, a long sit, hours away). Being strongly glad to have you back comes
> out as the frisk. Its shape leans with it (`FormFeeling.set_lean`). Friends see it: the mood rides the identity as
> `companion_mood` (server passes three clamped numbers), `CompanionView.apply_remote_mood`. Tuned by `feelings` in
> `data/companion.json` (`enabled: false` restores the older feeling alone); the debug readout has a "mood:" line. Tests:
> `test_companion_feelings`, `smoke_feelings`.
>
> **A model of you (2026-12, M-3 in `docs/companion-design.md`, "One mind"):** the companion tracks its player as
> someone with attention, a manner and tastes. Pure `PlayerModel` (on the self as `you`), four parts, all guesses about
> the PLAYER. **How you seem** (not saved): from your pace, turning, stopping and taps, one word (settled, idle, ambling,
> walking, exploring, restless, hurried), each with a `manner`: scales on what it does by itself (hurried: roams less,
> never asks you along; exploring: ranges wider; restless: play builds; settled: lies down sooner). It also leans on
> the mood (`you_stir`) by temperament: an energetic companion matches you, a calm one keeps level and keeps nearer.
> **What you noticed** (per visit): places you stopped by against places you walked past, kept apart from where ITS
> eyes went; a show want favours what you walked past (`regard`). **Your tastes** (saved): counts per tag of what you
> examine, sit at and linger by; `taste(tags)` scales a show want's choice. **What you answer warmly** (saved): a weight
> per behaviour of its own (show, rest, frisk, ahead, lead, roam) from coming along, pets and Calls;
> `liking(key)` maps it into a narrow band. An action names its behaviour with `liking_key()`; the places the body
> hands the brain carry `tags`. Plain walking leaves every scale at exactly 1, and no order is touched. Tuned by `you`
> in `data/companion.json` (`enabled: false` turns it off); the debug readout has a "you:" line. Tests:
> `test_player_model`, `smoke_you`.
>
> **Prediction (2026-12, M-2 in `docs/companion-design.md`, "One mind"):** it always expects something of you, and
> the gap is **surprise**. Pure `Expectations` (on the self as `expects`, saved): per key a running average, how much
> you vary and how often it was seen (`stay:<world>:<place>`, `stay:kind:<kind>`, `pause`, `visit:<world>`,
> `come:show|rest|lead`). The brain times your stays, pauses and visits and gives the actions two facts:
> `expect_rest` (where you usually stay long it lies down at once, where never, it stays up) and `expect_ask` (near the
> time you usually leave a world it asks you along to nothing). Going elsewhere when habit was sure, or getting up much
> sooner than usual, is a double-take: `_surprise` makes it a feeling (the `surprise` event), a "perk", its eyes to
> you, and more curiosity. How expected your coming along was shapes the `came` and `declined` feelings. It predicts
> the player only, never the world. Tuned by `expect` in `data/companion.json` (`enabled: false` turns it off); the
> debug readout has an "expects:" line. Tests: `test_expectations`.
>
> **Composed behaviour (2026-12, M-4 in `docs/companion-design.md`, "One mind"; logic only, no new art):** on its own
> time it chains two or three small **pieces** that nobody wrote. Pure `CompanionComposer` (on the self as `composer`,
> not saved): go to, look at, sniff, circle, call, wait, show, lie down, each on a target (you, a thing near you, a
> creature, a warm place it remembers). A beam search scores a chain by how much it eases its pressing needs, times the
> mood's liking for each piece (exactly 1 in its ordinary mood), less the time it takes; it picks among the best three.
> `ComposeAction` (social band) runs it: only while you stand still with it near, never for a fresh companion, during a
> want or when you seem hurried; dropped on any order, when you walk on, or far from you. It only plans something that
> needs you there if you usually come (`come:compose`), and you not coming is let go with no fuss. The brain gathers
> the targets once a second (`_update_compose`). Planning costs about 3 ms on desktop, only when a need is pressing, at
> most every 6 s. Tuned by `compose` in `data/companion.json` (`enabled: false` turns it off); the debug readout has a
> "doing:" line. Tests: `test_companion_composer`. Not built: carry and touch pieces.

> **Your companion, drawn live (2026-12-21; OFF for now):** switched off when the realistic fox came in (the owner's
> choice), until its live poses are tuned for the new model (`docs/3d-character-rigs-plan.md`, "Drawn live", lists what that
> takes). When it's on: the owner's decision: your OWN companion is drawn
> from its 3D model as you play, and everyone else's stays on sheets (baked from the same model). So its pose can
> answer the moment: its head follows its eyes while its body walks on (always with its face in view, unless it looks
> at something behind it), it looks up at you, its tail and ears carry its mood, it sits when it means to stay, lies
> down, stretches, bows, points. Pure `LivePose` (`scripts/world`) turns plain facts into dials; `LiveRig` turns the
> dials into bones and a picture in the baker's own pixel look (`data/rig3d/<kind>.json`, `assets/rig3d_*.gdshader`);
> `LiveBody` gives it to `CompanionView` in place of the sheet. **A pose is only ever a picture:** it never moves or
> delays the companion. Only the fox has a model; any other shape, a world that remakes everyone (Clickton's bricks, and
> the ones redrawn in their own medium, whose `ScratchLook` redraws a sheet once and keeps it: `CompanionView._remade`) and
> whatever needs a whole sheet (`form_sheet_info`) use the sheet, and so does a device that turns out not to be able to
> draw it (`LiveBody` looks at one picture, once a session). Tuned by `live_body` in `data/companion.json` (`enabled: false` puts everyone back on
> sheets); Developer mode offers "Companion from its sheet (dev)", and the debug readout has a "body:" line. Tests:
> `test_live_pose`, `smoke_live_body`, `tools/rig3d/check_live.py` (live against baked, pixel by pixel); look with
> `tests/shot_live_pose.gd` and `tests/film_companion.gd`. See `docs/3d-character-rigs-plan.md`, "Drawn live".

> **The first meeting (2026-08):** a brand-new (or freshly reset) companion is no longer simply
> *issued* — it's **found**. An unmet companion (`CompanionSelf.met`, server-saved) starts hidden in a
> small flock of wild, **shape-shifting** creatures milling around the player (every animal re-rolls
> its species on a ~15 s interval, so none can be told apart by looks); the true one — pre-assigned,
> never player-picked — roams a disc centred on the player a little bigger than the screen. Examining
> a wild one earns a polite "no spark" line and it walks off; examining the true one plays a little
> bonding ceremony (it stills, meets your eye, bounds over, flickers ecstatically through its shapes,
> comes to rest as its own animal with hearts), then the real companion steps out of the flock wearing that very animal, and
> the bottom-right companion radial appears for the first time. Client-side and personal (a friend
> just sees your ordinary companion while you search); ambient pals stand aside during the search so
> every visible animal belongs to it. Built as `EncounterDirector` + `EncounterPal` (presentation)
> over `WildWander` (pure logic, tested); tuned by the `encounter` block in `data/companion.json`
> (`enabled:false` restores companions that are simply met). "New Companion" now replays the finding.

> **The Gateway (2026-10):** the Vale is the one **hub**, and its door to the whole catalog is a single
> big **Gateway** at the western Threshold (the spec's `gateway` block). Walking in opens a searchable
> **world picker** (`WorldPicker` over the pure `WorldDirectory`) fed by the server's **world directory**
> (`Server.Worlds.directory` via the channel's `list_worlds` → `world_list`: name/blurb/tags search over
> new catalog card columns, `listed`/`featured`, plus a live per-world player count from Presence). A
> world added to the catalog needs **no portal and no Vale edit**: you arrive at its spawn, and its way
> home (any portal back, or the now-default "Return to the Vale") sets you down at the Gateway, since
> `WorldRouter` remembers you left by it. The Gateway is the Vale's **only** doorway now (the small
> direct portals are gone), and **every world has a small portal home in view of where you arrive**, all
> pointed at the Gateway: about 160 px off (over a second's walk), so a step the wrong way never sends a newcomer
> straight back (`test_world_portals`; your own home's stays by the door). In fog or dark (Steamhollow, Underroot) the
> portal glows through (`MistVeil`, the fog's `lit.portals`). Portals are pixel art (`tools/gen_portal.py`): a mossy stone ring for the
> small ones, a grand carved arch for the Gateway, each with a tinted swirl and glowing runes, drawn by
> `PortalView` as y-sorted nodes in the Scenery layer so you can walk behind them.

> **Nocthollow (2026-10, redrawn 2026-12-30):** a big (4500×3500) bioluminescent night planet for walking, looking and touching, with no goal
> and no puzzle. Eight regions ring a glowing lake, and it's reached through the Gateway (featured). It **re-skins itself** through a per-world
> `art` block in its spec, deep-merged over `data/art.json` by `ArtStyle.load_style`; any later world can do the same. Tree entries take an
> optional kind, `[x, y, "crystal_spire"]`, and collide like trees.
> - **Whoever walks carries a pool of darkness** (friends too): plants and creatures in it put their light out and shut, and the light closes back in
>   once they stop. How it's drawn: see "Each world in its own medium".
> - **Native creatures** (lumejelly, glimmerhop, stiltwhisk, driftray, lanternsnail) are server-simulated ambient pals. They make off from whoever walks
>   by and come nearer to somebody long still (the spec's `shy`, `Server.AmbientPals`), they're examinable for their lore, and they're flagged
>   `"form": false` in `data/pals.json`, so the companion never shifts into them.
> - Glow-plants marked `"flare": true` blaze up when touched, and the server relays the flare to everyone in the world (`flare` → `flared`, a
>   stateless relay).
>
> Layout, lore and what grows where: `tools/gen_nocthollow_world.py`.

> **Bobbledown (2026-11):** the one world that **breaks from the pixel art**. It's a soft, round,
> pastel world (3800×3000) that was *breathed, not built*. Its story: the Old Burbler sleeps under
> the Fizzwell, a lagoon that never stops fizzing, and every bubble it breathes out became a hill, a
> tree or a creature. Nothing there has a corner; visitors stay pixel, the square ones, on purpose.
> Reached through the Gateway (featured).
> - **Smooth art:** `gates-of-elyra/tools/softart/bobbledown.py` (Pillow + numpy) shades spheres and
>   supersamples them into `@2x` PNGs. The client draws any `@2x` image at half size with linear
>   filtering: trees and growths (`TreeView.tex_scale`), props (base, tint, then an untinted
>   **gloss** layer; they **wobble** like jelly when touched) and creatures (`"hd": true` in
>   `data/pals.json`).
> - **Soft ground:** a world's `ground` entity can render `"soft"`. That gives pastel dapples,
>   rounded candy-ribbon paths, perfectly round ponds that **fizz**, and no grass. `AmbientLife`
>   gains drifting, popping **bubbles**. An `actor_look` with a `bubble` block puts every player
>   and companion inside a soap bubble of their own (`VisitorBubble`), which pops into being on
>   arrival and wobbles as they walk: you're just a visitor here.
> - **Native creatures:** bobbling, puffkin, wobbler, rollypoll and bubblefin.
> - **Secret (W-6):** ring all seven chime-bubbles in one visit and the Burbler's first breath
>   rises. This is a new reveal type, `touch_all`, checked by the server from the flares it relays.
>
> Layout and lore: `tools/gen_bobbledown_world.py`. Art: `gates-of-elyra/tools/gen_bobbledown.py`.

> **Clickton (2026-11):** the second world that doesn't reuse the shared art, and the first to use the
> world packs for it: a small **city made entirely of small colourful bricks** (not called by the
> obvious name). Everything is a brick, you and your companion included. No people, no creatures.
> - **Ground:** a studded baseplate, through the existing pixel ground (`ck_terrain.png` via the art
>   block's `ground.terrain`, loose bricks as its litter). **Plates** (`WorldArt._parse_plates`, the
>   spec's `plates`) are flat rectangles laid on it: roads, pavements, plazas, the studded water.
> - **Buildings:** the spec's `buildings`, each a `BuildingView` (`scripts/presentation`), a y-sorted node
>   in `Scenery` (so you walk behind one) built from tinted brick-course, stud and roof tiles plus rects:
>   awnings, windows, doors, stepped tiers, chimney smoke, flags, a clock. It fades while your pair stands
>   behind it. Footprints collide through `Solids.rect_solids` (a stack of segment solids, so the nav
>   grid understands them with no change).
> - **Everyone is bricks:** an `actor_look.brick` marks every player and companion (`OtherworldLook`) so
>   their sheets are drawn rebuilt out of studded bricks (`BrickLook`, cached CPU work in the sheet
>   drawers), whatever they wear: a worn outfit is flattened into one picture first, then each 2x2 texel
>   cell becomes one brick in its texels' majority colour (each source colour nudged toward a stock brick
>   colour once). The grid rides each frame's top row, so the walk's bob carries the bricks rather than
>   re-cutting them; the outline becomes a darkened rim, and eyes/glasses stay printed on. No new
>   per-animal art.
> - **Dense and tall:** a 2000x1520 packed city of narrow lanes, like the Bazaar. Each block is a TALL
>   front row facing the lane to its south and a LOW back row behind it, because a building hides the
>   lane just north of it (so buildings south of a lane stay low). One small square holds the fountain.
> - **Secret:** one rainbow brick in a cottage wall at the quiet west end of the Quay Lane (`reveal:
>   always`). It is a real wall brick (`inlay` row/col in the cottage's courses) with slow bands of every
>   colour swirling through it. The building draws it (WorldArt would paint it under the building, so its
>   type is `unseen`); taking it clears it. Its keepsake draws at home as a little striped brick.
> - Art: `gates-of-elyra/tools/gen_clickton.py` over `tools/brickart/bricks.py` (an oblique voxel renderer; Pillow
>   only). Layout and lore: `tools/gen_clickton_world.py`. Pack builds pick the world up with no wiring.

> **Drifthallow (2026-11, redrawn 2026-12):** the pilot of the template for the next worlds: a **snowfield** (now a woodblock print)
> (3200×2400): deep untouched snow, snow-laden pines, frozen birches, a frozen lake, and footprints
> (yours, your companion's, friends') that are cut into the snow and fill back in (`GlowTrail`'s `snow` style).
> Reached through the Gateway (featured); its own look through the `art`
> block. **Secret:** a snow-hare's den holding a frost-flower that never melts. The hare's tracks are
> invisible; only the companion wearing a **fox** can read them. As you come near the scent spot your
> companion, in any shape, stops and points toward it (range and frequency by bond, like the Riverbank);
> a fox then trots to the spot by itself, sniffs, then
> **leads** you along the trail (`GuideAction` on the command band, driven by the pure `TrailGuide` through
> `TracksDirector`), laying bright paw-prints, waiting if you fall behind; in any other shape it just
> plays in the snow. New reveal type `tracks` (server checks "this world, standing at it", like
> `stillness`). Art: `gates-of-elyra/tools/gen_drifthallow_wood.py`; layout, lore and the secret:
> `tools/gen_drifthallow_world.py`. Every finer choice is listed, open for review, in
> `docs/home-world-and-secrets-design.md` ("Drifthallow (pilot)").

> **Dozewood (2026-11):** a drowsy forest at a long lilac dusk (3200×2400): mossy hollows, hammocks, slow
> hanging lamps, everything at half speed; reached through the Gateway (featured). **Secret:** a place your
> companion dreams of. It only dozes in one of four nap spots when it feels *safe* (a pet it welcomed, you
> still beside it, calm; bond makes it quicker), then dreams of the Crooked Arch in a thought bubble; walk
> there together and a dream-lantern is waiting. New reveal type `dream` (server checks "this world, standing
> at it"). Pure `DreamGate` (`scripts/world`, tested), `DozeDirector` + `DreamBubble` (presentation), and
> `CompanionView.set_resting`. Everything is **pillows** (see "Each world in its own medium"); layout, lore and the secret:
> `tools/gen_dozewood_world.py`. Every finer choice is listed, open for review, in
> `docs/home-world-and-secrets-design.md` ("Dozewood").
>
> **The Hollow Fire** (2026-11, the first of Dozewood's "living in the wood" pieces, `docs/dozewood-replay-design.md`,
> "Third pass"): a fire ringed by three logs near where you arrive, a place to sit and be together, with nothing to do
> or complete. It burns brighter the more people sit round it and slowly back down after they go (pure `FireCircle`,
> from who is drawn seated, so nothing is sent), and the dreams of the sitters' companions drift up in its smoke, taking
> turns (your companion's dream, from its nap, rides your identity as `dream`). Every toadstool is a seat too, and
> both hammocks lie you down, in the sling (its front edge is a sprite in the scenery, shown over whoever lies there:
> the art block's `props.front`, `Scenery.add_prop_fronts`, `SeatDirector.bind_fronts`). While you sit, a row of **gestures** (wave, yawn, hum) sits above the Use button; everyone sees them over
> your avatar (`gesture` -> `gestured`, `Server.Gestures`, only the kinds the spec's `hangout.gestures` offers), and a
> yawn near your companion is catching. Proximity chat is a separate, later effort. `HangoutDirector` + `FireView`,
> `GestureBar`, `GestureFx`; spec `hangout`, `seats`, `fences`, `sit_lines`. Tests: `test_fire_circle`,
> `smoke_hollow_fire`; look with `tests/shot_hollow_fire.gd`.
>
> **The chimes** (#185): six hanging tubes west of the fire. Tap one, examine it, or Use near them ("Ring") and it rings for
> everyone in the world (`chime` -> `chimed`, `Server.Gestures`); the hum gesture plays a soft note too. Every note is Ab major
> pentatonic, the key of Dozewood's music, so anything played together sounds right. These are the game's first world
> sounds: short `.ogg`s rendered by `gates-of-elyra/tools/gen_chimes.py` (numpy, like the music), played positionally
> (`ChimesView`, `AudioStreamPlayer2D`) and following the Sound slider (`Music.sound_offset_db`). Spec `hangout.chimes`,
> `hangout.hum`.
>
> **The Nightly Dream** (#187): the hollow by the landing always dreams of the Crooked Arch (the secret's place); the other
> three dream of the Pond of Three Stones, the Lantern Log, the Toadstool Ring and the Sleeping Boulder, one each, shifting by
> one every UTC day (pure `DreamAlmanac`, with an Elixir twin `Server.DreamAlmanac` held to the same vectors). Walk with your
> companion to one of those and a small dream-lantern waits beside it: examine it for 3 coins, once per landmark per UTC day
> (channel `dream_gift`; the server checks it is one of today's dreams, that you're standing at it, and finds the day's
> ledger row by a fixed correlation id, so no table). `DreamGate.set_dreams` (each spot its own landmark), `DozeDirector`;
> spec `secret.reveal.daily`. The fire's smoke shows whichever dream it was.
>
> **Shared Dreams and the Moon-Hollow** (#188): while your companion sleeps in a hollow your identity says which (`rest`), so a
> friend's screen lays their view of it down with z's. Two (or more) companions asleep in the SAME hollow for 2 s dream one dream:
> one bigger, moonlit bubble between them showing the Moon-Hollow, on both screens (pure `SharedDream`; `SharedDreamDirector`,
> `DozeDirector.set_shared`, `DreamBubble.set_shared`). The Moon-Hollow is a real glade in the north-east corner (`dz_moon_hollow`,
> `MoonHollowView`); after a shared dream it lights up for you, and walking into it with your companion lays a moon-lantern: 5 coins
> once a UTC day (`moon_gift`). The server notes the dream in both Dream-books ("Dreamed together with ...", `shared_dream`: only for
> partners here whose identity says the same hollow) and gives the gift only after one this visit (`Server.MoonHollow`). The fire's
> smoke shows it too. Spec `hangout.moon_hollow`, `understory_clear`. Tests: `test_shared_dream`, `smoke_shared_dream`.
>
> **Odd Nights** (#190): about one UTC day in six is odd, never announced (exactly one day in each block of six, and which kind,
> from a hash of the block: pure `OddNights`, with an Elixir twin `Server.OddNights` held to the same vectors). On a
> **Sleepwalker** night a vast, gentle, sleeping creature in a nightcap (`pillow/walker@3x.png`, 4 walking frames and a resting
> one) crosses the wood through the trees (y-sorted in Scenery, no collision) on a loop that is a
> pure function of the shared clock (`SleepwalkerPath` over `Net.server_unix_ms`, ~18 min a round), resting 150 s at four
> places in open moss; when it moves on, something lies where it rested (`dz_sleeper_gift`) until it leaves the next one:
> examine it for 4 coins once a UTC day (`sleepwalker_gift`: the server checks a Sleepwalker night, a resting place, the ledger).
> Your companion watches it and trots alongside now and then. On an **upside-down** night the lamps hang from the ground
> (`WorldArt.set_upside_down`), a starry night sky lies in the ponds (`UpsideSky`) and every dream picture is drawn upside-down
> (`DreamBubble.upside_down`, read by the bubbles and `FireView`). **The quiet thread:** noticing an odd night (the creature
> near you, or standing under an upside-down lamp) sends `odd_night_seen`; the server writes an `odd:<day>` page and the
> Dream-book shows that many of twelve lines (`Server.OddNights.thread/0`, `dream_book.lines`) about whose dream the wood is.
> **A dream that stays:** when a shared dream ends (`dream_ended`, honoured once after a noted `shared_dream`), a whale of paper
> lanterns swims across the sky over the wood for everyone for 10 minutes (`Server.DreamStays`, ETS; `dream_stays` broadcast and
> pushed on join; `LanternWhaleView` flies `OddNights.whale_at`). `OddNightDirector` (`mechanics/`), spec `hangout.odd_nights`.
> Override: `ODD_NIGHT=sleepwalker|upside_down` on the server, `-- --odd-night=<kind>` on the client. Tests: `test_odd_nights`,
> `smoke_odd_nights`, `server/test/odd_nights_test.exs`, `dream_stays_test.exs`; look with
> `tests/shot_hollow_fire.gd -- <dir> sleepwalker sleepwalker_rest upside_down whale dream_book_thread`.
>
> **The Lamp Round** (#183): the wood's 51 hanging lamps rest dim (a faint glow). A touch lights one (tap or examine it,
> or Use beside it: "Light"; nothing needed in hand), and it stays warm **for everyone in the world** for 10 minutes (a
> bigger amber pool that flickers, the paper glowing from inside), then eases back; touching a warm one tops it up. The
> server decides (`light_lamp` -> `lamp_lit` to everyone, `lamps` on join; `Server.Lamps`, ETS like felled trees, checks
> it's a lamp and you're beside it; `LAMP_WARM_SECONDS`). Out walking, your companion now and then notices a dim one and
> goes to look. Pure `LampRound` (`scripts/world`, tested) under `LampDirector` (`mechanics/`); the light is WorldArt's
> (`set_prop_warm`, the art block's `prop_lights` `warm`). Spec `hangout.lamps`. Tests: `test_lamp_round`, `smoke_lamps`.
>
> **Drowse-tea** (#182): herbs grow wild in the wood (drowsy blossoms, moss-mint, lilac sleepbuds: 29 `pickups`, picked up
> like the Riverbank's stones and back for everyone 3 minutes later), and a kettle hangs over the Hollow Fire (`FireView`).
> By it, or sat on a log round the fire, with two herbs Use says "Brew" (or tap / examine the kettle): the server makes a
> **cup of drowse-tea**, a real item (id 248, `"drink"`; herbs 245-247 sell to the fishmonger for a coin), onto your hotbar
> (`brew_tea`, one ledgered transaction; `Server.Tea`). With the cup selected and you **sitting anywhere** (Lingerlong's
> benches too), Use says "Sip": the server takes it (`sip_tea`, the sink) and tells everyone (`sipped`); steam rises from a
> little cup in your hands and your companion gets a saucer. For 5 minutes after, your companion drifts off at a nap spot in
> half the time (`DreamGate.set_fill_scale`, `TeaAlmanac.drowse_scale` over `Net.tea_until_ms`). The day's flavour (a name
> and colour, one of seven) is a pure function of the UTC date (`TeaAlmanac`). A player's card offers **Pour them a cup**
> (`give_tea`: someone here, near you, not blocked; ledgered both ways, `tea_poured` tells them). `TeaDirector`
> (`mechanics/`), words and numbers in `data/tea.json` and spec `hangout.tea`. Tests: `test_tea_almanac`, `test_dream_gate`,
> `smoke_tea`, `server/test/tea_test.exs`; look with `tests/shot_hollow_fire.gd -- <dir> tea kettle herbs`.
>
> **The Night Garden** (#184): a small shared bed just east of the fire (nine spots in a moss border, the prop
> `dz_garden_bed`). By an empty spot with two herbs, Use says "Plant" (or tap / examine the spot): the server takes the herbs
> (the seed, a ledgered sink) and records the planting (`plant_seed` -> `garden`, `Server.GardenBed`, persisted in the
> `garden_plantings` table so it survives a restart). A sprout shows at once for everyone; it grows (leafy, a bud) and
> **opens after an hour** into one of five night-flowers (moonbell, lilac starcup, lampflower, hushrose, sleepwort; the
> server's pick), stays open 20 hours, wilts for one, and the spot is free. One seed each a UTC day. Each planting has a little
> mossy tag with the planter's generated name, read by examining it. The stage is a pure function of when it was planted and
> the server's clock (`NightGarden`, `Server.Garden`, the same fractions), so nothing is sent as it grows. An open flower
> presses into your Dream-book (below) through `GardenDirector.on_press`. Your companion
> sniffs a flower that opened lately, now and then. `GardenDirector` (`mechanics/`), `GardenView` (one `Sprite2D` per spot
> from the `blooms@3x.png` atlas, touched only when a stage changes); spec `hangout.garden`; `GARDEN_GROW_SECONDS` etc. at
> boot. Tests: `test_night_garden`, `smoke_garden`, `server/test/garden_test.exs`; look with
> `tests/shot_hollow_fire.gd -- <dir> garden garden_open garden_empty`.
>
> **Your Nook** (#186; reshaped 2026-11-29 into cottages): fourteen **tree-hollow cottages** round the edge of the wood,
> each a great old tree with a round doorway, two small windows and one cosy room inside (placed after everything else,
> clear of the landmarks, the Moon-Hollow and the Sleepwalker's route; the forest's trees inside a cottage's footprint are
> dropped). Walk in and the trunk and crown lift away (a cutaway: `NookView` fades the trunk, lifts the crown and shows the
> room's back wall and a low front strip); walk behind one and its crown fades. Its walls are the spec's `fences` (an
> ellipse with a gap at the door, snapped to the companion's route grid so it follows you in); its floor is a flat prop
> (`dz_cottage_floor`). A free one is dark, with an empty peg by the door; a claimed one has lit windows and its owner's tag.
> **Every job is a thing to tap** (third pass, 2026-12-01): the usual examine bubble, but naming the action (an entry's
> `prompt`, shown by `ExaminePrompt`; one at a time, for whichever is nearest; Use offers the same): a free cottage's **door**
> says "Make it yours" (the server gives it to you, one each per world; claiming another asks first, the bubble then saying
> "Move here", then lets the old one go: `nook_claim` -> `nooks`, `Server.NookWood`); in your own, the little **plan** pinned
> to the back wall (`nook@3x.png`'s `plan`, `layout.plan`) says "Arrange"; the **chair** inside and the **hammock** outside
> say "Settle in" in your own (a tap sits you down and opens the activity sheet) and "Sit" / "Lie down" anywhere else
> (SeatLogic seats with `offer: false`, so SeatDirector's own "Sit" leaves them to their bubbles). Nothing prompts while you
> sit; the door doesn't from inside, the plan and chair only from inside, the hammock only from outside. **It's held
> lightly** (owner's decision, 2026-11-29: a shared space): yours while you're in Dozewood, plus 3 minutes after you leave by
> any route (NookWood watches each world channel's process; a rejoin within the grace cancels it; with two sessions open,
> only the last leaving starts it; `NOOK_GRACE_SECONDS`), then freed for everyone (`freed`). Or **Let it go** yourself from
> the sheet (`nook_release`; examining your cottage's door from outside opens the sheet with just that). How you last
> arranged one is remembered (the `nooks` table is one row per world and player: the nook held now, or nil, and the
> arrangement), so any cottage you make yours again is laid out the same; after a restart every stored claim gets a fresh
> grace. `NookPanel`: five fixed slots of authored choices, **all free** (a seat: an armchair in lilac, moss or amber, or a
> log bench; a paper lamp or a lantern in a jar on the back wall; a hammock outside, slung to the neighbouring tree; a wall
> shelf showing your favourite keepsake or newest find; a pot of moss, sleepbuds or a fern; `nook_arrange`, checked against
> the spec on both sides; the slot keys are the nooks' own, so stored arrangements still read). Not UGC: no free placement.
> Everyone sees every claimed cottage lit and furnished, and can walk in and sit; examining one reads "<Name>'s nook" and its
> shelf. A small stone-ringed **fire pit** stands in front of each, south-east of the door (a solid prop, `dz_nook_pit`,
> `layout.pit`): cold ash while it's free, burning while it's claimed (`NookFireView`: catches when a claim lands, dies down
> gently when it's let go, nothing runs while cold or off screen). Your companion is pleased when you walk into your own. Pure `NookRules` (room, crown, plan, claim reach) and `Server.Nooks`
> (rules), `NookDirector` (`mechanics/`: the bubbles, `skip_entry`), `NookView` (the cottage from `cottage@3x.png`, furnishings
> and the plan from `nook@3x.png`, in the Scenery, rebuilt only when a claim changes); spec `hangout.nooks` (`cottage`, `layout`, `seats`).
> Tests: `test_nook_rules`, `test_seat_logic`, `smoke_nooks`, `server/test/nooks_test.exs`; look with
> `tests/shot_hollow_fire.gd -- <dir> nook_bare nook_doorstep nook nook_pair nook_inside nook_plan nook_chair_tap nook_sit
> nook_bench nook_friend_chair nook_hammock_near nook_hammock nook_behind nook_sheet nook_far`.
>
> **Nook activities** (2026-11-29, the owner's "reading, knitting, whittling, and watching the night"): tap your OWN
> cottage's chair or hammock (its bubble says **Settle in**) and you sit down there with a sheet (`NookActivityPanel`,
> `NookActivityDirector.settle_in`) listing what this seat allows (the spec's `hangout.nooks.activities`: Read, Knit and
> Whittle in the chair; Read and Watch the night in the hammock); sat there, Use says Settle in to open it again. **Read** (the armchair, the bench or the hammock): a little shelf of six storybooks about the
> wood's things (`data/nook_books.json`, pure `NookBooks`, small drawn covers `NookBookCover`), read in `NookReadingPanel`
> (right half of the screen, so you stay in view); your place in each is kept on the device (`user://settings.json`,
> `nook_bookmarks`). A small open book is in your hands (`NookActivityFx`). **Knit** (inside): a scarf, beanie, mittens or a
> little throw in one of five yarns; 3 minutes of sitting, counted by the SERVER (`nook_work`
> start/stop/finish, pure `Server.NookActivities`, kept per piece in `Server.NookWood` and the `nooks` row's `wip`), needles
> clicking and the piece growing in your lap; a small bar just over the item bar, yours only, says what it is and roughly how
> long is left ("Moss scarf, about 2 min to go", `NookProgressView`, from the server's `done_ms`/`need_ms`); Use says "Stop"
> and it keeps. **Whittle** (inside): the same with a knife: your
> companion's animal as it is right now, an owl, a toadstool or the Sleepwalker, the wood turning into it as you go. (What's in your
> hands is soft pictures moved every frame, `NookActivityFx`, `hands@3x.png`. A piece survives a dropped connection: the client asks the
> server to carry on.) **Watch the
> night** (the hammock only) goes **first person**, by your **eyes** (no tilt): they close on the wood, and while they're
> shut the view becomes the sky overhead (pure `NookWatch`: the lids' keys over time and when the sky takes over; a fixed
> look-up camera over `ViewProjection.project3`); they open with a slow first blink, half-open and shut again, the sky a
> little out of focus at first (`assets/dz_eyelids.gdshader`, one quad, hidden once open). A starry night (`NightWatchView`:
> one sky shader, `assets/dz_night_sky.gdshader`, with stars, the moon, a milky band and slow clouds; fireflies; only a few
> trees' dark crowns framing the edges, `NookWatch.frame_trees`, drawn once a look), and now and then a **shooting star**
> streaking across the whole sky, off one side to off the other at a gentle slant, in a second or so (the first a few
> seconds after your eyes open, then every 15 to 40 s; three shader uniforms; the first each visit gets a
> quiet word and your companion's eyes follow it). On an odd night the lantern-whale swims over or the Sleepwalker passes
> over the treetops; the world under it isn't drawn while the sky is up. Stop, the stick or getting up: the eyes close, and
> open on the wood again. What you make is kept with your nook (`made`), and the
> arrange sheet's **On show** (its first row; a finished piece goes out by itself while there's room, `put_out`) sets up to three out on little stones by the door for passers-by (`nook_show`, the claim's
> `show`, `made@3x.png`: knitting tinted with its yarn, carvings as carved). Standing up ends any activity, never a
> failure; your companion curls up against your side. Friends see it: your identity's `activity` ("read:<book>",
> "knit:scarf:moss", "watch"; pure `NookActivities.valid`, whitelisted by `Server.NookActivities.activity/1`).
> `NookActivityDirector` (`mechanics/`). Tests: `test_nook_activities`, `test_view_projection`, `smoke_nook_activities`,
> `server/test/nook_activities_test.exs`; look with `tests/shot_hollow_fire.gd -- <dir> nook_settle nook_shelf nook_read nook_reading
> nook_knit_sheet nook_knitting nook_show_sheet nook_on_show nook_whittle_sheet nook_whittling nook_watch nook_watch_whale
> nook_watch_sleepwalker nook_watch_star`, and `nook_watch_eyes` with `--fixed-fps 60`.
>
> **Deep Night and the Dream-book** (#189): lie in a hammock for 4 s and YOUR sky slides to a deep-blue night over 6 s (only on
> your own screen: nothing is sent, friends just see you lying there): the wash and the vignette deepen (`set_deep_night` over
> the day cycle), every lamp glows at least half lit, three times the motes, and the **moon-flowers** open. Get up and the night
> holds 90 s (time to walk to one), then eases back to dusk over 20 s. Twelve kinds, each at its own spot round the wood (placed
> after everything else), four open on any UTC day (pure `MoonAlmanac`, with an Elixir twin in `Server.MoonFlowers` held to the
> same vectors: three-day cycles, each a fresh shuffle, so every kind opens once a cycle). Examine an open one, standing by it, and
> it's **pressed** into your **Dream-book** (`press_flower` -> `flower_pressed` / `flower_refused`; the server checks today's four
> and your position, then `Server.DreamBook` writes a row in the `dream_book_pages` table); an open Night Garden flower presses
> too. The Dream-book is the journal's second tab (`DreamBookPage`, `data/dream_book.json`, its own `assets/sprites/dream_book.png`
> so it ships in the base, not Dozewood's pack): the twelve as a grid, unpressed ones a faint outline and "?", the garden's own
> row, a quiet line at twelve, and Odd Nights' quiet thread (`dream_book.lines`). Pure `DeepNight` (timing) over
> `DeepNightDirector` (`mechanics/`) and `MoonFlowerView`; spec `hangout.deep_night` and `hangout.moon_flowers`. Tests:
> `test_moon_almanac`, `smoke_deep_night`, `server/test/moon_flowers_test.exs`; look with
> `tests/shot_hollow_fire.gd -- <dir> deep_night moon_flower dream_book`.

> **Steamhollow (2026-11):** a **bathhouse village lost in fog** (3200x2400): timber boardwalks, hot springs
> breathing steam, paper lanterns and timber bathhouses, half-hidden in a drifting mist that leaves about two
> steps of clear view. Reached through the Gateway (featured). The fog is `MistVeil` (a world-space shader rendered small into a SubViewport and stretched over the view on a camera-following layer, with every lantern/door baked once into a light mask,
> `assets/mist.gdshader`, tuned by the spec's `atmosphere.fog`); lanterns, lit doors, your companion and friends
> each thin it into a small pocket, so it stays cozy and navigable. Steam is `SteamPuffs` (`atmosphere.steam`).
> Everything is **ink wash** (see "Each world in its own medium"). Bathhouses are `InkHouseView` (one painted picture each, spec `"view": "bathhouse"`); boardwalks
> are `plates`. **Secret:** a little bronze bell, ringing too faintly for you to hear, in the north-west. Only
> your companion hears it, and only when it is calm and settled beside you (you still or slow, it close and
> standing easy); its gaze turns toward the sound and its ears prick, and that body language is the only
> compass (no arrow, no marker). Bond shapes the hearing range, how fast it settles and how true its aim is; the
> bell shows through the mist only up close. New reveal type `listen` (server checks "this world, standing at
> it"). Pure `ListenGuide` (`scripts/world`, tested) over `ListenDirector` (`mechanics/`), and
> `CompanionView.listen_toward` (a pose that never stops the body). Art: `gates-of-elyra/tools/gen_steamhollow_ink.py`
> over `tools/inkart/`; layout, lore and the secret: `tools/gen_steamhollow_world.py`. Every
> finer choice is listed, open for review, in `docs/home-world-and-secrets-design.md` ("Steamhollow").

> **Hollowsong (2026-11):** an **echo canyon** at sunset (3600x2600): banded red cliffs, wind-carved arches
> you can walk through and a dry riverbed; every sound comes back as soft, visible ripples. Reached through the
> Gateway (featured). **Secret:** a hidden cave, the only place that answers *wrong*. In **wolf form** your
> companion howls on command (the radial's **Howl**, offered in every shape; any other shape says a wolf's
> voice would carry here). The canyon howls back: pure `EchoField` (`scripts/world`, tested) bounces the howl
> off the authored cliff walls (mirror-image method, occlusion, bond-scaled reach) and `EchoRipples` draws the
> returning gold wavefronts. One answer comes late, violet, dashed and thick from where there is no wall; it
> leaves a lingering dotted bearing line toward the cave, with an error that shrinks the nearer you stand and
> the deeper the bond, so a second howl from somewhere else crosses it. Friends' howls are relayed
> (`howl` -> `howled`, a stateless server-stamped relay, `Server.Howl`) so two players find it much faster.
> Walking up to the cave opens a crack in the cliff (reveal type `echo`, server: "this world, standing at it")
> and the answering stone is claimed through the usual flow. The companion notices the cave and points at it as
> you come near (by bond). Cliffs are `CliffView` (a `BuildingView`, spec `"view": "cliff"`, an `arch` opening
> with `solid_rects` for its legs); the cliffs' edges ARE the echo walls. `EchoGuide` + `HowlDirector`
> (`mechanics/`). Art: pastel, `gates-of-elyra/tools/gen_hollowsong_grit.py` over `tools/gritart/`; layout, lore and
> the secret: `tools/gen_hollowsong_world.py`. Every finer choice is listed, open for review, in
> `docs/home-world-and-secrets-design.md` ("Hollowsong").

> **Underroot (2026-11):** **caves beneath the great tree** (2800x2100): twisting root tunnels and nine
> chambers, in the dark. You see only a small soft circle round yourself; glow-moss, glowcaps and your
> companion's own light each thin the dark into a pocket, so it is hushed and safe-dark, not scary. The dark
> is `MistVeil` again, configured (`atmosphere.fog`, `lit` glow-moss props; its look is now scratchboard, see "Each world in
> its own medium"). The tunnel walls are the spec's `hedges` (axis-aligned segments, so the nav grid understands
> them) drawn as braided roots; the maze is generated (seeded DFS plus a few
> loops, searched until the way to the heart is about 55 cells). Reached through the Gateway (featured).
> **Secret:** the root-heart, a glowing seed deep in the tangle. The tunnels are hard to steer in the dark,
> so you DELEGATE: tap your companion, choose **Go look** (now also offered where the secret is led to,
> `SecretDirector.can_go_look`), and FOLLOW its light. New reveal type `follow` (server checks "this world,
> standing at it"). Pure `FollowGuide` (`scripts/world`, tested) over `FollowDirector` (`mechanics/`): the
> companion body plans a route through the tunnels (`CompanionView.plan_route`, the NavGrid) and the existing
> `GuideAction` leads along it (now taking an optional `speed` in its command meta). It waits when you fall
> behind; if you PUSH AHEAD of it along its route it holds back and in the end lets the lead go (never a
> failure: ask again); a Call ends the lead, a Pet is enjoyed and the lead carries on. Bond shapes its pace,
> patience and how far it leads per ask. Its light swells while it leads, so every state reads in the dark.
> Art: `gates-of-elyra/tools/gen_underroot.py` over `tools/scratchart/underroot.py`; layout, lore and the secret:
> `tools/gen_underroot_world.py`. Every finer choice is listed, open for review, in
> `docs/home-world-and-secrets-design.md` ("Underroot").

> **Each world in its own medium, starting with Underroot (2026-12):** the owner's direction: pixel art was only the easy
> start; each world should be drawn in an art medium that reflects it, and **the world redraws you** (players, companions and
> creatures, in their own shapes and colours). The plan per world, what's decided and what's open: `docs/world-mediums-design.md`.
> **Underroot is scratchboard:** `@3x` art (`HiArt`; three texels a game px, drawn at a third, smooth) from
> `gates-of-elyra/tools/scratchart/`, baked by `gen_underroot.py`; a coloured light MULTIPLIED over it, so black stays black
> (`MistVeil` with the fog's `"medium": "scratch"`, `assets/scratch_dark.gdshader`); one floor shader whose scratches crowd
> where that light is stronger (`ScratchGround`, a `ground` entity whose render is `"scratch"`); walls drawn once
> (`ScratchWalls`, the hedge entity's `strips`); and everyone's sheet redrawn once on the GPU and kept (`ScratchLook`,
> `actor_look.scratch`). No soft halos there: light is scratched round a thing. HUD and item icons are unchanged. Look with
> `tests/shot_underroot.gd`.
> **Steamhollow is ink wash, and bright:** the mist is bare paper coming back over the drawing (`MistVeil`, `"medium":
> "ink"`, `assets/ink_mist.gdshader` + `ink_paper.gdshader`), lamps are colour bled into it, colour is kept for warm
> things, hot water and people; one ground shader (`InkGround`), everyone redrawn by the same step (`actor_look.ink`,
> `assets/ink_actor.gdshader`). `@3x` art in `assets/sprites/ink/`. Look with `tests/shot_steamhollow.gd`.
> **Drifthallow is a woodblock print, and bright:** snow is unprinted paper, a drift a cut edge with blue wiped away below it,
> ice a plank's grain (`WoodGround`, `assets/wood_ground.gdshader`; `ground` render `"wood"`), the top of the screen wiped dark
> (`atmosphere.bokashi`, in the vignette), everyone redrawn by the same step (`actor_look.wood`, `assets/wood_actor.gdshader`),
> and everything pressed into the snow drawn by `SnowCut`. `@3x` art in `assets/sprites/wood/`, from
> `tools/gen_drifthallow_wood.py`. Look with `tests/shot_drifthallow.gd`.
> **Stillglass is a glass painting:** enamel on the back of a pane, the lake silver leaf behind it with a gold thread inside its
> edge (`GlassGround`, `assets/glass_ground.gdshader`; `ground` render `"glass"`), a still gleam across the picture
> (`atmosphere.pane`, in the vignette), everyone redrawn by the same step (`actor_look.glass`, `assets/glass_actor.gdshader`).
> The lake is ONE smooth outline, the spec's `shore` (`PondShape.outline_in`), read by the drawing, the reflections and fishing
> instead of its ponds. `@3x` art in `assets/sprites/glass/`, from `tools/gen_stillglass_glass.py`. Look with
> `tests/shot_stillglass.gd`.
> **Ebbmere is watercolour:** the sand is a finished drawing and the sea is wet paint moving over it (`WashGround`,
> `assets/wash_ground.gdshader`; `TideLayer`, `assets/wash_tide.gdshader`; `ground` render `"wash"`); foam is bare paper,
> everyone redrawn by the same step (`actor_look.wash`, `assets/wash_actor.gdshader`). **The painted edge is the true
> waterline:** the sand is so flat that noise on its height moves the edge tens of px, so wobble it in px along the sand, never
> in elevation; `tests/check_waterline.gd` (needs a renderer, `xvfb-run`) measures it. `@3x` art in `assets/sprites/wash/`. Look
> with `tests/shot_ebbmere.gd`.
> **Hollowsong is chalk pastel on dark sandpaper:** colour stays on the paper's high grains and every edge crumbles along them
> (`assets/grit.gdshaderinc`, shared by all of it): the ground (`GritGround`, `assets/grit_ground.gdshader`; `ground` render
> `"grit"`), each cliff (one quad, `CliffView`, `assets/grit_cliff.gdshader`), the cave, and every echo, string and swift
> (`GritGround.chalk()`: a colour's alpha is how many grains it catches). One low sun in the west, so no day cycle. Everyone
> is redrawn by the same step (`actor_look.grit`, `assets/grit_actor.gdshader`). `@3x` art in `assets/sprites/grit/`. Look with
> `tests/shot_hollowsong.gd`.
> **The Maze is an embroidered tapestry:** woven wool strewn with small flowers, padded hedges worked in leaves, a red panel at the
> heart, bare linen past the edge. Floor and hedges are one shader told only which crossings of the grid a hedge joins
> (`ThreadGround`, `assets/thread_ground.gdshader`; `ground` render `"thread"`; hedges must stand on a square grid); everyone redrawn
> by the same step (`actor_look.thread`, `assets/thread_actor.gdshader`). Art is built only of single stitches (`tools/threadart/`),
> `@3x` in `assets/sprites/thread/`, from `tools/gen_maze_thread.py`. Look with `tests/shot_maze.gd`.
> **Dozewood is made of pillows, on one enormous duvet:** the ground is one cloth and anything pale-edged is a thing (`PillowGround`, `assets/pillow_ground.gdshader`;
> `ground` render `"pillow"`). Every picture has a second one beside it saying which way its cloth faces, so lamps and fires light the side toward them (`Sewn` finds
> both and `PillowGround.material_for` lights them; props are named in the art block's `pictures`, stood up by `PillowWood`). Feet leave dents for 90 s; nobody rides
> up and down (the owner's call). Players are stuffed as their sheet is drawn; an animal is one undyed sheet a kind, dyed per coat by `assets/pillow_actor.gdshader`. `@3x`
> art in `assets/sprites/pillow/` and `assets/pals/pillow/`, from `tools/softwood/` (its README). Look with `tests/shot_hollow_fire.gd`.
> **The Ruin is painted by light**, and isn't pixel art under a texture: every room is baked from 3D, and its shader adds up the room's fixed
> lights as the world has them now (`LitHalls`, `LitRoom`, `assets/ruin_light/`; made by `tools/ruin3d/`), over the pixel Ruin, which runs on
> underneath and is the fallback. You are your own 3D model, lit by the room (`LitFigure`, from a "lit" sheet by `PlayerSheets`). Developer
> mode's menu shows the pixel one. Look with `tests/shot_lit_ruin.gd`.
> **Lanternfold is a paper theatre with one lamp:** everything is plain white paper, and the great lantern is the only light, so all colour is its light
> (`assets/paper_lamp.gdshaderinc`, read by every material there; kept colour: the lantern, the screen, the portal's light, windows, living things).
> Shadows of what stands are baked (`tools/paperart/cast.py`): **move anything there, or change a tree's picture, and they must be dumped and cast again**
> (`tools/paperart/README.md`). Whoever walks throws one live and is a paper puppet (`PaperTheatre`); floor `PaperGround` (`ground` render `"paper"`).
> `@3x` art in `assets/sprites/paper/`, from `tools/gen_lanternfold_paper.py`. Look with `tests/shot_lanternfold.gd`.
> **Nocthollow is always aglow:** everything alive has its own light and goes dark round whoever walks (pure `GlowCalm`, twin `assets/glow_light.gdshaderinc`,
> worked out from where people are, so nothing is sent). Plants are grown as you come near, by region (`GlowPlanting`, `GlowWood`: a strip of ground is one
> drawing), and trees, props and creatures are pictures out of one sheet, each lit by what shines round it (`GlowGround.material_for`; `ground` render `"glow"`;
> `GlowCreature` over a bare `PalView`). People are drawn finer there and lit, not glowing (`assets/glow_actor.gdshader`). `@3x` art in `assets/sprites/glow/`, from
> `tools/nightlight/`; run `tools/gen_cover.py` after packing it. Look with `tests/shot_nocthollow.gd`.
> **Loftreach is an oil painting, and the brushstrokes are the wind:** the land is a small soft picture painted over as you look, in strokes that stay and thousands that
> move (`OilGround`, `assets/oil_*.gdshader`; `ground` render `"oil"`). A stroke works itself out from its number and the shader's own clock: never deal strokes out or write
> the wind per thing, that's what made it jitter. Bridges `OilSky`, what flies `OilAir` + `OilKites`, what stands `OilLoft` (a tree kind names its `picture`,
> `props.pictures` the rest); everyone redrawn by the same step (`actor_look.oil`, `assets/oil_actor.gdshader`). `@3x` art in `assets/sprites/oil/`, from `tools/oilpaint/`
> (its README); run `tools/gen_cover.py` after a tree's picture changes. Look with `tests/shot_loftreach.gd`.
> **The Riverbank is modelling clay, filmed in stop-motion:** everyone alive takes a new pose 12 times a second, the river and what it carries 6 (`StopMotion`; only
> poses wait, never where somebody is). Land `ClayGround` (`ground` render `"clay"`) with a river of rolled ropes in one shader (`assets/clay_river.gdshader`), all that
> stands or floats `ClayThings`, everyone redrawn by the same step (`actor_look.clay`, `assets/clay_actor.gdshader`). Shadows of what never moves are in the floor's
> pictures: **move a tree, a rock, the brook or the path and they must be baked again** (`tools/riverbank_look/`, its README), then run `tools/gen_cover.py`. Look with
> `tests/shot_riverbank.gd`.
> **Thimblewick is an ant's eye, in live 3D:** the spec's `view.solid` makes `PerspectiveView` hand its drawing to `AntGarden`
> (`scripts/presentation/ant3d/`): real 3D plants, props and people round you, made as you walk, lit by one sun with no engine lights, seen through
> a hive of lenses (`assets/ant_eye.gdshader`). Only the drawing is 3D; the flat world goes on underneath and is the fallback. A new
> prop there needs a shape in `AntThings.make`. Shaders and models in `assets/ant3d/`. Test: `smoke_ant_garden`.

> **The Bazaar (redrawn 2026-12, in place of the old one since 2026-12-26):** a clear-line comic of a souk: three terraces up a hillside, 16 shops,
> every keeper inside theirs. Decisions: `docs/bazaar-revamp-design.md`; build only what's marked decided there (**nothing new until the owner has
> played it a while**). The light turns from day to evening on the shared clock (`LaneLife`), and a keeper sometimes steps out (`KeeperRounds`, an
> Elixir twin; the server refuses sales meanwhile): board up, walk off, come back.
> - **Look:** `gates-of-elyra/tools/bazaar_lane/` (its README): one Blender scene, baked in layers, inked, lit by `assets/line_light.gdshader`; `layout.py` is
>   the one place the plan is written, and `tools/gen_bazaar_world.py` reads it (what people say and call out: `tools/bazaar_living.py`). Look with
>   `tests/shot_bazaar.gd`.
> - **Shops and items are data** (`server/priv/shops/`, `server/priv/items/`; one window, `ShopPanel`), and what an item does is one file on each side,
>   found by name (`mechanics/items/<use>.gd`, `Server.Items.*`). Read `docs/shops-kit.md` before touching either. They work in every world.
> - **What they are:** rods and bait, nine gathering tools, a watering can, brews and bakes with one small effect at a time (`Server.Effects`,
>   `EffectRules`), instruments in one key, toys and things to share, clothes and hats, and furniture. Only the NEW clothes cost anything.
> - **Your house is furnished by you** (`Server.Furnish`, spots in the home template): every house starts with its fixtures and your finds only, and
>   everything else in it is bought.
> - **Living in the market:** talk, what's fresh in, calling out wares, the pitches, Nim, the hidden river-glass (`docs/worlds/bazaar.md`).
> - Developer mode's **Fill my bag** (a dev server, or `DEV_TOOLS=1` for a player who may use Developer mode) gives the makings of everything.
> - Tests: `smoke_bazaar` (run with `--fixed-fps 60`), `smoke_bazaar_living`, `smoke_shops`, `smoke_furnish`, `smoke_food`, `smoke_play_items`,
>   `smoke_land_tools`, ...; `tests/e2e_bazaar.gd` goes round every shop on a real dev server.

> **Lanternfold (2026-11):** a **shadow-puppet world** (3200x2400): a theatre cut from plain white paper,
> all lit by **one great lantern** at the north end, in front of a glowing cliff-face **screen**. Reached through the Gateway (featured). Everything standing in the lantern's light
> throws a real projected shadow on the screen (pure `ShadowCast`: scale `D/d`, slides with the thing, feet on the face's
> foot): you, your companion, and every friend's pair. **Secret:** a mural of a flock of birds with one missing, in flight.
> You choose your companion's FORM and **tap the lit ground** to stand it there; its shadow is its current form's sprite
> (`ShadowPuppet`, the silhouette shader), so a wolf's is too big and a rabbit's the wrong shape, and only a bird's, held in
> the air and from the right spot, fills the gap (pure `ShadowMask` + `MuralGuide`: place x shape, held still, a bird
> settles onto the spot). The gap glows as a shadow nears it; then a door in the cliff opens on a paper bird. New reveal
> type `shadow` (server: "this world, standing at it"). `ShadowDirector` (`mechanics/`) places the companion (a Call ends
> it, a Pet is enjoyed, form drift held off), points at the gap by bond, and lifts the camera toward the mural;
> `ShadowScreenView` is a `BuildingView` (`"view": "shadow_screen"`). Art: `gates-of-elyra/tools/gen_lanternfold_paper.py` over
> `tools/paperart/`; layout, lore and the secret: `tools/gen_lanternfold_world.py`. Every finer choice is
> listed, open for review, in `docs/home-world-and-secrets-design.md` ("Lanternfold").

> **Stillglass (2026-11):** **a mirror lake** (3400x2600): a perfectly flat lake of silver leaf, teal willows and amber
> birches, painted on glass; reached through the Gateway (featured). The lake mirrors whatever stands on its
> north bank (`ReflectionLayer`, from the spec's `atmosphere.reflections`: actors are flipped nodes running their own drawing
> code, shore trees are baked flipped quads in view-culled chunks, all clipped to the water by one cheap shader,
> `assets/reflect.gdshader`, sampling a small bitmap of the lake, `WaterMask`; no render target, no screen read), and its
> reflections are slightly wrong: pale silver pines and a great oak in the water with nothing on the shore. **Secret:** a
> stone that only exists in the reflection. Stand your companion at the water's edge and its reflection becomes a different
> animal, turns and walks off along the shore; follow it on the bank, step for step (it waits for you), to where it stops
> and the real stone surfaces. Your companion keeps beside it and its gaze follows it. If the companion or you wander off the
> reflection goes back to mirroring, progress kept. New reveal type `reflection` (server checks "this world, standing at
> it"). Pure `ReflectionWalker`, `MirrorGeometry`, `WaterMask` (`scripts/world`, tested) over `ReflectionDirector`
> (`mechanics/`). The lake's real shoreline is walled with invisible posts (pond collision is off), so you stop at the water
> you see. Art: `gates-of-elyra/tools/gen_stillglass_glass.py` over `tools/glassart/`; layout, lore and the secret:
> `tools/gen_stillglass_world.py`. Every finer choice is listed, open for review, in
> `docs/home-world-and-secrets-design.md` ("Stillglass").

> **Ebbmere (2026-11):** **tidal flats** (3600x2600): wet sand that holds the sky, tide pools, creeks, shell ridges and a
> lighthouse on a rocky point; reached through the Gateway (featured). **The tide is shared**: a pure function of UTC time
> (`TideClock`, `scripts/world`, with an Elixir twin `Server.Tide` held to the same test vectors), 6 minutes a cycle, so
> everyone sees the same water with no simulation or broadcast (the channel also pushes its clock on join, `Net.server_unix_ms`).
> The world carries a baked **seabed** (`tide.field`, 16-bit elevation per 16 px cell, `TideField`); the water covers a place
> whenever the level is over its elevation, drawn by ONE shader over one quad (`TideLayer`, `assets/wash_tide.gdshader`, no render
> target) and read by the CPU from the same grid. Open sea (elevation under `deep_elev`) is walled with invisible posts; everything
> else is wadeable. **Secret:** a sand-dollar that rises only at the lowest tide. While the tide is out your companion sniffs out
> buried spots (`DigSense`, `DigPlan`: alive spots and what they hold are hashed from the tide's cycle number, so all clients agree);
> tap one and a form that can dig (fox, rabbit, wolf) digs it, a bird or cat cannot (a cue); most spots give shells, sea-glass or a
> crab, and the far bar gives up the sand-dollar, but only in the low window. New reveal type `tide`: unlike the others the server
> CAN check it honestly (the low window plus a grace period, `Server.SecretReveal` + `Server.Tide`), still "standing at it". The
> tide pole (`TideGauge`) and the lighthouse lamp (`LampGlow`) always show where the tide is. `TideDirector` (`mechanics/`) ties it
> together; art: watercolour, `gates-of-elyra/tools/gen_ebbmere_wash.py` over `tools/watercolor/`; layout, lore and the secret:
> `tools/gen_ebbmere_world.py`. Every finer choice is listed, open for review, in
> `docs/home-world-and-secrets-design.md` ("Ebbmere").

> **Loftreach (2026-11):** **sky islands** (3400x2600): nine grassy islets floating in open sky over a drifting sea of cloud,
> joined by rope bridges, with a windmill, kites and weathervanes that all point the same way. Reached through the Gateway
> (featured). The spec's `sky` block IS the ground: island outlines and bridges (`SkyRealm`, pure, tested) become the turf
> (`SkyLayer`, behind `WorldArt`, meshes baked once), the collision fence (island edges as segment solids with a gap where an
> open bridge joins, in `Solids.build`) and the companion's walkability (`NavGrid.build`'s optional ground test, so no route is
> planned through the sky). **Secret:** a nest on an islet you cannot walk to, found by borrowing your companion's eyes: shift it
> to a **bird** and tap the radial's **Go up** (offered in every shape; any other says only a bird can). The camera rises and
> follows the bird to a vantage, and from up there the high clouds make a great arrow (`SkyAir`'s picture, visible only at
> altitude) toward the islet and the head of a hidden bridge on Pennant Crag; once the bird has looked at both (pure `SkyView`)
> the bridge unspools (`SkyLayer.set_bridge_reveal`) and the world rebuilds its barriers and routing with it open
> (`reveal_sky_bridge`). A tap or a step brings it home; Go up again holds it; bond lengthens the stay, raises the view and
> widens the companion's noticing. New reveal type `skyview` (server checks "this world, standing at it"). `SkyDirector`
> (`mechanics/`), `SkyBird`, `CameraRig.hold_view`. Art: oil paint, `gates-of-elyra/tools/oilpaint/` (see "Each world in its own
> medium"); layout, lore and the secret: `tools/gen_loftreach_world.py`. Every finer choice is listed, open for review, in
> `docs/home-world-and-secrets-design.md` ("Loftreach").

> **Thimblewick (2026-11):** **a tiny cottage garden** (3200x2400) seen at ant size: clover leaves for umbrellas, a teacup
> for a pond (a gold-rimmed china ring round tea water), flower stalks standing like trees (daisy, poppy, cosmos, dandelion
> clock, foxglove, bluebell; sunflowers as landmarks), giant props (a coiled hose, a watering can, a dropped button, a tipped
> pot), a warm late afternoon with butterflies and falling petals; reached through the Gateway (featured). A long
> whitewashed **picket fence** crosses the garden (one tree-kind picket every 12 px, so you walk behind it), and its **gaps are
> missing pickets**: 10 px between neighbours, narrower than any body. **Secret:** a lost silver thimble behind one of them.
> Tap your companion, choose **Go look**, and in **rabbit form** it trots to the nearest gap, squeezes through, is gone a few
> seconds (a rustle in the grass behind the fence, its body hidden and its mind paused, a friend sees it scamper behind the
> fence), and comes back carrying a find, which it sets at your feet. What it brings depends on the gap and the **bond** (each
> gap has finds ordered by `min_bond`: a pebble, then a button, then the thimble at the one marked by a trail of red cotton),
> and each trip warms the bond a little (tapering), so a fresh pair reaches the thimble in one visit. Any other shape finds the
> gap too small and says so; a Call ends the trip or brings it back early; a Pet is enjoyed and the trip carries on. New reveal
> type `fetch` (server: "this world", the secret's radius covers it, since the thimble is set down wherever you stand). Pure
> `FetchTrip` (`scripts/world`, tested) over `FetchDirector` (`mechanics/`), `FetchFx`, `FindDraw`, and
> `CompanionView.warm_bond`. Art: `gates-of-elyra/tools/gen_thimblewick.py` over `tools/pixelart/thimblewick.py`; layout, lore and the
> secret: `tools/gen_thimblewick_world.py`. Every finer choice is listed, open for review, in
> `docs/home-world-and-secrets-design.md` ("Thimblewick").

> **Farmeadow and the perspective view (2026-11):** the first world that looks like **a different game**: the same world
> logic seen **from inside**, in fake 3D (still Godot 2D). A rolling meadow and one long road (3600x3600): you arrive at its
> south end and walk north past fences, haystacks, copses and windmills to the ruin of a keep you can see from the start.
> Reached through the Gateway (featured). **Secret:** a skylark (and a ring for the sun) painted across a little farmyard in a
> field (an old barn wall, a scarecrow, straw bales, a dry-stone wall), which only joins up into one picture from one spot,
> looking **south** (back the way you came): stand still there and the view settles exactly (`PerspectiveView.set_magnet`),
> hold it two seconds and the painted lark lifts off (`LarkFlight`) and lands beside you as a carved wooden lark. Your companion looks back toward the spot as you near it, then sits on it. New
> reveal type `align` (server: "this world, standing at it"). Pure `AlignGate` (`scripts/world`, tested) over
> `AlignDirector` (`mechanics/`); `gen_horizon.py` paints the farmyard for `data/view.json`'s camera from the spot (a
> depth buffer decides which thing is in front), writes plain backs (a card's `"back"` art) and `data/hz_skylark.json`.
> - **Opt-in per world:** a spec `view` block (`{"projection": "perspective"}`), deep-merged over `data/view.json`. Any world
>   can be looked at this way from the gear menu's dev item (or P).
> - **The camera is pure logic:** `ViewProjection` (a pinhole camera: eye height, distance behind you, tilt, lens shift, draw
>   distance; world <-> screen) and `ViewRig` (it swings round behind the way you walk, never when you step back toward it,
>   and settles lower when you stand still). Both in `scripts/world`, tested.
> - **Only the drawing changes** (`PerspectiveView`): the flat layer (WorldArt) is rendered top-down into two SubViewports and
>   shown through `assets/perspective_ground.gdshader` with a sky and a 360-degree **backdrop** of hills and clouds; every
>   Scenery child gets its DRAWN transform overridden just before drawing (projected, scaled by depth; y-sort follows), so
>   positions, collision, the brain and the server never know. The joystick moves you relative to the screen; sprites face
>   relative to the view; your companion walks beside you.
> - **Taps and prompts** go through `PerspectiveView.to_world` / `to_screen` (another player is picked where they're drawn;
>   the rod's line uses `local_of`).
> - **Upright art seen from any side:** tree kinds with `"angles"` (the windmill from 8 bearings) or `"card": true` (fences, a
>   signpost: both ends projected), landmarks drawn past the draw distance, a tree or building between you and the camera
>   fades. A tree entry may carry a 4th value: the bearing its front faces.
> - **Off in perspective:** AmbientLife's flat life (butterflies come back as `FlutterView`s in the scenery), steam;
>   fog, reflections, the tide and sky islands are top-down only.
> - Art: `gates-of-elyra/tools/gen_horizon.py` over `tools/pixelart/horizon.py`; layout and lore: `tools/gen_farmeadow_world.py`.
>   Every finer choice is listed, open for review, in `docs/home-world-and-secrets-design.md` ("Farmeadow"). The other
>   skin-world ideas are issues #157-#160.

> **Ohmstead (2026-11):** another world that looks like **a different game**: the machine behind the Gateway, seen
> from inside (issue #157, the "Vectorgrid" idea). A black void, a glowing grid floor running off into the dark
> (3200x2432), and everything on it a bright outline; reached through the Gateway (featured). It is also the first
> world built with a **reason to come back**: the Arcade.
> - **The look:** the ground is ONE shader over one quad (`GridGround`, `assets/ohm_grid.gdshader`; a `ground` entity
>   whose render is `"grid"`): thin and bright lines, packets of light running along the bright ones, and no
>   footprints: a step lights the cell underfoot and sends a ring out along the lines. Visitors are redrawn as
>   linework (`actor_look.wire`, `assets/wire_actor.gdshader`): a person in magenta, a companion in amber, what you
>   wear and which animal it is kept as inner lines. The portal gets the same shader (the portal entity's `wire`).
>   Faint scanlines ride the vignette's full-screen pass (`atmosphere.scanlines`). Trees, props and landmarks are
>   line art with a baked halo (no bloom pass): `gates-of-elyra/tools/gen_ohmstead.py` over `tools/pixelart/ohmstead.py`.
> - **Runners:** small mint creatures carrying light along the bright lines (the spec's `runners`: closed routes).
>   Where each one is, is a pure function of the shared clock (`RunnerRoutes`, drawn by `GridRunners`), so everyone
>   sees them in the same places with nothing simulated or sent. They lean off their line as you pass.
> - **Ribbon boards** (the spec's `circuits`): a lattice of nodes; your companion lays ONE ribbon of light through
>   every node, from the amber mark (a live line in) to the white one (the outlet). You DIRECT it: tap a node it can
>   run straight to and it goes, lighting every node it passes; tap a lit node to wind the ribbon back; a Call puts
>   it out; a bird flies over and lays nothing. After a while it glances at a good next node, sooner with bond. The
>   rules are pure (`CircuitBoard`, with an Elixir twin `Server.Circuit.Board` held to the same vectors); the state
>   is **shared and server-authoritative** (`Server.Circuit`; channel `circuit_run` / `circuit_wind` /
>   `circuit_clear`, pushes `circuits` on join and `circuit` on change), so friends close a board together.
>   Client: `CircuitDirector` (`mechanics/`) and `CircuitView`.
> - **Secret:** a sector in the north-east has lost its power (cold lines, red markers). Close its board and the
>   power sweeps back; a steady spark is waiting in the middle. New reveal type `circuit`: the server CAN check it
>   (the board must be closed), still "standing at it". The sector goes dark again 2 minutes later for the next
>   visitor (an untaken spark goes out with it and comes back on the next close).
> - **The Arcade:** two more boards, south of the middle. The **table** is dealt fresh by the server a few seconds
>   after each close; **today's** is one larger board a day (seeded from the UTC date, the same for everyone) and
>   stays lit once closed. Closing one pays everyone who laid part of it: coins and **sparks** (a new material,
>   item 260; nothing uses it yet). It says your time and your best (kept on the device, `user://settings.json`).
> - Layout, lore, the boards and the secret: `tools/gen_ohmstead_world.py`. `tests/e2e_ohmstead.gd` plays it against
>   a real server; `tests/shot_world.gd` screenshots any world. Every finer choice is listed, open for review, in
>   `docs/home-world-and-secrets-design.md` ("Ohmstead"). The ribbon race is not built.

> **Glintwold (2026-11):** a third world that looks like **a different game**: flat-shaded **low-poly**, like a stylised VR
> scene seen from above (issue #160, the "Facet" idea). Everything is flat faces, each one a single colour picked by how it
> meets the light: a faceted green wold (3400x2600), zig-zag sand paths, a sharp-edged lake holding the sky in bands, low-poly
> pines, round trees, crystal spires and angular hills. Reached through the Gateway (featured). Lore: it was **cut, not
> grown**, by a light that is still turning.
> - **Ground:** ONE shader over one quad (`FacetGround`, `assets/gw_facet.gdshader`; a `ground` entity whose render is
>   `"facet"`): a jittered field of triangles; paths, shore and water come from a mask baked once and read at each
>   triangle's centre. The face underfoot flashes when you step. The light's angle is a pure function of the shared clock
>   (`FacetLight`, `scripts/world`, tested), one turn every 10 minutes, so everyone sees the same shading.
> - **Visitors** are recut into small triangles by a shader (`actor_look.facet`, `assets/facet_actor.gdshader`, one shared
>   material), in the colours underneath, shaded by the same light. Outfits and animals stay recognisable.
> - **Art:** smooth `@2x`, from real small 3D meshes (`gates-of-elyra/tools/lowpoly/lowpoly.py`, baked by `tools/gen_glintwold.py`).
>   Native creatures: glintbuck, cobblet, foldwing.
> - **Secret:** the Unfinished, a stone hanging in nine shards over the Turning Floor. Some shards answer to where YOU stand
>   and the rest to where your COMPANION stands; each half slides home only from its own unmarked mark. Tap the floor to
>   stand your companion somewhere, or **Go look** and it finds its mark itself (truer with bond). Both home and held two
>   seconds: it closes and the **offcut** falls at its foot. Any actor can stand in for a mark, so friends can close it
>   together. New reveal type `facets` (server: "this world, standing at it"). Pure `FacetJoin` (`scripts/world`, tested)
>   over `FacetsDirector` (`mechanics/`), `HeartstoneView`, `OffcutDraw`.
> - Layout, lore and the secret: `tools/gen_glintwold_world.py`. Every finer choice is listed, open for review, in
>   `docs/home-world-and-secrets-design.md` ("Glintwold").

> **Lingerlong (2026-11, redrawn as a lounge 2026-12):** the **hangout world** (issue #158, the "Plaza" idea): a
> candlelit **lounge** floating in the sky at dusk, with a night terrace out of its back door (3200x3400). It was built
> as the place to meet, everyone ran late, so it waited. The least puzzle and the most "a place to be with friends" of
> any world; no creatures (the people are the life here). Reached through the Gateway (featured). Smooth `@2x` art like
> Bobbledown's; visitors stay pixel. The owner found the first version (a marble plaza in a pastel afternoon) too
> clinical, and asked for something like a bar: tables and chairs, a little darker, calm.
> - **The ground is ONE shader over one quad** (`PlazaGround`, `assets/plaza_floor.gdshader`; a `ground` entity whose
>   render is `"plaza"`): each floor has a style (`marble`, `wood`, `pavers`): the lounge is wood under a baked light
>   map (`ll_lightmap.png`, warm pools round candles and lamps over a dim ambient), the terrace is travertine pavers
>   with a rounded coping at the pool. The still pool has stone decks down its sides, a low parapet wherever the terrace meets the sky, and an infinity edge on the north; it is waist deep past its steps and you wade in it (`PlazaRealm.wade_depth`, the actor shader's `wade`); everywhere else a
>   dusk sky fixed to the SCREEN (so the slab seems to float). The spec's `plaza` block (floors, pool) IS the ground:
>   pure `PlazaRealm` turns it into the edge fence (`Solids.build`) and the companion's ground test, like Loftreach's
>   `sky` block. The lounge's walls, bar and booths block with the spec's `fences` (their sprites `kind_radius` 0).
> - **Things in it:** panelled walls with bottles, sconces and tall windows, 27 round tables with chairs, 6 booths, the
>   bar and its stools, settees round a small three-tier `FountainView`, four busts that hover over their plinths (a
>   tree kind's `float` block), loungers and string lights on the terrace, and the secret's two paintings (`ArchView`, `"view": "arch"`).
>   Art: `gates-of-elyra/tools/gen_lingerlong.py` over `tools/softart/lingerlong.py` and `tools/softart/lounge.py`.
> - **Secret:** a painting in the north wall, just west of the back door, shows the terrace at a deep starry **midnight**
>   (`midnight_painting`, an `ArchView` with the `painting` art; once an arch in the pool). Walk up to it and it's only
>   paint. Send your companion (tap the painting, or **Go look**; any shape): the painting is full length, so it walks
>   INTO the picture and stands there small, looking back, holding the door (7 to 16 s by bond). Walk in after it and you are
>   both on the far terrace under the stars: a table laid for two, and a place card with both your names on it. A
>   painting of the lounge at dusk on an easel there always takes you back. Not following is never a failure: it comes back out,
>   ask again. New reveal type `doorway` (server: "this world, standing at it"). Pure `DoorwayGate` (`scripts/world`,
>   tested) over `DoorwayDirector` (`mechanics/`); the sky turns to midnight from where you stand (`PlazaGround`).
> - **Hanging out:** the **wishing fountain** (Use near it: "Toss a coin"; 1 coin if you have one, free if not): a coin
>   arcs in, the jets swell for everyone near, and the fountain keeps a count for good (`Server.Wishes`, a
>   `world_counters` table written in batches; channel `wish` -> `wish_ok` / `wished`; `WishDirector`, `CoinArc`).
>   **Sitting:** the spec's `seats` (161); Use near one says "Sit". Being seated is a pure function of standing still
>   on a seat's anchor (`SeatLogic`), so friends are drawn seated with no new message (`SeatDirector`; loungers lie you
>   down, head at the top). At a table your companion settles by its shape (pure `TablePerch`; `CompanionView.perch`):
>   a cat on a free chair or the table, a bird on the table, a rabbit on the seat beside you, a wolf or fox under it.
>   Elsewhere it rests beside you. Friends see it perched: its height rides your identity as `perch` (0 to 48 px).
> - **The bar:** three bartenders (rig people) spread behind the counter, the nearest serving you; Use says "Order" and a sheet lists six invented drinks
>   (items 1203-1208, category `drink`, a coin or two, one the day's special a coin less, on the house if you can't
>   pay). Seated, Use says "Sip" and friends see the glass (the drowse-tea pattern: `sip_tea` takes the drink's key).
>   `Server.Worlds.Lingerlong` (`order`), `LingerlongBar`, pure `LoungeBar`, looks in `data/drinks.json`.
> - **Built for a crowd:** see `docs/scaling-design.md` (SC-2 and SC-4). The spec's `crowd` block (`cell`, `full`,
>   `lite`) turns on interest cells for this world and sets the drawing budget.
> - Layout, lore and the secret: `tools/gen_lingerlong_world.py`. Tests: `smoke_lingerlong`, `smoke_lingerlong_secret`,
>   `smoke_hangout`, `smoke_lounge_bar`, `test_lounge_bar`, `test_table_perch`. Every finer choice is listed, open for
>   review, in `docs/home-world-and-secrets-design.md` ("Lingerlong"). See `docs/worlds/lingerlong.md`.

> **Glyphfall (2026-11):** another world that looks like **a different game**: the whole world is written in
> monospace characters, full colour on a dark page (issue #159). The story: somebody described a valley so
> carefully that the description became the place. Grass is quote marks, water is tildes, trees are small
> pictures made of clubs and a trunk, and **the paths are the writer's sentences, which you can read as you
> walk**. 3200x2400, reached through the Gateway (featured). The HUD and every panel stay as they are.
> - **The page is the world's data, not a picture.** Pure `GlyphMap` (`scripts/world`, tested) works out once,
>   per 8x12 px cell pinned to the world, what the ground is (grass, water, shore, path) and what stands there.
>   Every **thing** (a tree, a bench, the portal) is a **stamp**: a few rows of characters set on the thing's own
>   cell, with an ink, optional other inks per character, and a tint behind each character. Stamps are authored
>   in the spec (`atmosphere.glyphs.stamps`, keyed by tree kind, `great_tree`, `stump`, `portal` or prop type).
>   Because nothing is read back from the screen, the landscape cannot flicker. (The first build read the
>   finished picture back through a full-screen shader; every sway and sub-pixel camera step flipped characters.)
> - **Drawing it:** `GlyphPage` is one quad in the world, between `WorldArt` and `Scenery`, whose shader
>   (`assets/glyph_page.gdshader`) looks each cell up in two small textures. It covers the pixel world's ground
>   and props. Grass is sparse and dim so things stand out; water is bands of `~` and `≈` on blue; paths are warm
>   bands of sentences (`atmosphere.glyphs.sentences`; paths are ruled straight with `path_meander: 0`). The
>   sprites of things the page draws itself (trees, the portal) are made see-through. A felled tree shows a
>   stump (the page looks over the trees twice a second and re-lays the stamps).
> - **Visitors write themselves:** an `actor_look.glyph` gives every player, companion and wild animal (and what
>   they carry) one shared material (`assets/glyph_actor.gdshader`, `OtherworldLook.glyph_material()`): fine
>   print, quarter-size dense letters on solid blocks of the visitor's own colours, read from the node's own
>   texture. They are drawn after the page, so they are always in front of it.
> - **Do not mark things in the framebuffer's alpha.** An earlier version tagged visitors with `blend_disabled`
>   and read the tag back; the renderer does not honour that reliably (visitors sometimes vanished).
> - **Secret:** one character is the wrong glyph: an ampersand in the grass of the Unwritten, where the path
>   stops mid-thought, in the grass's own colour. Only your companion notices: it stops and looks, further off
>   and more often with bond, and more often the nearer you are. Walk to where it looks and the ampersand shines
>   gold and can be examined; taking it corrects the page. New reveal type `misprint` (server: "this world,
>   standing at it"). Pure `GlyphNotice` (`scripts/world`, tested) over `MisprintDirector` (`mechanics/`). The
>   prop's type is `unseen`: the page draws it. Its keepsake at home is a brass "&" on a block.
> - Atlas: `gates-of-elyra/tools/gen_glyphfall.py` (every character the world uses, DejaVu Sans Mono Bold read at
>   bake time; only the rendered characters are committed). Layout, lore, the stamps, the sentences and the
>   secret: `tools/gen_glyphfall_world.py`. Tests: `test_glyph_map`, `test_glyph_notice`, `smoke_glyphfall`;
>   look at it with `tests/shot_world.gd`. Design canvas: the "Glyphfall Legibility" artifact. Every finer
>   choice is listed, open for review, in `docs/home-world-and-secrets-design.md` ("Glyphfall").

> **A living, detailed world (2026-10):** the meadow worlds were a flat floor under crisp sprites;
> now the floor is pixel art too, and the world has life:
> - **Ground:** a ground shader (`GroundLayer` + `assets/ground.gdshader`) tiles seamless pixel
>   terrain from `tools/pixelart/ground.py`. It lays out noise-mapped grass clumps and lush, meadow
>   and dirt patches with dithered edges.
> - **Mask:** a per-world mask, baked once, adds packed-earth trails, sandy shores and soft shade
>   under trees and props.
> - **Paths:** curved and meandering (`PathShape` chains, smooths and wanders the spec's straight
>   segments).
> - **Details:** clustered pixel litter (tufts, clover, pebbles, leaves, mushrooms, flowers), plus
>   reeds and lily pads, foam glints and a shallows band along the water.
> - **Trees:** a seeded grove of oaks, birches, pines, a willow, fruit, blossom and autumn trees, and
>   great trees, with sphere-lit leaf clumps. Bushes and stumps stand as y-sorted understory.
> - **Light and life:** lamps and fires throw light pools that warm at dusk. `AmbientLife` adds
>   butterflies, dusk fireflies, drifting cloud shadows and falling leaves.
>
> All of it is tuned in `data/art.json` (`ground`, `tree`, `understory`, `ambient_life`), and a
> world's `art` block can re-skin or opt out. Nocthollow
> keeps its glowing floor and has always-on fireflies only. Purely presentation: no collision or
> network change.

> **The Vale redrawn (2026-12-26):** the hub is a homely forest valley drawn as a detailed painting (2200x1700, `camera_zoom` 1.7), in place of the
> pixel-art forest: an ivied Gateway on a broad green, a hearth with six seats, lanterns in the boughs, a brook with a plank bridge, the glades, and
> a round door in the old oak that leads to **your own home** (`go_home_by`; the spec's `arrivals` bring you back out of it). Every prop id, label
> and form effect is kept. It turns from morning to evening in step with the Bazaar (`LaneLife`).
> - **Everything standing** has a day and an evening picture (`assets/sprites/vale/`), paired in one texture and mixed by `assets/vale_light.gdshader`; the
>   floor and water are `PaintGround` (`ground` render `"paint"`, `assets/vale_ground.gdshader`). `mechanics/worlds/vale.gd` runs it all from the spec's `wood` block.
> - **A newcomer** wakes in their own glade, always in the morning, with nobody else drawn (`PresenceDirector.set_alone`), the Gateway asleep under
>   overgrowth and the door hidden. It **wakes as the two of them walk up to it** (`gate_asleep`, kept on the device), on their own screen only.
> - People arriving are spread over the green (a portal's `arrival_spread`).
> - Pictures: `gates-of-elyra/tools/vale_wood/` (its README; `layout.py` is the one place the plan is written), then `tools/gen_vale_world.py`. Look with
>   `tests/shot_vale.gd`. Test: `smoke_vale_newcomer`. The Ruin still grows the old pixel trees (`tools/ruin_wood.json`). See `docs/worlds/vale.md`.
>
> Built with the earlier one, for big worlds: a grid cull in Scenery, a grid in `Solids.resolve` (160+ solids), each server pal checking only its
> nearby solids, and a tree kind's `see_through`, which makes a crown fade while you or your companion stand behind it.

> **The Ruin redrawn (2026-12):** the Ruin is now **buried halls** in a hillside: the same rooms, beats and puzzles,
> bigger, with solid rock between them, thick masonry walls you walk behind (`RuinLipView`), flagstone floors, fallen
> roof, and daylight only in the Grove and the Sanctum. The ground is one shader over a baked material grid and
> distance field (`StoneGround`, `assets/ru_stone.gdshader`); every puzzle piece is new pixel art in one atlas drawn
> by `RuinArt`, same states as before. Layout and the whole seed: `tools/gen_ruin_world.py`; art:
> `gates-of-elyra/tools/gen_the_ruin.py` over `tools/pixelart/ruin_halls.py`. See `docs/worlds/the-ruin.md`.

> **Home worlds & world secrets (2026-10, design in progress):** the answer to "what am I *doing*
> here?" Every destination world (not the Vale, which stays the companion's place) hides **one
> secret**. Finding it adds a discovery to your own **home world**, a per-player, display-only place
> that reflects where you've been. Friends visit it by friend request or invitation, through the
> Gateway. Being broken into one-at-a-time items in
> [`docs/home-world-and-secrets-design.md`](docs/home-world-and-secrets-design.md). **First slice
> built (solo, owner-only homes):** the Maze's heart hides a **hedge seed**. Examine it, the server
> judges the claim (`claim_secret`), and your home (`"world:home:" <> user_id`, built per player by
> `Server.HomeWorld` from `priv/home/home.json` + a `discoveries` table) grows east into a little
> hedge spiral. Reached from the Gateway picker's **Homes** tab. Client: `SecretDirector`. **Decided
> since (H6–H8):** worlds will be unbounded and player-built, so no world is boxed into a type or
> gated behind another. The **journal** records every find; the bounded **home reflects you**, its
> character shaped by the finds' open-ended *qualities*, with **keepsakes your companion chooses**.
> **Built since (2026-10-31):**
> - **Names and friends:** generated two-word names and friend codes (`Server.Profiles`); friends,
>   requests and blocks (`Server.Friends`). Tap a player for their card; Friends is in the gear menu.
> - **Visiting:** friends' homes in the Gateway's Homes tab; one-off invites (`Server.HomePasses`);
>   send a visitor home; close your home.
> - **The home:** your companion chooses its keepsakes (`KeepsakeChoice` → `Server.Homes`), the
>   finds' qualities shape it gently, and the glade grows with the bond. A friend's companion naps
>   there while they're away (`HomeDirector`).
> - **The journal:** a book at home, and in the gear menu.
>
> See the design doc's "Second slice" section.

> **Loading screen & welcome (2026-11):** the three things you see before the world appear as one
> continuous screen: the GATES OF ELYRA wordmark and a little fox (`assets/loading/fox_trot.png`, the red fox baked finer) on a deep sea-blue
> background, at the same spots on the 640×360 canvas.
> - **Web:** the download page is a custom HTML shell (`web/shell.html`, set in the Web export preset).
>   The fox trots over a gold progress path.
> - **Boot splash:** `assets/loading/boot_splash.png`, the engine's still image; the fox stands.
> - **Connection gate:** `lobby.gd`; the fox trots (`TrottingFox`) while connecting.
> - **Icon / favicon:** `assets/loading/icon.png`, the standing fox on a deep-blue tile (the project icon,
>   which Godot's web export turns into the favicon).
>
> The shell and splash are baked by `gates-of-elyra/tools/gen_loading.py` from
> `tools/loading/shell_template.html`; edit the template, then re-run (also after `fox_trot.png` changes: the lobby reads it as
> it runs, these are baked from it).
>
> **A newcomer's path** (the ONBOARDING section of `world_controller.gd`, cards by `WelcomePanel`,
> words in `data/welcome.json`):
> 1. The **welcome** card, with a portrait of their starting look; its button is "Make yourself".
> 2. The **creator screen** (`CreatorScreen`): Done sends their look to the server.
> 3. The **find** card, as the search for their companion begins. The search is held until now.
> 4. The bonding, then the walk down together to the sleeping **Gateway**, which wakes as they reach it (`gateway_waking` / `gateway_woken`; in the
>    kit's other test worlds, with no sleeping one, the camera still glides to it).
> 5. The **keep** card (six recovery words, or "Not now"; skipped by anyone who has made them), then the **explore** card.
>
> The Gateway can't be used, on your own screen only, until the two of you have woken it. **New
> Companion** (a debugging aid) replays the whole path from step 1 on the same account, keeping your
> name, friends, journal and coins. The gear menu's **Welcome** rereads all three cards.

> **World packs (2026-11):** the web build no longer ships every world's art in one download. The base
> `.pck` holds the Vale, homes, companion animals, UI, fonts, shaders and portals; every other
> world's own art is a separate pack, fetched the first time a player goes there (`AssetPacks`, behind a
> short `PackLoading` moment, *before* joining the world's channel). `gates-of-elyra/tools/packs/build_packs.py`
> (run by `server/build-web.sh`) builds each world headless to **measure** which art it loads, plans the
> split (a world's exclusive art -> its pack, a few worlds' shared art -> a kit pack, anything unmeasured
> stays in the base), writes content-hashed packs plus `packs/manifest.json`, then re-runs every world from
> the exported base with the real client code to prove nothing went missing. The server reads the manifest
> (`Server.Packs`) and answers `GET /worlds/:id/packs`. A new world needs no wiring: add the seed, build.
> Editor runs and native exports still bundle everything. See `docs/web-export.md` ("World packs").

> **Devices and transfer codes (2026-11, issue #175, steps 1 and 2):** a player can be signed in on several
> devices and carry their companion to a new one, with no login wall and no personal data.
> - **Device credentials:** each device keeps its own secret token in `user://player_id.json`; the server
>   stores only its hash (`Server.Devices`, the `devices` table; `accounts.token` is kept, unused, for one
>   release). Before every connect the client trades the token for a 60-second **ticket** (`POST /session`)
>   and opens the socket with that, so the long-lived token is never in a URL.
> - **Link a device:** Menu, **Devices** (`DevicesPanel`). One device shows a code (`link_code`, 8 characters,
>   10 minutes, one use); the new one types it in (`POST /link/redeem` with a fresh token, asked again every
>   2 s). The first device is asked "Let it in?" (`link_request` / `link_answer`) and on yes the new device
>   becomes that player (`PlayerIdentity.adopt`, the old token kept under `previous`). Wrong codes are rate
>   limited (`Server.LinkThrottle`). Also offered on the welcome card and on the signed-out gate.
> - **The device list** shows where you are signed in and signs another device out (`devices`, `device_revoke`).
> - **Newest wins:** connecting on one device closes the other, which is told `superseded` and waits on the
>   gate with "Play here" (`Server.Sessions`, `accounts.session_gen`). A signed-out device is told
>   `signed_out` and offered "Enter a code" or "Start fresh". The server sends the notice, then closes the
>   socket a second later, because Godot's `WebSocketPeer` drops a frame that arrives with the close.
> - Pure logic: `DeviceLink`, `LinkRedeem` (`scripts/world`, tested). Tests: `test_device_link`,
>   `smoke_devices`, `shot_devices`, and `e2e_devices` (the whole flow against a real server).
> - **Recovery words** (2026-12): six plain words that bring a companion back with no other device to ask, for a wiped browser
>   or a lost phone (`Server.Recovery`, words in `server/priv/recovery_words.txt`: no two share their first four letters). Made in
>   Menu, Devices (`RecoveryWordsBox`), or from the newcomer's "Keep it safe" card, the one time the game mentions them; shown
>   once, kept only as a slow hash, usable again and again, and new ones end the old. Typed wherever a code is (`LinkJoinBox`
>   switches between the two) and let straight in, by the same `POST /link/redeem`. At ten devices the one seen longest ago
>   makes room.
> - **Rescue codes:** for somebody who kept no words, `Server.Admin.rescue_code("<name>")` on the server's console prints a code to
>   send them: a day, one device, nobody asked.
> - Tests: `recovery_test.exs`, `developer_channel_test.exs`, and the three above.
> - **Not built:** email, passkey or social logins.

> **The dashboard (2026-12-27):** private stats for the owner (play time, sessions, bond, secrets, coins per player; days; worlds; online now and the most at once).
> Never part of the game's web server: a second process from the same release (`SERVER_ROLE=dashboard`, `Server.Dashboard`,
> page in `server/priv/dashboard`), port 4100 on 127.0.0.1 only, no login, read-only database connections, opened to the owner's VPN
> with `tailscale serve`. `Server.PlayTime` writes a `play_visits` row per stay in a world (touched once a minute); `Server.Dashboard.Stats`
> joins them into sessions (10 minutes away ends one). See `server/DEPLOYMENT.md`, "The dashboard". Test: `dashboard_test.exs`.

> **When a world breaks (2026-12):** the server runs one channel process per player per world. If it crashes,
> the connection stays up and only that world goes deaf (you can still walk about, but nothing reaches the server and
> friends freeze). Phoenix says so with `phx_error` (or `phx_close`) for our join, and answers anything sent after with
> "unmatched topic"; `Net` now treats either as the world lost. Pure `ChannelRecovery` decides: the first loss is
> rejoined quietly ("Lost touch with the server. Reconnecting…", the others there cleared until the welcome brings them
> back); a second loss within a minute, a refused rejoin or one that takes over 10 s pauses the world under the gate:
> "Something went wrong in <world>", **Back to the Vale** / **Try again** (only Try again in the Vale). Signals
> `world_link_lost` / `restored` / `broken`; `Net.rejoin_world`. Tests: `test_channel_recovery`, `smoke_world_link`.
>
> **When the whole connection drops (2026-12):** a dropped socket (a phone asleep, the wifi changing, a server restart) no longer
> throws up the gate at once. The world pauses with a soft line in the hint pill ("Lost touch for a moment. Reconnecting…") and the
> gate (`Lobby`) reconnects quietly up to three times (pure `ReconnectPlan`: 1, 3, 8 s); it comes back with "Back in touch.". If
> those fail the gate shows but keeps trying by itself for about three minutes more (`PATIENT_DELAYS`, long enough to ride out a server
> restart): "Lost touch with Elyra. Trying again by itself…", with **Try again** for sooner (on the web it reloads the page and so picks
> up a new build). A first connect that fails does the same ("Can't reach Elyra just now…"). Only when every try fails does it stop
> ("Still can't reach Elyra…", never blaming the player's connection). A link that dies without closing is noticed by its heartbeat going unanswered for 10 s (pure `HeartbeatWatch` in `Net`)
> and dropped the same way. The menu's Leave says "You've left Elyra…" with **Come back** (`Net.left_on_purpose`). Tests:
> `test_reconnect`, `smoke_reconnect`, and `e2e_reconnect` (against a real server).

> **Pivot note (2026-06):** Rungs 1–2 were offline-first single-player. We have since chosen to make
> the companion a *server-resident* identity you carry across sessions/devices, which means dropping
> solo/offline. Treat the "offline single-player core" and "solo stays first-class" language below as
> historical — superseded by the online-only model.

> **Living in every world (2026-12):** every destination world now has its own "living" pieces, built to the
> Dozewood bar (see "The bar for every world" below) but each grown from that world's own mechanic and lore. The owner's
> rule: no re-skinned Dozewood furniture, so `docs/world-kit.md` is plumbing, not a menu. Each world has a director at
> `scripts/presentation/mechanics/worlds/<world_id>.gd`, usually a server hook in `server/lib/server/worlds/`, pure rules
> in `scripts/world`, a `smoke_<world>_living` test, and a note in `docs/worlds/<world>.md` (screenshots in
> `docs/worlds/shots/<world>/`). **Read the world's note before touching that world.**
>
> - **The Bazaar:** market talk (true news from every other world, more of it sitting down), what is fresh in today and market day, calling out a shop's wares (a crowd gathers), the travellers' pitches (a display of things from other worlds), keepers who step out, and Nim the pedlar, one day in four with three curios. `docs/worlds/bazaar.md`.
> - **Bobbledown:** double bubbles (bubbles that join), the Burbler's breathing (a big breath every four minutes you can pop), the lullaby sounded out loud and the Lullaby Stand, sugar rain, bubble-gazing on the dune pillows, paired candy benches. `docs/worlds/bobbledown.md`.
> - **Clickton:** the Lot (a model built step by step, together, and taken apart), the Harbour Wall (set one brick in a colour you pick), rebuilt overnight (buildings recoloured each day), a companion that rebuilds itself when it shifts, the click sounds. `docs/worlds/clickton.md`.
> - **Drifthallow:** last night's tracks, the Lying Field (lie down in the snow), shapes your companion makes in the snow, Glasswater (the lake ice sings), looking back along your own prints. Added since: a snowman built in steps together, skating on the swept round of Glasswater, and ice fishing at four holes (Glass Char, Starfin). `docs/worlds/drifthallow.md`.
> - **Ebbmere:** footprints the tide takes, sea-sparkle days, the Building Sands (sandcastles for everyone), the tide pools, the old slipway (launching boats), the Lamplighters' Bench. Added since: message bottles, sent on the ebb from authored phrases and found by another player on a later tide (the `eb_bottles` table). `docs/worlds/ebbmere.md`.
> - **Farmeadow:** the wind and the mills, Kite Hill, hide and seek in the haystacks, the long walk (your name scratched on the keep's door frame). `docs/worlds/farmeadow.md`.
> - **Glintwold:** the cutter's stone (shards cut into glints), the settings round the stone, the stone's two places by day, the singing spires, benches that seat two. Added since: the turning light tints the whole wold (gold, sea-green, rose, violet-blue, one per quarter of the turn). `docs/worlds/glintwold.md`.
> - **Glyphfall:** the writer at work (a cursor that strikes things out), today's line, written in (the page writes a sentence about you), words into things. `docs/worlds/glyphfall.md`.
> - **Hollowsong:** the Answering Wall, the wind-harps, gathering (stones, feathers, sage), what the canyon kept (a daily song-pebble), the Long Echo, the sunset slabs, swifts. `docs/worlds/hollowsong.md`.
> - **Lanternfold:** tonight's bill (a play each day once the flock is whole), the cliff keeps your shadow, paper cut-outs and lantern slides, shadows that meet. `docs/worlds/lanternfold.md`.
> - **Lingerlong:** the bar and its drinks, the fountain rising for company, waving back, the saved seat (a reserved table), somebody's birthday, the night deepening at the pool's edge. `docs/worlds/lingerlong.md`.
> - **Loftreach:** kites on Kite Green, what the clouds drew, the wind turns, hammocks over the drop, bridges that give underfoot. Added since: your own kite (made at the kite-maker's table from authored shapes, colours and tails) and paper birds let go on the wind. `docs/worlds/loftreach.md`.
> - **The Maze:** the twine (a thread you lay that leads friends to you), topiary clipped into your companion's shape, the Mount (a lookout; "Fetch" sends your companion for a lost friend), the hedge's week. `docs/worlds/maze.md`.
> - **Nocthollow:** answering blooms, companions brushing the blooms, far lights, starfall, your way remembered, bright nights on the Mere, lanternsnails' shimmer, benches. `docs/worlds/nocthollow.md`.
> - **Ohmstead:** in circuit (a current between people on the same bright line), the Lines Out (a line for every world, carrying its crowd), the Draft (a page of floor to draw on), the clock breathes, running with the runners; sparks finally have a use. `docs/worlds/ohmstead.md`.
> - **Riverbank:** the current (things float down for everyone), the Wash, stick races at the Brook Bridge, the warm stone, windfall days. `docs/worlds/riverbank.md`.
> - **The Ruin:** its dark restored, keeping the lamps (your companion carries flame to the sconces), rubbings, the Procession, the light moving in the grove, the Warden's post and the Tally. `docs/worlds/the-ruin.md`.
> - **Steamhollow:** the Grand Soak, steam-watching, hearing each other in the mist, the fog bell, way-lights, the Lost Bell, the mist's odd days (thin and float). `docs/worlds/steamhollow.md`.
> - **Stillglass:** skipping stones, the lake hums back, the reflected boat, a kept night, the looking stone. `docs/worlds/stillglass.md`.
> - **Thimblewick:** over the fence (a daily lost thing), the teaspoon and the leaves, the watering, dandelion wishes. Added since: the garden's sounds, and the picnic on Teacup Green. `docs/worlds/thimblewick.md`.
> - **Underroot:** the Lantern Room, the small folk's doors, lamplight nights, cairns on Cairn Row, way-marks for "Go look". `docs/worlds/underroot.md`.
>
> Worth knowing across worlds:
> - Several worlds keep shared timed state (lamps, kites, castles, felled marks, clippings, lilies and more) in `Server.Lamps`.
>   It is in memory, so it is lost on a server restart.
> - A smoke test that depends on the shared clock must pin it, or it will pass or fail by the hour (see
>   `tests/smoke_riverbank_living.gd`, which pins the river's clock).
> - The Ruin's day cycle is now off (`daycycle.enabled: false` in its seed's `art` block), so its descent gloom works again.
> - Held-back ideas that need the owner's yes are collected in `docs/worlds/ideas-needing-a-yes.md`.

### In scope now (the exploratory next direction)

- The proven shared online world — companion, movement, camera, cozy interactions, the
  authoritative server + persistence — is the **living base** everything new layers on top of.
- **Cozy shared mini-worlds:** more for-fun authored destinations people visit, in the mold of the
  **Ruin** — solvable-alone/better-together, **no fail states**, challenge opt-in. A place, not a
  task.
- **A directed-and-delegated, shape-shifting companion:** the companion shifts into **functional
  forms**; the player both **directs** it (tap an object = an order resolved through the current
  form) and **delegates** to it ("Go look," never steer). The two command styles coexist.
- All of the above is captured as **one-at-a-time action items** in
  `docs/companion-direction-design.md` — **every item is still open/undecided**; we build only what
  we've explicitly agreed to, one at a time.

### Explicitly OUT of scope now (deferred, or further out)

- **Proximity text chat** — deferred (was the last-named Rung-4 step, never built); pick up when a
  shared world wants it.
- **Email, passkey or social logins** (and anything that collects personal data). Devices,
  transfer codes and recovery words are built (see "Devices and transfer codes"); real accounts wait on the audience,
  privacy and account-deletion decisions in issue #175.
- **World-building / UGC tools** — authoring the mini-worlds ourselves is in scope; giving *players*
  tools to build worlds is the Rung-5 north star, not now.
- 3D or VR anything. (One exception, the owner's: Thimblewick is drawn in live 3D; see `docs/world-mediums-design.md`.)
- Battling, catching, collecting multiple creatures, stats, or **progression systems** with fail
  states (form *unlocks* tied to the cozy worlds are fine; punishing progression is not).
- Art and audio polish beyond what’s needed to feel the mood.

### How we’ll know it’s working

If a playtester (or you) wanders the space, notices the companion, and lingers because it
feels nice to be there — that’s success. If it feels like a tech demo, we iterate on
presence and mood, not on adding features.

### The bar for every world: Dozewood's level of detail and playability

**Owner's decision (2026-12):** every world should reach the level of detail and playability Dozewood now has.
Finding the secret is the start of a world, not the end. A world should be somewhere people come back to
again and again, to *live in* and hang out, not a puzzle that's done once it's solved. Dozewood is the
reference: read its paragraphs above and `docs/dozewood-replay-design.md` before designing or deepening a
world. Each world finds its own versions of these, in its own character; they're not a checklist to copy
piece by piece:

- **Places to be together:** somewhere to sit and gather that's better with friends, like the Hollow Fire.
  Small shared gestures and sounds (the chimes) say "I'm here" without chat.
- **Shared things that change for everyone:** server-held state that one person's touch changes for all,
  and that fades back gently, like the Lamp Round or the Night Garden.
- **Rhythms that bring you back:** daily and occasional things that are pure functions of the shared clock,
  so everyone sees the same, like the Nightly Dream and Odd Nights. Some are never announced, so they're there
  to notice.
- **Things to do and make with your hands:** gathering, brewing, planting, knitting and whittling, with small
  rewards (a few coins once a day, a pressed flower, a finished piece to show).
- **A place of your own:** something you can make yours lightly and arrange from authored choices (your
  nook), held courteously in a shared space. Not UGC.
- **Quiet personal moments:** something just for you, like Deep Night or watching the night from the hammock.
- **The companion in all of it:** it notices, joins in, dreams, curls up beside you. Every new thing is a
  chance for it to be present.
- **Fine detail:** pixel art, light, life and small animations that make the place feel inhabited, kept
  cheap for the web build (see "Performance is always a consideration").

Everything else in this file still holds: cozy, no fail states, nothing that rushes, logic separate from
presentation with pure tested rules, and server-checked rewards. New worlds should be planned to this bar
from the start. Existing worlds, which mostly have only their secret, should be deepened one at a time, with
the owner choosing the ideas before anything is built, as was done for Dozewood.

-----

## Architectural disciplines (hold these from day one — they’re cheap now, costly later)

1. **Separate logic from presentation.** Game/world logic (state, rules, companion
   behavior decisions) must not directly reference UI nodes or rendering. Logic decides
   *what* happens; the presentation layer decides *how it looks*. Keep behavior logic in
   its own scripts that could run without the visuals attached.
1. **Keep the world layer presentation-agnostic.** Think of the eventual architecture as a
   shared “world/engine layer” (state, entities, companion, rules) and a swappable
   “presentation layer” (how it’s drawn and controlled). Today there’s only a 2D
   presentation — but if the world logic never assumes 2D specifics where it doesn’t have
   to, we leave the door open for 3D/VR presentations far down the line, and for moving
   shared logic onto a server later. Don’t build for 3D/VR now; just don’t actively wall
   it out.

1. **Performance is always a consideration.** Every feature is layered onto worlds that already
   do a lot each frame, and the web build (GDScript in wasm) runs several times slower than desktop,
   so a cost that looks free on desktop can drop frames there. Things add up across features, so:
   - Don't do work every frame that only needs doing when something changes. Cache the answer and
     redo it on change (moved, turned, item switched) or on a slow timer. Example: the use button's
     "would a cast land?" check (`FishingDirector._refresh_use`).
   - Cull before searching. Narrow to what's within reach before scanning a world's ponds, props or
     pals (`FishingWater._near`).
   - Don't `queue_redraw()` every frame unless the drawing actually animates, and don't keep hidden
     nodes processing.
   - Prefer a shader or a baked texture over many per-frame `draw_*` calls.
   - When adding something that runs every frame, or that holds over every world (like the hotbar
     selection surviving portals), think about its cost in the worst world on the web build. If in
     doubt, measure it headless with `Time.get_ticks_usec()` around the call.
   - A good frame rate isn't enough: a phone that holds it by working hard gets hot. A drawn node keeps its picture
     until the next `queue_redraw()`, so draw again only when it would look different (`TreeView.looks_different`,
     `PalView._in_view`, `WorldArt`'s `ART_HZ` and `LITTER_HZ`), and don't ask the disk or the resource loader anything
     every frame. The web page draws at most 2 dots to a point (`tools/loading/shell_template.html`).
     `tests/perf_worlds.gd` says what a world costs each frame, and which scripts it goes on.

1. **A character stands on its origin; attachments ask where its parts are.** Every character drawer (players and
   the game's people, the companion, ambient pals, the first-meeting flock) draws a standing character's feet
   exactly at local y = 0, whatever its sheet, style, kind or size; a floater's underside hovers its `hover` px
   (`data/pals.json`) over it. Anything attached to a character (a glow or shadow on the floor, a wading line,
   footprints, a reflection, a held item, an emote over its head) asks `CharacterAnchors.of(node, name)` for
   "ground", "feet", "middle", "hand", "shoulder" or "top" instead of keeping its own number: sitting, perching
   and the companion's current animal are already in the answer. A view answers with `func anchor(name)`.
   `tests/test_character_feet.gd` reads the lowest solid pixel of every sheet's standing pose and fails if a
   drawer stops putting it on the origin. (Scenery is separate: props, trees and portals still stand on
   origin + 8.)

Why the first two matter: this same separation is what later lets the core move onto an
authoritative server, lets the game run on mobile/desktop/web, and keeps the door cracked
for 3D/VR worlds — all without a rewrite.

-----

## Tech stack

- **Engine / client:** Godot 4.x, **GDScript**. Target mobile + desktop (and web later).
- **Persistence:** **server-canonical** — the companion self and the player's look live in **PostgreSQL** (Ecto,
  jsonb), keyed by a client-generated identity token. The only thing in `user://` is that token
  (`player_id.json`); there is no local game save. (Rungs 1–2 used local `user://` saves — now retired.)
- **Networking (current — Rung 4):**
  - First shared-presence tests used Godot built-in multiplayer (ENet)
  - raw WebSockets + JSON between the client and a **minimal authoritative
    Elixir/Phoenix server** (Bandit + `Phoenix.PubSub`) — id assignment + presence relay only.
  - Deepen the server: **Phoenix Presence** (proper roster) + **PostgreSQL** via Ecto for a
    server-canonical companion and look.

-----

## Suggested project structure

```
/scenes        Godot scenes (.tscn): World, Player, Companion, UI
/scripts       GDScript
  /world       World/companion LOGIC — no UI/render references (portable later)
  /presentation UI + view controllers that read state and render it
/data          Companion + world definitions (Godot Resources or JSON) — data-driven
/assets        Placeholder sprites, fonts, ambient sound
```

-----

## Conventions

- GDScript: `snake_case` for variables/functions, `PascalCase` for classes/node names,
  `ALL_CAPS` for constants.
- Data-driven: define the companion’s traits/reactions and world content as data, so they
  can be tuned without code changes.
- Keep behavior logic deterministic and side-effect-light where practical (state in, state
  out) — easy to test, portable to a server later.
- Small, single-purpose commits. One bit of feel at a time.

-----

## How to work with me

- **Never assume a decision, or do something before you've actually gotten confirmation from
  me** — e.g. you send questions that don't actually go through, but you make best guesses
  anyway and go ahead and do what you think is best. If a question or approval doesn't reach me,
  stop and wait; do not proceed on a guess.
- I used Godot a few years ago and have forgotten most of it. Briefly explain
  Godot-specific concepts (nodes, scenes, signals, resources, the scene tree, tweens) as
  they come up.
- Every rung is about *feel*, including this one. Shared presence has to feel warm and
  alive — two people and their companions simply being somewhere together — not like a
  netcode demo. Prefer iterating on that presence over piling on networked mechanics.
- Teach me the “why” behind a Godot pattern, not just code to paste.
- When something is worth running and *feeling* before moving on, tell me to go play it.

-----

## Roadmap (the ladder — context only; build only the current rung)

1. **[DONE ✅]** Single-player, offline companion + small world vertical slice. Prove the
   bond feels real.
1. **[DONE ✅]** Deepen the single-player loop: cozy world interactions, a companion that
   subtly evolves to reflect the player, local save.
1. **[DONE ✅]** Two players sharing a space for the first time — seeing each other and each
   other’s companions (Godot ENet, behind a swappable transport seam).
1. **[DONE ✅]** A small persistent shared world. Done: WebSockets + a minimal
   authoritative Elixir/Phoenix server (step 1), Phoenix.Presence roster (step 2), and Postgres
   persistence of a now **server-resident companion** — which made the game **online-only** (step 3).
   Since grown well past "minimal": several worlds, the Ruin co-op puzzle world, a bazaar/economy +
   trading, server-side inventory, ambient pals.
1. **[EXPLORING now — precedes the north star below]** Cozy shared **mini-worlds** (authored, like
   the Ruin) + a **directed-and-delegated, shape-shifting companion form system**. Authored content
   and companion capability on the shared-world foundation — *not* UGC tooling. Broken into
   one-at-a-time items in `docs/companion-direction-design.md`.
1. World-building / **UGC tools** (players building worlds), and only much later, other
   presentations (3D/VR). The “world-of-worlds” north star.

-----

## IP & safety notes (keep in mind; nothing to act on at Rung 1)

- The “soul-bonded animal companion” is an ancient, freely-usable archetype (familiars,
  spirit-guides, etc.). Build on the archetype, but invent original creatures, original
  companion mythology, and original terminology — do not borrow specific named lore from
  His Dark Materials/The Golden Compass or from Pokémon.
- If this ever becomes a UGC platform with a young audience, content moderation and child
  safety are first-class design obligations, not afterthoughts. Not relevant at Rung 1,
  but the architecture should never make them impossible to add.

-----

## Design pillars (context for naming/structure — do NOT over-build now)

- **Companion as self:** one bonded partner, expressive, reflects the player. The
  connective tissue of everything.
- **Cozy by default, challenge by choice:** no punishing fail states required to enjoy it;
  any competition/stakes are opt-in later.
- **A place, not a task:** the world should be somewhere people *want to be*, with its own
  warm identity — not a Pokémon or Roblox look-alike.
- **Togetherness is the long game:** eventually the best thing in the world is the other
  people in it. Everything is built to make being together feel good.

These are a hypothesis to playtest, not a spec. Expect to revise them based on what
actually feels good to play.
