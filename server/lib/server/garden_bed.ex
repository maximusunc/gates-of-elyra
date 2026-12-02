defmodule Server.GardenBed do
  @moduledoc """
  The shared, persisted state of every world's NIGHT GARDEN (Dozewood; the rules are `Server.Garden`).

  One process keeps each world's bed in memory (`%{world_id => %{spot => plot}}`, loaded from the
  `garden_plantings` table the first time a world is asked about) and serialises planting, so two players can't
  plant the same spot at once. A planting is ONE transaction: the herbs consumed (the seed's cost, ledgered as a
  sink, `txn_type` "plant") and the row written; only then is it in memory. So a planting survives a server
  restart, and nothing is taken for a seed that wasn't planted.

  Every ten minutes the plantings that have wilted away are forgotten here and deleted from the table.
  """
  use GenServer
  require Logger
  import Ecto.Query, only: [from: 2]

  alias Server.{Economy, Garden, GardenPlanting, Repo, Tea}

  @sweep_ms 600_000

  @doc false
  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc "The plantings still holding their spots in `world_id`'s bed, by spot (`Server.Garden.view/1` each)."
  @spec snapshot(String.t()) :: [map()]
  def snapshot(world_id), do: GenServer.call(__MODULE__, {:snapshot, world_id})

  @doc """
  `user_id` (whose tag reads `name`) plants spot `spot` of `bed` in `world_id`. Checks the spot is free and that
  they haven't planted here today, then takes the seed's herbs and writes the planting in one transaction.
  `{:ok, plot}` or `{:error, :taken | :today | :not_enough | term}`.
  """
  @spec plant(String.t(), map(), non_neg_integer(), Ecto.UUID.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def plant(world_id, bed, spot, user_id, name),
    do: GenServer.call(__MODULE__, {:plant, world_id, bed, spot, user_id, name})

  @doc "Forget every bed held in memory (tests: the table is rolled back under them)."
  def reset, do: GenServer.call(__MODULE__, :reset)

  @impl true
  def init(nil) do
    Process.send_after(self(), :sweep, @sweep_ms)
    {:ok, %{}}
  end

  @impl true
  def handle_call({:snapshot, world_id}, _from, beds) do
    {plots, beds} = bed(beds, world_id)
    {:reply, plots |> Garden.live(now(), Garden.timing()) |> Enum.map(&Garden.view/1), beds}
  end

  def handle_call({:plant, world_id, bed, spot, user_id, name}, _from, beds) do
    {plots, beds} = bed(beds, world_id)
    now = now()
    t = Garden.timing()

    cond do
      not Garden.free?(plots, spot, now, t) ->
        {:reply, {:error, :taken}, beds}

      Garden.planted_today?(plots, user_id, now) ->
        {:reply, {:error, :today}, beds}

      true ->
        plot = %{
          spot: spot,
          kind: Garden.kind(bed.kinds, :rand.uniform(1_000_000)),
          at: now,
          by: user_id,
          name: name
        }

        case write(world_id, plot, bed.herbs, Tea.ingredient_ids(Map.get(bed, :seed_items, []))) do
          {:ok, _} -> {:reply, {:ok, plot}, Map.put(beds, world_id, Map.put(plots, spot, plot))}
          {:error, reason} -> {:reply, {:error, reason}, beds}
        end
    end
  end

  def handle_call(:reset, _from, _beds), do: {:reply, :ok, %{}}

  # Every ten minutes, forget what has wilted away, here and in the table.
  @impl true
  def handle_info(:sweep, beds) do
    now = now()
    t = Garden.timing()

    beds =
      Map.new(beds, fn {w, plots} ->
        {w, plots |> Enum.filter(fn {_s, p} -> Garden.alive?(p, now, t) end) |> Map.new()}
      end)

    cutoff = now - (t.grow_ms + t.open_ms + t.wilt_ms)

    try do
      Repo.delete_all(from(g in GardenPlanting, where: g.planted_at < ^cutoff))
    rescue
      e -> Logger.warning("garden sweep failed: #{Exception.message(e)}")
    end

    Process.send_after(self(), :sweep, @sweep_ms)
    {:noreply, beds}
  end

  # A world's bed, loaded from the table the first time it's asked for.
  defp bed(beds, world_id) do
    case Map.fetch(beds, world_id) do
      {:ok, plots} ->
        {plots, beds}

      :error ->
        plots =
          from(g in GardenPlanting, where: g.world_id == ^world_id)
          |> Repo.all()
          |> Map.new(fn g ->
            {g.spot, %{spot: g.spot, kind: g.kind, at: g.planted_at, by: g.user_id, name: g.name}}
          end)

        {plots, Map.put(beds, world_id, plots)}
    end
  end

  # The seed's herbs consumed and the planting written, in one transaction (the row replacing the spot's last).
  defp write(world_id, plot, per_seed, ids) do
    correlation_id = Ecto.UUID.generate()

    opts = [
      txn_type: "plant",
      context: %{"world" => world_id, "spot" => plot.spot, "kind" => plot.kind},
      correlation_id: correlation_id
    ]

    holdings = Map.new(ids, &{&1, Economy.owned_quantity(plot.by, &1)})

    with {:ok, used} <- Tea.pick(holdings, per_seed, ids) do
      Repo.transaction(fn ->
        for {id, n} <- used do
          case Economy.consume(plot.by, id, n, opts) do
            {:ok, _} -> :ok
            {:error, reason} -> Repo.rollback(reason)
          end
        end

        %GardenPlanting{
          world_id: world_id,
          spot: plot.spot,
          user_id: plot.by,
          name: plot.name,
          kind: plot.kind,
          planted_at: plot.at
        }
        |> Repo.insert!(
          on_conflict: {:replace, [:user_id, :name, :kind, :planted_at, :updated_at]},
          conflict_target: [:world_id, :spot]
        )

        used
      end)
    end
  end

  defp now, do: System.system_time(:millisecond)
end
