defmodule Server.Items.Shears do
  @moduledoc """
  SHEARS: `snip` a reed, a flower, a fern or a bramble (`Server.Plants.snip/3`). The client runs the blades down the stem
  and says so when they reach the bottom; here we check you have them, you're beside it, and it hasn't been cut lately, then
  give what it is. It's cut for everyone until it grows back (node `"cut:<node>"`, shared like a felled tree).
  """
  use Server.ItemHook, use: "shears"
  alias Server.{Catalog, DayClock, Economy, Effects, Harvest, Plants, WorldHook}

  @reach 70.0
  @gap 900

  @impl true
  def handle("snip", %{"node" => node}, ctx) when is_binary(node) and byte_size(node) <= 64 do
    with true <- paced(ctx, :last, @gap) || :wait,
         true <- holds?(ctx.user_id, "shears") || :no_tool,
         true <- allowed?(ctx.core, "shears") || :not_here,
         {key, at} <- Plants.snip(ctx.core, node, DayClock.today()) || :no_plant,
         true <- not (String.starts_with?(node, "t") and Harvest.down?(ctx.world_id, node)) || :no_plant,
         true <- WorldHook.near?(ctx.pos, at, @reach) || :too_far,
         true <- Economy.given_today(ctx.user_id, "shears") < Plants.cfg("shears", "daily") || :enough,
         ms = Plants.cfg("shears", "regrow_s") * 1000,
         :ok <- Harvest.take(ctx.world_id, "cut:" <> node, ms) do
      n = Catalog.attr("shears", "yield", 1) + if(Effects.active?(ctx.user_id, "strong"), do: 1, else: 0)
      {:ok, total} = give(ctx.user_id, key, n, "shears")

      [{:state, %{last: ctx.now}}, {:harvested, "cut:" <> node, ms},
       {:push, "cut", %{node: node, key: key, name: Catalog.get(key)["name"], n: n, total: total}}, :inventory]
    else
      {:error, :gone} -> [{:push, "refused", %{node: node, reason: "gone"}}]
      reason -> [{:push, "refused", %{node: node, reason: to_string(reason)}}]
    end
  end

  def handle(_event, _payload, _ctx), do: []
end
