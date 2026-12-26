defmodule Server.Items.SkyLantern do
  @moduledoc """
  SKY LANTERNS: `i:sky_lantern:release` uses one up and everyone in the world is told it went up (`up`), from where the
  server has you. It's in the sky for `seen_s` (kept in `Server.Lamps`, so a newcomer sees it too). Not in caves
  (`attrs.not_in`).
  """
  use Server.ItemHook, use: "sky_lantern"
  alias Server.{Catalog, Economy, Lamps}

  @gap_ms 1_500

  defp seen_ms, do: Catalog.attr("sky_lantern", "seen_s", 60) * 1000

  @impl true
  def handle("release", _payload, ctx) do
    with true <- allowed?(ctx.core, "sky_lantern") || {:error, "not_here"},
         false <- ctx.core["world_id"] in Catalog.attr("sky_lantern", "not_in", []) && {:error, "cave"},
         [x, y] <- ctx.pos || {:error, "away"},
         true <- paced(ctx, :last, @gap_ms) || {:error, "too_soon"},
         {:ok, _left} <- Economy.consume(ctx.user_id, Catalog.id("sky_lantern"), 1, context: %{"source" => "sky_lantern"}) do
      {x, y} = {round(x), round(y)}
      seed = System.unique_integer([:positive])
      Lamps.light(ctx.world_id, "lantern:#{x}:#{y}:#{seed}", seen_ms())

      [{:state, Map.put(ctx.state, :last, ctx.now)},
       {:broadcast, "up", %{by: ctx.user_id, x: x, y: y, seed: seed, age_ms: 0}}, :inventory]
    else
      {:error, reason} when is_binary(reason) -> [{:push, "refused", %{reason: reason}}]
      _ -> [{:push, "refused", %{reason: "none"}}]
    end
  end

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx) do
    up =
      for %{id: "lantern:" <> rest, left_ms: left} <- Lamps.lit(ctx.world_id),
          [x, y, seed] <- [String.split(rest, ":")] do
        %{x: String.to_integer(x), y: String.to_integer(y), seed: String.to_integer(seed), age_ms: max(0, seen_ms() - left)}
      end

    if up == [], do: [], else: [{:push, "sky", %{lanterns: up}}]
  end
end
