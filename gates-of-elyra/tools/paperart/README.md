# Cut paper: Lanternfold's pictures and its one light

`sheets.py` is the drawing engine (a stack of thin sheets, lit from behind), `lanternfold.py` the things, `cast.py` the
light. `../gen_lanternfold_paper.py` bakes them all, or only the parts you name:

    python3 gates-of-elyra/tools/gen_lanternfold_paper.py [trees props more bits screen maps cast]

The pictures have their colours in them. The world is plain white because its spec says `"white": 1.0` (the art block's
`ground`), and the shader takes the colour out.

## When something there moves

Every shadow is baked from where things stand (`vis.png`, `tiles.png`), so after `tools/gen_lanternfold_world.py` has
moved, added or taken away a tree or a prop:

1. Write down everything that stands there (from the repo root; needs a renderer):

       xvfb-run -a godot --path gates-of-elyra --script res://tests/shot_world.gd -- lanternfold /tmp \
         border=$PWD/gates-of-elyra/tools/paperart/lanternfold_border.json \
         dump=$PWD/gates-of-elyra/tools/paperart/lanternfold_stands.json

2. Bake the light again: `python3 gates-of-elyra/tools/gen_lanternfold_paper.py cast`

`lanternfold_border.json` is the ring of trees the SERVER plants round the world as it is seeded
(`Server.WorldBorder`, a fixed seed), which the spec doesn't have. If the world's bounds or its `border` block change, make
it again, in `server/`, with the numbers from the spec:

    elixir -r lib/server/world_border.ex -e 'Server.WorldBorder.positions(%{"min" => [-1600, -1200], "max" => [1600, 1200]},
      %{"ring" => true, "spacing" => 120, "inset" => 24, "jitter" => 34, "rows" => 2, "row_gap" => 60})
      |> Enum.map_join(",", fn [x, y] -> "[#{x},#{y}]" end) |> then(&IO.puts("[" <> &1 <> "]"))' \
      > ../gates-of-elyra/tools/paperart/lanternfold_border.json
