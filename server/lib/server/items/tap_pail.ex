defmodule Server.Items.TapPail do
  @moduledoc """
  TAP AND PAIL: `hang` it on a big old tree, come back in an hour (`fill_s`), and `empty` it: syrup from a broadleaf,
  resin from a pine. It waits, full, as long as you like. Anyone else at a full pail may empty it FOR its owner: the
  owner's share is given at once, here or not (with a line if they're about), and the helper gets a little too.

  Pails are rows (`Server.TapPail`), so they outlive a restart. The tool isn't used up, but each pail out is out: at most
  `max` per player across all worlds. Everyone in a world is told of its pails as they join.
  """
  use Server.ItemHook, use: "tap_pail"
  import Ecto.Query, only: [from: 2]
  alias Server.{Catalog, Friends, Plants, Repo, TapPail, WorldHook}

  @reach 70.0
  @gap 700

  @impl true
  def join(ctx) do
    pails = Repo.all(from(p in TapPail, where: p.world_id == ^to_string(ctx.world_id)))
    [{:push, "pails", %{pails: Enum.map(pails, &view(ctx.core, &1)), mine: mine(ctx.user_id), most: most()}}]
  end

  @impl true
  # (asked again as the world is built, in case the join's telling came before the client was ready for it)
  def handle("look", _payload, ctx), do: if(paced(ctx, :looked, 1000), do: [{:state, %{looked: ctx.now}} | join(ctx)], else: [])

  def handle("hang", %{"node" => node}, ctx) when is_binary(node) and byte_size(node) <= 12 do
    with true <- paced(ctx, :last, @gap) || :wait,
         true <- holds?(ctx.user_id, "tap_pail") || :no_tool,
         true <- allowed?(ctx.core, "tap_pail") || :not_here,
         {:ok, tree} <- Plants.tappable(ctx.core, node),
         true <- WorldHook.near?(ctx.pos, {tree.x, tree.y}, @reach) || :too_far,
         true <- mine(ctx.user_id) < most() || :no_more,
         row = %TapPail{world_id: to_string(ctx.world_id), node: node, owner_id: ctx.user_id, owner_name: ctx.name, gives: tree.gives, hung_at: now()},
         {:ok, pail} <- insert(row) do
      [{:state, %{last: ctx.now}}, {:broadcast, "hung", %{pail: view(ctx.core, pail)}}, {:push, "mine", %{mine: mine(ctx.user_id)}}]
    else
      {:error, reason} -> refused(reason)
      reason -> refused(reason)
    end
  end

  def handle("empty", %{"node" => node}, ctx) when is_binary(node) and byte_size(node) <= 12 do
    where = [world_id: to_string(ctx.world_id), node: node]

    with true <- paced(ctx, :last, @gap) || :wait,
         %TapPail{} = pail <- Repo.get_by(TapPail, where) || :no_pail,
         {:ok, tree} <- Plants.tappable(ctx.core, node),
         true <- WorldHook.near?(ctx.pos, {tree.x, tree.y}, @reach) || :too_far,
         true <- left_ms(pail) == 0 || :not_full,
         # (whoever deletes the row empties it: never twice)
         {1, _} <- Repo.delete_all(from(p in TapPail, where: p.id == ^pail.id)) do
      yield = Catalog.attr("tap_pail", "yield", 2)
      {:ok, total} = give(pail.owner_id, pail.gives, yield, "tap_pail")
      helper? = pail.owner_id != ctx.user_id

      share =
        if helper? do
          n = Catalog.attr("tap_pail", "helper", 1)
          {:ok, have} = give(ctx.user_id, pail.gives, n, "tap_pail_help")
          told = %{name: ctx.name, key: pail.gives, item: Catalog.get(pail.gives)["name"], n: yield, mine: mine(pail.owner_id)}
          Phoenix.PubSub.broadcast(Server.PubSub, Friends.user_topic(pail.owner_id), {:item_push, "tap_pail", "for_you", told})
          %{n: n, total: have}
        else
          %{n: yield, total: total}
        end

      [{:state, %{last: ctx.now}}, {:broadcast, "emptied", %{node: node, by: ctx.user_id}},
       {:push, "got", Map.merge(share, %{key: pail.gives, name: Catalog.get(pail.gives)["name"], for: helper? && pail.owner_name})},
       {:push, "mine", %{mine: mine(ctx.user_id)}}, :inventory]
    else
      {:error, reason} -> refused(reason)
      {0, _} -> []
      reason -> refused(reason)
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp refused(reason), do: [{:push, "refused", %{reason: to_string(reason)}}]

  defp insert(row) do
    row
    |> Ecto.Changeset.change()
    |> Ecto.Changeset.unique_constraint(:node, name: :tap_pails_world_id_node_index)
    |> Repo.insert()
    |> case do
      {:ok, pail} -> {:ok, pail}
      {:error, _} -> {:error, :taken}
    end
  end

  defp view(core, p) do
    {x, y} =
      case Plants.tappable(core, p.node) do
        {:ok, t} -> {t.x, t.y}
        _ -> {nil, nil}
      end

    %{node: p.node, x: x, y: y, owner: p.owner_id, name: p.owner_name, gives: p.gives, left_ms: left_ms(p)}
  end

  defp left_ms(p), do: max(0, p.hung_at + Catalog.attr("tap_pail", "fill_s", 3600) * 1000 - now())

  defp mine(user_id), do: Repo.aggregate(from(p in TapPail, where: p.owner_id == ^user_id), :count)
  defp most, do: Catalog.attr("tap_pail", "max", 3)
  defp now, do: System.system_time(:millisecond)
end
