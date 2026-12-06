# Living in Ohmstead

> **Living in the machine (2026-12):** Ohmstead is the machine behind the Gateway, seen from inside: a glowing grid in
> the dark, runners carrying light along its bright lines, and the Arcade's boards to close. Once the dark sector's
> spark is at home, it should also be somewhere to *be*. The idea that holds it together is the world's own stuff: the
> bright lines are live, the floor is a page of cells, the machine can see every other world, and its clock keeps time
> for all of them. Each piece is one of those read as a place to spend time, and **sparks** (item 260, which the Arcade
> pays and nothing used) finally have a use: they are light you give back. None of the world kit's furniture is used
> (no fire, chimes, lamps, garden, pickups or daily finds). Everything is in the world's director
> (`scripts/presentation/mechanics/worlds/ohmstead.gd`) and its views (`ohmstead_views.gd`), over the pure `OhMachine`
> (`scripts/world/oh_machine.gd`), with a server hook for what is shared or takes and gives things
> (`server/lib/server/worlds/ohmstead.ex`). Layout, words and numbers are the spec's `ohmstead` block, written by
> `tools/gen_ohmstead_world.py` (the sector board and the secret are unchanged). The ground's new drawing is a few
> uniforms on the world's own grid shader (`assets/ohm_grid.gdshader`, `GridGround.set_draft` / `set_breath`). Shots
> in `shots/ohmstead/`.
>
> **In circuit.** Stand on a bright line (every 128 px, within 9 px) and anyone else on the same line within 768 px is
> *in circuit* with you: a current runs between you, a gradient from your colour (magenta) to theirs (amber for a
> companion), with charge running both ways along it (`OhMachine.links`). Four on the corners of one square of bright
> lines close a **loop**, which glows faintly inside (`OhMachine.loops`). It is a thing to do with friends without saying
> anything: stand on a line, and someone comes and stands on it with you. Your companion knows it too: stand still on a
> line for a few seconds and it trots over and stands on your line beside you, on its own side of you
> (`OhMachine.join_point`), and stays while you do. It is all worked out from everyone's drawn position, so nothing is sent.
> Spec `ohmstead.current` (`major`, `tol`, `max_len`, `join_after`, `join_gap`, `loop_span`).
>
> **The Lines Out.** At the east end of the Bus stands a patch panel with a line for every world in the catalog,
> running east out of the world: the machine's view of everywhere else (the live world directory, the same one the
> Gateway's picker reads, in its order). Each line carries a small packet of light outward for every person in that world
> right now (`OhMachine.packets`, on the shared clock), so you can stand here and watch where everyone is. Examine a plug
> and it says who's there and who has kept it bright. With a spark in your bag, Use by a plug says "Send a spark": the
> server takes one spark and the line burns brighter for half an hour **for everyone in Ohmstead**, brighter still with
> more sparks in it (up to five), with the names of who kept it bright (`send_spark` -> `spark_sent`; `Server.Lamps` keyed
> by line, time and sender; refused kindly with no spark or too soon). A sent spark runs out along the line, and your
> companion watches it go. With none, it says where sparks come from (the Arcade). Spec `ohmstead.lines_out`.
>
> **The Draft.** In the south-west, a 12 x 8 patch of the floor is a page where the machine tries things out. Use there
> says "Draw": the pen is down, and every cell you walk over keeps your light (Use again rubs out, again lifts the pen;
> stepping off lifts it too). Cells are shared and server-held (`px` -> `px` to everyone, `machine` on join): a friend's
> drawing shows as they walk, and every cell fades out by itself after 20 minutes. The terminal by it shows **today's
> picture** (one of ten small pixel pictures, a heart, a paw, a pine, a runner; a pure function of the UTC day,
> `OhMachine.picture_index`, with an Elixir twin held to the same vectors). Draw it anywhere on the page, cell for cell,
> with nothing stray inside its box, and the machine *keeps* it: its cells lift off the floor in a flash, the grid
> pulses, and everyone who drew part of it is thanked with 3 coins once a UTC day (`kept`, `draft_claim` ->
> `draft_paid`). It is better together (two people draw it twice as fast) and never fails: an unfinished drawing just
> fades. Your companion is delighted when one you drew is kept. Spec `ohmstead.draft`.
>
> **The clock breathes.** Every two and a half minutes, on the shared clock, a pulse climbs the clock's beam and a ring
> of light runs out over the whole grid, brightening the lines it passes, and the runners hop as it goes under them
> (`OhMachine.breath_age` / `breath_radius`). Everyone in the world sees the same breath at the same moment, with nothing
> sent. It is the machine keeping time for every world behind the Gateway. Your companion turns to watch it come. Cost:
> a few uniform writes a frame, only while the ring is out. Spec `ohmstead.breath`.
>
> **Running with the runners.** Now and then, out walking, your companion notices a runner passing close and runs a
> little way beside it along the line (`OhMachine.runner_to_join`: the nearest one passing, never one heading straight at
> it), then comes back to you. Spec `ohmstead.runners`.
>
> **Cost.** The current is worked out every 0.15 s from the people on screen; its view redraws at 20 fps only while
> there is a link. The Lines Out redraws only while on screen; the Draft is a texel a cell in the grid shader, written only
> when a cell changes, and the pen reads one cell a frame while it is down. The breath is uniforms only.
>
> Tests: `test_oh_machine` (shared picture vectors), `smoke_ohmstead_living`, `server/test/ohmstead_living_test.exs`;
> the existing `smoke_ohmstead` and `smoke_ohmstead_walk` still pass. Look with
> `tests/shot_ohmstead_living.gd -- <dir> current lines draft kept breath ui`.
