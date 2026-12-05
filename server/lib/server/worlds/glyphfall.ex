defmodule Server.Worlds.Glyphfall do
  @moduledoc """
  GLYPHFALL's own server hook (docs/worlds/glyphfall.md; docs/world-kit.md, "Your own world director"): the parts of
  living in a page that is still being written which everyone shares, or which take and give things. All of it is
  read from the spec's `glyphfall` block.

    * `stet` `%{cycle}`: the writer's caret crosses one thing out each revision cycle (which one is `target/3`, the
      twin of the client's GfWriter.target, over `Server.DayClock.mix`, held to the same vectors). While it is
      crossed out and not yet settled (`can_stet?/3`), a reader standing by it may say stet: it stands, for everyone.
      Broadcasts `stetted` `%{cycle, by, name}`; the first stet of a UTC day pays a few coins (`stet_paid`
      `%{coins, balance}`). Refusals `stet_refused` `%{cycle, reason}`: "late", "kept", "away", "bad", "too_soon".
    * `write` `%{word}`: out in the Unwritten, with a loose word in your bag (one of the spec's `write.words` item
      keys), write it where you stand (snapped to the page's character cell). The word is used up (a sink) and the
      writing stays for everyone for `life_s`, where every screen types it in and lets it become the thing it names.
      Broadcasts `written` `%{cx, cy, word, by, name, left_ms, life_ms}`; the first of a UTC day pays (`write_paid`
      `%{coins, balance}`). Refusals `write_refused` `%{reason}`: "outside", "kept", "crowded", "full", "need",
      "away", "bad", "too_soon".
    * on joining: `page` `%{stets: [%{cycle, name}], writs: [...], life_ms}`, what is said and written right now.

  Stets and writings are kept in `Server.Lamps`' table, a plain "this id, warm until then" store per world (as
  Glintwold keeps its set glints there): `gf_stet:<cycle>:<by>:<name>` and `gf_writ:<cx>:<cy>:<word>:<by>:<name>`.
  A restart forgets them, the way a page left out overnight loses a pencilled note.
  """
  use Server.WorldHook, world: "glyphfall"

  alias Server.{DayClock, Economy, Lamps, Repo}

  @currency "coins"
  @min_gap_ms 400

  # ── the clock (shifted in tests) ──

  @doc "The shared clock: unix ms."
  def unix_now,
    do: System.system_time(:millisecond) + Keyword.get(Application.get_env(:server, __MODULE__, []), :shift_ms, 0)

  # ── pure rules (twins of GfWriter, held to tests/test_gf_writer.gd's vectors) ──

  @doc "The revision cycle a moment falls in."
  @spec cycle_of(integer(), integer()) :: integer()
  def cycle_of(unix_ms, period_ms), do: Integer.floor_div(unix_ms, max(period_ms, 1000))

  @doc "Which of `n` things the writer revises in `cycle` (even cycles the even ones, odd the odd: never twice running): GfWriter.target."
  @spec target(integer(), integer(), integer()) :: integer()
  def target(_cycle, n, _salt) when n <= 0, do: -1

  def target(cycle, n, salt) do
    p = Integer.mod(cycle, 2)
    count = div(n + 1 - p, 2)
    if count <= 0, do: 0, else: p + 2 * rem(DayClock.mix(cycle, salt), count)
  end

  @doc "Whether `cycle`'s thing is crossed out and not yet settled at `unix_ms`: GfWriter.can_stet."
  @spec can_stet?(integer(), integer(), map()) :: boolean()
  def can_stet?(unix_ms, cycle, cfg) do
    p = period_ms(cfg)
    ms = unix_ms - cycle * p
    ms >= round(num(cfg["travel_s"], 70) * 1000) and ms < max(1, int(cfg["live_cycles"], 2)) * p
  end

  @doc """
  Whether a word may be written at `{x, y}`: "" when it may, else "outside" (not in `rect` [[x0, y0], [x1, y1]]),
  "kept" (within a `keep` [x, y, r]), or "crowded" (within `spacing` of another written word). GfWriter.may_write.
  """
  @spec may_write({number(), number()}, list(), list(), list(), number()) :: String.t()
  def may_write({x, y}, [[x0, y0], [x1, y1]], keep, others, spacing) do
    cond do
      not (x >= x0 and x < x1 and y >= y0 and y < y1) -> "outside"
      Enum.any?(keep, fn [kx, ky, r] -> dist({x, y}, {kx, ky}) < r end) -> "kept"
      Enum.any?(others, fn o -> dist({x, y}, o) < spacing end) -> "crowded"
      true -> ""
    end
  end

  def may_write(_at, _rect, _keep, _others, _spacing), do: "outside"

  @doc "The correlation id of a once-a-day payment (`kind` \"stet\" or \"write\") for a player on a UTC day."
  def correlation(user_id, kind, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "glyphfall:#{kind}:#{user_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  # ── events ──

  @impl true
  def handle(event, payload, ctx) when is_map(payload) do
    last = Map.get(ctx.state, :last)

    if last != nil and ctx.now - last < @min_gap_ms do
      [{:push, refusal(event), %{reason: "too_soon", cycle: payload["cycle"]}}]
    else
      handle_paced(event, payload, %{ctx | state: Map.put(ctx.state, :last, ctx.now)})
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp refusal("stet"), do: "stet_refused"
  defp refusal("write"), do: "write_refused"
  defp refusal(_), do: "refused"

  defp handle_paced("stet", %{"cycle" => c}, ctx) when is_integer(c) do
    cfg = block(ctx.core, "revise")
    things = cfg["things"] || []
    now = unix_now()
    refuse = fn r -> [{:push, "stet_refused", %{cycle: c, reason: r}}, {:state, ctx.state}] end

    thing =
      case Enum.at(things, target(c, length(things), int(cfg["salt"], 0))) do
        [x, y | _] when is_number(x) and is_number(y) -> {x, y}
        _ -> nil
      end

    cond do
      thing == nil -> refuse.("bad")
      not can_stet?(now, c, cfg) -> refuse.("late")
      stet_of(ctx.world_id, c) != nil -> refuse.("kept")
      not Server.WorldHook.near?(ctx.pos, thing, num(cfg["reach"], 56) + 12) -> refuse.("away")
      true ->
        name = clean_name(ctx.name)
        p = period_ms(cfg)
        ttl = max(1000, c * p + max(1, int(cfg["live_cycles"], 2)) * p - now + 5000)
        Lamps.light(ctx.world_id, "gf_stet:#{c}:#{ctx.user_id}:#{name}", ttl)

        [{:broadcast, "stetted", %{cycle: c, by: ctx.user_id, name: name}}] ++
          pay(ctx, "stet", int(cfg["coins"], 3), now) ++ [{:state, ctx.state}]
    end
  end

  defp handle_paced("write", %{"word" => key}, ctx) when is_binary(key) do
    cfg = block(ctx.core, "write")
    words = cfg["words"] || %{}
    refuse = fn r -> [{:push, "write_refused", %{reason: r}}, {:state, ctx.state}] end
    item_id = if Map.has_key?(words, key), do: Map.get(Server.WorldItems.ids([key]), key)

    cond do
      item_id == nil ->
        refuse.("bad")

      not match?([x, y] when is_number(x) and is_number(y), ctx.pos) ->
        refuse.("away")

      true ->
        {cw, ch} = cell(ctx.core)
        [px, py] = ctx.pos
        cx = floor(px / cw)
        cy = floor(py / ch)
        at = {(cx + 0.5) * cw, (cy + 0.5) * ch}
        live = writs(ctx.world_id)
        others = Enum.map(live, fn w -> {(w.cx + 0.5) * cw, (w.cy + 0.5) * ch} end)
        reason = may_write(at, cfg["rect"], cfg["keep"] || [], others, num(cfg["spacing"], 26))

        cond do
          reason != "" -> refuse.(reason)
          length(live) >= int(cfg["max"], 60) -> refuse.("full")
          Economy.owned_quantity(ctx.user_id, item_id) < 1 -> refuse.("need")
          true ->
            case Economy.consume(ctx.user_id, item_id, 1, txn_type: "sink", context: %{"source" => "glyphfall_write"}) do
              {:ok, _} ->
                life = life_ms(cfg)
                name = clean_name(ctx.name)
                Lamps.light(ctx.world_id, "gf_writ:#{cx}:#{cy}:#{key}:#{ctx.user_id}:#{name}", life)

                [
                  {:broadcast, "written",
                   %{cx: cx, cy: cy, word: key, by: ctx.user_id, name: name, left_ms: life, life_ms: life}},
                  :inventory
                ] ++ pay(ctx, "write", int(cfg["coins"], 3), unix_now()) ++ [{:state, ctx.state}]

              _ ->
                refuse.("need")
            end
        end
    end
  end

  defp handle_paced(event, p, ctx),
    do: [{:push, refusal(event), %{reason: "bad", cycle: p["cycle"]}}, {:state, ctx.state}]

  @impl true
  def join(ctx) do
    [
      {:push, "page",
       %{
         stets: Enum.map(stets(ctx.world_id), &Map.take(&1, [:cycle, :name])),
         writs: writs(ctx.world_id),
         life_ms: life_ms(block(ctx.core, "write"))
       }}
    ]
  end

  # ── the shared page ──

  @doc "Every stet said and not yet settled: `[%{cycle, by, name}]`."
  def stets(world_id) do
    for %{id: "gf_stet:" <> rest} <- Lamps.lit(world_id),
        [c, by, name] <- [String.split(rest, ":", parts: 3)],
        {cycle, ""} <- [Integer.parse(c)],
        do: %{cycle: cycle, by: by, name: name}
  end

  defp stet_of(world_id, c), do: Enum.find(stets(world_id), &(&1.cycle == c))

  @doc "Every word written in the Unwritten right now: `[%{cx, cy, word, by, name, left_ms}]`."
  def writs(world_id) do
    for %{id: "gf_writ:" <> rest, left_ms: left} <- Lamps.lit(world_id),
        [x, y, word, by, name] <- [String.split(rest, ":", parts: 5)],
        {cx, ""} <- [Integer.parse(x)],
        {cy, ""} <- [Integer.parse(y)],
        do: %{cx: cx, cy: cy, word: word, by: by, name: name, left_ms: left}
  end

  # A few coins, once a UTC day per kind (the correlation id), pushed with the new balance.
  defp pay(ctx, kind, coins, now) when coins > 0 do
    cid = correlation(ctx.user_id, kind, DayClock.day_of(now))

    if Economy.granted?(ctx.user_id, cid) do
      []
    else
      opts = [txn_type: "reward", context: %{"source" => "glyphfall_#{kind}"}, correlation_id: cid]

      case Repo.transaction(fn ->
             case Economy.grant_currency(ctx.user_id, @currency, coins, opts) do
               {:ok, _} -> Economy.balance(ctx.user_id, @currency)
               {:error, reason} -> Repo.rollback(reason)
             end
           end) do
        {:ok, balance} -> [{:push, "#{kind}_paid", %{coins: coins, balance: balance}}]
        _ -> []
      end
    end
  end

  defp pay(_ctx, _kind, _coins, _now), do: []

  # ── the spec ──

  defp block(core, key), do: get_in(core, ["glyphfall", key]) || %{}

  defp cell(core) do
    case get_in(core, ["atmosphere", "glyphs", "cell"]) do
      [w, h] when is_number(w) and is_number(h) and w > 0 and h > 0 -> {w, h}
      _ -> {8, 12}
    end
  end

  defp period_ms(cfg), do: max(1000, round(num(cfg["period_s"], 360) * 1000))
  defp life_ms(cfg), do: trunc(min(max(num(cfg["life_s"], 2700), 30), 86_400) * 1000)

  defp dist({ax, ay}, {bx, by}), do: :math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by))

  defp clean_name(n) when is_binary(n), do: n |> String.replace(~r/[^A-Za-z '\-]/u, "") |> String.slice(0, 40)
  defp clean_name(_), do: ""

  defp num(v, _d) when is_number(v), do: v * 1.0
  defp num(_v, d), do: d * 1.0

  defp int(v, _d) when is_integer(v), do: v
  defp int(v, _d) when is_float(v), do: round(v)
  defp int(_v, d), do: d
end
