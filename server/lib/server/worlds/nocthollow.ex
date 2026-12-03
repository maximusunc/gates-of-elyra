defmodule Server.Worlds.Nocthollow do
  @moduledoc """
  NOCTHOLLOW's own server hook (docs/world-kit.md, "Your own world director"; docs/worlds/nocthollow.md): the one thing
  on the night planet the server must decide, read from the spec's `nh.starfall` block.

    * STARFALL. A star falls every `period_s` on the shared clock, lands on one of `spots` (freshly shuffled each fall;
      on one of the Mere's bright nights, one of `mere_spots`) and lies glowing there for `lie_s`. Where it is, is a
      pure function of the clock (`star_at/2`, the twin of the client's NhSky.star_at, held to the same vectors), so
      every screen draws the same star and nothing is broadcast.
    * `star_gift` (no payload): take the star that is lying now. The server works out which star that is itself,
      checks it is still lying (with a few seconds' grace for the walk up), that you are standing by it (the server's
      own last-known position), and pays once a UTC day: `coins` and one `item` (stardust), with a fixed correlation
      id (`star_gift_ok` `%{coins, item, balance}`). Refusals: `star_gift_refused` `%{reason}`: "gone", "away",
      "given", "too_soon".

  The clock can be shifted for tests (`config :server, :nocthollow_clock_shift_ms`).
  """
  use Server.WorldHook, world: "nocthollow"

  alias Server.{DayClock, Economy, Repo, WorldItems}

  @currency "coins"
  @gap_ms 800
  @grace_ms 8_000

  # ── pure rules ──────────────────────────────────────────────────────────────────────────────────────

  @doc """
  The star at `unix_ms` for a `starfall` block: `%{n, fall_ms, since_ms, lying, mere, spot, pos}`. The twin of
  NhSky.star_at: the fall's number, when it fell, how long ago, whether it still lies glowing, whether it came down by
  the Mere (a bright night, judged on the day it fell), its spot's index (-1 with no spots) and where.
  """
  @spec star_at(integer(), map()) :: map()
  def star_at(unix_ms, cfg) when is_integer(unix_ms) and is_map(cfg) do
    period = max(1, int(cfg["period_s"], 360)) * 1000
    lie = min(max(int(cfg["lie_s"], 300) * 1000, 0), period)
    n = Integer.floor_div(unix_ms, period)
    fall_ms = n * period
    since = unix_ms - fall_ms
    mere_spots = list(cfg["mere_spots"])
    rule = cfg["bright"]
    mere = mere_spots != [] and is_map(rule) and DayClock.pick(DayClock.day_of(fall_ms), 1, rule) != []
    spots = if mere, do: mere_spots, else: list(cfg["spots"])

    {spot, pos} =
      case spots do
        [] ->
          {-1, nil}

        _ ->
          [i] = DayClock.shuffle(n, length(spots), 1, int(cfg["salt"], 0))
          {i, point(Enum.at(spots, i))}
      end

    %{n: n, fall_ms: fall_ms, since_ms: since, lying: spot >= 0 and since < lie, mere: mere, spot: spot, pos: pos}
  end

  @doc "The correlation id of the day's star for a player on a UTC day."
  @spec correlation(String.t(), integer()) :: String.t()
  def correlation(user_id, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "nocthollow:star:#{user_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  @doc "The server's clock for the stars (unix ms), shifted in tests."
  def now_ms, do: System.system_time(:millisecond) + Application.get_env(:server, :nocthollow_clock_shift_ms, 0)

  # ── the hook ────────────────────────────────────────────────────────────────────────────────────────

  @impl true
  def handle("star_gift", _payload, ctx) do
    cfg = get_in(ctx.core, ["nh", "starfall"]) || %{}
    last = Map.get(ctx.state, :last_gift)
    state = Map.put(ctx.state, :last_gift, ctx.now)
    now = now_ms()
    star = current(now, cfg)

    cond do
      last != nil and ctx.now - last < @gap_ms ->
        [{:push, "star_gift_refused", %{reason: "too_soon"}}]

      star == nil ->
        [{:push, "star_gift_refused", %{reason: "gone"}}, {:state, state}]

      not Server.WorldHook.near?(ctx.pos, star.pos, int(cfg["reach"], 56) + 8) ->
        [{:push, "star_gift_refused", %{reason: "away"}}, {:state, state}]

      true ->
        cid = correlation(ctx.user_id, DayClock.day_of(now))

        case pay(ctx.user_id, cid, int(cfg["coins"], 3), cfg["item"], %{"fall" => star.n}) do
          {:ok, paid} -> [{:push, "star_gift_ok", paid}, :inventory, {:state, state}]
          {:error, :given} -> [{:push, "star_gift_refused", %{reason: "given"}}, {:state, state}]
          {:error, _} -> [{:push, "star_gift_refused", %{reason: "gone"}}, {:state, state}]
        end
    end
  end

  def handle(_event, _payload, _ctx), do: []

  # The star lying now, or the one that went out a moment ago (the walk up's grace), or nil.
  defp current(now, cfg) do
    star = star_at(now, cfg)
    lie = int(cfg["lie_s"], 300) * 1000

    cond do
      star.lying -> star
      star.spot >= 0 and star.since_ms < lie + @grace_ms -> star
      true -> nil
    end
  end

  # Coins and maybe one item, once (the correlation id), in one transaction.
  defp pay(user_id, cid, coins, item_key, context) do
    if Economy.granted?(user_id, cid) do
      {:error, :given}
    else
      item_id = if is_binary(item_key), do: Map.get(WorldItems.ids([item_key]), item_key)
      opts = [txn_type: "reward", context: Map.put(context, "source", "nocthollow_star"), correlation_id: cid]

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

  defp list(v) when is_list(v), do: v
  defp list(_), do: []

  defp point([x, y]) when is_number(x) and is_number(y), do: {x, y}
  defp point(_), do: {1.0e9, 1.0e9}

  defp int(v, _default) when is_integer(v), do: v
  defp int(v, _default) when is_float(v), do: round(v)
  defp int(_v, default), do: default
end
