defmodule Server.Items.PickingPole do
  @moduledoc """
  THE PICKING POLE: `hook` a tree and it's shaken: we decide here what falls (up to `most`, one more if strong; now and then
  an empty nest) and tell you, and the tree is left be for everyone for a while (node `"p<i>"`, apart from felling's
  `"t<i>"`). You catch what you can and `caught` says which; at most what fell is ever given, once. What isn't caught
  rolls away.
  """
  use Server.ItemHook, use: "picking_pole"
  alias Server.{Catalog, Economy, Effects, Harvest, Plants, WorldHook}

  @reach 75.0
  @gap 1200
  @wait_ms 15_000

  @impl true
  def handle("hook", %{"tree" => i}, ctx) when is_integer(i) and i >= 0 do
    with true <- paced(ctx, :last, @gap) || :wait,
         true <- holds?(ctx.user_id, "picking_pole") || :no_tool,
         true <- allowed?(ctx.core, "picking_pole") || :not_here,
         {:ok, {x, y, kind}} <- Plants.shakeable(ctx.core, i),
         true <- WorldHook.near?(ctx.pos, {x, y}, @reach) || :too_far,
         true <- not Harvest.down?(ctx.world_id, Harvest.tree_node(i)) || :no_tree,
         true <- Economy.given_today(ctx.user_id, "picking_pole") < Plants.cfg("shake", "daily") || :enough,
         ms = Plants.cfg("shake", "regrow_s") * 1000,
         :ok <- Harvest.take(ctx.world_id, "p#{i}", ms) do
      drops = drops(ctx, kind)

      [{:state, %{last: ctx.now, fell: %{tree: i, drops: drops, at: ctx.now}}}, {:harvested, "p#{i}", ms},
       {:push, "shaken", %{tree: i, drops: drops}}]
    else
      {:error, :gone} -> [{:push, "refused", %{reason: "gone"}}]
      {:error, reason} -> [{:push, "refused", %{reason: to_string(reason)}}]
      reason -> [{:push, "refused", %{reason: to_string(reason)}}]
    end
  end

  def handle("caught", %{"tree" => i, "got" => got}, ctx) when is_list(got) do
    case Map.get(ctx.state, :fell) do
      %{tree: ^i, drops: drops, at: at} when ctx.now - at <= @wait_ms ->
        keys = got |> Enum.filter(&is_integer/1) |> Enum.uniq() |> Enum.filter(&(&1 >= 0 and &1 < length(drops))) |> Enum.map(&Enum.at(drops, &1))

        items =
          for {key, n} <- Enum.frequencies(keys) do
            {:ok, total} = give(ctx.user_id, key, n, "picking_pole")
            %{key: key, name: Catalog.get(key)["name"], n: n, total: total}
          end

        [{:state, Map.delete(ctx.state, :fell)}] ++ if(items == [], do: [], else: [{:push, "got", %{items: items}}, :inventory])

      _ ->
        []
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp drops(ctx, kind) do
    most = Catalog.attr("picking_pole", "most", 3)
    n = :rand.uniform(most) + if(Effects.active?(ctx.user_id, "strong"), do: 1, else: 0)
    drops = List.duplicate(Plants.falls(ctx.core, kind), n)
    odds = Catalog.attr("picking_pole", if(Effects.active?(ctx.user_id, "lucky"), do: "nest_odds_lucky", else: "nest_odds"), 25)
    if :rand.uniform(odds) == 1, do: List.replace_at(drops, -1, "empty_nest"), else: drops
  end
end
