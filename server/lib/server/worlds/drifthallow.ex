defmodule Server.Worlds.Drifthallow do
  @moduledoc """
  DRIFTHALLOW's own server hook (docs/world-kit.md, "Your own world director"; docs/worlds/drifthallow.md): the one
  thing in "living in Drifthallow" the server must decide, read from the spec's `dh_life.tracks` block.

    * `track_find` `%{trail: i}`: take what last night's creature left at the end of its line. Five creatures' lines
      are authored (`trails`); one is fresh each UTC day (`today_trail/3`, `Server.DayClock.pick/3` over the block's
      `rule`, the twin of the client's DhSnow.today_trail, held to the same vectors). The server checks that `i` is
      today's line, that you are standing at its end (your own last-known position, within `reach`), the pace, and the
      day's ledger row: the find pays `coins` and that creature's own `item` once a UTC day per player, under a fixed
      correlation id (`Server.DailyFinds.correlation/5` and `claim/5`, the kit's daily-find payout, reused). It cannot
      tell that a fox led you there (that happens on your screen), which is why it pays only a little.
      Replies: `track_find_ok` `%{trail, coins, item, count, balance}` (then the bag), or `track_find_refused`
      `%{trail, reason}`: "no_trail", "not_today", "away", "given", "too_soon".

  And the snowmen (the owner's yes, 2026-12-06; the spec's `dh_life.snowmen`, rules in `Server.Worlds.DhSnowman`):

    * `snowman` `%{spot: i, form}`: a touch at one of the authored patches, standing at it (`reach` + a little),
      one every `gap_s`. It adds the next step (roll, bigger, the middle, the head, the face), or pats a finished one
      that has started to slump back up to its full time, or is refused while it stands ("standing"). Everyone in the
      world gets `snowman` `%{snowmen, spot, kind, by, name}`. The one who finishes it names their companion's
      shape (`form`), which chooses what it wears on its head. Everyone who helped is remembered until it has gone.
    * `snowman_paid` `%{spot: i}`: a helper asks for their share once the snowman is finished (the server checks it
      is, and that they helped). It pays `coins` once a UTC day per player, under a fixed correlation id
      (`DailyFinds`), as `snowman_paid`. The finisher is paid at once.
    * On join: `snowmen` `%{snowmen: [%{spot, steps, left_ms, topper}]}`. Refusals: `snowman_refused`
      `%{spot, reason}`: "no_spot", "too_soon", "away", "standing", "not_yours".

  Skating is drawn and felt on each screen only, and ice fishing is the shared fishing, told where the holes are
  and what bites by the spec's `fishing` block (`Server.Fishing.catches_for/1`, `at_hole?/2`).
  """
  use Server.WorldHook, world: "drifthallow"

  alias Server.{DailyFinds, DayClock, Lamps}
  alias Server.Worlds.DhSnowman

  @currency "coins"
  @gap_ms 1_000

  @doc "Today's fresh line among `n` (an index), or nil. `rule` is a DayClock rule."
  @spec today_trail(integer(), non_neg_integer(), map() | nil) :: non_neg_integer() | nil
  def today_trail(_day, n, _rule) when n <= 0, do: nil
  def today_trail(day, n, rule), do: day |> DayClock.pick(n, rule || %{}) |> List.first()

  @doc "The tracks block of a spec core: `%{trails, rule, reach, coins, count}` (trails: [%{key, item, end}])."
  @spec config(map() | nil) :: map()
  def config(core) do
    t = (is_map(core) && get_in(core, ["dh_life", "tracks"])) || %{}

    trails =
      for tr <- List.wrap(t["trails"]), is_map(tr) do
        end_at =
          case List.last(List.wrap(tr["trail"])) do
            [x, y] when is_number(x) and is_number(y) -> {x, y}
            _ -> nil
          end

        %{key: tr["key"], item: tr["item"], end: end_at}
      end

    %{
      trails: trails,
      rule: if(is_map(t["rule"]), do: t["rule"], else: %{}),
      reach: if(is_number(t["reach"]) and t["reach"] > 0, do: min(t["reach"] * 1.0, 200.0), else: 70.0),
      coins: clamp(t["coins"], 0, 5, 3),
      count: clamp(t["count"], 1, 3, 1)
    }
  end

  @impl true
  def handle("track_find", %{"trail" => i}, ctx) when is_integer(i) do
    cfg = config(ctx.core)
    trail = if i >= 0, do: Enum.at(cfg.trails, i)
    last = Map.get(ctx.state, :last_find)
    day = DayClock.day_of(System.os_time(:millisecond))

    cond do
      trail == nil or trail.end == nil ->
        [{:push, "track_find_refused", %{trail: i, reason: "no_trail"}}]

      last != nil and ctx.now - last < @gap_ms ->
        [{:push, "track_find_refused", %{trail: i, reason: "too_soon"}}]

      today_trail(day, length(cfg.trails), cfg.rule) != i ->
        [{:push, "track_find_refused", %{trail: i, reason: "not_today"}}, stamp(ctx)]

      not Server.WorldHook.near?(ctx.pos, trail.end, cfg.reach) ->
        [{:push, "track_find_refused", %{trail: i, reason: "away"}}, stamp(ctx)]

      true ->
        find = %{key: "dh_tracks", per: "day", coins: cfg.coins, item: trail.item, count: cfg.count}
        cid = DailyFinds.correlation(ctx.user_id, ctx.world_id, find, day, i)

        case DailyFinds.claim(ctx.user_id, find, cid, @currency, %{"world" => "drifthallow", "trail" => trail.key}) do
          {:ok, paid} ->
            [{:push, "track_find_ok", Map.put(paid, :trail, i)}, :inventory, stamp(ctx)]

          {:error, :given} ->
            [{:push, "track_find_refused", %{trail: i, reason: "given"}}, stamp(ctx)]

          {:error, _} ->
            [{:push, "track_find_refused", %{trail: i, reason: "no_trail"}}, stamp(ctx)]
        end
    end
  end

  # ── A SNOWMAN TO BUILD (the owner's yes, 2026-12-06): four authored patches (`dh_life.snowmen.spots`), shared by
  # everyone in the world. The state lives in Server.Lamps' warm-until table (like the other worlds' timed shared
  # things), so a snowman is gone after a restart, as it would be by morning anyway:
  #   "dh_sm:<spot>:<steps>"   until it has gone (its steps, and how long it has left)
  #   "dh_smt:<spot>:<topper>" what a companion gave it as it was finished
  #   "dh_smby:<spot>:<user>"  who helped build it (each paid once a UTC day when it's finished)

  def handle("snowman", %{"spot" => i} = p, ctx) when is_integer(i) do
    cfg = snow_cfg(ctx.core)
    spot = spot_at(cfg, i)
    last = Map.get(ctx.state, :last_snow)

    cond do
      spot == nil ->
        [{:push, "snowman_refused", %{spot: i, reason: "no_spot"}}]

      last != nil and ctx.now - last < round(num(cfg["gap_s"], 2.5) * 1000) ->
        [{:push, "snowman_refused", %{spot: i, reason: "too_soon"}}]

      not Server.WorldHook.near?(ctx.pos, spot, num(cfg["reach"], 44) + 20) ->
        [{:push, "snowman_refused", %{spot: i, reason: "away"}}, snow_stamp(ctx)]

      true ->
        %{steps: k, left_ms: left} = snowman(ctx.world_id, i)

        case DhSnowman.action(k, left, cfg) do
          "none" ->
            [{:push, "snowman_refused", %{spot: i, reason: "standing"}}, snow_stamp(ctx)]

          "pat" ->
            relight(ctx.world_id, i, DhSnowman.life_ms(k, cfg))
            [{:broadcast, "snowman", snow_payload(ctx, cfg, i, "pat")}, snow_stamp(ctx)]

          "step" ->
            k2 = if left <= 0, do: 1, else: k + 1
            life = DhSnowman.life_ms(k2, cfg)
            if left > 0, do: Lamps.light(ctx.world_id, "dh_sm:#{i}:#{k}", 0)
            Lamps.light(ctx.world_id, "dh_sm:#{i}:#{k2}", life)
            if k2 >= DhSnowman.steps(), do: Lamps.light(ctx.world_id, "dh_smt:#{i}:#{topper(cfg, p["form"])}", life)
            relight(ctx.world_id, i, life)
            Lamps.light(ctx.world_id, "dh_smby:#{i}:#{ctx.user_id}", life)
            out = [{:broadcast, "snowman", snow_payload(ctx, cfg, i, "step")}, snow_stamp(ctx)]
            if k2 >= DhSnowman.steps(), do: out ++ snow_pay(ctx, cfg, i), else: out
        end
    end
  end

  # A helper hears the snowman they helped with is finished, and asks to be paid (the server checks it's true).
  def handle("snowman_paid", %{"spot" => i}, ctx) when is_integer(i) do
    cfg = snow_cfg(ctx.core)
    last = Map.get(ctx.state, :last_paid)
    %{steps: k, left_ms: left} = snowman(ctx.world_id, i)

    cond do
      spot_at(cfg, i) == nil -> [{:push, "snowman_refused", %{spot: i, reason: "no_spot"}}]
      last != nil and ctx.now - last < @gap_ms -> [{:push, "snowman_refused", %{spot: i, reason: "too_soon"}}]
      k < DhSnowman.steps() or left <= 0 or not Lamps.warm?(ctx.world_id, "dh_smby:#{i}:#{ctx.user_id}") ->
        [{:push, "snowman_refused", %{spot: i, reason: "not_yours"}}, {:state, Map.put(ctx.state, :last_paid, ctx.now)}]
      true -> snow_pay(ctx, cfg, i) ++ [{:state, Map.put(ctx.state, :last_paid, ctx.now)}]
    end
  end

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx) do
    cfg = snow_cfg(ctx.core)
    if spots(cfg) == [], do: [], else: [{:push, "snowmen", %{snowmen: snowmen(ctx.world_id, cfg)}}]
  end

  @doc "The snowmen block of a spec core (`dh_life.snowmen`)."
  def snow_cfg(core), do: (is_map(core) && get_in(core, ["dh_life", "snowmen"])) || %{}

  defp spots(cfg), do: for(%{"at" => [x, y]} <- List.wrap(cfg["spots"]), is_number(x) and is_number(y), do: {x, y})
  defp spot_at(cfg, i) when i >= 0, do: Enum.at(spots(cfg), i)
  defp spot_at(_cfg, _i), do: nil

  @doc "Snowman `i` in this world right now: `%{steps, left_ms, topper}` (steps 0 and left 0: an untouched patch)."
  def snowman(world_id, i) do
    lit = Lamps.lit(world_id)
    si = Integer.to_string(i)

    {k, left} =
      Enum.reduce(lit, {0, 0}, fn %{id: id, left_ms: l}, acc ->
        case String.split(id, ":") do
          ["dh_sm", ^si, ks] ->
            case Integer.parse(ks) do
              {n, ""} when n > elem(acc, 0) -> {n, l}
              _ -> acc
            end

          _ ->
            acc
        end
      end)

    t = Enum.find_value(lit, "", fn %{id: id} -> match?("dh_smt:" <> _, id) && topper_of(id, i) end)
    %{steps: k, left_ms: left, topper: t || ""}
  end

  defp topper_of(id, i) do
    case String.split(id, ":") do
      ["dh_smt", s, t] -> if s == "#{i}", do: t
      _ -> nil
    end
  end

  @doc "Every snowman in this world: `[%{spot, steps, left_ms, topper}]`."
  def snowmen(world_id, cfg) do
    for {_at, i} <- Enum.with_index(spots(cfg)), do: Map.put(snowman(world_id, i), :spot, i)
  end

  defp snow_payload(ctx, cfg, i, kind) do
    %{snowmen: snowmen(ctx.world_id, cfg), spot: i, kind: kind, by: ctx.user_id, name: ctx.name || ""}
  end

  # every key of snowman `i` (its steps, its topper, its builders) stands `life` from now
  defp relight(world_id, i, life) do
    for %{id: id} <- Lamps.lit(world_id),
        String.starts_with?(id, "dh_sm:#{i}:") or String.starts_with?(id, "dh_smt:#{i}:") or
          String.starts_with?(id, "dh_smby:#{i}:"),
        do: Lamps.light(world_id, id, life)
  end

  defp topper(cfg, form) do
    map = if is_map(cfg["toppers"]), do: cfg["toppers"], else: %{}
    if is_binary(form) and is_binary(map[form]), do: map[form], else: "sprig"
  end

  defp snow_pay(ctx, cfg, i) do
    day = DayClock.day_of(System.os_time(:millisecond))
    find = %{key: "dh_snowman", per: "day", coins: clamp(cfg["coins"], 0, 5, 3), item: nil, count: 1}
    cid = DailyFinds.correlation(ctx.user_id, ctx.world_id, find, day, 0)

    case DailyFinds.claim(ctx.user_id, find, cid, @currency, %{"world" => "drifthallow", "snowman" => i}) do
      {:ok, paid} -> [{:push, "snowman_paid", Map.put(paid, :spot, i)}]
      _ -> []
    end
  end

  defp snow_stamp(ctx), do: {:state, Map.put(ctx.state, :last_snow, ctx.now)}

  defp num(v, _d) when is_number(v), do: v * 1.0
  defp num(_v, d), do: d * 1.0

  defp stamp(ctx), do: {:state, Map.put(ctx.state, :last_find, ctx.now)}

  defp clamp(v, lo, hi, _d) when is_integer(v), do: v |> max(lo) |> min(hi)
  defp clamp(_v, _lo, _hi, d), do: d
end
