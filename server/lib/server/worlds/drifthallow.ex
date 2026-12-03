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
  """
  use Server.WorldHook, world: "drifthallow"

  alias Server.{DailyFinds, DayClock}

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

  def handle(_event, _payload, _ctx), do: []

  defp stamp(ctx), do: {:state, Map.put(ctx.state, :last_find, ctx.now)}

  defp clamp(v, lo, hi, _d) when is_integer(v), do: v |> max(lo) |> min(hi)
  defp clamp(_v, _lo, _hi, d), do: d
end
