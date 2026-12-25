defmodule Server.Items.Magnet do
  @moduledoc """
  THE MAGNET ON A STRING: `i:magnet:start` lowers it into the water by you; `i:magnet:clamp` says you closed it
  on something (the feeling for the tug is the client's). The server decides what comes up, and that stretch of
  bottom is worked over for a while for everyone.
  """
  use Server.ItemHook, use: "magnet"
  alias Server.{Catalog, Effects, Harvest, Tackle}
  alias Server.Items.WaterTool

  # A magnet has to sink and swing before anything can catch.
  @min_ms 1_200
  @gap_ms 1_500

  @doc "What's lying down there: `[{key, weight}]`."
  def table(lucky) do
    l = if lucky, do: 1.4, else: 1.0
    [{"cog", 36.0}, {"old_key", 30.0}, {"small_bell", 20.0 * l}, {"old_coin", 14.0 * l}]
  end

  @impl true
  def handle("start", _payload, ctx) do
    with :ok <- WaterTool.check(ctx, "magnet", "magnet"),
         true <- paced(ctx, :started, @gap_ms) || {:error, "too_soon"},
         node = WaterTool.cell("magnet", ctx.pos),
         false <- Harvest.down?(ctx.world_id, node) && {:error, "worked_over"} do
      [{:state, ctx.state |> Map.put(:started, ctx.now) |> Map.put(:line, %{at: ctx.now, node: node})}]
    else
      {:error, reason} -> [{:push, "refused", %{reason: reason}}]
    end
  end

  def handle("clamp", _payload, ctx) do
    min_ms = Application.get_env(:server, __MODULE__, [])[:min_ms] || @min_ms
    line = Map.get(ctx.state, :line)
    spent = {:state, Map.delete(ctx.state, :line)}

    with %{at: at, node: node} <- line || {:error, "no_line"},
         true <- ctx.now - at >= min_ms || {:error, "too_soon"},
         :ok <- WaterTool.check(ctx, "magnet", "magnet"),
         true <- Tackle.more_today?(ctx.user_id, "magnet") || {:error, "enough"},
         ms = Catalog.attr("magnet", "worked_s", 240) * 1000,
         :ok <- Harvest.take(ctx.world_id, node, ms) do
      key = WaterTool.pick(table(Effects.active?(ctx.user_id, "lucky")), :rand.uniform())
      give(ctx.user_id, key, 1, "magnet")
      [spent, {:harvested, node, ms}, {:push, "found", WaterTool.found(key)}, :inventory]
    else
      {:error, :gone} -> [spent, {:push, "refused", %{reason: "worked_over"}}]
      {:error, reason} -> [spent, {:push, "refused", %{reason: reason}}]
    end
  end

  def handle(_event, _payload, _ctx), do: []
end
