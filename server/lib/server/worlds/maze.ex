defmodule Server.Worlds.Maze do
  @moduledoc """
  THE HEDGE MAZE's own server hook (docs/worlds/maze.md, docs/world-kit.md "Your own world director"): the parts of
  living in the maze that are shared or pay. The spec's `mz_life` block holds the places and the numbers.

    * THE TWINE (`twine`): Ariadne's thread, for everyone.
      - `twine_take`: standing at the reel (by the server's own last-known position), take a fresh end.
      - `twine_mark`: while holding it, lay a point where the SERVER last saw you, if you've come `step` px from the
        last one (and not faster than every 120 ms), up to `cap` points a visit. Kept `life_s`, then gathered up.
        Broadcasts `twine` `{by, name, seq, x, y, c, b}` (`c`: the twine's colour, by who you are; `b`: a fresh end).
      - `twine_drop`: let go. Pushes `twine_dropped`. (Leaving the world lets go too: the holding is this visit's.)
      Refusals `twine_refused` `{reason}`: "away", "empty" (the reel's run out for this visit).
    * THE TOPIARY (`topiary`): `clip` `{n, shape}` clips dead end `n`'s block of hedge into `shape` (one of `shapes`),
      standing at it, for everyone, kept `life_s`; it may be clipped again once it's no longer crisp (`fresh_s`,
      `can_clip?/3`, the client's MzMaze.can_clip twin). The first clip of a UTC day pays `coins` and one `item`.
      Broadcasts `topiary` `{n, shape, by, name, left_ms, life_ms}`; pushes `clip_paid` `{coins, item, balance}`.
      Refusals `clip_refused` `{reason}`: "away", "fresh", "shape", "spot", "too_soon".
    * THE MOUNT (`mount`): `fetch` `{to}` from the Mount's top tells everyone (`fetching` `{by, name, to}`) that your
      companion is coming for `to`, so their screen can say so. The companion's walk is yours to draw (presence carries
      it). Paced by `gap_ms`. Refusals `fetch_refused` `{reason}`: "away", "too_soon", "to".
    * on joining: `maze` `{topiary: [...], twine: [...]}`: what's clipped and what twine lies about.

  Shared state lives in `Server.Lamps`' "this id, warm until then" table (its public API, unchanged, as Clickton's):
  a clipping is `mz_top:<n>:<shape>:<user_id>:<name>`, a point of twine `mz_tw:<user_id>:<seq>:<x>:<y>:<c>:<b>` and its
  owner's name `mz_twn:<user_id>:<c>:<name>`. A restart forgets them: the hedges grow back, the twine is gathered up.
  """
  use Server.WorldHook, world: "maze"
  alias Server.{Economy, Lamps, Repo, WorldItems}

  @currency "coins"
  @min_gap_ms 600
  @mark_gap_ms 120
  @colors 6

  # ── the pure rule (the client's MzMaze twin) ──

  @doc "Whether a topiary with `left_ms` of its clipping left (<= 0: none) of `life_ms` may be clipped now."
  @spec can_clip?(integer(), integer(), integer()) :: boolean()
  def can_clip?(left_ms, _life_ms, _fresh_ms) when left_ms <= 0, do: true
  def can_clip?(left_ms, life_ms, fresh_ms), do: life_ms - left_ms >= fresh_ms

  @doc "The colour of `user_id`'s twine, of the spec's six."
  def color(user_id), do: :erlang.phash2(user_id, @colors)

  defp life(core), do: (core || %{})["mz_life"] || %{}
  defp block(core, key), do: life(core)[key] || %{}

  defp num(m, k, d) do
    case m[k] do
      v when is_number(v) -> v
      _ -> d
    end
  end

  defp at(%{} = m, key) do
    case m[key] do
      [x, y] when is_number(x) and is_number(y) -> {x, y}
      _ -> nil
    end
  end

  defp near?(_pos, nil, _r), do: false
  defp near?(pos, xy, r), do: Server.WorldHook.near?(pos, xy, r)

  # ── the twine ──

  @impl true
  def handle("twine_take", _p, ctx) do
    cfg = block(ctx.core, "twine")

    if near?(ctx.pos, at(cfg, "reel"), num(cfg, "reach", 46) + 14) do
      seq = next_seq(ctx.world_id, ctx.user_id)
      state = Map.merge(ctx.state, %{twine: true, seq: seq, fresh: true, laid: Map.get(ctx.state, :laid, 0), last: nil})
      [{:push, "twine_taken", %{c: color(ctx.user_id)}}, {:state, state}] ++ mark(ctx, cfg, state)
    else
      [{:push, "twine_refused", %{reason: "away"}}]
    end
  end

  def handle("twine_mark", _p, ctx) do
    cfg = block(ctx.core, "twine")
    last_t = Map.get(ctx.state, :mark_t)

    cond do
      not Map.get(ctx.state, :twine, false) -> []
      last_t != nil and ctx.now - last_t < @mark_gap_ms -> []
      true -> mark(ctx, cfg, Map.put(ctx.state, :mark_t, ctx.now))
    end
  end

  def handle("twine_drop", _p, ctx) do
    [{:push, "twine_dropped", %{}}, {:state, Map.put(ctx.state, :twine, false)}]
  end

  # ── the topiary ──

  def handle("clip", %{"n" => n, "shape" => shape}, ctx) when is_integer(n) and is_binary(shape) do
    cfg = block(ctx.core, "topiary")
    spots = cfg["spots"] || []
    spot = if n >= 0 and n < length(spots), do: Enum.at(spots, n)
    life_ms = round(num(cfg, "life_s", 72_000) * 1000)
    fresh_ms = round(num(cfg, "fresh_s", 14_400) * 1000)
    last = Map.get(ctx.state, :clip_t)

    cond do
      spot == nil ->
        [{:push, "clip_refused", %{reason: "spot", n: n}}]

      shape not in (cfg["shapes"] || []) ->
        [{:push, "clip_refused", %{reason: "shape", n: n}}]

      last != nil and ctx.now - last < @min_gap_ms ->
        [{:push, "clip_refused", %{reason: "too_soon", n: n}}]

      not near?(ctx.pos, at(spot, "at"), num(cfg, "reach", 50) + 14) ->
        [{:push, "clip_refused", %{reason: "away", n: n}}]

      true ->
        current = clipping(ctx.world_id, n)
        left = if current, do: current.left_ms, else: 0

        if can_clip?(left, life_ms, fresh_ms) do
          if current, do: Lamps.light(ctx.world_id, current.key, 0)
          Lamps.light(ctx.world_id, "mz_top:#{n}:#{shape}:#{ctx.user_id}:#{ctx.name}", life_ms)
          msg = %{n: n, shape: shape, by: ctx.user_id, name: ctx.name, left_ms: life_ms, life_ms: life_ms}
          state = Map.put(ctx.state, :clip_t, ctx.now)
          [{:broadcast, "topiary", msg}, {:state, state}] ++ pay(ctx, cfg)
        else
          [{:push, "clip_refused", %{reason: "fresh", n: n}}]
        end
    end
  end

  def handle("clip", %{"n" => n} = p, ctx) when is_float(n) and n == trunc(n),
    do: handle("clip", Map.put(p, "n", trunc(n)), ctx)

  def handle("clip", _p, _ctx), do: [{:push, "clip_refused", %{reason: "spot"}}]

  # ── the Mount ──

  def handle("fetch", %{"to" => to}, ctx) when is_binary(to) and byte_size(to) in 1..64 do
    cfg = block(ctx.core, "mount")
    gap = num(cfg["fetch"] || %{}, "gap_ms", 8000)
    last = Map.get(ctx.state, :fetch_t)

    cond do
      to == ctx.user_id ->
        [{:push, "fetch_refused", %{reason: "to"}}]

      not near?(ctx.pos, at(cfg, "top"), num(cfg, "radius", 26) + 14) ->
        [{:push, "fetch_refused", %{reason: "away"}}]

      last != nil and ctx.now - last < gap ->
        [{:push, "fetch_refused", %{reason: "too_soon"}}]

      true ->
        [{:broadcast, "fetching", %{by: ctx.user_id, name: ctx.name, to: to}},
         {:state, Map.put(ctx.state, :fetch_t, ctx.now)}]
    end
  end

  def handle("fetch", _p, _ctx), do: [{:push, "fetch_refused", %{reason: "to"}}]

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx), do: [{:push, "maze", snapshot(ctx.world_id, ctx.core)}]

  @doc "What's clipped and what twine lies about in `world_id` right now (the join push)."
  def snapshot(world_id, core) do
    life_ms = round(num(block(core, "topiary"), "life_s", 72_000) * 1000)
    lit = Lamps.lit(world_id)

    names =
      for %{id: "mz_twn:" <> rest} <- lit, into: %{} do
        [u, _c, name] = String.split(rest, ":", parts: 3)
        {u, name}
      end

    topiary =
      for %{id: "mz_top:" <> rest, left_ms: l} <- lit do
        [n, shape, by, name] = String.split(rest, ":", parts: 4)
        %{n: String.to_integer(n), shape: shape, by: by, name: name, left_ms: l, life_ms: life_ms}
      end

    twine =
      for %{id: "mz_tw:" <> rest, left_ms: l} <- lit do
        [by, seq, x, y, c, b] = String.split(rest, ":")
        %{by: by, name: Map.get(names, by, ""), seq: String.to_integer(seq), x: String.to_integer(x),
          y: String.to_integer(y), c: String.to_integer(c), b: b == "1", left_ms: l}
      end

    %{topiary: topiary, twine: twine}
  end

  # Lay a point where the server last saw you, if it's far enough from the last.
  defp mark(ctx, cfg, state) do
    cap = round(num(cfg, "cap", 240))
    step = num(cfg, "step", 24)
    life_ms = round(num(cfg, "life_s", 1200) * 1000)

    case ctx.pos do
      [px, py] when is_number(px) and is_number(py) ->
        x = round(px)
        y = round(py)
        far = case state.last do
          [lx, ly] -> (x - lx) * (x - lx) + (y - ly) * (y - ly) >= step * step
          _ -> true
        end

        cond do
          not far ->
            [{:state, state}]

          state.laid >= cap ->
            [{:push, "twine_refused", %{reason: "empty"}}, {:state, %{state | twine: false}}]

          true ->
            c = color(ctx.user_id)
            b = if state.fresh, do: 1, else: 0
            Lamps.light(ctx.world_id, "mz_tw:#{ctx.user_id}:#{state.seq}:#{x}:#{y}:#{c}:#{b}", life_ms)
            Lamps.light(ctx.world_id, "mz_twn:#{ctx.user_id}:#{c}:#{ctx.name}", life_ms)
            msg = %{by: ctx.user_id, name: ctx.name, seq: state.seq, x: x, y: y, c: c, b: b == 1, left_ms: life_ms}
            next = %{state | seq: state.seq + 1, fresh: false, laid: state.laid + 1, last: [x, y]}
            [{:broadcast, "twine", msg}, {:state, next}]
        end

      _ ->
        [{:state, state}]
    end
  end

  # Carry on from this person's newest point still lying about, so a new visit's twine never reuses a seq.
  defp next_seq(world_id, user_id) do
    prefix = "mz_tw:#{user_id}:"

    world_id
    |> Lamps.lit()
    |> Enum.flat_map(fn %{id: id} ->
      if String.starts_with?(id, prefix) do
        [_, seq | _] = String.split(String.replace_prefix(id, "mz_tw:", ""), ":")
        [String.to_integer(seq) + 1]
      else
        []
      end
    end)
    |> Enum.max(fn -> 0 end)
  end

  defp clipping(world_id, n) do
    prefix = "mz_top:#{n}:"

    Enum.find_value(Lamps.lit(world_id), fn %{id: id, left_ms: l} ->
      if String.starts_with?(id, prefix), do: %{key: id, left_ms: l}
    end)
  end

  @doc "The ledger correlation id for `user_id`'s clipping payout in `world_id` on `day`: once a UTC day."
  def correlation(user_id, world_id, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "mz_clip:#{user_id}:#{world_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  # The first clip of a UTC day: the gardeners' thanks (coins and the clippings), once, ledgered.
  defp pay(ctx, cfg) do
    day = Server.DayClock.day_of(System.system_time(:millisecond))
    cid = correlation(ctx.user_id, ctx.world_id, day)
    coins = cfg |> num("coins", 3) |> trunc() |> max(0) |> min(10)
    key = cfg["item"]
    item_id = if is_binary(key), do: Map.get(WorldItems.ids([key]), key)

    if Economy.granted?(ctx.user_id, cid) do
      []
    else
      opts = [txn_type: "reward", context: %{"source" => "mz_clip", "day" => day}, correlation_id: cid]

      result =
        Repo.transaction(fn ->
          if coins > 0 do
            case Economy.grant_currency(ctx.user_id, @currency, coins, opts) do
              {:ok, _} -> :ok
              {:error, r} -> Repo.rollback(r)
            end
          end

          if item_id do
            case Economy.grant_stack(ctx.user_id, item_id, 1, opts) do
              {:ok, _} -> :ok
              {:error, r} -> Repo.rollback(r)
            end
          end

          Economy.balance(ctx.user_id, @currency)
        end)

      case result do
        {:ok, balance} ->
          [{:push, "clip_paid", %{coins: coins, item: if(item_id, do: key), balance: balance}}] ++
            if(item_id, do: [:inventory], else: [])

        _ ->
          []
      end
    end
  end
end
