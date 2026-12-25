defmodule Server.Plants do
  @moduledoc """
  THE PLANT TOOLS' rules (shears, picking pole, tap and pail, watering can), pure: what in a world can be snipped, shaken or
  tapped, and where the little tufts come up today. The data is `priv/plants.json`, a copy of the client's
  `gates-of-elyra/data/plants.json`; the client's twin of the rules is `PlantRules`, held to the same vectors
  (`gates-of-elyra/tests/world_fixtures/plant_vectors.json`).

  A NODE is what's cut: `"t<i>"` (the spec's tree i), `"g<day>_<cx>_<cy>"` (a tuft) or a prop's id.
  """
  import Bitwise
  alias Server.Harvest

  @file_path Path.join(__DIR__, "../../priv/plants.json")
  @external_resource @file_path
  @cfg @file_path |> File.read!() |> Jason.decode!()
  @mask 0xFFFFFFFF

  def cfg, do: @cfg
  def cfg(a, b), do: get_in(@cfg, [a, b])

  defp world(core), do: to_string((is_map(core) && core["world_id"]) || "")

  # ── tufts ──

  @doc "FNV-1a, stirred: the same number here and in the client."
  def hash(s) do
    h = for <<b <- s>>, reduce: 2_166_136_261, do: (acc -> band(bxor(acc, b) * 16_777_619, @mask))
    h = bxor(h, bsr(h, 15))
    h = band(h * 0x2C1B3C6D, @mask)
    bxor(h, bsr(h, 12))
  end

  @doc "Today's tufts in a world: `[%{id, x, y, kind}]` ([] where there are none)."
  def tufts(core, day) do
    with %{"cell" => cell} <- cfg("tufts", "worlds")[world(core)],
         %{"min" => [x0, y0], "max" => [x1, y1]} <- core["bounds"] do
      for cy <- 0..(ceil((y1 - y0) / cell) - 1), cx <- 0..(ceil((x1 - x0) / cell) - 1), t = tuft(core, day, cx, cy), do: t
    else
      _ -> []
    end
  end

  @doc "The tuft in one cell today, or nil."
  def tuft(core, day, cx, cy) do
    with %{"cell" => cell, "kinds" => kinds} <- cfg("tufts", "worlds")[world(core)],
         %{"min" => [x0, y0], "max" => [_, _]} <- core["bounds"],
         true <- cx >= 0 and cy >= 0 and cx < 100 and cy < 100 do
      Enum.find_value(0..3, fn try_n ->
        key = "#{world(core)}|#{day}|#{cx}|#{cy}|#{try_n}"
        x = trunc(x0) + cx * cell + rem(hash(key <> "|x"), cell)
        y = trunc(y0) + cy * cell + rem(hash(key <> "|y"), cell)

        if open?(core, x, y) do
          %{id: "g#{day}_#{cx}_#{cy}", x: x, y: y, kind: Enum.at(kinds, rem(hash(key <> "|k"), length(kinds)))}
        end
      end)
    else
      _ -> nil
    end
  end

  # Whether a tuft may stand at (x, y): in the world, on the ground, clear of everything that matters.
  defp open?(core, x, y) do
    %{"min" => [x0, y0], "max" => [x1, y1]} = core["bounds"]

    x > x0 + 40 and x < x1 - 40 and y > y0 + 40 and y < y1 - 40 and
      clear?([core["player_spawn"]], x, y, 80) and
      clear?(at(core["portals"]), x, y, 60) and
      clear?([get_in(core, ["secret", "position"])], x, y, 200) and
      not Enum.any?(List.wrap(core["ponds"]) ++ List.wrap(core["pond"]), &pond?(&1, x, y)) and
      not river?(core["river"], x, y) and
      clear?(core["trees"] || [], x, y, 30) and
      clear?(at(core["landmarks"]), x, y, 90) and
      clear?(at(core["props"]), x, y, 40) and
      clear?(at(core["pickups"]), x, y, 30) and
      not Enum.any?(core["paths"] || [], &on_path?(&1, x, y)) and
      ground?(core["sky"], x, y)
  end

  defp at(list), do: for(%{"position" => p} <- List.wrap(list), do: p)

  defp clear?(points, x, y, r) do
    not Enum.any?(points, fn
      [px, py | _] -> (px - x) * (px - x) + (py - y) * (py - y) <= r * r
      _ -> false
    end)
  end

  defp pond?(%{"center" => [px, py]} = p, x, y) do
    r = (p["radius"] || 0) + 18
    (px - x) * (px - x) + (py - y) * (py - y) <= r * r
  end

  defp pond?(_, _, _), do: false

  defp river?(%{"rect" => [rx, ry, w, h]}, x, y), do: x > rx - 10 and x < rx + w + 10 and y > ry - 10 and y < ry + h + 10
  defp river?(_, _, _), do: false

  defp on_path?(%{"from" => [ax, ay], "to" => [bx, by]}, x, y) do
    {dx, dy} = {bx - ax, by - ay}
    len = dx * dx + dy * dy
    t = if len > 0, do: max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / len)), else: 0.0
    {ex, ey} = {ax + dx * t - x, ay + dy * t - y}
    ex * ex + ey * ey <= 22 * 22
  end

  defp on_path?(_, _, _), do: false

  # A sky world: on an island, with a little turf to spare on every side.
  defp ground?(%{"islands" => islands}, x, y) do
    Enum.all?([{0, 0}, {20, 0}, {-20, 0}, {0, 20}, {0, -20}], fn {ox, oy} ->
      Enum.any?(islands, &inside?(&1["poly"] || [], x + ox, y + oy))
    end)
  end

  defp ground?(_, _, _), do: true

  defp inside?([], _x, _y), do: false

  defp inside?(poly, x, y) do
    [last | _] = Enum.reverse(poly)

    {_, inside} =
      Enum.reduce(poly, {last, false}, fn [ax, ay] = a, {[bx, by], inside} ->
        cross = ay > y != by > y and x < (bx - ax) * (y - ay) / (by - ay) + ax
        {a, inside != cross}
      end)

    inside
  end

  # ── the shears ──

  @doc "What snipping `node` would give here, and where it stands: `{item key, {x, y}}`, or nil."
  def snip(core, node, day) when is_map(core) and is_binary(node) do
    cond do
      world(core) in cfg("shears", "worlds_off") -> nil
      node =~ ~r/^t\d{1,5}$/ -> snip_tree(core, String.to_integer(binary_part(node, 1, byte_size(node) - 1)))
      node =~ ~r/^g\d+_\d+_\d+$/ -> snip_tuft(core, node, day)
      true -> snip_prop(core, node)
    end
  end

  def snip(_, _, _), do: nil

  defp snip_tree(core, i) do
    with {x, y, kind} <- Harvest.tree(core, i), key when key != nil <- cfg("shears", "trees")[kind] do
      {key, {x, y}}
    else
      _ -> nil
    end
  end

  defp snip_tuft(core, "g" <> rest = node, day) do
    [d, cx, cy] = rest |> String.split("_") |> Enum.map(&String.to_integer/1)

    case d == day && tuft(core, day, cx, cy) do
      %{id: ^node} = t -> {cfg("tufts", "gives")[t.kind], {t.x, t.y}}
      _ -> nil
    end
  end

  defp snip_prop(core, id) do
    with %{"type" => type, "position" => [x, y]} <- Enum.find(core["props"] || [], &(is_map(&1) and &1["id"] == id)),
         key when key != nil <- cfg("shears", "props")[type] do
      {key, {x, y}}
    else
      _ -> nil
    end
  end

  # ── the picking pole ──

  @doc "Whether this world's trees may be shaken: where the axe may fell, and a few more (the Vale)."
  def shaking?(core), do: Harvest.chopping_allowed?(core) or world(core) in cfg("shake", "also_in")

  @doc "A tree that can be hooked: `{:ok, {x, y, kind}}` or `{:error, reason}`."
  def shakeable(core, i) do
    with true <- shaking?(core) || {:error, :not_here},
         {_, _, kind} = t <- Harvest.tree(core, i) || {:error, :no_tree},
         true <- (Harvest.wood_kind?(kind) and kind not in cfg("shake", "skip") and not String.starts_with?(kind, "ru_") and
                    not String.starts_with?(kind, "ll_")) || {:error, :not_a_tree} do
      {:ok, t}
    end
  end

  @doc "What falls from a tree of this kind in this world."
  def falls(core, kind) do
    cond do
      kind in cfg("shake", "cones") -> "big_cone"
      kind in cfg("shake", "fruit") or kind in (cfg("shake", "fruit_in")[world(core)] || []) -> "apple"
      true -> "hazelnut"
    end
  end

  # ── tap and pail ──

  @doc """
  A big old tree a pail can hang on: node `"t<i>"` (a large kind) or `"l<i>"` (a great tree among the landmarks).
  `{:ok, %{x, y, kind, gives}}` or `{:error, reason}`.
  """
  def tappable(core, node) when is_binary(node) do
    with true <- (is_map(core) and world(core) not in cfg("tap", "worlds_off") and shaking?(core)) || {:error, :not_here},
         {x, y, kind} <- big_tree(core, node) || {:error, :no_tree} do
      {:ok, %{x: x, y: y, kind: kind, gives: if(kind in cfg("tap", "pines"), do: "resin", else: "syrup")}}
    end
  end

  def tappable(_, _), do: {:error, :no_tree}

  defp big_tree(core, "t" <> i) do
    kinds = cfg("tap", "kinds") ++ (cfg("tap", "kinds_in")[world(core)] || [])

    with {n, ""} <- Integer.parse(i), {_, _, kind} = t <- Harvest.tree(core, n), true <- kind in kinds do
      t
    else
      _ -> nil
    end
  end

  defp big_tree(core, "l" <> i) do
    with {n, ""} when n >= 0 <- Integer.parse(i),
         %{"position" => [x, y]} = l <- Enum.at(core["landmarks"] || [], n),
         kind = l["type"] || "great_tree",
         true <- kind in cfg("tap", "great") do
      {x, y, kind}
    else
      _ -> nil
    end
  end

  defp big_tree(_, _), do: nil

  # ── the flowers ──

  @doc "Whether flowers come up in this world."
  def flowers?(core), do: is_map(core) and world(core) not in cfg("flowers", "worlds_off")

  # ── a day's gathering ──

  @doc "How many of anything a player has had from `source` today (UTC), from the ledger."
  def had_today(user_id, source) do
    import Ecto.Query, only: [from: 2]
    since = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000])

    from(l in Server.LedgerEntry,
      where: l.to_user == ^user_id and l.inserted_at >= ^since and fragment("?->>'source' = ?", l.context, ^source),
      select: coalesce(sum(l.amount), 0)
    )
    |> Server.Repo.one()
    |> case do
      %Decimal{} = d -> Decimal.to_integer(d)
      n -> n
    end
  end
end
