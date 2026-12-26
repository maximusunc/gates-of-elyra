defmodule Server.Water do
  @moduledoc """
  WHERE THE WATER IS, roughly, for the water tools: the server's loose copy of the client's `FishingWater` (the
  spec's `pond` / `ponds`, `river`, `shore`, and the holes in a frozen lake), generous by `slack` px so an honest
  player at any bank is never refused. A world with a tide has water that moves, so it is taken on trust there.
  """

  # A pond's drawn bank wobbles out past its nominal radius.
  @bank 1.25

  @doc "Whether `pos` ([x, y]) is at, or within `slack` px of, water in this world."
  def near?(core, [x, y], slack) when is_map(core) and is_number(x) and is_number(y) do
    fishing = core["fishing"]

    cond do
      # A world that names its holes has no other water (and Server.Fishing knows how near is near enough).
      is_map(fishing) and match?([_ | _], fishing["holes"]) -> Server.Fishing.at_hole?(core, [x, y])
      is_map(core["tide"]) -> true
      true -> pond?(core, x, y, slack) or river?(core["river"], x, y, slack) or shore?(core["shore"], x, y, slack)
    end
  end

  def near?(_core, _pos, _slack), do: false

  defp pond?(core, x, y, slack) do
    Enum.any?([core["pond"] | List.wrap(core["ponds"])], fn
      %{"center" => [cx, cy], "radius" => r} -> dist2(x, y, cx, cy) <= (r * @bank + slack) ** 2
      _ -> false
    end)
  end

  defp river?(%{"rect" => [rx, ry, w, h]}, x, y, slack),
    do: x >= rx - slack and x <= rx + w + slack and y >= ry - slack and y <= ry + h + slack

  defp river?(_, _, _, _), do: false

  # An authored outline (Stillglass): inside it, or near one of its points or edges.
  defp shore?(points, x, y, slack) when is_list(points) and length(points) > 2 do
    pts = for [px, py] <- points, do: {px, py}
    edges = Enum.zip(pts, tl(pts) ++ [hd(pts)])

    Enum.any?(edges, &(edge_dist2(x, y, &1) <= slack * slack)) or
      rem(Enum.count(edges, &crosses?(x, y, &1)), 2) == 1
  end

  defp shore?(%{"points" => p}, x, y, slack), do: shore?(p, x, y, slack)
  defp shore?(_, _, _, _), do: false

  defp crosses?(x, y, {{ax, ay}, {bx, by}}),
    do: ay > y != by > y and x < (bx - ax) * (y - ay) / (by - ay) + ax

  defp edge_dist2(x, y, {{ax, ay}, {bx, by}}) do
    {dx, dy} = {bx - ax, by - ay}
    len2 = dx * dx + dy * dy
    t = if len2 == 0, do: 0.0, else: max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / len2))
    dist2(x, y, ax + dx * t, ay + dy * t)
  end

  defp dist2(x, y, cx, cy), do: (x - cx) * (x - cx) + (y - cy) * (y - cy)
end
