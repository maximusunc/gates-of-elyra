defmodule Server.Worlds.Bobbledown.Breath do
  @moduledoc """
  BOBBLEDOWN's breathing (docs/worlds/bobbledown.md): the Old Burbler under the Fizzwell breathes out one big breath
  every `period` seconds, and where each one comes down is a pure function of the clock. The twin of the client's
  `BurblerBreath` (gates-of-elyra/scripts/world/burbler_breath.gd), held to the same vectors
  (server/test/bobbledown_test.exs and tests/test_bobbledown.gd). The server only needs where the newest one lies.
  """
  alias Server.DayClock

  @doc "The spec's `bobbledown.breath` block, read once: period and landing in ms, the spots, salt, reach, coins."
  @spec config(map() | nil) :: map() | nil
  def config(%{"bobbledown" => %{"breath" => b}}) when is_map(b) do
    spots =
      for [x, y] <- Map.get(b, "positions", []), is_number(x) and is_number(y), do: {x, y}

    period = max(30.0, num(b["period"], 240))

    if spots == [] do
      nil
    else
      %{
        period_ms: round(period * 1000),
        land_ms: round(min(num(b["land"], 162), period - 1) * 1000),
        spots: List.to_tuple(spots),
        n: length(spots),
        salt: trunc(num(b["salt"], 23)),
        reach: min(num(b["server_reach"], 90), 200),
        coins: b["coins"] |> num(3) |> trunc() |> max(0) |> min(5)
      }
    end
  end

  def config(_core), do: nil

  @doc "The newest breath that has come down by `t_ms`."
  @spec landed_at(map(), integer()) :: integer()
  def landed_at(cfg, t_ms), do: Integer.floor_div(t_ms - cfg.land_ms, cfg.period_ms)

  @doc "When breath `k` comes down (unix ms)."
  @spec landed_ms(map(), integer()) :: integer()
  def landed_ms(cfg, k), do: k * cfg.period_ms + cfg.land_ms

  @doc """
  Which spot breath `k` comes down at, never the same as the breath before's: even breaths at even-numbered spots,
  odd ones at odd-numbered, each hashed among its half.
  """
  @spec spot(map(), integer()) :: non_neg_integer()
  def spot(%{n: 1}, _k), do: 0

  def spot(%{n: n, salt: salt}, k) do
    half = Integer.mod(k, 2)
    count = div(n - half + 1, 2)
    half + 2 * rem(DayClock.mix(k, salt), count)
  end

  @doc "The spot's position."
  @spec spot_pos(map(), integer()) :: {number(), number()}
  def spot_pos(cfg, k), do: elem(cfg.spots, spot(cfg, k))

  @doc """
  Whether `pos` ([x, y], the server's own) is by the breath lying newest at `t_ms`, or, for `grace_ms` after a
  landing, the one before it. `{:ok, k}` with the breath's number, or `{:error, "away"}`.
  """
  @spec judge(map(), integer(), list() | nil, integer()) :: {:ok, integer()} | {:error, String.t()}
  def judge(cfg, t_ms, pos, grace_ms \\ 20_000) do
    k = landed_at(cfg, t_ms)

    cond do
      Server.WorldHook.near?(pos, spot_pos(cfg, k), cfg.reach) -> {:ok, k}
      t_ms - landed_ms(cfg, k) < grace_ms and Server.WorldHook.near?(pos, spot_pos(cfg, k - 1), cfg.reach) -> {:ok, k - 1}
      true -> {:error, "away"}
    end
  end

  defp num(v, _d) when is_number(v), do: v * 1.0
  defp num(_v, d), do: d * 1.0
end

defmodule Server.Worlds.Bobbledown do
  @moduledoc """
  BOBBLEDOWN's own server hook (docs/world-kit.md, "Your own world director"; docs/worlds/bobbledown.md).

  `pop_breath`: you've popped (or found, newly popped) the Burbler's newest breath where it came down. The server
  checks, by its own clock and its own last-known position for you, that you're standing by the breath lying newest
  (`Breath.judge`), then pays a few coins once a UTC day (a fixed correlation id, so it's ledgered and paid once).
  The pop itself is everyone's to see already: it's an ordinary relayed flare.

  Answers `breath_ok` %{coins, balance} or `breath_refused` %{reason: "away" | "given" | "too_soon" | "no_breath"}.
  """
  use Server.WorldHook, world: "bobbledown"
  alias Server.{DailyFinds, DayClock}
  alias Server.Worlds.Bobbledown.Breath

  @gap_ms 1500
  @currency "coins"

  @impl true
  def handle("pop_breath", _payload, ctx) do
    last = Map.get(ctx.state, :last_pop)
    t = System.system_time(:millisecond)
    cfg = Breath.config(ctx.core)

    cond do
      last && ctx.now - last < @gap_ms ->
        [{:push, "breath_refused", %{reason: "too_soon"}}]

      cfg == nil ->
        [{:push, "breath_refused", %{reason: "no_breath"}}]

      true ->
        paced = {:state, Map.put(ctx.state, :last_pop, ctx.now)}

        case Breath.judge(cfg, t, ctx.pos) do
          {:error, reason} -> [{:push, "breath_refused", %{reason: reason}}, paced]
          {:ok, k} -> [pay(ctx, cfg, k, DayClock.day_of(t)), paced]
        end
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp pay(ctx, cfg, k, day) do
    cid = correlation(ctx.user_id, ctx.world_id, day)
    find = %{coins: cfg.coins, item: nil, count: 0}

    case DailyFinds.claim(ctx.user_id, find, cid, @currency, %{"key" => "bd_breath", "breath" => k, "day" => day}) do
      {:ok, paid} -> {:push, "breath_ok", %{coins: paid.coins, balance: paid.balance, k: k}}
      {:error, :given} -> {:push, "breath_refused", %{reason: "given", k: k}}
      {:error, _} -> {:push, "breath_refused", %{reason: "no_breath"}}
    end
  end

  @doc "The ledger correlation id for a player's breath on a UTC day in a world: the same every time."
  @spec correlation(String.t(), String.t(), integer()) :: String.t()
  def correlation(user_id, world_id, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "bd_breath:#{user_id}:#{world_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end
end
