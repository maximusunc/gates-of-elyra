defmodule Server.Effects do
  @moduledoc """
  WHAT SOMEBODY ATE OR DRANK, for a while (docs/bazaar-revamp-design.md, "Buffs"; docs/shops-kit.md): one small effect at a time, a new
  one takes the old one's place. Kept in memory: a restart forgets them, and nothing else is lost.

  The effects are "spring", "steady", "lucky", "glow", "keen", "strong" and "company". Whoever's rules one touches asks
  `active?/2` where they're decided; what a player sees of one is the client's (`Effects`).
  """
  use GenServer

  @table __MODULE__
  @kinds ~w(spring steady lucky glow keen strong company)

  def kinds, do: @kinds

  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc "Start `kind` for a player, for `ms` from now. Returns what `current/1` then says."
  def start(user_id, kind, ms) when kind in @kinds and is_integer(ms) and ms > 0 do
    GenServer.call(__MODULE__, {:start, user_id, kind, now() + ms})
    current(user_id)
  end

  @doc "The effect a player has right now: `%{kind, left_ms}`, or nil."
  def current(user_id) do
    case :ets.lookup(@table, user_id) do
      [{_, kind, until}] -> if until > now(), do: %{kind: kind, left_ms: until - now()}
      [] -> nil
    end
  end

  @doc "Whether a player has this effect right now."
  def active?(user_id, kind), do: match?(%{kind: ^kind}, current(user_id))

  @doc "End everybody's (tests)."
  def reset, do: GenServer.call(__MODULE__, :reset)

  @impl true
  def init(nil) do
    Process.send_after(self(), :sweep, 60_000)
    {:ok, :ets.new(@table, [:named_table, :set, :protected, read_concurrency: true])}
  end

  @impl true
  def handle_call({:start, user_id, kind, until}, _from, t) do
    :ets.insert(t, {user_id, kind, until})
    {:reply, :ok, t}
  end

  def handle_call(:reset, _from, t) do
    :ets.delete_all_objects(t)
    {:reply, :ok, t}
  end

  @impl true
  def handle_info(:sweep, t) do
    :ets.select_delete(t, [{{:_, :_, :"$1"}, [{:"=<", :"$1", now()}], [true]}])
    Process.send_after(self(), :sweep, 60_000)
    {:noreply, t}
  end

  defp now, do: System.monotonic_time(:millisecond)
end
