defmodule Server.Items.WateringCan do
  @moduledoc """
  THE WATERING CAN: while you pour, the client says where the water lands (`pour`), and a second later a small flower is
  there for everyone, until it fades (`Server.Blooms`). Nothing is given and nothing used; the can fills itself.
  """
  use Server.ItemHook, use: "watering_can"
  alias Server.{Blooms, Catalog, Plants, WorldHook}

  @reach 60.0
  @gap 130

  @impl true
  def join(ctx) do
    case Blooms.all(ctx.world_id) do
      [] -> []
      list -> [{:push, "blooms", %{list: list, ttl_ms: ttl()}}]
    end
  end

  @impl true
  def handle("look", _payload, ctx), do: if(paced(ctx, :looked, 1000), do: [{:state, Map.put(ctx.state, :looked, ctx.now)} | join(ctx)], else: [])

  def handle("pour", %{"at" => [x, y]}, ctx) when is_number(x) and is_number(y) do
    with true <- paced(ctx, :last, @gap),
         true <- WorldHook.near?(ctx.pos, {x, y}, @reach),
         true <- allowed?(ctx.core, "watering_can") and Plants.flowers?(ctx.core),
         # (the bag is looked at once a visit: a pour is several events a second)
         true <- ctx.state[:has] || holds?(ctx.user_id, "watering_can") do
      {bloom, gone} =
        Blooms.add(ctx.world_id, ctx.user_id, round(x), round(y), ttl(),
          Catalog.attr("watering_can", "per_player", 40), Catalog.attr("watering_can", "per_world", 250))

      [{:state, Map.merge(ctx.state, %{last: ctx.now, has: true})}, {:broadcast, "bloom", %{add: [bloom], drop: gone, ttl_ms: ttl()}}]
    else
      _ -> []
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp ttl, do: Catalog.attr("watering_can", "fade_s", 300) * 1000
end
