defmodule Server.Worlds.Farmeadow do
  @moduledoc """
  FARMEADOW's own server hook (docs/world-kit.md, "Your own world director"; docs/worlds/farmeadow.md): the parts of
  living in the meadow that everyone shares or that pay, read from the spec's `farmeadow` block.

    * `kite` `%{post}`: fly a kite from a post on Kite Hill. You must stand within reach of the post (the server's own
      last-known position), paced. A free post: the kite is up for everyone in the world for `warm_seconds`
      (broadcast `kite` `%{post, left_ms, by, name, fresh: true}`); your own kite: the line let out again, the time
      topped up (`fresh: false`). Someone else's: `kite_refused` `%{post, reason: "taken"}`. Other refusals: "no_post",
      "away", "too_soon".
    * `set_out` `%{}` and `arrived` `%{}`: THE LONG WALK. `set_out` is honoured when you stand at the road's south end
      (`walk.start`, within `start_reach` + a margin) and remembers when (per visit). `arrived` at the keep's door
      (`walk.keep`, `keep_reach` + a margin), at least `min_seconds` after setting out, pays `coins` once a UTC day and
      scratches your name into today's door frame: `walk_ok` `%{coins, balance, names}` to you and `walked`
      `%{by, name, names}` to everyone. Refusals `walk_refused` `%{reason}`: "not_set_out", "too_quick", "away",
      "given", "too_soon".
    * `hay_find` `%{}`: the first find in the hay each UTC day, after a game of hide and seek. Who hid where only the
      client knows, so the server checks what it honestly can: you're in the haystack paddock (`hay.rect` grown by a
      margin), paced, and the day's ledger row isn't there yet. Today's thing is `DayClock.shuffle(day, n, 1, salt)`
      (the client's HzMeadow.hay_find). `hay_ok` `%{coins, item, balance}` then the bag; `hay_refused` `%{reason}`:
      "away", "given", "too_soon", "none".

  The shared state (kites up, today's walkers) is kept in `Server.Lamps`' "warm until" table, through its public API:
  `hz_kite:<post>:<name>` while a kite is up, `hz_walked:<day>:<name>` until the end of the UTC day. A restart brings
  the kites down and wipes the door frame for the day, which is fine.

  `join/1` tells a newcomer what's shared now: `meadow` `%{kites, names, walked, hay}`.
  """
  use Server.WorldHook, world: "farmeadow"

  alias Server.{Economy, Lamps, Repo, WorldItems}

  @currency "coins"
  @gap_ms 800
  @margin 40.0
  @day_ms 86_400_000

  # ── pure rules ──────────────────────────────────────────────────────────────────────────────────────

  @doc "Today's find in the hay: the index into `n` finds (the twin of HzMeadow.hay_find)."
  @spec hay_find(integer(), integer(), integer()) :: integer()
  def hay_find(_day, n, _salt) when n <= 0, do: -1
  def hay_find(day, n, salt), do: hd(Server.DayClock.shuffle(day, n, 1, salt))

  @doc "Whether a walk counts (the twin of HzMeadow.walk_counts): set out long enough ago, standing at the door."
  @spec walk_counts?(integer() | nil, integer(), list() | nil, {number(), number()}, number(), number()) :: boolean()
  def walk_counts?(nil, _now, _pos, _keep, _reach, _min_s), do: false

  def walk_counts?(set_out, now, pos, keep, reach, min_s),
    do: now - set_out >= round(min_s * 1000) and Server.WorldHook.near?(pos, keep, reach)

  @doc "A fixed correlation id per player, piece and UTC day, so a payout is made once."
  @spec correlation(String.t(), String.t(), integer()) :: String.t()
  def correlation(user_id, what, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "farmeadow:#{what}:#{user_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  # ── the hook ────────────────────────────────────────────────────────────────────────────────────────

  @impl true
  def join(ctx) do
    day = Server.DayClock.today()

    [
      {:push, "meadow",
       %{
         kites: kites(ctx.world_id),
         names: walkers(ctx.world_id, day),
         walked: Economy.granted?(ctx.user_id, correlation(ctx.user_id, "walk", day)),
         hay: Economy.granted?(ctx.user_id, correlation(ctx.user_id, "hay", day))
       }}
    ]
  end

  @impl true
  def handle("kite", payload, ctx) do
    cfg = cfg(ctx, "kites")
    posts = cfg["posts"] || []
    i = payload["post"]
    last = Map.get(ctx.state, :last_kite)
    state = Map.put(ctx.state, :last_kite, ctx.now)
    name = ctx.name || "Somebody"

    cond do
      not is_integer(i) or i < 0 or i >= length(posts) ->
        [{:push, "kite_refused", %{post: i, reason: "no_post"}}]

      last != nil and ctx.now - last < num(cfg["gap_ms"], 1500) ->
        [{:push, "kite_refused", %{post: i, reason: "too_soon"}}]

      not Server.WorldHook.near?(ctx.pos, at(Enum.at(posts, i)), num(cfg["reach"], 52) + @margin) ->
        [{:push, "kite_refused", %{post: i, reason: "away"}}, {:state, state}]

      true ->
        flier = kite_flier(ctx.world_id, i)

        if flier != nil and flier != name do
          [{:push, "kite_refused", %{post: i, reason: "taken"}}, {:state, state}]
        else
          left = round(num(cfg["warm_seconds"], 600) * 1000)
          Lamps.light(ctx.world_id, "hz_kite:#{i}:#{name}", left)

          [
            {:broadcast, "kite", %{post: i, left_ms: left, by: ctx.user_id, name: name, fresh: flier == nil}},
            {:state, state}
          ]
        end
    end
  end

  def handle("set_out", _payload, ctx) do
    cfg = cfg(ctx, "walk")

    if Server.WorldHook.near?(ctx.pos, at(%{"at" => cfg["start"]}), num(cfg["start_reach"], 200) + @margin) do
      [{:state, Map.put(ctx.state, :set_out, ctx.now)}]
    else
      [{:push, "walk_refused", %{reason: "away"}}]
    end
  end

  def handle("arrived", _payload, ctx) do
    cfg = cfg(ctx, "walk")
    day = Server.DayClock.today()
    last = Map.get(ctx.state, :last_arrived)
    set_out = Map.get(ctx.state, :set_out)
    keep = at(%{"at" => cfg["keep"]})
    reach = num(cfg["keep_reach"], 120) + @margin
    min_s = num(cfg["min_seconds"], 18)
    state = Map.put(ctx.state, :last_arrived, ctx.now)

    cond do
      last != nil and ctx.now - last < @gap_ms ->
        [{:push, "walk_refused", %{reason: "too_soon"}}]

      not Server.WorldHook.near?(ctx.pos, keep, reach) ->
        [{:push, "walk_refused", %{reason: "away"}}, {:state, state}]

      set_out == nil ->
        [{:push, "walk_refused", %{reason: "not_set_out"}}, {:state, state}]

      not walk_counts?(set_out, ctx.now, ctx.pos, keep, reach, min_s) ->
        [{:push, "walk_refused", %{reason: "too_quick"}}, {:state, state}]

      true ->
        state = Map.delete(state, :set_out)

        case pay(ctx.user_id, correlation(ctx.user_id, "walk", day), round(num(cfg["coins"], 4)), nil, "farmeadow_walk") do
          {:ok, paid} ->
            name = ctx.name || "Somebody"
            Lamps.light(ctx.world_id, "hz_walked:#{day}:#{name}", ms_left_today())
            names = walkers(ctx.world_id, day)

            [
              {:push, "walk_ok", Map.put(paid, :names, names)},
              {:broadcast, "walked", %{by: ctx.user_id, name: name, names: names}},
              {:state, state}
            ]

          {:error, :given} ->
            [{:push, "walk_refused", %{reason: "given"}}, {:state, state}]

          {:error, _} ->
            [{:push, "walk_refused", %{reason: "none"}}, {:state, state}]
        end
    end
  end

  def handle("hay_find", _payload, ctx) do
    cfg = cfg(ctx, "hay")
    day = Server.DayClock.today()
    finds = cfg["finds"] || []
    last = Map.get(ctx.state, :last_hay)
    state = Map.put(ctx.state, :last_hay, ctx.now)

    cond do
      last != nil and ctx.now - last < @gap_ms ->
        [{:push, "hay_refused", %{reason: "too_soon"}}]

      finds == [] ->
        [{:push, "hay_refused", %{reason: "none"}}]

      not in_rect?(ctx.pos, cfg["rect"], @margin) ->
        [{:push, "hay_refused", %{reason: "away"}}, {:state, state}]

      true ->
        item = Enum.at(finds, hay_find(day, length(finds), round(num(cfg["salt"], 0))))["item"]

        case pay(ctx.user_id, correlation(ctx.user_id, "hay", day), round(num(cfg["coins"], 3)), item, "farmeadow_hay") do
          {:ok, paid} -> [{:push, "hay_ok", paid}, :inventory, {:state, state}]
          {:error, :given} -> [{:push, "hay_refused", %{reason: "given"}}, {:state, state}]
          {:error, _} -> [{:push, "hay_refused", %{reason: "none"}}, {:state, state}]
        end
    end
  end

  def handle(_event, _payload, _ctx), do: []

  # ── shared state ────────────────────────────────────────────────────────────────────────────────────

  @doc "Every kite up in a world: `[%{post, left_ms, name}]`."
  def kites(world_id) do
    for %{id: "hz_kite:" <> rest, left_ms: left} <- Lamps.lit(world_id),
        [post, name] <- [String.split(rest, ":", parts: 2)],
        {i, ""} <- [Integer.parse(post)],
        do: %{post: i, left_ms: left, name: name}
  end

  @doc "Who walked the long road in a world today: names, in order."
  def walkers(world_id, day) do
    prefix = "hz_walked:#{day}:"

    for %{id: id} <- Lamps.lit(world_id), String.starts_with?(id, prefix),
        do: String.replace_prefix(id, prefix, "")
  end

  defp kite_flier(world_id, i) do
    Enum.find_value(kites(world_id), fn k -> if k.post == i, do: k.name end)
  end

  defp ms_left_today do
    now = System.system_time(:millisecond)
    @day_ms - rem(now, @day_ms) + 60_000
  end

  # ── helpers ─────────────────────────────────────────────────────────────────────────────────────────

  defp cfg(ctx, key), do: get_in(ctx.core || %{}, ["farmeadow", key]) || %{}

  defp at(%{"at" => [x, y]}) when is_number(x) and is_number(y), do: {x, y}
  defp at(_), do: {1.0e9, 1.0e9}

  defp in_rect?([px, py], [[x0, y0], [x1, y1]], m) when is_number(px) and is_number(py),
    do: px >= x0 - m and px <= x1 + m and py >= y0 - m and py <= y1 + m

  defp in_rect?(_pos, _rect, _m), do: false

  # Coins (and maybe a thing), once (the correlation id), in one transaction.
  defp pay(user_id, cid, coins, item_key, source) do
    if Economy.granted?(user_id, cid) do
      {:error, :given}
    else
      item_id = if is_binary(item_key), do: Map.get(WorldItems.ids([item_key]), item_key)
      opts = [txn_type: "reward", context: %{"source" => source}, correlation_id: cid]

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

  defp num(v, _default) when is_number(v), do: v
  defp num(_v, default), do: default
end
