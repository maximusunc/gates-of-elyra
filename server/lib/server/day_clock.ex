defmodule Server.DayClock do
  @moduledoc """
  THE WORLD KIT's shared clock rules (docs/world-kit.md, "Rhythms"): pure functions of the UTC day, so every client
  and the server agree on "what is today like here" with nothing stored or sent. The client's twin is `DayClock`
  (gates-of-elyra/scripts/world/day_clock.gd), held to the same test vectors (test/day_clock_test.exs and
  gates-of-elyra/tests/test_day_clock.gd: keep them equal).

  Generalised from Dozewood's three calendars, which keep their own modules and vectors:

    * `occasional/4`: "one day in every block of `every`, never announced" (Dozewood's Odd Nights). With
      `every` 6, two kinds and salt 0 it IS `Server.OddNights.kind/1` (that module now asks this one).
    * `rotate/3`: `per_day` of `n` spots, shifting by `per_day` each day, so every spot comes round evenly (the
      Nightly Dream's shifting hollows, made general).
    * `shuffle/4`: `per_day` of `n`, in cycles just long enough for each to come up once, each cycle a fresh
      shuffle (Deep Night's moon-flowers). With salt 0 it matches `Server.MoonFlowers.open_today/3`.

  `pick/3` reads a spec `rule` map (`"mode"`, `"per_day"`, `"salt"`, and an optional `"occasional"`) and answers
  which spot indices are live on a day. A world gives its own `salt` so its days don't fall in step with another's.
  """

  import Bitwise

  @mask 0xFFFFFFFF
  @day_ms 86_400_000

  @doc "The UTC day number of a moment (ms since the Unix epoch)."
  @spec day_of(integer()) :: integer()
  def day_of(unix_ms), do: Integer.floor_div(unix_ms, @day_ms)

  @doc "Today's UTC day number."
  @spec today() :: integer()
  def today, do: day_of(System.system_time(:millisecond))

  @doc "A small integer hash of a block number and a salt, 0..2^32-1 (`OddNights.mix` when salt is 0)."
  @spec mix(integer(), integer()) :: non_neg_integer()
  def mix(b, salt \\ 0) do
    x = band(b * 0x27D4EB2F + 0x165667B1 + salt * 0x9E3779B1, @mask)
    x = bxor(x, bsr(x, 15))
    x = band(x * 0x2C1B3C6D, @mask)
    x = bxor(x, bsr(x, 12))
    x = band(x * 0x297A2D39, @mask)
    bxor(x, bsr(x, 15))
  end

  @doc """
  Whether UTC `day` is the one odd day of its block of `every` days, and which of `kinds` kinds it is: the kind's
  index (0..kinds-1), or -1 for an ordinary day. Exactly one day in every block is odd.
  """
  @spec occasional(integer(), pos_integer(), pos_integer(), integer()) :: integer()
  def occasional(day, every, kinds \\ 1, salt \\ 0) when is_integer(day) do
    every = max(every, 1)
    kinds = max(kinds, 1)
    h = mix(Integer.floor_div(day, every), salt)

    if Integer.mod(day, every) != rem(h, every), do: -1, else: rem(bsr(h, 8), kinds)
  end

  @doc "`per_day` of `n` spot indices (ascending), shifting along by `per_day` each day."
  @spec rotate(integer(), non_neg_integer(), pos_integer()) :: [non_neg_integer()]
  def rotate(_day, n, _per_day) when n <= 0, do: []

  def rotate(day, n, per_day) do
    per_day = per_day |> max(1) |> min(n)
    start = Integer.mod(day * per_day, n)
    (for j <- 0..(per_day - 1), do: rem(start + j, n)) |> Enum.sort()
  end

  @doc "The shuffle's hash of (cycle, index): `Server.MoonFlowers.mix/2` when salt is 0."
  @spec shuffle_mix(integer(), integer(), integer()) :: non_neg_integer()
  def shuffle_mix(c, i, salt \\ 0) do
    x = band(c * 73_856_093 + i * 19_349_663 + 0x5BD1E995 + salt * 83_492_791, @mask)
    x = bxor(x, bsr(x, 15))
    x = band(x * 0x2C1B3C6D, @mask)
    x = bxor(x, bsr(x, 12))
    x = band(x * 0x297A2D39, @mask)
    bxor(x, bsr(x, 15))
  end

  @doc "`per_day` of `n` (ascending): each comes up once a cycle, each cycle a fresh shuffle."
  @spec shuffle(integer(), non_neg_integer(), pos_integer(), integer()) :: [non_neg_integer()]
  def shuffle(_day, n, _per_day, _salt) when n <= 0, do: []

  def shuffle(day, n, per_day, salt) do
    per_day = per_day |> max(1) |> min(n)
    length = max(1, div(n + per_day - 1, per_day))
    c = Integer.floor_div(day, length)
    s = Integer.mod(day, length)
    order = Enum.sort_by(0..(n - 1), fn i -> {shuffle_mix(c, i, salt), i} end)
    slice = Enum.slice(order, s * per_day, per_day)
    # the last day of an uneven cycle tops up from the start of the order
    slice = Enum.take(slice ++ Enum.reject(order, &(&1 in slice)), per_day)
    Enum.sort(slice)
  end

  @doc """
  Which of `n` spots are live on `day` under a spec `rule` (a map, or nil for "every spot, every day"):

    * `"mode"`: `"every"` (default), `"rotate"` or `"shuffle"`;
    * `"per_day"`: how many (default 1; ignored for "every");
    * `"salt"`: this world's own integer, so its days differ from another world's (default 0);
    * `"occasional"`: `%{"every" => N, "salt" => s}`: only on the one odd day of each block of N (none otherwise).
  """
  @spec pick(integer(), non_neg_integer(), map() | nil) :: [non_neg_integer()]
  def pick(_day, n, _rule) when n <= 0, do: []

  def pick(day, n, rule) when is_map(rule) do
    salt = int(rule["salt"], 0)

    on? =
      case rule["occasional"] do
        %{} = o -> occasional(day, max(int(o["every"], 6), 1), 1, int(o["salt"], salt)) >= 0
        _ -> true
      end

    cond do
      not on? -> []
      rule["mode"] == "rotate" -> rotate(day, n, max(int(rule["per_day"], 1), 1))
      rule["mode"] == "shuffle" -> shuffle(day, n, max(int(rule["per_day"], 1), 1), salt)
      true -> Enum.to_list(0..(n - 1))
    end
  end

  def pick(_day, n, _rule), do: Enum.to_list(0..(n - 1))

  defp int(v, _d) when is_integer(v), do: v
  defp int(v, _d) when is_float(v), do: trunc(v)
  defp int(_v, d), do: d
end
