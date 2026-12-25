defmodule Server.Blooms do
  @moduledoc """
  THE WATERING CAN's flowers: little points where somebody poured, shared per world until they fade. In memory only (a
  restart just means a tidy garden). At most `per_player` of anyone's and `per_world` in all are kept: the oldest go first.
  """
  use GenServer

  @table __MODULE__

  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc "A flower at (x, y): `{[id, x, y, seed], ids that had to go}`."
  def add(world_id, user_id, x, y, ttl_ms, per_player, per_world),
    do: GenServer.call(__MODULE__, {:add, world_id, user_id, x, y, ttl_ms, per_player, per_world})

  @doc "A world's flowers, oldest first: `[[id, x, y, seed, age_ms]]`."
  def all(world_id) do
    now = now()
    for {id, x, y, seed, born, until, _} <- list(world_id), until > now, do: [id, x, y, seed, now - born]
  end

  def reset, do: GenServer.call(__MODULE__, :reset)

  defp list(world_id) do
    case :ets.lookup(@table, world_id) do
      [{_, l}] -> l
      [] -> []
    end
  end

  @impl true
  def init(nil) do
    Process.send_after(self(), :sweep, 60_000)
    :ets.new(@table, [:named_table, :set, :protected, read_concurrency: true])
    {:ok, 0}
  end

  @impl true
  def handle_call({:add, world_id, user_id, x, y, ttl, per_player, per_world}, _from, last_id) do
    now = now()
    id = last_id + 1
    seed = :rand.uniform(1000) - 1
    kept = Enum.filter(list(world_id), &(elem(&1, 5) > now)) ++ [{id, x, y, seed, now, now + ttl, user_id}]
    theirs = for f <- kept, elem(f, 6) == user_id, do: elem(f, 0)
    gone = Enum.take(theirs, max(0, length(theirs) - per_player))
    kept = Enum.reject(kept, &(elem(&1, 0) in gone))
    {over, kept} = Enum.split(kept, max(0, length(kept) - per_world))
    :ets.insert(@table, {world_id, kept})
    {:reply, {[id, x, y, seed], gone ++ Enum.map(over, &elem(&1, 0))}, id}
  end

  def handle_call(:reset, _from, id) do
    :ets.delete_all_objects(@table)
    {:reply, :ok, id}
  end

  @impl true
  def handle_info(:sweep, id) do
    now = now()

    for {w, l} <- :ets.tab2list(@table) do
      case Enum.filter(l, &(elem(&1, 5) > now)) do
        [] -> :ets.delete(@table, w)
        kept -> :ets.insert(@table, {w, kept})
      end
    end

    Process.send_after(self(), :sweep, 60_000)
    {:noreply, id}
  end

  defp now, do: System.monotonic_time(:millisecond)
end
