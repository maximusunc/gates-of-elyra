defmodule Server.Lamps do
  @moduledoc """
  THE LAMP ROUND (Dozewood, docs/dozewood-replay-design.md, "Third pass", C; issue #183): the wood's hanging
  lamps rest dim, and a touch lights one. A lit lamp stays warm **for everyone in the world** for `warm_ms`
  (config, 10 minutes), then dims again. Nobody has to; a few regulars keep the wood looking tended.

  A world opts in with its spec's `hangout.lamps` block: `%{"type" => prop type}` names which props are lamps
  (Dozewood's `dz_hanging_lamp`); a lamp's id and place are its prop's. The channel's `light_lamp` is honoured
  only for a lamp in this world's spec, standing near it (our own last-known position), at a sane pace
  (`allow?/2`). Touching a lamp that's already warm tops it back up to the full time.

  The shared state is kept like `Server.Harvest`'s felled trees: an ETS table owned by this process
  (`{world_id, lamp_id} => warm_until`, monotonic ms), outliving a world process that stops when its last player
  leaves, swept every minute. A server restart just means every lamp has dimmed.

  No Ecto or Phoenix here: the rules are plain functions and the state is this GenServer, so it can be tested
  on its own (test/lamps_test.exs).

  Tunables (`config :server, Server.Lamps`; config.exs, and `LAMP_WARM_SECONDS` in runtime.exs): `warm_ms`.
  """
  use GenServer

  @defaults [warm_ms: 600_000]

  # How near a lamp's post you must stand to light it. Generous: positions arrive at ~20 Hz, and the client
  # offers "Light" a little nearer than this.
  @reach 80.0
  # Between one player's touches: a walk round the lamps, not a flood.
  @min_gap_ms 400
  # A spec can't name more lamps than this.
  @max_lamps 128

  @table :lamps_warm

  # ── config ──

  defp cfg(key),
    do: Keyword.get(Application.get_env(:server, __MODULE__, []), key, @defaults[key])

  @doc "How long a lit lamp stays warm (ms)."
  def warm_ms, do: cfg(:warm_ms)

  def reach, do: @reach

  # ── the rules (pure) ──

  @doc """
  The prop types a world's lamps are: its spec core's `hangout.lamps.type` (one, Dozewood's) and/or `types` (a list:
  the world kit lets any world light any props it names, a brazier, a lantern, a glowing stone). [] for a world without.
  """
  @spec lamp_types(map() | nil) :: [String.t()]
  def lamp_types(core) when is_map(core) do
    cfg = get_in(core, ["hangout", "lamps"])

    if is_map(cfg) do
      one = if is_binary(cfg["type"]) and cfg["type"] != "", do: [cfg["type"]], else: []
      many = if is_list(cfg["types"]), do: Enum.filter(cfg["types"], &(is_binary(&1) and &1 != "")), else: []
      Enum.uniq(one ++ many)
    else
      []
    end
  end

  def lamp_types(_core), do: []

  @doc "The (first) prop type a world's lamps are, or nil for a world without (see `lamp_types/1`)."
  @spec lamp_type(map() | nil) :: String.t() | nil
  def lamp_type(core), do: List.first(lamp_types(core))

  @doc """
  How long a lit lamp stays warm in this world (ms): its spec's `hangout.lamps.warm_seconds` (30 s .. 1 hour), else
  the server's `warm_ms/0`.
  """
  @spec warm_ms(map() | nil) :: pos_integer()
  def warm_ms(core) do
    case get_in(core || %{}, ["hangout", "lamps", "warm_seconds"]) do
      s when is_number(s) and s >= 30 and s <= 3600 -> round(s * 1000)
      _ -> warm_ms()
    end
  end

  @doc "This world's lamps: `%{id => {x, y}}` (every prop of a lamp type), or %{} for none."
  @spec lamps(map() | nil) :: %{String.t() => {number(), number()}}
  def lamps(core) do
    case lamp_types(core) do
      [] ->
        %{}

      types ->
        (Map.get(core, "props", []) || [])
        |> Enum.flat_map(fn
          %{"type" => type, "id" => id, "position" => [x, y]}
          when is_binary(id) and is_number(x) and is_number(y) ->
            if type in types, do: [{id, {x, y}}], else: []

          _ ->
            []
        end)
        |> Enum.take(@max_lamps)
        |> Map.new()
    end
  end

  @doc """
  Whether `pos` ([x, y], or nil) may light lamp `id` in this world: it's one of the world's lamps and you're
  within reach of it. `{:ok, {x, y}}` or `{:error, :no_lamp | :too_far}`.
  """
  @spec check(map() | nil, term(), list() | nil) :: {:ok, tuple()} | {:error, atom()}
  def check(core, id, pos) when is_binary(id) do
    case Map.get(lamps(core), id) do
      nil -> {:error, :no_lamp}
      {x, y} = at -> if within?(pos, x, y, @reach), do: {:ok, at}, else: {:error, :too_far}
    end
  end

  def check(_core, _id, _pos), do: {:error, :no_lamp}

  @doc "Whether a touch at `now_ms` is allowed, given the time of this player's last one (or nil)."
  @spec allow?(integer() | nil, integer()) :: boolean()
  def allow?(nil, _now_ms), do: true
  def allow?(last_ms, now_ms), do: now_ms - last_ms >= @min_gap_ms

  defp within?([px, py], x, y, r) when is_number(px) and is_number(py),
    do: (px - x) * (px - x) + (py - y) * (py - y) <= r * r

  defp within?(_pos, _x, _y, _r), do: false

  # ── the shared state (which lamps are warm, until when) ──

  @doc false
  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc "Light lamp `id` in `world_id` for `warm_ms` from now (or top it back up). Returns how long it stays warm."
  @spec light(String.t(), String.t(), non_neg_integer()) :: non_neg_integer()
  def light(world_id, id, warm_ms), do: GenServer.call(__MODULE__, {:light, world_id, id, warm_ms})

  @doc "Whether lamp `id` in `world_id` is warm right now."
  @spec warm?(String.t(), String.t()) :: boolean()
  def warm?(world_id, id) do
    case :ets.lookup(@table, {world_id, id}) do
      [{_, until}] -> until > now()
      [] -> false
    end
  end

  @doc "Every warm lamp in `world_id` right now: `[%{id, left_ms}]` (how long until each dims), by id."
  @spec lit(String.t()) :: [map()]
  def lit(world_id) do
    now = now()

    @table
    |> :ets.match_object({{world_id, :_}, :_})
    |> Enum.filter(fn {_, until} -> until > now end)
    |> Enum.map(fn {{_, id}, until} -> %{id: id, left_ms: until - now} end)
    |> Enum.sort_by(& &1.id)
  end

  @doc "Dim every lamp at once (tests)."
  def reset, do: GenServer.call(__MODULE__, :reset)

  @impl true
  def init(nil) do
    table = :ets.new(@table, [:named_table, :set, :protected, read_concurrency: true])
    Process.send_after(self(), :sweep, 60_000)
    {:ok, table}
  end

  @impl true
  def handle_call({:light, world_id, id, warm_ms}, _from, table) do
    :ets.insert(table, {{world_id, id}, now() + warm_ms})
    {:reply, warm_ms, table}
  end

  def handle_call(:reset, _from, table) do
    :ets.delete_all_objects(table)
    {:reply, :ok, table}
  end

  # Every minute, forget the lamps that have dimmed, so the table only holds warm ones.
  @impl true
  def handle_info(:sweep, table) do
    now = now()
    :ets.select_delete(table, [{{:_, :"$1"}, [{:"=<", :"$1", now}], [true]}])
    Process.send_after(self(), :sweep, 60_000)
    {:noreply, table}
  end

  defp now, do: System.monotonic_time(:millisecond)
end
