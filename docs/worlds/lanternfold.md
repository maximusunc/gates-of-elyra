# Living in Lanternfold

> **Living by the lantern (2026-12):** the shadow-puppet world's secret is the mural's missing bird; once the flock is
> whole, Lanternfold is a theatre people come back to. The idea that holds it together is the world's one mechanic: the
> great lantern throws whatever stands in its light onto the cliff, its size set by how near the lantern it stands and its
> place by where. Every piece is that projection (`ShadowCast`) turned a different way. From the world kit
> (`docs/world-kit.md`) there are only plain parts: the world's own items, paper offcuts to pick up, and one daily find used
> as hidden plumbing for tonight's bill's reward. There is no fire, no chimes, no garden bed, no lamps to light, no seats.
> Everything else is in the world's director (`scripts/presentation/mechanics/worlds/lanternfold.gd`), over the pure
> `LfStage` (`scripts/world/lf_stage.gd`) and the secret's own `MuralGuide`, with a server hook for what is shared or
> takes and gives things (`server/lib/server/worlds/lanternfold.ex`). Item ids 1180-1186. Layout, words and numbers are
> the spec's `lanternfold` and `hangout` blocks, written by `tools/gen_lanternfold_world.py` ("LIVING BY THE LANTERN"); art
> is paper (`gates-of-elyra/tools/gen_lanternfold_paper.py`; see "Lanternfold as a paper theatre" in
> `docs/world-mediums-design.md`), the item icons and cut-outs `gen_lanternfold.py`. Shots in `shots/lanternfold/`.
>
> **Tonight's bill.** While the bird is missing, the painted notice by the stage says the theatre opens when the flock is
> whole. Once it is (your own mural, from the secret), there is a play every UTC day, in turn: *The Fox Who Borrowed the
> Moon*, *The Hare and the Hill*, *The Wolf Who Sang to the Stars*, *The Cat Who Kept the Lamps* (`LfStage.play_of`, the
> same rotation the server reads). The notice names tonight's, and the play has one part for a companion: a patch of
> lamplight at the foot of the mural in the shape of that animal, with a warm glow behind it. Shift your companion into the
> animal and tap the lit ground near the part (the secret's own stage taps); told to stand near it, the right animal
> shuffles onto its spot (`ShadowDirector.settle_hook`), any other doesn't. Its shadow has to be the right size in the right
> place, held still a moment: it is a second `MuralGuide` over the same projection, standing on the ground instead of in the
> air. Your companion points up at its part as you come by. When it fills, the figure is inked into tonight's play for the
> rest of the day, paper confetti falls over the cliff, and you get a **playbill** (1181) and 3 coins, once a UTC day (the
> kit's daily find `lf_bill`, `"show": "hidden"`, its spots the parts' ground points, so the server checks today's part and
> that you're standing by the stage). It could only be here because the part is cast by a shadow whose size and place come
> from where your companion stands before one lantern.
> - Spec: `lanternfold.bill` (`plays`: `title`, `blurb`, `species`, `x` and `s` on the face; the guide's tolerances; the
>   notice's words; `lines`), `hangout.daily_finds[lf_bill]`, `items` (`lf_playbill`).
> - Client: `LfStage.play_of` / `role_spot`; `MuralGuide` (unchanged); the part is a `Figure` drawn through
>   `assets/silhouette.gdshader` (lamplight while open, ink once played).
>
> **The cliff keeps them.** The world's intro always said it: "everything throws a shadow here, and the cliff keeps them."
> Now it does. Standing in the lantern's light, Use says **Hold still**. Hold still a moment (a warm patch grows under your
> shadow) and the cliff keeps your shadow, and your companion's beside it if it's in the light with you, as sepia ink, for
> everyone in the world. A kept shadow stays dark for most of its fifteen minutes and then sinks slowly back into the paper
> (`LfStage.kept_alpha`). Friends pose together, a giant by the lantern and a small one by the cliff, a wolf between them,
> and leave the picture for whoever comes next; someone arriving later finds the shadows of people who have gone. Moving
> lets it go, gently. The server works your shadow out itself from where it knows you stand (`project/3`, the twin of
> `ShadowCast.project`) and keeps it in `Server.Lamps`' "id, until when" table (as Ebbmere keeps sandcastles); a newcomer is
> told what's on the cliff on joining. Someone who has gone is drawn as a plain figure. It could only be here because it is
> the world's own lore, a cliff that keeps the shadows a lantern throws.
> - Spec: `lanternfold.keep` (`need`, `life_s`, `gap_s`, `max`, `ink`, `companion_within`, `verb`, `lines`).
> - Server: `keep` `{pf, sp, cx, cs, cf}` -> `kept` to everyone (`{id, by, x, s, f, sp, cx, cs, cf, left_ms, life_ms}`), or
>   `keep_refused` ("away", "too_soon"); on joining, `stage` `{kept, slide}`.
> - Client: `LfStage.hold_step`, `kept_alpha`.
>
> **Cut-outs and lantern slides.** Paper offcuts blow about Marionette Lane, the village and the landing, and a few lie by
> the puppeteer's cart (20 kit pickups, back five minutes after you take one). At the cart with three, Use says **Cut** (or
> tap the cart): the server takes them and gives you a paper cut-out on a stick, a moth, a whale, a ship, a heron or a stag,
> one you don't have yet if there is one. Hold one up to the great lantern (Use by it says **Hold up**) and its shadow,
> bigger than anything, sails across the whole cliff for everyone, rising and falling a little, for 45 seconds. One at a time
> in a world; the cut-out isn't used up, so you can do it again (Use cycles through the ones you carry). Your companion
> watches it cross. The cut-outs are trinkets that sell for 3; offcuts for 1. It could only be here because it is what you
> do with a lantern and a screen: a shadow-player's slide.
> - Spec: `items` (`lf_offcut` 1180, `lf_cut_moth` .. `lf_cut_stag` 1182-1186), `pickups`, `lanternfold.slides` (`cart`,
>   `cart_reach`, `offcuts`, `lantern_reach`, `life_s`, `size`, `ink`, `cutouts`, `outlines`, `lines`).
> - Server: `cut` -> `cut_ok` `{item}` (one ledgered transaction: three offcuts sunk, one cut-out given) or `cut_refused`
>   ("away", "need"); `hold_up` `{item}` -> `slide` to everyone `{item, by, dir, left_ms, life_ms}` or `hold_refused`
>   ("away", "none", "busy").
> - Client: `LfStage.slide_pose` (a pure function of how far through its life, so every screen agrees). The outlines are
>   `data/lf_cutouts.json`, written by the art baker from the same polygons that draw the item icons, so the paper in your
>   bag and its shadow are one shape. Each slide is one node moved and faded, drawn once.
>
> **Shadows that meet.** Two people standing far apart on the ground (one by the cliff, one right by the lantern) can find
> their shadows standing side by side on the cliff, touching: the light brought them together. When they do, a little
> cut-paper heart flutters up between them. It works for your own shadow and your companion's too, if it stands far off,
> and for friends' pairs. Nothing is sent: every screen sees every shadow, so every screen sees them meet
> (`LfStage.meeting`, checked a few times a second over at most sixteen casters). Your companion turns to look. It could
> only be here because the trick is perspective: size by distance from one lamp.
> - Spec: `lanternfold.meet` (`apart`, `touch`, `gap_s`, `lines`).
>
> Files: `scripts/presentation/mechanics/worlds/lanternfold.gd` (the director), `scripts/world/lf_stage.gd` (pure rules),
> `server/lib/server/worlds/lanternfold.ex` (the hook), and one small addition to the secret's own
> `ShadowDirector` (`settle_hook`, unused anywhere else). Tests: `tests/test_lf_stage.gd` (the bill's rotation, role spots,
> kept ink, the hold, a slide's crossing, meetings, and the projection vectors the server shares),
> `tests/smoke_lanternfold_living.gd` (every piece through the real scene, plus the director's cost a frame),
> `server/test/lanternfold_living_test.exs` (the seed, the projection's vectors, keeping and the join, cutting, holding up,
> the bill's payout), and `smoke_lanternfold` for the secret, untouched. Look with
> `tests/shot_lanternfold.gd -- <dir> bill played kept slide meet cart bird stump`.
