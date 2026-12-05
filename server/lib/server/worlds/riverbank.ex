defmodule Server.Worlds.Riverbank do
  @moduledoc """
  THE RIVERBANK's own server hook (docs/world-kit.md, "Your own world director"; docs/worlds/riverbank.md): the two
  things by the river the server must decide, read from the spec's `riverbank` block.

    * `catch` `%{slot: n}`: take what the current is carrying. Every `period_s` the river brings something down from
      upstream; what, on which line of water and how fast are hashed from its slot number, and where it is, is a pure
      function of the clock (`floater/2`, `floater_pos/3`, the twins of the client's RbRiver, held to the same
      vectors). Some things can be caught (their kind has an `item`): wading out to meet one as it passes
      (`reach` + `slack` of where it is NOW, by the server's own last-known position), or, once nobody has and it
      has come ashore, picking it up at the Wash below the landing while it lies there (`washed?/3`). Each is taken
      once, for everyone: the "taken" mark lives in `Server.Lamps`' generic "this id, warm until then" table
      (`rb_take:<slot>`, its public API unchanged), the world is told (`taken` `%{slot, by, name}`) and a newcomer
      is told what is gone (`taken_list` on join). The item goes into your bag; the first catch from the current
      (not the Wash) of a UTC day also pays `gift.coins`, ledgered with a fixed correlation id so it pays once.
      Replies `take_ok` `%{slot, item, coins, balance}` or `take_refused` `%{slot, reason}`: "gone", "taken",
      "away", "too_soon".
    * `stick`: drop a stick off the Brook Bridge (standing on it, paced). The server stamps when (`at`, unix ms)
      and a seed and tells everyone (`stick` `%{by, name, at, seed}`); every screen runs the race from those, so
      sticks dropped together come out in the same order everywhere. Refused with `stick_refused` `%{reason}`.
  """
  use Server.WorldHook, world: "riverbank"

  alias Server.{DayClock, Economy, Lamps, Repo, WorldItems}

  @currency "coins"
  @take_gap_ms 500
  @stick_gap_ms 2500

  # ── pure rules (twins of RbRiver) ───────────────────────────────────────────────────────────────────

  @doc "The period between floaters, ms."
  def period_ms(cfg), do: max(1, int(cfg["period_s"], 40)) * 1000

  @doc """
  Slot `slot`'s floater for a `current` block: `%{slot, kind, key, t0, lane, speed, travel_ms, t_arr, spot}`. The twin
  of RbRiver.floater (DayClock.mix for the hashes).
  """
  @spec floater(integer(), map()) :: map()
  def floater(slot, cfg) when is_integer(slot) do
    salt = int(cfg["salt"], 0)
    kinds = cfg["kinds"] || []
    weights = kind_weights(slot * period_ms(cfg), cfg)
    total = Enum.sum(weights)

    kind =
      if total > 0 do
        r = rem(DayClock.mix(slot, salt), total)

        weights
        |> Enum.with_index()
        |> Enum.reduce_while(r, fn {w, i}, left -> if left - w < 0, do: {:halt, {:kind, i}}, else: {:cont, left - w} end)
        |> case do
          {:kind, i} -> i
          _ -> -1
        end
      else
        -1
      end

    [l0, l1] = num2(cfg["lanes"], [50, 140])
    [s0, s1] = num2(cfg["speed"], [10.0, 14.0])
    lane = l0 + rem(DayClock.mix(slot, salt + 1), 1001) / 1000 * (l1 - l0)
    speed = max(s0 + rem(DayClock.mix(slot, salt + 2), 1001) / 1000 * (s1 - s0), 0.5)
    t0 = slot * period_ms(cfg)
    travel = round((num(cfg["from_x"], 2700) - num(cfg["to_x"], 60)) * 1000 / speed)
    spots = get_in(cfg, ["wash", "spots"]) || []

    %{
      slot: slot,
      kind: kind,
      key: if(kind >= 0, do: Enum.at(kinds, kind)["key"] || "", else: ""),
      t0: t0,
      lane: lane * 1.0,
      speed: speed * 1.0,
      travel_ms: travel,
      t_arr: t0 + travel,
      spot: if(spots == [], do: -1, else: Integer.mod(slot, length(spots)))
    }
  end

  @doc """
  The kinds' weights for something launched at `unix_ms`: each kind's own `weight`, except on a windfall day (about one
  UTC day in `windfall.every`, never announced), when `windfall.weights` overrides some. The twin of RbRiver.kind_weights.
  """
  def kind_weights(unix_ms, cfg) do
    over = if windfall?(DayClock.day_of(unix_ms), cfg), do: get_in(cfg, ["windfall", "weights"]) || %{}, else: %{}
    for k <- cfg["kinds"] || [], do: max(0, int(Map.get(over, k["key"], k["weight"]), 1))
  end

  @doc "Whether UTC `day` is a windfall day (an orchard upstream has let go of its apples). The twin of RbRiver.is_windfall."
  def windfall?(day, cfg) do
    case cfg["windfall"] do
      %{} = wf when map_size(wf) > 0 -> DayClock.occasional(day, int(wf["every"], 6), 1, int(wf["salt"], 0)) == 0
      _ -> false
    end
  end

  @doc "Where a floater is at `unix_ms`: `{x, y}`, or nil while it isn't on the river. The twin of RbRiver.floater_pos."
  def floater_pos(f, unix_ms, cfg) do
    if unix_ms < f.t0 or unix_ms >= f.t_arr do
      nil
    else
      {num(cfg["from_x"], 2700) - f.speed * (unix_ms - f.t0) / 1000, f.lane}
    end
  end

  @doc "The item key a floater's kind gives when caught, or nil."
  def item_of(f, cfg) do
    k = if f.kind >= 0, do: Enum.at(cfg["kinds"] || [], f.kind)
    if is_map(k) and is_binary(k["item"]) and k["item"] != "", do: k["item"]
  end

  @doc "Whether a floater lies washed up at the Wash at `unix_ms`. The twin of RbRiver.washed."
  def washed?(f, unix_ms, cfg) do
    life = max(1, int(get_in(cfg, ["wash", "life_s"]), 360)) * 1000
    item_of(f, cfg) != nil and f.spot >= 0 and unix_ms >= f.t_arr and unix_ms < f.t_arr + life
  end

  @doc "The correlation id of the day's coins (the first catch from the current) for a player on a UTC day."
  def correlation(user_id, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "riverbank:catch:#{user_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  # ── the hook ────────────────────────────────────────────────────────────────────────────────────────

  @impl true
  def handle("catch", %{"slot" => slot}, ctx) when is_integer(slot) do
    cfg = get_in(ctx.core, ["riverbank", "current"]) || %{}
    now = System.system_time(:millisecond)
    last = Map.get(ctx.state, :last_take)
    state = Map.put(ctx.state, :last_take, ctx.now)
    refuse = fn reason -> [{:push, "take_refused", %{slot: slot, reason: reason}}, {:state, state}] end
    near_now = div(now, period_ms(cfg))

    cond do
      last != nil and ctx.now - last < @take_gap_ms ->
        [{:push, "take_refused", %{slot: slot, reason: "too_soon"}}]

      cfg == %{} or slot > near_now + 1 or slot < near_now - 60 ->
        refuse.("gone")

      true ->
        f = floater(slot, cfg)
        item = item_of(f, cfg)
        pos = floater_pos(f, now, cfg)

        cond do
          item == nil ->
            refuse.("gone")

          Lamps.warm?(ctx.world_id, "rb_take:#{slot}") ->
            refuse.("taken")

          pos != nil ->
            if Server.WorldHook.near?(ctx.pos, pos, num(cfg["reach"], 28) + num(cfg["slack"], 24)),
              do: take(ctx, cfg, f, item, :river, state),
              else: refuse.("away")

          washed?(f, now, cfg) ->
            wash = cfg["wash"] || %{}
            at = point(Enum.at(wash["spots"] || [], f.spot))

            if Server.WorldHook.near?(ctx.pos, at, num(wash["reach"], 30) + 8),
              do: take(ctx, cfg, f, item, :wash, state),
              else: refuse.("away")

          true ->
            refuse.("gone")
        end
    end
  end

  def handle("stick", _payload, ctx) do
    cfg = get_in(ctx.core, ["riverbank", "brook"]) || %{}
    last = Map.get(ctx.state, :last_stick)

    cond do
      cfg == %{} ->
        [{:push, "stick_refused", %{reason: "away"}}]

      last != nil and ctx.now - last < @stick_gap_ms ->
        [{:push, "stick_refused", %{reason: "too_soon"}}]

      not Server.WorldHook.near?(ctx.pos, point(cfg["bridge"]), num(cfg["reach"], 22) + 10) ->
        [{:push, "stick_refused", %{reason: "away"}}]

      true ->
        at = System.system_time(:millisecond)
        seed = :erlang.phash2({ctx.user_id, at}, 1_000_000)

        [
          {:broadcast, "stick", %{by: ctx.user_id, name: ctx.name || "", at: at, seed: seed}},
          {:state, Map.put(ctx.state, :last_stick, ctx.now)}
        ]
    end
  end

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx) do
    taken =
      for %{id: "rb_take:" <> s} <- Lamps.lit(ctx.world_id),
          {n, ""} <- [Integer.parse(s)],
          do: n

    [{:push, "taken_list", %{slots: Enum.sort(taken)}}]
  end

  defp take(ctx, cfg, f, item, where, state) do
    life = max(1, int(get_in(cfg, ["wash", "life_s"]), 360)) * 1000
    Lamps.light(ctx.world_id, "rb_take:#{f.slot}", f.travel_ms + life + 60_000)
    item_id = Map.get(WorldItems.ids([item]), item)
    day = DayClock.today()
    cid = correlation(ctx.user_id, day)
    coins = if where == :river and not Economy.granted?(ctx.user_id, cid), do: int(get_in(cfg, ["gift", "coins"]), 3), else: 0
    ctx_map = %{"source" => "rb_current", "slot" => f.slot, "where" => Atom.to_string(where)}

    result =
      Repo.transaction(fn ->
        if item_id do
          case Economy.grant_stack(ctx.user_id, item_id, 1, txn_type: "reward", context: ctx_map) do
            {:ok, _} -> :ok
            {:error, reason} -> Repo.rollback(reason)
          end
        end

        if coins > 0 do
          case Economy.grant_currency(ctx.user_id, @currency, coins, txn_type: "reward", context: ctx_map, correlation_id: cid) do
            {:ok, _} -> :ok
            {:error, reason} -> Repo.rollback(reason)
          end
        end

        Economy.balance(ctx.user_id, @currency)
      end)

    case result do
      {:ok, balance} ->
        [
          {:broadcast, "taken", %{slot: f.slot, by: ctx.user_id, name: ctx.name || ""}},
          {:push, "take_ok", %{slot: f.slot, item: item, coins: coins, balance: balance, where: Atom.to_string(where)}},
          :inventory,
          {:state, state}
        ]

      _ ->
        [{:push, "take_refused", %{slot: f.slot, reason: "gone"}}, {:state, state}]
    end
  end

  defp point([x, y]) when is_number(x) and is_number(y), do: {x, y}
  defp point(_), do: {1.0e9, 1.0e9}

  defp num2([a, b], _d) when is_number(a) and is_number(b), do: [a, b]
  defp num2(_, d), do: d

  defp num(v, _d) when is_number(v), do: v
  defp num(_, d), do: d

  defp int(v, _default) when is_integer(v), do: v
  defp int(v, _default) when is_float(v), do: round(v)
  defp int(_v, default), do: default
end
