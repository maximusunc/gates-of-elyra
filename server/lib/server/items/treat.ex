defmodule Server.Items.Treat do
  @moduledoc """
  TREATS for a companion (priv/items/table.json). `i:treat:give` with `key`, and `to` when it's for the companion of
  somebody beside you (near you, not blocked either way; yours otherwise). One is taken from your bag and everybody in
  the world hears `treated` (who gave, whose companion, what), so it's seen. What it means to the companion is that
  player's client's business: their companion's grown self lives there (it's saved by them).
  """
  use Server.ItemHook, use: "treat"
  alias Server.{Catalog, Economy, Friends, Hotbar, World, WorldHook}

  @gap_ms 2_000
  # How near their companion you must be (the client offers it from nearer; positions lag a little).
  @reach 90

  @impl true
  def handle("give", %{"key" => key} = payload, ctx) when is_binary(key) do
    to = if is_binary(payload["to"]) and payload["to"] != "", do: payload["to"], else: ctx.user_id

    with %{"use" => "treat"} <- Catalog.get(key) || {:error, "not_a_treat"},
         true <- allowed?(ctx.core, "treat") || {:error, "not_here"},
         true <- paced(ctx, :gave, @gap_ms) || {:error, "too_soon"},
         :ok <- beside(ctx, to),
         {:ok, left} <- take(ctx.user_id, Catalog.id(key)) do
      treated = %{by: ctx.user_id, name: ctx.name, to: to, key: key}

      [{:state, Map.put(ctx.state, :gave, ctx.now)}, {:broadcast, "treated", treated}, :inventory] ++
        if(left == 0, do: [:hotbar], else: [])
    else
      {:error, reason} -> [{:push, "refused", %{reason: reason}}]
      _ -> [{:push, "refused", %{reason: "not_a_treat"}}]
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp beside(%{user_id: me}, me), do: :ok

  defp beside(ctx, to) do
    other = Map.get(World.snapshot(ctx.world_id), to, %{})

    cond do
      other == %{} -> {:error, "away"}
      not near_companion?(ctx.pos, other["c"] || other["p"]) -> {:error, "away"}
      Friends.blocked_either_way?(ctx.user_id, to) -> {:error, "blocked"}
      true -> :ok
    end
  end

  defp near_companion?([x, y], at) when is_number(x) and is_number(y), do: WorldHook.near?(at, {x, y}, @reach)
  defp near_companion?(_, _), do: false

  defp take(user_id, item_id) do
    case Economy.consume(user_id, item_id, 1, txn_type: "consume", context: %{"source" => "treat"}) do
      {:ok, left} ->
        if left == 0, do: Hotbar.remove(user_id, item_id)
        {:ok, left}

      {:error, _} ->
        {:error, "none"}
    end
  end
end
