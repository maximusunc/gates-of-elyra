defmodule Server.Items.Spade do
  @moduledoc """
  THE SPADE (docs/shops-kit.md). `i:spade:dig`: dig where you stand. A buried spot of today's (`Server.LandSpots.buried/4`)
  within reach that you haven't dug yet gives something up: `found`; anywhere else is `empty`, which costs nothing. One find
  per spot per player a day, remembered in `Server.Harvest` under a key of the player's own (never pushed to anyone else);
  `dug` tells a newcomer which of today's they've already had.
  """
  use Server.ItemHook, use: "spade"
  alias Server.{DayClock, Effects, Harvest, LandFinds, LandSpots}

  @impl true
  def join(ctx) do
    case Harvest.down(key(ctx)) do
      [] -> []
      list -> [{:push, "dug", %{spots: Enum.map(list, & &1.id)}}]
    end
  end

  @impl true
  def handle("dig", _payload, ctx) do
    cfg = LandSpots.cfg("spade")

    cond do
      not holds?(ctx.user_id, "spade") or not allowed?(ctx.core, "spade") -> []
      not paced(ctx, :dig, cfg["dig_gap_ms"]) -> []
      true -> [{:state, Map.put(ctx.state, :dig, ctx.now)} | dig(cfg, ctx)]
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp key(ctx), do: "dig|#{ctx.world_id}|#{ctx.user_id}"

  defp dig(cfg, ctx) do
    day = DayClock.today()

    case spot_at(LandSpots.spade_world(ctx.core), day, ctx.pos, cfg) do
      nil ->
        [{:push, "empty", %{}}]

      {cx, cy, {x, y}} ->
        node = "#{day}:#{cx}:#{cy}"

        cond do
          Harvest.down?(key(ctx), node) -> [{:push, "empty", %{spot: node}}]
          LandFinds.capped?(ctx.user_id, "spade") -> [{:push, "enough", %{}}]
          Harvest.take(key(ctx), node, 86_400_000) != :ok -> [{:push, "empty", %{spot: node}}]
          true ->
            got = LandFinds.give(ctx.user_id, "spade", pick(ctx.user_id, cfg), 1 + LandFinds.extra(ctx.user_id))
            [{:push, "found", Map.merge(got, %{spot: node, at: [x, y]})}, :inventory]
        end
    end
  end

  # The buried spot under your feet: `{cx, cy, {x, y}}`, or nil.
  defp spot_at(nil, _day, _pos, _cfg), do: nil

  defp spot_at(w, day, [px, py], cfg) when is_number(px) and is_number(py) do
    cell = cfg["cell"]
    {hx, hy} = {floor(px / cell), floor(py / cell)}

    Enum.find_value(for(cx <- (hx - 1)..(hx + 1), cy <- (hy - 1)..(hy + 1), do: {cx, cy}), fn {cx, cy} ->
      with {x, y} <- LandSpots.buried(w, day, cx, cy),
           true <- Server.WorldHook.near?([px, py], {x, y}, cfg["server_reach"]),
           do: {cx, cy, {x, y}},
           else: (_ -> nil)
    end)
  end

  defp spot_at(_w, _day, _pos, _cfg), do: nil

  defp pick(user_id, cfg) do
    lucky = Effects.active?(user_id, "lucky")
    finds = for [k, w] <- cfg["finds"], do: {k, if(lucky and k == "locket", do: cfg["lucky_locket"], else: w)}
    at = :rand.uniform() * Enum.sum(Enum.map(finds, &elem(&1, 1)))

    Enum.reduce_while(finds, at, fn {k, w}, left ->
      if left <= w, do: {:halt, k}, else: {:cont, left - w}
    end)
  end
end
