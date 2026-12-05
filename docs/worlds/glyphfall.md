# Living in Glyphfall

> **Living in the page (2026-12):** Glyphfall's secret is a misprint, an ampersand in the grass of the Unwritten; once
> it is corrected and at home, Glyphfall is somewhere people come back to. The idea that holds it together is the
> world's own story: somebody described a valley so carefully that the description became the place, and **the writer
> is still at work**. Every piece is that writing going on round you: the writer revising, the writer adding a line a
> day, the page writing *you* in, and you writing a word into the empty part. All of it is drawn on the page itself,
> as character cells, never read back from the screen and never marked in the framebuffer's alpha (CLAUDE.md's two
> Glyphfall warnings): `GlyphPage` gained an **overlay**, named layers of cells (a character, an ink, a fill, and flags
> for a strike-through, stet's dots, a fade level, or "hide what the page drew here"), composed by priority on the CPU
> and uploaded only in a frame where a layer changed; `glyph_page.gdshader` reads it with one extra texture lookup a
> cell. From the world kit (`docs/world-kit.md`) there are only plain parts: the world's own items and pickups. There
> is no fire, no chimes, no garden bed, no lamps to light, no kettle, no daily find. Everything else is the world's
> director (`scripts/presentation/mechanics/worlds/glyphfall.gd`) over the pure `GfWriter` (`scripts/world/gf_writer.gd`),
> with a server hook for what is shared or takes and gives things (`server/lib/server/worlds/glyphfall.ex`). Item ids
> 1140-1145. Layout, words and numbers are the spec's `glyphfall` block, written by `tools/gen_glyphfall_world.py`
> ("LIVING IN THE PAGE", on its own seeded random, so the rest of the layout is unchanged); the word slips and the stet
> icon by `gates-of-elyra/tools/gen_glyphfall.py`, which also added the typing cursor `▌` to the atlas (appended, so no
> character moved). Shots in `shots/glyphfall/`.
>
> **The writer at work.** A cream cursor `▌` wanders the valley on a clock everyone shares, so every screen has it in the
> same cell (`GfWriter.caret_at`: across, then down, like a cursor, then waiting). Every 6 minutes it stops beside one
> of 45 things (trees, blossom, flowers, benches, lamps, mushrooms) and **draws a line through it** in red pencil, with
> a query typed in the margin above: "^ a pine?", "^ mushrooms here?". Which thing is a pure function of the cycle
> (`GfWriter.target`, over `DayClock.mix`, with an Elixir twin in `Server.Worlds.Glyphfall` held to the same vectors;
> even cycles pick among the even-numbered things and odd among the odd, so never the same one twice running). For the
> next ~10 minutes **any reader standing by may say stet** (Use: "Stet", with a little red "stet" slip for its icon, or
> tap it): the line turns to stet's dots, the word "stet" is pencilled after it, and it stands **for everyone in the
> world** (`w:stet` -> `stetted` to everyone, the stet named on join; the server checks the cycle is still open, nobody
> beat you to it, and you're beside the thing; kept in `Server.Lamps`' table until the cycle settles). The first stet
> of a UTC day leaves 3 coins in the margin (`stet_paid`). If nobody says it, the **writer's second thought** takes its
> place for half an hour (the original's cells hidden, the alternative's stamp drawn: a pine where the tree was,
> mushrooms where the flowers were; examine it: "a pine (for now)"), then the first comes back. Your companion chases
> the cursor like a cat after a light when it passes close (more often with bond), and looks at a crossed-out thing as
> you come by. *Why only here:* the world is a manuscript; revision, the query in the margin and "stet" are what
> happens to manuscripts.
>
> **Today's line.** The Long Sentence that runs across the valley gets one new sentence each UTC day, slotted into its
> second line ("i crossed out three trees and put two back.", "two people stood still and i wrote them down.",
> "nothing happened, beautifully."): 21 of them, in turn (`GfWriter.todays_line`, `GlyphPage.set_sentence`). Nothing is
> announced; it's there to read if you walk the path. *Why only here:* the paths are the writer's sentences, so the
> writer's diary can only be written into the ground you walk on.
>
> **Written in.** Stand still 5 seconds (or sit) and the page writes a sentence about you just under your feet, typed
> in behind the cursor, on a dark strip so it reads over grass and paths: "Mossy Wren stands in the margin, and a fox
> waits at their feet." Stand within reach of friends and it writes one sentence about all of you: "Mossy Wren and
> Quiet Heron stand in the margin together. their companions, a fox and a cat, have found each other." (`GfWriter.describe`,
> `wrap`). It is made only of what every screen already knows (names, companions' current animals, where you stand:
> on the path, by the water, or the region's own phrase, "among the footnotes", "out where nothing is written yet"),
> and the phrasing is picked by a hash of who is in it (`seed_of`), so friends read the same words with nothing sent.
> Walk on and it turns to the **past tense** and fades over half a minute; at most 6 sentences on the page. Once your
> own sentence is fully written your companion lies down beside you; it gets up when you move or call. *Why only
> here:* in a world that is a description, being somewhere long enough means being described.
>
> **Words into things.** Loose words that slipped off the sentences lie in the grass beside the paths: "tree", "pine",
> "blossom", "flowers", "bench", "lamp" (30 of the kit's pickups, drawn as words on the page instead of sprites, back
> for everyone 5 minutes after they're taken; items 1140-1145, sell for a coin). Out in **the Unwritten**, the empty
> part of the page, Use says "Write 'pine'" (it cycles through the words you carry): the word is used up (a sink), and
> **for everyone** it is typed into the grass where you stand, then becomes the thing it names, a real stamp on the
> page, and stands there for 45 minutes; examine it: "a pine. It was Mossy Wren." Near the end it goes back to being a
> word, and fades (`GfWriter.writ_look`). The server snaps it to the page's character cell and keeps it clear of the
> misprint, the path's end and the column, and 26 px from any other word (`may_write`, twinned), at most 60 at once
> (`w:write` -> `written` to everyone and `page` on join, in `Server.Lamps`' table). The first word of a UTC day pays
> 3 coins (`write_paid`). Your companion goes over and sniffs a new one. So the Unwritten slowly fills with a little
> wood of other people's words that comes and goes. *Why only here:* only in a world made of words does writing a
> word make the thing.
>
> **Cost:** per frame, nothing but a timer. Every 0.1 s, the revisions and the cursor (a few integer operations; a
> layer is rewritten only when one of its cells changes); every 0.25 s, who is lingering (a few people); every 0.5 s,
> the loose words and room to write; every 30 s, the day. The overlay texture is the page's size in cells and is
> uploaded only when dirty.
>
> **Tests:** `test_gf_writer` (targets and the cycle clock, held to the server's vectors; phases and stet's window; the
> cursor's route; sentences, wrapping and seeds; a word's life; today's line; room to write), `smoke_glyphfall_living`
> (the items, loose words drawn on the page, today's line, the cursor, struck -> stet -> revised -> back, being
> written in with a friend and the past tense, writing a word that becomes a tree and expires), the existing
> `smoke_glyphfall`, and `server/test/glyphfall_living_test.exs` (the seed's items, the hook found by name, the shared
> vectors, stet refused away/late/kept and paid once, writing refused need/outside/bad/crowded, used up, paid once a
> day, and told to a newcomer). Look with `xvfb-run -a godot --path gates-of-elyra --resolution 1280x720 --script
> res://tests/shot_glyphfall.gd -- <dir> caret struck stet revised linger past words write`.
