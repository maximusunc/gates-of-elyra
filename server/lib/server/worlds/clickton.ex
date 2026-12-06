defmodule Server.Worlds.Clickton do
  @moduledoc """
  CLICKTON's own server hook (docs/worlds/clickton.md, docs/world-kit.md "Your own world director"): the parts of living
  in the city of bricks that are shared or pay. The spec's `clickton` block holds the layout and the numbers.

    * THE LOT (`yard`): one model at a time is built on the Lot's plate, a numbered step at a time, by whoever is there.
      - `yard_add`: click the next step on (standing at the plate, not while it's finished). The last step finishes it.
      - `yard_take`: take the top step off a finished model, once its breather is over.
      - `yard_claim`: you clicked a step onto a model that's now finished: the Lot's thanks, a few coins once a UTC day.
      Broadcasts `yard` `{kind, model, lefts, finished, fresh_ms, after, by, name, builders}`: `lefts` is, per step on,
      how long until it comes off by itself (the top one first, CkAlmanac.stagger), so every screen takes it apart at the
      same pace with nothing more sent; `after` is the model on the plan once it's bare. Refusals `yard_refused`
      `{reason}` ("away", "finished", "unfinished", "breather", "bare", "too_soon"); `yard_paid` `{coins, balance}` or
      `yard_claim_refused` `{reason}` ("not_finished", "not_builder", "given", "too_soon").
    * THE HARBOUR WALL (`harbour`): `wall_set` `{color}` sets your one brick in the wall, in a colour from the
      Pick-a-Brick counter. The server chooses the slot (yours again if you have one; otherwise a free one picked by a
      hash of who you are), so nobody can draw a picture with the wall. It keeps it `life_days`. Broadcasts `wall_brick`
      `{slot, color, by, name, was}` (`was`: the slot your brick left, or -1); refusals `wall_refused` `{reason}`
      ("away", "color", "too_soon").
    * on joining: `yard` (kind "state") and `wall` `{bricks: [%{slot, color, by, name, age_ms}]}`.

  Shared state lives in `Server.Lamps`' "this id, warm until then" table (its public API, unchanged): a step that's on is
  `ck_step:<model>:<step>` until it comes off; a finished model `ck_fin:<model>`, its breather `ck_fresh:<model>`, the
  plan's next page `ck_next:<model>`; a builder `ck_by:<model>:<user_id>:<name>`; a brick in the wall
  `ck_wall:<slot>:<color>:<user_id>:<name>`. A restart forgets them (the wall too: it's a week's bricks, not a monument).
  """
  use Server.WorldHook, world: "clickton"
  alias Server.{Economy, Lamps}

  @min_gap_ms 600
  @currency "coins"
  @day_ms 86_400_000
  @probe 37

  # ── the pure rules (the client's CkAlmanac twins) ──

  @doc "When each of `n` steps comes off: the top one first, `hold` from now, then one every `apart` (CkAlmanac.stagger)."
  @spec stagger(non_neg_integer(), integer(), integer(), integer()) :: [integer()]
  def stagger(n, now, hold, apart), do: for(j <- 0..(n - 1)//1, do: now + hold + (n - 1 - j) * apart)

  @doc "The model on the plan after `m` (of `n`)."
  def next_model(_m, n) when n <= 0, do: 0
  def next_model(m, n), do: rem(m + 1, n)

  @doc """
  The slot a brick of `user_id`'s goes in, of `n`: `mine` if they have one; else the first free slot on a probe from a
  hash of who they are; else (a full wall) the slot of the oldest brick. `taken` is a map slot => left_ms.
  """
  @spec pick_slot(String.t(), integer() | nil, map(), pos_integer()) :: non_neg_integer()
  def pick_slot(_user_id, mine, _taken, _n) when is_integer(mine), do: mine

  def pick_slot(user_id, nil, taken, n) do
    start = :erlang.phash2(user_id, n)

    Enum.find_value(0..(n - 1), fn k ->
      s = rem(start + k * @probe, n)
      if Map.has_key?(taken, s), do: nil, else: s
    end) || (taken |> Enum.min_by(fn {_s, left} -> left end) |> elem(0))
  end

  # ── the spec ──

  defp block(core, key), do: get_in(core, ["clickton", key]) || %{}

  defp num(m, k, d) do
    case Map.get(m || %{}, k) do
      v when is_number(v) -> v
      _ -> d
    end
  end

  defp at(cfg, key) do
    case cfg[key] do
      [x, y] when is_number(x) and is_number(y) -> {x, y}
      _ -> nil
    end
  end

  defp models(cfg), do: Enum.filter(cfg["models"] || [], &(is_map(&1) and is_integer(&1["steps"]) and &1["steps"] > 0))

  defp ms(cfg, key, default_s), do: round(num(cfg, key, default_s) * 1000)

  # ── the Lot's state, read from the warm-until table ──

  @doc "The Lot right now: `%{model, lefts, finished, fresh_ms, after, builders}` (see the moduledoc)."
  def yard(world_id, core) do
    cfg = block(core, "yard")
    n = length(models(cfg))
    lit = Lamps.lit(world_id)

    steps =
      for %{id: "ck_step:" <> rest, left_ms: l} <- lit,
          [ms, js] <- [String.split(rest, ":")],
          {m, ""} <- [Integer.parse(ms)],
          {j, ""} <- [Integer.parse(js)],
          do: {m, j, l}

    model =
      case steps do
        [] -> plan(lit, n)
        _ -> steps |> Enum.frequencies_by(&elem(&1, 0)) |> Enum.max_by(fn {_m, c} -> c end) |> elem(0)
      end

    by_step = for {^model, j, l} <- steps, into: %{}, do: {j, l}
    lefts = Enum.reduce_while(Stream.iterate(0, &(&1 + 1)), [], fn j, acc ->
      case by_step do
        %{^j => l} -> {:cont, [l | acc]}
        _ -> {:halt, Enum.reverse(acc)}
      end
    end)

    finished = lefts != [] and Enum.any?(lit, &(&1.id == "ck_fin:#{model}"))
    fresh = Enum.find_value(lit, 0, fn %{id: id, left_ms: l} -> if id == "ck_fresh:#{model}", do: l end)

    builders =
      for %{id: "ck_by:" <> rest} <- lit, [m, _uid, name] <- [String.split(rest, ":", parts: 3)], m == "#{model}",
          do: name

    %{model: model, lefts: lefts, finished: finished, fresh_ms: fresh,
      after: if(finished, do: next_model(model, n), else: model), builders: Enum.sort(builders)}
  end

  defp plan(lit, n) do
    Enum.find_value(lit, fn
      %{id: "ck_next:" <> s} ->
        case Integer.parse(s) do
          {m, ""} when m < n -> m
          _ -> nil
        end

      _ ->
        nil
    end) || rem(Server.DayClock.day_of(System.system_time(:millisecond)), max(n, 1))
  end

  defp payload(y, kind, ctx),
    do: Map.merge(y, %{kind: kind, by: ctx.user_id, name: ctx.name})

  defp builder?(world_id, model, user_id),
    do: Enum.any?(Lamps.lit(world_id), &String.starts_with?(&1.id, "ck_by:#{model}:#{user_id}:"))

  # ── events ──

  @impl true
  def handle("yard_add", _p, ctx) do
    cfg = block(ctx.core, "yard")
    list = models(cfg)

    cond do
      list == [] or at(cfg, "at") == nil -> [{:push, "yard_refused", %{reason: "away"}}]
      too_soon?(ctx, :last_yard) -> [{:push, "yard_refused", %{reason: "too_soon"}}]
      not Server.WorldHook.near?(ctx.pos, at(cfg, "at"), num(cfg, "reach", 62) + 20) -> [{:push, "yard_refused", %{reason: "away"}}]
      true ->
        y = yard(ctx.world_id, ctx.core)
        paced = {:state, Map.put(ctx.state, :last_yard, ctx.now)}

        if y.finished do
          [{:push, "yard_refused", %{reason: "finished"}}, paced]
        else
          m = y.model
          steps = Enum.at(list, m)["steps"]
          k = length(y.lefts) + 1
          now = 0
          done = k >= steps

          untils =
            if done,
              do: stagger(k, now, ms(cfg, "stand_s", 600), ms(cfg, "fin_apart_s", 12)),
              else: stagger(k, now, ms(cfg, "idle_s", 360), ms(cfg, "apart_s", 20))

          for {u, j} <- Enum.with_index(untils), do: Lamps.light(ctx.world_id, "ck_step:#{m}:#{j}", u)
          life = hd(untils)
          # every builder stays a builder as long as the model stands
          for %{id: "ck_by:" <> _ = id} <- Lamps.lit(ctx.world_id), String.starts_with?(id, "ck_by:#{m}:"),
              do: Lamps.light(ctx.world_id, id, life)

          Lamps.light(ctx.world_id, "ck_by:#{m}:#{ctx.user_id}:#{ctx.name}", life)

          if done do
            Lamps.light(ctx.world_id, "ck_fin:#{m}", life)
            Lamps.light(ctx.world_id, "ck_fresh:#{m}", ms(cfg, "breather_s", 30))
            for j <- 0..(length(list) - 1), do: Lamps.light(ctx.world_id, "ck_next:#{j}", 0)
            Lamps.light(ctx.world_id, "ck_next:#{next_model(m, length(list))}", @day_ms)
          end

          [{:broadcast, "yard", payload(yard(ctx.world_id, ctx.core), "add", ctx)}, paced]
        end
    end
  end

  def handle("yard_take", _p, ctx) do
    cfg = block(ctx.core, "yard")

    cond do
      at(cfg, "at") == nil -> [{:push, "yard_refused", %{reason: "away"}}]
      too_soon?(ctx, :last_yard) -> [{:push, "yard_refused", %{reason: "too_soon"}}]
      not Server.WorldHook.near?(ctx.pos, at(cfg, "at"), num(cfg, "reach", 62) + 20) -> [{:push, "yard_refused", %{reason: "away"}}]
      true ->
        y = yard(ctx.world_id, ctx.core)
        paced = {:state, Map.put(ctx.state, :last_yard, ctx.now)}

        cond do
          y.lefts == [] -> [{:push, "yard_refused", %{reason: "bare"}}, paced]
          not y.finished -> [{:push, "yard_refused", %{reason: "unfinished"}}, paced]
          y.fresh_ms > 0 -> [{:push, "yard_refused", %{reason: "breather"}}, paced]
          true ->
            top = length(y.lefts) - 1
            Lamps.light(ctx.world_id, "ck_step:#{y.model}:#{top}", 0)
            if top == 0, do: Lamps.light(ctx.world_id, "ck_fin:#{y.model}", 0)
            [{:broadcast, "yard", payload(yard(ctx.world_id, ctx.core), "take", ctx)}, paced]
        end
    end
  end

  def handle("yard_claim", _p, ctx) do
    cfg = block(ctx.core, "yard")
    y = yard(ctx.world_id, ctx.core)
    paced = {:state, Map.put(ctx.state, :last_claim, ctx.now)}

    cond do
      too_soon?(ctx, :last_claim) -> [{:push, "yard_claim_refused", %{reason: "too_soon"}}]
      not y.finished -> [{:push, "yard_claim_refused", %{reason: "not_finished"}}, paced]
      not builder?(ctx.world_id, y.model, ctx.user_id) -> [{:push, "yard_claim_refused", %{reason: "not_builder"}}, paced]
      true ->
        case pay(ctx, num(cfg, "coins", 4)) do
          {:ok, coins, balance} -> [{:push, "yard_paid", %{coins: coins, balance: balance}}, paced]
          {:error, reason} -> [{:push, "yard_claim_refused", %{reason: reason}}, paced]
        end
    end
  end

  def handle("wall_set", %{"color" => color}, ctx) when is_integer(color) do
    cfg = block(ctx.core, "harbour")
    n_colors = length(cfg["colors"] || [])

    cond do
      color < 0 or color >= n_colors -> [{:push, "wall_refused", %{reason: "color"}}]
      too_soon?(ctx, :last_wall) -> [{:push, "wall_refused", %{reason: "too_soon"}}]
      not by_wall?(cfg, ctx.pos) -> [{:push, "wall_refused", %{reason: "away"}}]
      true ->
        n = trunc(num(cfg, "cols", 57)) * trunc(num(cfg, "rows", 3))
        bricks = wall(ctx.world_id)
        mine = Enum.find(bricks, &(&1.by == ctx.user_id))
        taken = for b <- bricks, b.by != ctx.user_id, into: %{}, do: {b.slot, b.left_ms}
        slot = pick_slot(ctx.user_id, mine && mine.slot, taken, n)
        # whoever was in that slot (a full wall's oldest brick) and our own old brick give way
        for b <- bricks, b.slot == slot or b.by == ctx.user_id, do: Lamps.light(ctx.world_id, b.key, 0)
        Lamps.light(ctx.world_id, "ck_wall:#{slot}:#{color}:#{ctx.user_id}:#{ctx.name}", round(num(cfg, "life_days", 7) * @day_ms))

        [
          {:broadcast, "wall_brick", %{slot: slot, color: color, by: ctx.user_id, name: ctx.name, was: if(mine, do: mine.slot, else: -1)}},
          {:state, Map.put(ctx.state, :last_wall, ctx.now)}
        ]
    end
  end

  def handle("wall_set", _p, _ctx), do: [{:push, "wall_refused", %{reason: "color"}}]
  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx) do
    life = round(num(block(ctx.core, "harbour"), "life_days", 7) * @day_ms)

    [
      {:push, "yard", Map.merge(yard(ctx.world_id, ctx.core), %{kind: "state", by: "", name: ""})},
      {:push, "wall", %{bricks: for(b <- wall(ctx.world_id), do: %{slot: b.slot, color: b.color, by: b.by, name: b.name, age_ms: max(0, life - b.left_ms)})}}
    ]
  end

  # ── helpers ──

  @doc "Every brick in the Harbour Wall now: `[%{slot, color, by, name, left_ms, key}]`."
  def wall(world_id) do
    for %{id: "ck_wall:" <> rest = key, left_ms: l} <- Lamps.lit(world_id),
        [s, c, by, name] <- [String.split(rest, ":", parts: 4)],
        {slot, ""} <- [Integer.parse(s)],
        {color, ""} <- [Integer.parse(c)],
        do: %{slot: slot, color: color, by: by, name: name, left_ms: l, key: key}
  end

  defp by_wall?(cfg, [px, py]) when is_number(px) and is_number(py) do
    x0 = num(cfg, "x0", 0)
    x1 = x0 + num(cfg, "cols", 57) * num(cfg, "stud", 8)
    foot = num(cfg, "foot", 0)
    reach = num(cfg, "reach", 40) + 20
    px >= x0 - reach and px <= x1 + reach and abs(py - (foot - 10)) <= reach
  end

  defp by_wall?(_cfg, _pos), do: false

  defp too_soon?(ctx, key) do
    last = Map.get(ctx.state, key)
    last != nil and ctx.now - last < @min_gap_ms
  end

  @doc "The ledger correlation id for `user_id`'s thanks from the Lot in `world_id` on `day`: once a UTC day."
  def correlation(user_id, world_id, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "ck_yard:#{user_id}:#{world_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  defp pay(ctx, coins) do
    day = Server.DayClock.day_of(System.system_time(:millisecond))
    cid = correlation(ctx.user_id, ctx.world_id, day)
    coins = coins |> trunc() |> max(1) |> min(10)

    if Economy.granted?(ctx.user_id, cid) do
      {:error, "given"}
    else
      opts = [txn_type: "reward", context: %{"source" => "ck_yard", "day" => day}, correlation_id: cid]

      case Economy.grant_currency(ctx.user_id, @currency, coins, opts) do
        {:ok, balance} -> {:ok, coins, balance}
        {:error, _} -> {:error, "given"}
      end
    end
  end
end
