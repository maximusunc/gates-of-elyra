defmodule Server.MoonHollow do
  @moduledoc """
  DOZEWOOD's SHARED DREAMS and the MOON-HOLLOW (docs/dozewood-replay-design.md, layer 2; issue #188): the rules, pure (no
  Ecto, no Phoenix), tested on their own (test/moon_hollow_test.exs).

  When two companions sleep in the same nap spot they dream one dream together, of a glade that is really in the wood:
  the Moon-Hollow. Each client publishes where its companion sleeps in its identity (`rest`, a nap spot index while it
  sleeps; `Server.WorldChannel`'s `activity/1` lets it through) and works out on its own screen when a dream is shared.

  The server can't see a dream, but it can see that much: a `shared_dream` report is honoured only for partners who are
  in this world right now and whose identity says their companion sleeps in the SAME spot as ours (`partners/4`). Each
  is noted in our Dream-book ("together:<their name>"), and the channel remembers, for this visit, that we dreamed it.

  The glade's GIFT (`moon_gift`) is then honoured once per UTC day, standing in the glade, after a shared dream this
  visit (`judge/3`; the day's ledger row is found by `gift_correlation/2`, like `Server.DreamAlmanac`'s). It pays a few
  coins and puts the Moon-Hollow in the Dream-book ("hollow:moon").
  """

  @default_reach 70.0
  @default_coins 5
  @max_partners 4
  @max_name 40
  # Between one player's reports or claims: calm, not a flood.
  @min_gap_ms 1_000

  @doc """
  A world's Moon-Hollow from its spec core's `hangout.moon_hollow`: `%{at: {x, y}, reach, coins}`, or nil for a world
  without one.
  """
  @spec config(map() | nil) :: map() | nil
  def config(core) when is_map(core) do
    case get_in(core, ["hangout", "moon_hollow"]) do
      %{"at" => [x, y]} = m when is_number(x) and is_number(y) ->
        %{
          at: {x, y},
          reach: if(is_number(m["reach"]) and m["reach"] > 0, do: m["reach"] * 1.0, else: @default_reach),
          coins:
            case m["coins"] do
              n when is_integer(n) and n >= 0 -> n
              _ -> @default_coins
            end
        }

      _ ->
        nil
    end
  end

  def config(_core), do: nil

  @doc """
  A companion's sleeping spot as an identity carries it (`rest`): a small non-negative integer, or nil (awake, or junk).
  Whole floats are accepted (JSON numbers).
  """
  @spec rest(term()) :: non_neg_integer() | nil
  def rest(r) when is_integer(r) and r >= 0 and r < 64, do: r
  def rest(r) when is_float(r) and r >= 0 and r < 64 and r == trunc(r) * 1.0, do: trunc(r)
  def rest(_), do: nil

  @doc """
  Which of the reported partners (`raw`, untrusted) really share our dream: in this world now (a key of `rests`, each
  peer's `rest` as their identity says, or nil), not us, and asleep in the same spot as us (`my_rest`). Unique, at most
  #{@max_partners}, in the order reported. Empty when our own companion isn't asleep.
  """
  @spec partners(term(), %{optional(String.t()) => term()}, String.t(), term()) :: [String.t()]
  def partners(my_rest, rests, self_id, raw) when is_list(raw) and is_map(rests) do
    case rest(my_rest) do
      nil ->
        []

      spot ->
        raw
        |> Enum.filter(&is_binary/1)
        |> Enum.uniq()
        |> Enum.reject(&(&1 == self_id))
        |> Enum.filter(&(Map.has_key?(rests, &1) and rest(Map.get(rests, &1)) == spot))
        |> Enum.take(@max_partners)
    end
  end

  def partners(_my_rest, _rests, _self_id, _raw), do: []

  @doc """
  Whether a gift claim is honoured for a player at `pos` (`[x, y]` or nil) who has (or hasn't) shared a dream this
  visit: `:ok`, or `{:error, reason}` with "no_hollow" (no such world), "no_dream" (no shared dream this visit) or
  "away" (not standing in the glade). The daily cap is the channel's (the ledger).
  """
  @spec judge(map() | nil, term(), boolean()) :: :ok | {:error, String.t()}
  def judge(nil, _pos, _dreamt), do: {:error, "no_hollow"}
  def judge(_cfg, _pos, false), do: {:error, "no_dream"}

  def judge(%{at: at, reach: reach}, pos, true) do
    if near?(pos, at, reach), do: :ok, else: {:error, "away"}
  end

  @doc "The Dream-book page for a dream shared with `name`."
  @spec together_page(String.t()) :: String.t()
  def together_page(name) when is_binary(name), do: "together:" <> String.slice(name, 0, @max_name)

  @doc "The Dream-book page for having found the Moon-Hollow."
  @spec hollow_page() :: String.t()
  def hollow_page, do: "hollow:moon"

  @doc "The ledger correlation id for `user_id`'s gift on `day`: the same every time, so a second claim finds the first."
  @spec gift_correlation(String.t(), integer()) :: String.t()
  def gift_correlation(user_id, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "moon_gift:#{user_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  @doc "Whether a report or claim at `now_ms` is allowed, given the time of this player's last one (or nil)."
  @spec allow?(integer() | nil, integer()) :: boolean()
  def allow?(nil, _now_ms), do: true
  def allow?(last_ms, now_ms), do: now_ms - last_ms >= @min_gap_ms

  defp near?([x, y], {ax, ay}, r) when is_number(x) and is_number(y),
    do: :math.pow(x - ax, 2) + :math.pow(y - ay, 2) <= r * r

  defp near?(_pos, _at, _r), do: false
end
