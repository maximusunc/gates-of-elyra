defmodule Server.Garden do
  @moduledoc """
  THE NIGHT GARDEN (Dozewood, docs/dozewood-replay-design.md, "Third pass", D; issue #184): grow something
  together. A small shared bed beside the Hollow Fire with a fixed row of planting spots. Standing by an empty
  spot with a couple of the wood's herbs in your bag, you plant a seed (the herbs are the seed: a ledgered sink).
  A sprout shows at once, for everyone; it grows through a few stages and **opens after about an hour** (real
  time) into a night-flower, stays open a good while, wilts, and the spot is free again. Each planting carries a
  little mossy tag with the planter's generated name (the server's name for them, never anything typed).

  Everything about a planting's look is a pure function of when it was planted (`stage/3`), so nothing is
  broadcast as it grows: the server sends the bed once on join and one small delta per planting, and every client
  works the stage out from the shared clock.

  This module is the RULES, pure (no Ecto, no Phoenix), tested on its own (test/garden_test.exs). The shared,
  persisted state lives in `Server.GardenBed`.

  A world opts in with its spec's `hangout.garden` block: `spots` ([[x, y], ...]), `herbs` (how many a seed takes)
  and `kinds` (the flowers a seed may become).

  Tunables (`config :server, Server.Garden`; config.exs, and GARDEN_GROW_SECONDS / GARDEN_OPEN_SECONDS /
  GARDEN_WILT_SECONDS in runtime.exs): `grow_ms`, `open_ms`, `wilt_ms`.
  """

  @defaults [grow_ms: 3_600_000, open_ms: 72_000_000, wilt_ms: 3_600_000]

  # How near a spot you must stand to plant it. Generous: positions arrive at ~20 Hz, and the client offers
  # "Plant" a little nearer than this.
  @reach 64.0
  # Between one player's tries: calm, not a flood.
  @min_gap_ms 1_000
  @max_spots 24
  @default_herbs 2
  @max_herbs 6
  @default_kinds ["moonbell"]
  @day_ms 86_400_000

  # The growing stages, as fractions of `grow_ms` (the client's NightGarden uses the same).
  @sprout_until 0.25
  @leafy_until 0.6

  # ── config ──

  defp cfg(key),
    do: Keyword.get(Application.get_env(:server, __MODULE__, []), key, @defaults[key])

  @doc "How long a planting takes to open, stays open, and lies wilted (ms)."
  @spec timing() :: %{grow_ms: pos_integer(), open_ms: pos_integer(), wilt_ms: pos_integer()}
  def timing, do: %{grow_ms: cfg(:grow_ms), open_ms: cfg(:open_ms), wilt_ms: cfg(:wilt_ms)}

  def reach, do: @reach

  # ── the bed ──

  @doc """
  A world's garden bed from its spec core's `hangout.garden`: `%{spots: [{x, y}], herbs: n, kinds: [key]}`, or
  nil for a world without one.
  """
  @spec bed(map() | nil) :: map() | nil
  def bed(core) when is_map(core) do
    case get_in(core, ["hangout", "garden"]) do
      %{"spots" => spots} = g when is_list(spots) ->
        at =
          spots
          |> Enum.flat_map(fn
            [x, y] when is_number(x) and is_number(y) -> [{x, y}]
            _ -> []
          end)
          |> Enum.take(@max_spots)

        herbs =
          case Map.get(g, "herbs") do
            n when is_integer(n) -> n |> max(1) |> min(@max_herbs)
            _ -> @default_herbs
          end

        kinds =
          case Map.get(g, "kinds") do
            [_ | _] = ks -> Enum.filter(ks, &(is_binary(&1) and &1 != ""))
            _ -> []
          end

        # THE WORLD KIT: which items a seed is made of (item keys, `seed_items`); [] for Dozewood's herbs.
        if at == [],
          do: nil,
          else: %{
            spots: at,
            herbs: herbs,
            kinds: if(kinds == [], do: @default_kinds, else: kinds),
            seed_items: item_keys(Map.get(g, "seed_items"))
          }

      _ ->
        nil
    end
  end

  def bed(_core), do: nil

  defp item_keys(list) when is_list(list),
    do: list |> Enum.filter(&(is_binary(&1) and &1 != "")) |> Enum.uniq() |> Enum.take(8)

  defp item_keys(_), do: []

  @doc "Whether `pos` ([x, y]) may plant spot `spot` of `bed`: `{:ok, {x, y}}` or `{:error, :no_spot | :away}`."
  @spec check(map() | nil, term(), list() | nil) :: {:ok, tuple()} | {:error, atom()}
  def check(%{spots: spots}, spot, pos) when is_integer(spot) and spot >= 0 do
    case Enum.at(spots, spot) do
      nil -> {:error, :no_spot}
      {x, y} = at -> if within?(pos, x, y, @reach), do: {:ok, at}, else: {:error, :away}
    end
  end

  def check(_bed, _spot, _pos), do: {:error, :no_spot}

  @doc "Whether a try at `now_ms` is allowed, given the time of this player's last one (or nil)."
  @spec allow?(integer() | nil, integer()) :: boolean()
  def allow?(nil, _now_ms), do: true
  def allow?(last_ms, now_ms), do: now_ms - last_ms >= @min_gap_ms

  @doc "The flower a seed becomes: the `n`th kind (wrapping), so the caller picks `n` (at random)."
  @spec kind([String.t()], integer()) :: String.t()
  def kind([_ | _] = kinds, n) when is_integer(n), do: Enum.at(kinds, rem(abs(n), length(kinds)))
  def kind(_kinds, _n), do: hd(@default_kinds)

  # ── a planting's life ──

  @doc """
  Where a planting made at `at` (unix ms) is at `now`: `:sprout`, `:leafy`, `:bud` (growing, through `grow_ms`),
  `:open`, `:wilted`, then `:gone` (the spot is free). A planting from a little in the future (clock skew) is a
  sprout.
  """
  @spec stage(integer(), integer(), map()) :: atom()
  def stage(at, now, %{grow_ms: g, open_ms: o, wilt_ms: w}) do
    age = now - at

    cond do
      age < g * @sprout_until -> :sprout
      age < g * @leafy_until -> :leafy
      age < g -> :bud
      age < g + o -> :open
      age < g + o + w -> :wilted
      true -> :gone
    end
  end

  @doc "Whether a planting (a map with `:at`, or nil) still holds its spot at `now`."
  @spec alive?(map() | nil, integer(), map()) :: boolean()
  def alive?(%{at: at}, now, t), do: stage(at, now, t) != :gone
  def alive?(_plot, _now, _t), do: false

  @doc "Whether spot `spot` is free in `plots` (`%{spot => plot}`) at `now`."
  @spec free?(map(), integer(), integer(), map()) :: boolean()
  def free?(plots, spot, now, t), do: not alive?(Map.get(plots, spot), now, t)

  @doc "The UTC day (days since 1970) of a unix-ms time."
  @spec day(integer()) :: integer()
  def day(ms), do: Integer.floor_div(ms, @day_ms)

  @doc """
  Whether `user_id` has already planted in this bed today (UTC): one seed each a day, so nobody fills the bed
  alone and everybody's tag gets a place.
  """
  @spec planted_today?(map(), String.t(), integer()) :: boolean()
  def planted_today?(plots, user_id, now) do
    today = day(now)
    Enum.any?(plots, fn {_spot, p} -> p.by == user_id and day(p.at) == today end)
  end

  @doc "The plantings still holding their spots at `now`, by spot."
  @spec live(map(), integer(), map()) :: [map()]
  def live(plots, now, t) do
    plots
    |> Map.values()
    |> Enum.filter(&alive?(&1, now, t))
    |> Enum.sort_by(& &1.spot)
  end

  @doc "A planting as the client sees it."
  @spec view(map()) :: map()
  def view(p), do: %{spot: p.spot, kind: p.kind, at: p.at, by: p.by, name: p.name}

  defp within?([px, py], x, y, r) when is_number(px) and is_number(py),
    do: (px - x) * (px - x) + (py - y) * (py - y) <= r * r

  defp within?(_pos, _x, _y, _r), do: false
end
