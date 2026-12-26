defmodule Server.Items.Eat do
  @moduledoc """
  FOOD AND BREWS (priv/items/table.json). `i:eat:eat` with `key`: one is taken from your bag and its effect
  (`attrs.effect` for `attrs.minutes`, Server.Effects) starts. An item with `attrs.share` is for everybody near you
  too (`attrs.reach` px, not blocked either way, nothing else at work in them): the server decides who.

  What everybody in the world hears: `fed` (who ate, what, and `to`, who it was shared with), so friends see it and
  each screen knows who has what. A newcomer gets `who` (everyone here with something going, themselves included),
  and the others hear a `who` for the newcomer.
  """
  use Server.ItemHook, use: "eat"
  alias Server.{Catalog, Economy, Effects, Friends, Hotbar, World, WorldHook}

  # Between one player's bites (ms): a calm pace, not a flood.
  @gap_ms 2_000
  @reach 80

  @doc "What eating this does: `{:ok, kind, ms, share_reach or nil}`, or `:error` for anything that isn't food."
  def recipe(key) when is_binary(key) do
    with %{"use" => "eat", "attrs" => %{"effect" => kind, "minutes" => minutes} = a} <- Catalog.get(key),
         true <- kind in Effects.kinds() do
      {:ok, kind, round(minutes * 60_000), if(a["share"], do: a["reach"] || @reach)}
    else
      _ -> :error
    end
  end

  def recipe(_), do: :error

  @doc "Who is near enough to share with: of `snapshot` (the world's), everyone but `me` within `reach` of `pos`."
  def near(snapshot, me, [x, y], reach) when is_number(x) and is_number(y) do
    for {id, t} <- snapshot, id != me, WorldHook.near?(t["p"], {x, y}, reach), do: id
  end

  def near(_snapshot, _me, _pos, _reach), do: []

  @impl true
  def handle("eat", %{"key" => key}, ctx) do
    with {:ok, kind, ms, share} <- recipe(key),
         true <- allowed?(ctx.core, "eat") || {:error, "not_here"},
         true <- paced(ctx, :ate, @gap_ms) || {:error, "too_soon"},
         {:ok, left} <- take(ctx.user_id, Catalog.id(key)) do
      Effects.start(ctx.user_id, kind, ms)

      to =
        if share do
          for id <- near(World.snapshot(ctx.world_id), ctx.user_id, ctx.pos, share),
              Effects.current(id) == nil,                       # (a slice of pie never takes the place of a brew they chose)
              not Friends.blocked_either_way?(ctx.user_id, id) do
            Effects.start(id, kind, ms)
            id
          end
        else
          []
        end

      item = Catalog.get(key)

      fed = %{by: ctx.user_id, name: ctx.name, key: key, item: item["name"], verb: item["attrs"]["verb"], effect: kind,
              left_ms: ms, to: to}

      [{:state, Map.put(ctx.state, :ate, ctx.now)}, {:broadcast, "fed", fed}, :inventory] ++
        if(left == 0, do: [:hotbar], else: [])
    else
      :error -> [{:push, "refused", %{reason: "not_food"}}]
      {:error, reason} -> [{:push, "refused", %{reason: to_string(reason)}}]
    end
  end

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx) do
    mine = entry(ctx.user_id)
    others = for id <- Map.keys(World.snapshot(ctx.world_id)), id != ctx.user_id, e = entry(id), do: e
    list = mine_list(mine) ++ others

    if(list == [], do: [], else: [{:push, "who", %{list: list}}]) ++
      if(mine, do: [{:broadcast_from, "who", %{list: [mine]}}], else: [])
  end

  defp mine_list(nil), do: []
  defp mine_list(mine), do: [mine]

  defp entry(user_id) do
    case Effects.current(user_id) do
      nil -> nil
      %{kind: kind, left_ms: left} -> %{id: user_id, effect: kind, left_ms: left}
    end
  end

  # One out of your bag (the sink); the last one leaves the hotbar. `{:ok, left}` or `{:error, "none"}`.
  defp take(user_id, item_id) do
    case Economy.consume(user_id, item_id, 1, txn_type: "consume", context: %{"source" => "eat"}) do
      {:ok, left} ->
        if left == 0, do: Hotbar.remove(user_id, item_id)
        {:ok, left}

      {:error, _} ->
        {:error, "none"}
    end
  end
end
