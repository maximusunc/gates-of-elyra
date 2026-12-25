defmodule Server.Items.Ball do
  @moduledoc """
  THE FELT BALL: `i:ball:throw` `{n, to}` tells everyone else where it's going (from where the server has you, never the
  payload). Whoever's companion gets there first says `i:ball:grab` `{by, n}` (the first claim wins, once a throw) and
  the others hear `grab`; `drop` says it's been set at the thrower's feet. It gives nothing and never leaves your bag.
  """
  use Server.ItemHook, use: "ball"
  alias Server.{Catalog, Harvest, Lamps}

  @gap_ms 600
  # How long a throw can be picked up (the ball comes back to its owner's bag by itself before this).
  @live_ms 30_000

  @impl true
  def handle("throw", %{"n" => n, "to" => [x, y]}, ctx) when is_integer(n) and is_number(x) and is_number(y) do
    reach = Catalog.attr("ball", "reach", 240) + 60

    with true <- allowed?(ctx.core, "ball"),
         true <- paced(ctx, :last, @gap_ms),
         [px, py] <- ctx.pos,
         true <- Server.WorldHook.near?(ctx.pos, {x, y}, reach),
         true <- holds?(ctx.user_id, "ball") do
      Lamps.light(ctx.world_id, live(ctx.user_id, n), @live_ms)

      [{:state, Map.put(ctx.state, :last, ctx.now)},
       {:broadcast_from, "throw", %{by: ctx.user_id, n: n, from: [px, py], to: [x, y]}}]
    else
      _ -> [{:push, "refused", %{n: n}}]
    end
  end

  def handle("grab", %{"by" => by, "n" => n}, ctx) when is_binary(by) and is_integer(n) and byte_size(by) <= 40 do
    node = live(by, n)

    if Lamps.warm?(ctx.world_id, node) and Harvest.take(ctx.world_id, "grabbed:" <> node, @live_ms) == :ok,
      do: [{:broadcast, "grab", %{by: by, n: n, who: ctx.user_id}}],
      else: [{:push, "gone", %{by: by, n: n}}]
  end

  def handle("drop", %{"by" => by, "n" => n}, ctx) when is_binary(by) and is_integer(n) and byte_size(by) <= 40 do
    if Lamps.warm?(ctx.world_id, live(by, n)),
      do: [{:broadcast_from, "dropped", %{by: by, n: n, who: ctx.user_id}}],
      else: []
  end

  def handle(_event, _payload, _ctx), do: []

  defp live(user_id, n), do: "ball:#{user_id}:#{n}"
end
