defmodule Server.Items.Pan do
  @moduledoc """
  THE PANNING DISH: `i:pan:start` at the water's edge, then `i:pan:done` with how well it was swirled (`score`,
  0..1: the client's own claim, so it only nudges the odds). The server decides what's left in the pan: often a
  bead, sometimes gold or a gem chip, sometimes only sand. A find works the spot over for a while for everyone;
  sand leaves it be, so "try again" means it.
  """
  use Server.ItemHook, use: "pan"
  alias Server.{Catalog, Effects, Harvest, Tackle}
  alias Server.Items.WaterTool

  # A round is about five seconds; anything quicker than this wasn't one.
  @min_ms 4_000
  # At least this long between starting two rounds.
  @gap_ms 1_500

  @doc "What can be in the pan: `[{key or nil (only sand), weight}]` for a swirl this good (0..1)."
  def table(score, lucky) do
    s = min(max(score * 1.0, 0.0), 1.0)
    l = if lucky, do: 1.35, else: 1.0

    [{nil, 42.0 - 30.0 * s}, {"bead", 26.0 * l}, {"gold_fleck", (12.0 + 20.0 * s) * l}, {"gem_chip", (2.0 + 6.0 * s) * l}]
  end

  @impl true
  def handle("start", _payload, ctx) do
    with :ok <- WaterTool.check(ctx, "pan", "pan"),
         true <- paced(ctx, :started, @gap_ms) || {:error, "too_soon"},
         node = WaterTool.cell("pan", ctx.pos),
         false <- Harvest.down?(ctx.world_id, node) && {:error, "panned_out"} do
      [{:state, ctx.state |> Map.put(:started, ctx.now) |> Map.put(:round, %{at: ctx.now, node: node})}]
    else
      {:error, reason} -> [{:push, "refused", %{reason: reason}}]
    end
  end

  def handle("done", payload, ctx) do
    min_ms = Application.get_env(:server, __MODULE__, [])[:min_ms] || @min_ms
    round = Map.get(ctx.state, :round)
    score = if is_number(payload["score"]), do: payload["score"], else: 0.0
    spent = {:state, Map.delete(ctx.state, :round)}

    with %{at: at, node: node} <- round || {:error, "no_round"},
         true <- ctx.now - at >= min_ms || {:error, "too_soon"},
         :ok <- WaterTool.check(ctx, "pan", "pan"),
         false <- Harvest.down?(ctx.world_id, node) && {:error, "panned_out"},
         true <- Tackle.more_today?(ctx.user_id, "pan") || {:error, "enough"} do
      case WaterTool.pick(table(score, Effects.active?(ctx.user_id, "lucky")), :rand.uniform()) do
        nil ->
          [spent, {:push, "sand", %{}}]

        key ->
          ms = Catalog.attr("pan", "worked_s", 240) * 1000

          case Harvest.take(ctx.world_id, node, ms) do
            :ok ->
              give(ctx.user_id, key, 1, "pan")
              [spent, {:harvested, node, ms}, {:push, "found", WaterTool.found(key)}, :inventory]

            {:error, :gone} ->
              [spent, {:push, "refused", %{reason: "panned_out"}}]
          end
      end
    else
      {:error, reason} -> [spent, {:push, "refused", %{reason: reason}}]
    end
  end

  def handle(_event, _payload, _ctx), do: []
end
