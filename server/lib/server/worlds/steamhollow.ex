defmodule Server.Worlds.Steamhollow do
  @moduledoc """
  STEAMHOLLOW's own server hook (docs/world-kit.md, "Your own world director"; docs/worlds/steamhollow.md): the one
  thing in the village the server must decide, read from the spec's `sh_life.fog_bell` block.

    * `ring` (no payload): ring the FOG BELL. Standing at it (`at`, within `reach`, by the server's own last-known
      position) and not again within `gap_ms` of your last ring. Everyone in the world is told (`rang` `%{by}`), so
      every screen hears it, every companion turns toward it, and the mist shivers back from it. A stateless relay:
      nothing is kept, nothing is paid. Refusals: `ring_refused` `%{reason}`: "away", "too_soon".
  """
  use Server.WorldHook, world: "steamhollow"

  @impl true
  def handle("ring", _payload, ctx) do
    cfg = get_in(ctx.core, ["sh_life", "fog_bell"]) || %{}
    last = Map.get(ctx.state, :last_ring)

    cond do
      not near_bell?(ctx.pos, cfg) ->
        [{:push, "ring_refused", %{reason: "away"}}]

      last != nil and ctx.now - last < int(cfg["gap_ms"], 6000) ->
        [{:push, "ring_refused", %{reason: "too_soon"}}]

      true ->
        [{:broadcast, "rang", %{by: ctx.user_id}}, {:state, Map.put(ctx.state, :last_ring, ctx.now)}]
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp near_bell?(pos, %{"at" => [x, y]} = cfg) when is_number(x) and is_number(y),
    do: Server.WorldHook.near?(pos, {x, y}, int(cfg["reach"], 50) + 10)

  defp near_bell?(_pos, _cfg), do: false

  defp int(v, _default) when is_integer(v), do: v
  defp int(v, _default) when is_float(v), do: round(v)
  defp int(_v, default), do: default
end
