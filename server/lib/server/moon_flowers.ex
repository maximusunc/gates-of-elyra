defmodule Server.MoonFlowers do
  @moduledoc """
  DOZEWOOD's DEEP NIGHT and the DREAM-BOOK (docs/dozewood-replay-design.md, layer 3; issue #189): the rules, pure (no
  Ecto, no Phoenix), tested on their own (test/moon_flowers_test.exs).

  Lying a while in a hammock turns YOUR sky to night (on your own screen only; nothing about it is sent), and then the
  MOON-FLOWERS come out: twelve kinds, each with its own fixed spot in the wood, four of them open on any UTC day.
  Examining an open one PRESSES it into your Dream-book (a page of the journal), which `Server.DreamBook` keeps. An
  open flower of the NIGHT GARDEN can be pressed too.

  Which four are open is a pure function of the UTC day, the same on every client (`MoonAlmanac`, held to the same
  test vectors): the days run in cycles of three (twelve kinds, four a day), each cycle shuffles the kinds by a small
  integer hash of its number, and each day of the cycle takes the next four. So every kind opens once in every
  three-day cycle, in a different company each time.

  The server can't see the night (it's on your screen), so it checks what it honestly can: the kind is one of today's
  four (or, for the garden, an open flower of that kind is in the bed) and you are standing by it.
  """

  @mask 0xFFFFFFFF
  @default_per_day 4
  @default_reach 60.0
  @max_kinds 32
  # Between one player's presses: calm, not a flood.
  @min_gap_ms 500

  @doc """
  A world's moon-flowers from its spec core's `hangout.moon_flowers`: `%{kinds: [%{key, position}], per_day, reach}`,
  or nil for a world without them.
  """
  @spec config(map() | nil) :: map() | nil
  def config(core) when is_map(core) do
    case get_in(core, ["hangout", "moon_flowers"]) do
      %{"kinds" => kinds} = m when is_list(kinds) ->
        ks =
          kinds
          |> Enum.flat_map(fn
            %{"key" => k, "at" => [x, y]} when is_binary(k) and k != "" and is_number(x) and is_number(y) ->
              [%{key: k, position: {x, y}}]

            _ ->
              []
          end)
          |> Enum.take(@max_kinds)

        per_day =
          case m["per_day"] do
            n when is_integer(n) and n > 0 -> n
            _ -> @default_per_day
          end

        reach = if is_number(m["reach"]), do: m["reach"] * 1.0, else: @default_reach
        if ks == [], do: nil, else: %{kinds: ks, per_day: min(per_day, length(ks)), reach: reach}

      _ ->
        nil
    end
  end

  def config(_core), do: nil

  @doc "A small integer hash of (cycle, kind index), 0..2^32-1. The client's `MoonAlmanac.mix` is the same."
  @spec mix(integer(), integer()) :: non_neg_integer()
  def mix(c, i) do
    x = Bitwise.band(c * 73_856_093 + i * 19_349_663 + 0x5BD1E995, @mask)
    x = Bitwise.bxor(x, Bitwise.bsr(x, 15))
    x = Bitwise.band(x * 0x2C1B3C6D, @mask)
    x = Bitwise.bxor(x, Bitwise.bsr(x, 12))
    x = Bitwise.band(x * 0x297A2D39, @mask)
    Bitwise.bxor(x, Bitwise.bsr(x, 15))
  end

  @doc "How many days a cycle has: enough for every kind to open once (`ceil(n / per_day)`)."
  @spec cycle_days(pos_integer(), pos_integer()) :: pos_integer()
  def cycle_days(n, per_day) when n > 0 and per_day > 0, do: div(n + per_day - 1, per_day)

  @doc "The kind indices (0..n-1, ascending) open on UTC `day`, `per_day` of `n`."
  @spec open_today(integer(), non_neg_integer(), pos_integer()) :: [non_neg_integer()]
  def open_today(_day, n, _per_day) when n <= 0, do: []

  def open_today(day, n, per_day) do
    per_day = per_day |> max(1) |> min(n)
    len = cycle_days(n, per_day)
    c = Integer.floor_div(day, len)
    s = Integer.mod(day, len)
    order = Enum.sort_by(0..(n - 1)//1, fn i -> {mix(c, i), i} end)
    slice = order |> Enum.drop(s * per_day) |> Enum.take(per_day)
    # the last day of an uneven cycle tops up from the start of the order
    slice = slice ++ Enum.take(order -- slice, per_day - length(slice))
    Enum.sort(slice)
  end

  @doc "The keys of the moon-flowers open on `day`."
  @spec open_keys(map() | nil, integer()) :: [String.t()]
  def open_keys(nil, _day), do: []

  def open_keys(%{kinds: kinds, per_day: per_day}, day) do
    for i <- open_today(day, length(kinds), per_day), do: Enum.at(kinds, i).key
  end

  @doc """
  Whether pressing moon-flower `key` is honoured on `day` for a player at `pos` (`[x, y]` or nil): `:ok`, or
  `{:error, reason}`: "no_flower" (no such world or kind), "closed" (not one of today's four) or "away".
  """
  @spec judge(map() | nil, term(), integer(), term()) :: :ok | {:error, String.t()}
  def judge(nil, _key, _day, _pos), do: {:error, "no_flower"}

  def judge(cfg, key, day, pos) do
    case Enum.find(cfg.kinds, &(&1.key == key)) do
      nil ->
        {:error, "no_flower"}

      %{position: {x, y}} ->
        cond do
          key not in open_keys(cfg, day) -> {:error, "closed"}
          not near?(pos, {x, y}, cfg.reach) -> {:error, "away"}
          true -> :ok
        end
    end
  end

  @doc """
  Whether pressing a NIGHT GARDEN flower of `kind` is honoured: one of `open` (the bed's plantings that are open now,
  each `%{spot, kind}`) is that kind, and its spot (in `spots`, `[{x, y}]`) is within `reach` of `pos`. `:ok` or
  `{:error, "no_flower" | "away"}`.
  """
  @spec judge_garden([tuple()] | nil, [map()], term(), term(), number()) :: :ok | {:error, String.t()}
  def judge_garden(nil, _open, _kind, _pos, _reach), do: {:error, "no_flower"}

  def judge_garden(spots, open, kind, pos, reach) do
    places =
      for %{spot: s, kind: ^kind} <- open, at = Enum.at(spots, s), at != nil, do: at

    cond do
      places == [] -> {:error, "no_flower"}
      Enum.any?(places, &near?(pos, &1, reach)) -> :ok
      true -> {:error, "away"}
    end
  end

  @doc "The Dream-book page a pressed flower makes: \"moon:<key>\" or \"garden:<kind>\"."
  @spec page(String.t(), String.t()) :: String.t()
  def page("garden", kind), do: "garden:" <> kind
  def page(_from, key), do: "moon:" <> key

  @doc "How many of the world's moon-flowers `pages` (a player's Dream-book pages) hold."
  @spec pressed_count(map() | nil, [String.t()]) :: non_neg_integer()
  def pressed_count(nil, _pages), do: 0

  def pressed_count(%{kinds: kinds}, pages) do
    set = MapSet.new(pages)
    Enum.count(kinds, &MapSet.member?(set, "moon:" <> &1.key))
  end

  @doc "Whether a press at `now_ms` is allowed, given the time of this player's last one (or nil)."
  @spec allow?(integer() | nil, integer()) :: boolean()
  def allow?(nil, _now_ms), do: true
  def allow?(last_ms, now_ms), do: now_ms - last_ms >= @min_gap_ms

  defp near?([x, y], {lx, ly}, r) when is_number(x) and is_number(y),
    do: :math.pow(x - lx, 2) + :math.pow(y - ly, 2) <= r * r

  defp near?(_pos, _l, _r), do: false
end
