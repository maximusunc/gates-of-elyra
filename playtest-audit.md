# Pre-playtest audit (2026-12-08)

The goal: about 5 testers, told almost nothing, play the web build (some on phones) and discover the game themselves.
This is everything that should be fixed or decided before they arrive. Nothing has been changed yet.

## How the audit was done

- **Client tests:** I imported the project in Godot 4.6 and ran `run_tests.gd` plus all 76 `smoke_*.gd` tests, everything
  except the 3.5-minute Ohmstead walk.
  - **Result:** everything passed except one test, `smoke_loftreach_living` ("and Use has nothing to take"). It looks
    date-dependent. Today the clouds' picture is over Kite Green, so once the tuft is taken, Use offers the kite action
    instead of nothing. That's a clock-pinning problem in the test (see the note in CLAUDE.md), not a player-facing bug.
  - **Logs:** they show no script errors, only engine leak warnings at exit.
- **Server tests:** I ran `mix test` against a local Postgres. **695 tests, 0 failures.**
- **Code review:** six parallel read-only reviews covered onboarding and discoverability, server robustness and security,
  networking/web/mobile, world content and secrets, deployment and operations, and client runtime bugs and performance.
  - I checked the most important claims myself.
  - One claim was wrong and is left out: "there is no rotate-your-device overlay". It exists, in the Web preset's
    `html/head_include`, and `web/shell.html` includes it.

Priority levels:
- **P0:** fix before inviting anyone.
- **P1:** strongly recommended.
- **P2:** worth doing.
- **P3:** polish, or worth knowing.

---

## P0: fix before inviting anyone

### 1. Phones can't type into any text field
`gates-of-elyra/export_presets.cfg:542` sets `html/experimental_virtual_keyboard=false`.

- **What breaks:** in a phone browser, tapping a `LineEdit` brings up no keyboard. That affects:
  - the friend-code field (`friends_panel.gd:54`);
  - the link-code field (`link_join_box.gd`), which is offered on the welcome card, in Devices, and on the signed-out
    gate. "Enter a code" on the signed-out gate becomes a dead end;
  - the Gateway search (`world_picker.gd`).
- **Fix:** set the option to `true`, re-export, and try it on iOS Safari and Android Chrome. If it misbehaves, a small
  on-screen pad for the 8-character code is a reliable fallback.

### 2. The Developer fold is open to every player
`gear_menu.gd:28,331-340` and `world_controller.gd:1475,1488-1492,1782-1784`.

- **Developer mode** sets the bond to grow at 145× (`data/companion.json` `bond.dev_time_scale`). The bond is saved on
  the server, so one curious tap permanently skews the thing the playtest exists to test: whether the bond feels real.
- **New Companion** appears once the bond is full and resets the companion with **no confirmation**. The next save
  overwrites the server copy.
- **Fix:** show the fold only when `OS.is_debug_build()` is true, or for an allow-listed account or a `?dev=1` flag.
  Add a confirm step to New Companion either way.

### 3. Dev hotkeys are open to every player
- **P** (`world_controller.gd:1836`) toggles the perspective "inside view" in any world, whether or not Developer mode
  is on.
  - In Farmeadow, pressing it turns perspective *off*, which breaks the align secret.
  - In Steamhollow, Underroot, Stillglass, Ebbmere and Loftreach it turns perspective *on*. Their fog, reflections,
    tide and sky islands are top-down only, so those worlds look broken.
- **F3** (`debug_overlay.gd:29`) opens the debug readout.
- **Fix:** do nothing for either key unless `DevMode.on`.

### 4. No database backups, and every deploy migrates with no dump first
- **The risk:** every companion, coin, item, home and discovery lives only in the `pgdata` volume.
  - DEPLOYMENT.md:296 lists backups as "not built yet".
  - The Dockerfile's CMD migrates at boot, after the old container has gone. Recent migrations drop tables
    (`retire_wardrobe`).
- **Fix:**
  - Make `pg_dump | gzip` the first step of `redeploy.sh`.
  - Add a nightly cron that does the same.
  - Do one test restore.

### 5. The signing secret is a public placeholder
- **The problem:**
  - `server/docker-compose.yml` sets `SECRET_KEY_BASE: "REPLACE_ME_..."` in a tracked file.
  - `runtime.exs` only refuses a *missing* value, so the placeholder boots fine.
  - `redeploy.sh` refuses to run when tracked files have local edits, so the documented flow can't carry a real secret.
- **Why it matters:** this key signs the socket tickets (`user_socket.ex`).
- **Fix:**
  - Write `SECRET_KEY_BASE: ${SECRET_KEY_BASE:?}` and load it from a gitignored `server/.env`.
  - Make `runtime.exs` refuse values that start with `REPLACE_ME` or are shorter than 64 bytes.
  - While there, publish the port as `127.0.0.1:4000:4000` if Tailscale Funnel fronts it.

### 6. A single malformed message can crash a world process, and enough of them can stop the server
- **Where:** `world.ex:420-441`, reached from `world_channel.ex:523`. `handle_in("ward")` is open in *every* world.
- **How:** `apply_ward_intent` calls `to_string(id)` on whatever the client sends. A `{"kind":"uncover","ward":{}}`
  raises, and that world's `Server.World` crashes. Everyone in it loses their positions, and in the Ruin the shared
  ward progress goes too.
- **Escalation:** the supervisors use the default limit of 3 restarts in 5 s (`application.ex:27,59`).
  - Four of these messages in 5 s take down `WorldSupervisor`.
  - Repeating that three times in 5 s takes down the whole node.
- **Exposure:** with 5 friends this is unlikely to be hit on purpose, but it's a cheap fix.
- **Fix:** guard `id` and `plate` with `is_binary` or `is_integer`, and ignore everything else.

---

## P1: strongly recommended

### 7. Testers are never taught that they can choose their companion's shape
- **The gap:** shapes only appear when you tap the portrait at the top of the companion column (`companion_radial.gd:62`).
  - No card, hint or tooltip says so.
  - `data/welcome.json` only says the companion "shifts its shape now and then".
- **What it blocks:** six secrets need a particular shape.

  | World | Shape needed |
  |---|---|
  | Drifthallow | fox |
  | Hollowsong | wolf |
  | Loftreach | bird |
  | Lanternfold | bird |
  | Thimblewick | rabbit |
  | Ebbmere | a digger |

- **The existing lines:**
  - Only Loftreach's line says *how* to shift.
  - The others hint at the shape without saying how: "A wolf's voice would carry…", "It would need wings", "A fox, a
    rabbit or a wolf could".
  - Thimblewick's says "Tap it and pick a smaller shape" (`thimblewick.json` `gave_up_big`). Tapping the companion in
    the world doesn't open shapes.
- **Fix:**
  - Add a one-time hint after the bonding, such as "Tap its picture to ask for a shape".
  - Make each wrong-shape line say how to shift.
  - Fix Thimblewick's wording.

### 8. Action icons have no labels on touch, but the text refers to them by name
- **The mismatch:**
  - Call, Pet, Go look, Howl and Go up are icons with hover-only tooltips (`companion_radial.gd:160-166`).
  - Yet the Underroot intro (`underroot.json:4`) and the Ruin hint (`world_controller.gd:478`) say "Tap your companion
    and choose Go look". That's an older HUD; tapping the companion does nothing like that now.
- **Fix:**
  - Show a short label beside each icon the first time it appears, and keep it a few seconds.
  - Reword those lines to point at the column.

### 9. Phones: a second finger can't press anything while the joystick is held
- **Where:** `hud_tile.gd:57`, `use_button.gd:119-122`, `hotbar.gd:110-122`, and the world-tap catcher
  (`world_controller.gd:1914-1917`).
- **Why:** all of them only handle `InputEventMouseButton`. Godot fakes mouse events from the *first* touch only, and
  the joystick takes that touch.
- **What testers feel:** "buttons don't work while I walk". Pet, Call, Use, the hotbar and world taps all ignore the
  second thumb.
- **Fix:** also handle `InputEventScreenTouch`, as `companion_radial.gd:270` and `gear_menu.gd:195` already do. Ignore
  the mouse event that follows a handled touch.

### 10. Switching away from the tab disconnects you, and nothing reconnects by itself
- **Why it drops:** heartbeats are sent from `_process` (`net.gd:1567`). Browsers stop the frame loop in background
  tabs, so after about 60 s (Phoenix's default) the server drops the socket.
- **What testers see:** `lobby.gd:295-313` shows "Disconnected from the server. Reconnect to keep playing." with a manual
  Retry. Every phone tester who switches apps will land there.
- **A related gap:** a dead connection, such as a switch from wifi to mobile data, isn't detected. Heartbeat replies
  are ignored (`net.gd:1634`), so the game can sit "connected" while nothing gets through.
- **Fix:**
  - On a disconnect with no "held" reason, quietly reconnect once or twice with backoff ("Reconnecting…"), and show
    Retry only if that fails.
  - Note each heartbeat's ref, and treat a missing reply as a dead connection.
  - On the web, make Retry call `location.reload()`. That also picks up a newly deployed build, since there's no
    client/server version check anywhere.

### 11. Testers can lose their companion through browser storage
- **The risk:** the device token is the only local save (`user://player_id.json`, kept in IndexedDB on the web). Any of
  these silently makes a brand-new player:
  - a private window;
  - cleared site data;
  - iOS Safari's 7-day eviction;
  - a different browser.
- **Fix:**
  - Call `navigator.storage.persist()` in `web/shell.html`.
  - Show a gentle warning when `OS.is_userfs_persistent()` is false.
  - In the invite, say: one browser, not private mode, and on an iPhone add it to the Home Screen.

### 12. Bond-gated secrets were tuned at developer speed
- **The numbers:** at the real `time_scale` 1.0, being near your companion grows the bond by about 0.065 an hour. A
  fresh companion starts at 0.12. **Testers will spend the whole playtest at the weakest end of everything that scales
  with the bond.**
- **The worst cases:**
  - **Thimblewick:** the thimble needs bond 0.65. Re-asking at one gap takes roughly 30 to 50 trips, about 20 minutes.
    Rotating gaps takes about 10, but nothing suggests rotating. The design doc already notes this needs retuning
    (`home-world-and-secrets-design.md:1468-1471`).
    *Fix:* drop the thimble's `min_bond` to about 0.3, or say "try another gap".
  - **Underroot:** a fresh lead covers 1000 px of a route of about 5400 px, so expect 5 or 6 re-asks.
    *Fix:* raise `reach_low` to about 3000.
  - **Glintwold:** a fresh Go look lands 70 px off the mark, but the companion only snaps onto it within 34 px.
    *Fix:* set `go_look_error_low` to 30 or less.
  - **Slower than ideal (acceptable, but expect testers to miss them):**
    - the Riverbank's perfect hunt (it senses 70 px, points every 9 s);
    - Steamhollow (it hears 420 px, about 35° off; the bell is about 2000 px out, in fog);
    - Glyphfall (it notices only within 150 px).
- **A decision for you, beyond the tuning:** the bond's growth is meant to be *felt*. At real speed a 1 to 2 hour
  session moves it from 0.12 to about 0.25. Decide whether that's the experience you want these testers to judge.

### 13. Gate and "Leave" messages are written for a developer
- **The lines:**
  - "Check that it's running, then retry" (`lobby.gd:237`).
  - "Seed it: mix run priv/repo/seeds.exs" (`lobby.gd:247`).
  - "(error %d)" (`lobby.gd:127`).
  - "Leave game" lands on "Disconnected from the server…" (`world_controller.gd:1757`), which makes leaving on purpose
    look like a failure.
  - A second tab says "You're playing on another device now" (`lobby.gd:182`).
- **Fix:**
  - Use words for players.
  - Show a "You left" state after Leave.
  - Say "another tab or device".

### 14. A way to hear from testers
- **The gap:** there is no feedback button, no client error reporting, and the server logs almost nothing at `:info`.
  With testers told almost nothing, you won't learn where they got stuck.
- **The lightest options with no personal data:**
  - **(a) A "Send a note" tile** in the gear menu. It saves the text plus the world, position, onboarding step and build
    to a table only you read.
  - **(b) One `Logger.info` line per milestone,** keyed by user_id: joined a world, reached an onboarding step, met the
    companion, claimed a secret, a pack failed, disconnected.
  - **(c) A `window.onerror` hook** in the shell that posts to `/client-error`.
  - **(d) Log rotation** in docker-compose.
- **Or skip it and plan a debrief** with each tester instead.

### 15. Admin basics
- **The gap:** `Server.Release` has only `migrate`, `seed` and `rollback`. Fixing a stuck tester means hand-written
  Ecto in a remote shell.
- **Fix:** a small `Server.Admin` module, run with `bin/server rpc`, offering:
  - `online/0`, `find/1` (by name or friend code), `grant_coins/2`, `inventory/1`, `reset_companion/1`, `kick/1` and
    `set_location/2`.

---

## P2: worth doing

16. **Use-and-tap during fades.** The fade rect ignores the mouse (`scenes/world.tscn:176`, `mouse_filter = 2`).
    During the 7 s black card after a secret, and during portal fades, taps reach the hidden HUD and the world. F/Use
    during a portal fade sends a cast to the world you're leaving (`fishing_director.gd:171` has no `_transitioning`
    check).
    *Fix:* make the fade block input while it's showing.
17. **Hotkeys fire while a sheet is open** (`world_controller.gd:1812-1843`; it only stands down for the picker). With
    the Bag or Journal open, F, 1-5, C, E and Space all act on the world behind.
    *Fix:* return early when `_open_sheets > 0`.
18. **Frames from the world you left reach the new world** (`net.gd:1611-1631`; there is no topic check). That can
    leave a ghost player (a frozen puppet, plus an inflated "· N here") if someone joins your old world while you're
    travelling.
    *Fix:* drop `world:*` frames that aren't for the current world.
19. **Fog and dark worlds with 5 players.** MistVeil fills its 8 light slots with walkers first: every remote player and
    their companion, unsorted, off-screen included (`mist_veil.gd:288-307`). With 5 testers in Underroot or Steamhollow,
    friends' lanterns and the world's own pockets (Steamhollow's bell and lamps, Underroot's lead-light) get dropped.
    *Fix:* gather the extras first, then add walkers nearest-first and on screen only.
20. **The gate can hang with no button.** No timeout covers a first `phx_join` that never answers, or a socket stuck
    connecting (`lobby.gd:121-131,214`).
    *Fix:* a 15-20 s watchdog that offers Retry.
21. **Tapping a wild creature during the companion search does nothing** (`world_controller.gd:1933` returns early).
    The most natural move on touch is to tap it; only the Examine bubble works.
    *Fix:* treat a tap near a flock creature as Examine.
22. **World intros fade after 5 s whatever their length** (`world_controller.gd:483-487`). Underroot's is about 55 words
    and carries the key instruction; Hollowsong's carries the wolf clue.
    *Fix:* scale the delay to the length, or keep the intro until the player moves.
23. **Bobbledown's seven chimes reset silently** if you leave the world or drop.
    *Fix:* say so when you leave, or keep the progress for a few minutes.
24. **Lingerlong:** walking through the evening arch gives no nudge to send your companion first.
    *Fix:* one more line.
25. **In-memory shared state is lost on every deploy or restart** (`Server.Lamps` ETS and others). That covers lamps,
    kites, Clickton's Harbour Wall bricks (meant to last 7 days), snowmen, sandcastles, topiary, the twine, Ohmstead
    drawings, home invites and felled trees. Losing the Circuit state also lets today's daily board pay out twice.
    *Fix:* don't deploy mid-session. If you'd rather keep them, persist the Harbour Wall bricks.
26. **Unbounded payloads.**
    - `identity` (`companion_look`, `companion_form`) is passed through unvalidated, goes to everyone, and is written to
      `homes.resident` on every change.
    - `save` takes any size.
    - Neither `state` nor `identity` is rate-limited, and there's no `max_frame_size`.
    *Fix:* add `websocket: [max_frame_size: 65_536]`, whitelist and cap those fields, and add a per-channel token bucket.
27. **Malformed ids crash the sender's own channel.**
    - Non-UUID ids in the `friend_*`/`block` messages raise `CastError`.
    - An unknown UUID breaks a foreign key.
    - `GET /worlds/<not-a-uuid>` returns a 500.

    *Fix:* run `Ecto.UUID.cast` first, as `journal` already does.

---

## P3: polish, or worth knowing

- **Rewards a modified client could farm.** These need someone to tamper on purpose, which is unlikely among 5 friends.
  - `hunt_complete` and `maze_complete` pay every time they're sent.
  - Position-gated rewards trust the reported position.
  - The Ohmstead Arcade's `circuit_run` has no position check.
  - The once-a-day gifts check `granted?` and then grant, with no unique index, so two channels could race them.
    Uppercase world ids also make a second World process.
- **Stale Bazaar text about the retired dye shop.**
  - The directory blurb says "dyes" (`server/lib/server/seeds.ex:22`).
  - `bazaar.json:104` still says "the dye-maker's shop".
  - Ilse's lore at `bazaar.json:164,181` mentions dyes.
  - `bazaar.json:105` spells it "color".
- **Farmeadow's directory tags** lack "secret" (`seeds.ex:71`).
- **The Ruin's wedge hint** shouts in capitals ("TWO", "BOTH").
- **Glintwold has never been played by a person or built as a web pack** (see the design doc). Walk it once on the web
  build.
- **The browser bar on landscape phones** takes space. Android could request fullscreen on the first tap; iPhones can't.
- **Phone sizes:** HUD text is 9-10 px, and the tap targets come to about 30 css px. They work, but watch for misses.
  *(Done 2026-12-28: everything you tap is at least 44 units, see "Big enough for a thumb" in CLAUDE.md.)*
- **Per-frame cost.**
  - `world_controller._process` rebuilds the action and menu dictionaries and their signature strings every frame.
  - During the search, the nearest-thing scan runs every frame (`world_controller.gd:1418`).
  - `OtherworldLook` redraws every visitor's aura every frame, off screen too.
  - `WorldArt._process` walks every interactable every frame (377 in the Ruin).
  - The worst worlds on the web build are Steamhollow and Underroot, then Nocthollow. Profile those on a phone.
- **`RigPortrait.show_look` with the same look twice** breaks its redraw connection. It's latent today; copy
  `RigThumb`'s guard.
- **First load is about 9.4 MB gzipped.** Suggest Wi-Fi.
- **Docs are out of date:**
  - `README.md` still says "Rung 4 in progress".
  - README and DEPLOYMENT.md tell you to type `ws://…` at the gate, which no longer exists.
  - DEPLOYMENT.md still mentions "Wander solo".
  - The systemd Option B can't boot: it sets no `DATABASE_URL` or `SECRET_KEY_BASE` and has no migrate step.
- **`/health` never touches the database.**
- **Native builds fall back to a LAN IP** (`net.gd:286`). Send testers only the web URL.
- **The failing Loftreach smoke test** needs its clock pinned, as `smoke_riverbank_living` does.

## Checked and fine

- **Connecting:** on the web the server URL comes from the page, so testers type nothing, with no mixed content and no
  cross-origin headers needed.
- **Onboarding** runs as one path, and the companion search can always be finished.
- **World packs** fail softly ("Going in anyway…").
- **A broken world channel** always ends at a gate with a button.
- **Every Gateway world has:**
  - a portal home, music, and art that resolves;
  - a reveal type the server handles;
  - one source of truth for its spec, on the server.
- **No secret needs two people.**
- **Player-visible text has:**
  - no TODO or placeholder text;
  - no "daemon", Pokémon or brick-brand words.
- **Player text from others:** none is relayed, and none is rendered as BBCode.
- **Privacy:** no IPs are stored, and tokens are filtered from the logs.
- **Robustness:** the world channel has a catch-all `handle_in`, and the money paths are transactional and ledgered.
- **Client code** is defensive throughout: `.get()` defaults, `is_instance_valid` guards, and directors as child nodes.
- **Caches:** none is unbounded (`RigSheets` and `BrickLook` are capped).

## Things to tell testers (if you change nothing else)

- Use one browser, not private mode. On an iPhone, add it to the Home Screen.
- Use Wi-Fi for the first load.
- Play in landscape.
- If it says "Disconnected", reload the page. You'll come back where you were.
- Leave the "Developer" fold in the menu alone. *(Better: hide it.)*
- Pick a time for everyone to be on together. Many of the best moments need company.
