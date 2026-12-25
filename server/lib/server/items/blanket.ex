defmodule Server.Items.Blanket do
  @moduledoc """
  THE PICNIC BLANKET: `i:blanket:spread` `{at}` lays it on open ground for everyone in the world; `fold` takes it up.
  One each, for `minutes`, and it goes when you leave (your next arrival takes it up, and a newcomer is only told of
  blankets whose owner is here). It can't lie on water, anything solid, by a way out, or over another blanket. Kept in
  `Server.Lamps` as "blanket:<owner>:<x>:<y>".
  """
  use Server.ItemHook, use: "blanket"
  alias Server.{AmbientPals, Catalog, Lamps, Water}

  @gap_ms 1_000
  # A way out stays clear this far round.
  @portal_clear 70.0

  defp attr(name, default), do: Catalog.attr("picnic_blanket", name, default)
  defp size, do: {attr("width", 64), attr("height", 44)}

  @doc "Why a blanket can't be laid at `{x, y}` in this world, or nil. `others` is where other blankets lie."
  def blocked(core, {x, y}, others) do
    {w, h} = size()

    cond do
      water?(core, x, y, h / 2) -> "water"
      Enum.any?(others, fn {ox, oy} -> abs(ox - x) < w and abs(oy - y) < h end) -> "blanket"
      Enum.any?(ways_out(core), fn {px, py} -> (px - x) ** 2 + (py - y) ** 2 < @portal_clear ** 2 end) -> "portal"
      solid?(core, x, y, w, h) -> "solid"
      true -> nil
    end
  end

  # (a tidal world's water moves: the client's own look at it is taken there)
  defp water?(%{"tide" => t}, _x, _y, _r) when is_map(t), do: false
  defp water?(core, x, y, r), do: Water.near?(core, [x, y], r)

  # Anything solid under the cloth: its middle and both halves, a little generous to the player.
  defp solid?(core, x, y, w, h) do
    points = [{x, y}, {x - w / 4, y}, {x + w / 4, y}]

    Enum.any?(AmbientPals.obstacles(core), fn
      %{c: {cx, cy}, r: r} -> Enum.any?(points, fn {px, py} -> (px - cx) ** 2 + (py - cy) ** 2 < (r + h / 4) ** 2 end)
      %{a: a, b: b, r: r} -> Enum.any?(points, &(seg_dist2(&1, a, b) < (r + h / 4) ** 2))
      _ -> false
    end)
  end

  defp seg_dist2({px, py}, {ax, ay}, {bx, by}) do
    {dx, dy} = {bx - ax, by - ay}
    len2 = dx * dx + dy * dy
    t = if len2 == 0, do: 0.0, else: max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / len2))
    (ax + t * dx - px) ** 2 + (ay + t * dy - py) ** 2
  end

  defp ways_out(core) do
    for %{} = p <- List.wrap(core["portals"]) ++ List.wrap(core["gateway"]),
        [x, y] <- [p["position"] || p["at"]],
        do: {x, y}
  end

  @doc "The blankets lying in a world: `[%{by, x, y, left_ms}]`."
  def lying(world_id) do
    for %{id: "blanket:" <> rest, left_ms: left} <- Lamps.lit(world_id),
        [by, x, y] <- [String.split(rest, ":")] do
      %{by: by, x: String.to_integer(x), y: String.to_integer(y), left_ms: left}
    end
  end

  # The ones whose owner is in this world now; the rest are taken up.
  defp kept(world_id) do
    here = Server.Presence.list("world:" <> world_id)

    Enum.filter(lying(world_id), fn b ->
      keep = Map.has_key?(here, b.by)
      unless keep, do: lift(world_id, b.by)
      keep
    end)
  end

  defp lift(world_id, by) do
    for %{by: ^by, x: x, y: y} <- lying(world_id), do: Lamps.light(world_id, "blanket:#{by}:#{x}:#{y}", 0)
  end

  @impl true
  def handle("spread", %{"at" => [x, y]}, ctx) when is_number(x) and is_number(y) do
    {x, y} = {round(x), round(y)}
    others = for b <- kept(ctx.world_id), b.by != ctx.user_id, do: {b.x, b.y}

    with true <- allowed?(ctx.core, "blanket") || "not_here",
         true <- paced(ctx, :last, @gap_ms) || "too_soon",
         true <- Server.WorldHook.near?(ctx.pos, {x, y}, attr("reach", 90)) || "away",
         true <- holds?(ctx.user_id, "picnic_blanket") || "none",
         nil <- blocked(ctx.core, {x, y}, others) do
      lift(ctx.world_id, ctx.user_id)
      ms = attr("minutes", 20) * 60_000
      Lamps.light(ctx.world_id, "blanket:#{ctx.user_id}:#{x}:#{y}", ms)

      [{:state, Map.put(ctx.state, :last, ctx.now)},
       {:broadcast, "spread", %{by: ctx.user_id, x: x, y: y, left_ms: ms}}]
    else
      reason -> [{:push, "refused", %{reason: reason}}]
    end
  end

  def handle("fold", _payload, ctx) do
    lift(ctx.world_id, ctx.user_id)
    [{:broadcast, "folded", %{by: ctx.user_id}}]
  end

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx) do
    # (we left and came back: what we'd spread is taken up)
    mine = Enum.any?(lying(ctx.world_id), &(&1.by == ctx.user_id))
    if mine, do: lift(ctx.world_id, ctx.user_id)

    case Enum.reject(kept(ctx.world_id), &(&1.by == ctx.user_id)) do
      [] -> []
      list -> [{:push, "blankets", %{blankets: list}}]
    end
    |> Kernel.++(if mine, do: [{:broadcast_from, "folded", %{by: ctx.user_id}}], else: [])
  end
end
