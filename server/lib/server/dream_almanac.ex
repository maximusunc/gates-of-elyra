defmodule Server.DreamAlmanac do
  @moduledoc """
  The server twin of the client's `DreamAlmanac` (Dozewood's Nightly Dream, issue #187): which landmark each
  nap spot dreams of on a UTC day. Held to the same test vectors as the client
  (`gates-of-elyra/tests/test_dream_almanac.gd`), so both agree on today's dreams with nothing sent.

    * Spot 0 always dreams the FIXED landmark (the Crooked Arch: the secret's place).
    * Spot k (1..3) dreams `rotating[(day + k - 1) mod n]`.

  It also judges a DREAM GIFT claim: walking with your companion to a landmark it dreamed today leaves a small
  lantern there, worth a few coins once per landmark per UTC day. The server can't see the nap (it happens on
  your screen), so it checks what it can honestly: the landmark is one of TODAY's rotating dreams (never the
  fixed one, which is the secret), you are standing at it, and you haven't had its gift today (the channel
  looks for the day's ledger row by `gift_correlation/3`).

  Pure functions; the channel does the ledger work.
  """

  @day_ms 86_400_000

  @doc "The UTC day number of a moment (ms since the Unix epoch)."
  @spec day_of(integer()) :: integer()
  def day_of(unix_ms), do: Integer.floor_div(unix_ms, @day_ms)

  @doc "Today's UTC day number."
  @spec today() :: integer()
  def today, do: day_of(System.system_time(:millisecond))

  @doc "Which rotating landmark spot `spot` dreams of on `day`, as an index into `n`, or -1 for the fixed one."
  @spec rotating_index(integer(), integer(), integer()) :: integer()
  def rotating_index(spot, _day, n) when spot <= 0 or n <= 0, do: -1
  def rotating_index(spot, day, n), do: Integer.mod(day + spot - 1, n)

  @doc "Each spot's landmark key on `day`."
  @spec today(integer(), non_neg_integer(), String.t(), [String.t()]) :: [String.t()]
  def today(day, spots, fixed, rotating) do
    n = length(rotating)

    for s <- 0..(spots - 1)//1 do
      case rotating_index(s, day, n) do
        -1 -> fixed
        i -> Enum.at(rotating, i)
      end
    end
  end

  @doc """
  The dream block of a world (its secret's `reveal.daily`, with the fixed landmark and the spot count), or nil
  when the world has no Nightly Dream. `%{fixed, spots, rotating: [%{key, position}], coins, radius}`.
  """
  @spec daily(map()) :: map() | nil
  def daily(definition) do
    reveal = get_in(definition.spec, ["core", "secret", "reveal"]) || %{}

    with "dream" <- reveal["type"],
         %{"rotating" => rot} = d when is_list(rot) and rot != [] <- reveal["daily"] do
      %{
        fixed: to_string(reveal["landmark"] || ""),
        spots: length(reveal["spots"] || []),
        rotating:
          for(%{"key" => k, "position" => [x, y]} <- rot, is_binary(k), do: %{key: k, position: {x, y}}),
        coins: int(get_in(d, ["reward", "coins"]), 0),
        radius: (d["claim_radius"] || 150) * 1.0
      }
    else
      _ -> nil
    end
  end

  @doc """
  Whether a gift claim for `key` is honoured on `day` for a player at `pos` (`[x, y]` or nil): `:ok`, or
  `{:error, reason}` with "no_dream" (no such world or key), "not_today" (not one of today's rotating dreams)
  or "away" (not standing at it). The daily cap is the channel's (the ledger).
  """
  @spec judge(map() | nil, term(), integer(), term()) :: :ok | {:error, String.t()}
  def judge(nil, _key, _day, _pos), do: {:error, "no_dream"}

  def judge(daily, key, day, pos) do
    keys = Enum.map(daily.rotating, & &1.key)
    todays = today(day, daily.spots, daily.fixed, keys) |> Enum.drop(1)

    case Enum.find(daily.rotating, &(&1.key == key)) do
      nil ->
        {:error, "no_dream"}

      %{position: {lx, ly}} ->
        cond do
          key not in todays -> {:error, "not_today"}
          not near?(pos, {lx, ly}, daily.radius) -> {:error, "away"}
          true -> :ok
        end
    end
  end

  @doc "The ledger correlation id for `user_id`'s gift from `key` on `day`: the same every time, so a second claim finds the first."
  @spec gift_correlation(String.t(), String.t(), integer()) :: String.t()
  def gift_correlation(user_id, key, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "dream_gift:#{user_id}:#{key}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  defp near?([x, y], {lx, ly}, r) when is_number(x) and is_number(y),
    do: :math.pow(x - lx, 2) + :math.pow(y - ly, 2) <= r * r

  defp near?(_pos, _l, _r), do: false

  defp int(v, _d) when is_integer(v), do: v
  defp int(v, _d) when is_float(v), do: trunc(v)
  defp int(_v, d), do: d
end
