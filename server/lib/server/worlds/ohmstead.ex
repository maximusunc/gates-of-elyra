defmodule Server.Worlds.Ohmstead do
  @moduledoc """
  OHMSTEAD's own server hook (docs/world-kit.md, "Your own world director"; docs/worlds/ohmstead.md): the parts of
  living inside the machine that everyone shares or that pay, read from the spec's `ohmstead` block.

    * `send_spark` `%{slug}`: THE LINES OUT. Every world in the catalog has a line out of Ohmstead, in the
      directory's own order (`Server.Worlds.directory/1`, the same page the client draws). Standing at that line's
      plug (the server's own last-known position, within `reach` + a margin), one spark (item 260, what the Arcade
      pays in) is taken and the line burns bright for everyone in the world for `warm_seconds`; each spark is its
      own, so several make it brighter. Broadcast `spark_sent` `%{slug, name, by, lines}`; refusals `spark_refused`
      `%{slug, reason}`: "no_line", "away", "no_spark", "too_soon". Then the bag is pushed again.
    * `px` `%{c, r, on}`: THE DRAFT. A cell of the drafting floor you're standing by (its centre within `reach` +
      a margin of the server's position) takes your light (`on`) or goes dark again. It stays lit `fade_seconds`.
      Broadcast `px` `%{c, r, on, by}`. If the floor now holds today's picture (`find_picture/4`, the client's
      OhMachine twin; which picture is `picture_index/3`), the machine takes it: its cells go dark, everyone who drew
      part of it is noted for the day, and `kept` `%{pic, name, at, cells, by, names}` goes to everyone.
    * `draft_claim` `%{}`: the thanks for a kept picture: `coins`, once a UTC day, only for someone noted today.
      `draft_paid` `%{coins, balance}` or `draft_refused` `%{reason}` ("not_kept", "given", "too_soon").

  The shared state lives in `Server.Lamps`' "warm until" table, through its public API (as Farmeadow's kites do):
  `oh_line:<slug>:<ms>:<name>` while a sent spark burns, `oh_px:<c>:<r>:<user_id>:<name>` while a cell is lit,
  `oh_kept:<day>:<user_id>` until the day ends. A cell is put out by lighting it for 0 ms. A restart puts every line
  and cell out and forgets the day's notes, which is fine.

  `join/1` tells a newcomer what's shared now: `machine` `%{lines, draft, claim}`.
  """
  use Server.WorldHook, world: "ohmstead"

  alias Server.{Economy, Lamps, Repo}

  @currency "coins"
  @spark_id 260
  @margin 28.0
  @px_gap_ms 40
  @claim_gap_ms 1500
  @day_ms 86_400_000

  # ── pure rules ──────────────────────────────────────────────────────────────────────────────────────

  @doc "Today's picture: its index into `n` pictures (the twin of OhMachine.picture_index)."
  @spec picture_index(integer(), integer(), integer()) :: integer()
  def picture_index(_day, n, _salt) when n <= 0, do: -1
  def picture_index(day, n, salt), do: hd(Server.DayClock.shuffle(day, n, 1, salt))

  @doc """
  Where on a `cols` x `rows_n` floor a picture's rows ("X" lit, "." dark) are, every X lit and every . in its own
  box dark: `{col, row}` of its top-left, or nil. `lit` is a MapSet of `{c, r}`. Scanned top to bottom, left to
  right (the twin of OhMachine.find_picture).
  """
  @spec find_picture(MapSet.t(), [String.t()], integer(), integer()) :: {integer(), integer()} | nil
  def find_picture(_lit, [], _cols, _rows_n), do: nil

  def find_picture(lit, rows, cols, rows_n) do
    h = length(rows)
    w = String.length(hd(rows))
    grid = for {line, r} <- Enum.with_index(rows), {ch, c} <- Enum.with_index(String.graphemes(line)), do: {c, r, ch == "X"}

    if h > rows_n or w > cols do
      nil
    else
      Enum.find_value(for(oy <- 0..(rows_n - h), ox <- 0..(cols - w), do: {ox, oy}), fn {ox, oy} ->
        if Enum.all?(grid, fn {c, r, x} -> MapSet.member?(lit, {ox + c, oy + r}) == x end), do: {ox, oy}
      end)
    end
  end

  @doc "A picture's lit cells, offset to `{ox, oy}`."
  def picture_cells(rows, {ox, oy}) do
    for {line, r} <- Enum.with_index(rows), {"X", c} <- Enum.with_index(String.graphemes(line)), do: {ox + c, oy + r}
  end

  @doc "A fixed correlation id per player, piece and UTC day, so a payout is made once."
  @spec correlation(String.t(), String.t(), integer()) :: String.t()
  def correlation(user_id, what, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "ohmstead:#{what}:#{user_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  # ── the hook ────────────────────────────────────────────────────────────────────────────────────────

  @impl true
  def join(ctx) do
    day = Server.DayClock.today()

    [
      {:push, "machine",
       %{
         lines: lines(ctx.world_id),
         draft: draft(ctx.world_id),
         claim: Lamps.warm?(ctx.world_id, kept_id(day, ctx.user_id)) and
           not Economy.granted?(ctx.user_id, correlation(ctx.user_id, "draft", day))
       }}
    ]
  end

  @impl true
  def handle("send_spark", payload, ctx) do
    cfg = cfg(ctx, "lines_out")
    slug = payload["slug"]
    last = Map.get(ctx.state, :last_spark)
    state = Map.put(ctx.state, :last_spark, ctx.now)

    cond do
      not is_binary(slug) or byte_size(slug) > 64 ->
        [{:push, "spark_refused", %{slug: nil, reason: "no_line"}}]

      last != nil and ctx.now - last < num(cfg["gap_ms"], 2000) ->
        [{:push, "spark_refused", %{slug: slug, reason: "too_soon"}}]

      true ->
        case plug(ctx, cfg, slug) do
          nil ->
            [{:push, "spark_refused", %{slug: slug, reason: "no_line"}}, {:state, state}]

          at ->
            if Server.WorldHook.near?(ctx.pos, at, num(cfg["reach"], 20) + @margin) do
              send_spark(ctx, cfg, slug, state)
            else
              [{:push, "spark_refused", %{slug: slug, reason: "away"}}, {:state, state}]
            end
        end
    end
  end

  def handle("px", payload, ctx) do
    cfg = cfg(ctx, "draft")
    cols = round(num(cfg["cols"], 0))
    rows_n = round(num(cfg["rows"], 0))
    {c, r, on} = {payload["c"], payload["r"], payload["on"]}
    last = Map.get(ctx.state, :last_px)

    cond do
      not (is_integer(c) and is_integer(r) and is_boolean(on)) or c < 0 or r < 0 or c >= cols or r >= rows_n ->
        []

      last != nil and ctx.now - last < @px_gap_ms ->
        []

      not Server.WorldHook.near?(ctx.pos, cell_centre(cfg, c, r), num(cfg["reach"], 44) + @margin) ->
        [{:state, Map.put(ctx.state, :last_px, ctx.now)}]

      true ->
        state = Map.put(ctx.state, :last_px, ctx.now)
        put_out(ctx.world_id, c, r)
        if on, do: Lamps.light(ctx.world_id, px_id(c, r, ctx.user_id, ctx.name), round(num(cfg["fade_seconds"], 1200) * 1000))
        [{:broadcast, "px", %{c: c, r: r, on: on, by: ctx.user_id}}, {:state, state}] ++ if(on, do: keep(ctx, cfg), else: [])
    end
  end

  def handle("draft_claim", _payload, ctx) do
    cfg = cfg(ctx, "draft")
    day = Server.DayClock.today()
    last = Map.get(ctx.state, :last_claim)
    state = Map.put(ctx.state, :last_claim, ctx.now)

    cond do
      last != nil and ctx.now - last < @claim_gap_ms ->
        [{:push, "draft_refused", %{reason: "too_soon"}}]

      not Lamps.warm?(ctx.world_id, kept_id(day, ctx.user_id)) ->
        [{:push, "draft_refused", %{reason: "not_kept"}}, {:state, state}]

      true ->
        case pay(ctx.user_id, correlation(ctx.user_id, "draft", day), round(num(cfg["coins"], 3))) do
          {:ok, paid} -> [{:push, "draft_paid", paid}, {:state, state}]
          {:error, _} -> [{:push, "draft_refused", %{reason: "given"}}, {:state, state}]
        end
    end
  end

  def handle(_event, _payload, _ctx), do: []

  # ── the Lines Out ───────────────────────────────────────────────────────────────────────────────────

  # Where `slug`'s plug is: its place in the directory's first page (what the client draws), down the panel.
  defp plug(ctx, cfg, slug) do
    slots = cfg["slots"] |> num(22) |> round() |> max(1) |> min(40)
    {cards, _more} = Server.Worlds.directory(limit: slots, exclude: ctx.world_id)

    case Enum.find_index(cards, &(&1.slug == slug)) do
      nil ->
        nil

      i ->
        case cfg["panel"] do
          [x, y] when is_number(x) and is_number(y) -> {x, y + i * num(cfg["spacing"], 24)}
          _ -> nil
        end
    end
  end

  defp send_spark(ctx, cfg, slug, state) do
    opts = [txn_type: "consume", context: %{"source" => "ohmstead_line", "slug" => slug}]

    case Economy.consume(ctx.user_id, @spark_id, 1, opts) do
      {:ok, _left} ->
        name = ctx.name || "Somebody"
        Lamps.light(ctx.world_id, "oh_line:#{slug}:#{System.system_time(:millisecond)}:#{name}",
          round(num(cfg["warm_seconds"], 1800) * 1000))

        [
          {:broadcast, "spark_sent", %{slug: slug, name: name, by: ctx.user_id, lines: lines(ctx.world_id)}},
          :inventory,
          {:state, state}
        ]

      {:error, _} ->
        [{:push, "spark_refused", %{slug: slug, reason: "no_spark"}}, {:state, state}]
    end
  end

  @doc "Every line burning with sent sparks in a world: `[%{slug, sparks, names, left_ms}]` (longest left)."
  def lines(world_id) do
    world_id
    |> Lamps.lit()
    |> Enum.flat_map(fn
      %{id: "oh_line:" <> rest, left_ms: left} ->
        case String.split(rest, ":", parts: 3) do
          [slug, _ms, name] -> [{slug, name, left}]
          _ -> []
        end

      _ ->
        []
    end)
    |> Enum.group_by(fn {slug, _, _} -> slug end)
    |> Enum.map(fn {slug, sent} ->
      %{
        slug: slug,
        sparks: length(sent),
        names: sent |> Enum.map(&elem(&1, 1)) |> Enum.uniq(),
        left_ms: sent |> Enum.map(&elem(&1, 2)) |> Enum.max()
      }
    end)
    |> Enum.sort_by(& &1.slug)
  end

  # ── the Draft ───────────────────────────────────────────────────────────────────────────────────────

  @doc "Every lit cell of a world's Draft: `[%{c, r, by, name, left_ms}]`."
  def draft(world_id) do
    for %{id: "oh_px:" <> rest, left_ms: left} <- Lamps.lit(world_id),
        [cs, rs, by, name] <- [String.split(rest, ":", parts: 4)],
        {c, ""} <- [Integer.parse(cs)],
        {r, ""} <- [Integer.parse(rs)],
        do: %{c: c, r: r, by: by, name: name, left_ms: left}
  end

  defp put_out(world_id, c, r) do
    for %{c: ^c, r: ^r, by: by, name: name} <- draft(world_id), do: Lamps.light(world_id, px_id(c, r, by, name), 0)
    :ok
  end

  # If the floor now holds today's picture, the machine takes it.
  defp keep(ctx, cfg) do
    pictures = cfg["pictures"] || []
    day = Server.DayClock.today()
    i = picture_index(day, length(pictures), round(num(cfg["salt"], 0)))
    pic = if i >= 0, do: Enum.at(pictures, i)
    rows = (pic && pic["rows"]) || []
    cells = draft(ctx.world_id)
    lit = MapSet.new(cells, &{&1.c, &1.r})

    case pic && find_picture(lit, rows, round(num(cfg["cols"], 0)), round(num(cfg["rows"], 0))) do
      {ox, oy} ->
        taken = MapSet.new(picture_cells(rows, {ox, oy}))
        drew = Enum.filter(cells, &MapSet.member?(taken, {&1.c, &1.r}))
        for cell <- drew, do: Lamps.light(ctx.world_id, px_id(cell.c, cell.r, cell.by, cell.name), 0)
        by = drew |> Enum.map(& &1.by) |> Enum.uniq()
        for u <- by, do: Lamps.light(ctx.world_id, kept_id(day, u), ms_left_today())

        [
          {:broadcast, "kept",
           %{
             pic: pic["key"],
             name: pic["name"],
             at: [ox, oy],
             cells: Enum.map(taken, fn {c, r} -> [c, r] end) |> Enum.sort(),
             by: by,
             names: drew |> Enum.map(& &1.name) |> Enum.uniq()
           }}
        ]

      _ ->
        []
    end
  end

  defp px_id(c, r, by, name), do: "oh_px:#{c}:#{r}:#{by}:#{name || "Somebody"}"
  defp kept_id(day, user_id), do: "oh_kept:#{day}:#{user_id}"

  defp cell_centre(cfg, c, r) do
    cell = num(cfg["cell"], 32)

    case cfg["origin"] do
      [x, y] when is_number(x) and is_number(y) -> {x + (c + 0.5) * cell, y + (r + 0.5) * cell}
      _ -> {1.0e9, 1.0e9}
    end
  end

  defp ms_left_today do
    now = System.system_time(:millisecond)
    @day_ms - rem(now, @day_ms) + 60_000
  end

  # ── helpers ─────────────────────────────────────────────────────────────────────────────────────────

  defp cfg(ctx, key), do: get_in(ctx.core || %{}, ["ohmstead", key]) || %{}

  defp pay(user_id, cid, coins) do
    if Economy.granted?(user_id, cid) do
      {:error, :given}
    else
      opts = [txn_type: "reward", context: %{"source" => "ohmstead_draft"}, correlation_id: cid]

      Repo.transaction(fn ->
        if coins > 0 do
          case Economy.grant_currency(user_id, @currency, coins, opts) do
            {:ok, _} -> :ok
            {:error, reason} -> Repo.rollback(reason)
          end
        end

        %{coins: coins, balance: Economy.balance(user_id, @currency)}
      end)
    end
  end

  defp num(v, _default) when is_number(v), do: v
  defp num(_v, default), do: default
end
