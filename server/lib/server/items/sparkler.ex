defmodule Server.Items.Sparkler do
  @moduledoc """
  SPARKLERS: `i:sparkler:light` uses one up and says how long it burns (`lit`). Friends see the light through your
  identity, as with anything else in your hand.
  """
  use Server.ItemHook, use: "sparkler"
  alias Server.{Catalog, Economy}

  @gap_ms 2_000

  @impl true
  def handle("light", _payload, ctx) do
    with true <- allowed?(ctx.core, "sparkler") || {:error, "not_here"},
         true <- paced(ctx, :last, @gap_ms) || {:error, "too_soon"},
         {:ok, _left} <- Economy.consume(ctx.user_id, Catalog.id("sparkler"), 1, context: %{"source" => "sparkler"}) do
      [{:state, Map.put(ctx.state, :last, ctx.now)}, {:push, "lit", %{seconds: Catalog.attr("sparkler", "burn_s", 30)}},
       :inventory]
    else
      {:error, "too_soon"} -> [{:push, "refused", %{reason: "too_soon"}}]
      {:error, "not_here"} -> [{:push, "refused", %{reason: "not_here"}}]
      _ -> [{:push, "refused", %{reason: "none"}}]
    end
  end

  def handle(_event, _payload, _ctx), do: []
end
