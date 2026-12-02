defmodule Server.OddNights do
  @moduledoc """
  DOZEWOOD's ODD NIGHTS (docs/dozewood-replay-design.md, "5. Odd Nights"; issue #190): the rules, pure (no Ecto, no
  Phoenix), tested on their own (test/odd_nights_test.exs).

  About one UTC day in six is an ODD NIGHT, never announced: exactly one day in every block of six, picked by a small
  integer hash of the block's number (`kind/1`), and the hash also says which KIND of odd night it is:

    * "sleepwalker": a vast, gentle creature crosses the wood on a route set by the shared clock (the client's
      `SleepwalkerPath`; the server never simulates it). Where it rests, it leaves a small gift when it moves on;
      `judge_gift/4` honours one standing at a resting place on such a night, once per UTC day (`gift_correlation/2`).
    * "upside_down": the lamps hang from the ground and every dream picture is upside-down (presentation only).

  The client's `OddNights` is the twin of `kind/1`, held to the same test vectors (gates-of-elyra/tests/test_odd_nights.gd).

  THE QUIET THREAD: each odd night you are present for (you noticed something) writes one page, "odd:<day>", in your
  Dream-book; the book's `lines` are the first N of the twelve `thread/0` lines, N the number of such pages. One line per
  odd UTC day at most (the page is keyed by the day).

  A dev override: `config :server, Server.OddNights, force: "sleepwalker" | "upside_down"` (`ODD_NIGHT` in runtime.exs)
  makes every day that kind. The client has its own (`--odd-night=<kind>`), for looking at it.
  """

  @mask 0xFFFFFFFF
  @block 6
  @kinds ["sleepwalker", "upside_down"]
  @default_reach 90.0
  @default_coins 4
  @max_rests 16
  @min_gap_ms 1_000

  @thread [
    "The wood is dreaming. You are almost sure of it now.",
    "Somebody fell asleep here, long before the moss. The moss came afterwards, to keep them warm.",
    "Whoever it was, they were small, and they slept curled up, nose tucked under a paw.",
    "Nobody hung the lamps. They are the dreamer, remembering what lamps were like.",
    "The dreamer has never once woken. They don't want to: it is a good dream.",
    "In the dream they are waiting for someone. Not worried. Waiting the way you wait for a friend you know is coming.",
    "The hollows are the shape of where they curled up, over and over, turning in their sleep.",
    "They dream of footsteps on the moss. Yours sound right to them.",
    "The Sleepwalker isn't someone else. It's the dreamer, out for a walk inside their own dream.",
    "Every companion who naps here dreams a little of the dreamer's dream, and leaves a little of its own behind.",
    "The dreamer was a companion once: the very first, who came here with nobody, and lay down to wait.",
    "The wood is the first companion's dream, of everyone who would one day come here with a companion of their own. Tonight it dreamed of you."
  ]

  @doc "The twelve lines of the quiet thread, in order."
  @spec thread() :: [String.t()]
  def thread, do: @thread

  @doc "The kinds of odd night."
  def kinds, do: @kinds

  @doc "A small integer hash of a block number, 0..2^32-1 (the client's `OddNights.mix` is the same)."
  @spec mix(integer()) :: non_neg_integer()
  def mix(b) do
    x = Bitwise.band(b * 0x27D4EB2F + 0x165667B1, @mask)
    x = Bitwise.bxor(x, Bitwise.bsr(x, 15))
    x = Bitwise.band(x * 0x2C1B3C6D, @mask)
    x = Bitwise.bxor(x, Bitwise.bsr(x, 12))
    x = Bitwise.band(x * 0x297A2D39, @mask)
    Bitwise.bxor(x, Bitwise.bsr(x, 15))
  end

  @doc "What kind of odd night UTC `day` is: \"sleepwalker\", \"upside_down\", or nil (an ordinary night)."
  @spec kind(integer()) :: String.t() | nil
  def kind(day) when is_integer(day) do
    # The world kit's general "one day in N" rule (Server.DayClock), with Dozewood's numbers: the same vectors.
    case Server.DayClock.occasional(day, @block, length(@kinds), 0) do
      -1 -> nil
      i -> Enum.at(@kinds, i)
    end
  end

  @doc "`kind/1`, unless `force` (a kind) says every day is that kind."
  @spec kind(integer(), term()) :: String.t() | nil
  def kind(_day, force) when force in @kinds, do: force
  def kind(day, _force), do: kind(day)

  @doc """
  A world's odd nights from its spec core's `hangout.odd_nights`: `%{rests: [{x, y}], reach, coins}`, or nil for a world
  without them. `rests` are the Sleepwalker's resting places (its route's points at `sleepwalker.rests`).
  """
  @spec config(map() | nil) :: map() | nil
  def config(core) when is_map(core) do
    case get_in(core, ["hangout", "odd_nights"]) do
      %{} = o ->
        walker = o["sleepwalker"] || %{}
        route = if is_list(walker["route"]), do: walker["route"], else: []

        rests =
          (walker["rests"] || [])
          |> Enum.flat_map(fn
            i when is_integer(i) ->
              case Enum.at(route, i) do
                [x, y] when is_number(x) and is_number(y) -> [{x, y}]
                _ -> []
              end

            _ ->
              []
          end)
          |> Enum.take(@max_rests)

        gift = walker["gift"] || %{}

        %{
          rests: rests,
          reach: if(is_number(gift["reach"]) and gift["reach"] > 0, do: gift["reach"] * 1.0, else: @default_reach),
          coins:
            case gift["coins"] do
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
  Whether a Sleepwalker's gift is honoured for a player at `pos` (`[x, y]` or nil) on a night of `kind` (nil for an
  ordinary one): `:ok`, or `{:error, reason}` with "no_walker" (no such world), "not_tonight" (not a Sleepwalker night)
  or "away" (not standing at one of its resting places). The daily cap is the channel's (the ledger). The server can't
  see where the Sleepwalker is (that runs on the shared clock, on screen), so it doesn't ask which place it last left.
  """
  @spec judge_gift(map() | nil, String.t() | nil, term(), term()) :: :ok | {:error, String.t()}
  def judge_gift(nil, _kind, _rest, _pos), do: {:error, "no_walker"}
  def judge_gift(_cfg, kind, _rest, _pos) when kind != "sleepwalker", do: {:error, "not_tonight"}

  def judge_gift(%{rests: rests, reach: reach}, _kind, rest, pos) do
    at =
      case rest do
        i when is_integer(i) and i >= 0 -> Enum.at(rests, i)
        _ -> nil
      end

    cond do
      at == nil -> {:error, "away"}
      near?(pos, at, reach) -> :ok
      true -> {:error, "away"}
    end
  end

  @doc "The Dream-book page an odd night writes (one per UTC day)."
  @spec page(integer()) :: String.t()
  def page(day) when is_integer(day), do: "odd:#{day}"

  @doc "How many odd nights a book's `pages` hold."
  @spec count([String.t()]) :: non_neg_integer()
  def count(pages) when is_list(pages),
    do: Enum.count(pages, &(is_binary(&1) and String.starts_with?(&1, "odd:")))

  @doc "The quiet thread as a book with `n` odd nights in it shows it: the first n lines (at most twelve)."
  @spec lines(non_neg_integer()) :: [String.t()]
  def lines(n) when is_integer(n) and n > 0, do: Enum.take(@thread, n)
  def lines(_n), do: []

  @doc "The line the `n`th odd night adds (1-based), or nil once all twelve are written."
  @spec line(integer()) :: String.t() | nil
  def line(n) when is_integer(n) and n >= 1, do: Enum.at(@thread, n - 1)
  def line(_n), do: nil

  @doc "The ledger correlation id for `user_id`'s Sleepwalker gift on `day`: the same every time, so a second claim finds the first."
  @spec gift_correlation(String.t(), integer()) :: String.t()
  def gift_correlation(user_id, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "sleepwalker_gift:#{user_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  @doc "Whether a report or claim at `now_ms` is allowed, given the time of this player's last one (or nil)."
  @spec allow?(integer() | nil, integer()) :: boolean()
  def allow?(nil, _now_ms), do: true
  def allow?(last_ms, now_ms), do: now_ms - last_ms >= @min_gap_ms

  @doc "The dev override (`config :server, Server.OddNights, force: ...`), or nil."
  def force, do: Keyword.get(Application.get_env(:server, __MODULE__, []), :force)

  defp near?([x, y], {ax, ay}, r) when is_number(x) and is_number(y),
    do: :math.pow(x - ax, 2) + :math.pow(y - ay, 2) <= r * r

  defp near?(_pos, _at, _r), do: false
end
