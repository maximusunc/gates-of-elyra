defmodule Server.Worlds.Stillglass do
  @moduledoc """
  STILLGLASS's own server hook (docs/world-kit.md, "Your own world director"; docs/worlds/stillglass.md): the two
  things by the lake the server must decide, both read from the spec's `stillglass` block.

    * `skip` `%{ledge: i}`: skip a stone from one of the skipping ledges. Standing at the ledge (the server's own
      last-known position), paced, and holding a skipping stone (one is taken, a ledgered sink). The server decides
      the flight (`skip_outcome/2`: how many hops, and whether it is ODD, its reflection skipping on alone after the
      stone sinks) and tells everyone in the world (`skipped` `%{by, ledge, hops, odd}`), so friends watch it cross
      their lake too. The first odd skip of a UTC day pays a little (`skip.gift`: coins and a mirror pebble), with a
      fixed correlation id so it is paid once (`skip_gift` `%{coins, item, balance}`). Odd skips are about one in
      `odd_every`, and sure from a visit's `sure_after`-th skip on until today's is given, so nobody waits long.
      Refusals: `skip_refused` `%{reason}`: "away", "too_soon", "no_stone", "no_ledge".
    * `boat_gift` `%{post: k}`: take the lily the reflected boat left on the bank by post `k`. The boat's whereabouts
      are a pure function of the clock (`boat_state/2`, the twin of the client's StillLake.boat_state, held to the
      same vectors), so the server checks it is moored at that post NOW, that you are standing by the lily, and the
      day's ledger row (`boat_gift_ok` `%{coins, item, balance}`; `boat_gift_refused` `%{reason}`: "gone", "away",
      "given", "too_soon").
  """
  use Server.WorldHook, world: "stillglass"

  alias Server.{Economy, Repo, WorldItems}

  @currency "coins"
  @gift_gap_ms 800

  # ── pure rules ──────────────────────────────────────────────────────────────────────────────────────

  @doc """
  The reflected boat at `unix_ms` for a `boat` block (`moor_s`, `cross_s`, `offset_s`): `%{moored: 0 | 1 | -1, from,
  to, t}`. It lies moored at post 0, crosses to post 1, lies there, crosses back. The twin of StillLake.boat_state.
  """
  @spec boat_state(integer(), map()) :: map()
  def boat_state(unix_ms, cfg) when is_integer(unix_ms) do
    moor = max(1, int(cfg["moor_s"], 150)) * 1000
    cross = max(1, int(cfg["cross_s"], 110)) * 1000
    period = 2 * (moor + cross)
    ph = Integer.mod(unix_ms + int(cfg["offset_s"], 0) * 1000, period)

    cond do
      ph < moor -> %{moored: 0, from: 0, to: 0, t: 0.0}
      ph < moor + cross -> %{moored: -1, from: 0, to: 1, t: (ph - moor) / cross}
      ph < 2 * moor + cross -> %{moored: 1, from: 1, to: 1, t: 0.0}
      true -> %{moored: -1, from: 1, to: 0, t: (ph - 2 * moor - cross) / cross}
    end
  end

  @doc """
  How a skip goes, from a seed: `%{hops: 3..8, odd: boolean}`. Odd about one time in `odd_every`, or whenever `sure`.
  """
  @spec skip_outcome(non_neg_integer(), boolean(), pos_integer()) :: map()
  def skip_outcome(seed, sure, odd_every \\ 4) when is_integer(seed) do
    %{hops: 3 + rem(seed, 6), odd: sure or rem(div(seed, 6), max(1, odd_every)) == 0}
  end

  @doc "The correlation id of a once-a-day gift (`kind` \"skip\" or \"boat\") for a player on a UTC day."
  @spec correlation(String.t(), String.t(), integer()) :: String.t()
  def correlation(user_id, kind, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "stillglass:#{kind}:#{user_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  # ── the hook ────────────────────────────────────────────────────────────────────────────────────────

  @impl true
  def handle("skip", %{"ledge" => i}, ctx) when is_integer(i) do
    cfg = get_in(ctx.core, ["stillglass", "skip"]) || %{}
    ledges = cfg["ledges"] || []
    ledge = if i >= 0, do: Enum.at(ledges, i)
    last = Map.get(ctx.state, :last_skip)

    cond do
      ledge == nil ->
        [{:push, "skip_refused", %{reason: "no_ledge"}}]

      last != nil and ctx.now - last < int(cfg["gap_ms"], 2500) ->
        [{:push, "skip_refused", %{reason: "too_soon"}}]

      not Server.WorldHook.near?(ctx.pos, point(ledge["at"]), int(cfg["reach"], 56) + 8) ->
        [{:push, "skip_refused", %{reason: "away"}}]

      true ->
        throw_stone(ctx, cfg, i)
    end
  end

  def handle("boat_gift", %{"post" => k}, ctx) when is_integer(k) do
    cfg = get_in(ctx.core, ["stillglass", "boat"]) || %{}
    gift = cfg["gift"] || %{}
    post = if k >= 0, do: Enum.at(cfg["posts"] || [], k)
    last = Map.get(ctx.state, :last_gift)
    now_ms = System.system_time(:millisecond)

    cond do
      post == nil ->
        [{:push, "boat_gift_refused", %{reason: "gone"}}]

      last != nil and ctx.now - last < @gift_gap_ms ->
        [{:push, "boat_gift_refused", %{reason: "too_soon"}}]

      boat_state(now_ms, cfg).moored != k ->
        [{:push, "boat_gift_refused", %{reason: "gone"}}, {:state, Map.put(ctx.state, :last_gift, ctx.now)}]

      not Server.WorldHook.near?(ctx.pos, point(post["gift"]), int(gift["reach"], 62) + 8) ->
        [{:push, "boat_gift_refused", %{reason: "away"}}, {:state, Map.put(ctx.state, :last_gift, ctx.now)}]

      true ->
        cid = correlation(ctx.user_id, "boat", Server.DayClock.day_of(now_ms))
        state = Map.put(ctx.state, :last_gift, ctx.now)

        case pay(ctx.user_id, cid, int(gift["coins"], 4), gift["item"], %{"post" => k}) do
          {:ok, paid} -> [{:push, "boat_gift_ok", paid}, :inventory, {:state, state}]
          {:error, :given} -> [{:push, "boat_gift_refused", %{reason: "given"}}, {:state, state}]
          {:error, _} -> [{:push, "boat_gift_refused", %{reason: "gone"}}, {:state, state}]
        end
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp throw_stone(ctx, cfg, i) do
    stone = Map.get(WorldItems.ids([cfg["item"] || "sg_skip_stone"]), cfg["item"] || "sg_skip_stone")
    state = Map.put(ctx.state, :last_skip, ctx.now)

    case stone && Economy.consume(ctx.user_id, stone, 1, txn_type: "sink", context: %{"source" => "stillglass_skip"}) do
      {:ok, _left} ->
        day = Server.DayClock.today()
        cid = correlation(ctx.user_id, "skip", day)
        skips = Map.get(ctx.state, :skips, 0) + 1
        given = Economy.granted?(ctx.user_id, cid)
        sure = not given and skips > int(cfg["sure_after"], 2)
        seed = :erlang.phash2({ctx.user_id, ctx.now, skips}, 1_000_000)
        out = skip_outcome(seed, sure, int(cfg["odd_every"], 4))
        state = Map.put(state, :skips, skips)
        thrown = {:broadcast, "skipped", %{by: ctx.user_id, ledge: i, hops: out.hops, odd: out.odd}}

        gift =
          if out.odd and not given do
            g = cfg["gift"] || %{}

            case pay(ctx.user_id, cid, int(g["coins"], 3), g["item"], %{"ledge" => i}) do
              {:ok, paid} -> [{:push, "skip_gift", paid}]
              _ -> []
            end
          else
            []
          end

        [thrown] ++ gift ++ [:inventory, {:state, state}]

      _ ->
        [{:push, "skip_refused", %{reason: "no_stone"}}, {:state, state}]
    end
  end

  # Coins and maybe one item, once (the correlation id), in one transaction.
  defp pay(user_id, cid, coins, item_key, context) do
    if Economy.granted?(user_id, cid) do
      {:error, :given}
    else
      item_id = if is_binary(item_key), do: Map.get(WorldItems.ids([item_key]), item_key)
      opts = [txn_type: "reward", context: Map.put(context, "source", "stillglass"), correlation_id: cid]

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

  defp point([x, y]) when is_number(x) and is_number(y), do: {x, y}
  defp point(_), do: {1.0e9, 1.0e9}

  defp int(v, _default) when is_integer(v), do: v
  defp int(v, _default) when is_float(v), do: round(v)
  defp int(_v, default), do: default
end
