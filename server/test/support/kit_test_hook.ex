defmodule Server.Worlds.KitTest do
  @moduledoc """
  A world hook for the world kit's tests (test/world_kit_test.exs): the spec core whose `world_id` is "kit_test".
  It is also the smallest worked example of `Server.WorldHook` (docs/world-kit.md): a bell anyone standing by it can
  ring, paced, heard by everyone; a newcomer is told how many times it has rung this visit.
  """
  use Server.WorldHook, world: "kit_test"

  @bell {100, 0}

  @impl true
  def handle("ring", _payload, ctx) do
    last = Map.get(ctx.state, :last_ring)

    cond do
      last != nil and ctx.now - last < 500 -> [{:push, "ring_refused", %{reason: "too_soon"}}]
      not Server.WorldHook.near?(ctx.pos, @bell, 60) -> [{:push, "ring_refused", %{reason: "away"}}]
      true -> [{:broadcast, "rung", %{by: ctx.user_id}}, {:state, Map.put(ctx.state, :last_ring, ctx.now)}]
    end
  end

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx), do: [{:push, "bell", %{at: Tuple.to_list(@bell), name: ctx.name}}]
end
