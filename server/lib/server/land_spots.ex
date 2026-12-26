defmodule Server.LandSpots do
  @moduledoc """
  WHERE THE LAND TOOLS' THINGS ARE (docs/shops-kit.md): the net's winged things, the hammer's rocks and the spade's buried
  spots, as pure functions of a world's spec, the shared clock and the UTC day. The client's twin is `LandSpots`
  (gates-of-elyra/scripts/world/land_spots.gd), held to the same vectors (gates-of-elyra/tests/world_fixtures/land_vectors.json,
  read by test/land_test.exs too). The numbers are priv/land.json, the same file as the client's data/land.json.
  """
  import Bitwise

  @mask 0xFFFFFFFF
  @tau 6.283185307179586
  @file_path Path.expand("../../priv/land.json", __DIR__)
  @external_resource @file_path
  @cfg @file_path |> File.read!() |> Jason.decode!()

  @doc "The numbers (priv/land.json)."
  def cfg, do: @cfg

  @doc "One tool's block of them."
  def cfg(tool), do: @cfg[tool]

  @doc "FNV-1a over a string, then an avalanche."
  def hash32(s) do
    h = for <<b <- s>>, reduce: 2_166_136_261, do: (h -> band(bxor(h, b) * 16_777_619, @mask))
    h = bxor(h, bsr(h, 15))
    h = band(h * 2_246_822_519, @mask)
    bxor(h, bsr(h, 13))
  end

  @doc "The same, 0 to 1."
  def roll(s), do: hash32(s) / 4_294_967_296

  def world_of(spec) do
    case to_string(spec["world_id"] || "") do
      "home" <> _ -> "home"
      w -> w
    end
  end

  @doc "Whether this world has a tool switched off (our own list, and the spec's `items_off`)."
  def off?(spec, tool), do: world_of(spec) in (@cfg["off"][tool] || []) or tool in List.wrap(spec["items_off"])

  defp pt([x, y | _]), do: {x * 1.0, y * 1.0}
  defp pt(_), do: nil

  defp dist({x, y}, {a, b}), do: :math.sqrt((x - a) * (x - a) + (y - b) * (y - b))

  defp secret(%{"secret" => %{"position" => p}}), do: pt(p)
  defp secret(_), do: nil

  defp bounds(%{"bounds" => %{"min" => lo, "max" => hi}}) do
    with {a, b} <- pt(lo), {c, d} <- pt(hi), do: {a, b, c, d}
  end

  defp bounds(_), do: nil

  defp clamp(v, lo, hi), do: v |> max(lo) |> min(hi)

  # ── the net ──

  @doc "What the wings of a world gather round."
  def net_world(spec) do
    c = @cfg["net"]
    b = bounds(spec)

    if b == nil or off?(spec, "net") do
      %{slots: 0}
    else
      {x0, y0, x1, y1} = b
      secret = secret(spec)
      keep = c["keep_from_secret"]
      edge = c["edge"]
      places = Enum.map(spec["trees"] || [], &pt/1) ++ Enum.map(spec["props"] || [], &pt(&1["position"]))

      things =
        for {x, y} = at <- places, x >= x0 + edge, x <= x1 - edge, y >= y0 + edge, y <= y1 - edge,
            secret == nil or dist(at, secret) >= keep,
            do: at

      water =
        for pd <- spec["ponds"] || [], {x, y} = at <- [pt(pd["center"] || pd["position"])], r = (pd["radius"] || 40) * 1.0,
            secret == nil or dist(at, secret) >= keep + r,
            do: {x, y, r}

      slots = clamp(floor((x1 - x0) * (y1 - y0) / c["area_per_slot"] + 0.5), 1, c["max_slots"])

      %{slots: slots, things: List.to_tuple(things), water: List.to_tuple(water), bounds: b, secret: secret, world: world_of(spec)}
    end
  end

  defp offset(w, slot), do: rem(hash32("#{w.world}/#{slot}/offset"), @cfg["net"]["period_ms"])

  def period_of(w, slot, ms), do: div(ms + offset(w, slot), @cfg["net"]["period_ms"])

  def period_start(w, slot, period), do: period * @cfg["net"]["period_ms"] - offset(w, slot)

  @doc "What slot `slot` holds in period `period`: `%{kind, x, y, water}`, or nil."
  def wing(w, slot, period) when slot >= 0 do
    c = @cfg["net"]
    key = "#{w[:world]}/#{slot}/#{period}/"

    if slot >= w.slots or roll(key <> "here") >= c["present"] do
      nil
    else
      {x0, y0, x1, y1} = w.bounds
      edge = c["edge"]
      ang = roll(key <> "angle") * @tau
      wet = tuple_size(w.water) > 0 and roll(key <> "water") < c["water"]

      {x, y} =
        cond do
          wet ->
            {px, py, r} = elem(w.water, rem(hash32(key <> "pond"), tuple_size(w.water)))
            {px + :math.cos(ang) * (r + 12.0), py + :math.sin(ang) * (r + 12.0)}

          tuple_size(w.things) >= 4 ->
            {tx, ty} = elem(w.things, rem(hash32(key <> "thing"), tuple_size(w.things)))
            {tx + :math.cos(ang) * c["off_thing"], ty + :math.sin(ang) * c["off_thing"]}

          true ->
            {lerp(x0 + edge, x1 - edge, roll(key <> "x")), lerp(y0 + edge, y1 - edge, roll(key <> "y"))}
        end

      x = clamp(x, x0 + edge, x1 - edge)
      y = clamp(y, y0 + edge, y1 - edge)

      if w.secret != nil and dist({x, y}, w.secret) < c["keep_from_secret"] do
        nil
      else
        night = Integer.mod(period_start(w, slot, period), c["day_ms"]) >= div(c["day_ms"], 2)
        %{kind: kind(w, key, wet, night), x: x, y: y, water: wet}
      end
    end
  end

  def wing(_w, _slot, _period), do: nil

  defp lerp(a, b, t), do: a + (b - a) * t

  defp kind(w, key, wet, night) do
    c = @cfg["net"]

    cond do
      only = c["only"][w.world] -> only
      roll(key <> "rare") < c["rare"] ->
        cond do
          roll(key <> "which") < 0.5 -> "wing_glasswing"
          night -> "wing_moonlace"
          true -> "wing_sungold"
        end

      wet and roll(key <> "fly") < c["dragonfly"] -> "wing_dragonfly"
      not night -> "wing_blue"
      roll(key <> "night") < 0.6 -> "wing_moth"
      true -> "wing_light"
    end
  end

  @doc "Where it is at `ms`: `%{x, y, settled}`."
  def flight(w, slot, period, anchor, ms) do
    c = @cfg["net"]
    key = "#{w.world}/#{slot}/#{period}/"
    cycle = c["cycle_s"] * 1.0
    fly = c["fly_s"] * 1.0
    u = (ms - period_start(w, slot, period)) / 1000.0 + roll(key <> "beat") * cycle
    n = Float.floor(u / cycle)
    f = u - n * cycle
    flown = n * fly + min(f, fly)
    a = roll(key <> "p1") * @tau
    b = roll(key <> "p2") * @tau
    d = roll(key <> "p3") * @tau

    %{
      x: anchor.x + 16.0 * :math.sin(flown * 0.9 + a) + 6.0 * :math.sin(flown * 2.3 + b),
      y: anchor.y + 11.0 * :math.sin(flown * 1.3 + d),
      settled: f >= fly
    }
  end

  # ── the hammer ──

  @doc "Every rock of a world: `[%{id, x, y, r, rect}]`."
  def rocks(spec) do
    if off?(spec, "hammer") do
      []
    else
      c = @cfg["hammer"]
      bricks = world_of(spec) in c["brick_worlds"]
      kinds = if bricks, do: c["brick_props"], else: c["prop_rocks"]
      radii = get_in(spec, ["collision", "kind_radius"]) || %{}

      trees =
        if bricks do
          []
        else
          for {[x, y, k | _], i} <- Enum.with_index(spec["trees"] || []), k in c["tree_rocks"],
              do: %{id: "k#{i}", x: x * 1.0, y: y * 1.0, r: (radii[k] || 7.0) * 1.0, rect: nil}
        end

      props =
        for %{"id" => id, "type" => t} = d <- spec["props"] || [], t in kinds, d["interactive"] != true,
            {x, y} <- [pt(d["position"])],
            do: %{id: id, x: x, y: y, r: (d["collision_radius"] || 8.0) * 1.0, rect: nil}

      walls =
        if bricks do
          for {%{"rect" => [x, y, wd, h]}, i} <- Enum.with_index(spec["buildings"] || []),
              do: %{id: "b#{i}", x: x + wd * 0.5, y: y + h * 0.5, r: 0.0, rect: {x * 1.0, y * 1.0, wd * 1.0, h * 1.0}}
        else
          []
        end

      all = trees ++ props ++ walls

      case secret(spec) do
        nil -> all
        {sx, sy} -> Enum.filter(all, &(rock_gap(&1, sx, sy) >= c["keep_from_secret"]))
      end
    end
  end

  @doc "How far (x, y) is from a rock's edge."
  def rock_gap(%{rect: nil} = k, x, y), do: dist({x, y}, {k.x, k.y}) - k.r

  def rock_gap(%{rect: {rx, ry, w, h}}, x, y) do
    dx = Enum.max([rx - x, 0.0, x - (rx + w)])
    dy = Enum.max([ry - y, 0.0, y - (ry + h)])
    :math.sqrt(dx * dx + dy * dy)
  end

  # ── the spade ──

  @doc "What a buried spot has to keep clear of (nil where the spade is off)."
  def spade_world(spec) do
    c = @cfg["spade"]
    b = bounds(spec)

    if b == nil or off?(spec, "spade") do
      nil
    else
      col = spec["collision"] || %{}
      radii = col["kind_radius"] || %{}

      trees =
        Enum.flat_map(spec["trees"] || [], fn
          [x, y, k | _] -> circle(x, y, (radii[k] || 7.0) * 1.0, 14.0)
          [x, y] -> circle(x, y, (col["tree_radius"] || 7.0) * 1.0, 14.0)
        end)

      props = for d <- spec["props"] || [], {x, y} <- [pt(d["position"])], do: {x, y, max((d["collision_radius"] || 8.0) * 1.0, 8.0) + 14.0}
      lands = for %{"position" => [x, y]} <- spec["landmarks"] || [], do: {x * 1.0, y * 1.0, 60.0}

      ponds =
        for pd <- spec["ponds"] || [], {x, y} <- [pt(pd["center"] || pd["position"])],
            do: {x, y, (pd["radius"] || 40) * 1.15 + 16.0}

      secret = with {x, y} <- secret(spec), do: [{x, y, c["keep_from_secret"] * 1.0}], else: (_ -> [])

      segments =
        for(h <- (spec["hedges"] || []) ++ (spec["walls"] || []) ++ (spec["fences"] || []),
          do: segment(h, (h["thickness"] || 28.0) * 0.5 + 14.0)) ++
          for(h <- spec["paths"] || [], do: segment(h, 34.0))

      river = if is_map(spec["river"]), do: [spec["river"]], else: []

      rects =
        for %{"rect" => [x, y, w, h]} <- (spec["buildings"] || []) ++ (spec["plates"] || []) ++ river,
            do: {x - 14.0, y - 14.0, x + w + 14.0, y + h + 14.0}

      shore = spec["shore"] || []

      %{
        world: world_of(spec),
        bounds: b,
        circles: trees ++ props ++ lands ++ ponds ++ secret,
        segments: segments,
        rects: rects,
        rings: if(length(shore) >= 3, do: [Enum.map(shore, &pt/1)], else: [])
      }
    end
  end

  defp circle(_x, _y, r, _pad) when r <= 0, do: []
  defp circle(x, y, r, pad), do: [{x * 1.0, y * 1.0, r + pad}]

  defp segment(%{"from" => from, "to" => to}, r), do: {pt(from), pt(to), r}

  @doc "Whether (x, y) is open ground."
  def open_ground?(w, x, y) do
    {x0, y0, x1, y1} = w.bounds
    p = {x, y}

    x >= x0 + 40.0 and x <= x1 - 40.0 and y >= y0 + 40.0 and y <= y1 - 40.0 and
      not Enum.any?(w.circles, fn {cx, cy, r} -> dist(p, {cx, cy}) < r end) and
      not Enum.any?(w.rects, fn {a, b, c, d} -> x >= a and x <= c and y >= b and y <= d end) and
      not Enum.any?(w.segments, fn {a, b, r} -> off_segment(p, a, b) < r end) and
      Enum.all?(w.rings, &clear_of_ring?(p, &1))
  end

  # neither inside the ring nor within 18 of its edge
  defp clear_of_ring?({x, y} = p, ring) do
    edges = Enum.zip(ring, [List.last(ring) | ring])

    not Enum.any?(edges, fn {a, b} -> off_segment(p, a, b) < 18.0 end) and
      Enum.reduce(edges, false, fn {{px, py}, {qx, qy}}, inside ->
        if (py > y) != (qy > y) and x < (qx - px) * (y - py) / (qy - py) + px, do: not inside, else: inside
      end) == false
  end

  defp off_segment({x, y}, {ax, ay}, {bx, by}) do
    dx = bx - ax
    dy = by - ay
    l = dx * dx + dy * dy
    t = if l > 0.0, do: clamp(((x - ax) * dx + (y - ay) * dy) / l, 0.0, 1.0), else: 0.0
    dist({x, y}, {ax + dx * t, ay + dy * t})
  end

  @doc "The buried spot of cell (cx, cy) on UTC `day`: `{x, y}` or nil."
  def buried(nil, _day, _cx, _cy), do: nil

  def buried(w, day, cx, cy) do
    c = @cfg["spade"]
    cell = c["cell"] * 1.0
    key = "#{w.world}/#{day}/#{cx}/#{cy}/"

    if roll(key <> "here") < c["present"] do
      Enum.find_value(0..(c["tries"] - 1), fn i ->
        x = (cx + 0.08 + 0.84 * roll(key <> "x#{i}")) * cell
        y = (cy + 0.08 + 0.84 * roll(key <> "y#{i}")) * cell
        if open_ground?(w, x, y), do: {x, y}
      end)
    end
  end
end
