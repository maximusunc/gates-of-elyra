# Living in the Maze

> **Living in the maze (2026-12):** the Hedge Maze is a 19x19 maze of clipped hedges with a heart in the middle and a
> hedge seed hidden there. Once the seed is at home, the maze should also be somewhere to *be*. The idea that holds it
> together is what a hedge maze is *for* when people are in it together: **losing each other on purpose and finding each
> other again**, and that **its walls are alive**, grown and kept by whoever walks them. Every piece grows out of that:
> the thread you lay to be found, the dead ends you leave a mark in, the mound at the heart from which the lost are seen,
> and the hedges themselves changing through the week. None of the world kit's furniture is used (no fire, chimes,
> lamps, garden, kettle, pickups or daily finds). Everything is in the world's director
> (`scripts/presentation/mechanics/worlds/maze.gd`) and its views (`maze_views.gd`), over the pure `MzMaze`
> (`scripts/world/mz_maze.gd`), with a server hook for what is shared (`server/lib/server/worlds/maze.ex`). Layout, words
> and numbers are the spec's `mz_life` block, written by `tools/generate_maze.py` (the hedges, the route to the heart, the
> goal and the secret are unchanged); the world is drawn as an embroidered tapestry
> (`docs/world-mediums-design.md`; `gates-of-elyra/tools/gen_maze_thread.py` over `tools/threadart/`), and the item pictures by
> `tools/gen_maze.py`. Shots in `shots/maze/`.
>
> **The twine.** A wooden reel of garden twine stands by the gate, beside the gardeners' chalk board. At the reel, Use
> says **Take the twine** (or tap the reel). The end is in your hand, and as you walk it pays out behind you, for
> everyone: the client only says *when* to lay a point (`twine_mark`), and the server lays it where *it* last saw you,
> once you've come 24 px from the last (`twine` `{by, name, seq, x, y, c, b}` to everyone; all of it on join). Each
> person's twine has its own colour (one of six, from who you are), it sags a little between points, and its newest end
> is a small loop: that loop is where they are, or were. Reach the heart holding it and you **tie it off** there: a way in
> for whoever finds the end at the gate. Use at the reel again says **Let go**. Twine lies 20 minutes and then is
> gathered up (it fades its last two minutes); a visit can lay 240 points. Follow a friend's twine and it leads to them;
> lose them on purpose and they follow yours. Your companion, crossing somebody's twine, sniffs it and looks the way it
> goes ("Your companion sniffs at Mossy Wren's twine, and looks the way it goes."), and noses along your own when you
> cross it again. *Why only here:* Ariadne's thread is the oldest thing anyone has brought into a labyrinth; in a world
> with no walls you'd never need it, and here the twine is the only way to say "I went this way" without words.
> Spec `mz_life.twine`.
>
> **The topiary.** Twelve of the maze's dead ends (spread far apart, none near the gate or the heart) each end in a
> block of hedge. At one, Use says **Clip**, and it's clipped into the animal **your companion is wearing** right now
> (a cat, fox, rabbit, bird or wolf; anything else is a cat), **for everyone in the maze**, with your name on it
> (`clip` `{n, shape}` -> `topiary` to everyone; all of them on join). Over most of a day (20 hours) it grows out: crisp
> for its first four hours (when it can't be clipped again), then soft round the edges, then shaggy, then a block again.
> Examine one and it says what it is and who clipped it ("A fox, clipped out of the hedge by Mossy Wren. Crisp as
> anything."). The first clip of a UTC day earns the gardeners' thanks: 3 coins and a handful of **Hedge Clippings**
> (item 1240, sells to the fishmonger for a coin; once a day per player, ledgered by a fixed correlation id). Your
> companion sits by its likeness, very pleased, and walking past a topiary of the very shape it's wearing it stops and
> looks up at it (once each, a visit). *Why only here:* a dead end is the maze's wrong turn; here every wrong turn ends
> in something somebody made, and the shape comes from the shape-shifting companion, so the maze slowly fills with the
> animals of whoever walked it. Spec `mz_life.topiary`; the server keeps clippings in `Server.Lamps`
> (`mz_top:<n>:<shape>:<user>:<name>`), so a restart lets every hedge grow back.
>
> **The Mount.** In the heart's north-east corner (closed to the maze outside it) stands a grassy mound with a path
> winding up it, the way the old garden mazes had them, with a bench on top; two more benches face the heart from its
> south-east corner. Stand on the Mount's top and the view **rises over the hedges** (the camera eases out to a wide
> view of most of the maze; the twine thickens so it still reads from up there), and settles back when you step down.
> From up there you can see who is still lost, and everyone's twine. When somebody is out in the maze, Use says
> **Fetch <name>**: your companion bounds off the Mount and into the maze by its own route (the companion's route
> grid), finds them, and **leads them back to the heart**, waiting when they fall behind (`fetch` `{to}` -> `fetching`
> to everyone, so their screen says "Fern Lark saw you from the Mount, and sent their companion to bring you to the
> heart. Follow it."). A Call ends it; a Pet is enjoyed and it carries on; if they leave it comes back. Never a
> failure. *Why only here:* the mount is what real hedge mazes built at their heart, to look down on the lost; and the
> companion is the one of you that can run the hedges without getting lost. This is the one "your view changes" moment
> in the maze, but it's not a quiet personal sky: it's a lookout, for finding your friends. Spec `mz_life.mount`.
>
> **The hedge's week.** The walls grow through the UTC week, the same for everyone and never announced (a pure function
> of the day, `MzMaze.week_stage`): clipped neat on day 0, then green shoots poking up along the hedge tops, taller
> shoots, honeysuckle in bud, honeysuckle in flower and dog-roses (pink and white), then everything at once on the last
> day before the gardeners clip it all back. Where each sprig grows and what it becomes is hashed from its place, so
> every screen agrees (`MzMaze.sprig_frame`). On flowering days your companion now and then pushes its nose into the
> hedge by the way. *Why only here:* the maze's walls are the living thing; in every other world a wall is a wall.
> Spec `mz_life.week`.
>
> **Cost.** One 0.25 s tick (Use, the twine's marks and pruning, the companion's nose, the topiary's likeness); the
> Mount's view runs per frame only while rising, held or settling, and the fetch only while it's happening. The twine
> redraws only when a point arrives or fades; the topiary's looks are refreshed every 30 s; the week's sprigs are drawn
> in 320 px patches (so the renderer culls the ones off screen) and redrawn only when the day turns.
>
> Tests: `test_mz_maze` (with the Elixir twin of `can_clip` held to the same vectors), `smoke_maze_living`,
> `server/test/maze_living_test.exs`; the existing `smoke_maze` still passes. Look with
> `tests/shot_maze.gd -- <dir> view shapes bench gate topiary shaggy block twine heart mount bloom shoots flowers` (needs a renderer:
> `xvfb-run`).

## Open for review

- **Numbers.** Twine life 20 min, 240 points a visit, a point every 24 px; topiary crisp 4 h, life 20 h, 3 coins and the
  clippings once a day; the Mount's zoom 0.46; the companion's fetch pace. All in the spec.
- **The twine is per visit.** Leaving the world lets go of it (the twine you laid stays); a restart gathers it all up.
- **Clippings do nothing yet** but sell for a coin. They could be a material for something later.
- **Fetch picks the nearest lost person** to you who isn't at the heart. With several, there's no choosing.

## Ideas that need the owner's yes

- **Daily cut-throughs:** once a UTC day the gardeners cut one arch through a hedge somewhere, and let the last grow
  back, so the maze is a little different each day (needs the hedges and collision to be rebuilt in-world, a shared
  change outside the world's own files).
- **Tap a friend's avatar to send your companion** to them from anywhere, not only from the Mount (a shared change to
  the player card).
- **Hide and seek with the twine:** one person goes in with the twine and the others follow it to find them.
