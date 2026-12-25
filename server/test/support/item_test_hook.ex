defmodule Server.ItemTestHook do
  @moduledoc "A made-up item's server half (test/shops_channel_test.exs)."
  use Server.ItemHook, use: "test_thing"

  @impl true
  def handle("poke", %{"id" => id}, ctx) do
    n = Map.get(ctx.state, :n, 0) + 1

    if paced(ctx, :last, 0) do
      left = Server.Harvest.take(ctx.world_id, id, 60_000)
      [{:state, %{n: n, last: ctx.now}}, {:harvested, id, if(is_integer(left), do: left, else: 60_000)}, {:push, "poked", %{n: n}}, :inventory]
    else
      []
    end
  end

  def handle(_event, _payload, _ctx), do: []
end
