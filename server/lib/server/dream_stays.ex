defmodule Server.DreamStays do
  @moduledoc """
  DOZEWOOD's "A DREAM THAT STAYS" (Odd Nights, issue #190): when a SHARED dream finishes, the forest keeps a trace of it
  for everyone in the world for `stay_ms` (config, ten minutes): a whale made of paper lanterns, swimming slowly over
  the wood. Each client draws it from `start` (its flight is a pure function of the time since, `OddNights.whale_at`),
  so there's nothing to simulate and nothing more to send.

  The state is one entry per world, `world_id => {start, until}` (unix ms, the server's wall clock, the same clock the
  clients read through `clock`), in an ETS table owned by this process, outliving a world process that stops when its
  last player leaves, swept every minute. A finished dream while one is still swimming leaves it be (`next/3`).

  The channel decides who may start one: only someone whose shared dream the server honoured this visit
  (`shared_dream`), once per such dream (`dream_ended`).

  Tunables (`config :server, Server.DreamStays`; `DREAM_STAYS_SECONDS` in runtime.exs): `stay_ms`.
  """
  use GenServer

  @defaults [stay_ms: 600_000]
  @table :dream_stays

  defp cfg(key),
    do: Keyword.get(Application.get_env(:server, __MODULE__, []), key, @defaults[key])

  @doc "How long a dream stays (ms)."
  def stay_ms, do: cfg(:stay_ms)

  # ── the rule (pure) ──

  @doc """
  What a finished shared dream does, given the world's current entry (`{start, until}` or nil) at `now` (unix ms):
  `{:new, {now, now + stay_ms}}` when nothing is swimming, or `{:keep, entry}` while one still is.
  """
  @spec next({integer(), integer()} | nil, integer(), non_neg_integer()) ::
          {:new | :keep, {integer(), integer()}}
  def next({_start, until} = entry, now, _stay_ms) when until > now, do: {:keep, entry}
  def next(_entry, now, stay_ms), do: {:new, {now, now + stay_ms}}

  # ── the shared state ──

  @doc false
  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc "A shared dream finished in `world_id` now: `{:new | :keep, {start, until}}` (see `next/3`)."
  @spec stay(String.t()) :: {:new | :keep, {integer(), integer()}}
  def stay(world_id), do: GenServer.call(__MODULE__, {:stay, world_id, now(), stay_ms()})

  @doc "The dream staying in `world_id` right now, `{start, until}`, or nil."
  @spec current(String.t()) :: {integer(), integer()} | nil
  def current(world_id) do
    case :ets.lookup(@table, world_id) do
      [{_, {_s, until} = e}] -> if until > now(), do: e, else: nil
      [] -> nil
    end
  end

  @doc "Forget every dream at once (tests)."
  def reset, do: GenServer.call(__MODULE__, :reset)

  @impl true
  def init(nil) do
    table = :ets.new(@table, [:named_table, :set, :protected, read_concurrency: true])
    Process.send_after(self(), :sweep, 60_000)
    {:ok, table}
  end

  @impl true
  def handle_call({:stay, world_id, now, stay_ms}, _from, table) do
    entry =
      case :ets.lookup(table, world_id) do
        [{_, e}] -> e
        [] -> nil
      end

    {verdict, e} = next(entry, now, stay_ms)
    if verdict == :new, do: :ets.insert(table, {world_id, e})
    {:reply, {verdict, e}, table}
  end

  def handle_call(:reset, _from, table) do
    :ets.delete_all_objects(table)
    {:reply, :ok, table}
  end

  @impl true
  def handle_info(:sweep, table) do
    now = now()
    :ets.select_delete(table, [{{:_, {:_, :"$1"}}, [{:"=<", :"$1", now}], [true]}])
    Process.send_after(self(), :sweep, 60_000)
    {:noreply, table}
  end

  defp now, do: System.system_time(:millisecond)
end
