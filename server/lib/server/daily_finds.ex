defmodule Server.DailyFinds do
  @moduledoc """
  THE WORLD KIT's DAILY FINDS (docs/world-kit.md, "A daily find"): a small something waiting at a place, worth a few
  coins (and maybe one of the world's own items) once a UTC day for each player. Generalised from Dozewood's three
  bespoke gifts (the Nightly Dream's lantern, the Moon-Hollow's, the Sleepwalker's), which keep their own messages.

  A world declares them in its spec core's `hangout.daily_finds`:

      "daily_finds": [
        {"key": "tide_glass", "spots": [[400, 120], [900, -300], [-200, 640]], "reach": 60,
         "rule": {"mode": "shuffle", "per_day": 1, "salt": 14},
         "coins": 3, "item": "eb_cockle", "count": 1, ...presentation keys the server ignores...}
      ]

    * `spots`: where it may be; `rule` (`Server.DayClock.pick/3`) says which of them are live today (no rule: all).
    * `reach`: how near the spot you must stand (default 70, at most 200).
    * `coins` (0..20) and/or `item` (an item key, built-in or the world's own) x `count` (1..5): the payout.
    * `per` "day" (default): once per find per player per UTC day, whichever spot. "spot": once per spot per day.

  The server checks what it honestly can: this world has the find, the spot is one of today's, you're standing at it
  (your own last-known position), the day's ledger row isn't there yet (`correlation/5`, a fixed id per player, world,
  find, day and spot; like `Server.DreamAlmanac.gift_correlation/3`), so no table. Anything that happens only on your
  screen (a companion leading you there, a night only you can see) is the client's: keep payouts small.

  Pure functions apart from `claim/5` (one ledgered transaction).
  """

  alias Server.{DayClock, Economy, Repo, WorldItems}

  @default_reach 70.0
  @max_reach 200.0
  @max_finds 16
  @max_spots 32
  @max_coins 20
  @max_count 5
  @min_gap_ms 1_000

  @doc "A world's daily finds from its spec core: `[%{key, spots, reach, rule, coins, item, count, per}]` ([] for none)."
  @spec config(map() | nil) :: [map()]
  def config(core) when is_map(core) do
    case get_in(core, ["hangout", "daily_finds"]) do
      list when is_list(list) -> list |> Enum.flat_map(&parse/1) |> Enum.uniq_by(& &1.key) |> Enum.take(@max_finds)
      _ -> []
    end
  end

  def config(_core), do: []

  defp parse(%{"key" => key, "spots" => spots} = f) when is_binary(key) and is_list(spots) do
    at =
      spots
      |> Enum.flat_map(fn
        [x, y] when is_number(x) and is_number(y) -> [{x, y}]
        _ -> []
      end)
      |> Enum.take(@max_spots)

    if at == [] or not Regex.match?(~r/^[a-z0-9_]{1,32}$/, key) do
      []
    else
      [
        %{
          key: key,
          spots: at,
          reach: if(is_number(f["reach"]) and f["reach"] > 0, do: min(f["reach"] * 1.0, @max_reach), else: @default_reach),
          rule: if(is_map(f["rule"]), do: f["rule"], else: nil),
          coins: clamp_int(f["coins"], 0, @max_coins, 0),
          item: if(is_binary(f["item"]) and f["item"] != "", do: f["item"], else: nil),
          count: clamp_int(f["count"], 1, @max_count, 1),
          per: if(f["per"] == "spot", do: "spot", else: "day")
        }
      ]
    end
  end

  defp parse(_), do: []

  @doc "The find with this key, or nil."
  @spec find([map()], term()) :: map() | nil
  def find(finds, key) when is_binary(key), do: Enum.find(finds, &(&1.key == key))
  def find(_finds, _key), do: nil

  @doc "The spot indices of `find` that are live on UTC `day`."
  @spec today(map(), integer()) :: [non_neg_integer()]
  def today(find, day), do: DayClock.pick(day, length(find.spots), find.rule)

  @doc """
  Whether a claim on `find`'s spot `spot` is honoured on `day` for a player at `pos` (`[x, y]` or nil): `:ok`, or
  `{:error, reason}`: "no_find" (no such find here), "not_today" (that spot isn't live today), "away".
  """
  @spec judge(map() | nil, term(), integer(), term()) :: :ok | {:error, String.t()}
  def judge(nil, _spot, _day, _pos), do: {:error, "no_find"}

  def judge(find, spot, day, pos) when is_integer(spot) and spot >= 0 do
    case Enum.at(find.spots, spot) do
      nil ->
        {:error, "no_find"}

      {x, y} ->
        cond do
          spot not in today(find, day) -> {:error, "not_today"}
          not near?(pos, {x, y}, find.reach) -> {:error, "away"}
          true -> :ok
        end
    end
  end

  def judge(_find, _spot, _day, _pos), do: {:error, "no_find"}

  @doc """
  The ledger correlation id for `user_id`'s claim on `world_id`'s find `key` on `day` (with the spot when the find pays
  per spot): the same every time, so a second claim finds the first.
  """
  @spec correlation(String.t(), String.t(), map(), integer(), integer()) :: String.t()
  def correlation(user_id, world_id, find, day, spot) do
    tag = if find.per == "spot", do: "#{find.key}:#{spot}", else: find.key

    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "daily_find:#{user_id}:#{world_id}:#{tag}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  @doc "Whether a claim at `now_ms` is allowed, given the time of this player's last one (or nil)."
  @spec allow?(integer() | nil, integer()) :: boolean()
  def allow?(nil, _now_ms), do: true
  def allow?(last_ms, now_ms), do: now_ms - last_ms >= @min_gap_ms

  @doc """
  Pay `user_id` for `find` (already judged), under `cid`: the coins and the item in one transaction, both ledgered under
  `cid`. `{:ok, %{coins, item, count, balance}}` (item nil when it pays none, or its key names no item), or
  `{:error, :given}` when the day's row is already there. A find must pay something (coins, or an item that exists):
  one that pays nothing writes no row, so it is never "given".
  """
  @spec claim(Ecto.UUID.t(), map(), String.t(), String.t(), map()) :: {:ok, map()} | {:error, term()}
  def claim(user_id, find, cid, currency, context) do
    if Economy.granted?(user_id, cid) do
      {:error, :given}
    else
      item_id = if find.item, do: Map.get(WorldItems.ids([find.item]), find.item)
      opts = [txn_type: "reward", context: Map.put(context, "source", "daily_find"), correlation_id: cid]

      Repo.transaction(fn ->
        if find.coins > 0 do
          case Economy.grant_currency(user_id, currency, find.coins, opts) do
            {:ok, _} -> :ok
            {:error, reason} -> Repo.rollback(reason)
          end
        end

        if item_id do
          case Economy.grant_stack(user_id, item_id, find.count, opts) do
            {:ok, _} -> :ok
            {:error, reason} -> Repo.rollback(reason)
          end
        end

        %{
          coins: find.coins,
          item: if(item_id, do: find.item),
          count: if(item_id, do: find.count, else: 0),
          balance: Economy.balance(user_id, currency)
        }
      end)
    end
  end

  defp clamp_int(v, lo, hi, _d) when is_integer(v), do: v |> max(lo) |> min(hi)
  defp clamp_int(v, lo, hi, _d) when is_float(v), do: v |> trunc() |> max(lo) |> min(hi)
  defp clamp_int(_v, _lo, _hi, d), do: d

  defp near?([x, y], {ax, ay}, r) when is_number(x) and is_number(y),
    do: (x - ax) * (x - ax) + (y - ay) * (y - ay) <= r * r

  defp near?(_pos, _at, _r), do: false
end
