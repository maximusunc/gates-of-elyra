defmodule Server.Items.Furnish do
  @moduledoc """
  Furnishing your house over the channel (Server.Furnish): `i:furnish:place {spot, item_def_id | nil}`, and
  `wing_put {item_def_id}` / `wing_take {index}` for the glass garden. Only the owner, only in their own home, only
  once the house is built. Everyone there hears `furnished` (what stands where now), so friends see it change; a
  refusal answers `refused`.
  """
  use Server.ItemHook, use: "furnish"
  alias Server.{Furnish, HomeWorld, Tank}

  @gap 150

  @impl true
  def handle("place", %{"spot" => spot, "item_def_id" => id}, ctx) when is_binary(spot) and (is_integer(id) or is_nil(id)),
    do: change(ctx, fn -> Furnish.place(ctx.user_id, spot, id) end)

  def handle("wing_put", %{"item_def_id" => id}, ctx) when is_integer(id), do: change(ctx, fn -> Furnish.put_wing(ctx.user_id, id) end)
  def handle("wing_take", %{"index" => i}, ctx) when is_integer(i), do: change(ctx, fn -> Furnish.take_wing(ctx.user_id, i) end)
  def handle(_event, _payload, _ctx), do: []

  defp change(ctx, fun) do
    cond do
      ctx.world_id != HomeWorld.world_id(ctx.user_id) -> refused(:not_home)
      not paced(ctx, :last, @gap) -> refused(:too_fast)
      true -> done(ctx, fun.())
    end
  end

  defp done(ctx, {:ok, house}) do
    [
      {:state, Map.put(ctx.state, :last, ctx.now)},
      {:broadcast, "furnished", view(ctx.user_id, house)},
      :inventory
    ]
  end

  # (their bag may not be what their screen thinks, so it's sent again)
  defp done(_ctx, {:error, reason}), do: refused(reason) ++ [:inventory]

  defp refused(reason), do: [{:push, "refused", %{reason: to_string(reason)}}]

  defp view(owner_id, house) do
    %{
      owner: owner_id,
      placed: Furnish.placed_view(house["placed"]),
      wings: Furnish.wings_view(Furnish.wings(house)),
      tank_capacity: Tank.capacity_with(house["placed"]),
      tank: Tank.view(owner_id)
    }
  end
end
