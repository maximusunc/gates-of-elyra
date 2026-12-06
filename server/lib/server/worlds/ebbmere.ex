defmodule Server.Worlds.Ebbmere do
  @moduledoc """
  EBBMERE's own server hook (docs/worlds/ebbmere.md, docs/world-kit.md "Your own world director"): the parts of living on
  the flats that are shared or pay, judged on the same shared tide the client draws (`Server.Tide`, the twin of
  `TideClock`) and the spec's `ebbmere` block. Everything else on the flats is a pure function of the clock on every
  screen and needs nothing from here.

    * `castle_build` `{spot, moat}`: build a sandcastle on one of the Building Sands, for everyone to see until the
      rising water reaches its sand. Honoured standing by a free spot whose sand is out of the water; it stays exactly
      as long as the tide takes to reach it (`wash_ms/3`), so the server forgets it when every screen sees it go.
      Broadcasts `castle` `{spot, left_ms, moat, by, name}`; refusals `castle_refused` `{spot, reason}` ("no_spot",
      "away", "wet", "standing", "too_soon").
    * `boat_launch`: set a little driftwood boat afloat at the old slipway, only while the high water is at its steps,
      one a tide each. Broadcasts `boat` `{id, at, by, name}` (`at` the server's unix ms; every screen works out where
      the ebb has carried it from that and the clock); refusals `boat_refused` `{reason}` ("away", "low", "already",
      "too_soon").
    * `pool_look` `{pool}`: you looked into a tide pool while it was cut off from the sea, and this tide left something
      rare in it (the same hash the client draws from, `pool_rare/4`): a few coins, once a UTC day. Pushes `pool_ok`
      `{pool, coins, balance, rare}` or `pool_refused` `{pool, reason}` ("no_pool", "away", "covered", "none", "given",
      "too_soon").
    * `bottle_take` `{spot}`: pick up the bottle this tide's ebb left at one of the strandline spots (`bottle_spots/3`,
      the twin of the client's, over the tide's cycle), standing by it while the water is off it, one a tide each. It
      carries the oldest message at sea for you (`Server.Worlds.EbBottles.take/5`: never your own, never from anyone
      either of you has blocked), or nothing; either way the bottle is yours to keep empty, up to `max_held`. The first
      message read each UTC day pays `coins` (ledgered, a fixed correlation id). Pushes `bottle_found` `{spot, message:
      %{parts, doodle, name} | nil, kept, coins, balance}` (then the bag), or `bottle_refused` `{spot, reason}`
      ("no_spot", "none", "away", "covered", "had", "full", "too_soon").
    * `bottle_send` `{parts, doodle}`: send a message out to sea. Honoured only while the tide is going out (`ebbing?/3`)
      and standing at the water's edge (`at_waters_edge?/4` on the seabed under the server's own position,
      `Server.Worlds.EbField`), with every choice one of the spec's authored lists (`bottle_valid?/4`: no typed words);
      it takes an empty bottle from your bag. Broadcasts `bottle_sent` `{by, name, at}`; refusals `bottle_refused`
      `{reason}` ("bad", "flood", "edge", "none", "today", "at_sea", "too_soon").
    * on joining: `flats` `{castles: [%{spot, left_ms, moat}], boats: [%{id, at}]}`, what stands and floats right now,
      and `bottle_news` `{names}` when bottles you sent out have been found since you were last here.

  The shared state (castles and boats) is kept in `Server.Lamps`' table, which is a plain "this id, warm until then"
  store per world: a castle is `eb_castle:<spot>` (plus `eb_moat:<spot>`) kept until the water reaches it, a boat
  `eb_boat:<user_id>` kept for `boats.life_s`. A restart forgets them, as the tide would.

  Tunables: the spec's `ebbmere` block (`castles`, `pools`, `boats`); the clock can be shifted for tests
  (`config :server, Server.Worlds.Ebbmere, shift_ms: n`).
  """
  use Server.WorldHook, world: "ebbmere"
  import Bitwise
  alias Server.{Economy, Lamps, Tide}
  alias Server.Worlds.{EbBottles, EbField}

  @min_gap_ms 500
  @currency "coins"
  @reach 60.0

  # ── the clock ──

  @doc "The shared clock: unix ms (shifted in tests)."
  def unix_now,
    do: System.system_time(:millisecond) + Keyword.get(Application.get_env(:server, __MODULE__, []), :shift_ms, 0)

  # ── the pure rules (twins of EbbAlmanac, held to the same vectors) ──

  defp mix32(h) do
    h = band(bxor(h >>> 16, h) * 0x45D9F3B, 0xFFFFFFFF)
    h = band(bxor(h >>> 16, h) * 0x45D9F3B, 0xFFFFFFFF)
    band(bxor(h >>> 16, h), 0xFFFFFFFF)
  end

  @doc "A stable 0..1 from three integers (EbbAlmanac.hash01)."
  @spec hash01(integer(), integer(), integer()) :: float()
  def hash01(a, b, salt) do
    h =
      Enum.reduce([a, b, salt], 2_166_136_261, fn v, h ->
        band(bxor(h, band(v, 0xFFFFFFFF)) * 16_777_619, 0xFFFFFFFF)
      end)

    mix32(h) / 4_294_967_296.0
  end

  @doc "Which rare thing this tide left in `pool` (an index into `n_rare`), or -1 (EbbAlmanac.pool_rare)."
  @spec pool_rare(integer(), integer(), number(), integer()) :: integer()
  def pool_rare(_cycle, _pool, _chance, n_rare) when n_rare <= 0, do: -1

  def pool_rare(cycle, pool, chance, n_rare) do
    if hash01(cycle, pool, 11) >= chance, do: -1, else: min(n_rare - 1, trunc(hash01(cycle, pool, 12) * n_rare))
  end

  @doc """
  Milliseconds until the tide next reaches elevation `elev` (EbbAlmanac.wash_in_s): 0 when the water is on it now, nil when
  it never will (it stands over the highest water).
  """
  @spec wash_ms(map(), number(), integer()) :: non_neg_integer() | nil
  def wash_ms(tide, elev, now_ms) do
    lo = f(tide, "level_low", 0.30)
    hi = f(tide, "level_high", 0.78)
    per = f(tide, "period_s", 360.0)

    cond do
      elev >= hi ->
        nil

      elev <= lo or Tide.level(tide, now_ms) >= elev ->
        0

      true ->
        c = 2.0 * (elev - lo) / (hi - lo) - 1.0
        flood = 1.0 - :math.acos(max(-1.0, min(1.0, c))) / (2.0 * :math.pi())
        d = flood - Tide.phase(tide, now_ms)
        d = if d < 0, do: d + 1.0, else: d
        round(d * per * 1000.0)
    end
  end

  defp f(m, k, d) do
    case Map.get(m || %{}, k) do
      v when is_number(v) -> v * 1.0
      _ -> d
    end
  end

  @doc "Which of `n` strandline spots this tide's ebb leaves a bottle at: `per` of them, ascending (EbbAlmanac.bottle_spots)."
  @spec bottle_spots(integer(), integer(), integer()) :: [non_neg_integer()]
  def bottle_spots(_cycle, n, per) when n <= 0 or per <= 0, do: []

  def bottle_spots(cycle, n, per) do
    0..(n - 1)
    |> Enum.map(&{hash01(cycle, &1, 71), &1})
    |> Enum.sort()
    |> Enum.take(per)
    |> Enum.map(&elem(&1, 1))
    |> Enum.sort()
  end

  @doc "Whether the tide is going out at `phase` (EbbAlmanac.ebbing)."
  @spec ebbing?(float(), number(), number()) :: boolean()
  def ebbing?(phase, from \\ 0.04, to \\ 0.46) do
    p = phase - Float.floor(phase * 1.0)
    p >= from and p <= to
  end

  @doc "Whether sand at `elev` is the water's edge with the tide at `level` (EbbAlmanac.at_waters_edge)."
  @spec at_waters_edge?(float(), float(), number(), number()) :: boolean()
  def at_waters_edge?(elev, level, below, above), do: elev >= level - below and elev <= level + above

  @doc "Whether a message is made of the authored lists: one choice per slot within its list, a doodle within range (EbbAlmanac.bottle_valid)."
  @spec bottle_valid?(term(), term(), [integer()], integer()) :: boolean()
  def bottle_valid?(parts, doodle, sizes, n_doodles) when is_list(parts) and sizes != [] do
    length(parts) == length(sizes) and
      Enum.all?(Enum.zip(parts, sizes), fn {v, n} -> whole?(v) and trunc(v) >= 0 and trunc(v) < n end) and
      whole?(doodle) and trunc(doodle) >= 0 and trunc(doodle) < n_doodles
  end

  def bottle_valid?(_parts, _doodle, _sizes, _n), do: false

  defp whole?(v) when is_integer(v), do: true
  defp whole?(v) when is_float(v), do: v == Float.floor(v)
  defp whole?(_), do: false

  # ── the spec ──

  defp tide(core), do: Map.get(core, "tide") || %{}
  defp block(core, key), do: get_in(core, ["ebbmere", key]) || %{}

  defp at(%{"at" => [x, y]}) when is_number(x) and is_number(y), do: {x, y}
  defp at(_), do: nil

  defp pick(list, i) when is_list(list) and is_integer(i) and i >= 0, do: Enum.at(list, i)
  defp pick(_list, _i), do: nil

  # ── events ──

  @impl true
  def handle("castle_build", %{"spot" => i} = p, ctx) do
    cfg = block(ctx.core, "castles")
    spot = pick(cfg["spots"], i)
    now = unix_now()

    cond do
      spot == nil or at(spot) == nil or not is_number(spot["elev"]) ->
        [{:push, "castle_refused", %{spot: i, reason: "no_spot"}}]

      too_soon?(ctx, :last_castle) ->
        [{:push, "castle_refused", %{spot: i, reason: "too_soon"}}]

      not Server.WorldHook.near?(ctx.pos, at(spot), @reach) ->
        [{:push, "castle_refused", %{spot: i, reason: "away"}}]

      Lamps.warm?(ctx.world_id, "eb_castle:#{i}") ->
        [{:push, "castle_refused", %{spot: i, reason: "standing"}}]

      true ->
        margin = f(cfg, "margin", 0.004)

        case wash_ms(tide(ctx.core), spot["elev"] - margin, now) do
          0 ->
            [{:push, "castle_refused", %{spot: i, reason: "wet"}}]

          left ->
            left = left || round(f(tide(ctx.core), "period_s", 360.0) * 1000)
            moat = Map.get(p, "moat") == true
            Lamps.light(ctx.world_id, "eb_castle:#{i}", left)
            if moat, do: Lamps.light(ctx.world_id, "eb_moat:#{i}", left)

            [
              {:broadcast, "castle", %{spot: i, left_ms: left, moat: moat, by: ctx.user_id, name: ctx.name}},
              {:state, Map.put(ctx.state, :last_castle, ctx.now)}
            ]
        end
    end
  end

  def handle("boat_launch", _p, ctx) do
    cfg = block(ctx.core, "boats")
    slip = cfg["slip"] || %{}
    now = unix_now()
    t = tide(ctx.core)
    cycle = Tide.cycle(t, now)

    cond do
      at(slip) == nil or not is_number(slip["elev"]) ->
        [{:push, "boat_refused", %{reason: "away"}}]

      too_soon?(ctx, :last_boat) ->
        [{:push, "boat_refused", %{reason: "too_soon"}}]

      not Server.WorldHook.near?(ctx.pos, at(slip), @reach) ->
        [{:push, "boat_refused", %{reason: "away"}}]

      Tide.level(t, now) < slip["elev"] - f(cfg, "grace", 0.02) ->
        [{:push, "boat_refused", %{reason: "low"}}]

      Map.get(ctx.state, :boat_cycle) == cycle ->
        [{:push, "boat_refused", %{reason: "already"}}]

      true ->
        Lamps.light(ctx.world_id, "eb_boat:" <> ctx.user_id, life_ms(cfg))

        [
          {:broadcast, "boat", %{id: ctx.user_id, at: now, by: ctx.user_id, name: ctx.name}},
          {:state, ctx.state |> Map.put(:last_boat, ctx.now) |> Map.put(:boat_cycle, cycle)}
        ]
    end
  end

  def handle("pool_look", %{"pool" => i}, ctx) do
    cfg = block(ctx.core, "pools")
    pool = pick(cfg["list"], i)
    now = unix_now()
    t = tide(ctx.core)
    rare = cfg["rare"] || []

    cond do
      pool == nil or at(pool) == nil or not is_number(pool["rim"]) ->
        [{:push, "pool_refused", %{pool: i, reason: "no_pool"}}]

      too_soon?(ctx, :last_pool) ->
        [{:push, "pool_refused", %{pool: i, reason: "too_soon"}}]

      not Server.WorldHook.near?(ctx.pos, at(pool), f(pool, "r", 40.0) + f(cfg, "reach", 40.0) + 20.0) ->
        [{:push, "pool_refused", %{pool: i, reason: "away"}}]

      Tide.level(t, now) >= pool["rim"] - f(cfg, "margin", 0.006) and
          Tide.level(t, now - 15_000) >= pool["rim"] - f(cfg, "margin", 0.006) ->
        [{:push, "pool_refused", %{pool: i, reason: "covered"}}, {:state, Map.put(ctx.state, :last_pool, ctx.now)}]

      true ->
        r = pool_rare(Tide.cycle(t, now), i, f(cfg, "rare_chance", 0.2), length(rare))
        paced = {:state, Map.put(ctx.state, :last_pool, ctx.now)}

        if r < 0 do
          [{:push, "pool_refused", %{pool: i, reason: "none"}}, paced]
        else
          name = Enum.at(rare, r)

          case pay(ctx, cfg, name) do
            {:ok, coins, balance} -> [{:push, "pool_ok", %{pool: i, coins: coins, balance: balance, rare: name}}, paced]
            {:error, reason} -> [{:push, "pool_refused", %{pool: i, reason: reason}}, paced]
          end
        end
    end
  end

  # ── MESSAGE BOTTLES (the owner's yes, 2026-12-06) ──

  def handle("bottle_take", %{"spot" => i}, ctx) when is_integer(i) do
    cfg = block(ctx.core, "bottles")
    spots = if is_list(cfg["spots"]), do: cfg["spots"], else: []
    spot = pick(spots, i)
    now = unix_now()
    t = tide(ctx.core)
    cycle = Tide.cycle(t, now)

    cond do
      spot == nil or at(spot) == nil or not is_number(spot["elev"]) ->
        [{:push, "bottle_refused", %{spot: i, reason: "no_spot"}}]

      too_soon?(ctx, :last_bottle) ->
        [{:push, "bottle_refused", %{spot: i, reason: "too_soon"}}]

      i not in bottle_spots(cycle, length(spots), int(cfg["per_tide"], 3, 1, 10)) ->
        [{:push, "bottle_refused", %{spot: i, reason: "none"}}, bottle_stamp(ctx)]

      not Server.WorldHook.near?(ctx.pos, at(spot), f(cfg, "reach", 40.0) + 20.0) ->
        [{:push, "bottle_refused", %{spot: i, reason: "away"}}, bottle_stamp(ctx)]

      # (a hair of slack over the client's margin, for a clock a moment out)
      Tide.level(t, now) >= spot["elev"] - f(cfg, "margin", 0.004) + 0.004 ->
        [{:push, "bottle_refused", %{spot: i, reason: "covered"}}, bottle_stamp(ctx)]

      Lamps.warm?(ctx.world_id, "eb_btake:" <> ctx.user_id) ->
        [{:push, "bottle_refused", %{spot: i, reason: "had"}}, bottle_stamp(ctx)]

      true ->
        take_bottle(ctx, cfg, i, t, now, cycle)
    end
  end

  def handle("bottle_send", %{"parts" => parts} = p, ctx) do
    cfg = block(ctx.core, "bottles")
    now = unix_now()
    t = tide(ctx.core)
    level = Tide.level(t, now)
    edge = cfg["edge"] || %{}

    [from, to] =
      case cfg["ebb"] do
        [a, b] when is_number(a) and is_number(b) -> [a, b]
        _ -> [0.04, 0.46]
      end

    item = bottle_item(ctx.core, cfg)

    cond do
      too_soon?(ctx, :last_send) ->
        [{:push, "bottle_refused", %{reason: "too_soon"}}]

      not bottle_valid?(parts, p["doodle"], slot_sizes(cfg), length(cfg["doodles"] || [])) ->
        [{:push, "bottle_refused", %{reason: "bad"}}, send_stamp(ctx)]

      # a little either side of the client's window, for a clock that's a moment out
      not ebbing?(Tide.phase(t, now), from - 0.01, to + 0.01) ->
        [{:push, "bottle_refused", %{reason: "flood"}}, send_stamp(ctx)]

      not is_list(ctx.pos) or
          not at_waters_edge?(
            EbField.elev_at(EbField.from_spec(t["field"]), ctx.pos),
            level,
            f(edge, "below", 0.012) + 0.012,
            f(edge, "above", 0.04) + 0.025
          ) ->
        [{:push, "bottle_refused", %{reason: "edge"}}, send_stamp(ctx)]

      item == nil ->
        [{:push, "bottle_refused", %{reason: "none"}}, send_stamp(ctx)]

      true ->
        opts = %{
          cycle: Tide.cycle(t, now),
          now: now,
          day: Server.DayClock.day_of(now),
          per_day: int(cfg["per_day"], 2, 1, 10),
          at_sea: int(cfg["at_sea"], 4, 1, 20),
          cap: int(cfg["cap"], 500, 10, 5000),
          item_id: item
        }

        case EbBottles.send(ctx.world_id, ctx.user_id, ctx.name, Enum.map(parts, &trunc/1), trunc(p["doodle"]), opts) do
          {:ok, _row} ->
            [{:broadcast, "bottle_sent", %{by: ctx.user_id, name: ctx.name, at: ctx.pos}}, :inventory, send_stamp(ctx)]

          {:error, reason} when reason in [:today, :at_sea, :none] ->
            [{:push, "bottle_refused", %{reason: Atom.to_string(reason)}}, send_stamp(ctx)]

          {:error, _} ->
            [{:push, "bottle_refused", %{reason: "none"}}, send_stamp(ctx)]
        end
    end
  end

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx) do
    lit = Lamps.lit(ctx.world_id)
    now = unix_now()
    life = life_ms(block(ctx.core, "boats"))
    moats = for %{id: "eb_moat:" <> s} <- lit, into: MapSet.new(), do: s

    castles =
      for %{id: "eb_castle:" <> s, left_ms: left} <- lit, {n, ""} <- [Integer.parse(s)],
          do: %{spot: n, left_ms: left, moat: MapSet.member?(moats, s)}

    boats = for %{id: "eb_boat:" <> id, left_ms: left} <- lit, do: %{id: id, at: now + left - life}
    flats = {:push, "flats", %{castles: castles, boats: boats}}

    case block(ctx.core, "bottles") != %{} and EbBottles.news(ctx.world_id, ctx.user_id) do
      [_ | _] = names -> [flats, {:push, "bottle_news", %{names: names}}]
      _ -> [flats]
    end
  end

  # ── message bottles: helpers ──

  defp take_bottle(ctx, cfg, i, t, now, cycle) do
    msg = EbBottles.take(ctx.world_id, ctx.user_id, ctx.name, cycle, now)
    item = bottle_item(ctx.core, cfg)
    kept = item != nil and Economy.owned_quantity(ctx.user_id, item) < int(cfg["max_held"], 3, 1, 20)

    if kept do
      Economy.grant_stack(ctx.user_id, item, 1, txn_type: "gather", context: %{"source" => "eb_bottle", "spot" => i})
    end

    if msg == nil and not kept do
      [{:push, "bottle_refused", %{spot: i, reason: "full"}}, bottle_stamp(ctx)]
    else
      # this tide's bottle is had: until the next high water
      per_ms = Tide.period_ms(t)
      left = per_ms - Integer.mod(now - round(f(t, "epoch_s", 0.0) * 1000), per_ms)
      Lamps.light(ctx.world_id, "eb_btake:" <> ctx.user_id, max(1, left))
      {coins, balance} = if msg, do: pay_read(ctx, cfg), else: {0, Economy.balance(ctx.user_id, @currency)}
      message = if msg, do: %{parts: msg.parts, doodle: msg.doodle, name: msg.sender_name}

      [
        {:push, "bottle_found", %{spot: i, message: message, kept: kept, coins: coins, balance: balance}},
        bottle_stamp(ctx)
      ] ++ if(kept, do: [:inventory], else: [])
    end
  end

  defp pay_read(ctx, cfg) do
    day = Server.DayClock.day_of(unix_now())
    cid = correlation("eb_bottle_read", ctx.user_id, ctx.world_id, day)
    coins = int(cfg["coins"], 3, 0, 5)

    if coins == 0 or Economy.granted?(ctx.user_id, cid) do
      {0, Economy.balance(ctx.user_id, @currency)}
    else
      opts = [txn_type: "reward", context: %{"source" => "eb_bottle", "day" => day}, correlation_id: cid]

      case Economy.grant_currency(ctx.user_id, @currency, coins, opts) do
        {:ok, balance} -> {coins, balance}
        {:error, _} -> {0, Economy.balance(ctx.user_id, @currency)}
      end
    end
  end

  defp bottle_item(core, cfg) do
    key = cfg["item"] || "eb_bottle"
    Enum.find_value(Server.WorldItems.from_core(core), fn it -> if it.key == key, do: it.id end)
  end

  defp slot_sizes(cfg) do
    slots = if is_list(cfg["slots"]), do: cfg["slots"], else: []
    for s <- slots, do: length((is_map(s) && is_list(s["phrases"]) && s["phrases"]) || [])
  end

  defp int(v, _d, lo, hi) when is_integer(v), do: v |> max(lo) |> min(hi)
  defp int(_v, d, _lo, _hi), do: d

  defp bottle_stamp(ctx), do: {:state, Map.put(ctx.state, :last_bottle, ctx.now)}
  defp send_stamp(ctx), do: {:state, Map.put(ctx.state, :last_send, ctx.now)}

  # ── helpers ──

  defp life_ms(cfg), do: round(f(cfg, "life_s", 300.0) * 1000)

  defp too_soon?(ctx, key) do
    last = Map.get(ctx.state, key)
    last != nil and ctx.now - last < @min_gap_ms
  end

  @doc "The ledger correlation id for `user_id`'s rare find in `world_id`'s pools on `day`: once a UTC day."
  def correlation(user_id, world_id, day), do: correlation("eb_pool", user_id, world_id, day)

  @doc "A ledger correlation id for something `user_id` is paid once a UTC day in `world_id` (`what` names it)."
  def correlation(what, user_id, world_id, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "#{what}:#{user_id}:#{world_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  defp pay(ctx, cfg, name) do
    day = Server.DayClock.day_of(unix_now())
    cid = correlation(ctx.user_id, ctx.world_id, day)
    coins = cfg["coins"] |> then(&if(is_integer(&1), do: &1, else: 4)) |> max(1) |> min(10)

    if Economy.granted?(ctx.user_id, cid) do
      {:error, "given"}
    else
      opts = [txn_type: "reward", context: %{"source" => "eb_pool", "rare" => name, "day" => day}, correlation_id: cid]

      case Economy.grant_currency(ctx.user_id, @currency, coins, opts) do
        {:ok, balance} -> {:ok, coins, balance}
        {:error, _} -> {:error, "given"}
      end
    end
  end
end
