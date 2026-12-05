defmodule Server.Worlds.Thimblewick do
  @moduledoc """
  THIMBLEWICK's own server hook (docs/world-kit.md, "Your own world director"; docs/worlds/thimblewick.md): the two
  things in the garden the server must decide, both read from the spec's `thimblewick` block.

    * `lost_take` `%{}`: take today's thing from over the fence. Each UTC day something from the house (a sequin, a
      needle, ...) comes over the fence by one of the ordinary gaps (`lost_today/2`, the twin of the client's
      TwGarden.lost_today, held to the same vectors). The companion fetches it and sets it at your feet wherever you
      are, which only the client sees, so the server checks what it honestly can: you are in this world, within `reach`
      of today's gap (by its own last-known position), paced, and the day's ledger row is not there yet. It pays `coins`
      and the thing itself, once a day (`lost_ok` `%{coins, item, balance}`; `lost_refused` `%{reason}`: "away",
      "given", "too_soon", "none").
    * `blow` `%{}`: blow a dandelion clock. One `wishes.item` is taken (a ledgered sink), paced, and everyone in the
      world is told where (`blown` `%{by, x, y}`, the server's own position), so every screen sees the seeds sail
      off. Refusals: `blow_refused` `%{reason}`: "no_clock", "too_soon", "away".

  `join/1` tells a newcomer whether today's thing is already theirs (`lost_state` `%{given}`).
  """
  use Server.WorldHook, world: "thimblewick"

  alias Server.{Economy, Repo, WorldItems}

  @currency "coins"
  @take_gap_ms 800

  # ── pure rules ──────────────────────────────────────────────────────────────────────────────────────

  @doc """
  Today's lost thing for a `lost` block (`gaps`, `things`, `salt_gap`, `salt_thing`): `%{gap, gap_index, thing, key}`,
  or nil when the block is empty. The twin of TwGarden.lost_today.
  """
  @spec lost_today(integer(), map()) :: map() | nil
  def lost_today(day, cfg) when is_integer(day) and is_map(cfg) do
    gaps = cfg["gaps"] || []
    things = cfg["things"] || []

    if gaps == [] or things == [] do
      nil
    else
      [g] = Server.DayClock.shuffle(day, length(gaps), 1, int(cfg["salt_gap"], 0))
      [t] = Server.DayClock.shuffle(day, length(things), 1, int(cfg["salt_thing"], 0))
      %{gap: Enum.at(gaps, g), gap_index: g, thing: t, key: (Enum.at(things, t) || %{})["key"]}
    end
  end

  def lost_today(_day, _cfg), do: nil

  @doc "The correlation id of today's lost thing for a player on a UTC day."
  @spec correlation(String.t(), integer()) :: String.t()
  def correlation(user_id, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "thimblewick:lost:#{user_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  # ── the hook ────────────────────────────────────────────────────────────────────────────────────────

  @impl true
  def join(ctx) do
    day = Server.DayClock.today()
    [{:push, "lost_state", %{given: Economy.granted?(ctx.user_id, correlation(ctx.user_id, day)), day: day}}]
  end

  @impl true
  def handle("lost_take", _payload, ctx) do
    cfg = get_in(ctx.core, ["thimblewick", "lost"]) || %{}
    day = Server.DayClock.today()
    today = lost_today(day, cfg)
    last = Map.get(ctx.state, :last_take)
    state = Map.put(ctx.state, :last_take, ctx.now)

    cond do
      today == nil ->
        [{:push, "lost_refused", %{reason: "none"}}]

      last != nil and ctx.now - last < @take_gap_ms ->
        [{:push, "lost_refused", %{reason: "too_soon"}}]

      not Server.WorldHook.near?(ctx.pos, mouth(ctx.core, today.gap), int(cfg["reach"], 900)) ->
        [{:push, "lost_refused", %{reason: "away"}}, {:state, state}]

      true ->
        case pay(ctx.user_id, correlation(ctx.user_id, day), int(cfg["coins"], 3), today.key) do
          {:ok, paid} -> [{:push, "lost_ok", paid}, :inventory, {:state, state}]
          {:error, :given} -> [{:push, "lost_refused", %{reason: "given"}}, {:state, state}]
          {:error, _} -> [{:push, "lost_refused", %{reason: "none"}}, {:state, state}]
        end
    end
  end

  def handle("blow", _payload, ctx) do
    cfg = get_in(ctx.core, ["thimblewick", "wishes"]) || %{}
    key = cfg["item"] || "tw_clock"
    last = Map.get(ctx.state, :last_blow)
    state = Map.put(ctx.state, :last_blow, ctx.now)

    cond do
      last != nil and ctx.now - last < int(cfg["gap_ms"], 3000) ->
        [{:push, "blow_refused", %{reason: "too_soon"}}]

      ctx.pos == nil ->
        [{:push, "blow_refused", %{reason: "away"}}]

      true ->
        clock = Map.get(WorldItems.ids([key]), key)

        case clock && Economy.consume(ctx.user_id, clock, 1, txn_type: "sink", context: %{"source" => "thimblewick_wish"}) do
          {:ok, _left} ->
            [x, y] = pos_list(ctx.pos)
            [{:broadcast, "blown", %{by: ctx.user_id, x: x, y: y}}, :inventory, {:state, state}]

          _ ->
            [{:push, "blow_refused", %{reason: "no_clock"}}, {:state, state}]
        end
    end
  end

  def handle(_event, _payload, _ctx), do: []

  # Coins and the thing, once (the correlation id), in one transaction.
  defp pay(user_id, cid, coins, item_key) do
    if Economy.granted?(user_id, cid) do
      {:error, :given}
    else
      item_id = if is_binary(item_key), do: Map.get(WorldItems.ids([item_key]), item_key)
      opts = [txn_type: "reward", context: %{"source" => "thimblewick_lost"}, correlation_id: cid]

      Repo.transaction(fn ->
        if coins > 0 do
          case Economy.grant_currency(user_id, @currency, coins, opts) do
            {:ok, _} -> :ok
            {:error, reason} -> Repo.rollback(reason)
          end
        end

        if item_id do
          case Economy.grant_stack(user_id, item_id, 1, opts) do
            {:ok, _} -> :ok
            {:error, reason} -> Repo.rollback(reason)
          end
        end

        %{coins: coins, item: if(item_id, do: item_key, else: ""), balance: Economy.balance(user_id, @currency)}
      end)
    end
  end

  defp mouth(core, gap_id) do
    gaps = get_in(core, ["secret", "reveal", "gaps"]) || []

    case Enum.find(gaps, &(&1["id"] == gap_id)) do
      %{"mouth" => [x, y]} when is_number(x) and is_number(y) -> {x, y}
      _ -> {1.0e9, 1.0e9}
    end
  end

  defp pos_list({x, y}), do: [x, y]
  defp pos_list([x, y]), do: [x, y]
  defp pos_list(%{"x" => x, "y" => y}), do: [x, y]
  defp pos_list(_), do: [0, 0]

  defp int(v, _default) when is_integer(v), do: v
  defp int(v, _default) when is_float(v), do: round(v)
  defp int(_v, default), do: default
end
