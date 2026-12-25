defmodule Server.Tackle do
  @moduledoc """
  THE WATER TOOLS' numbers that fishing asks for (docs/shops-kit.md): which rod somebody is really using, what a
  rod, a bait and what they've had to drink do to the odds and the ring, and the bait on each player's line (kept in
  memory: a restart forgets it, a bait's worth at most). Also the two things every water tool shares: "is it
  evening on the water" (a clock of our own, the same for everyone; the client's twin is `WaterTools.is_evening`,
  held to the same vectors) and how many finds a tool has given somebody today.

  A rod's numbers come from its item's `attrs` (`priv/items/water.json`); the starter rod has none, so it is the
  plain one. A claim the player doesn't own is the starter's numbers, never more.
  """
  use GenServer
  import Ecto.Query
  alias Server.{Catalog, Economy, Effects, Fishing, LedgerEntry, Repo}

  @table __MODULE__

  # Every other eight minutes it is evening on the water.
  @evening_ms 480_000

  # What the small effects are worth.
  @steady_speed 0.85
  @lucky 1.35
  # What a long cast favours, beyond the rare ones.
  @big ~w(bream carp)

  @plain %{key: "rod", ring_window: 1.0, cast: 1.0, deep: 1.0, night_rare: 1.0}

  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  # ── rods ──

  @doc "The rod a player casts with: the one they name if it's theirs, else the starter if that is; else `:none`."
  def rod(user_id, claimed) do
    cond do
      is_binary(claimed) and match?(%{"use" => "fish"}, Catalog.get(claimed)) and Server.ItemHook.holds?(user_id, claimed) ->
        {:ok, numbers(claimed)}

      Economy.owned_quantity(user_id, Fishing.rod_id()) > 0 ->
        {:ok, @plain}

      true ->
        :none
    end
  end

  @doc "A rod's numbers, by its key."
  def numbers(key) do
    %{
      key: key,
      ring_window: Catalog.attr(key, "ring_window", 1.0),
      cast: Catalog.attr(key, "cast", 1.0),
      deep: Catalog.attr(key, "deep", 1.0),
      night_rare: Catalog.attr(key, "night_rare", 1.0)
    }
  end

  # ── the odds ──

  @doc "Whether it is evening on the water at this moment (unix ms)."
  def evening?(unix_ms), do: rem(Integer.floor_div(unix_ms, @evening_ms), 2) == 1

  @doc "What weighs on this cast: the rod's, the bait's, the effect's."
  def mods(user_id, rod, bait, far, unix_ms) do
    %{
      night_rare: if(evening?(unix_ms), do: rod.night_rare, else: 1.0),
      deep: if(far and rod.cast > 1.0, do: rod.deep, else: 1.0),
      likes: (bait && Catalog.attr(bait, "likes", %{})) || %{},
      bait_rare: (bait && Catalog.attr(bait, "rare", 1.0)) || 1.0,
      lucky: if(Effects.active?(user_id, "lucky"), do: @lucky, else: 1.0)
    }
  end

  @doc "The catches with their weights as they are for this cast (pure)."
  def weigh(catches, mods) do
    for c <- catches do
      w = c.weight * Map.get(mods.likes, c.key, 1.0)

      w =
        case c.kind do
          "rare_fish" -> w * mods.night_rare * mods.deep * mods.bait_rare * mods.lucky
          "material" -> w * mods.lucky
          _ -> if(c.key in @big, do: w * mods.deep, else: w)
        end

      %{c | weight: w}
    end
  end

  @doc "The ring as this rod (and a steady hand) makes it."
  def tune(hook, rod, user_id) do
    speed = if Effects.active?(user_id, "steady"), do: hook.speed * @steady_speed, else: hook.speed
    %{hook | window: min(hook.window * rod.ring_window, 0.45), speed: speed}
  end

  # ── bait ──

  @doc "Put a bait on somebody's line, in place of any there. Returns `%{key, left}`."
  def put_bait(user_id, key) do
    left = Catalog.attr(key, "casts", 10)
    GenServer.call(__MODULE__, {:put, user_id, key, left})
    %{key: key, left: left}
  end

  @doc "The bait on their line: `%{key, left}`, or nil."
  def bait(user_id) do
    case :ets.lookup(@table, user_id) do
      [{_, key, left}] -> %{key: key, left: left}
      [] -> nil
    end
  end

  @doc "One cast's worth of bait: `{the bait's key or nil, what's left on the line to tell them or nil}`."
  def spend_bait(user_id), do: GenServer.call(__MODULE__, {:spend, user_id})

  @doc "Forget everybody's bait (tests)."
  def reset, do: GenServer.call(__MODULE__, :reset)

  # ── the daily cap ──

  @doc "How many things this tool has given somebody since midnight UTC (from the ledger)."
  def found_today(user_id, source) do
    midnight = DateTime.new!(Date.utc_today(), ~T[00:00:00.000000])

    Repo.one(
      from(l in LedgerEntry,
        where: l.to_user == ^user_id and l.txn_type == "gather" and l.asset_kind == "item" and l.inserted_at >= ^midnight,
        where: fragment("?->>'source'", l.context) == ^source,
        select: coalesce(sum(l.amount), 0)
      )
    )
    |> to_int()
  end

  defp to_int(%Decimal{} = d), do: Decimal.to_integer(d)
  defp to_int(n), do: n

  @doc "Whether this tool has anything more to give them today (its item's `per_day`)."
  def more_today?(user_id, use), do: found_today(user_id, use) < Catalog.attr(use, "per_day", 60)

  # ── the store ──

  @impl true
  def init(nil), do: {:ok, :ets.new(@table, [:named_table, :set, :protected, read_concurrency: true])}

  @impl true
  def handle_call({:put, user_id, key, left}, _from, t) do
    :ets.insert(t, {user_id, key, left})
    {:reply, :ok, t}
  end

  def handle_call({:spend, user_id}, _from, t) do
    reply =
      case :ets.lookup(t, user_id) do
        [{_, key, left}] ->
          if left <= 1, do: :ets.delete(t, user_id), else: :ets.insert(t, {user_id, key, left - 1})
          {key, %{key: key, left: left - 1}}

        [] ->
          {nil, nil}
      end

    {:reply, reply, t}
  end

  def handle_call(:reset, _from, t) do
    :ets.delete_all_objects(t)
    {:reply, :ok, t}
  end
end
