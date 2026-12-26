defmodule Server.Items.Bait do
  @moduledoc """
  BAIT: `i:bait:on` with a bait's key takes one from the bag and puts it on your line for its next casts
  (`Server.Tackle` keeps it; a new bait takes the old one's place). The same bait already on the line isn't
  spent again. Newcomers to a world are told what's still on.
  """
  use Server.ItemHook, use: "bait"
  alias Server.{Catalog, Economy, Tackle}

  @gap_ms 500

  @impl true
  def handle("on", %{"key" => key}, ctx) when is_binary(key) do
    with %{"use" => "bait"} <- Catalog.get(key) || {:error, "no_bait"},
         true <- paced(ctx, :last, @gap_ms) || {:error, "too_soon"},
         false <- match?(%{key: ^key}, Tackle.bait(ctx.user_id)) && {:error, "on_already"},
         {:ok, _left} <- Economy.consume(ctx.user_id, Catalog.id(key), 1, context: %{"source" => "bait"}) do
      line = Tackle.put_bait(ctx.user_id, key)
      [{:state, Map.put(ctx.state, :last, ctx.now)}, {:push, "line", line}, :inventory]
    else
      {:error, "on_already"} -> [{:push, "line", Map.put(Tackle.bait(ctx.user_id), :already, true)}]
      _ -> [{:push, "refused", %{reason: "no_bait"}}]
    end
  end

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx) do
    case Tackle.bait(ctx.user_id) do
      nil -> []
      line -> [{:push, "line", Map.put(line, :quiet, true)}]
    end
  end
end
