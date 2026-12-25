defmodule Server.Items.Net do
  @moduledoc """
  THE NET (docs/shops-kit.md). `i:net:catch` `{slot, period}` -> `caught`, or `missed` with a reason. Where every winged thing is
  comes from `Server.LandSpots` and the shared clock, so this only has to ask: is it there now, settled, near you, and not
  already caught? A caught one is gone for everyone until that slot's next period.
  """
  use Server.ItemHook, use: "net"
  alias Server.{Effects, Harvest, LandFinds, LandSpots}

  @impl true
  def handle("catch", %{"slot" => slot, "period" => period}, ctx) when is_integer(slot) and is_integer(period) do
    cond do
      not holds?(ctx.user_id, "net") or not allowed?(ctx.core, "net") -> []
      not paced(ctx, :swing, 500) -> []
      true -> [{:state, Map.put(ctx.state, :swing, ctx.now)} | swing(slot, period, ctx)]
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp swing(slot, period, ctx) do
    w = LandSpots.net_world(ctx.core)
    cfg = LandSpots.cfg("net")
    node = "net:#{slot}:#{period}"
    now = System.system_time(:millisecond)

    with false <- Harvest.down?(ctx.world_id, node),
         {:ok, wing} <- there(w, cfg, slot, period, now, ctx.pos),
         false <- LandFinds.capped?(ctx.user_id, "net"),
         :ok <- Harvest.take(ctx.world_id, node, cfg["period_ms"]) do
      got = LandFinds.give(ctx.user_id, "net", luck(ctx.user_id, w, wing, slot, period, cfg), 1 + LandFinds.extra(ctx.user_id))

      [{:push, "caught", Map.merge(got, %{slot: slot, period: period})}, {:harvested, node, cfg["period_ms"]}, :inventory]
    else
      {:error, reason} when reason != :gone -> missed(to_string(reason))
      true -> missed(if Harvest.down?(ctx.world_id, node), do: "gone", else: "enough")
      {:error, :gone} -> missed("gone")
    end
  end

  defp missed(reason), do: [{:push, "missed", %{reason: reason}}]

  # There now (or a moment ago, for a swing that took a while to arrive): settled, and within reach.
  defp there(w, cfg, slot, period, now, pos) do
    Enum.reduce_while([now, now - cfg["grace_ms"], now + 500], {:error, :flew}, fn t, acc ->
      with true <- slot >= 0 and slot < w.slots,
           true <- LandSpots.period_of(w, slot, t) == period,
           %{} = wing <- LandSpots.wing(w, slot, period),
           %{settled: true, x: x, y: y} <- LandSpots.flight(w, slot, period, wing, t) do
        if Server.WorldHook.near?(pos, {x, y}, cfg["server_reach"]),
          do: {:halt, {:ok, wing}},
          else: {:cont, {:error, :away}}
      else
        _ -> {:cont, acc}
      end
    end)
  end

  # A lucky meal: now and then a common one turns out to be a rare one of its time of day.
  defp luck(user_id, w, %{kind: kind}, slot, period, cfg) do
    if String.starts_with?(kind, "wing_") and Effects.active?(user_id, "lucky") and :rand.uniform() < cfg["lucky"] do
      night = Integer.mod(LandSpots.period_start(w, slot, period), cfg["day_ms"]) >= div(cfg["day_ms"], 2)
      Enum.random([if(night, do: "wing_moonlace", else: "wing_sungold"), "wing_glasswing"])
    else
      kind
    end
  end
end
